extends SceneTree
## 1.0-Übersicht: Straßennetz (Spuren, Kreuzungen), Logistik, Rennen. Ausgabe: Pfad als User-Arg, optional Zoom + Ziel-Zelle.
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	await process_frame
	var hud = main.get_node("HUD"); hud.close_menu()
	root.get_node("Economy").add(200000, 1000)
	var rb = main.get_node("RoadBuilder")
	for r in [[-8,-4,2,-4], [2,-4,2,0], [-7,5,2,5], [2,0,2,5], [2,5,8,5], [8,5,8,6], [8,6,10,6], [0,12,0,5], [-8,-4,-8,5], [-8,5,-7,5], [2,0,6,0], [6,0,6,5]]: rb.build(Vector3i(r[0],0,r[1]), Vector3i(r[2],0,r[3]))
	rb.place_light(Vector3i(2,0,5))
	var args := OS.get_cmdline_user_args()
	var cam = main.get_node("CameraRig")
	if args.size() > 1: cam._zoom_target = float(args[1]); cam.zoom = cam._zoom_target
	if args.size() > 3: cam.position = Vector3(float(args[2]), 0, float(args[3])) * root.get_node("TrafficSim").GRID
	var GC = root.get_node("GameClock"); GC.speed = 3.0
	if args.size() > 5: GC.day = int(args[5]); GC.speed = 0.3
	for i in int(args[4]) if args.size() > 4 else 300: await process_frame
	hud.report.visible = false
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	print("vehicles ", root.get_node("Fleet").vehicles.size())
	quit()
