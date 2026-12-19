class_name PhotoFlash
extends Node3D
## Fotoblitze der Zuschauer: kleiner Pool aus OmniLight3D + leuchtendem Billboard, zufällig an den Zuschauergruppen.
## Blitzrate steigt stark, wenn das verfolgte Fahrzeug (target) nah an einer Gruppe vorbeifährt.

@export var target: Node3D
## Blitze pro Sekunde je Gruppe: Grundrate .. bei Vorbeifahrt (näher als near_dist).
@export var rate: Vector2 = Vector2(0.04, 3.5)
@export var near_dist: float = 45.0
@export var pool_size: int = 8
@export var flash_time: float = 0.09

var groups: Array[Node3D] = []
var flashes: int = 0
var _pool: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func setup(spectator_groups: Array[Node3D]) -> void:
	groups = spectator_groups
	_rng.randomize()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.97, 0.9)
	mat.emission_energy_multiplier = 6.0
	var q := QuadMesh.new()
	q.size = Vector2(0.45, 0.45)
	q.material = mat
	for i in pool_size:
		var l := OmniLight3D.new()
		l.omni_range = 5.0
		l.light_color = Color(0.92, 0.95, 1.0)
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		var m := MeshInstance3D.new()
		m.mesh = q
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		_pool.append({"light": l, "mesh": m, "t": 0.0})


func _process(delta: float) -> void:
	for f in _pool:
		if f.t > 0.0:
			f.t -= delta
			var k: float = clampf(f.t / flash_time, 0.0, 1.0)
			(f.light as OmniLight3D).light_energy = 9.0 * k
			if f.t <= 0.0:
				(f.light as OmniLight3D).visible = false
				(f.mesh as MeshInstance3D).visible = false
	for g in groups:
		if not is_instance_valid(g) or not g.is_visible_in_tree():
			continue
		var r := rate.x
		if target and is_instance_valid(target):
			var d := g.global_position.distance_to(target.global_position)
			r = lerpf(rate.y, rate.x, clampf(d / near_dist, 0.0, 1.0))
		if _rng.randf() < r * delta:
			fire(g)


## Einen Blitz in Kopfhöhe zufällig in der Gruppe auslösen (freier Pool-Platz, sonst nichts).
func fire(g: Node3D) -> bool:
	for f in _pool:
		if f.t <= 0.0:
			var p := g.global_position + Vector3(_rng.randf_range(-5.0, 5.0), _rng.randf_range(1.7, 2.1), _rng.randf_range(-5.0, 5.0))
			(f.light as OmniLight3D).global_position = p
			(f.mesh as MeshInstance3D).global_position = p
			(f.light as OmniLight3D).visible = true
			(f.mesh as MeshInstance3D).visible = true
			f.t = flash_time
			flashes += 1
			return true
	return false
