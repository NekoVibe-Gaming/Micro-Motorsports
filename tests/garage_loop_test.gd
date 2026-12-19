extends SceneTree
## Headless: Diorama-Welt -> Werkstatt -> Teile tauschen (Stats + Meshes) -> Rennen -> Ergebnis -> zurück.
func _initialize() -> void:
	var eco: Node = root.get_node("EconomyManager")
	eco.persist = false
	eco.reset_career()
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
	var wheel_mesh: Mesh = (kart.tire_mounts[0].find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	# Startgeld 500: Twin-Turbo (650) zu teuer, Slicks (450) kaufbar
	w.ui.part_chosen.emit(KartFactory.find_part(&"engine_twinturbo"))
	ok = ok and eco.money == 500 and KartFactory.loadout_of(kart)[0] == &"engine_starter"
	w.ui.part_chosen.emit(KartFactory.find_part(&"tires_slick"))
	ok = ok and eco.money == 50 and eco.owned.has(&"tires_slick")
	print("shop ok=", ok)
	eco.money += 1200
	w.ui.part_chosen.emit(KartFactory.find_part(&"engine_twinturbo"))
	w.ui.part_chosen.emit(KartFactory.find_part(&"aero_carbon"))
	await process_frame
	ok = ok and eco.money == 50
	ok = ok and kart.get_stat(&"top_speed") == top0 + 15.0 - 2.0 - 3.0
	ok = ok and is_equal_approx(kart.get_stat(&"cornering_grip"), 1.4)
	var wheels := kart.tire_mounts.map(func(m: Node3D) -> Mesh: return (m.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh)
	ok = ok and wheels[0] != wheel_mesh and wheels[0] == wheels[1] and wheels[2] != wheels[0] and wheels[2] == wheels[3]
	ok = ok and kart.mounts[PartResource.Category.AERO].get_child_count() == 1
	ok = ok and KartFactory.loadout_of(kart) == [&"engine_twinturbo", &"tires_slick", &"aero_carbon"]
	# Zurück auf Standard-Reifen: gratis, Original-Mesh wieder da
	w.ui.part_chosen.emit(KartFactory.find_part(&"tires_standard"))
	ok = ok and (kart.tire_mounts[0].find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh == wheel_mesh
	w.ui.part_chosen.emit(KartFactory.find_part(&"tires_slick"))
	ok = ok and eco.money == 50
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
		if res.racer == w.player_racer:
			ok = ok and eco.money == 50 + eco.prize_for(res.place) and w.hud.prize == eco.prize_for(res.place)
	print("money=", eco.money)
	ok = ok and done[0] and w.camera.mode == CameraDirector.Mode.RACE
	ok = ok and w.camera.global_position.distance_to(w.player_racer.global_position) < 8.0
	w.hud.back_pressed.emit()
	for i in 3: await process_frame
	ok = ok and not w.in_race and kart.get_parent() == w._kart_spot and w.ui.panel.visible
	ok = ok and w.find_children("Racer*", "RacerMovement", false, false).is_empty()
	print("RESULT frames=%d" % frames)
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
