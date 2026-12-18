extends Node
## AStarGrid2D über Straßenzellen. Belegung je Zelle/Richtung für Stau, Stau-Gewichte fürs Routing.
signal network_changed
var astar := AStarGrid2D.new()
var occ: Dictionary = {} ## Vector3i(x, y, dir) -> Node (Kreuzungen: dir = 4)
var wait: Dictionary = {} ## Vector2i -> Sekunden Wartezeit (Stau-Last)
var _t := 0.0

func _ready() -> void:
	reset()
	GridManager.road_changed.connect(func(c: Vector2i, added: bool):
		astar.set_point_solid(c, not added)
		network_changed.emit())

func reset() -> void:
	astar.region = Rect2i(Vector2i.ZERO, GridManager.SIZE)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.update()
	astar.fill_solid_region(astar.region, true)
	occ.clear(); wait.clear()

func find_path(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	if not (GridManager.is_road(a) and GridManager.is_road(b)): return []
	return astar.get_id_path(a, b)

func connected(a: Vector2i, b: Vector2i) -> bool:
	return a == b or find_path(a, b).size() > 0

## Reservierungsschlüssel: Kreuzungen (≥3 Arme) als Ganzes, sonst je Fahrtrichtung.
func key(c: Vector2i, dir: int) -> Vector3i:
	var m := GridManager.mask(c)
	var arms := (m & 1) + (m >> 1 & 1) + (m >> 2 & 1) + (m >> 3 & 1)
	return Vector3i(c.x, c.y, 4 if arms >= 3 else dir)

func try_reserve(k: Vector3i, who: Node) -> bool:
	var h = occ.get(k)
	if h != null and h != who and is_instance_valid(h): return false
	occ[k] = who
	return true

func release(k: Vector3i, who: Node) -> void:
	if occ.get(k) == who: occ.erase(k)

func add_wait(c: Vector2i, dt: float) -> void:
	wait[c] = wait.get(c, 0.0) + dt

func _process(dt: float) -> void:
	_t += dt
	if _t < 1.0: return
	_t = 0.0
	# Stau-Last abklingen lassen → Routing meidet volle Zellen
	for c in wait.keys():
		var w: float = wait[c] * 0.6
		if w < 0.05: wait.erase(c); w = 0.0
		else: wait[c] = w
		if GridManager.is_road(c): astar.set_point_weight_scale(c, 1.0 + minf(w, 8.0))
