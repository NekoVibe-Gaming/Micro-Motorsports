extends SceneTree
## Headless: Region 2 – Schotter-Tuner (Rallye-Auto tunen) -> Hillclimb Tal -> Gipfel (Einzelstart, 6 Starter,
## Bestzeit-Wertung) + Schotterstaub + Deko-Transporter -> zurück in die Berg-Werkstatt.
func _initialize() -> void:
	var eco: Node = root.get_node("EconomyManager")
	eco.persist = false
	eco.reset()
	var w = load("res://scenes/world/diorama_world.tscn").instantiate()
	root.add_child(w)
	await process_frame
	var ok := true
	var car: ModularVehicle = w.rally
	ok = ok and car.vehicle_class == &"rally" and car.installed.size() == 4 and car.get_stat(&"top_speed") == 100.0
	ok = ok and w.spectators.size() >= 5 and w.traffic.movers.size() >= 6
	var t0: float = w.traffic.movers[0].progress
	w.enter_mountain_garage()
	await create_timer(1.8).timeout
	ok = ok and w.ui.factory == RallyFactory and w.ui.panel.visible and w.ui._part_buttons.has(&"r_tires_gravel")
	ok = ok and w.camera.global_position.distance_to(w.camera.garage_eye) < 0.05
	ok = ok and w.traffic.movers[0].progress > t0
	print("region ok=", ok)
	# Schotter-Reifen 600 $ > 500 $ Start: erst zu teuer, dann kaufbar; Turbo + Flügel
	var wheel0: Mesh = (car.tire_mounts[0].find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	w.ui.part_chosen.emit(RallyFactory.find_part(&"r_tires_gravel"))
	ok = ok and eco.money == 500 and not eco.owns(RallyFactory.find_part(&"r_tires_gravel"))
	eco.money += 2500
	for id: StringName in [&"r_tires_gravel", &"r_engine_turbo", &"r_aero_bigwing"]:
		w.ui.part_chosen.emit(RallyFactory.find_part(id))
	await process_frame
	ok = ok and eco.money == 3000 - 600 - 900 - 750
	ok = ok and RallyFactory.loadout_of(car) == [&"r_engine_turbo", &"r_tires_gravel", &"r_aero_bigwing"]
	ok = ok and (car.tire_mounts[3].find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh != wheel0
	ok = ok and is_equal_approx(car.get_stat(&"cornering_grip"), 1.42) and car.get_stat(&"top_speed") == 100.0 + 18.0 - 3.0 - 4.0
	ok = ok and car.mounts[PartResource.Category.AERO].get_child_count() == 1
	ok = ok and w.local_config().rally == RallyFactory.loadout_of(car)
	print("tuning ok=", ok)
	var money0: int = eco.money
	w.start_race()
	await process_frame
	var track: TrackController = w.track
	ok = ok and track.point_to_point and track.laps == 1 and track.racers.size() == 6 and w.player_racer.vehicle == car
	ok = ok and track.finish_s > track.start_s and track.surface_grip < 1.0 and track.half_width >= 5.0 and track.length > 1500.0
	ok = ok and track.racers.all(func(r: RacerMovement) -> bool: return r.vehicle.vehicle_class == &"rally" and r.lap == -1)
	ok = ok and car.get_node_or_null(^"GravelDust") != null
	print("grid ok=", ok)
	var done := [false]
	track.race_finished.connect(func(_r: Array[Dictionary]) -> void: done[0] = true)
	var frames := 0
	var dust_seen := false
	var staggered := false
	var top := -INF
	var max_drift := 0.0
	var dio_ok := false
	Engine.time_scale = 4.0
	while not done[0] and frames < 60 * 300:
		await physics_frame
		frames += 1
		if track.running and track.race_time > 1.0 and track.race_time < 2.0:
			staggered = staggered or (track.racers[0].racing and not track.racers[5].racing)
		var dust: GravelDust = car.get_node_or_null(^"GravelDust")
		dust_seen = dust_seen or (dust and dust.emitters.size() == 2 and dust.emitters[0].emitting)
		top = maxf(top, w.player_racer.global_position.y)
		max_drift = maxf(max_drift, absf(w.player_racer.drift_angle))
		if frames == 600:  # Diorama-Renn-Kamera: hoch über dem Fahrzeug
			w.camera.set_race_view(CameraDirector.RaceView.DIORAMA)
		if frames == 700:
			dio_ok = w.camera.global_position.y > w.player_racer.global_position.y + 15.0
			w.camera.set_race_view(CameraDirector.RaceView.CHASE)
	Engine.time_scale = 1.0
	var times: Array[float] = []
	for res in track.results:
		print("P%d %s %.2fs" % [res.place, res.racer.racer_name, res.time])
		times.append(res.time)
		if res.racer == w.player_racer:
			ok = ok and eco.money == money0 + eco.prize_for(res.place) and w.hud.prize == eco.prize_for(res.place)
	var sorted := times.duplicate()
	sorted.sort()
	ok = ok and done[0] and times.size() == 6 and times == sorted and staggered and dust_seen
	ok = ok and top > track.position.y + 100.0 and max_drift > 0.25 and dio_ok and w.photo_flash.flashes > 0  # Gipfel, Drift, Kamera, Blitze
	print("RESULT frames=%d top=%.1f staggered=%s dust=%s drift=%.2f dio=%s flashes=%d" % [frames, top, staggered, dust_seen, max_drift, dio_ok, w.photo_flash.flashes])
	w.hud.back_pressed.emit()
	for i in 3: await process_frame
	ok = ok and not w.in_race and car.get_parent() == w._rally_spot and w.ui.panel.visible and w.ui.factory == RallyFactory
	ok = ok and car.get_node_or_null(^"GravelDust") == null
	w.enter_garage()
	ok = ok and w.ui.factory == KartFactory and w.event == &"kart"
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
