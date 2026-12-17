extends SceneTree
## Headless M6: Tier 2–3, Regionen (Küste), gesperrte Straßen, platzierte Werkstatt/Tuner/Depot, Schnellstraße,
## getunte Wagen im Rennen, Save/Load-Roundtrip v3.
const SAVE := "user://test_m6.json"
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	await process_frame
	var GC = root.get_node("GameClock"); var EC = root.get_node("Economy"); var PR = root.get_node("Progress"); var SS = root.get_node("SaveSystem")
	var EM = root.get_node("EventManager"); EM.rng.seed = 5; root.get_node("Telemetry").enabled = false
	var hud = main.get_node("HUD"); var rb = main.get_node("RoadBuilder")
	hud.close_menu()
	var fails := []
	var c := func(name: String, v: bool) -> void:
		if not v: print("FAIL ", name); fails.append(name)
	c.call("locked road", not rb.build(Vector3i(10,0,6), Vector3i(30,0,6)))
	c.call("no tier", not PR.tier_up() and not PR.unlock("coast"))
	EC.add(100000, 500)
	c.call("tier2", PR.tier_up() and PR.tier == 2 and EC.money == 97000)
	c.call("no tuner at t2", main.place_building("tuner", Vector3i(6,0,-2)) == null)
	c.call("coast", PR.unlock("coast") and main.has_node("Küstenring") and main.has_node("Teile Hafen"))
	await process_frame
	c.call("cloud removed", not main.has_node("Cloud_coast") and main.has_node("Cloud_mountain"))
	c.call("mountain locked", not rb.build(Vector3i(0,0,-10), Vector3i(0,0,-24)))
	c.call("workshop2", main.place_building("workshop", Vector3i(38,0,-5)) != null)
	c.call("no overlap", main.place_building("workshop", Vector3i(39,0,-4)) == null)
	c.call("no express t2", not rb.build(Vector3i(38,0,-5), Vector3i(44,0,-5), false, 2))
	c.call("tier3", PR.tier_up() and PR.tier == 3)
	c.call("tuner", main.place_building("tuner", Vector3i(6,0,-2)) != null)
	c.call("depot", main.place_building("depot", Vector3i(-2,0,-6)) != null)
	for r in [[-8,-4,2,0], [-7,5,2,0], [2,0,6,-2], [6,-2,10,6], [0,12,10,6], [-8,-4,-2,-6], [-2,-6,2,0], [34,-8,38,-5], [36,16,46,16], [46,16,46,4], [46,4,44,4], [44,-5,44,4]]:
		c.call("road %s" % [r], rb.build(Vector3i(r[0],0,r[1]), Vector3i(r[2],0,r[3])))
	var m0: int = EC.money
	c.call("express", rb.build(Vector3i(38,0,-5), Vector3i(44,0,-5), false, 2) and EC.money == m0 - 150 and root.get_node("TrafficSim").wide.size() == 7)
	var reports := []
	EM.race_finished.connect(func(r): reports.append(r); print("RACE ", EM.report_text(), " tuned=", r.tuned))
	GC.speed = 10.0
	var frames := 0
	while GC.day < 15 and frames < 30000:
		await process_frame; frames += 1
	c.call("tuned raced", reports.any(func(r): return r.tuned > 0))
	c.call("coast raced", reports.any(func(r): return r.track == "Küstenring" and r.places.size() > 0))
	c.call("team", PR.team_level() >= 1)
	GC.speed = 0.0
	c.call("save", SS.save(SAVE))
	var before: Dictionary = SS.snapshot()
	c.call("load", SS.load_game(SAVE))
	await process_frame; await process_frame
	var after: Dictionary = SS.snapshot()
	for k in ["day", "money", "rep", "net", "buildings", "tier", "regions", "placed", "team"]:
		if str(before[k]) != str(after[k]): c.call("mismatch " + k, false); print(before[k], " vs ", after[k])
	c.call("loaded world", current_scene.has_node("Küstenring") and current_scene.has_node("Tuningfirma 1") and not current_scene.has_node("Cloud_coast"))
	print("RESULT money=%d rep=%d tier=%d day=%d races=%d" % [EC.money, EC.reputation, PR.tier, GC.day, reports.size()])
	var ok := fails.is_empty()
	print("PASS" if ok else "FAIL")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	quit(0 if ok else 1)
