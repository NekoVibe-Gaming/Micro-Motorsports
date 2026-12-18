class_name RaceRunner
extends Node3D
## Fahrzeug im Rennen: folgt den Streckenpunkten (kein VehicleBody), Kurvengeschwindigkeit aus Grip,
## Drift-Optik (Eindrehen, Rauch, Reifenspuren), Rundenzeiten.
const BRAKE := 11.0
var track: RaceTrack
var setup: CarSetup
var ws: Node3D
var lane := 0.0
var s := 0.0
var v := 0.0
var go := false
var lap := 0
var lap_t := 0.0
var best := INF
var last := 0.0
var total := 0.0
var finished := false
var ai_noise := 1.0
var drift := 0.0
var car: CustomizableCar
var _lim := PackedFloat32Array()
var _st := {}
var _smoke: GPUParticles3D
var _skid_d := 0.0
static var _smoke_mat: ParticleProcessMaterial
static var _smoke_mesh: QuadMesh

func _ready() -> void:
	car = CustomizableCar.new(); car.setup = setup; car.scale = Vector3.ONE * CustomizableCar.view_scale(setup.car_class); add_child(car)
	_st = setup.stats()
	_st.max_speed *= ai_noise; _st.drift_grip *= ai_noise; _st.acceleration *= ai_noise
	_build_limits()
	_smoke = _make_smoke(); _smoke.position = Vector3(0, 0.3, 1.2 if setup.car_class == "kart" else 1.6); add_child(_smoke)
	add_to_group("selectable_car"); set_meta("car", setup)
	_place(0.0)

func _build_limits() -> void:
	var n := track.pts.size()
	_lim.resize(n)
	for i in n: _lim[i] = minf(_st.max_speed, sqrt(_st.drift_grip / maxf(absf(track.curv[i]), 0.0005)))
	for pass_ in 2:
		for k in range(n - 1, -1, -1):
			var j := (k + 1) % n
			_lim[k] = minf(_lim[k], sqrt(_lim[j] * _lim[j] + 2.0 * BRAKE * track.ds))

func _process(dt: float) -> void:
	dt *= GameClock.speed
	if dt == 0.0 or not go: return
	var i := int(fposmod(s, track.length) / track.ds) % _lim.size()
	var target := _lim[i] if not finished else minf(_lim[i], 5.0) # Auslaufrunde
	if finished:
		v = move_toward(v, target, BRAKE * dt); s += v * dt; _place(dt); return
	v = move_toward(v, target, (_st.acceleration if v < target else BRAKE * 1.4) * dt)
	var prev := s
	s += v * dt
	lap_t += dt; total += dt
	if floorf(s / track.length) > floorf(prev / track.length) and s > 0.0:
		if lap > 0 or prev > -50.0:
			if lap > 0:
				last = lap_t; best = minf(best, lap_t); track.lap_done(self, lap_t)
			lap += 1; lap_t = 0.0
			if lap > track.laps: finished = true
	_place(dt)

func _place(dt: float) -> void:
	var a := track.sample(s)
	var p: Vector3 = a[0]; var d: Vector3 = a[1]; var k: float = a[2]
	var right := d.cross(Vector3.UP)
	position = p + right * lane
	basis = Basis.looking_at(d, Vector3.UP)
	# Drift: nahe am Grenzbereich in Kurven
	var lat := v * v * absf(k)
	var want := smoothstep(0.55, 0.95, lat / maxf(_st.drift_grip, 0.1)) if absf(k) > 0.025 else 0.0
	drift = lerpf(drift, want, clampf(dt * 5.0, 0, 1))
	car.body.rotation.y = lerpf(car.body.rotation.y, -signf(k) * drift * 0.5, clampf(dt * 8.0, 0, 1))
	_smoke.emitting = drift > 0.45
	if drift > 0.6 and dt > 0.0:
		_skid_d += v * dt
		if _skid_d > 0.45:
			_skid_d = 0.0
			for sx in [-0.8, 0.8]:
				var b := Basis.looking_at(d, Vector3.UP) * Basis(Vector3.UP, car.body.rotation.y)
				track.add_skid(Transform3D(b, position + b * Vector3(sx, 0.07, 0.9)))

static func _make_smoke() -> GPUParticles3D:
	if _smoke_mat == null:
		_smoke_mat = ParticleProcessMaterial.new()
		_smoke_mat.direction = Vector3(0, 1, 0.5); _smoke_mat.spread = 35.0
		_smoke_mat.initial_velocity_min = 0.6; _smoke_mat.initial_velocity_max = 1.4; _smoke_mat.gravity = Vector3(0, 0.6, 0)
		_smoke_mat.scale_min = 0.6; _smoke_mat.scale_max = 1.1
		var c := Curve.new(); c.add_point(Vector2(0, 0.4)); c.add_point(Vector2(1, 2.2))
		var ct := CurveTexture.new(); ct.curve = c; _smoke_mat.scale_curve = ct
		var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0.7)); g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture1D.new(); gt.gradient = g; _smoke_mat.color_ramp = gt
		_smoke_mesh = QuadMesh.new(); _smoke_mesh.size = Vector2(0.9, 0.9)
		var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true; m.albedo_color = Color(0.92, 0.92, 0.94)
		var g2 := Gradient.new(); g2.set_color(0, Color(1, 1, 1, 1)); g2.set_color(1, Color(1, 1, 1, 0))
		var rt := GradientTexture2D.new(); rt.gradient = g2; rt.fill = GradientTexture2D.FILL_RADIAL; rt.fill_from = Vector2(0.5, 0.5); rt.fill_to = Vector2(1.0, 0.5)
		rt.width = 64; rt.height = 64; m.albedo_texture = rt
		_smoke_mesh.material = m
	var p := GPUParticles3D.new(); p.amount = 28; p.lifetime = 1.1; p.local_coords = false
	p.process_material = _smoke_mat; p.draw_pass_1 = _smoke_mesh; p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func info() -> Dictionary:
	return {"name": setup.car_name, "kmh": v * 3.6 * (2.0 if setup.car_class == "kart" else 1.6), "lap": clampi(lap, 1, track.laps), "laps": track.laps, "time": lap_t, "best": best,
		"track": track.title, "record": track.record}
