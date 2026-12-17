extends SceneTree
## Headless M6 Balancing: Bot mit Grundnetz, N Wochen, Woche in der Tier 2 / Küste leistbar wären.
## Ziel: Tier 2 frühestens Woche 5 (vorher: Woche 2). Ausgabe je Woche: Geld, Ruf.
const WEEKS := 8
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	await process_frame
	var GC = root.get_node("GameClock"); var EC = root.get_node("Economy"); 
	root.get_node("EventManager").rng.seed = 3; root.get_node("Telemetry").enabled = false
	main.get_node("HUD").close_menu()
	var rb = main.get_node("RoadBuilder")
	rb.build(Vector3i(-8,0,-4), Vector3i(2,0,0)); rb.build(Vector3i(-7,0,5), Vector3i(2,0,0))
	rb.build(Vector3i(2,0,0), Vector3i(10,0,6)); rb.build(Vector3i(0,0,12), Vector3i(10,0,6))
	GC.speed = 10.0
	var t2 := [-1]
	GC.week_passed.connect(func(w):
		await process_frame # Rennabrechnung abwarten
		print("WEEK %d money=%d rep=%d" % [w, EC.money, EC.reputation])
		if t2[0] < 0 and EC.money >= 5000 and EC.reputation >= 50: t2[0] = w)
	var frames := 0
	while GC.day < WEEKS * 7 + 1 and frames < 100000:
		await process_frame; frames += 1
	print("RESULT money=%d rep=%d day=%d tier2_week=%d" % [EC.money, EC.reputation, GC.day, t2[0]])
	var ok: bool = t2[0] < 0 or t2[0] >= 5
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
