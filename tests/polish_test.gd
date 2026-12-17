extends SceneTree
## Headless 0.9.1: Tastenbelegung (InputMap, Tausch, Menü), Motorgeräusch-Schleife, Steam-Hooks ohne Plugin, Brücken-Geländer, Nachtfarbe.
func _initialize() -> void:
	var S = root.get_node("Settings"); var A = root.get_node("Audio"); var St = root.get_node("Steam"); var W = root.get_node("Weather")
	await process_frame
	var ok := true
	S.reset_keys()
	ok = ok and InputMap.has_action("bridge") and InputMap.has_action("cam_up")
	S.bind_key("bridge", KEY_V) # V war Schnellstraße → Tausch
	ok = ok and S.keys.bridge == KEY_V and S.keys.expressway == KEY_B
	var c := ConfigFile.new(); ok = ok and c.load(S.PATH) == OK and c.get_value("keys", "bridge") == KEY_V
	var main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	await process_frame
	var hud = main.get_node("HUD"); var rb = main.get_node("RoadBuilder"); var P = root.get_node("Progress")
	ok = ok and hud.tools.bridge.text.ends_with("[V]")
	var ev := InputEventKey.new(); ev.physical_keycode = KEY_V; ev.keycode = KEY_V; ev.pressed = true
	P.tier = 2; hud._unhandled_input(ev); ok = ok and rb.mode == "bridge"
	hud.open_settings(); await process_frame; hud.open_keys(); await process_frame
	ok = ok and hud.menu_box.find_child("bridge", true, false) != null
	S.reset_keys(); hud.close_menu()
	ok = ok and A.engine.stream != null and A.engine.stream.data.size() == 22050 * 2 and A.engine.playing
	ok = ok and not St.active
	P.tier = 3; P.changed.emit(); ok = ok and St.unlocked.has("TIER_2") and St.unlocked.has("TIER_3")
	ok = ok and rb.build(Vector3i(-8,0,-4), Vector3i(-2,0,-4), true, 4)
	var seg = rb.segments.back(); ok = ok and seg.mesh.get_children().filter(func(n): return n.has_meta("rail")).size() == 4
	ok = ok and W.NIGHT_SKY.b - W.NIGHT_SKY.r < 0.1
	print("RESULT keys=%s engine=%d steam=%s" % [S.key_name("bridge"), A.engine.stream.data.size(), St.unlocked.keys()])
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
