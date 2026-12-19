extends SceneTree
## Headless: Diorama-Welt -> Werkstatt -> Teile tauschen (Stats + Meshes) -> Rennen -> Ergebnis -> zurück.
func _initialize() -> void:
	var w = load("res://scenes/world/diorama_world.tscn").instantiate()
	root.add_child(w)
	await process_frame
	var ok := true
	var kart: ModularVehicle = w.kart
	ok = ok and kart.installed.size() == 4 and kart.get_stat(&"top_speed") == 60.0
	w.enter_garage()
	await create_timer(1.8).timeout
	ok = ok and w.camera.global_position.distance_to(w.camera.garage_eye) < 0.05 and w.ui.panel.visible
	var top0 := kart.get_stat(&"top_speed")
	w.ui.part_chosen.emit(KartFactory.find_part(&"engine_racing"))
	w.ui.part_chosen.emit(KartFactory.find_part(&"tires_slick"))
	w.ui.part_chosen.emit(KartFactory.find_part(&"aero_big"))
	await process_frame
	ok = ok and kart.get_stat(&"top_speed") == top0 + 16.0 - 2.0 - 3.0
	ok = ok and is_equal_approx(kart.get_stat(&"cornering_grip"), 1.4)
	ok = ok and kart.tire_mounts[0].basis.get_scale().x > 1.4
	ok = ok and kart.mounts[PartResource.Category.AERO].get_child_count() == 1
	ok = ok and KartFactory.loadout_of(kart) == [&"engine_racing", &"tires_slick", &"aero_big"]
	w.ui.part_chosen.emit(KartFactory.find_part(&"aero_none"))
	await process_frame
	ok = ok and kart.mounts[PartResource.Category.AERO].get_child_count() == 0
	print("garage ok=", ok)
	w.laps = 2
	w.start_race()
	await process_frame
	var track: TrackController = w.track
	ok = ok and track.racers.size() == 6 and w.player_racer.vehicle == kart and not w.player_racer.is_ai
	ok = ok and kart.get_parent() == w.player_racer and not w.ui.panel.visible
	var done := [false]
	track.race_finished.connect(func(_r: Array[Dictionary]) -> void: done[0] = true)
	var frames := 0
	while not done[0] and frames < 60 * 240:
		await physics_frame
		frames += 1
	for res in track.results:
		print("P%d %s %.2fs" % [res.place, res.racer.racer_name, res.time])
	ok = ok and done[0] and w.camera.mode == CameraDirector.Mode.RACE
	ok = ok and w.camera.global_position.distance_to(w.player_racer.global_position) < 8.0
	w.hud.back_pressed.emit()
	for i in 3: await process_frame
	ok = ok and not w.in_race and kart.get_parent() == w._kart_spot and w.ui.panel.visible
	ok = ok and w.find_children("Racer*", "RacerMovement", false, false).is_empty()
	print("RESULT frames=%d" % frames)
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
