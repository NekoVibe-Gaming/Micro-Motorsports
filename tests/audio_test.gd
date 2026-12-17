extends SceneTree
## Headless: Settings (Busse, Speichern), prozedurales Audio (SFX + Musik), Einstellungsmenü, Tutorial-Ablauf.
func _initialize() -> void:
	var S = root.get_node("Settings"); var A = root.get_node("Audio")
	var ok := true
	await process_frame
	S.set_value("tutorial_done", false)
	ok = ok and AudioServer.get_bus_index("Music") > 0 and AudioServer.get_bus_index("SFX") > 0
	ok = ok and A.sfx.size() == 7 and A.sfx.click.data.size() > 0
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var hud = main.get_node("HUD"); var rb = main.get_node("RoadBuilder"); var GC = root.get_node("GameClock")
	var frames := 0
	while A.music.stream == null and frames < 60000:
		await process_frame; frames += 1
	ok = ok and A.music.stream != null and A.music.stream.data.size() > 22050 * 2 * 20
	hud.open_settings(); await process_frame
	var sl = hud.menu_box.find_child("Music", true, false)
	sl.value = 0.25; ok = ok and is_equal_approx(S.vol.Music, 0.25)
	ok = ok and absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) - linear_to_db(0.25)) < 0.01
	hud.close_menu()
	hud.start_tutorial(); await process_frame
	var tut = hud.get_child(0).get_node("Tutorial")
	rb.build(Vector3i(-8,0,-4), Vector3i(2,0,0)); rb.build(Vector3i(-7,0,5), Vector3i(2,0,0)); rb.build(Vector3i(2,0,0), Vector3i(10,0,6))
	rb.build(Vector3i(0,0,12), Vector3i(10,0,6))
	GC.speed = 3.0
	frames = 0
	while is_instance_valid(tut) and tut.step < 5 and frames < 600000:
		await process_frame; frames += 1
	ok = ok and is_instance_valid(tut) and tut.step == 5
	hud.toggle_heatmap(); hud.select(main.get_node("Werkstatt")); hud.toggle_license()
	frames = 0
	while is_instance_valid(tut) and frames < 5000:
		await process_frame; frames += 1
	ok = ok and not is_instance_valid(tut) and S.tutorial_done
	var c := ConfigFile.new(); ok = ok and c.load(S.PATH) == OK and c.get_value("game", "tutorial_done") == true
	S.set_value("Music", 0.6)
	print("RESULT music_bytes=%d frames=%d" % [A.music.stream.data.size(), frames])
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
