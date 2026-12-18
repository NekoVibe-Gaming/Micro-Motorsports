extends Node
## Kontaktbogen Kenney-Modelle: godot -s tools/run.gd -- preview_kenney out.png <ordner> <größe>
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var dir: String = a[2]; var sz := float(a[3])
	var r := Node3D.new(); add_child(r)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.6, 0.75, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8, 0.85, 0.9); e.ambient_light_energy = 0.7
	env.environment = e; r.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -35, 0); r.add_child(sun)
	var files := Array(DirAccess.get_files_at(Art.K + dir)).filter(func(f): return f.ends_with(".glb") and (a.size() < 5 or f.begins_with(a[4])))
	var n := ceili(sqrt(files.size()))
	for i in files.size():
		var m := Art.kmodel(dir + "/" + files[i].get_basename(), sz)
		m.position = Vector3((i % n) * sz * 1.5, 0, (i / n) * sz * 1.5); r.add_child(m)
		var l := Label3D.new(); l.text = "%d %s" % [i, files[i].get_basename()]; l.pixel_size = sz * 0.004; l.position = m.position + Vector3(0, 0.2, sz * 0.65)
		l.rotation_degrees.x = -60; l.modulate = Color.BLACK; r.add_child(l)
	var cam := Camera3D.new(); r.add_child(cam); cam.current = true
	var c := Vector3((n - 1) * sz * 0.75, 0, (n - 1) * sz * 0.75)
	cam.look_at_from_position(c + Vector3(0, n * sz * 1.4, n * sz * 0.9), c)
	for i in 6: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(a[1])
	get_tree().quit()
