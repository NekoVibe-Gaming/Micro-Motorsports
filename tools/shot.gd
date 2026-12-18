extends Node
## Screenshots: xvfb-run godot -s tools/run.gd -- shot /tmp/out  (Übersicht, Strecke nah, Stadt, Werkstatt-Menü)
var main: Node

func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "/tmp/shot"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main); get_tree().current_scene = main
	await get_tree().process_frame
	var CT = load("res://tests/core_test.gd")
	var ws = get_tree().get_nodes_in_group("workshops")[0]; var tr = get_tree().get_nodes_in_group("tracks")[0]
	var dp = get_tree().get_nodes_in_group("depots")[0]; var town = get_tree().get_nodes_in_group("towns")[0]
	CT.connect_cells(ws.entrance_cell(), tr.entrance_cell()); CT.connect_cells(dp.entrance_cell(), ws.entrance_cell()); CT.connect_cells(town.road_cells[-1], tr.entrance_cell())
	EconomyManager.money = 90000; EconomyManager.fame = 260
	var dr = main.create_site("drift", Rect2i(54, 16, 13, 13), Vector2i(-1, 6))
	var ra = main.create_site("rally", Rect2i(14, 36, 17, 12), Vector2i(8, -1))
	var gt = main.create_site("gt", Rect2i(34, 37, 22, 13), Vector2i(2, -1))
	var w2 = main.create_site("workshop", Rect2i(30, 14, 3, 2), Vector2i(1, 2)); w2.car.set_class("gt")
	var w3 = main.create_site("workshop", Rect2i(40, 14, 3, 2), Vector2i(1, 2)); w3.car.set_class("rally")
	for s in [dr, ra, gt]: s._t = 18.0
	CT.connect_cells(tr.entrance_cell(), dr.entrance_cell()); CT.connect_cells(ws.entrance_cell(), ra.entrance_cell()); CT.connect_cells(tr.entrance_cell(), gt.entrance_cell())
	CT.connect_cells(w2.entrance_cell(), gt.entrance_cell()); CT.connect_cells(w3.entrance_cell(), ra.entrance_cell())
	GameClock.speed = 3.0
	tr._t = 22.0
	var rig: Node3D = main.rig
	for i in 300: await get_tree().process_frame
	GameClock.speed = 1.0
	while tr.state != "racing": await get_tree().process_frame
	for i in 200: await get_tree().process_frame
	rig.position = Vector3(0, 0, 4); rig.rotation.y = 0.0; rig._zoom_target = 215.0; rig.zoom = 215.0
	await _snap(out + "_welt.png")
	rig.position = tr.global_position + Vector3(4, 0, 4); rig.zoom = 62.0; rig._zoom_target = 62.0; rig.rotation.y = -0.4
	await _snap(out + "_strecke.png")
	for p in [[dr, "_drift.png"], [ra, "_rallye.png"], [gt, "_gt.png"]]:
		rig.position = p[0].global_position; rig.zoom = 80.0; rig._zoom_target = 80.0; rig.rotation.y = 0.0
		await _snap(out + p[1])
	rig.position = GridManager.to_world(Vector2i(14, 10)); rig.zoom = 70.0; rig._zoom_target = 70.0; rig.rotation.y = 0.3
	await _snap(out + "_stadt.png")
	if not tr.runners.is_empty():
		rig.follow_target(tr.runners[0]); for i in 90: await get_tree().process_frame
		await _snap(out + "_follow.png")
	rig.follow_target(null)
	w2.car.install(PartsDB.get_part("spoiler_gt")); w2.car.install(PartsDB.get_part("eng_race")); w2.car.install(PartsDB.get_part("tire_slick"))
	w2.state = "home"
	main.hud.open_workshop(w2)
	await _snap(out + "_werkstatt.png")
	get_tree().quit()

func _snap(p: String) -> void:
	for i in 12: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p)
	print("shot ", p)
