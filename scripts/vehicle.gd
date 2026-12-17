extends Node3D
## Fährt einen Pfad ab; bremst bei Stau, wartet an roter Ampel, Prioritätsspur am Event-Wochenende (außer Fans).
## 0.9: keine eigenen Meshes/_process – Fleet tickt (Sim-LOD) und zeichnet per MultiMesh.
signal arrived
const BASE_SPEED := 8.0
const STOP_DIST := 2.6 # Haltelinie vor Ampel-Knoten
var path: PackedVector3Array
var cargo := "parts"
var acc := 0.0 # aufgelaufene dt (LOD)
var _i := 0

func _ready() -> void:
	add_to_group("vehicle")
	position = path[0] + Vector3.UP * 0.12
	TrafficSim.add_load(position, 1)
	Fleet.register(self)

## false = angekommen (Fleet entfernt).
func tick(dt: float) -> bool:
	if _i >= path.size():
		TrafficSim.add_load(position, -1)
		arrived.emit(); queue_free(); return false
	var target := path[_i] + Vector3.UP * 0.12
	var before := TrafficSim.snap(position)
	var tc := TrafficSim.snap(target)
	var dir := target - position
	if tc != before and TrafficSim.lights.has(tc) and dir.length() < STOP_DIST and not TrafficSim.light_green(dir):
		return true
	var jam := 0 if cargo != "fan" and TrafficSim.prio_active(before) else TrafficSim.congestion(position)
	var speed := BASE_SPEED * Weather.speed_mult / (1.0 + 0.4 * maxi(0, jam - 1))
	position = position.move_toward(target, speed * dt * GameClock.speed)
	if dir.length() > 0.01:
		basis = Basis.looking_at(dir, Vector3.UP)
	if TrafficSim.snap(position) != before:
		TrafficSim.add_load(Vector3(before) * TrafficSim.GRID, -1)
		TrafficSim.add_load(position, 1)
	if position.distance_to(target) < 0.05:
		_i += 1
	return true
