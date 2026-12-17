extends Node
## Straßengraph auf Rasterpunkten. Stau: Punkt-Gewicht steigt mit Fahrzeuglast.
signal network_changed
const GRID := 6.0 # 1.0: größerer Maßstab (vorher 4)
const OVERPASS := 3 # "lanes"-Code: Überführung verbindet nur ihre Endpunkte (kreuzt andere Straßen ohne Knoten)
const BRIDGE := 4 # Brücke (Tier 2): kreuzungsfrei wie Überführung, günstiger, 1 Spur
const TUNNEL := 5 # Tunnel (Tier 2): kreuzungsfrei, unterirdisch, ohne Gebirgs-Aufschlag
const PRIORITY := 6 # Prioritätsspur (Tier 3): am Event-Wochenende ohne Stau für Teile/Wagen (nicht für Fans)
const CROSSFREE := [OVERPASS, BRIDGE, TUNNEL]
const LIGHT_CYCLE := 3.0 # Sekunden je Ampelphase (×Tempo)
var graph := AStar3D.new()
var _ids := {} # Vector3i -> id
var vload := {} # id -> Fahrzeuge in der Nähe
var edges := {} # Vector2i(min,max id) -> Anzahl Segmente, die diese Kante nutzen
var roundabouts := {} # Vector3i -> true; Kreisverkehr: Last zählt nur 40 %
var wide := {} # Vector3i -> Anzahl Schnellstraßen-Segmente (2 Spuren: Last zählt 50 %)
var lights := {} # Vector3i -> true; Ampel: Last zählt 60 %, Fahrzeuge warten bei Rot (Phase je Achse)
var prio := {} # Vector3i -> Anzahl Prioritätsspur-Segmente
var blocked := {} # Vector3i -> true; Rennstrecken-Flächen (kein Straßenbau)
var ground := {} # Vector2i Kante -> Anzahl ebenerdiger Segmente (für das Straßen-Mesh)
var _lt := 0.0
## Fahrspuren (Rechtsverkehr): Fahrzeuge fahren rechts der Mittellinie, Abbiegen als Bogen.
const LANE := GRID * 0.22
const TURN_R := GRID * 0.45
const ROAD_W := GRID * 0.8 # Fahrbahnbreite (2 Spuren)

func reset() -> void:
	graph = AStar3D.new(); _ids.clear(); vload.clear(); edges.clear(); roundabouts.clear(); wide.clear(); lights.clear(); prio.clear(); ground.clear()

func snap(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x / GRID), 0, roundi(p.z / GRID))

func node_at(c: Vector3i) -> int:
	if _ids.has(c):
		return _ids[c]
	var id := _ids.size()
	_ids[c] = id
	graph.add_point(id, Vector3(c) * GRID)
	return id

func has_node_at(c: Vector3i) -> bool:
	return _ids.has(c)

## Verbindet a-b über alle Rasterpunkte dazwischen (gerade oder diagonal).
func add_road(a: Vector3i, b: Vector3i, lanes := 1) -> void:
	if a == b:
		return
	var cells: Array[Vector3i] = [a, b]
	if not lanes in CROSSFREE: cells = segment_cells(a, b)
	if lanes == 2:
		for c in cells: wide[c] = wide.get(c, 0) + 1
	if lanes == PRIORITY:
		for c in cells: prio[c] = prio.get(c, 0) + 1
	for i in range(1, cells.size()):
		var e := _edge(node_at(cells[i - 1]), node_at(cells[i]))
		edges[e] = edges.get(e, 0) + 1
		if not lanes in CROSSFREE: ground[e] = ground.get(e, 0) + 1
		graph.connect_points(e.x, e.y, true)
	network_changed.emit()

## Entfernt ein Segment; Kanten anderer Segmente bleiben erhalten.
func remove_road(a: Vector3i, b: Vector3i, lanes := 1) -> void:
	var cells: Array[Vector3i] = [a, b]
	if not lanes in CROSSFREE: cells = segment_cells(a, b)
	for d in [[2, wide], [PRIORITY, prio]]:
		if lanes != d[0]: continue
		for c in cells:
			d[1][c] = d[1].get(c, 1) - 1
			if d[1][c] <= 0: d[1].erase(c)
	for i in range(1, cells.size()):
		if not (_ids.has(cells[i - 1]) and _ids.has(cells[i])): continue
		var e := _edge(_ids[cells[i - 1]], _ids[cells[i]])
		edges[e] = edges.get(e, 1) - 1
		if not lanes in CROSSFREE:
			ground[e] = ground.get(e, 1) - 1
			if ground[e] <= 0: ground.erase(e)
		if edges[e] <= 0:
			edges.erase(e); graph.disconnect_points(e.x, e.y, true)
	network_changed.emit()

func segment_cells(a: Vector3i, b: Vector3i) -> Array[Vector3i]:
	var steps := maxi(absi(b.x - a.x), absi(b.z - a.z))
	var out: Array[Vector3i] = []
	for i in steps + 1:
		out.append(Vector3i(a.x + roundi(float(b.x - a.x) * i / maxi(steps, 1)), 0, a.z + roundi(float(b.z - a.z) * i / maxi(steps, 1))))
	return out

func _edge(x: int, y: int) -> Vector2i:
	return Vector2i(mini(x, y), maxi(x, y))

func is_road(c: Vector3i) -> bool:
	return _ids.has(c) and graph.get_point_connections(_ids[c]).size() > 0

func set_roundabout(c: Vector3i, on: bool) -> void:
	if on: roundabouts[c] = true
	else: roundabouts.erase(c)
	if _ids.has(c): add_load(Vector3(c) * GRID, 0)

func set_light(c: Vector3i, on: bool) -> void:
	if on: lights[c] = true
	else: lights.erase(c)
	if _ids.has(c): add_load(Vector3(c) * GRID, 0)

func _process(dt: float) -> void:
	_lt += dt * GameClock.speed

## Grün, wenn die Fahrtrichtung zur aktiven Achse passt (Phase 0: x, 1: z).
func light_green(dir: Vector3) -> bool:
	return int(_lt / LIGHT_CYCLE) % 2 == (0 if absf(dir.x) >= absf(dir.z) else 1)

## Prioritätsspur aktiv (nur am Event-Wochenende).
func prio_active(c: Vector3i) -> bool:
	return prio.has(c) and EventManager.is_weekend()

func route(from: Vector3i, to: Vector3i) -> PackedVector3Array:
	if not (_ids.has(from) and _ids.has(to)):
		return PackedVector3Array()
	return graph.get_point_path(_ids[from], _ids[to])

## Knotenpfad → Fahrspur: kollineare Punkte zusammengefasst (Ampelknoten bleiben), rechts versetzt, Ecken als Bögen, Wenden am Sackende.
func lane_path(p: PackedVector3Array) -> PackedVector3Array:
	if p.size() < 2: return p
	var k := PackedVector3Array([p[0]])
	for i in range(1, p.size() - 1):
		var d1 := (p[i] - k[k.size() - 1]).normalized(); var d2 := (p[i + 1] - p[i]).normalized()
		if d1.dot(d2) < 0.999 or lights.has(snap(p[i])): k.append(p[i])
	k.append(p[p.size() - 1])
	var out := PackedVector3Array()
	var n := k.size()
	for i in n:
		var din := (k[i] - k[i - 1]).normalized() if i > 0 else (k[1] - k[0]).normalized()
		var dout := (k[i + 1] - k[i]).normalized() if i < n - 1 else din
		var rin := din.cross(Vector3.UP) * LANE; var rout := dout.cross(Vector3.UP) * LANE
		var cs := din.dot(dout)
		if i == 0 or i == n - 1 or cs > 0.999:
			out.append(k[i] + rin); continue
		if cs < -0.95: # Wende
			out.append(k[i] + rin); out.append(k[i] + din * LANE); out.append(k[i] + rout); continue
		var r := minf(TURN_R, minf((k[i] - k[i - 1]).length(), (k[i + 1] - k[i]).length()) * 0.45)
		var ctrl := k[i] + (rin + rout) / (1.0 + cs)
		var a := ctrl - din * r; var b := ctrl + dout * r
		for j in 5:
			var t := j / 4.0
			out.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
	return out

## Grad eines Knotens im ebenerdigen Netz (Kreuzung ab 3).
func degree(c: Vector3i) -> int:
	if not _ids.has(c): return 0
	var id: int = _ids[c]
	var n := 0
	for o in graph.get_point_connections(id): if ground.has(_edge(id, o)): n += 1
	return n

func add_load(pos: Vector3, d: int) -> void:
	var c := snap(pos)
	if not _ids.has(c):
		return
	var id: int = _ids[c]
	vload[id] = maxi(0, vload.get(id, 0) + d)
	graph.set_point_weight_scale(id, 1.0 + 0.5 * vload[id] * _factor(c))

## Effektive Last (Kreisverkehr entschärft Knoten).
func congestion(pos: Vector3) -> int:
	var c := snap(pos)
	var l: int = vload.get(_ids.get(c, -1), 0)
	return int(l * _factor(c))

func _factor(c: Vector3i) -> float:
	return (0.4 if roundabouts.has(c) else (0.6 if lights.has(c) else 1.0)) * (0.5 if wide.has(c) else 1.0)
