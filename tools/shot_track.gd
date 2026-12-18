extends Node
## Strecken-Nahaufnahmen: godot -s tools/run.gd -- shot_track out_prefix
func _ready() -> void:
	SaveSystem.started = true; Settings.daynight = false
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	for i in 3: await get_tree().process_frame
	var pre: String = OS.get_cmdline_user_args()[1]
	var rig = main.get_node("CameraRig")
	var i := 0
	for t in Company.of_kind("track"):
		if not Company.bs[t].cls in ["kart", "gt"]: continue
		rig.position = Company.nodes_of[t].position
		for z in [[95.0, 0.4], [45.0, 1.2]]:
			rig._zoom_target = z[0]; rig.zoom = z[0]; rig.rotation.y = z[1]
			for f in 30: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("%s%d.png" % [pre, i]); i += 1
	get_tree().quit()
