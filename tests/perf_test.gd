extends SceneTree
## 1.0 Sim-LOD (Spurfolge + Abstand): 600 Fahrzeuge auf 40×40-Raster. Budget: Fleet-Tick (Sim + MultiMesh) im Mittel < BUDGET_MS.
const N := 600
const BUDGET_MS := 8.0
func _initialize() -> void:
	var TS = root.get_node("TrafficSim"); var FL = root.get_node("Fleet"); var GC = root.get_node("GameClock")
	var w := Node3D.new(); root.add_child(w)
	var cam := Camera3D.new(); w.add_child(cam); cam.position = Vector3(40, 60, 40); cam.current = true
	for i in range(0, 41, 4):
		TS.add_road(Vector3i(i, 0, 0), Vector3i(i, 0, 40)); TS.add_road(Vector3i(0, 0, i), Vector3i(40, 0, i))
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var V = load("res://scripts/vehicle.gd")
	var cargos := ["parts", "car", "fan", "carrier"]
	var made := 0
	while made < N:
		var a := Vector3i(rng.randi_range(0, 10) * 4, 0, rng.randi_range(0, 10) * 4); var b := Vector3i(rng.randi_range(0, 10) * 4, 0, rng.randi_range(0, 10) * 4)
		var p: PackedVector3Array = TS.route(a, b)
		if p.size() < 2: continue
		var v = V.new(); v.path = p; v.cargo = cargos[made % 4]; w.add_child(v); made += 1
	GC.speed = 1.0
	await process_frame
	var sum := 0.0; var mx := 0.0; var n := 0
	for f in 240:
		await process_frame
		if f < 20: continue
		sum += FL.last_ms; mx = maxf(mx, FL.last_ms); n += 1
	var avg := sum / n
	print("RESULT vehicles=%d avg=%.2fms max=%.2fms" % [FL.vehicles.size(), avg, mx])
	var ok: bool = FL.vehicles.size() > N * 0.8 and avg < BUDGET_MS
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
