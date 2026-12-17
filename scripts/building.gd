extends Node3D
## supplier: liefert "parts" | workshop: bestellt parts, baut daraus "car" | track: bestellt cars für das Wochenend-Event
## city: schickt am Wochenende Zuschauer ("fan") zur nächsten erreichbaren Strecke
## tuner (T3): bestellt Wagen von Werkstätten, tunt sie (Qualität 2) und liefert an Strecken
## depot (T3): Puffer-Lager für Teile, füllt sich aus Lieferanten und beliefert Werkstätten
## factory (T4): Serienproduktion (2 Wagen pro Charge), liefert per Autotransporter bis zu 3 Wagen je Fahrt
## city (T4): kauft Wagen (Wagenverkauf) | track mit own=true (T5): eigene Strecke, Layout per Streckeneditor
const RECIPE := 3 # Teile pro Rennwagen
const BUILD_TIME := 6.0
const FANS_PER_DAY := 12
const FANS_PER_CAR := 3 # 1.0: ein PKW bringt 3 Zuschauer (weniger Verkehr)
const VAN_CAP := 3 # Transporter: Teile je Fahrt
const TRUCK_CAP := 6 # LKW: ab 4 Teilen je Auftrag
const MAX_ENTRIES := 2 # Starter pro Event
const FAN_INTERVAL := 3.6
const TUNE_TIME := 8.0
const DEPOT_CAP := 6
const NAMES := {"supplier": "Teilelieferant", "workshop": "Werkstatt", "track": "Rennstrecke", "city": "Stadt", "tuner": "Tuningfirma", "depot": "Depot",
	"factory": "Fabrik", "circuit": "Eigene Strecke"}
const FACTORY_BATCH := 2 # Wagen je Charge
const FACTORY_TIME := 9.0
const CARRIER_CAP := 3
const SALE_REWARD := 1200 # Wagenverkauf an Städte (Tier 4), pro Auftrag à 2 Wagen
const LAYOUT_COST := 150 # € pro Kachel Streckenlänge
const LAYOUT_RANGE := 12 # Kontrollpunkte max. so weit von der Strecke
## Auftrags-Balancing (M6 gestrafft): Belohnung € / Ruf
const PARTS_REWARD := 40
const CAR_REWARD := 160
@export var kind := "supplier"
@export var cell := Vector3i.ZERO
@export var interval := 5.0 # Ladezeit zwischen zwei Abfahrten
var parts := 0
var cars := 0
var entries := 0 # Starter fürs nächste Rennen (Strecke)
var fans := 0 # angekommene Zuschauer (Strecke)
var quality_sum := 0 # Summe Wagenqualität der Starter (Strecke)
var tuned := 0 # fertig getunte Wagen (Tuner)
var event := "Kartrennen" # Event-Art der Strecke (Region)
var prize_mult := 1.0
var ticket_mult := 1.0
var own := false # eigene Strecke (Tier 5)
var rating := 0.0 # Streckenbewertung aus Layout (0 = kein Layout)
var _fans_today := 0
var _t := 0.0
var _build := -1.0
var _label := Label3D.new()
var _ring := MeshInstance3D.new() # Deadline-Ring: grün → rot

const MODEL_SCALE := 1.9 # 1.0: Gebäude passend zu Fahrzeugen in Originalgröße
## Strecken-Vorlagen (Einheitsquadrat, geschlossen) – Größe in Zellen je Event-Art.
const SHAPES := [[[0, 0.2], [0.2, 0], [0.8, 0], [1, 0.2], [1, 0.8], [0.8, 1], [0.2, 1], [0, 0.8]],
	[[0, 0.1], [0.5, 0], [1, 0.15], [1, 0.9], [0.75, 1], [0.55, 0.5], [0.3, 1], [0, 0.85]],
	[[0, 0], [1, 0], [1, 0.45], [0.55, 0.5], [0.5, 1], [0, 1]],
	[[0, 0], [0.6, 0], [0.7, 0.3], [1, 0.3], [1, 1], [0.4, 1], [0.35, 0.6], [0, 0.55]]]
var circuit: Curve3D # Ideallinie (lokal), Rennfahrzeuge fahren darauf

func _ready() -> void:
	var model := Node3D.new(); model.name = "Model"; model.scale = Vector3.ONE * MODEL_SCALE; add_child(model)
	Art.building(model, kind)
	add_to_group(kind); add_to_group("building")
	if own:
		add_to_group("circuit")
		var l = Progress.layouts.get(String(name), [])
		if l.size() >= 4: _apply_layout(l)
	elif kind == "track": _auto_layout()
	position = Vector3(cell) * TrafficSim.GRID
	var tm := TorusMesh.new(); tm.inner_radius = 0.88; tm.outer_radius = 1.0; _ring.mesh = tm; _ring.scale = Vector3.ONE * 6.5; _ring.position.y = 0.3
	_ring.visible = false; add_child(_ring)
	TrafficSim.node_at(cell)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 8.0; _label.font_size = 64; _label.outline_size = 10
	_label.modulate = Color(0.25, 0.22, 0.3); _label.outline_modulate = Color(1, 1, 1, 0.9)
	add_child(_label)
	GameClock.day_passed.connect(_on_day)
	_on_day(GameClock.day)

func _on_day(day: int) -> void:
	_fans_today = 0
	if kind == "workshop" and not OrderManager.has_open(self, "parts") and parts < RECIPE:
		OrderManager.create(self, "parts", RECIPE, 4, PARTS_REWARD, 1)
	elif kind == "track" and entries < MAX_ENTRIES and not OrderManager.has_open(self, "car"):
		OrderManager.create(self, "car", 1, maxi(1, 6 - day % 7), CAR_REWARD, 1) # bis Sonntag
	elif kind == "tuner" and cars + tuned < 2 and not OrderManager.has_open(self, "car"):
		OrderManager.create(self, "car", 2 - cars - tuned, 7, 0, 0, true)
	elif kind == "depot" and parts < DEPOT_CAP and not OrderManager.has_open(self, "parts"):
		OrderManager.create(self, "parts", DEPOT_CAP - parts, 7, 0, 0, true)
	elif kind == "factory" and parts < RECIPE * FACTORY_BATCH and not OrderManager.has_open(self, "parts"):
		OrderManager.create(self, "parts", RECIPE * FACTORY_BATCH - parts, 5, PARTS_REWARD * 2, 1)
	elif kind == "city" and Progress.has("car_sales") and day % 7 == 1 and not OrderManager.has_open(self, "car"):
		OrderManager.create(self, "car", 2, 6, SALE_REWARD, 3)

func _process(dt: float) -> void:
	dt *= GameClock.speed
	_t += dt
	if kind == "tuner":
		if _build < 0.0 and cars > 0:
			cars -= 1; _build = 0.0
		if _build >= 0.0:
			_build += dt
			if _build >= TUNE_TIME:
				_build = -1.0; tuned += 1
	if kind == "workshop":
		if _build < 0.0 and parts >= RECIPE:
			parts -= RECIPE; _build = 0.0
		if _build >= 0.0:
			_build += dt
			if _build >= BUILD_TIME:
				_build = -1.0; cars += 1
	if kind == "factory":
		if _build < 0.0 and parts >= RECIPE * FACTORY_BATCH:
			parts -= RECIPE * FACTORY_BATCH; _build = 0.0
		if _build >= 0.0:
			_build += dt
			if _build >= FACTORY_TIME:
				_build = -1.0; cars += FACTORY_BATCH
	if _t >= interval:
		_t = 0.0
		if kind == "supplier": _dispatch("parts", 1, 99)
		elif kind == "workshop" and cars > 0 and _dispatch("car"): cars -= 1
		elif kind == "tuner" and tuned > 0 and _dispatch("car", 2): tuned -= 1
		elif kind == "depot" and parts > 0: parts -= _dispatch("parts", 1, parts)
		elif kind == "factory" and cars > 0: cars -= _dispatch_carrier()
	if kind == "city" and EventManager.is_weekend() and _fans_today < FANS_PER_DAY and _t >= FAN_INTERVAL:
		_t = 0.0
		_send_fan()
	_update_label()

## Priorität: Tuner zuerst (Werkstatt tunt wenn möglich), Puffer-Aufträge (Depot) zuletzt.
static func _prio(o: Dictionary) -> int:
	return 0 if o.to.kind == "tuner" else (2 if o.buffer else 1)

## Teile fahren gebündelt (Transporter bis 3, LKW bis 6), Wagen einzeln auf passendem Transport:
## Kart → Pickup mit Anhänger (Kartrennen), Rennwagen → Renntransporter. Rückgabe: Anzahl verladen.
func _dispatch(cargo: String, q := 1, stock := 1) -> int:
	var all := OrderManager.pending(cargo).filter(func(o): return o.to != self and o.to.kind != kind)
	if kind == "workshop" and cargo == "car" and get_tree().get_nodes_in_group("tuner").any(func(t): return TrafficSim.route(cell, t.cell).size() >= 2):
		all = all.filter(func(o): return o.to.kind == "tuner") # erreichbarer Tuner: alle Wagen werden getunt
	var list := []
	for pr in 3: list += all.filter(func(o): return _prio(o) == pr) # stabil: älteste zuerst
	for o in list:
		var p := TrafficSim.route(cell, o.to.cell)
		if p.size() < 2:
			continue
		var n := 1
		var vc := cargo
		if cargo == "parts":
			n = mini(mini(stock, o.amount - o.sent), TRUCK_CAP)
			vc = "truck" if n > VAN_CAP else "parts"
		else:
			vc = "kart" if o.to.kind == "track" and o.to.event == "Kartrennen" else "racecar"
			if q > 1: vc += "_t"
		o.sent += n
		var v := preload("res://scripts/vehicle.gd").new()
		v.path = p; v.cargo = vc; v.load = n
		v.arrived.connect(func():
			for i in n: o.to.receive(cargo, q); OrderManager.deliver(o, q))
		get_parent().add_child(v)
		return n
	return 0

## Fabrik: Autotransporter lädt bis zu 3 Wagen für einen Auftrag (Städte/Strecken zuerst, Tuner zuletzt).
func _dispatch_carrier() -> int:
	var list := OrderManager.pending("car").filter(func(o): return o.to != self)
	list.sort_custom(func(a, b): return a.to.kind != "tuner" and b.to.kind == "tuner")
	for o in list:
		var p := TrafficSim.route(cell, o.to.cell)
		if p.size() < 2: continue
		var n: int = mini(mini(cars, CARRIER_CAP), o.amount - o.sent)
		o.sent += n
		var v := preload("res://scripts/vehicle.gd").new()
		v.path = p; v.cargo = "carrier"; v.load = n
		v.arrived.connect(func():
			for i in n: o.to.receive("car"); OrderManager.deliver(o))
		get_parent().add_child(v)
		return n
	return 0

## Streckeneditor: geschlossene Runde aus Kontrollpunkten [[x, z], ...]. Bewertung aus Länge und Kurven.
func layout_check(pts: Array) -> Dictionary:
	if not own or pts.size() < 4 or pts.size() > 16: return {}
	var length := 0.0; var corners := 0
	for i in pts.size():
		var a := Vector2(pts[i][0], pts[i][1]); var b := Vector2(pts[(i + 1) % pts.size()][0], pts[(i + 1) % pts.size()][1])
		var pr := Vector2(pts[i - 1][0], pts[i - 1][1])
		if a.distance_to(Vector2(cell.x, cell.z)) > LAYOUT_RANGE or not Progress.is_open(Vector3i(int(a.x), 0, int(a.y))): return {}
		length += a.distance_to(b)
		if absf((a - pr).angle_to(b - a)) > deg_to_rad(35): corners += 1
	if length < 16 or length > 90: return {}
	var r := clampf(length / 40.0, 0.5, 1.5) * (1.0 + 0.06 * mini(corners, 10))
	return {"length": length, "corners": corners, "rating": snappedf(r, 0.01), "cost": int(length) * LAYOUT_COST}

func set_layout(pts: Array) -> bool:
	var chk := layout_check(pts)
	if chk.is_empty() or not Economy.can_pay(chk.cost): return false
	Economy.add(-chk.cost)
	Progress.layouts[String(name)] = pts
	_apply_layout(pts)
	return true

func _apply_layout(pts: Array) -> void:
	var chk := layout_check(pts)
	if chk.is_empty(): return
	rating = chk.rating; ticket_mult = 1.0 + rating; prize_mult = 1.0 + rating * 0.8
	_build_circuit(pts)

## Feste Strecken: Layout aus Vorlage (je Name), in die Richtung gelegt, die in der Region bleibt und anderen Standorten ausweicht.
func _auto_layout() -> void:
	var kart := event == "Kartrennen"
	var sz := Vector2(9, 6) if kart else Vector2(13, 8)
	var shape: Array = SHAPES[absi(String(name).hash()) % SHAPES.size()]
	var others: Array = get_parent().sites() if get_parent() and get_parent().has_method("sites") else []
	var reg: Array = Progress.REGIONS[Progress.region_of(cell)].rect
	var best := []; var score := -INF
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var s := sz if d.x != 0 else Vector2(sz.y, sz.x)
		var o := Vector2(cell.x, cell.z) + Vector2(d) * 3.0 + Vector2(minf(d.x, 0) * s.x, minf(d.y, 0) * s.y) + Vector2(absi(d.y) * -s.x / 2, absi(d.x) * -s.y / 2)
		var pts := shape.map(func(q): return [roundi(o.x + q[0] * s.x), roundi(o.y + q[1] * s.y)])
		var sc := 0.0
		for q in [o, o + s, Vector2(o.x, o.y + s.y), Vector2(o.x + s.x, o.y)]:
			if q.x < reg[0] or q.y < reg[1] or q.x > reg[2] or q.y > reg[3]: sc -= 100.0
		var mn := 99.0
		for c in others:
			if Vector3i(c) == cell: continue
			var dx := maxf(maxf(o.x - c.x, c.x - o.x - s.x), 0.0); var dz := maxf(maxf(o.y - c.z, c.z - o.y - s.y), 0.0)
			mn = minf(mn, maxf(dx, dz))
		sc += minf(mn, 6.0)
		if sc > score: score = sc; best = pts
	_build_circuit(best)

## Strecke aus Kontrollpunkten (absolute Zellen): Catmull-Rom-Kurve, Mesh (Auslauf, Curbs, Asphalt, Startlinie),
## Zellen gesperrt für Straßenbau, Rennfahrzeuge (RaceView).
func _build_circuit(pts: Array) -> void:
	var old := get_node_or_null("Layout")
	if old: old.free()
	var g := TrafficSim.GRID
	var cv := Curve3D.new(); cv.closed = true; cv.bake_interval = 0.5
	for i in pts.size():
		var p := Vector3(pts[i][0] - cell.x, 0, pts[i][1] - cell.z) * g
		var t := (Vector3(pts[(i + 1) % pts.size()][0], 0, pts[(i + 1) % pts.size()][1]) - Vector3(pts[i - 1][0], 0, pts[i - 1][1])) * g / 6.0
		cv.add_point(p, -t, t)
	circuit = cv
	var w := 6.0 if event == "Kartrennen" else 8.0
	var lay := MeshInstance3D.new(); lay.name = "Layout"; lay.mesh = Art.circuit_mesh(cv, w); lay.material_override = Art.mat(Color.WHITE)
	add_child(lay)
	for p in cv.get_baked_points() if not own else PackedVector3Array(): # eigene Strecke: Spieler plant Zufahrt selbst
		var e := w / 2.0 + 1.0
		for o in [-e, 0.0, e]:
			var q := p + Vector3(o, 0, 0) + Vector3(cell) * g
			for oz in [-e, 0.0, e]: TrafficSim.blocked[TrafficSim.snap(q + Vector3(0, 0, oz))] = true
	TrafficSim.blocked.erase(cell)
	var rv := preload("res://scripts/race_view.gd").new(); rv.name = "RaceView"; rv.track = self; lay.add_child(rv)

## Zuschauer fahren zur nächsten Strecke; eine erreichbare Serienstrecke hat Vorrang (Serien-Rush).
func _send_fan() -> void:
	var best := PackedVector3Array()
	var st := EventManager.series_track()
	for t in get_tree().get_nodes_in_group("track"):
		var p := TrafficSim.route(cell, t.cell)
		if p.size() >= 2 and t.name == st:
			best = p; break
		if p.size() >= 2 and (best.is_empty() or p.size() < best.size()):
			best = p
	if best.is_empty():
		return
	_fans_today += FANS_PER_CAR
	var v := preload("res://scripts/vehicle.gd").new()
	v.path = best; v.cargo = "fan"
	var dest := TrafficSim.snap(best[best.size() - 1])
	v.arrived.connect(func():
		for t in get_tree().get_nodes_in_group("track"):
			if t.cell == dest:
				for i in FANS_PER_CAR: t.receive("fan"))
	get_parent().add_child(v)

func receive(cargo: String, q := 1) -> void:
	match cargo:
		"parts": parts += 1
		"car":
			if kind == "track": entries += 1; quality_sum += q
			elif kind == "tuner": cars += 1
		"fan": fans += 1

## Kurzinfo fürs Gebäude-Panel.
func info() -> String:
	var t: String = Loc.n(name) if name == NAMES[kind] else "%s · %s" % [Loc.n(name), tr(NAMES[kind])]
	match kind:
		"supplier": t += tr("\nLiefert Teile alle %.0fs") % interval
		"workshop": t += tr("\nTeile %d/%d · Wagen fertig %d%s") % [parts, RECIPE, cars, (tr(" · Baut %d%%") % int(_build / BUILD_TIME * 100)) if _build >= 0.0 else ""]
		"track":
			t += tr("\n%s · Starter %d/%d (getunt %d) · Fans %d") % [tr(event), entries, MAX_ENTRIES, quality_sum - entries, fans]
			if own: t += "\n" + ("Bewertung %.2f · Miete %d €/Woche" % [rating, EventManager.rent(self)] if rating > 0 else tr("Kein Layout – Streckeneditor [E]").replace("[E]", "[%s]" % Settings.key_name("layout")))
		"factory": t += tr("\nTeile %d/%d · Wagen %d%s") % [parts, RECIPE * FACTORY_BATCH, cars, (tr(" · Charge %d%%") % int(_build / FACTORY_TIME * 100)) if _build >= 0.0 else ""]
		"tuner": t += tr("\nWagen %d · Getunt %d%s") % [cars, tuned, (tr(" · Tunt %d%%") % int(_build / TUNE_TIME * 100)) if _build >= 0.0 else ""]
		"depot": t += tr("\nLager Teile %d/%d") % [parts, DEPOT_CAP]
		"city": t += tr("\nZuschauer heute %d/%d") % [_fans_today, FANS_PER_DAY]
	return t

func _update_label() -> void:
	var t := ""
	var urgent := -1
	for o in OrderManager.orders:
		if o.to == self and not o.buffer:
			t = tr("%s %d/%d · %dT") % [tr("Teile") if o.cargo == "parts" else tr("Wagen"), o.delivered, o.amount, OrderManager.days_left(o)]
			urgent = OrderManager.days_left(o) if urgent < 0 else mini(urgent, OrderManager.days_left(o))
	_ring.visible = urgent >= 0
	if _ring.visible:
		_ring.material_override = Art.mat(Color(0.5, 0.82, 0.55).lerp(Color(0.95, 0.4, 0.4), clampf(1.0 - urgent / 4.0, 0.0, 1.0)))
	if kind == "track":
		t += tr("\nStarter %d · Fans %d") % [entries, fans]
	if kind == "workshop" and _build >= 0.0:
		t += tr("\nBaut %d%%") % int(_build / BUILD_TIME * 100)
	_label.text = t
