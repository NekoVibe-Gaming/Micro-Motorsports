class_name CameraDirector
extends Camera3D
## Sanfte Kamera-Fahrten zwischen Welt-Übersicht, Werkstatt und Renn-Kamera (Verfolger).
## Ziel wird jeden Frame neu berechnet -> Übergänge auch auf bewegte Ziele (Kart im Rennen) weich.
## WORLD: frei schwenkbar (WASD/Pfeile, rechte Maustaste ziehen) und zoombar (Mausrad) innerhalb world_bounds.
## Tiefenschärfe (CameraAttributesPractical): Diorama-Tilt-Shift in WORLD, weicher Hintergrund in GARAGE/RACE.

signal arrived(mode: Mode)

enum Mode { WORLD, GARAGE, RACE }

@export var world_target: Vector3 = Vector3(4, 0, 15)
## Augen-Versatz zum Ziel bei Zoom 1.
@export var world_offset: Vector3 = Vector3(0, 62, 63)
@export var zoom_range: Vector2 = Vector2(0.18, 1.6)
@export var pan_speed: float = 160.0
## Schwenkbereich (x0, z0, x1, z1) in Weltkoordinaten.
@export var world_bounds: Rect2 = Rect2(-420, -800, 840, 880)
@export var dof_enabled: bool = true
@export var world_fov: float = 38.0
@export var garage_fov: float = 42.0
@export var race_fov: float = 58.0
@export var race_offset: Vector3 = Vector3(0, 2.4, 5.2)
@export var blend_time: float = 1.6

var mode: Mode = Mode.WORLD
## Werkstatt: Blickpunkt (Kart) und Augenposition.
var garage_target: Vector3
var garage_eye: Vector3
## Renn-Kamera folgt diesem Node (Spieler-Kart).
var follow: Node3D

var _from: Transform3D
var _from_fov: float
var _t: float = 1.0
var _race_smooth: Transform3D
var _zoom: float = 1.0
var _zoom_goal: float = 1.0
var _drag: bool = false
var _attr: CameraAttributesPractical


func _ready() -> void:
	_attr = CameraAttributesPractical.new()
	_attr.dof_blur_amount = 0.06
	attributes = _attr


func _unhandled_input(e: InputEvent) -> void:
	if mode != Mode.WORLD:
		return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_goal = clampf(_zoom_goal / 1.15, zoom_range.x, zoom_range.y)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_goal = clampf(_zoom_goal * 1.15, zoom_range.x, zoom_range.y)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_drag = mb.pressed
	elif e is InputEventMouseMotion and _drag:
		var rel := (e as InputEventMouseMotion).relative * 0.35 * _zoom
		_pan(Vector2(-rel.x, -rel.y))


## Schwenk in Bildschirm-Achsen (x rechts, y vorwärts in die Tiefe = -Z bei Blick von Süden).
func _pan(d: Vector2) -> void:
	var right := Vector3(world_offset.z, 0, -world_offset.x).normalized()
	var fwd := Vector3(-world_offset.x, 0, -world_offset.z).normalized()
	world_target += right * d.x + fwd * -d.y
	world_target.x = clampf(world_target.x, world_bounds.position.x, world_bounds.end.x)
	world_target.z = clampf(world_target.z, world_bounds.position.y, world_bounds.end.y)


## Aktuelle Augenposition der Welt-Übersicht.
func world_eye() -> Vector3:
	return world_target + world_offset * _zoom


func go_to(m: Mode, instant: bool = false) -> void:
	mode = m
	_from = global_transform
	_from_fov = fov
	_t = 1.0 if instant else 0.0
	if m == Mode.RACE and follow:
		_race_smooth = _race_xform()
	if instant:
		_apply(1.0)
		arrived.emit(m)


func _process(delta: float) -> void:
	if mode == Mode.WORLD:
		var k := Vector2(Input.get_axis(&"ui_left", &"ui_right"), Input.get_axis(&"ui_down", &"ui_up"))
		if Input.is_physical_key_pressed(KEY_A):
			k.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D):
			k.x += 1.0
		if Input.is_physical_key_pressed(KEY_W):
			k.y += 1.0
		if Input.is_physical_key_pressed(KEY_S):
			k.y -= 1.0
		if k != Vector2.ZERO:
			_pan(k.limit_length(1.0) * pan_speed * _zoom * delta)
		_zoom = lerpf(_zoom, _zoom_goal, 1.0 - exp(-8.0 * delta))
	if mode == Mode.RACE and follow:
		_race_smooth = _race_smooth.interpolate_with(_race_xform(), 1.0 - exp(-5.0 * delta))
	if _t < 1.0:
		_t = minf(1.0, _t + delta / blend_time)
		_apply(_t)
		if _t >= 1.0:
			arrived.emit(mode)
	else:
		_apply(1.0)


func _apply(t: float) -> void:
	var k := ease(t, -2.2)  # ease-in-out
	global_transform = _from.interpolate_with(_target_xform(), k)
	fov = lerpf(_from_fov, _target_fov(), k)
	_update_dof()


## Fokus auf Blickziel: Welt = Tilt-Shift (nah + fern unscharf), Garage = Hintergrund weich, Rennen = nur Ferne.
func _update_dof() -> void:
	if _attr == null:
		return
	var dist := 8.0
	match mode:
		Mode.WORLD:
			dist = (world_offset * _zoom).length()
		Mode.GARAGE:
			dist = garage_eye.distance_to(garage_target)
		Mode.RACE:
			dist = race_offset.length() + 6.0
	_attr.dof_blur_far_enabled = dof_enabled
	_attr.dof_blur_near_enabled = dof_enabled and mode == Mode.WORLD
	_attr.dof_blur_far_distance = dist * (1.35 if mode == Mode.WORLD else 2.2) + (40.0 if mode == Mode.RACE else 0.0)
	_attr.dof_blur_far_transition = dist * (1.2 if mode == Mode.WORLD else 2.5)
	_attr.dof_blur_near_distance = dist * 0.55
	_attr.dof_blur_near_transition = dist * 0.35
	_attr.dof_blur_amount = 0.035 if mode == Mode.WORLD else 0.03


func _target_xform() -> Transform3D:
	match mode:
		Mode.GARAGE:
			return Transform3D.IDENTITY.translated(garage_eye).looking_at(garage_target)
		Mode.RACE:
			if follow:
				return _race_smooth
	return Transform3D.IDENTITY.translated(world_eye()).looking_at(world_target)


func _target_fov() -> float:
	return [world_fov, garage_fov, race_fov][mode]


func _race_xform() -> Transform3D:
	var g := follow.global_transform
	var eye := g * race_offset
	return Transform3D.IDENTITY.translated(eye).looking_at(g * Vector3(0, 0.6, -6.0))
