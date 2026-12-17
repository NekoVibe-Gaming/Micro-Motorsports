extends Node3D
## WASD/Pfeile = Pan, Q/E = Drehen, Mausrad = Zoom.
@export var pan_speed := 30.0
@onready var cam: Camera3D = $Camera3D
var zoom := 30.0

func _process(dt: float) -> void:
	var v := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_key_pressed(KEY_A): v.x -= 1
	if Input.is_key_pressed(KEY_D): v.x += 1
	if Input.is_key_pressed(KEY_W): v.y -= 1
	if Input.is_key_pressed(KEY_S): v.y += 1
	translate(Vector3(v.x, 0, v.y) * pan_speed * dt * zoom / 30.0)
	if Input.is_key_pressed(KEY_Q): rotate_y(dt * 1.5)
	if Input.is_key_pressed(KEY_E): rotate_y(-dt * 1.5)
	cam.position = Vector3(0, zoom, zoom * 0.8)
	cam.look_at(global_position)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: zoom = maxf(8.0, zoom * 0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom = minf(120.0, zoom * 1.1)
