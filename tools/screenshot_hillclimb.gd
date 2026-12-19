extends SceneTree
## Screenshots Region 2: Welt mit Gebirge, Schotter-Tuner (getunt), Bergrennen mit Staub. Ausgabe-Ordner als User-Arg.
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	var eco: Node = root.get_node("EconomyManager")
	eco.persist = false
	eco.reset()
	var w = load("res://scenes/world/diorama_world.tscn").instantiate()
	root.add_child(w)
	await create_timer(1.0).timeout
	await _shot(out + "/hc_welt.png")
	w.enter_mountain_garage()
	eco.money = 3000
	for id in [&"r_engine_turbo", &"r_tires_gravel", &"r_aero_bigwing"]:
		w.ui.part_chosen.emit(RallyFactory.find_part(id))
	await create_timer(2.0).timeout
	await _shot(out + "/hc_werkstatt.png")
	w.start_race()
	await create_timer(13.0).timeout
	await _shot(out + "/hc_rennen.png")
	await create_timer(5.0).timeout
	await _shot(out + "/hc_rennen2.png")
	quit()

func _shot(p: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
