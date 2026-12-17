extends SceneTree
## Rendert Startregion nach ~1 Spieltag und speichert user://shot.png (nicht headless starten).
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.get_node("HUD").close_menu()
	var rb = main.get_node("RoadBuilder")
	rb.build(Vector3i(-8,0,-4), Vector3i(2,0,0)); rb.build(Vector3i(-7,0,5), Vector3i(2,0,0))
	rb.build(Vector3i(2,0,0), Vector3i(10,0,6)); rb.build(Vector3i(0,0,12), Vector3i(10,0,6))
	rb.place_roundabout(Vector3i(2,0,0))
	main.get_node("CameraRig").position = Vector3(18, 0, 20); main.get_node("CameraRig")._zoom_target = 60.0; main.get_node("HUD").toggle_heatmap()
	root.get_node("GameClock").speed = 3.0
	for i in 240: await process_frame
	var hud = main.get_node("HUD"); hud.set_tool("info"); hud.select(main.get_node("Werkstatt"))
	await process_frame; await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "user://shot.png")
	quit()
