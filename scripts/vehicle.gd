extends Node3D
## Fährt die Fahrspur eines Knotenpfads ab (rechts versetzt, Bögen in Kurven). Hält Abstand zum Vordermann (Fleet),
## wartet an roter Ampel, Prioritätsspur am Event-Wochenende (außer Fans). Keine eigenen Meshes/_process – Fleet tickt.
signal arrived
const BASE_SPEED := 9.0
const STOP_LOOK := 1.4 # Haltelinie: Blick so weit voraus in den Ampelknoten
const ACCEL := 6.0
const LENGTH := {"parts": 3.3, "truck": 5.3, "kart": 5.0, "racecar": 6.6, "carrier": 7.2, "fan": 2.5}
var path: PackedVector3Array # Knotenpfad
var cargo := "parts"
var acc := 0.0 # aufgelaufene dt (LOD)
var length := 2.6
var load := 1 # Ladung (Teile/Wagen) – Anzeige
var speed := 0.0
var wait := 0.0 # Zeit im Stillstand hinter Vordermann (Deadlock-Schutz)
var lane: PackedVector3Array
var _i := 1

func _ready() -> void:
	add_to_group("vehicle")
	lane = TrafficSim.lane_path(path)
	length = LENGTH.get(cargo.trim_suffix("_t"), 2.6)
	position = lane[0] + Vector3.UP * 0.08
	if lane.size() > 1: basis = Basis.looking_at(lane[1] - lane[0], Vector3.UP)
	TrafficSim.add_load(position, 1)
	Fleet.register(self)

## false = angekommen (Fleet entfernt).
func tick(dt: float) -> bool:
	if _i >= lane.size():
		TrafficSim.add_load(position, -1)
		arrived.emit(); queue_free(); return false
	dt *= GameClock.speed
	var target := lane[_i] + Vector3.UP * 0.08
	var before := TrafficSim.snap(position)
	var dir := target - position
	var fwd := -basis.z
	var want := BASE_SPEED * Weather.speed_mult
	var lc := TrafficSim.snap(position + fwd * STOP_LOOK)
	if lc != before and TrafficSim.lights.has(lc) and not TrafficSim.light_green(fwd):
		want = 0.0
	elif Fleet.blocked(self):
		wait += dt
		if wait < 4.0: want = 0.0
	else:
		wait = 0.0
	if want > 0.0:
		var jam := 0 if cargo != "fan" and TrafficSim.prio_active(before) else TrafficSim.congestion(position)
		want /= 1.0 + 0.15 * maxi(0, jam - 2)
		if _i < lane.size() - 1 and dir.normalized().dot((lane[_i + 1] - lane[_i]).normalized()) < 0.9: want *= 0.6 # Kurve
	speed = want if want < speed else move_toward(speed, want, ACCEL * dt)
	var step := speed * dt
	while step > 0.0 and _i < lane.size():
		target = lane[_i] + Vector3.UP * 0.08
		var d := position.distance_to(target)
		if d <= step:
			position = target; step -= d; _i += 1
		else:
			position = position.move_toward(target, step); step = 0.0
	if _i < lane.size():
		var look := lane[_i] + Vector3.UP * 0.08 - position
		if look.length() > 0.05: basis = Basis.looking_at(look, Vector3.UP)
	if wait >= 6.0: wait = 0.0
	if TrafficSim.snap(position) != before:
		TrafficSim.add_load(Vector3(before) * TrafficSim.GRID, -1)
		TrafficSim.add_load(position, 1)
	return true
