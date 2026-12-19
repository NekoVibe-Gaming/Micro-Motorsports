extends SceneTree
## Headless: Test-Kartstrecke, 6 KI-Karts, 3 Runden. Prüft Runden/Zeiten/Platzierungen, Überholmanöver,
## Windschatten, weiche Querbewegung (lateral ±5 m) und MultiplayerSynchronizer-Konfiguration.
func _initialize() -> void:
	var scene = load("res://scenes/test/track_test.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var track: TrackController = scene.track
	var ok := true
	var overtakes := [0]
	var max_lane := [0.0]
	var max_slip := [0.0]
	var max_lat_v := [0.0]
	var laps_seen := {}
	ok = ok and absf(track.length - 364.2) < 3.0 and track.lane_limit() == 5.0 and track.ideal.size() > 300 and track.racers.size() == 6
	for r: RacerMovement in track.racers:
		r.overtaken.connect(func(_by: RacerMovement) -> void: overtakes[0] += 1)
		var sync: MultiplayerSynchronizer = r.get_node("RacerSync")
		ok = ok and sync.replication_config.get_properties().size() == RacerMovement.SYNC_PROPS.size()
	track.lap_completed.connect(func(r: RacerMovement, l: int, t: float) -> void:
		laps_seen[r] = laps_seen.get(r, 0) + 1
		print("LAP %s %d %.2fs" % [r.racer_name, l, t]))
	var done := [false]
	track.race_finished.connect(func(_res: Array[Dictionary]) -> void: done[0] = true)
	var frames := 0
	while not done[0] and frames < 60 * 300:
		await physics_frame
		frames += 1
		for r: RacerMovement in track.racers:
			max_lane[0] = maxf(max_lane[0], absf(r.lane_offset))
			max_slip[0] = maxf(max_slip[0], r.slipstream)
			max_lat_v[0] = maxf(max_lat_v[0], absf(r.lateral_velocity))
	for res in track.results:
		print("P%d %s %.2fs best %.2fs" % [res.place, res.racer.racer_name, res.time, res.best_lap])
	ok = ok and done[0] and track.results.size() == 6
	for r in laps_seen:
		ok = ok and laps_seen[r] == track.laps
	for i in range(1, track.results.size()):
		ok = ok and track.results[i].time >= track.results[i - 1].time
	var best: float = track.results[0].best_lap if done[0] else 0.0
	ok = ok and best > 18.0 and best < 45.0
	ok = ok and max_lane[0] <= track.lane_limit() + 0.001
	print("RESULT frames=%d overtakes=%d max_lane=%.2f slip=%.2f lat_v=%.2f best=%.2f" % [frames, overtakes[0], max_lane[0], max_slip[0], max_lat_v[0], best])
	ok = ok and max_slip[0] > 0.3 and max_lat_v[0] <= 3.2 + 0.01
	ok = ok and overtakes[0] >= 2
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
