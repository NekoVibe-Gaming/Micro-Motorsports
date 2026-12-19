extends SceneTree
## Screenshots Visual-Pass: Insel-Übersicht, Kartbahn/Garage, Hauptstraße mit Verkehr, Serpentinen. Ausgabe-Ordner als User-Arg.
const SHOTS := {
	"welt": [Vector3(34, 150, 128), Vector3(-6, 0, -50), 44.0],
	"kartbahn": [Vector3(46, 34, 62), Vector3(6, 0, 22), 40.0],
	"garage": [Vector3(32, 13, 60), Vector3(18, 0, 34), 45.0],
	"tuner": [Vector3(-28, 22, -14), Vector3(-56, 0, -44), 45.0],
	"serpentinen": [Vector3(60, 60, -60), Vector3(10, 18, -110), 42.0],
	"kueste": [Vector3(80, 30, 120), Vector3(40, 0, 80), 45.0],
}

func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	var eco: Node = root.get_node("EconomyManager")
	eco.persist = false
	eco.reset()
	var w = load("res://scenes/world/diorama_world.tscn").instantiate()
	root.add_child(w)
	await create_timer(3.0).timeout
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	w.ui.visible = false
	w.lobby.visible = false
	for n: String in SHOTS:
		var s: Array = SHOTS[n]
		cam.fov = s[2]
		cam.look_at_from_position(s[0], s[1])
		await create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
	quit()
