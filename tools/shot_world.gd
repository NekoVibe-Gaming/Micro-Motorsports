extends Node
## Welt-Screenshots (über tools/run.gd): xvfb-run godot -s tools/run.gd -- shot_world out_prefix
var main: Node3D
var root: Node
func quit() -> void:
	get_tree().quit()
func process_frame_wait() -> void:
	await get_tree().process_frame
func _ready() -> void:
	root = get_tree().root
	SaveSystem.started = true; Settings.daynight = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await get_tree().process_frame
	var B = Company.bs
	var sup: String = Company.of_kind("supplier")[0]; var ws: String = Company.of_kind("workshop")[0]
	var cust := ""
	for c in Company.of_kind("customer"): if B[c].name.ends_with("Hügelstadt"): cust = c
	_road(Roads.nodes[B[sup].node].p, Vector3(-120, 0, 120), null)
	_road(Vector3(-120, 0, 120), Vector3(-108.6, 0, 207.9), null)
	_road(Roads.nodes[B[ws].node].p, Vector3(60, 0, 60), null)
	_road(Vector3(60, 0, 60), Vector3(-120, 0, 120), Vector3(-20, 0, 40))
	var kt: String = ""
	for t in Company.of_kind("track"): if B[t].cls == "kart": kt = t
	_road(Vector3(60, 0, 60), Roads.nodes[B[kt].node].p, Vector3(150, 0, 110))
	var ev: Dictionary = Company.track_events(kt)[0]
	print("Anmeldung: '%s'" % Company.enter(ev, Company.cars.keys()[0], Company.drivers.keys()[0]))
	var hq: String = Company.of_kind("hq")[0]
	_road(Roads.nodes[B[hq].node].p, Vector3(20, 0, 30), null)
	print("Kanten: %d Knoten: %d Geld: %d" % [Roads.edges.size(), Roads.nodes.size(), Economy.money])
	print("verbunden sup->cust: ", Company.connected(sup, cust))
	GameClock.speed = 4.0
	for i in 240: await get_tree().process_frame
	print("Wagen: ", Company.cars.values()[0].status, " Event-Tag ", ev.day, " heute ", GameClock.day)
	GameClock.speed = 30.0
	while ev.state == "open": await get_tree().process_frame
	GameClock.speed = 1.0
	print("Rennen: Platz %s, Geld %s" % [ev.get("pos"), ev.get("money")])
	var hud = main.get_node("HUD")
	hud._dialog.queue_free(); hud._dialog = null
	var rg = main.get_node("CameraRig")
	rg.position = Company.nodes_of[kt].position; rg._zoom_target = 70.0; rg.zoom = 70.0; rg.rotation.y = 0.3
	for i in 90: await get_tree().process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[1] + "f.png")
	print("Fahrzeuge: %d, Geld %d, Ruf %d" % [Traffic.vehicles.size(), Economy.money, Company.rep])
	var rig = main.get_node("CameraRig")
	var pre: String = OS.get_cmdline_user_args()[1]
	var shots := [[Vector3(-40, 0, 60), 150.0, 0.0, "a"], [Vector3(20, 0, 180), 90.0, 0.5, "b"], [Vector3(40, 0, -10), 40.0, -0.3, "c"], [Vector3(230, 0, 70), 120.0, 0.4, "e"]]
	for s in shots:
		rig.position = s[0]; rig._zoom_target = s[1]; rig.zoom = s[1]; rig.rotation.y = s[2]
		for i in 6: await get_tree().process_frame
		root.get_viewport().get_texture().get_image().save_png(pre + s[3] + ".png")
	main.get_node("HUD").select({"building": ws})
	main.get_node("HUD").open_car(Company.cars.keys()[0])
	for i in 6: await get_tree().process_frame
	root.get_viewport().get_texture().get_image().save_png(pre + "d.png")
	quit()

func _road(a: Vector3, b: Vector3, q) -> void:
	var sa := Roads.resolve_spec(a); var sb := Roads.resolve_spec(b, sa.get("node", -1))
	var cs: Array = Roads.curve(sa.p, q, sb.p) if q != null else Roads.straight(sa.p, sb.p)
	var r := Roads.check(sa, sb, cs[0], cs[1])
	if not r.ok: print("FAIL %s -> %s: %s" % [a, b, r.why]); return
	Roads.build(sa, sb, cs[0], cs[1])
