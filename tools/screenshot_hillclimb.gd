extends SceneTree
## Screenshots Gebirgspass: Welt-Übersicht, Schotter-Tuner im Bergdorf, Bergrennen (Drift in Kehre: Verfolger, Ego, Diorama).
## xvfb-run godot --script tools/screenshot_hillclimb.gd -- <out_dir>
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	var eco: Node = root.get_node("EconomyManager")
	eco.persist = false
	eco.reset()
	var w = load("res://scenes/world/diorama_world.tscn").instantiate()
	root.add_child(w)
	await process_frame
	w.camera.world_target = w.mountain_position + Vector3(0, 40, -110)
	w.camera._zoom_goal = 1.05
	w.camera._zoom = 1.05
	await create_timer(1.5).timeout
	await _shot(out + "/hc_pass.png")
	w.enter_mountain_garage()
	eco.money = 3000
	for id in [&"r_engine_turbo", &"r_tires_gravel", &"r_aero_bigwing"]:
		w.ui.part_chosen.emit(RallyFactory.find_part(id))
	await create_timer(2.0).timeout
	await _shot(out + "/hc_werkstatt.png")
	w.start_race()
	var r: RacerMovement = w.player_racer
	var pins: Array = JSON.parse_string(FileAccess.get_file_as_string(w.hillclimb_json)).hairpins
	var views := [CameraDirector.RaceView.CHASE, CameraDirector.RaceView.COCKPIT, CameraDirector.RaceView.DIORAMA]
	var names := ["chase", "ego", "diorama"]
	for k in 3:
		var s: float = pins[k + 1]
		Engine.time_scale = 4.0
		while r.track_progress < s - 32.0:
			await physics_frame
		Engine.time_scale = 1.0
		w.camera.set_race_view(views[k])
		while r.drift_amount() < 0.7 and r.track_progress < s + 10.0:
			await physics_frame
		await create_timer(0.25).timeout
		await _shot(out + "/hc_drift_%s.png" % names[k])
	quit()

func _shot(p: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
	print("shot ", p)
