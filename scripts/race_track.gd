class_name RaceTrack
extends Site
## Rennstrecke: geschlossenes Layout (Kurve), Rennkalender (Intervall), Fahrerlager, Rennen mit Rundenzeiten,
## Preisgeld/Ruhm, Zuschauer-Tickets, Streckenrekord.
signal race_started(track: RaceTrack)
signal race_finished(track: RaceTrack, results: Array)
signal lap_record(track: RaceTrack, runner: Node3D, time: float)
enum Kind { SPRINT, DRIFT, RALLY, GT }
const CLASSES := {Kind.SPRINT: ["kart", "rally"], Kind.DRIFT: ["kart", "rally", "gt"], Kind.RALLY: ["rally", "gt"], Kind.GT: ["gt"]}
const FACTOR := [1.0, 1.4, 1.3, 1.6]
const LAYOUTS := {
	Kind.SPRINT: [Vector2(-0.1, 0.8), Vector2(0.62, 0.8), Vector2(0.97, 0.35), Vector2(0.9, -0.5), Vector2(0.55, -0.82), Vector2(0.2, -0.6),
		Vector2(-0.08, -0.1), Vector2(-0.42, -0.72), Vector2(-0.85, -0.78), Vector2(-1.0, 0.05), Vector2(-0.8, 0.78)],
	Kind.DRIFT: [Vector2(-0.1, 0.88), Vector2(0.55, 0.88), Vector2(0.95, 0.45), Vector2(0.45, 0.1), Vector2(0.92, -0.35), Vector2(0.72, -0.9),
		Vector2(0.05, -0.72), Vector2(-0.2, -0.2), Vector2(-0.85, -0.55), Vector2(-0.98, 0.25), Vector2(-0.8, 0.86)],
	Kind.RALLY: [Vector2(-0.1, 0.85), Vector2(0.5, 0.7), Vector2(0.9, 0.85), Vector2(0.95, 0.1), Vector2(0.6, -0.2), Vector2(0.85, -0.8),
		Vector2(0.2, -0.85), Vector2(-0.05, -0.3), Vector2(-0.5, -0.85), Vector2(-0.95, -0.5), Vector2(-0.7, 0.1), Vector2(-0.95, 0.7)],
	Kind.GT: [Vector2(-0.2, 0.82), Vector2(0.7, 0.82), Vector2(0.97, 0.4), Vector2(0.92, -0.6), Vector2(0.6, -0.85), Vector2(-0.1, -0.85),
		Vector2(-0.35, -0.4), Vector2(-0.75, -0.75), Vector2(-0.98, -0.2), Vector2(-0.85, 0.75)],
}
const INTERVAL := 45.0
var width := 5.2
@export var kind: Kind = Kind.SPRINT
@export var title := "Sprint-Strecke"
@export var laps := 3
@export var difficulty := 0
var pts := PackedVector3Array()
var curv := PackedFloat32Array()
var line := PackedFloat32Array()
var tans := PackedVector3Array()
var length := 0.0
var ds := 1.0
var race_no := 0
var state := "waiting" ## waiting, countdown, racing
var waiting: Array = [] ## Workshops im Fahrerlager
var fans: Array = [] ## Herkunftszellen der Zuschauer
var runners: Array = []
var record := INF
var record_holder := ""
var last_results: Array = []
var _t := INTERVAL
var _race_t := 0.0
var _lights: Label3D
var _skids: MultiMeshInstance3D
var _skid_i := 0
var _pit: Node3D

func site_name() -> String:
	return title

func classes() -> Array:
	return CLASSES[kind]

## Siegprämie je Klasse (Klassenfaktor × Streckenfaktor).
func prize_for(cls: String) -> int:
	return int(350.0 * CarSetup.CLASSES[cls].mult * FACTOR[kind]) + difficulty * 200

func prize_base() -> int:
	return prize_for(classes()[-1])

func fame_for(cls: String) -> Array:
	var m: float = [1.0, 1.6, 1.4, 2.0][kind] * (1.0 + CarSetup.ORDER.find(cls) * 0.5)
	return [6, 4, 2, 1].map(func(f): return int(round(f * m)))

func ticket_price() -> int:
	return 18 + EconomyManager.fame / 20

func fan_demand() -> int:
	return clampi(2 + EconomyManager.fame / 40, 2, 6) ## je Stadt; mehr Ruhm → mehr Fans (Ticketpreis steigt stattdessen weiter)

func allows(ws: Node3D) -> bool:
	return ws.car.car_class in classes()

func time_to_start() -> float:
	return _t if state == "waiting" else 999.0

func _build() -> void:
	add_to_group("tracks"); add_to_group("selectable")
	_make_layout()
	_render()
	_props()
	_lights = WorldFx.label("", 140, Color(1, 0.3, 0.25)); _lights.position = pts[0] + Vector3(0, 7, 0); add_child(_lights)
	_skids = MultiMeshInstance3D.new()
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := PlaneMesh.new(); q.size = Vector2(0.2, 0.6); mm.mesh = q; mm.instance_count = 700
	for i in 700: mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	_skids.multimesh = mm; _skids.material_override = Art.mat(Color(0.08, 0.08, 0.09, 0.22)); _skids.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_skids)
	_pit = Node3D.new(); add_child(_pit)

func _half() -> Vector2:
	return Vector2(rect.size) * GridManager.CELL * 0.5 - Vector2(7.5, 7.5)

func _make_layout() -> void:
	var c := Curve3D.new(); c.bake_interval = 0.5
	var lp: Array = LAYOUTS[kind]
	var h := _half()
	var p: Array[Vector3] = []
	for v in lp: p.append(Vector3(v.x * h.x, 0, v.y * h.y))
	var n := p.size()
	for i in n + 1:
		var a := p[(i - 1 + n) % n]; var b := p[(i + 1) % n]
		var t := (b - a) * 0.22
		c.add_point(p[i % n], -t, t)
	var raw := c.get_baked_points()
	length = c.get_baked_length()
	var cnt := int(length / 1.0)
	ds = length / cnt
	pts.resize(cnt); curv.resize(cnt)
	for i in cnt: pts[i] = c.sample_baked(i * ds)
	_calc_curv()
	# Mindestradius erzwingen (sonst Spitzkehren mit sich überschneidenden Rändern): enge Stellen glätten, neu abtasten
	var kmax := 1.0 / (width * 0.5 + 4.0)
	for it in 60:
		var worst := 0.0
		for k in curv: worst = maxf(worst, absf(k))
		if worst <= kmax: break
		var np := pts.duplicate()
		for i in cnt:
			var hot := false
			for j in range(-6, 7):
				if absf(curv[(i + j + cnt) % cnt]) > kmax: hot = true; break
			if hot: np[i] = pts[i] * 0.4 + (pts[(i - 1 + cnt) % cnt] + pts[(i + 1) % cnt]) * 0.3
		var c2 := Curve3D.new(); c2.bake_interval = 0.5
		for i in cnt + 1: c2.add_point(np[i % cnt])
		length = c2.get_baked_length(); cnt = int(length / 1.0); ds = length / cnt
		pts.resize(cnt); curv.resize(cnt)
		for i in cnt: pts[i] = c2.sample_baked(i * ds)
		_calc_curv()
	raw.clear()
	# Ideallinie (−1 links … +1 rechts): innen am Scheitel, außen davor/danach (geglättete Krümmung)
	line.resize(cnt)
	for i in cnt:
		var a := 0.0
		for j in range(-7, 8): a += curv[(i + j + cnt) % cnt]
		line[i] = clampf(-a / 15.0 * 14.0, -1.0, 1.0)
	for pass_ in 3:
		var tmp := line.duplicate()
		for i in cnt: line[i] = (tmp[(i - 4 + cnt) % cnt] + tmp[i] * 2.0 + tmp[(i + 4) % cnt]) * 0.25

func _calc_curv() -> void:
	var cnt := pts.size()
	tans.resize(cnt)
	for i in cnt: tans[i] = (pts[(i + 1) % cnt] - pts[(i - 1 + cnt) % cnt]).normalized()
	for i in cnt:
		var a := pts[(i - 2 + cnt) % cnt]; var m := pts[i]; var b := pts[(i + 2) % cnt]
		var d1 := (m - a).normalized(); var d2 := (b - m).normalized()
		curv[i] = d1.signed_angle_to(d2, Vector3.UP) / (ds * 2.0)

func _render() -> void:
	var k := Kit.new()
	var loop := pts.duplicate(); loop.append(pts[0])
	var hw := width * 0.5
	var gravel := kind == Kind.RALLY
	k.ribbon(loop, -hw - 2.2, hw + 2.2, 0.025, Art.PAL.grass.lightened(0.08) if not gravel else Color(0.6, 0.62, 0.34)) # Randstreifen
	k.ribbon(loop, -hw, hw, 0.05, Color(0.27, 0.275, 0.29) if not gravel else Color(0.7, 0.58, 0.42))
	if gravel:
		k.ribbon(loop, -hw * 0.55, -hw * 0.35, 0.058, Color(0.62, 0.5, 0.36)); k.ribbon(loop, hw * 0.35, hw * 0.55, 0.058, Color(0.62, 0.5, 0.36)) # Fahrspuren
	else:
		k.ribbon(loop, -hw + 0.18, -hw + 0.32, 0.065, Art.PAL.line)
		k.ribbon(loop, hw - 0.32, hw - 0.18, 0.065, Art.PAL.line)
	# Curbs nur in Kurven (rot/weiß), nicht auf Schotter
	var seg := PackedVector3Array()
	for i in (pts.size() + 1 if not gravel else 0):
		var on := absf(curv[i % pts.size()]) > 0.035
		if on: seg.append(pts[i % pts.size()])
		if (not on or i == pts.size()) and seg.size() > 2:
			k.ribbon(seg, -hw - 0.7, -hw, 0.08, Art.PAL.kerb_r, Art.PAL.line, 1.0)
			k.ribbon(seg, hw, hw + 0.7, 0.08, Art.PAL.kerb_r, Art.PAL.line, 1.0)
			seg = PackedVector3Array()
		elif not on: seg = PackedVector3Array()
	# Kiesbetten außen an engen Kurven (durchgehende Bänder)
	var gseg := PackedVector3Array(); var gs := 0.0
	for i in pts.size() + 1:
		var c := curv[i % pts.size()]
		var on := absf(c) > 0.05
		var sg := signf(c)
		if on and (gseg.is_empty() or sg == gs):
			gseg.append(pts[i % pts.size()]); gs = sg
			continue
		if gseg.size() > 3:
			if gs > 0: k.ribbon(gseg, hw + 0.75, hw + 3.6, 0.04, Art.PAL.sand)
			else: k.ribbon(gseg, -hw - 3.6, -hw - 0.75, 0.04, Art.PAL.sand)
		gseg = PackedVector3Array()
		if on: gseg.append(pts[i % pts.size()]); gs = sg
	# Start/Ziel: Schachbrett
	var d0 := (pts[1] - pts[0]).normalized(); var r0 := d0.cross(Vector3.UP)
	for i in 10:
		for j in 2:
			var c := Color.WHITE if (i + j) % 2 == 0 else Color(0.08, 0.08, 0.09)
			var p := pts[0] + r0 * (-hw + (i + 0.5) * width / 10.0) + d0 * (j - 0.5) * 0.52
			k.box(p + Vector3(0, 0.07, 0), Vector3(0.52, 0.02, 0.52), c, atan2(d0.x, d0.z))
	Art.mesh_node(self, k.commit())

func _props() -> void:
	var d0 := (pts[1] - pts[0]).normalized(); var r0 := d0.cross(Vector3.UP)
	var yaw := atan2(d0.x, d0.z)
	var out := r0 if r0.dot(pts[0]) > 0 else -r0 # außen = weg vom Mittelpunkt
	var hw := width * 0.5
	# Tribüne außen an der Start-Geraden, Blick zur Strecke
	var gs_yaw := atan2(out.x, out.z)
	Art.mesh_node(self, Props.grandstand(14.0, rect.position.x), pts[0] + out * (hw + 6.8) - d0 * 2.0, gs_yaw)
	Art.mesh_node(self, Props.gantry(width + 1.4), pts[0], yaw + PI * 0.5)
	Art.mesh_node(self, Props.barrier(10.0), pts[0] + out * (hw + 2.6) + d0 * 11.0, yaw + PI * 0.5)
	Art.mesh_node(self, Props.barrier(10.0), pts[0] + out * (hw + 2.6) - d0 * 14.0, yaw + PI * 0.5)
	# Boxen an der Einfahrt, parallel zum Rand
	var f := facing(); var fw := Vector3(sin(f), 0, cos(f))
	var edge := GridManager.to_world(entrance_cell()) - center() - fw * 4.0
	Art.mesh_node(self, Props.pits(10.0), edge - fw * 1.9 + fw.cross(Vector3.UP) * 7.0, f)
	Art.mesh_node(self, Props.tent(Color(0.95, 0.35, 0.3)), edge - fw * 2.2 - fw.cross(Vector3.UP) * 5.0, f)
	Art.mesh_node(self, Props.tent(Color(0.3, 0.55, 0.95)), edge - fw * 2.2 - fw.cross(Vector3.UP) * 9.0, f)
	var rng := RandomNumberGenerator.new(); rng.seed = rect.position.x * 31 + rect.position.y
	var h := _half() + Vector2(6.0, 6.0)
	for i in 26:
		var p := Vector3(rng.randf_range(-1, 1) * h.x, 0, rng.randf_range(-1, 1) * h.y)
		if _dist_to_track(p) < width + 5.0 or p.distance_to(edge) < 12.0 or p.distance_to(pts[0] + out * (hw + 6.0)) < 10.0: continue
		var m := Art.kmodel("nature-kit/" + ["tree_cone", "tree_default", "plant_bushLarge", "rock_largeA", "tree_oak", "flower_yellowA"][i % 6], rng.randf_range(1.6, 3.8))
		m.position = p; m.rotation.y = rng.randf() * TAU; add_child(m)
	# Reifenstapel außen an engen Kurven
	var last := -99
	for j in pts.size():
		if absf(curv[j]) < 0.07 or j - last < 10: continue
		last = j
		var dj := (pts[(j + 1) % pts.size()] - pts[j]).normalized(); var oj := dj.cross(Vector3.UP) * (1.0 if curv[j] > 0 else -1.0)
		for t in 3: Art.mesh_node(self, Props.tires(2), pts[j] + oj * (hw + 4.3) + dj * (t - 1) * 0.8)

func _dist_to_track(p: Vector3) -> float:
	var best := INF
	for i in range(0, pts.size(), 3): best = minf(best, pts[i].distance_to(p))
	return best

## Position/Richtung bei Strecke s (lokal).
func sample(s: float) -> Array:
	var n := pts.size()
	var f := fposmod(s, length) / ds
	var i := int(f) % n; var j := (i + 1) % n
	var p := pts[i].lerp(pts[j], f - int(f))
	var d := tans[i].lerp(tans[j], f - int(f)).normalized() # stetige Richtung (kein Knick zwischen Stützpunkten)
	return [p, d, lerpf(curv[i], curv[j], f - int(f)), lerpf(line[i], line[j], f - int(f))]

func add_skid(xf: Transform3D) -> void:
	_skids.multimesh.set_instance_transform(_skid_i, xf)
	_skid_i = (_skid_i + 1) % _skids.multimesh.instance_count

func arrive(ws: Node3D) -> void:
	waiting.append(ws); ws.at_track(); _refresh_pit(); status_changed.emit()

func fan_arrived(home: Vector2i) -> void:
	fans.append(home)

func _refresh_pit() -> void:
	for c in _pit.get_children(): c.queue_free()
	var f := facing(); var fw := Vector3(sin(f), 0, cos(f)); var side := fw.cross(Vector3.UP)
	var base := GridManager.to_world(entrance_cell()) - center() - fw * 9.0
	for i in waiting.size():
		var k := CustomizableCar.new(); k.setup = waiting[i].car; k.scale = Vector3.ONE * CustomizableCar.view_scale(k.setup.car_class)
		k.position = base + side * (i * 3.0 - 2.0); k.rotation.y = f; _pit.add_child(k)

func _enter_tree() -> void:
	process_priority = 5 # nach den Fahrern: Seitenkontakt-Auflösung sieht die Positionen dieses Frames

## Sicherheitsnetz: berühren sich zwei Autos seitlich, werden sie sanft auseinandergeschoben (kein Durchdringen).
func _separate() -> void:
	var rs := runners.filter(func(r): return is_instance_valid(r) and not r._leaving and r.go)
	for i in rs.size():
		for j in range(i + 1, rs.size()):
			var a: RaceRunner = rs[i]; var b: RaceRunner = rs[j]
			var g := a.gap_to(b); if g > length * 0.5: g -= length
			if absf(g) >= (a.length + b.length) * 0.5: continue
			var need := (a.width + b.width) * 0.5 + 0.04
			var d := b.lat - a.lat
			if absf(d) >= need: continue
			var sg := signf(d) if absf(d) > 0.001 else 1.0
			var push := (need - absf(d)) * 0.5
			var na := clampf(a.lat - sg * push, -a.max_lat(), a.max_lat())
			var nb := clampf(b.lat + sg * push, -b.max_lat(), b.max_lat())
			var rest := need - absf(nb - na)
			if rest > 0.0: # eine Seite am Rand → die andere schiebt weiter
				if absf(na) >= a.max_lat() - 0.001: nb = clampf(nb + sg * rest, -b.max_lat(), b.max_lat())
				else: na = clampf(na - sg * rest, -a.max_lat(), a.max_lat())
			a.lat = na; b.lat = nb
			if absf(nb - na) < need - 0.05: # kein Platz nebeneinander → der Hintere bleibt dahinter
				var back: RaceRunner = a if g > 0.0 else b; var front: RaceRunner = b if g > 0.0 else a
				back.s -= (a.length + b.length) * 0.5 - absf(g); back.v = minf(back.v, front.v)
			a._place(0.0); b._place(0.0)

func _process(dt: float) -> void:
	dt *= GameClock.speed
	if dt == 0.0: return
	if state == "racing" or state == "cooldown": _separate()
	match state:
		"waiting":
			_t -= dt
			if _t <= 0.0: _start_countdown()
		"countdown":
			_t -= dt
			_lights.text = "%d" % ceili(_t) if _t > 0.0 else "GO!"
			_lights.modulate = Color(1, 0.3, 0.25) if _t > 0.0 else Color(0.3, 1, 0.4)
			if _t <= 0.0:
				state = "racing"; _race_t = 0.0
				for r in runners: r.go = true
		"racing":
			_race_t += dt
			if _t > -1.5: _t -= dt
			else: _lights.text = ""
			var leader_done := runners.any(func(r): return r.finished)
			var all_done := runners.all(func(r): return r.finished)
			if all_done or (leader_done and _race_t > _finish_deadline()):
				_finish()

var _leader_time := 0.0
func _finish_deadline() -> float:
	if _leader_time == 0.0:
		for r in runners:
			if r.finished: _leader_time = _race_t
	return _leader_time + 10.0

func _start_countdown() -> void:
	race_no += 1
	state = "countdown"; _t = 3.0; _leader_time = 0.0
	for c in _pit.get_children(): c.queue_free()
	var setups: Array = []
	for ws in waiting: setups.append({"setup": ws.car, "ws": ws})
	var rng := RandomNumberGenerator.new(); rng.seed = race_no * 97 + rect.position.x
	var names := ["Bruno", "Lia", "Kenji", "Mara", "Tomás", "Ivy"]
	# KI fährt die höchste Klasse der Teilnehmer, sonst die Einstiegsklasse der Strecke
	var cls: String = classes()[0]
	for st in setups:
		if CarSetup.ORDER.find(st.setup.car_class) > CarSetup.ORDER.find(cls): cls = st.setup.car_class
	while setups.size() < 4:
		var ai := PartsDB.stock_setup(names[(setups.size() + race_no) % names.size()], Art.LIVERY[(setups.size() * 3 + race_no) % Art.LIVERY.size()])
		ai.car_class = cls
		var lvl := clampi(difficulty + mini(kind, 1) + int(race_no / 6) + rng.randi_range(-1, 0), 0, 2)
		for s in 4:
			var opts: Array = PartsDB.for_slot(s)
			var t := clampi(rng.randi_range(lvl - 1, lvl), 0, opts.size() - 1)
			ai.install(opts[t])
		setups.append({"setup": ai, "ws": null})
	for i in setups.size():
		var r := RaceRunner.new()
		r.track = self; r.setup = setups[i].setup; r.ws = setups[i].ws
		r.lane = [-1.1, 1.1][i % 2] * width / 5.2; r.s = -(3.2 if cls == "kart" else 5.5) * (i / 2) - 1.5 * (i % 2) - 1.0
		r.ai_noise = rng.randf_range(0.93, 1.0) if r.ws == null else 1.0
		add_child(r); runners.append(r)
		if r.ws: r.ws.racing()
	waiting.clear()
	race_started.emit(self)
	status_changed.emit()

func lap_done(r: RaceRunner, t: float) -> void:
	if t < record:
		var first := record == INF
		record = t; record_holder = r.setup.car_name
		if r.ws != null and not first:
			EconomyManager.notify.emit("Streckenrekord %s: %s" % [title, fmt_time(t)], "record")
			EconomyManager.add_fame(2)
			WorldFx.popup(get_parent(), r.global_position + Vector3(0, 4, 0), "REKORD!", Color(1, 0.8, 0.2))
		lap_record.emit(self, r, t)

func _finish() -> void:
	runners.sort_custom(func(a, b):
		if a.finished != b.finished: return a.finished
		if a.finished: return a.total < b.total
		return a.s > b.s)
	var res := []
	var prize := [1.0, 0.6, 0.35, 0.15]
	var pot := 0
	for i in runners.size():
		var r: RaceRunner = runners[i]
		var money := int(prize_for(r.setup.car_class) * prize[mini(i, 3)]) if r.ws else 0
		var fame: int = fame_for(r.setup.car_class)[mini(i, 3)] if r.ws else 0
		res.append({"pos": i + 1, "name": r.setup.car_name, "time": r.total, "best": r.best, "player": r.ws != null, "money": money})
		if r.ws:
			pot += money
			EconomyManager.earn(money); EconomyManager.add_fame(fame)
			r.setup.add_wear(laps)
			WorldFx.popup(get_parent(), global_position + pts[0] + Vector3(0, 5 + i, 0), "P%d  +$%d" % [i + 1, money], Color(1, 0.85, 0.25))
			r.ws.return_home()
		r.leave()
	if not fans.is_empty():
		var tickets := fans.size() * ticket_price()
		EconomyManager.earn(tickets)
		WorldFx.popup(get_parent(), global_position + Vector3(0, 10, 0), "Tickets %d × $%d" % [fans.size(), ticket_price()], Color(0.5, 0.85, 1.0))
		_send_fans_home()
	runners.clear()
	last_results = res
	state = "waiting"; _t = INTERVAL
	race_finished.emit(self, res)
	status_changed.emit()

func _send_fans_home() -> void:
	var list := fans.duplicate(); fans.clear()
	var tw := create_tween()
	for h in list:
		tw.tween_interval(1.4)
		tw.tween_callback(func(): RoadAgent.spawn(get_parent(), entrance_cell(), h, Art.vehicle_model("car", randi()), {}, 10.0))

static func fmt_time(t: float) -> String:
	return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]
