extends SceneTree
## 0.9-Übersicht: Ampel, Brücke, Tunnel, Prioritätsspur, Fahrzeuge (MultiMesh), Abend + Regen, Englisch. Ausgabe: Pfad als User-Arg.
func _initialize() -> void:
	TranslationServer.set_locale("en")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	await process_frame
	var hud = main.get_node("HUD"); hud.close_menu()
	var PR = root.get_node("Progress"); root.get_node("Economy").add(200000, 1000)
	for i in 2: PR.tier_up()
	var rb = main.get_node("RoadBuilder"); var TS = root.get_node("TrafficSim")
	for r in [[-8,-4,2,0], [-7,5,2,0], [0,12,10,6], [-8,-4,-8,8]]: rb.build(Vector3i(r[0],0,r[1]), Vector3i(r[2],0,r[3]))
	rb.build(Vector3i(2,0,0), Vector3i(10,0,6), false, TS.PRIORITY)
	rb.build(Vector3i(-4,0,-6), Vector3i(-4,0,8), false, TS.BRIDGE)
	rb.build(Vector3i(6,0,-8), Vector3i(14,0,-8), false, TS.TUNNEL)
	rb.place_light(Vector3i(2,0,0))
	var GC = root.get_node("GameClock"); GC.speed = 3.0
	for i in 400: await process_frame
	GC.speed = 0.2; GC.day = 1; GC._t = 18.5; root.get_node("Weather").kind = "rain"
	for i in 120: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	var s = main.get_node("Sun"); print("vehicles ", root.get_node("Fleet").vehicles.size(), " sun ", s.light_energy, " ", s.rotation_degrees, " dl ", root.get_node("Weather").daylight(), " t ", root.get_node("Weather").time_of_day(), " ", GC.day, " ", GC._t, " ", root.get_node("Settings").daynight)
	quit()
