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
	occ.clear(); jocc.clear(); wait.clear(); _want.clear()

func find_path(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	if not (GridManager.is_road(a) and GridManager.is_road(b)): return []
	return astar.get_id_path(a, b)

func connected(a: Vector2i, b: Vector2i) -> bool:
	return a == b or find_path(a, b).size() > 0

## Reservierungsschlüssel: normale Zelle je Fahrtrichtung (z = 0..3); Kreuzung (≥3 Arme) je Fahrbeziehung
## z = 4 + Einfahrt*4 + Ausfahrt. Gleichzeitig dürfen nur Fahrbeziehungen fahren, deren Spuren sich nicht berühren.
func key(c: Vector2i, dir: int, din := -1) -> Vector3i:
	var m := GridManager.mask(c)
	var arms := (m & 1) + (m >> 1 & 1) + (m >> 2 & 1) + (m >> 3 & 1)
	if arms < 3 and not _bend(c): return Vector3i(c.x, c.y, dir) # Kurven wie Kreuzungen: Begegnung nur, wenn die Spuren Platz haben
	return Vector3i(c.x, c.y, 4 + (din if din >= 0 else dir) * 4 + dir)

## Kurve direkt neben einer weiteren Kurve (Treppen-/S-Strecke): zu eng für Begegnungsverkehr → wie Kreuzung, exklusiv.
func sbend(c: Vector2i) -> bool:
	if not _bend(c): return false
	var m := GridManager.mask(c)
	for i in 4:
		if m & (1 << i) and _bend(c + GridManager.DIRS[i]): return true
	return false

func _bend(c: Vector2i) -> bool:
	var m := GridManager.mask(c)
	return m in [3, 6, 12, 9]

var jocc: Dictionary = {} ## Vector2i -> Array[[Node, Fahrbeziehung]]
var _conf: Dictionary = {}

## Spur einer Fahrbeziehung im Zellraster (lokal, Zellmitte = 0), wie RoadAgent sie fährt.
func _lane(mv: int) -> Array:
	var di: Vector2 = Vector2(GridManager.DIRS[mv / 4]); var do: Vector2 = Vector2(GridManager.DIRS[mv % 4])
	var h := GridManager.CELL * 0.5
	var a := -di * h; var b := do * h
	var out := []
	for i in 17:
		var t := i / 16.0
		var p3 := RoadAgent.curve(Vector3(a.x, 0, a.y), Vector3.ZERO, Vector3(b.x, 0, b.y), t)
		var q3 := RoadAgent.curve(Vector3(a.x, 0, a.y), Vector3.ZERO, Vector3(b.x, 0, b.y), minf(t + 0.02, 1.0)) - RoadAgent.curve(Vector3(a.x, 0, a.y), Vector3.ZERO, Vector3(b.x, 0, b.y), maxf(t - 0.02, 0.0))
		var tan := Vector2(q3.x, q3.z).normalized()
		out.append([Vector2(p3.x, p3.z) + Vector2(-tan.y, tan.x) * RoadAgent.LANE, tan])
	return out

const CAR_HALF := Vector2(1.8, 0.8) ## halbe Fahrzeuglänge/-breite inkl. Sicherheitsabstand

## Überlappen zwei Rechtecke (Mitte, Fahrtrichtung, halbe Maße)? Trennachsen-Test.
static func obb_hit(pa: Vector2, fa: Vector2, pb: Vector2, fb: Vector2, h: Vector2) -> bool:
	var axes := [fa, Vector2(-fa.y, fa.x), fb, Vector2(-fb.y, fb.x)]
	var d := pb - pa
	for ax: Vector2 in axes:
		var ra := h.x * absf(fa.dot(ax)) + h.y * absf(Vector2(-fa.y, fa.x).dot(ax))
		var rb := h.x * absf(fb.dot(ax)) + h.y * absf(Vector2(-fb.y, fb.x).dot(ax))
		if absf(d.dot(ax)) > ra + rb: return false
	return true

## Wie obb_hit, aber mit eigenen halben Maßen je Rechteck.
static func obb_hit2(pa: Vector2, fa: Vector2, ha: Vector2, pb: Vector2, fb: Vector2, hb: Vector2) -> bool:
	var ra := Vector2(-fa.y, fa.x); var rb := Vector2(-fb.y, fb.x)
	var d := pb - pa
	for ax: Vector2 in [fa, ra, fb, rb]:
		var ea := ha.x * absf(fa.dot(ax)) + ha.y * absf(ra.dot(ax))
		var eb := hb.x * absf(fb.dot(ax)) + hb.y * absf(rb.dot(ax))
		if absf(d.dot(ax)) > ea + eb + 0.05: return false
	return true

func conflict(m1: int, m2: int) -> bool:
	var id := m1 * 16 + m2
	if _conf.has(id): return _conf[id]
	var res := false
	var l1 := _lane(m1); var l2 := _lane(m2)
	for p in l1:
		for q in l2:
			if obb_hit(p[0], p[1], q[0], q[1], CAR_HALF): res = true; break
		if res: break
	_conf[id] = res; _conf[m2 * 16 + m1] = res
	return res

func try_reserve(k: Vector3i, who: Node) -> bool:
	if not is_free(k, who): return false
	if k.z >= 4:
		var c := Vector2i(k.x, k.y)
		if not jocc.has(c): jocc[c] = []
		jocc[c].append([who, k.z - 4])
		return true
	occ[k] = who
	return true

func is_free(k: Vector3i, who: Node) -> bool:
	if k.z >= 4:
		var es: Array = jocc.get(Vector2i(k.x, k.y), [])
		for e in es.duplicate():
			if not is_instance_valid(e[0]): es.erase(e); continue
			if e[0] != who and (conflict(e[1], k.z - 4) or sbend(Vector2i(k.x, k.y))): return false
		return true
	var h = occ.get(k)
	return h == null or h == who or not is_instance_valid(h)

func holder(k: Vector3i) -> Node:
	if k.z < 4: return occ.get(k)
	for e in jocc.get(Vector2i(k.x, k.y), []):
		if is_instance_valid(e[0]) and (conflict(e[1], k.z - 4) or sbend(Vector2i(k.x, k.y))): return e[0]
	return null

func release(k: Vector3i, who: Node) -> void:
	if k.z >= 4:
		var c := Vector2i(k.x, k.y)
		var es: Array = jocc.get(c, [])
		for e in es.duplicate():
			if e[0] == who and e[1] == k.z - 4: es.erase(e)
		if es.is_empty(): jocc.erase(c)
		return
	if occ.get(k) == who: occ.erase(k)

var _want := {} ## Kreuzung -> [Agent, Frame, Wartezeit, Fahrbeziehung]

func want(k: Vector3i, who: Node, waited: float, blocker: Node = null) -> void:
	var c := Vector2i(k.x, k.y)
	var e: Array = _want.get(c, [])
	if e.is_empty() or e[0] == who or not _fresh(e) or float(e[2]) < waited: _want[c] = [who, Engine.get_process_frames(), waited, k.z - 4, blocker]

func unwant(k: Vector3i, who: Node) -> void:
	var c := Vector2i(k.x, k.y)
	var e: Array = _want.get(c, [])
	if not e.is_empty() and e[0] == who: _want.erase(c)

func _fresh(e: Array) -> bool:
	return is_instance_valid(e[0]) and Engine.get_process_frames() - int(e[1]) <= 3

## Ein anderer, länger Wartender mit kreuzender Fahrbeziehung hat Vorrang an dieser Kreuzung.
func priority_other(k: Vector3i, who: Node) -> bool:
	var e: Array = _want.get(Vector2i(k.x, k.y), [])
	if e.is_empty() or e[0] == who or not _fresh(e) or not conflict(e[3], k.z - 4): return false
	# Vorrang nur, wenn der Wartende bloß auf fließenden Verkehr wartet – steht sein Blocker selbst, bringt Vorrang nichts (keine Zyklen)
	var b = e[4]
	return b == null or not is_instance_valid(b) or float(b.get("_waited")) < 0.5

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
