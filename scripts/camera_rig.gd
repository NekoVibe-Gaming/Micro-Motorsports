extends Node3D
## WASD/Pfeile = Pan, Q/E oder Mitteltaste ziehen = Drehen, Mausrad = Zoom (weich). Tilt-Shift via DOF.
@export var pan_speed := 30.0
@onready var cam: Camera3D = $Camera3D
var zoom := 40.0
var _zoom_target := 40.0
var _drag := false

func _ready() -> void:
	cam.fov = 40.0
	var a := CameraAttributesPractical.new()
	a.dof_blur_far_enabled = true; a.dof_blur_near_enabled = true; a.dof_blur_amount = 0.06
	cam.attributes = a
	_apply()

func _process(dt: float) -> void:
	var v := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_key_pressed(KEY_A): v.x -= 1
	if Input.is_key_pressed(KEY_D): v.x += 1
	if Input.is_key_pressed(KEY_W): v.y -= 1
	if Input.is_key_pressed(KEY_S): v.y += 1
	translate(Vector3(v.x, 0, v.y) * pan_speed * dt * zoom / 30.0)
	if Input.is_key_pressed(KEY_Q): rotate_y(dt * 1.5)
	if Input.is_key_pressed(KEY_E): rotate_y(-dt * 1.5)
	zoom = lerpf(zoom, _zoom_target, minf(1.0, dt * 10.0))
	_apply()

func _apply() -> void:
	# Nah = flacher Blick, fern = steiler (Diorama-Gefühl)
	var pitch := lerpf(0.55, 1.0, clampf((zoom - 8.0) / 80.0, 0.0, 1.0))
	cam.position = Vector3(0, zoom * pitch * 1.2, zoom * 1.1)
	cam.look_at(global_position)
	var d := cam.position.length()
	var a := cam.attributes as CameraAttributesPractical
	a.dof_blur_far_distance = d * 1.35; a.dof_blur_far_transition = d * 0.6
	a.dof_blur_near_distance = d * 0.55; a.dof_blur_near_transition = d * 0.3

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_MIDDLE: _drag = e.pressed
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom_target = maxf(8.0, _zoom_target * 0.88)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom_target = minf(120.0, _zoom_target * 1.12)
	elif e is InputEventMouseMotion and _drag:
		rotate_y(-e.relative.x * 0.006)
