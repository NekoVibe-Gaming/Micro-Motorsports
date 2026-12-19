extends SceneTree
## Screenshots Etappe 2: breite Kartbahn (Curbs, Bremsschilder, Reifenspuren), Rennen Verfolger + Ego-Kamera beim Überholen.
const SHOTS := {
	"strecke_oben": [Vector3(28, 150, 60), Vector3(28, 0, -22), 45.0],
	"kurve_t1": [Vector3(40, 6, 22), Vector3(78, 0, 2), 50.0],
	"haarnadel": [Vector3(55, 14, -10), Vector3(66, 0, -48), 50.0],
}

func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	var eco: Node = root.get_node("EconomyManager")
	eco.persist = false
	eco.reset()
	var w = load("res://scenes/world/diorama_world.tscn").instantiate()
	root.add_child(w)
	await create_timer(3.0).timeout
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	w.ui.visible = false
	w.lobby.visible = false
	for n: String in ([] if OS.get_cmdline_user_args().has("race") else SHOTS.keys()):
		var s: Array = SHOTS[n]
		cam.fov = s[2]
		cam.look_at_from_position(s[0], s[1])
		cam.attributes = w.camera.attributes
		await create_timer(0.5).timeout
		await _shot(out + "/" + n + ".png")
	cam.queue_free()
	w.camera.current = true
	w.start_race()
	var me: RacerMovement = w.player_racer
	me.is_ai = true  # Spieler fährt für die Aufnahme selbst (Ideallinie, Überholen)
	await create_timer(12.0).timeout
	await _shot(out + "/verfolger.png")
	w.camera.set_race_view(CameraDirector.RaceView.COCKPIT)
	await create_timer(1.0).timeout
	await _shot(out + "/ego.png")
	# Ego: Moment mit Gegner seitlich nah vorn abwarten
	var t := 0.0
	while t < 40.0:
		await physics_frame
		t += 1.0 / 60.0
		for o: RacerMovement in w.track.racers:
			var rel: float = w.track.rel_distance(me, o)
			if o != me and rel > 1.5 and rel < 5.0 and absf(o.lane_offset - me.lane_offset) > 1.6:
				t = 99.0
	await _shot(out + "/ego_ueberholen.png")
	print("SHOTS ok slip=%.2f" % me.slipstream)
	quit()

func _shot(p: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
