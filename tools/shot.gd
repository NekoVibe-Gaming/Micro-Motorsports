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
	EconomyManager.money = 20000
	GameClock.speed = 3.0
	tr._t = 22.0
	var rig: Node3D = main.rig
	for i in 300: await get_tree().process_frame
	GameClock.speed = 1.0
	while tr.state != "racing": await get_tree().process_frame
	for i in 200: await get_tree().process_frame
	rig.position = Vector3(0, 0, 4); rig.rotation.y = 0.0; rig._zoom_target = 175.0; rig.zoom = 175.0
	await _snap(out + "_welt.png")
	rig.position = tr.global_position + Vector3(4, 0, 4); rig.zoom = 62.0; rig._zoom_target = 62.0; rig.rotation.y = -0.4
	await _snap(out + "_strecke.png")
	rig.position = GridManager.to_world(Vector2i(14, 10)); rig.zoom = 70.0; rig._zoom_target = 70.0; rig.rotation.y = 0.3
	await _snap(out + "_stadt.png")
	if not tr.runners.is_empty():
		rig.follow_target(tr.runners[0]); for i in 90: await get_tree().process_frame
		await _snap(out + "_follow.png")
	rig.follow_target(null)
	ws.car.install(PartsDB.get_part("spoiler_small")); ws.car.install(PartsDB.get_part("eng_sport")); ws.car.install(PartsDB.get_part("tire_slick"))
	main.hud.open_workshop(ws)
	await _snap(out + "_werkstatt.png")
	get_tree().quit()

func _snap(p: String) -> void:
	for i in 12: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p)
	print("shot ", p)
