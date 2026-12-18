extends Node
## Bewegungs-Audit: alle Fahrzeuge jeden Frame. godot --headless --fixed-fps 60 -s tools/run.gd -- move_audit [Sekunden]
## Prüft Sprünge, Drehungs-Schnappen, Seitwärts-/Rückwärtsfahren, Überlappungen, Hänger, Fahrzeuge neben der Straße.
var main: Node
var prev := {} ## id -> [pos, yaw]
var still := {} ## id -> Sekunden ohne Bewegung
var issues := {}
var samples := {}
var frames := 0

func _issue(k: String, msg: String) -> void:
	issues[k] = issues.get(k, 0) + 1
	if not samples.has(k): samples[k] = []
	if samples[k].size() < 4: samples[k].append(msg)

var hist := {}
var leak_shown := 0
var _dims := {}

## Echte Grundfläche des Modells (lokal: Mitte-Versatz entlang Fahrtrichtung, halbe Länge/Breite).
func _dim(a: Node3D) -> Array:
	var id := a.get_instance_id()
	if _dims.has(id): return _dims[id]
	var box := AABB(); var first := true
	for g in a.find_children("*", "VisualInstance3D", true, false):
		var vi := g as VisualInstance3D
		if vi is Label3D or vi is GPUParticles3D: continue
		var xf: Transform3D = a.global_transform.affine_inverse() * vi.global_transform
		var bb: AABB = xf * vi.get_aabb()
		if first: box = bb; first = false
		else: box = box.merge(bb)
	var r := [Vector2(box.get_center().x, box.get_center().z), Vector2(box.size.z, box.size.x) * 0.5]
	if not first and a.model.scale.x > 0.99: _dims[id] = r
	return r

func _hit(a: Node3D, b: Node3D) -> bool:
	var da := _dim(a); var db := _dim(b)
	var fa3: Vector3 = -a.global_basis.z; var fb3: Vector3 = -b.global_basis.z
	var fa := Vector2(fa3.x, fa3.z).normalized(); var fb := Vector2(fb3.x, fb3.z).normalized()
	var ra := Vector2(-fa.y, fa.x); var rb := Vector2(-fb.y, fb.x)
	var pa := Vector2(a.global_position.x, a.global_position.z) + ra * (da[0] as Vector2).x - fa * (da[0] as Vector2).y
	var pb := Vector2(b.global_position.x, b.global_position.z) + rb * (db[0] as Vector2).x - fb * (db[0] as Vector2).y
	var axes := [fa, ra, fb, rb]
	for ax: Vector2 in axes:
		var ea := (da[1] as Vector2).x * absf(fa.dot(ax)) + (da[1] as Vector2).y * absf(ra.dot(ax))
		var eb := (db[1] as Vector2).x * absf(fb.dot(ax)) + (db[1] as Vector2).y * absf(rb.dot(ax))
		if absf((pb - pa).dot(ax)) > ea + eb - 0.06: return false # Eindringtiefe < 6 cm: Ecken der Modelle sind gerundet → unsichtbar
	return true
var shown := 0
var shown_pairs := {}

func _chain(a) -> String:
	var out := ""
	var cur = a
	var seen := {}
	for step in 30:
		if seen.has(cur): out += "  ZYKLUS"; break
		seen[cur] = true
		if cur == null or not is_instance_valid(cur) or not cur is RoadAgent or cur._i + 1 >= cur.path.size(): break
		var j: int = cur._i + 1
		var k: Vector3i = cur.block_key if cur.block_key.z >= 0 else PathManager.key(cur.path[j], cur._dir(j), cur._din(j))
		var h = PathManager.holder(k)
		out += "\n   %s @%s dir%d wants %s key%s held=%s" % [cur.name, cur.path[cur._i], cur._dir(cur._i), cur.path[j], k, (h.name + " " + _dbg(h)) if h and is_instance_valid(h) else "-"]
		if h == a: out += "  ZYKLUS"; break
		cur = h if h != null else (cur.dbg_front if is_instance_valid(cur.dbg_front) and cur.v < 0.05 else null)
	return out

func _dbg(a) -> String:
	if a is RoadAgent: return "i=%d/%d s=%.2f cell=%s w=%.1f stuck=%s fwd=%s held=%s front=%s v=%.2f tg=%.2f g=%s sp=%s want=%s" % [a._i, a.path.size(), a._s, a.path[a._i], a._waited, a._stuck, a.path[mini(a._i + 1, a.path.size() - 1)], a._held, (a.dbg_front.name if is_instance_valid(a.dbg_front) else "-"), a.v, a.dbg_target, a._ghost, a._spawned, PathManager._want.get(Vector2i(a.block_key.x, a.block_key.y), [])]
	if a is RaceRunner: return "RUN %s %s s=%.2f lat=%.2f v=%.1f go=%s fin=%s" % [a.track.title, a.setup.car_name, a.s, a.lat, a.v, a.go, a.finished]
	return ""

func _ready() -> void:
	var secs := float(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 240.0
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main); get_tree().current_scene = main
	await get_tree().process_frame
	var CT = load("res://tests/core_test.gd")
	var ws = get_tree().get_nodes_in_group("workshops")[0]; var tr = get_tree().get_nodes_in_group("tracks")[0]
	var dp = get_tree().get_nodes_in_group("depots")[0]; var towns := get_tree().get_nodes_in_group("towns")
	EconomyManager.money = 90000; EconomyManager.fame = 260
	var dr = main.create_site("drift", Rect2i(54, 16, 13, 13), Vector2i(-1, 6))
	var gt = main.create_site("gt", Rect2i(34, 37, 22, 13), Vector2i(2, -1))
	var w2 = main.create_site("workshop", Rect2i(30, 14, 3, 2), Vector2i(1, 2)); w2.car.set_class("gt")
	CT.connect_cells(ws.entrance_cell(), tr.entrance_cell()); CT.connect_cells(dp.entrance_cell(), ws.entrance_cell())
	CT.connect_cells(towns[0].road_cells[-1], tr.entrance_cell()); CT.connect_cells(tr.entrance_cell(), dr.entrance_cell())
	CT.connect_cells(tr.entrance_cell(), gt.entrance_cell()); CT.connect_cells(w2.entrance_cell(), gt.entrance_cell())
	CT.connect_cells(towns[1].road_cells[0], gt.entrance_cell()); CT.connect_cells(dp.entrance_cell(), w2.entrance_cell())
	for t in [tr, dr, gt]: t._t = 25.0
	GameClock.speed = float(OS.get_cmdline_user_args()[2]) if OS.get_cmdline_user_args().size() > 2 else 1.0
	var t := 0.0
	var max_cars := 0; var max_run := 0; var races := 0
	for tk in [tr, dr, gt]: tk.race_finished.connect(func(_a, res): races += 1; print("  ", _a.title, ": ", res.map(func(r): return "%s P%d" % [r.name, r.pos])))
	var overtakes := 0
	var order := {}
	while t < secs:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt * GameClock.speed
		frames += 1
		var ags := get_tree().get_nodes_in_group("road_agents").filter(func(a): return a._spawned and not a._leaving)
		var rns: Array = []
		for tk in [tr, dr, gt]: rns.append_array(tk.runners.filter(func(r): return is_instance_valid(r) and not r._leaving))
		for a in ags:
			if a._ghost and not a.has_meta("gz"):
				a.set_meta("gz", 1); _issue("geist (Blockade gelöst)", "%s t=%.1f %s" % [a.name, t, _dbg(a)])
				if issues["geist (Blockade gelöst)"] in [1, 10, 20]: print("WAITFOR ", _chain(a))
		max_cars = maxi(max_cars, ags.size()); max_run = maxi(max_run, rns.size())
		for a in ags + rns:
			var id: int = a.get_instance_id()
			var yaw: float = (-a.global_basis.z).signed_angle_to(Vector3.FORWARD, Vector3.UP)
			var pos: Vector3 = a.global_position
			if prev.has(id):
				var d: Vector3 = pos - prev[id][0]
				var vmax: float = (a.v + 2.0) * dt * GameClock.speed * 1.5 + 0.05
				if d.length() > vmax: _issue("sprung", "%s %.2fm (v=%.1f) t=%.1f %s" % [a.name, d.length(), a.v, t, _dbg(a)])
				var dyaw := absf(wrapf(yaw - prev[id][1], -PI, PI))
				if dyaw > 8.0 * dt * GameClock.speed + 0.02: _issue("dreh-schnapp", "%s %.2frad t=%.1f %s" % [a.name, dyaw, t, _dbg(a)])
				if d.length() > 0.02:
					var ang := rad_to_deg(d.normalized().angle_to(-a.global_basis.z))
					if ang > 35.0: _issue("seitwärts/rückwärts", "%s %.0f° d=%.3f t=%.1f %s PREV %s" % [a.name, ang, d.length(), t, _dbg(a), prev[id][2]])
					still[id] = 0.0
				else: still[id] = still.get(id, 0.0) + dt * GameClock.speed
				if still[id] > 60.0 and a is RoadAgent:
					_issue("hänger>60s", "%s t=%.1f %s" % [a.name, t, _dbg(a)]); still[id] = -1e9
					if issues["hänger>60s"] <= 2: print("HANG ", _chain(a))
			prev[id] = [pos, yaw, _dbg(a) + " v=%.2f" % a.v]
			if a is RoadAgent:
				if not hist.has(id): hist[id] = []
				hist[id].append("t=%.2f i=%d s=%.2f v=%.2f tg=%.2f bk=%s pos=(%.2f,%.2f) fwd=(%.2f,%.2f)" % [t, a._i, a._s, a.v, a.dbg_target, a.block_key, pos.x, pos.z, -a.global_basis.z.x, -a.global_basis.z.z])
				if hist[id].size() > 40: hist[id].pop_front()
			if a is RoadAgent and not GridManager.is_road(GridManager.to_cell(pos)): _issue("neben-straße", "%s at %s t=%.1f" % [a.name, GridManager.to_cell(pos), t])
		# Konsistenz: jede Reservierung gehört zu einem Eintrag in _held
		if leak_shown < 2:
			for k in PathManager.occ:
				var h = PathManager.occ[k]
				if is_instance_valid(h) and h is RoadAgent and not h._held.any(func(e): return e[1] == k):
					leak_shown += 1
					print("LEAK ", k, " ", h.name, " ", _dbg(h), " path=", h.path)
					for hh in hist.get(h.get_instance_id(), []).slice(-40): print("    ", hh)
					break
		# Überlappungen
		for i in ags.size():
			for j in range(i + 1, ags.size()):
				var dd: float = ags[i].global_position.distance_to(ags[j].global_position)
				var dv: Vector3 = ags[j].global_position - ags[i].global_position
				var fw: Vector3 = -ags[i].global_basis.z
				var al := absf(dv.dot(fw)); var sd := (dv - fw * dv.dot(fw)).length()
				if ags[i]._ghost or ags[j]._ghost or not ags[i]._spawned or not ags[j]._spawned: continue
				var fb: Vector3 = -ags[j].global_basis.z
				var hit := _hit(ags[i], ags[j])
				if hit and shown < 3 and not shown_pairs.has([ags[i], ags[j]]):
					shown += 1; shown_pairs[[ags[i], ags[j]]] = true
					print("OVERLAP ", ags[i].name, " ", ags[j].name, " dims ", _dim(ags[i]), _dim(ags[j]))
					for idx in [i, j]:
						print("  ", ags[idx].name, " path=", ags[idx].path.slice(maxi(ags[idx]._i - 2, 0), ags[idx]._i + 3))
						for hh in hist.get(ags[idx].get_instance_id(), []).slice(-25): print("    ", hh)
				if hit: _issue("überlappung-straße", "%s/%s al=%.2f sd=%.2f t=%.1f %s | %s" % [ags[i].name, ags[j].name, al, sd, t, _dbg(ags[i]), _dbg(ags[j])])
		for tk in [tr, dr, gt]:
			var rs: Array = tk.runners.filter(func(r): return is_instance_valid(r) and not r._leaving)
			for i in rs.size():
				for j in range(i + 1, rs.size()):
					var a: RaceRunner = rs[i]; var b: RaceRunner = rs[j]
					var g := a.gap_to(b); if g > tk.length * 0.5: g -= tk.length
					if absf(g) < (a.length + b.length) * 0.5 - 0.1 and absf(a.lat - b.lat) < (a.width + b.width) * 0.5 - 0.05:
						if issues.get("kollision-rennen", 0) < 3: print("RC a=%s s=%.2f lat=%.3f v=%.2f w=%.2f l=%.2f fin=%s | b=%s s=%.2f lat=%.3f v=%.2f w=%.2f l=%.2f fin=%s closeA=%s closeB=%s len=%.1f btrack=%s ain=%s bgo=%s bproc=%s" % [a.setup.car_name, a.s, a.lat, a.v, a.width, a.length, a.finished, b.setup.car_name, b.s, b.lat, b.v, b.width, b.length, b.finished, a._closing(a.lat, a.lat + signf(b.lat - a.lat) * 0.05), b._closing(b.lat, b.lat + signf(a.lat - b.lat) * 0.05), tk.length, b.track == tk, b._others().has(a), b.go, b.is_processing()])
						_issue("kollision-rennen", "%s/%s g=%.2f lat=%.2f/%.2f t=%.1f" % [a.setup.car_name, b.setup.car_name, g, a.lat, b.lat, t])
			# Überholungen zählen (Platzwechsel)
			for r in rs:
				var p: int = r.place_pos()
				var k: int = r.get_instance_id()
				if order.has(k) and order[k] > p and r.go and not r.finished and r._rng: overtakes += 1
				order[k] = p
	print("AUDIT %.0fs, %d Frames, max %d Straßen-Fz, %d Renn-Fz, %d Rennen, %d Platzwechsel" % [t, frames, max_cars, max_run, races, overtakes])
	for k in issues: print("  %s: %d  z.B. %s" % [k, issues[k], samples[k]])
	if issues.is_empty(): print("  SAUBER")
	get_tree().quit()
