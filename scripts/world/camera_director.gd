class_name CameraDirector
extends Camera3D
## Sanfte Kamera-Fahrten zwischen Welt-Übersicht, Werkstatt und Renn-Kamera (Verfolger).
## Ziel wird jeden Frame neu berechnet -> Übergänge auch auf bewegte Ziele (Kart im Rennen) weich.
## WORLD: frei schwenkbar (WASD/Pfeile, rechte Maustaste ziehen) und zoombar (Mausrad) innerhalb world_bounds.
## RACE: Verfolger, Ego-/Cockpit- oder Diorama-Kamera (Taste C wechselt) mit geschwindigkeitsabhängigem FOV,
## Curb-/Bodenwellen-/Schotter-Rütteln; im Drift schwenkt die Kamera mit (Auto sichtbar quer, Blick in die Kurve).
## Tiefenschärfe (CameraAttributesPractical): Diorama-Tilt-Shift in WORLD, weicher Hintergrund in GARAGE/RACE.

signal arrived(mode: Mode)

enum Mode { WORLD, GARAGE, RACE }
enum RaceView { CHASE, COCKPIT, DIORAMA }

@export var world_target: Vector3 = Vector3(4, 0, 15)
## Augen-Versatz zum Ziel bei Zoom 1.
@export var world_offset: Vector3 = Vector3(0, 62, 63)
@export var zoom_range: Vector2 = Vector2(0.18, 1.6)
@export var pan_speed: float = 160.0
## Schwenkbereich (x0, z0, x1, z1) in Weltkoordinaten.
@export var world_bounds: Rect2 = Rect2(-420, -910, 840, 990)
@export var dof_enabled: bool = true
@export var world_fov: float = 38.0
@export var garage_fov: float = 42.0
@export var race_fov: float = 58.0
@export var race_offset: Vector3 = Vector3(0, 2.4, 5.2)
@export var blend_time: float = 1.6
@export_group("Ego-Kamera")
## Augenpunkt relativ zum Fahrer-Node (Helm), Blick leicht nach unten auf Lenkrad/Hände.
@export var cockpit_offset: Vector3 = Vector3(0, 0.72, 0.04)
@export var cockpit_pitch_deg: float = -14.0
## Autos (geschlossenes Cockpit, nicht Kart): tieferer Augenpunkt, flacherer Blick über die Motorhaube.
@export var cockpit_offset_car: Vector3 = Vector3(0, 0.62, -0.2)
@export var cockpit_pitch_car_deg: float = -4.0
## Vertikales FOV im Stand .. bei Top-Speed (+ Windschatten-Zuschlag).
@export var cockpit_fov: Vector2 = Vector2(64.0, 82.0)
@export var chase_fov_gain: float = 9.0
## Rütteln (m bzw. Grad) bei voller Curb-Intensität.
@export var shake_pos: float = 0.018
@export var shake_rot_deg: float = 0.9
@export_group("Drift / Diorama")
## Anteil des Driftwinkels, den die Verfolger-Kamera NICHT mitdreht (1 = Auto steht voll quer im Bild).
@export_range(0.0, 1.0, 0.05) var chase_drift_lag: float = 0.7
## Blick der Ego-Kamera in die Kurve (Anteil des Driftwinkels).
@export_range(0.0, 1.0, 0.05) var cockpit_look_into: float = 0.4
## Diorama-Renn-Kamera: Versatz (hoch, Süden) und FOV; zoomt beim Driften heran.
@export var diorama_offset: Vector3 = Vector3(0, 26, 30)
@export var diorama_fov: float = 36.0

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
var race_view: RaceView = RaceView.CHASE
var _noise := FastNoiseLite.new()
var _shake_t: float = 0.0
var _shake: float = 0.0
var _speed_k: float = 0.0
var _drift_k: float = 0.0
var _dio_swing: float = 0.0
var _dio_look: Vector3


func _ready() -> void:
	_noise.frequency = 0.35
	_attr = CameraAttributesPractical.new()
	_attr.dof_blur_amount = 0.06
	attributes = _attr


func _unhandled_input(e: InputEvent) -> void:
	if mode == Mode.RACE and e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).physical_keycode == KEY_C:
		toggle_race_view()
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
func toggle_race_view() -> void:
	set_race_view(((race_view + 1) % RaceView.size()) as RaceView)


func set_race_view(v: RaceView) -> void:
	race_view = v
	near = 0.03 if v == RaceView.COCKPIT else 0.05
	_hide_own_helmet(v == RaceView.COCKPIT and mode == Mode.RACE)
	if follow:
		_race_smooth = _race_xform()


## Helm/Visier des verfolgten Fahrers auf HEAD_LAYER legen und im Cockpit ausblenden (Meshes sind doppelseitig).
const HEAD_LAYER := 1 << 19


func _hide_own_helmet(hide: bool) -> void:
	cull_mask = (cull_mask & ~HEAD_LAYER) if hide else (cull_mask | HEAD_LAYER)
	var r := _racer()
	if r == null or r.vehicle == null or r.vehicle.driver_node == null:
		return
	for mi: MeshInstance3D in r.vehicle.driver_node.find_children("*", "MeshInstance3D", true, false):
		if mi.name.contains("Helmet") or mi.name.contains("Visor"):
			mi.layers = HEAD_LAYER if hide else 1


func _racer() -> RacerMovement:
	return follow as RacerMovement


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
	near = 0.03 if m == Mode.RACE and race_view == RaceView.COCKPIT else 0.05
	_hide_own_helmet(m == Mode.RACE and race_view == RaceView.COCKPIT)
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
		_update_feel(delta)
		if race_view == RaceView.COCKPIT:
			_race_smooth = _race_xform()  # starr im Cockpit, Rütteln kommt aus _update_feel
		elif race_view == RaceView.DIORAMA:
			_race_smooth = _race_smooth.interpolate_with(_race_xform(delta), 1.0 - exp(-3.0 * delta))
		else:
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
			dist = [race_offset.length() + 6.0, 30.0, diorama_offset.length()][race_view]
	var tilt := mode == Mode.WORLD or (mode == Mode.RACE and race_view == RaceView.DIORAMA)
	_attr.dof_blur_far_enabled = dof_enabled
	_attr.dof_blur_near_enabled = dof_enabled and tilt
	_attr.dof_blur_far_distance = dist * (1.35 if tilt else 2.2) + (40.0 if mode == Mode.RACE and not tilt else 0.0)
	_attr.dof_blur_far_transition = dist * (1.2 if tilt else 2.5)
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
	if mode == Mode.RACE:
		var r := _racer()
		var slip := r.slipstream if r else 0.0
		if race_view == RaceView.COCKPIT:
			return lerpf(cockpit_fov.x, cockpit_fov.y, pow(_speed_k, 1.4)) + slip * 4.0 + _drift_k * 5.0
		if race_view == RaceView.DIORAMA:
			return diorama_fov + _speed_k * 3.0 - _drift_k * 4.0
		return race_fov + chase_fov_gain * _speed_k + slip * 3.0 + _drift_k * 6.0
	return [world_fov, garage_fov, race_fov][mode]


## Geschwindigkeitsanteil (geglättet) + Rüttel-Intensität aus Curbs, Bodenwellen und Tempo.
func _update_feel(delta: float) -> void:
	var r := _racer()
	if r == null:
		return
	var k := clampf(r.current_speed / maxf(r.max_speed(), 1.0), 0.0, 1.2)
	_speed_k = lerpf(_speed_k, k, 1.0 - exp(-3.0 * delta))
	var bumps := maxf(_noise.get_noise_1d(r.track_progress * 0.8) - 0.25, 0.0) * 1.6  # Bodenwellen entlang der Strecke
	_drift_k = lerpf(_drift_k, r.drift_amount(), 1.0 - exp(-4.0 * delta))
	var loose := 1.0 - clampf(r.track.surface_grip, 0.0, 1.0) if r.track else 0.0
	var goal := r.curb_contact() + (bumps + 0.12 + loose * 1.4) * _speed_k + _drift_k * 0.45
	_shake = lerpf(_shake, goal, 1.0 - exp(-14.0 * delta))
	_shake_t += delta * (18.0 + 26.0 * _speed_k)


func _shake_xform() -> Transform3D:
	var a: float = _shake * [0.6, 1.0, 0.25][race_view]
	if a < 0.001:
		return Transform3D.IDENTITY
	var n := func(o: float) -> float: return _noise.get_noise_2d(_shake_t, o)
	var rot := Basis.from_euler(Vector3(n.call(100.0), n.call(200.0), n.call(300.0)) * deg_to_rad(shake_rot_deg) * a)
	return Transform3D(rot, Vector3(n.call(400.0), n.call(500.0), 0.0) * shake_pos * a)


func _race_xform(delta: float = 0.0) -> Transform3D:
	var r := _racer()
	var drift := r.drift_angle if r else 0.0
	if race_view == RaceView.DIORAMA:
		return _diorama_xform(r, delta)
	if race_view == RaceView.COCKPIT:
		var head: Node3D = r.vehicle.driver_node if r and r.vehicle and r.vehicle.driver_node else follow
		# Blick in die Kurve (gegen den Driftwinkel) + Seitenneigung aus Lenkung und Drift
		var b := follow.global_basis.orthonormalized() * Basis(Vector3.UP, -drift * cockpit_look_into)
		var roll := Basis(Vector3.BACK, -r.steer_angle * deg_to_rad(2.5) + drift * deg_to_rad(5.0)) if r else Basis.IDENTITY
		var car := r != null and r.vehicle != null and r.vehicle.vehicle_class != &"kart"
		var pitch := cockpit_pitch_car_deg if car else cockpit_pitch_deg
		var eye := Transform3D(b * roll * Basis(Vector3.RIGHT, deg_to_rad(pitch)), head.global_transform * (cockpit_offset_car if car else cockpit_offset))
		return eye * _shake_xform()
	var g := follow.global_transform
	# Kamera folgt der Fahrtrichtung statt der Karosserie -> Auto steht im Drift sichtbar quer, Kamera schwingt nach außen
	g.basis = g.basis.orthonormalized() * Basis(Vector3.UP, -drift * chase_drift_lag)
	var eye := g * (race_offset + Vector3(-drift * 2.2, -_drift_k * 0.4, -_drift_k * 0.8))
	return Transform3D.IDENTITY.translated(eye).looking_at(g * Vector3(drift * 1.5, 0.6, -6.0)) * _shake_xform()


## Diorama-Renn-Kamera: hoch über dem Tal (Süden = offene Seite des Passes), schwenkt voraus in Fahrtrichtung,
## zielt auf einen vorausberechneten Punkt (Kehre kommt ins Bild) und zoomt im Drift heran.
func _diorama_xform(r: RacerMovement, delta: float) -> Transform3D:
	var pos := follow.global_position
	var fwd := -follow.global_basis.z
	if r and r.track:
		fwd = -r.track.sample_transform(r.track_progress, 0.0).basis.z
	var v := r.current_speed if r else 0.0
	var look := pos + fwd * clampf(v * 0.9, 0.0, 18.0)
	var k := 1.0 if delta <= 0.0 else 1.0 - exp(-2.5 * delta)
	_dio_look = look if delta <= 0.0 or _dio_look == Vector3.ZERO else _dio_look.lerp(look, k)
	_dio_swing = lerpf(_dio_swing, clampf(-fwd.x * 0.6, -0.6, 0.6), 1.0 if delta <= 0.0 else 1.0 - exp(-0.9 * delta))
	var off := Basis(Vector3.UP, _dio_swing) * diorama_offset * (1.0 - 0.2 * _drift_k + 0.08 * _speed_k)
	return Transform3D.IDENTITY.translated(_dio_look + off).looking_at(_dio_look) * _shake_xform()
