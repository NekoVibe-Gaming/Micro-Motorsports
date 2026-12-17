extends MeshInstance3D
## Fährt einen Pfad ab; bremst bei Stau. Meldet Last an TrafficSim.
signal arrived
const BASE_SPEED := 8.0
var path: PackedVector3Array
var cargo := "parts"
var _i := 0

func _ready() -> void:
	var b := BoxMesh.new(); b.size = Vector3(1.0, 0.8, 1.8) if cargo == "parts" else Vector3(1.4, 1.2, 3.0); mesh = b
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.95, 0.85, 0.4) if cargo == "parts" else Color(0.9, 0.3, 0.3)
	material_override = m
	position = path[0] + Vector3.UP * 0.5
	TrafficSim.add_load(position, 1)

func _process(dt: float) -> void:
	if _i >= path.size():
		TrafficSim.add_load(position, -1)
		arrived.emit(); queue_free(); return
	var target := path[_i] + Vector3.UP * 0.5
	var jam := TrafficSim.congestion(position)
	var speed := BASE_SPEED / (1.0 + 0.4 * maxi(0, jam - 1))
	var before := TrafficSim.snap(position)
	position = position.move_toward(target, speed * dt * GameClock.speed)
	if position.distance_to(target) > 0.01:
		look_at(target, Vector3.UP)
	if TrafficSim.snap(position) != before:
		TrafficSim.add_load(Vector3(before) * TrafficSim.GRID, -1)
		TrafficSim.add_load(position, 1)
	if position.distance_to(target) < 0.05:
		_i += 1
