extends Node
## Fahrzeuge auf den Fahrspuren: Abstandshaltung (Stau-Schlangen), Kurvenbremsen, Kreuzungsvorrang.
## Jedes Fahrzeug fährt eine vorab berechnete Route (Roads.route_pts) und meldet Ankunft per Callable.
const SPEED := 14.0 # m/s (~50 km/h)
const GAP := 7.5
const BUCKET := 10.0
var vehicles: Array = []
var root: Node3D # Eltern-Node (Welt)
var _grid := {}
var _load_t := 0.0

class Veh:
	extends Node3D
	var pts: PackedVector3Array
	var cum: PackedFloat32Array
	var marks: Array
	var mi := 0 # aktueller Markenindex
	var d := 0.0
	var v := 0.0
	var kind := "car"
	var edge := -1
	var on_arrive: Callable
	var data := {}
	var wait := 0.0
	var seg := 0
	var length := 4.5

func reset() -> void:
	for v in vehicles: if is_instance_valid(v): v.queue_free()
	vehicles.clear()

## Startet ein Fahrzeug von Knoten s nach t. Gibt null zurück, wenn keine Verbindung besteht.
func spawn(s: int, t: int, kind: String, col: Color, accent: Color, on_arrive: Callable, data := {}) -> Veh:
	var steps := Roads.path(s, t)
	if steps.is_empty() or root == null: return null
	var rp := Roads.route_pts(steps)
	var v := Veh.new()
	v.pts = rp.pts; v.marks = rp.marks; v.kind = kind; v.on_arrive = on_arrive; v.data = data
	v.length = {"car": 4.5, "van": 5.0, "truck": 8.5, "transporter": 10.0}.get(kind, 4.5)
	v.cum = PackedFloat32Array([0.0])
	for i in range(1, v.pts.size()): v.cum.append(v.cum[i - 1] + v.pts[i - 1].distance_to(v.pts[i]))
	var mi := MeshInstance3D.new(); mi.mesh = Art.road_vehicle(kind, col, accent); mi.material_override = Art.paint()
	v.add_child(mi)
	root.add_child(v)
	v.position = v.pts[0]
	if v.pts.size() > 1: v.look_at(v.pts[1], Vector3.UP)
	vehicles.append(v)
	_enter(v)
	return v

func _enter(v: Veh) -> void:
	var e := -1
	while v.mi < v.marks.size() and v.marks[v.mi][0] <= v.seg:
		e = v.marks[v.mi][1]; v.mi += 1
	if v.mi > 0: e = v.marks[v.mi - 1][1]
	if e == v.edge: return
	if Roads.edges.has(v.edge): Roads.edges[v.edge].load = maxi(0, Roads.edges[v.edge].load - 1)
	v.edge = e
	if Roads.edges.has(e): Roads.edges[e].load += 1

func _process(dt: float) -> void:
	var gdt := dt * GameClock.speed
	if gdt <= 0: return
	_grid.clear()
	for v in vehicles:
		var b := Vector2i(floori(v.position.x / BUCKET), floori(v.position.z / BUCKET))
		if not _grid.has(b): _grid[b] = []
		_grid[b].append(v)
	var done := []
	for v in vehicles:
		var gap := _gap(v)
		var target := SPEED * _curve_factor(v)
		if gap < 60.0: target = minf(target, maxf(0.0, (gap - GAP) * 1.2))
		if target < 0.3: v.wait += gdt
		else: v.wait = 0.0
		if v.wait > 6.0: target = 3.0 # Verklemmung auflösen
		v.v = move_toward(v.v, target, (9.0 if target < v.v else 4.0) * gdt)
		v.d += v.v * gdt
		var end: float = v.cum[v.cum.size() - 1]
		if v.d >= end:
			done.append(v); continue
		while v.seg < v.cum.size() - 2 and v.cum[v.seg + 1] < v.d: v.seg += 1
		_enter(v)
		var f: float = (v.d - v.cum[v.seg]) / maxf(v.cum[v.seg + 1] - v.cum[v.seg], 0.001)
		var p: Vector3 = v.pts[v.seg].lerp(v.pts[v.seg + 1], f)
		var ahead := _at(v, v.d + 2.5)
		v.position = p
		if ahead.distance_to(p) > 0.05:
			var tb := Transform3D().looking_at(ahead - p, Vector3.UP).basis
			v.basis = v.basis.slerp(tb.orthonormalized(), minf(1.0, gdt * 8.0)).orthonormalized()
	for v in done: _arrive(v)
	_load_t -= gdt
	if _load_t <= 0: _load_t = 2.0; _recount()

func _arrive(v: Veh) -> void:
	vehicles.erase(v)
	if Roads.edges.has(v.edge): Roads.edges[v.edge].load = maxi(0, Roads.edges[v.edge].load - 1)
	if v.on_arrive.is_valid(): v.on_arrive.call(v.data)
	v.queue_free()

func _recount() -> void:
	for e in Roads.edges: Roads.edges[e].load = 0
	for v in vehicles:
		if Roads.edges.has(v.edge): Roads.edges[v.edge].load += 1

func _at(v: Veh, d: float) -> Vector3:
	var i := v.seg
	while i < v.cum.size() - 2 and v.cum[i + 1] < d: i += 1
	var f: float = clampf((d - v.cum[i]) / maxf(v.cum[i + 1] - v.cum[i], 0.001), 0.0, 1.0)
	return v.pts[i].lerp(v.pts[i + 1], f)

## Langsamer in Kurven: Richtungsänderung auf den nächsten 12 m.
func _curve_factor(v: Veh) -> float:
	var p0 := _at(v, v.d); var p1 := _at(v, v.d + 6.0); var p2 := _at(v, v.d + 12.0)
	var a := (p1 - p0); var b := (p2 - p1)
	if a.length() < 0.1 or b.length() < 0.1: return 0.5
	var ang := a.angle_to(b)
	return clampf(1.0 - ang * 1.1, 0.35, 1.0)

## Abstand zum nächsten Fahrzeug voraus in derselben Fahrtrichtung (oder querendes in der Kreuzung).
func _gap(v: Veh) -> float:
	var fw := -v.basis.z
	var best := 100.0
	var b := Vector2i(floori(v.position.x / BUCKET), floori(v.position.z / BUCKET))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for o in _grid.get(b + Vector2i(dx, dz), []):
				if o == v: continue
				var rel: Vector3 = o.position - v.position; rel.y = 0
				var dist := rel.length()
				if dist > 25.0 or dist < 0.01: continue
				var along := rel.dot(fw)
				if along <= 0.5: continue
				var lat := absf(rel.cross(fw).y)
				var ofw: Vector3 = -o.basis.z
				var same := ofw.dot(fw) > 0.3
				if same and lat < 1.6: best = minf(best, along - (o.length - 4.5) * 0.5)
				elif not same and ofw.dot(fw) > -0.6 and lat < 2.2 and along < 9.0 and o.v > 0.5: best = minf(best, along) # Querverkehr in Kreuzung
	return best

## Anzahl wartender Fahrzeuge (Stau-Anzeige).
func jammed() -> int:
	var n := 0
	for v in vehicles: if v.v < 1.0: n += 1
	return n
