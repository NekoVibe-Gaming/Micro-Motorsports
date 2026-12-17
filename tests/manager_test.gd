extends SceneTree
## Headless M7: Tier 4–5, Steppe/Metropole, Fabrik + Autotransporter, Wagenverkauf an Städte, Überführung (kreuzungsfrei),
## eigene Strecke + Streckeneditor (Bewertung), Rennserie mit Kalender/Meisterschaft, Sponsoren/Miete, Save/Load v4.
const SAVE := "user://test_m7.json"
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	await process_frame
	var GC = root.get_node("GameClock"); var EC = root.get_node("Economy"); var PR = root.get_node("Progress"); var SS = root.get_node("SaveSystem")
	var EM = root.get_node("EventManager"); var TS = root.get_node("TrafficSim"); EM.rng.seed = 7; root.get_node("Telemetry").enabled = false
	var hud = main.get_node("HUD"); var rb = main.get_node("RoadBuilder")
	hud.close_menu()
	var fails := []
	var c := func(name: String, v: bool) -> void:
		if not v: print("FAIL ", name); fails.append(name)
	EC.add(2000000, 3000)
	c.call("no overpass t1", not rb.build(Vector3i(-20,0,-10), Vector3i(-12,0,-10), false, 3))
	for i in 2: PR.tier_up()
	c.call("no factory t3", main.place_building("factory", Vector3i(-36,0,0)) == null)
	c.call("tier4", PR.tier_up() and PR.tier == 4)
	c.call("no metro t4", not PR.unlock("metro"))
	c.call("steppe", PR.unlock("steppe") and main.has_node("Rallyepiste") and main.has_node("Oasenstadt"))
	c.call("factory", main.place_building("factory", Vector3i(-36,0,0)) != null)
	# Überführung über eine Nord-Süd-Straße: keine Verbindung am Kreuzungspunkt
	c.call("road under", rb.build(Vector3i(-16,0,-14), Vector3i(-16,0,-6)))
	var m0: int = EC.money
	c.call("overpass", rb.build(Vector3i(-20,0,-10), Vector3i(-12,0,-10), false, 3) and EC.money == m0 - 480)
	c.call("overpass no junction", TS.route(Vector3i(-20,0,-10), Vector3i(-16,0,-14)).size() == 0 and TS.route(Vector3i(-20,0,-10), Vector3i(-12,0,-10)).size() == 2)
	for r in [[-40,-6,-36,0], [-36,0,-50,0], [-50,0,-50,10], [-50,10,-46,10], [-36,0,-26,0], [-26,0,-26,20], [-26,20,-32,20]]:
		c.call("road %s" % [r], rb.build(Vector3i(r[0],0,r[1]), Vector3i(r[2],0,r[3])))
	c.call("tier5", PR.tier_up() and PR.tier == 5)
	c.call("metro", PR.unlock("metro") and main.has_node("Stadtkurs"))
	var ci = main.place_building("circuit", Vector3i(-14,0,20))
	c.call("circuit", ci != null and ci.own and ci.is_in_group("track") and ci.is_in_group("circuit"))
	c.call("bad layout", not ci.set_layout([[-14,20],[-13,20],[-13,21]]) and not ci.set_layout([[-40,20],[-8,14],[-8,24],[-20,24]]))
	var pts := [[-20,14],[-8,14],[-8,24],[-14,27],[-20,24]]
	var chk: Dictionary = ci.layout_check(pts)
	m0 = EC.money
	c.call("layout", ci.set_layout(pts) and ci.rating > 1.0 and EC.money == m0 - chk.cost and ci.has_node("Layout"))
	print("LAYOUT ", chk)
	for r in [[-8,-4,2,0], [-7,5,2,0], [2,0,10,6], [0,12,10,6], [0,12,-14,20]]:
		c.call("road %s" % [r], rb.build(Vector3i(r[0],0,r[1]), Vector3i(r[2],0,r[3])))
	c.call("series needs own", not EM.start_series(["Kartbahn", "Rallyepiste"]))
	m0 = EC.money
	c.call("series", EM.start_series(["Eigene Strecke 1", "Kartbahn"]) and EC.money == m0 - EM.SERIES_FEE and EM.series_track() == "Eigene Strecke 1")
	var weeks := []
	EM.week_finished.connect(func(w): weeks.append(w); print("WEEK ", EM.week_text().replace("\n", " | ")))
	GC.speed = 10.0
	var frames := 0
	while weeks.size() < 1 and frames < 30000:
		await process_frame; frames += 1
	c.call("rent+sponsor", weeks[0].rent > 0 and weeks[0].sponsor > 0 and EM.series.round == 1)
	c.call("series race", weeks[0].races.any(func(r): return r.series and r.track == "Eigene Strecke 1"))
	GC.speed = 0.0
	c.call("save", SS.save(SAVE))
	var before: Dictionary = SS.snapshot()
	var st_before := str(EM.standings())
	c.call("load", SS.load_game(SAVE))
	await process_frame; await process_frame
	var after: Dictionary = SS.snapshot()
	for k in ["day", "money", "rep", "net", "tier", "regions", "placed", "layouts", "season"]:
		if str(before[k]) != str(after[k]): c.call("mismatch " + k, false); print(before[k], " vs ", after[k])
	c.call("series loaded", str(EM.standings()) == st_before and EM.series.round == 1)
	main = current_scene
	c.call("loaded circuit", main.get_node("Eigene Strecke 1").rating > 1.0 and main.has_node("Fabrik 1") and main.has_node("Stadtkurs"))
	weeks.clear()
	EM.week_finished.connect(func(w): weeks.append(w))
	var sold := [0]
	root.get_node("OrderManager").delivered.connect(func(o): if o.to.kind == "city": sold[0] += 1)
	GC.speed = 10.0
	frames = 0
	while weeks.size() < 2 and frames < 60000:
		await process_frame; frames += 1
	c.call("season done", EM.series.is_empty() and EM.season == 1 and weeks[0].series.begins_with("Meister"))
	c.call("cars sold", sold[0] > 0)
	print("RESULT money=%d rep=%d tier=%d day=%d sold=%d champ=%s" % [EC.money, EC.reputation, PR.tier, GC.day, sold[0], weeks[0].series])
	var ok := fails.is_empty()
	print("PASS" if ok else "FAIL")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	quit(0 if ok else 1)
