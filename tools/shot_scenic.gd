extends Node
## Welt-Ansichten für 0.12: godot -s tools/run.gd -- shot_scenic out_prefix
func _ready() -> void:
	var root := get_tree().root
	SaveSystem.started = true; Settings.daynight = false
	var t0 := Time.get_ticks_msec()
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	print("Start ms: ", Time.get_ticks_msec() - t0)
	var hud = main.get_node("HUD")
	hud.visible = false
	var rig = main.get_node("CameraRig")
	var pre: String = OS.get_cmdline_user_args()[1]
	var only: String = OS.get_cmdline_user_args()[2] if OS.get_cmdline_user_args().size() > 2 else ""
	var deco: WorldDeco = main.deco
	var shots := [[Vector3(0, 0, 100), 520.0, 0.3, "a"], [Vector3(300, 0, 330), 110.0, 0.9, "b"], [Vector3(10, 0, 190), 75.0, 0.2, "c"],
		[Vector3(0, 0, 1060), 150.0, PI, "d"], [Vector3(-750, 0, 850), 260.0, 2.4, "e"], [Vector3(60, 0, 40), 45.0, -0.4, "f"], [Vector3(0, 0, 980), 30.0, PI, "g"], [Vector3(-560, 0, 640), 40.0, 2.4, "h"]]
	for i in 3: await get_tree().process_frame
	var tc: Vector3 = deco._trains[0].cars[3].position
	print("Zug: ", tc)
	deco.set_process(false)
	shots.append([tc, 38.0, atan2(tc.x, tc.z) + 0.9, "i"])
	for s in shots:
		if only != "" and not only.contains(s[3]): continue
		rig.position = s[0]; rig._zoom_target = s[1]; rig.zoom = s[1]; rig.rotation.y = s[2]
		for i in 8: await get_tree().process_frame
		root.get_viewport().get_texture().get_image().save_png(pre + s[3] + ".png")
	get_tree().quit()
