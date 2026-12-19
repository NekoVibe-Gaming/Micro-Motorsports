extends SceneTree
## Screenshots Visual-Pass: Insel-Übersicht, Kartbahn/Garage, Hauptstraße mit Verkehr, Serpentinen. Ausgabe-Ordner als User-Arg.
const SHOTS := {
	"welt": [Vector3(160, 420, 260), Vector3(0, 0, -330), 42.0],
	"stadt": [Vector3(80, 60, -230), Vector3(30, 0, -315), 42.0],
	"markt": [Vector3(10, 22, -282), Vector3(-6, 0, -315), 45.0],
	"feuerwehr": [Vector3(80, 14, -262), Vector3(72, 2, -292), 45.0],
	"bruecke": [Vector3(-40, 30, -120), Vector3(-88, 0, -160), 42.0],
	"landschaft": [Vector3(-120, 70, -60), Vector3(-80, 10, -240), 50.0],
	"kartbahn": [Vector3(46, 34, 62), Vector3(6, 0, 22), 40.0],
	"bucht": [Vector3(60, 60, -420), Vector3(180, 0, -500), 48.0],
}

func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	var eco: Node = root.get_node("EconomyManager")
	eco.persist = false
	eco.reset()
	var w = load("res://scenes/world/diorama_world.tscn").instantiate()
	root.add_child(w)
	await create_timer(4.0).timeout
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	w.ui.visible = false
	w.lobby.visible = false
	for n: String in SHOTS:
		var s: Array = SHOTS[n]
		cam.fov = s[2]
		cam.look_at_from_position(s[0], s[1])
		cam.attributes = w.camera.attributes
		await create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
	# Blaulicht: Polizei (Stadtschleife A) und Feuerwehr (Schleife B) aus der Nähe
	for pair in [["blaulicht", w.town_traffic[0].movers[0]], ["feuerwehrauto", w.town_traffic[1].movers[0]]]:
		var m: Node3D = pair[1]
		cam.fov = 45.0
		for k in 2:
			cam.look_at_from_position(m.global_transform * Vector3(4.5, 3.2, -7.5), m.global_position + Vector3(0, 1, 0))
			await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(out + "/" + pair[0] + ".png")
	quit()
