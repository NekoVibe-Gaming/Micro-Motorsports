extends SceneTree
## M7-Übersicht: Tier 5, eigene Strecke mit Editor-Layout, Überführung, Fabrik, Serie. Ausgabe: Pfad als User-Arg.
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	await process_frame
	var hud = main.get_node("HUD"); hud.close_menu()
	var PR = root.get_node("Progress"); root.get_node("Economy").add(2000000, 3000)
	for i in 4: PR.tier_up()
	PR.unlock("metro")
	main.place_building("factory", Vector3i(-14,0,0))
	var ci = main.place_building("circuit", Vector3i(-14,0,20))
	ci.set_layout([[-20,14],[-8,14],[-8,24],[-14,27],[-20,24]])
	var rb = main.get_node("RoadBuilder")
	for r in [[-8,-4,2,0], [-7,5,2,0], [2,0,10,6], [0,12,10,6], [0,12,-14,20], [-8,-4,-14,0], [-14,0,0,12]]:
		rb.build(Vector3i(r[0],0,r[1]), Vector3i(r[2],0,r[3]))
	rb.build(Vector3i(-4,0,2), Vector3i(-4,0,14), false, 3)
	root.get_node("EventManager").start_series(["Eigene Strecke 1", "Kartbahn"])
	main.get_node("CameraRig").position = Vector3(-50, 0, 70); main.get_node("CameraRig")._zoom_target = 60.0
	root.get_node("GameClock").speed = 3.0
	for i in 200: await process_frame
	hud.toggle_license()
	await process_frame; await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "user://shot.png")
	quit()
