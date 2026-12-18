extends Node
## Daten-Raster (Vector2i) auf der XZ-Ebene. Straßen, Gebäude-Flächen, Deko. Keine Darstellung.
signal road_changed(cell: Vector2i, added: bool)
signal site_added(site: Node3D)
const CELL := 4.0
const SIZE := Vector2i(56, 40)
const ROAD_COST := 10
var roads: Dictionary = {} ## Vector2i -> bool (true = fest, nicht abreißbar)
var blocked: Dictionary = {} ## Vector2i -> Node (Gebäude/Strecken)
var deco: Dictionary = {} ## Vector2i -> Node3D (Bäume etc., weicht Straßen)
var sites: Array[Node3D] = []

func reset() -> void:
	roads.clear(); blocked.clear(); deco.clear(); sites.clear()

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < SIZE.x and c.y < SIZE.y

func to_world(c: Vector2i) -> Vector3:
	return Vector3((c.x - SIZE.x * 0.5 + 0.5) * CELL, 0.0, (c.y - SIZE.y * 0.5 + 0.5) * CELL)

func to_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL + SIZE.x * 0.5), floori(p.z / CELL + SIZE.y * 0.5))

func is_road(c: Vector2i) -> bool:
	return roads.has(c)

func can_place_road(c: Vector2i) -> bool:
	return in_bounds(c) and not roads.has(c) and not blocked.has(c)

func place_road(c: Vector2i, fixed := false) -> bool:
	if not can_place_road(c): return false
	roads[c] = fixed
	if deco.has(c):
		var d: Node3D = deco[c]; deco.erase(c)
		if is_instance_valid(d): d.queue_free()
	road_changed.emit(c, true)
	return true

func remove_road(c: Vector2i) -> bool:
	if not roads.has(c) or roads[c]: return false
	roads.erase(c)
	road_changed.emit(c, false)
	return true

## Bitmaske der Nachbarstraßen: 1=N(-y) 2=O(+x) 4=S(+y) 8=W(-x)
func mask(c: Vector2i) -> int:
	var m := 0
	for i in 4:
		if roads.has(c + DIRS[i]): m |= 1 << i
	return m
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

func area_free(r: Rect2i) -> bool:
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			var c := Vector2i(x, y)
			if not in_bounds(c) or blocked.has(c) or roads.has(c): return false
	return true

func occupy(r: Rect2i, site: Node3D) -> void:
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			var c := Vector2i(x, y)
			blocked[c] = site
			if deco.has(c): deco[c].queue_free(); deco.erase(c)

func add_site(s: Node3D) -> void:
	sites.append(s); site_added.emit(s)

func add_deco(c: Vector2i, n: Node3D) -> bool:
	if not in_bounds(c) or deco.has(c) or roads.has(c) or blocked.has(c): return false
	deco[c] = n
	return true
