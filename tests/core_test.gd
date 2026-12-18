extends Node
## Kern-Test: Startwelt, Straßen verbinden (automatisch), Rennen mit eigenem Kart, Verschleiß → Lieferung, Tuning ändert Modell.
var main: Node
var t := 0.0
var fails := 0
var raced := 0
var delivered := 0

func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FAIL ") + m)
	if not c: fails += 1

static func _l(a: Vector2i, b: Vector2i, x_first: bool) -> Array:
	var out := [a]; var c := a
	while c != b:
		if (x_first and c.x != b.x) or c.y == b.y: c.x += signi(b.x - c.x)
		else: c.y += signi(b.y - c.y)
		if GridManager.blocked.has(c): return []
		out.append(c)
	return out

static func connect_cells(a: Vector2i, b: Vector2i) -> int:
	for xf in [true, false]:
		var l := _l(a, b, xf)
		if not l.is_empty():
			var m := 0
			for c in l: if GridManager.place_road(c): m += 1
			return m
	var p := _route(a, b)
	var n := 0
	for c in p:
		if GridManager.place_road(c): n += 1
	return n

## Wegsuche wie ein Spieler bauen würde: wenige Abbiegungen (keine Treppen), vorhandene Straßen bevorzugt.
static func _route(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var dist := {}; var prev := {}
	var open: Array = [[0.0, a, -1]]
	dist[Vector3i(a.x, a.y, 4)] = 0.0
	var end := Vector3i(-1, -1, -1)
	while not open.is_empty():
		var bi := 0
		for i in open.size(): if open[i][0] < open[bi][0]: bi = i
		var cur: Array = open[bi]; open.remove_at(bi)
		var c: Vector2i = cur[1]; var d: int = cur[2]
		var ck := Vector3i(c.x, c.y, d if d >= 0 else 4)
		if cur[0] > dist.get(ck, INF): continue
		if c == b: end = ck; break
		for nd in 4:
			var nc: Vector2i = c + GridManager.DIRS[nd]
			if not Rect2i(Vector2i.ZERO, GridManager.SIZE).has_point(nc) or GridManager.blocked.has(nc): continue
			if d >= 0 and nd == (d + 2) % 4: continue
			var cost: float = cur[0] + (0.3 if GridManager.is_road(nc) else 1.0) + (6.0 if d >= 0 and nd != d else 0.0)
			if not GridManager.is_road(nc) and nc != b:
				for q in GridManager.DIRS: if nc + q != c and GridManager.is_road(nc + q): cost += 1.5 # nicht dicht neben fremden Straßen
			var nk := Vector3i(nc.x, nc.y, nd)
			if cost < dist.get(nk, INF):
				dist[nk] = cost; prev[nk] = ck; open.append([cost, nc, nd])
	var out: Array[Vector2i] = []
	if end.z < 0: return out
	var k := end
	while true:
		out.push_front(Vector2i(k.x, k.y))
		if not prev.has(k): break
		k = prev[k]
	return out

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main); get_tree().current_scene = main
	await get_tree().process_frame
	var ws: Workshop = get_tree().get_nodes_in_group("workshops")[0]
	var tr: RaceTrack = get_tree().get_nodes_in_group("tracks")[0]
	var dp: PartsDepot = get_tree().get_nodes_in_group("depots")[0]
	var town: Town = get_tree().get_nodes_in_group("towns")[0]
	ok(not PathManager.connected(ws.entrance_cell(), tr.entrance_cell()), "Start: Werkstatt nicht verbunden")
	ok(tr.pts.size() > 80, "Strecke hat Layout (%d m)" % int(tr.length))
	var n := connect_cells(ws.entrance_cell(), tr.entrance_cell()) + connect_cells(dp.entrance_cell(), ws.entrance_cell()) + connect_cells(town.road_cells[-1], tr.entrance_cell())
	ok(n > 20, "Straßen gebaut: %d" % n)
	ok(PathManager.connected(ws.entrance_cell(), tr.entrance_cell()), "Werkstatt ↔ Strecke verbunden")
	ok(PathManager.connected(dp.entrance_cell(), ws.entrance_cell()), "Depot ↔ Werkstatt verbunden")
	# Tuning ändert Modell
	var car := CustomizableCar.new(); car.setup = PartsDB.stock_setup("T", Color.RED); add_child(car)
	await get_tree().process_frame
	ok(car.mount("SpoilerMount").get_child_count() == 0, "Serie: kein Spoiler")
	car.setup.install(PartsDB.get_part("spoiler_gt"))
	ok(car.mount("SpoilerMount").get_child_count() == 1, "GT-Flügel sichtbar montiert")
	var s0: float = PartsDB.stock_setup("A", Color.RED).stats().max_speed
	car.setup.install(PartsDB.get_part("eng_race"))
	ok(car.setup.stats().max_speed > s0, "Renn-Motor erhöht Topspeed")
	car.queue_free()
	tr.race_finished.connect(func(_t, res): raced += 1; print("  Rennen: ", res.map(func(r): return "%s P%d %s" % [r.name, r.pos, RaceTrack.fmt_time(r.time)])))
	var st0 := ws.stock
	ws.receive(0)
	GameClock.speed = 3.0
	Engine.time_scale = 4.0
	EconomyManager.money = 100000
	var money0 := EconomyManager.money

	while t < 900.0 and raced < 4:
		await get_tree().process_frame
		t += get_process_delta_time() * GameClock.speed
	ok(raced >= 3, "Mindestens 3 Rennen gefahren (%d)" % raced)
	ok(EconomyManager.fame > 0, "Ruhm erhalten (%d)" % EconomyManager.fame)
	ok(EconomyManager.money != money0, "Geld verändert (%d)" % (EconomyManager.money - money0))
	ok(tr.record < INF, "Rundenrekord gesetzt (%s)" % RaceTrack.fmt_time(tr.record))
	ok(ws.stock != st0 or ws.ordered > 0 or ws.car.condition() < 1.0, "Logistik aktiv (Kisten %d, bestellt %d, Zustand %.2f)" % [ws.stock, ws.ordered, ws.car.condition()])
	# Verschleiß erzwingen → Service verbraucht Kisten, Depot liefert nach
	for s in 4: ws.car.wear[s] = 0.9
	ws.stock = 0; ws._update_crates()
	var t1 := t
	var dbg := 0.0
	while t - t1 < 240.0 and ws.car.condition() < 0.5:
		await get_tree().process_frame
		t += get_process_delta_time() * GameClock.speed
		if t - dbg > 30.0: dbg = t; print("  dbg ms=", Time.get_ticks_msec(), " fps=", Engine.get_frames_per_second(), " ", ws.state, " stock ", ws.stock, " ord ", ws.ordered, " q ", dp.queue.size(), " trucks ", dp.trucks, " cond ", ws.car.condition())
	ok(ws.car.condition() >= 0.5, "Depot lieferte, Kart gewartet (Zustand %.2f)" % ws.car.condition())
	# Klassen: GT-Umbau, GT-Ring nur für GT, Prämie höher, Rennen läuft mit GT-KI
	EconomyManager.fame = 250
	while not ws.state in ["home", "service"]:
		await get_tree().process_frame
		t += get_process_delta_time() * GameClock.speed
	ok(ws.upgrade_class("gt"), "GT-Umbau durchgeführt")
	ok(ws.car.stats().max_speed > 18.0, "GT-Basiswerte aktiv (%.1f)" % ws.car.stats().max_speed)
	var gt: RaceTrack = main.create_site("gt", Rect2i(34, 37, 22, 13), Vector2i(2, -1))
	ok(gt.allows(ws) and not tr.allows(ws), "GT-Ring erlaubt GT, Sprint-Strecke nicht")
	ok(gt.prize_for("gt") > tr.prize_for("kart") * 3, "GT-Prämie höher (%d)" % gt.prize_for("gt"))
	connect_cells(tr.entrance_cell(), gt.entrance_cell())
	var gt_done := [false]
	gt.race_finished.connect(func(_t, res): gt_done[0] = res.any(func(r): return r.player); print("  GT: ", res.map(func(r): return "%s P%d" % [r.name, r.pos])))
	var t2 := t
	while t - t2 < 300.0 and not gt_done[0]:
		await get_tree().process_frame
		t += get_process_delta_time() * GameClock.speed
	ok(gt_done[0], "GT-Wagen fuhr Rennen auf dem GT-Ring")
	SaveSystem.save_game()
	ok(FileAccess.file_exists(SaveSystem.PATH), "Spielstand gespeichert")
	print("FAILS: %d" % fails)
	Engine.time_scale = 1.0
	get_tree().quit(1 if fails > 0 else 0)
