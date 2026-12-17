extends SceneTree
## M6-Übersicht: Tier 3, Küste frei, Gebirge unter Wolken, Tuner/Depot/Schnellstraße. Ausgabe: Pfad als User-Arg.
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var hud = main.get_node("HUD"); hud.close_menu()
	var PR = root.get_node("Progress"); root.get_node("Economy").add(100000, 500)
	PR.tier_up(); PR.unlock("coast"); PR.tier_up()
	main.place_building("tuner", Vector3i(6,0,-2)); main.place_building("depot", Vector3i(-2,0,-6)); main.place_building("workshop", Vector3i(38,0,4))
	var rb = main.get_node("RoadBuilder")
	for r in [[-8,-4,2,0], [-7,5,2,0], [2,0,6,-2], [6,-2,10,6], [0,12,10,6], [-8,-4,-2,-6], [-2,-6,2,0], [34,-8,38,4], [36,16,44,4], [10,6,38,4]]:
		rb.build(Vector3i(r[0],0,r[1]), Vector3i(r[2],0,r[3]), false, 2 if r[0] == 10 else 1)
	main.get_node("CameraRig").position = Vector3(70, 0, -20); main.get_node("CameraRig")._zoom_target = 120.0
	root.get_node("GameClock").speed = 3.0
	for i in 200: await process_frame
	hud.toggle_license()
	await process_frame; await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "user://shot.png")
	quit()
