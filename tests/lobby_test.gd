extends SceneTree
## Headless MP: zwei Prozesse über ENet (127.0.0.1:7777).
##   godot --headless -s tests/lobby_test.gd -- host   &   godot --headless -s tests/lobby_test.gd -- client
## Prüft: Lobby-Beitritt, Tuning-/Fahrer-Sync (Gast-Kart in der Garage), Rennstart mit 2 Menschen + 4 KI,
## Spline-Sync von track_progress/lane_offset in beide Richtungen.

const CLIENT_PARTS: Array[StringName] = [&"engine_twinturbo", &"tires_slick", &"aero_carbon"]


func _initialize() -> void:
	var host := OS.get_cmdline_user_args().has("host")
	root.get_node("EconomyManager").persist = false
	var net: Node = root.get_node("NetworkManager")
	var w = load("res://scenes/world/diorama_world.tscn").instantiate()
	w.player_name = "Host" if host else "Gast"
	root.add_child(w)
	await process_frame
	var ok := true
	if host:
		ok = ok and net.host() == OK and w.lobby.start_button.visible
		var t := 0.0
		while net.players.size() < 2 and t < 15.0:
			t += await _wait(0.1)
		await _wait(0.5)
		var guest: Array = net.humans().filter(func(h: Dictionary) -> bool: return h.peer_id != 1)
		ok = ok and guest.size() == 1 and guest[0].name == "Gast" and guest[0].suit == Color("1f6fd8")
		var gk: ModularVehicle = w.guest_karts.get(guest[0].peer_id) if guest.size() == 1 else null
		ok = ok and gk != null and KartFactory.loadout_of(gk) == CLIENT_PARTS
		print("lobby ok=", ok)
		w.laps = 1
		w.start_race()
	else:
		w.player_suit = Color("1f6fd8")
		for id in CLIENT_PARTS:
			w.kart.install(KartFactory.find_part(id))
		net.set_local_config(w.local_config())
		ok = ok and net.join("127.0.0.1") == OK
		var t := 0.0
		while not w.in_race and t < 20.0:
			t += await _wait(0.1)
		ok = ok and not w.lobby.start_button.visible
	await _wait(0.2)
	ok = ok and w.in_race and w.track.racers.size() == 6
	var humans: Array = w.track.racers.filter(func(r: RacerMovement) -> bool: return not r.is_ai)
	ok = ok and humans.size() == 2 and w.player_racer.is_multiplayer_authority()
	var remote: RacerMovement = humans.filter(func(r: RacerMovement) -> bool: return r != w.player_racer)[0]
	ok = ok and not remote.is_multiplayer_authority() and KartFactory.loadout_of(remote.vehicle) == (KartFactory.DEFAULT_LOADOUT if not host else CLIENT_PARTS)
	print("grid ok=", ok, " ", w.track.racers.map(func(r: RacerMovement) -> String: return "%s:%d" % [r.racer_name, r.get_multiplayer_authority()]))
	# Countdown + Fahrt: entfernter Fahrer und (beim Client) KI bewegen sich nur über den Synchronizer.
	var p0 := remote.track_progress
	var ai: RacerMovement = (w.track.racers as Array).filter(func(r: RacerMovement) -> bool: return r.is_ai)[0]
	var a0 := ai.track_progress
	await _wait(6.0)
	ok = ok and absf(remote.track_progress - p0) > 5.0 and absf(ai.track_progress - a0) > 5.0
	print("sync ok=", ok, " remote ", p0, "->", remote.track_progress, " ai ", a0, "->", ai.track_progress)
	await _wait(1.0)
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func _wait(s: float) -> float:
	await create_timer(s).timeout
	return s
