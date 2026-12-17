extends SceneTree
## Headless M3: Kette + Stadt → Strecke, 2 Wochen simulieren, Rennen + Fans prüfen.
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var TS = root.get_node("TrafficSim"); var GC = root.get_node("GameClock"); var EC = root.get_node("Economy"); var EM = root.get_node("EventManager")
	EM.rng.seed = 42
	TS.add_road(Vector3i(-8,0,-4), Vector3i(2,0,0))
	TS.add_road(Vector3i(-7,0,5), Vector3i(2,0,0))
	TS.add_road(Vector3i(2,0,0), Vector3i(10,0,6))
	TS.add_road(Vector3i(0,0,12), Vector3i(10,0,6))
	var reports := []
	EM.race_finished.connect(func(r): reports.append(r); print("RACE ", EM.report_text()))
	GC.speed = 10.0
	var frames := 0
	while GC.day < 15 and frames < 20000:
		await process_frame
		frames += 1
	print("RESULT money=%d rep=%d day=%d frames=%d" % [EC.money, EC.reputation, GC.day, frames])
	var ok: bool = reports.size() == 2 and reports.any(func(r): return r.fans > 0) and reports.any(func(r): return r.places.size() > 0)
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
