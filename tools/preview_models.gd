extends Node
## Modell-Vorschau: xvfb-run godot -s tools/run.gd -- preview_models out.png
func _ready() -> void:
	var r := Node3D.new(); add_child(r)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.6, 0.75, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.8, 0.9); e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.ssao_enabled = true
	env.environment = e; r.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -35, 0); sun.shadow_enabled = true; r.add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); g.mesh = pm; g.material_override = Art.mat(Art.PAL.grass); r.add_child(g)
	var x := -9.0
	for c in ["kart", "formula", "gt", "proto"]:
		Art.mesh_node(r, Art.race_car(c, Art.LIVERY[["kart", "formula", "gt", "proto"].find(c)], Color.WHITE), Vector3(x, 0, 0), 0.6, Art.paint()); x += 4.5
	x = -12.0
	for c in ["car", "van", "truck", "transporter"]:
		Art.mesh_node(r, Art.road_vehicle(c, Color(0.3, 0.5, 0.8)), Vector3(x, 0, 9), 0.6, Art.paint()); x += 6.5
	for i in 4: Art.mesh_node(r, Art.tree(i), Vector3(-12 + i * 5, 0, -9))
	for i in 3: Art.mesh_node(r, Art.house(i), Vector3(10 + i * 0, 0, -10 + i * 0), 0.3) if i == 0 else null
	var cam := Camera3D.new(); cam.fov = 45; r.add_child(cam); cam.current = true
	await get_tree().process_frame
	cam.look_at_from_position(Vector3(0, 9, 16), Vector3(0, 0, 0))
	for i in 8: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[1])
	get_tree().quit()
