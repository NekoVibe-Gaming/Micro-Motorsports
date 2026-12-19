extends SceneTree
## Screenshots Garage-Loop: Welt, Werkstatt (getunt), Rennen. Ausgabe-Ordner als User-Arg.
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	var w = load("res://scenes/world/diorama_world.tscn").instantiate()
	root.add_child(w)
	await create_timer(0.5).timeout
	await _shot(out + "/garage_welt.png")
	w.enter_garage()
	await create_timer(2.0).timeout
	await _shot(out + "/garage_werkstatt.png")
	for id in [&"engine_racing", &"tires_slick", &"aero_big"]:
		w.ui.part_chosen.emit(KartFactory.find_part(id))
	await create_timer(0.3).timeout
	await _shot(out + "/garage_getunt.png")
	w.start_race()
	await create_timer(9.0).timeout
	await _shot(out + "/garage_rennen.png")
	quit()

func _shot(p: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
