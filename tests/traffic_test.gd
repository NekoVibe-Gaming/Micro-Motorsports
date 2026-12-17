extends SceneTree
## 0.9: Ampel (Rot hält, Last 60 %), Brücke/Tunnel kreuzungsfrei + Tunnel ohne Gebirgsaufschlag, Prioritätsspur am Wochenende,
## Tier-Sperren, Save-Daten, Wetter/Tag-Nacht, Englisch.
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var TS = root.get_node("TrafficSim"); var PR = root.get_node("Progress"); var EC = root.get_node("Economy"); var GC = root.get_node("GameClock")
	var WE = root.get_node("Weather"); var rb = main.get_node("RoadBuilder")
	var c := {"ok": true}
	var chk := func(n: String, v: bool): if not v: c.ok = false; print("FAIL ", n)
	EC.money = 100000
	# Tier-Sperren
	chk.call("bridge locked T1", not rb.build(Vector3i(0, 0, -10), Vector3i(0, 0, -6), false, TS.BRIDGE))
	chk.call("light T1", rb.build(Vector3i(-4, 0, -12), Vector3i(4, 0, -12)) and rb.place_light(Vector3i(0, 0, -12)))
	chk.call("light load 60%", is_equal_approx(TS._factor(Vector3i(0, 0, -12)), 0.6))
	PR.tier = 3
	# Brücke kreuzt die Straße ohne Knoten
	chk.call("bridge", rb.build(Vector3i(0, 0, -15), Vector3i(0, 0, -9), false, TS.BRIDGE))
	var p: PackedVector3Array = TS.route(Vector3i(0, 0, -15), Vector3i(0, 0, -9))
	chk.call("bridge crossfree", p.size() == 2)
	# Tunnel im Gebirge: kein ×2
	PR.unlock("mountain", true)
	chk.call("tunnel cost", rb.cost_of(Vector3i(0, 0, -30), Vector3i(0, 0, -26), TS.TUNNEL) == 4 * 40 and rb.cost_of(Vector3i(0, 0, -30), Vector3i(0, 0, -26)) == 4 * 20)
	# Ampel: Rot hält Fahrzeug vor dem Knoten
	TS._lt = 0.0 # Phase 0: x grün, z rot
	chk.call("phase", TS.light_green(Vector3.RIGHT) and not TS.light_green(Vector3.FORWARD))
	rb.build(Vector3i(0, 0, -16), Vector3i(0, 0, -12))
	var v = load("res://scripts/vehicle.gd").new(); v.path = TS.route(Vector3i(0, 0, -16), Vector3i(4, 0, -12)); main.add_child(v)
	GC.speed = 1.0
	for i in 40: v.tick(0.1)
	TS._lt = 0.0
	chk.call("red stop", v.position.z < -12 * TS.GRID - 1.0 and v.position.z > -12 * TS.GRID - 4.5 and absf(v.position.x + TS.LANE) < 0.1)
	TS._lt = TS.LIGHT_CYCLE + 0.1
	for i in 40: v.tick(0.1)
	chk.call("green go", v.position.x > 1.0)
	# Prioritätsspur: am Wochenende kein Stau für Teile
	rb.build(Vector3i(10, 0, -12), Vector3i(16, 0, -12), false, TS.PRIORITY)
	chk.call("prio cells", TS.prio.size() == 7)
	for i in 10: TS.add_load(Vector3(12, 0, -12) * 4, 1)
	GC.day = 5
	chk.call("prio weekend", TS.prio_active(Vector3i(12, 0, -12)))
	GC.day = 1
	chk.call("prio weekday", not TS.prio_active(Vector3i(12, 0, -12)))
	# Save
	var d: Dictionary = rb.to_data()
	chk.call("save lights", d.lights.size() == 1 and d.roads.any(func(r): return r[4] == TS.PRIORITY))
	# Abriss entfernt verwaiste Ampel
	chk.call("demolish", rb.demolish_at(Vector3i(-2, 0, -12)) and rb.demolish_at(Vector3i(0, 0, -14)) and rb.demolish_at(Vector3i(0, 0, -14)) and rb.lights.is_empty())
	# Wetter + Tag/Nacht
	var kinds := {}
	for day in 60: WE.roll(day); kinds[WE.kind] = true
	chk.call("weather kinds", kinds.size() == 4)
	WE.roll(0); chk.call("weather start clear", WE.kind == "clear" and WE.speed_mult == 1.0)
	GC.day = 2; GC._t = 0.0
	var dl: float = WE.daylight()
	chk.call("night", dl < 0.2)
	GC.day = 1
	chk.call("day", WE.daylight() > 0.9)
	# Englisch
	TranslationServer.set_locale("en")
	chk.call("en", tr("Straße [R]") == "Road [R]" and Loc.n("Werkstatt 2") == "Workshop 2")
	TranslationServer.set_locale("de")
	chk.call("de", tr("Straße [R]") == "Straße [R]")
	print("RESULT night=%.2f kinds=%s" % [dl, kinds.keys()])
	print("PASS" if c.ok else "FAIL")
	quit(0 if c.ok else 1)
