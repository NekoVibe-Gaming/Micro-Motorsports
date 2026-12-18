extends Node
## Tag/Nacht + Wetter. Ein Tag/Nacht-Zyklus = CYCLE_DAYS Spieltage (Nacht ~1/3). Wetter je Spieltag deterministisch.
## Regen: Fahrzeuge ×0.85, Nebel ×0.92, Wolken nur Optik. Settings.daynight=false hält Mittag.
signal changed(kind: String)
const CYCLE_DAYS := 3.0
const SPEED := {"clear": 1.0, "cloudy": 1.0, "rain": 0.85, "fog": 0.92}
const NAMES := {"clear": "Sonnig", "cloudy": "Bewölkt", "rain": "Regen", "fog": "Nebel"}
const NIGHT_SKY := Color(0.27, 0.26, 0.33) # 0.9.1: weniger blau, wärmer
const GREY_SKY := Color(0.66, 0.70, 0.76)
var kind := "clear"
var speed_mult := 1.0
var _sun: DirectionalLight3D
var _env: Environment
var _rain: GPUParticles3D
var _base_sky: Color

func _ready() -> void:
	GameClock.day_passed.connect(roll)

func roll(day: int) -> void:
	var r := RandomNumberGenerator.new(); r.seed = hash(day * 7919 + 17)
	var x := r.randf()
	kind = "clear" if x < 0.55 or day < 3 else ("cloudy" if x < 0.75 else ("rain" if x < 0.9 else "fog"))
	speed_mult = SPEED[kind]
	changed.emit(kind)

## 0 = Sonnenaufgang, 0.33 Mittag, 0.66 Sonnenuntergang.
func time_of_day() -> float:
	if not Settings.daynight: return 0.33
	return fmod((GameClock.day + GameClock._t / GameClock.DAY_SECONDS) / CYCLE_DAYS + 0.12, 1.0)

func daylight() -> float:
	var t := time_of_day()
	var e := sin(t / 0.666 * PI) if t < 0.666 else -sin((t - 0.666) / 0.334 * PI)
	return smoothstep(-0.3, 0.25, e)

func setup(sun: DirectionalLight3D, env: Environment, parent: Node3D) -> void:
	_sun = sun; _env = env; _base_sky = env.background_color
	_rain = GPUParticles3D.new(); _rain.amount = 900; _rain.lifetime = 1.2; _rain.visibility_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 60, 120))
	var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(50, 1, 50); pm.direction = Vector3(0.1, -1, 0); pm.spread = 2.0
	pm.initial_velocity_min = 28.0; pm.initial_velocity_max = 34.0; pm.gravity = Vector3.ZERO
	_rain.process_material = pm
	var q := BoxMesh.new(); q.size = Vector3(0.04, 0.7, 0.04); _rain.draw_pass_1 = q
	_rain.material_override = Art.mat(Color(0.75, 0.82, 0.95)); _rain.emitting = false
	parent.add_child(_rain)
	roll(GameClock.day)

func _process(dt: float) -> void:
	if _sun == null or not is_instance_valid(_sun): return
	var t := time_of_day()
	var dl := daylight()
	var dim := 0.65 if kind in ["cloudy", "rain"] else (0.8 if kind == "fog" else 1.0)
	var w := clampf(dt * 2.0, 0.0, 1.0)
	_sun.rotation_degrees = Vector3(-lerpf(14.0, 58.0, sin(clampf(t / 0.666, 0, 1) * PI)), -35.0 + (t - 0.33) * 150.0, 0)
	_sun.light_energy = lerpf(_sun.light_energy, lerpf(0.45, 1.35, dl) * dim, w)
	_sun.light_color = _sun.light_color.lerp(Color(0.84, 0.82, 0.92).lerp(Color(1.0, 0.95, 0.86), dl), w)
	var sky := NIGHT_SKY.lerp(_base_sky.lerp(GREY_SKY, 1.0 - dim), dl)
	_env.background_color = _env.background_color.lerp(sky, w)
	_env.ambient_light_energy = lerpf(_env.ambient_light_energy, lerpf(0.4, 0.75, dl) * lerpf(1.0, dim, 0.5), w)
	_env.background_energy_multiplier = lerpf(0.3, 1.0, dl) * lerpf(1.0, dim, 0.6)
	_env.ambient_light_color = Color(0.86, 0.87, 0.92).lerp(Color(0.62, 0.64, 0.80), 1.0 - dl)
	_env.fog_light_color = sky; _env.fog_light_energy = 0.8; _env.fog_density = 0.0016 if kind == "fog" else 0.00013
	_rain.emitting = kind == "rain"
	var cam := get_viewport().get_camera_3d()
	if cam: _rain.global_position = Vector3(cam.global_position.x, 0, cam.global_position.z) + Vector3(0, 25, 0) - cam.global_basis.z * 20.0 * Vector3(1, 0, 1)
