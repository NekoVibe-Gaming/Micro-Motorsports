extends Node3D
## Nur aktiv wenn enabled (Toolbar/R). Linksklick: Start setzen, zweiter Klick: Straße bauen (Kette). Rechtsklick: Abbrechen.
const COST_PER_TILE := 10
@export var camera: Camera3D
var enabled := true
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
		if _start == null:
			_start = c
		elif c != _start:
			build(_start, c)
			_start = c

## Baut Straße a→b mit Mesh, falls bezahlbar.
func build(a: Vector3i, b: Vector3i) -> bool:
	var cost := maxi(absi(b.x - a.x), absi(b.z - a.z)) * COST_PER_TILE
	if not Economy.can_pay(cost):
		return false
	Economy.add(-cost)
	var m := MeshInstance3D.new(); m.mesh = BoxMesh.new(); m.material_override = _mat
	var line := MeshInstance3D.new(); line.mesh = BoxMesh.new(); line.material_override = Art.mat(Art.PAL.line)
	m.add_child(line); add_child(m); m.add_to_group("road")
	_place_segment(m, a, b)
	TrafficSim.add_road(a, b)
	return true

func _place_segment(m: MeshInstance3D, a: Vector3i, b: Vector3i) -> void:
	var pa := Vector3(a) * TrafficSim.GRID
	var pb := Vector3(b) * TrafficSim.GRID
	var dist := pa.distance_to(pb)
	(m.mesh as BoxMesh).size = Vector3(2.5, 0.1, dist + 2.5)
	if m.get_child_count() > 0: # Mittellinie
		(m.get_child(0).mesh as BoxMesh).size = Vector3(0.14, 0.02, dist); m.get_child(0).position.y = 0.06
	m.position = (pa + pb) / 2.0
	m.look_at_from_position(m.position, pb, Vector3.UP)
