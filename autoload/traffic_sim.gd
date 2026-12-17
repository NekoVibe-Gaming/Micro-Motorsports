extends Node
## Straßengraph auf Rasterpunkten. Stau: Punkt-Gewicht steigt mit Fahrzeuglast.
signal network_changed
const GRID := 4.0
const OVERPASS := 3 # "lanes"-Code: Überführung verbindet nur ihre Endpunkte (kreuzt andere Straßen ohne Knoten)
var graph := AStar3D.new()
var _ids := {} # Vector3i -> id
var vload := {} # id -> Fahrzeuge in der Nähe
var edges := {} # Vector2i(min,max id) -> Anzahl Segmente, die diese Kante nutzen
var roundabouts := {} # Vector3i -> true; Kreisverkehr: Last zählt nur 40 %
var wide := {} # Vector3i -> Anzahl Schnellstraßen-Segmente (2 Spuren: Last zählt 50 %)

func reset() -> void:
	graph = AStar3D.new(); _ids.clear(); vload.clear(); edges.clear(); roundabouts.clear(); wide.clear()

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
	if lanes != OVERPASS: cells = segment_cells(a, b)
	if lanes == 2:
		for c in cells: wide[c] = wide.get(c, 0) + 1
	for i in range(1, cells.size()):
		var e := _edge(node_at(cells[i - 1]), node_at(cells[i]))
		edges[e] = edges.get(e, 0) + 1
		graph.connect_points(e.x, e.y, true)
	network_changed.emit()

## Entfernt ein Segment; Kanten anderer Segmente bleiben erhalten.
func remove_road(a: Vector3i, b: Vector3i, lanes := 1) -> void:
	var cells: Array[Vector3i] = [a, b]
	if lanes != OVERPASS: cells = segment_cells(a, b)
	if lanes == 2:
		for c in cells:
			wide[c] = wide.get(c, 1) - 1
			if wide[c] <= 0: wide.erase(c)
	for i in range(1, cells.size()):
		if not (_ids.has(cells[i - 1]) and _ids.has(cells[i])): continue
		var e := _edge(_ids[cells[i - 1]], _ids[cells[i]])
		edges[e] = edges.get(e, 1) - 1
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

func route(from: Vector3i, to: Vector3i) -> PackedVector3Array:
	if not (_ids.has(from) and _ids.has(to)):
		return PackedVector3Array()
	return graph.get_point_path(_ids[from], _ids[to])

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
	return (0.4 if roundabouts.has(c) else 1.0) * (0.5 if wide.has(c) else 1.0)
