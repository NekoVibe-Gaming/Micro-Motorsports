class_name GravelDust
extends Node3D
## Braune Schotter-Staubfahne hinter den Hinterrädern (GPUParticles3D in Weltkoordinaten).
## Stärke folgt racer.current_speed und racer.drift_angle; an ein ModularVehicle mit tire_mounts (RL/RR = Index 2, 3) hängen.
## Zusätzlich eine seitliche Schotter-Fontäne (spray), die im Drift zur Kurvenaußenseite geworfen wird.

@export var racer: RacerMovement
@export var color: Color = Color(0.52, 0.37, 0.23, 0.9)
@export var min_speed: float = 3.0
@export var amount: int = 170

var emitters: Array[GPUParticles3D] = []
var spray: GPUParticles3D


## Hängt je Hinterrad einen Emitter an (Mount-Position des Rads, knapp über Boden).
static func attach(vehicle: ModularVehicle, r: RacerMovement) -> GravelDust:
	var d := GravelDust.new()
	d.name = "GravelDust"
	d.racer = r
	vehicle.add_child(d)
	for i in range(2, mini(4, vehicle.tire_mounts.size())):
		var p := d._make_emitter()
		var m := vehicle.tire_mounts[i]
		p.position = vehicle.to_local(m.global_position) * Vector3(1, 0, 1) + Vector3(0, 0.15, 0.25)
		d.add_child(p)
		d.emitters.append(p)
	d.spray = d._make_emitter(90, 0.9, 1.6)
	(d.spray.process_material as ParticleProcessMaterial).direction = Vector3(1, 0.45, 0.5)
	(d.spray.process_material as ParticleProcessMaterial).initial_velocity_max = 6.0
	(d.spray.process_material as ParticleProcessMaterial).spread = 22.0
	d.spray.position = Vector3(0, 0.2, 1.0)
	d.add_child(d.spray)
	return d


func _make_emitter(n: int = -1, life: float = 2.4, puff: float = 1.5) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount if n < 0 else n
	p.lifetime = life
	p.visibility_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 20, 60))
	p.local_coords = false
	p.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0.6, 1)
	pm.spread = 35.0
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 3.4
	pm.gravity = Vector3(0, 0.35, 0)
	pm.damping_min = 1.5
	pm.damping_max = 2.5
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.35))
	curve.add_point(Vector2(0.4, 1.6))
	curve.add_point(Vector2(1, 2.8))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.add_point(0.55, Color(color.lightened(0.12), color.a * 0.55))
	grad.set_color(grad.get_point_count() - 1, Color(color.lightened(0.2), 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(puff, puff)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color.WHITE
	m.albedo_texture = _puff_texture()
	q.material = m
	p.draw_pass_1 = q
	return p


## Weiche runde Staubwolke (radialer Verlauf, Alpha zum Rand 0).
static func _puff_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.6))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _process(_delta: float) -> void:
	if racer == null:
		return
	var v := racer.current_speed
	var on := v > min_speed
	var dr := racer.drift_amount()
	for p in emitters:
		p.emitting = on
		p.amount_ratio = clampf(v / 22.0 + dr * 0.5, 0.2, 1.0)
		p.speed_scale = clampf(0.6 + v / 30.0, 0.6, 1.6)
	if spray:
		spray.emitting = on and dr > 0.25
		spray.amount_ratio = clampf(dr, 0.2, 1.0)
		# Bug nach links (drift > 0) -> Heck steht rechts raus -> Fontäne nach rechts (+X lokal)
		var pm := spray.process_material as ParticleProcessMaterial
		var sx := 1.0 if racer.drift_angle > 0.0 else -1.0
		if pm.direction.x != sx:
			pm.direction.x = sx
