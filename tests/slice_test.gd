extends SceneTree
## Headless M5 Vertical Slice: Bot-Playthrough (Straßen, Kreisel, Abriss), 2 Wochen, Ziele, Save/Load-Roundtrip.
const SAVE := "user://test_save.json"
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	await process_frame
	var GC = root.get_node("GameClock"); var EC = root.get_node("Economy"); var TS = root.get_node("TrafficSim"); var SS = root.get_node("SaveSystem")
	root.get_node("EventManager").rng.seed = 7; root.get_node("Telemetry").enabled = false
	var hud = main.get_node("HUD"); var rb = main.get_node("RoadBuilder")
	var ok: bool = hud.menu.visible and GC.speed == 0.0 # Titelmenü pausiert
	hud.close_menu()
	ok = ok and rb.build(Vector3i(-8,0,-4), Vector3i(2,0,0)) and rb.build(Vector3i(-7,0,5), Vector3i(2,0,0))
	ok = ok and rb.build(Vector3i(2,0,0), Vector3i(10,0,6)) and rb.build(Vector3i(0,0,12), Vector3i(10,0,6))
	# Abriss: Umweg bauen und wieder entfernen, Netz bleibt intakt
	var m0: int = EC.money
	ok = ok and rb.build(Vector3i(2,0,0), Vector3i(2,0,8)) and rb.demolish_at(Vector3i(2,0,5))
	ok = ok and EC.money == m0 - 40 and rb.segments.size() == 4 and not TS.is_road(Vector3i(2,0,5))
	ok = ok and TS.route(Vector3i(-8,0,-4), Vector3i(10,0,6)).size() > 2
	ok = ok and not rb.place_roundabout(Vector3i(2,0,0)) # erst ab Tier 2
	root.get_node("Progress").tier = 2
	ok = ok and rb.place_roundabout(Vector3i(2,0,0)) and not rb.place_roundabout(Vector3i(30,0,30))
	print("CHECK build=", ok)
	GC.speed = 10.0
	var frames := 0
	while GC.day < 15 and frames < 20000:
		await process_frame; frames += 1
	var g: Array = hud.goals(1)
	print("GOALS ", g.map(func(x): return x[1]))
	ok = ok and g[0][1] and g[1][1] and g[2][1] and g[3][1]
	GC.speed = 0.0
	ok = ok and SS.save(SAVE)
	var before: Dictionary = SS.snapshot()
	ok = ok and SS.load_game(SAVE)
	await process_frame; await process_frame
	var after: Dictionary = SS.snapshot()
	for k in ["day", "money", "rep", "net", "buildings", "races"]:
		if str(before[k]) != str(after[k]): ok = false; print("MISMATCH ", k, " ", before[k], " vs ", after[k])
	ok = ok and after.orders.size() == before.orders.size() and TS.roundabouts.size() == 1
	ok = ok and not current_scene.get_node("HUD").menu.visible # kein Titelmenü nach Laden
	print("RESULT money=%d rep=%d day=%d frames=%d" % [EC.money, EC.reputation, GC.day, frames])
	print("PASS" if ok else "FAIL")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	quit(0 if ok else 1)
