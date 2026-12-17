extends Node3D
## Nur aktiv wenn enabled. mode "road": Linksklick Start, zweiter Klick baut (Kette), Rechtsklick abbrechen.
## mode "demolish": Klick auf Segment reißt ab (50 % zurück). mode "roundabout": Klick auf Straßenknoten.
## mode "expressway": wie road, 2 Spuren (Tier 3). mode "place:<kind>": Gebäude setzen (Tier 2/3).
const COST_PER_TILE := 10
const EXPRESS_PER_TILE := 25
const ROUNDABOUT_COST := 150
@export var camera: Camera3D
var enabled := true
var mode := "road"
var segments: Array[Dictionary] = [] # {a, b, mesh, lanes, cost}
var rbs := {} # Vector3i -> Mesh
var _start = null # Vector3i oder null
var _mat: Material
var _ghost := MeshInstance3D.new()

func _ready() -> void:
	_mat = Art.mat(Art.PAL.asphalt)
	_ghost.mesh = BoxMesh.new()
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(1, 1, 1, 0.4)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost.material_override = gm
	_ghost.visible = false
	add_child(_ghost)

func _mouse_cell():
	var mp := get_viewport().get_mouse_position()
	var hit = Plane.PLANE_XZ.intersects_ray(camera.project_ray_origin(mp), camera.project_ray_normal(mp))
	return null if hit == null else TrafficSim.snap(hit)

func _process(_dt: float) -> void:
	var c = _mouse_cell()
	if not enabled: _start = null
	if mode != "road" and mode != "expressway": _start = null
	_ghost.visible = _start != null and c != null and c != _start
	if _ghost.visible:
		_place_segment(_ghost, _start, c)

func _unhandled_input(e: InputEvent) -> void:
	if not (enabled and e is InputEventMouseButton and e.pressed):
		return
	if e.button_index == MOUSE_BUTTON_RIGHT:
		_start = null
	elif e.button_index == MOUSE_BUTTON_LEFT:
		var c = _mouse_cell()
		if c == null:
			return
		if mode == "demolish":
			demolish_at(c); return
		if mode == "roundabout":
			place_roundabout(c); return
		if mode.begins_with("place:"):
			get_parent().place_building(mode.substr(6), c); return
		if _start == null:
			_start = c
		elif c != _start:
			build(_start, c, false, 2 if mode == "expressway" else 1)
			_start = c

## Baukosten: Kacheln × Preis × Regionsfaktor (Gebirge = Tunnel ×2). -1 = gesperrte Region.
func cost_of(a: Vector3i, b: Vector3i, lanes := 1) -> int:
	var cost := 0
	var cells := TrafficSim.segment_cells(a, b)
	for i in cells.size():
		if not Progress.is_open(cells[i]): return -1
		if i > 0: cost += (EXPRESS_PER_TILE if lanes > 1 else COST_PER_TILE) * Progress.cost_mult(cells[i])
	return cost

## Baut Straße a→b mit Mesh, falls bezahlbar und Region frei.
func build(a: Vector3i, b: Vector3i, free := false, lanes := 1) -> bool:
	if lanes > 1 and not (free or Progress.has("expressway")): return false
	var cost := cost_of(a, b, lanes)
	if a == b or cost < 0 or not (free or Economy.can_pay(cost)):
		return false
	if not free: Economy.add(-cost)
	var m := MeshInstance3D.new(); m.mesh = BoxMesh.new(); m.material_override = _mat
	m.add_child(_line(0.0)); add_child(m); m.add_to_group("road")
	if lanes > 1: m.add_child(_line(-1.2)); m.add_child(_line(1.2))
	_place_segment(m, a, b, lanes)
	TrafficSim.add_road(a, b, lanes)
	segments.append({"a": a, "b": b, "mesh": m, "lanes": lanes, "cost": cost})
	return true

func _line(x: float) -> MeshInstance3D:
	var l := MeshInstance3D.new(); l.mesh = BoxMesh.new(); l.material_override = Art.mat(Art.PAL.line); l.position.x = x
	return l

static func _len(a: Vector3i, b: Vector3i) -> int:
	return maxi(absi(b.x - a.x), absi(b.z - a.z))

## Reißt das Segment ab, das Zelle c am nächsten liegt (Erstattung 50 %).
func demolish_at(c: Vector3i) -> bool:
	var p := Vector2(c.x, c.z)
	var best := -1; var bd := 0.6
	for i in segments.size():
		var s: Dictionary = segments[i]
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(s.a.x, s.a.z), Vector2(s.b.x, s.b.z)))
		if d < bd: bd = d; best = i
	if best < 0:
		return false
	var s: Dictionary = segments.pop_at(best)
	s.mesh.queue_free()
	TrafficSim.remove_road(s.a, s.b, s.lanes)
	Economy.add(s.cost / 2)
	for r in rbs.keys():
		if not TrafficSim.is_road(r): _remove_rb(r)
	return true

func place_roundabout(c: Vector3i, free := false) -> bool:
	if rbs.has(c) or not TrafficSim.is_road(c) or not (free or (Progress.has("roundabout") and Economy.can_pay(ROUNDABOUT_COST))):
		return false
	if not free: Economy.add(-ROUNDABOUT_COST)
	var m := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = 2.4; cm.bottom_radius = 2.4; cm.height = 0.12; cm.radial_segments = 16; cm.rings = 1; m.mesh = cm
	m.material_override = _mat; m.position = Vector3(c) * TrafficSim.GRID + Vector3.UP * 0.01
	var isl := MeshInstance3D.new(); var im := CylinderMesh.new()
	im.top_radius = 1.1; im.bottom_radius = 1.2; im.height = 0.3; im.radial_segments = 12; im.rings = 1; isl.mesh = im
	isl.material_override = Art.mat(Art.PAL.grass_dark); isl.position.y = 0.1; m.add_child(isl)
	add_child(m); rbs[c] = m
	TrafficSim.set_roundabout(c, true)
	return true

func _remove_rb(c: Vector3i) -> void:
	rbs[c].queue_free(); rbs.erase(c); TrafficSim.set_roundabout(c, false)

## Für SaveSystem.
func to_data() -> Dictionary:
	return {"roads": segments.map(func(s): return [s.a.x, s.a.z, s.b.x, s.b.z, s.lanes]),
		"roundabouts": rbs.keys().map(func(c): return [c.x, c.z])}

func from_data(d: Dictionary) -> void:
	for r in d.get("roads", []): build(Vector3i(r[0], 0, r[1]), Vector3i(r[2], 0, r[3]), true, int(r[4]) if r.size() > 4 else 1)
	for r in d.get("roundabouts", []): place_roundabout(Vector3i(r[0], 0, r[1]), true)

func clear() -> void:
	for s in segments: s.mesh.queue_free(); TrafficSim.remove_road(s.a, s.b, s.lanes)
	segments.clear()
	for r in rbs.keys(): _remove_rb(r)

func _place_segment(m: MeshInstance3D, a: Vector3i, b: Vector3i, lanes := 1) -> void:
	var pa := Vector3(a) * TrafficSim.GRID
	var pb := Vector3(b) * TrafficSim.GRID
	var dist := pa.distance_to(pb)
	(m.mesh as BoxMesh).size = Vector3(2.5 if lanes == 1 else 3.4, 0.1, dist + 2.5)
	for l in m.get_children(): # Mittellinie(n)
		(l.mesh as BoxMesh).size = Vector3(0.14, 0.02, dist); l.position.y = 0.06
	m.position = (pa + pb) / 2.0
	m.look_at_from_position(m.position, pb, Vector3.UP)
