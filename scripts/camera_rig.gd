extends Node3D
## WASD/Pfeile = Pan, Q/E oder Mitteltaste ziehen = Drehen, Mausrad = Zoom (weich). Tilt-Shift via DOF.
@export var pan_speed := 30.0
@onready var cam: Camera3D = $Camera3D
var zoom := 140.0
var _zoom_target := 140.0
var _drag := false
var follow: Node3D ## Follow-Cam: Ziel (Fahrzeug); Schwenken löst
signal follow_changed(target: Node3D)
var bounds := Rect2(-120, -90, 240, 180)

func follow_target(t: Node3D) -> void:
	follow = t
	if t: _zoom_target = 34.0
	follow_changed.emit(t)

func _ready() -> void:
	cam.fov = 32.0; cam.far = 3000.0
	var a := CameraAttributesPractical.new()
	a.dof_blur_far_enabled = true; a.dof_blur_near_enabled = false; a.dof_blur_amount = 0.012
	cam.attributes = a
	_apply()

func _process(dt: float) -> void:
	var v := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	v += Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
	if follow != null and not is_instance_valid(follow): follow_target(null)
	if v.length() > 0.1 and follow: follow_target(null)
	if follow:
		global_position = global_position.lerp(Vector3(follow.global_position.x, 0, follow.global_position.z), minf(1.0, dt * 4.0))
	translate(Vector3(v.x, 0, v.y) * pan_speed * dt * zoom / 30.0)
	position.x = clampf(position.x, bounds.position.x, bounds.end.x); position.z = clampf(position.z, bounds.position.y, bounds.end.y)
	if Input.is_action_pressed("cam_rot_l"): rotate_y(dt * 1.5)
	if Input.is_action_pressed("cam_rot_r"): rotate_y(-dt * 1.5)
	zoom = lerpf(zoom, _zoom_target, minf(1.0, dt * 10.0))
	_apply()

func _apply() -> void:
	# Nah = flacher Blick, fern = steiler (Diorama-Gefühl)
	var pitch := lerpf(0.5, 1.25, pow(clampf((zoom - 14.0) / 260.0, 0.0, 1.0), 0.75))
	cam.position = Vector3(0, zoom * pitch * 1.2, zoom * 1.1)
	cam.look_at(global_position)
	var d := cam.position.length()
	var a := cam.attributes as CameraAttributesPractical
	a.dof_blur_far_distance = d * 2.2; a.dof_blur_far_transition = d * 0.8
	a.dof_blur_near_distance = d * 0.55; a.dof_blur_near_transition = d * 0.3

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_MIDDLE: _drag = e.pressed
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom_target = maxf(14.0, _zoom_target * 0.88)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom_target = minf(300.0, _zoom_target * 1.12)
	elif e is InputEventMouseMotion and _drag:
		rotate_y(-e.relative.x * 0.006)
