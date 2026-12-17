extends Node
## Straßengraph auf Rasterpunkten. Stau: Punkt-Gewicht steigt mit Fahrzeuglast.
signal network_changed
const GRID := 4.0
var graph := AStar3D.new()
var _ids := {} # Vector3i -> id
var vload := {} # id -> Fahrzeuge in der Nähe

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
func add_road(a: Vector3i, b: Vector3i) -> void:
	var steps := maxi(absi(b.x - a.x), absi(b.z - a.z))
	if steps == 0:
		return
	var prev := node_at(a)
	for i in range(1, steps + 1):
		var c := Vector3i(a.x + roundi(float(b.x - a.x) * i / steps), 0, a.z + roundi(float(b.z - a.z) * i / steps))
		var id := node_at(c)
		graph.connect_points(prev, id, true)
		prev = id
	network_changed.emit()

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
	graph.set_point_weight_scale(id, 1.0 + 0.5 * vload[id])

func congestion(pos: Vector3) -> int:
	var c := snap(pos)
	return vload.get(_ids.get(c, -1), 0)
