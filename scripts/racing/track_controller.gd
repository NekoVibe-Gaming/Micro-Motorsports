class_name TrackController
extends Node3D
## Rennleitung einer Strecke: Path3D-Mittellinie, Startaufstellung, Runden, Rundenzeiten, Platzierungen.
## Läuft auf allen Peers identisch: Runden/Fortschritt kommen synchronisiert von den Racern
## (Host/Owner = Authority), Zeiten und Platzierungen werden lokal daraus abgeleitet.

signal race_started
signal lap_completed(racer: RacerMovement, lap: int, lap_time: float)
signal positions_changed(order: Array[RacerMovement])
signal racer_finished(racer: RacerMovement, place: int, total_time: float)
signal race_finished(results: Array[Dictionary])

@export var path: Path3D
## Mittellinie aus Blender (tools/blender/track_kart_test.py), falls der Path3D keine Kurve hat.
@export_file("*.json") var centerline_json: String = "res://assets/models/tracks/kart_test/kart_track_test_centerline.json"
@export_range(1, 99) var laps: int = 5
## Halbe Fahrbahnbreite; nutzbar für h_offset ist half_width - lane_margin.
@export var half_width: float = 3.0
@export var lane_margin: float = 0.7
## Max. seitliche Position (lateral_offset) der Fahrzeuge in m (-max_lateral .. +max_lateral).
@export var max_lateral: float = 5.0
## Haftungs-Faktor der Oberfläche (Asphalt 1.0, Schotter < 1).
@export var surface_grip: float = 1.0
@export_group("Point-to-Point (Hillclimb/Rallye)")
## Offene Strecke: Start bei start_s, Ziel bei finish_s, eine Wertung (Etappenzeit). Aus der JSON ("closed": false).
@export var point_to_point: bool = false
@export var start_s: float = 0.0
@export var finish_s: float = 0.0
## Einzelstart: Abstand der Starts (s); Wertung nach Etappenzeit.
@export var start_interval: float = 2.5
@export var p2p_spacing: float = 6.5
@export_group("Startaufstellung")
@export var grid_first_back: float = 4.0
@export var grid_spacing: float = 3.2
@export var grid_lateral: float = 2.2
@export var countdown: float = 3.0

var racers: Array[RacerMovement] = []
var order: Array[RacerMovement] = []
var results: Array[Dictionary] = []
var race_time: float = 0.0
var running: bool = false
var ideal: PackedFloat32Array = []
var length: float = 0.0

var _countdown_left: float = -1.0
var _last_lap: Dictionary[RacerMovement, int] = {}
var _lap_start: Dictionary[RacerMovement, float] = {}
var _best_lap: Dictionary[RacerMovement, float] = {}


func _ready() -> void:
	if path == null:
		path = Path3D.new()
		path.name = "Centerline"
		add_child(path)
	if path.curve == null or path.curve.point_count < 2:
		path.curve = load_centerline(centerline_json)
	length = path.curve.get_baked_length()


## Liest die Blender-Mittellinie (Godot-Koordinaten) als geschlossene Curve3D mit weichen Tangenten.
func load_centerline(file: String) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 0.25
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null:
		push_error("TrackController: Mittellinie fehlt: %s" % file)
		return c
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	half_width = float(data.get("half_width", half_width))
	ideal = PackedFloat32Array(data.get("ideal", []))
	var pts: Array = data.points
	var n := pts.size()
	var v: Array[Vector3] = []
	for p: Array in pts:
		v.append(Vector3(p[0], p[1], p[2]))
	if not data.get("closed", true):
		point_to_point = true
		laps = 1
		start_s = float(data.get("start_s", 0.0))
		finish_s = float(data.get("finish_s", 0.0))
		for i in n:  # offen: Endpunkte mit einseitiger Tangente
			var t := (v[mini(i + 1, n - 1)] - v[maxi(i - 1, 0)]) / 6.0
			c.add_point(v[i], -t, t)
		return c
	for i in n + 1:  # letzter Punkt = erster -> geschlossen
		var p := v[i % n]
		var t := (v[(i + 1) % n] - v[(i - 1 + n) % n]) / 6.0
		c.add_point(p, -t, t)
	return c


func lane_limit() -> float:
	return minf(half_width - lane_margin, max_lateral)


## Querversatz der Ideallinie (aus Blender, minimale Krümmung) bei s; NAN ohne Daten.
func ideal_offset(s: float) -> float:
	var n := ideal.size()
	if n == 0 or length <= 0.0:
		return NAN
	var f := wrap_progress(s) / length * n
	var i := int(f)
	return lerpf(ideal[i % n], ideal[(i + 1) % n], f - i)


## Signierter Abstand entlang der Strecke von r nach o (> 0 = o vorn), wrap-sicher.
func rel_distance(r: RacerMovement, o: RacerMovement) -> float:
	if point_to_point:
		return o.track_progress - r.track_progress
	return wrap_progress(o.track_progress - r.track_progress + length * 0.5) - length * 0.5


func wrap_progress(s: float) -> float:
	return clampf(s, 0.0, length) if point_to_point else fposmod(s, length)


## Weltpose auf der Strecke: s = Meter ab Start/Ziel, h = Querversatz (+ = rechts in Fahrtrichtung).
func sample_transform(s: float, h: float) -> Transform3D:
	var t := path.curve.sample_baked_with_rotation(wrap_progress(s), true, true)
	t.origin += t.basis.x * h
	return path.global_transform * t


## Krümmung (1/m) bei s; > 0 = Linkskurve. Für Kurvengeschwindigkeit und Ideallinie.
func curvature_at(s: float, span: float = 2.0) -> float:
	var a := sample_transform(s - span, 0.0).basis.z
	var b := sample_transform(s + span, 0.0).basis.z
	var ang := atan2(a.cross(b).y, a.dot(b))
	return ang / (2.0 * span)


## Startplatz-Fortschritt (negativ = hinter der Linie) und Querversatz für Grid-Position idx.
func grid_slot(idx: int) -> Vector2:
	if point_to_point:  # Einzelstart: Reihe hinter der Startlinie
		return Vector2(start_s - grid_first_back - idx * p2p_spacing, 0.0)
	var back := grid_first_back + idx * grid_spacing
	return Vector2(-back, -grid_lateral if idx % 2 == 0 else grid_lateral)


func register_racer(r: RacerMovement) -> void:
	if racers.has(r):
		return
	racers.append(r)
	r.track = self
	var slot := grid_slot(racers.size() - 1)
	r.place_on_grid(slot.x, slot.y)
	_last_lap[r] = r.lap
	order = racers.duplicate()


func unregister_racer(r: RacerMovement) -> void:
	racers.erase(r)
	order.erase(r)


## Nur Host ruft das auf; Clients bekommen den Start über NetworkManager (RPC) und rufen es ebenfalls.
func start_race(with_countdown: bool = true) -> void:
	results.clear()
	race_time = 0.0
	for r in racers:
		_last_lap[r] = r.lap
		_lap_start[r] = 0.0
		_best_lap.erase(r)
	_countdown_left = countdown if with_countdown else 0.0
	if not with_countdown:
		_go()


func _go() -> void:
	_countdown_left = -1.0
	running = true
	for r in racers:
		r.racing = not point_to_point
	race_started.emit()


func _physics_process(delta: float) -> void:
	if _countdown_left >= 0.0:
		_countdown_left -= delta
		if _countdown_left <= 0.0:
			_go()
		return
	if not running:
		return
	race_time += delta
	if point_to_point:  # gestaffelte Freigabe in Grid-Reihenfolge
		for i in racers.size():
			racers[i].racing = racers[i].racing or race_time >= i * start_interval
	for r in racers:
		var l := r.lap
		while _last_lap.get(r, 0) < l:  # mehrere Runden in einem Frame (Lag) korrekt zählen
			var done: int = _last_lap[r] + 1
			_last_lap[r] = done
			if done == 0:  # Grid -> erste Überfahrt der Linie: Runde 1 startet
				_lap_start[r] = race_time
			else:
				var lt: float = race_time - _lap_start.get(r, 0.0)
				_lap_start[r] = race_time
				if lt < _best_lap.get(r, INF):
					_best_lap[r] = lt
				lap_completed.emit(r, done, lt)
				if done >= laps and not r.finished:
					_finish(r, lt)
	_update_order()


func _finish(r: RacerMovement, lap_time: float) -> void:
	r.finished = true
	var place := results.size() + 1
	var t := race_time
	if point_to_point:  # Bestzeit-Wertung: nach Etappenzeit einsortieren, Plätze neu nummerieren
		t = lap_time
		place = 1
		while place <= results.size() and results[place - 1].time <= t:
			place += 1
	results.insert(place - 1, {"racer": r, "place": place, "time": t, "best_lap": _best_lap.get(r, INF)})
	for i in results.size():
		results[i].place = i + 1
	racer_finished.emit(r, place, t)
	if results.size() == racers.size():
		running = false
		race_finished.emit(results)


## Gesamtdistanz: Runde * Länge + Fortschritt. Ausgefahrene Racer bleiben auf ihrem Zielplatz.
func race_distance(r: RacerMovement) -> float:
	return r.lap * length + r.track_progress


func _update_order() -> void:
	var prev := order.duplicate()
	order.sort_custom(func(a: RacerMovement, b: RacerMovement) -> bool:
		if a.finished != b.finished:
			return a.finished
		if a.finished:
			return _place_of(a) < _place_of(b)
		return race_distance(a) > race_distance(b))
	if order != prev:
		positions_changed.emit(order)


func _place_of(r: RacerMovement) -> int:
	for res in results:
		if res.racer == r:
			return res.place
	return 999


func position_of(r: RacerMovement) -> int:
	return order.find(r) + 1


## Laufende Etappen-/Rundenzeit von r (0 vor dem Start).
func current_time(r: RacerMovement) -> float:
	return race_time - _lap_start[r] if r.lap >= 0 and _lap_start.has(r) else 0.0


func best_lap(r: RacerMovement) -> float:
	return _best_lap.get(r, INF)


## Nächster Gegner vor r innerhalb max_dist (Meter entlang der Strecke). Liefert {racer, gap} oder {}.
func find_ahead(r: RacerMovement, max_dist: float, lane_tolerance: float = INF) -> Dictionary:
	var best := {}
	var best_gap := max_dist
	for o in racers:
		if o == r:
			continue
		var gap := wrap_progress(o.track_progress - r.track_progress)
		if gap > 0.0 and gap < best_gap and absf(o.lane_offset - r.lane_offset) < lane_tolerance:
			best_gap = gap
			best = {"racer": o, "gap": gap}
	return best


## Nächster Gegner hinter r innerhalb max_dist. Liefert {racer, gap} oder {}.
func find_behind(r: RacerMovement, max_dist: float) -> Dictionary:
	var best := {}
	var best_gap := max_dist
	for o in racers:
		var gap := -rel_distance(r, o)
		if o != r and gap > 0.0 and gap < best_gap:
			best_gap = gap
			best = {"racer": o, "gap": gap}
	return best


## Ist der Fahrstreifen bei lane frei im Fenster [-back, +front] um r?
func lane_free(r: RacerMovement, lane: float, back: float, front: float, width: float) -> bool:
	for o in racers:
		if o == r:
			continue
		var d := wrap_progress(o.track_progress - r.track_progress + back) - back
		if d > -back and d < front and absf(o.lane_offset - lane) < width:
			return false
	return true
