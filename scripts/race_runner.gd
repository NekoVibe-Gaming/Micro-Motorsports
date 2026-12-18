class_name RaceRunner
extends Node3D
## KI-Fahrer: folgt der Ideallinie (kein VehicleBody), Kurvengeschwindigkeit aus Grip, bremst rechtzeitig,
## hält Abstand zum Vordermann, überholt auf der freien Seite, macht gelegentlich Fehler. Drift-Optik, Rundenzeiten.
const BRAKE := 11.0
var track: RaceTrack
var setup: CarSetup
var ws: Node3D
var lane := 0.0 ## Startplatz-Versatz
var s := 0.0 ## gefahrene Strecke (m) seit Start
var v := 0.0
var lat := 0.0 ## seitlicher Versatz zur Mittellinie (+ = rechts)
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
var length := 2.6 ## Fahrzeuglänge (m)
var width := 1.5
var _lim := PackedFloat32Array()
var _st := {}
var _smoke: GPUParticles3D
var _skid_d := 0.0
var _lat_v := 0.0
var _over_t := 0.0 ## Überholmanöver aktiv (s)
var _over_lat := 0.0
var _mistake := 0.0
var _rng := RandomNumberGenerator.new()
var _aggr := 0.5
var _leaving := false
var _yaw := 0.0
static var _smoke_mat: ParticleProcessMaterial
static var _smoke_mesh: QuadMesh

func _ready() -> void:
	var sc := CustomizableCar.view_scale(setup.car_class)
	car = CustomizableCar.new(); car.setup = setup; car.scale = Vector3.ONE * sc; add_child(car)
	length = {"kart": 1.9, "rally": 3.4, "gt": 4.2}[setup.car_class] * (sc if setup.car_class == "kart" else 1.0) * 0.95
	width = {"kart": 1.1, "rally": 1.65, "gt": 1.9}[setup.car_class] * (sc if setup.car_class == "kart" else 1.0)
	_st = setup.stats()
	_st.max_speed *= ai_noise; _st.drift_grip *= ai_noise; _st.acceleration *= ai_noise
	_rng.seed = hash(setup.car_name) + track.race_no
	_aggr = _rng.randf_range(0.3, 0.9)
	_build_limits()
	lat = lane
	_smoke = _make_smoke(); _smoke.position = Vector3(0, 0.3, length * 0.45); add_child(_smoke)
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

func max_lat() -> float:
	return track.width * 0.5 - width * 0.5 - 0.25

## Abstand entlang der Strecke zu o (0 … Länge), unabhängig von Runden.
func gap_to(o: RaceRunner) -> float:
	return fposmod(o.s - s, track.length)

func _others() -> Array:
	return track.runners.filter(func(r): return r != self and is_instance_valid(r) and not r._leaving)

## Ist der Seitenversatz x im Bereich [-hinten, +vorne] frei?
func _free(x: float, back: float, front: float) -> bool:
	for o in _others():
		var g := gap_to(o)
		if g > track.length * 0.5: g -= track.length
		if g > -back - o.length * 0.5 and g < front + length * 0.5 and absf(o.lat - x) < (width + o.width) * 0.5 + 0.25: return false
	return true

## Kleinster seitlicher Freiraum bei Versatz x zu Autos, die längs überlappen (m; negativ = Berührung).
func _clear(x: float) -> float:
	var c := INF
	for o in _others():
		var g := gap_to(o)
		if g > track.length * 0.5: g -= track.length
		if absf(g) < (length + o.length) * 0.5 + 0.4: c = minf(c, absf(o.lat - x) - (width + o.width) * 0.5)
	return c

## Würde der Wechsel von x0 nach x1 einem längs überlappenden Auto zu nahe kommen?
func _closing(x0: float, x1: float) -> bool:
	for o in _others():
		var g := gap_to(o)
		if g > track.length * 0.5: g -= track.length
		if absf(g) >= (length + o.length) * 0.5 + 0.4: continue
		var c1: float = absf(o.lat - x1) - (width + o.width) * 0.5
		if c1 < 0.25 and c1 < absf(o.lat - x0) - (width + o.width) * 0.5: return true
	return false

func _process(dt: float) -> void:
	dt *= GameClock.speed
	if dt == 0.0 or not go or _leaving: return
	var n := _lim.size()
	var i := int(fposmod(s, track.length) / track.ds) % n
	var target := _lim[i]
	if finished: target = minf(target, 6.0) # Auslaufrunde
	# Fahrfehler: kurz vom Gas in einer Kurve
	if _mistake > 0.0:
		_mistake -= dt; target *= 0.82
	elif not finished and absf(track.curv[i]) > 0.05 and _rng.randf() < dt * (0.012 if ws == null else 0.006):
		_mistake = _rng.randf_range(0.6, 1.3)
	# Vordermann auf meiner Spur
	var ahead: RaceRunner = null; var ag := INF
	for o in _others():
		var g := gap_to(o)
		if g < 25.0 and absf(o.lat - lat) < (width + o.width) * 0.5 + 0.15 and g < ag: ag = g; ahead = o
	var want_lat: float = track.sample(s)[3] * max_lat()
	if ahead:
		var clear := ag - (length + ahead.length) * 0.5
		# Folgen: nie schneller als Bremsweg zum Heck des Vordermanns erlaubt
		target = minf(target, sqrt(ahead.v * ahead.v + 2.0 * BRAKE * maxf(clear - 0.6, 0.0)))
		# Überholen, wenn ich schneller sein könnte und eine Seite frei ist
		if _over_t <= 0.0 and clear < 9.0 and _lim[i] > ahead.v + 0.3 and not finished:
			var side_w := (width + ahead.width) * 0.5 + 0.35
			var opts := [ahead.lat - side_w, ahead.lat + side_w]
			var inside := -signf(track.curv[(i + 12) % n]) # innen an der nächsten Kurve bevorzugen
			if inside > 0: opts.reverse()
			for x in opts:
				if absf(x) <= max_lat() and _free(x, 2.0, clear + ahead.length + 6.0) and _rng.randf() < 0.4 + _aggr * 0.6:
					_over_t = 2.5; _over_lat = x; break
	if _over_t > 0.0:
		_over_t -= dt
		want_lat = _over_lat
		# Zurück auf die Linie erst, wenn dort Platz ist
		if _over_t <= 0.0 and not _free(track.sample(s)[3] * max_lat(), length + 1.0, 2.0): _over_t = 0.5
	# Seitliche Bewegung: begrenzte Rate, nie in ein Auto daneben
	var dl := clampf(want_lat - lat, -1.0, 1.0)
	var new_lat := lat + clampf(dl * 3.0, -2.2, 2.2) * dt * clampf(v / 6.0, 0.0, 1.0)
	new_lat = clampf(new_lat, -max_lat(), max_lat())
	if _closing(lat, new_lat): new_lat = lat # nie näher an ein Auto daneben
	_lat_v = (new_lat - lat) / maxf(dt, 0.0001)
	lat = new_lat
	v = move_toward(v, target, (_st.acceleration if v < target else BRAKE * 1.4) * dt)
	# Harte Regel: kein Auffahren
	if ahead:
		var clear2 := gap_to(ahead) - (length + ahead.length) * 0.5 - v * dt
		if clear2 < 0.3: v = minf(v, ahead.v)
	var prev := s
	s += v * dt
	lap_t += dt; total += dt
	if not finished and floorf(s / track.length) > floorf(prev / track.length) and s > 0.0:
		if lap > 0:
			last = lap_t; best = minf(best, lap_t); track.lap_done(self, lap_t)
		lap += 1; lap_t = 0.0
		if lap > track.laps: finished = true
	_place(dt)

func _place(dt: float) -> void:
	var a := track.sample(s)
	var p: Vector3 = a[0]; var d: Vector3 = a[1]; var k: float = a[2]
	var right := d.cross(Vector3.UP)
	position = p + right * lat
	# Fahrtrichtung inkl. Spurwechsel
	_yaw = lerpf(_yaw, atan2(_lat_v, maxf(v, 4.0)) * 0.8, clampf(dt * 6.0, 0.0, 1.0))
	basis = Basis.looking_at(d, Vector3.UP) * Basis(Vector3.UP, -_yaw)
	# Drift: nahe am Grenzbereich in Kurven
	var lat_acc := v * v * absf(k)
	var want := smoothstep(0.55, 0.95, lat_acc / maxf(_st.drift_grip, 0.1)) if absf(k) > 0.025 else 0.0
	drift = lerpf(drift, want, clampf(dt * 5.0, 0, 1))
	car.body.rotation.y = lerpf(car.body.rotation.y, -signf(k) * drift * 0.45, clampf(dt * 8.0, 0, 1))
	_smoke.emitting = drift > 0.45
	if drift > 0.6 and dt > 0.0:
		_skid_d += v * dt
		if _skid_d > 0.45:
			_skid_d = 0.0
			for sx in [-0.4, 0.4]:
				var b := basis * Basis(Vector3.UP, car.body.rotation.y)
				track.add_skid(Transform3D(b, position + b * Vector3(sx * width, 0.07, length * 0.35)))

## Platz im Rennen (1 = vorne).
func place_pos() -> int:
	var my := s if not finished else 1e9 - total
	var p := 1
	for o in _others():
		var os: float = o.s if not o.finished else 1e9 - o.total
		if os > my: p += 1
	return p

func leave() -> void:
	_leaving = true; _smoke.emitting = false
	var tw := create_tween(); tw.tween_property(car, "scale", Vector3.ONE * 0.05, 0.35); tw.tween_callback(queue_free)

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
		"track": track.title, "record": track.record, "pos": place_pos(), "of": maxi(track.runners.size(), place_pos())}
