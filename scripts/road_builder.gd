extends Node3D
## Linksklick: Start setzen, zweiter Klick: Straße bauen (Kette). Rechtsklick: Abbrechen.
const COST_PER_TILE := 10
@export var camera: Camera3D
var _start = null # Vector3i oder null
var _mat := StandardMaterial3D.new()
var _ghost := MeshInstance3D.new()

func _ready() -> void:
	_mat.albedo_color = Color(0.35, 0.36, 0.4)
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
	_ghost.visible = _start != null and c != null and c != _start
	if _ghost.visible:
		_place_segment(_ghost, _start, c)

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed):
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
			var tiles := maxi(absi(c.x - _start.x), absi(c.z - _start.z))
			if Economy.can_pay(tiles * COST_PER_TILE):
				Economy.add(-tiles * COST_PER_TILE)
				var m := MeshInstance3D.new()
				m.mesh = BoxMesh.new()
				m.material_override = _mat
				add_child(m)
				_place_segment(m, _start, c)
				TrafficSim.add_road(_start, c)
			_start = c

func _place_segment(m: MeshInstance3D, a: Vector3i, b: Vector3i) -> void:
	var pa := Vector3(a) * TrafficSim.GRID
	var pb := Vector3(b) * TrafficSim.GRID
	var dist := pa.distance_to(pb)
	(m.mesh as BoxMesh).size = Vector3(2.5, 0.1, dist + 2.5)
	m.position = (pa + pb) / 2.0
	m.look_at_from_position(m.position, pb, Vector3.UP)
