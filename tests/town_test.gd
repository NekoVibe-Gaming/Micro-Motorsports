extends SceneTree
## Headless: Große Welt + Kleinstadt – Stadt-/Landstraßenverkehr fährt ohne Auffahren (Abstand + Kreuzungen),
## Blaulicht blinkt, Passanten laufen, Windräder drehen, Kamera schwenkt/zoomt in der Welt-Übersicht.
func _initialize() -> void:
	var eco: Node = root.get_node("EconomyManager")
	eco.persist = false
	eco.reset()
	var w = load("res://scenes/world/diorama_world.tscn").instantiate()
	root.add_child(w)
	await process_frame
	var loops: Array[TrafficLoop] = [w.traffic]
	loops.append_array(w.town_traffic)
	var all: Array[PathFollow3D] = []
	for l in loops:
		all.append_array(l.movers)
	var start: Array[float] = []
	for m in all:
		start.append(m.progress)
	var min_d := INF
	var sirens_on := 0
	var p0: Array[float] = []  # Wegstrecke s (MultiMesh-Transforms sind headless nicht lesbar)
	for i in 10:
		p0.append(w.pedestrians._state[i * 5 + 1])
	var rot0: Basis = w._rotors[0].basis
	var t0: Vector3 = w.camera.world_target
	Input.action_press(&"ui_right")
	for f in 1800:  # 30 s bei 60 fps
		await physics_frame
		await process_frame
		if f == 30:
			Input.action_release(&"ui_right")
		if f > 120:
			for i in all.size():
				for j in range(i + 1, all.size()):
					min_d = minf(min_d, all[i].global_position.distance_to(all[j].global_position))
		for l in loops:
			for s in l._sirens:
				if (s.light as OmniLight3D).light_energy > 0.0:
					sirens_on += 1
	var moved := 0
	for i in all.size():
		if absf(all[i].progress - start[i]) > 20.0:
			moved += 1
	var walked := 0
	for i in 10:
		if absf(w.pedestrians._state[i * 5 + 1] - p0[i]) > 3.0:
			walked += 1
	var ped_moved := walked >= 6
	var cam_panned: bool = w.camera.world_target.distance_to(t0) > 5.0
	var spun: bool = not w._rotors[0].basis.is_equal_approx(rot0)
	print("RESULT vehicles=%d moved=%d min_dist=%.2f sirens=%d peds=%d ped_moved=%s rotors=%d spun=%s pan=%s" % [all.size(), moved, min_d,
		sirens_on, w.pedestrians.multimesh.instance_count, ped_moved, w._rotors.size(), spun, cam_panned])
	var ok: bool = all.size() >= 20 and moved >= all.size() - 2 and min_d > 2.5 and sirens_on > 0 and ped_moved and spun and cam_panned
	ok = ok and w.find_child("Town", false, false) != null and w.find_child("Flora", false, false).get_child_count() >= 13
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
