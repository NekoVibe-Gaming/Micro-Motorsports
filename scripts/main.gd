extends Node3D
## 0.11 Open World: Städte mit vorgebauten Straßen + Kundenwerkstätten, fremde Strecken (Kart → Prototyp),
## Startgebäude (Zentrale, Werkstatt, Teilelieferant), Wälder, See. Spielstand über SaveSystem.
const CITIES := [
	{"name": "Hügelstadt", "c": Vector3(10, 0, 190), "s": 1.0, "rot": 0.15},
	{"name": "Seedorf", "c": Vector3(-430, 0, -110), "s": 0.75, "rot": -0.5},
	{"name": "Bergheim", "c": Vector3(400, 0, -280), "s": 0.85, "rot": 0.9},
	{"name": "Hafenstadt", "c": Vector3(120, 0, 640), "s": 1.2, "rot": -0.25}]
const START := [
	["hq", "Teamzentrale", Vector3(-30, 0, -10), 0.0, {}],
	["workshop", "Werkstatt Nord", Vector3(40, 0, -25), 0.0, {}],
	["supplier", "Teile Müller", Vector3(-150, 0, 40), 0.6, {}],
	["track", "Kartbahn Hügeltal", Vector3(230, 0, 70), -0.4, {"cls": "kart", "lvl": 45.0}],
	["track", "Club-Ring Seedorf", Vector3(-420, 0, 240), 0.3, {"cls": "formula", "lvl": 52.0}],
	["track", "GP Park Bergheim", Vector3(620, 0, 20), 1.2, {"cls": "gt", "lvl": 58.0}],
	["track", "Prototypen-Ring", Vector3(-250, 0, -520), 0.0, {"cls": "proto", "lvl": 63.0}]]
const LAKE := {"c": Vector3(300, 0, 330), "r": Vector2(95, 62)}
var houses: Array = [] # [x, z, rot, seed]
var _trees := {} # Bucket -> [[mm, idx, pos]]
var _tree_mm: Array[MultiMesh] = []
@onready var tool: Node3D = $BuildTool
@onready var hud: CanvasLayer = $HUD
@onready var rig: Node3D = $CameraRig

func _ready() -> void:
	Traffic.root = self
	_environment()
	_ground()
	var data: Dictionary = SaveSystem.pending
	SaveSystem.pending = {}
	if data.is_empty(): _new_world()
	else: _load_world(data)
	_trees_plant()
	_clear_trees()
	Roads.changed.connect(_clear_trees)
	tool.main = self
	hud.setup(self)

func _new_world() -> void:
	Roads.reset(); Company.reset(); Traffic.reset(); GameClock.reset(); Economy.reset()
	Economy.money = 30000
	Roads.blockers.append({"c": Vector2(LAKE.c.x, LAKE.c.z), "h": LAKE.r * 0.85, "r": 0.0, "id": "lake"})
	for b in START: _spawn(b[0], b[1], b[2], b[3], b[4])
	for c in CITIES: _city(c)
	var ws: String = Company.of_kind("workshop")[0]
	Company.cars["c1"] = {"id": "c1", "cls": "kart", "name": "Kart #1", "c1": Art.LIVERY[0].to_html(), "c2": Color.WHITE.to_html(), "loc": ws,
		"status": "garage", "parts": {}, "races": 0, "wins": 0}
	var d := Company.new_driver(52.0); d.name = "Lena Berger"; d.salary = 90
	Company.drivers[d.id] = d
	Company.refresh_candidates()
	for c in Company.of_kind("customer"): Company._new_order(c)
	Company.changed.emit()

func _load_world(data: Dictionary) -> void:
	Roads.reset(); Traffic.reset()
	Roads.restore(data.roads)
	Company.restore(data.company)
	Roads.blockers.append({"c": Vector2(LAKE.c.x, LAKE.c.z), "h": LAKE.r * 0.85, "r": 0.0, "id": "lake"})
	houses = data.get("houses", [])
	for h in houses: _house(Vector3(h[0], 0, h[1]), h[2], int(h[3]))
	Company.city_nodes = {}
	for k in data.get("city_nodes", {}): Company.city_nodes[k] = data.city_nodes[k].map(func(x): return int(x))
	for id in Company.bs.keys():
		var b: Dictionary = Company.bs[id]
		_spawn(b.kind, b.name, Vector3(b.x, 0, b.z), b.rot, {"cls": b.get("cls", "kart"), "lvl": b.get("lvl", 45.0)}, id, int(b.node))
	Company.changed.emit()

func _spawn(kind: String, n: String, pos: Vector3, rot: float, extra := {}, id := "", node := -1) -> Node3D:
	var b := preload("res://scripts/building.gd").new()
	b.id = id if id != "" else Company.uid("b"); b.kind = kind; b.bname = n; b.position = pos; b.rot = rot; b.node = node
	b.cls = extra.get("cls", "kart"); b.lvl = extra.get("lvl", 45.0)
	add_child(b)
	return b

## Freie Fläche für ein Gebäude? "" = ok, sonst Grund.
func can_place(kind: String, pos: Vector3, rot: float) -> String:
	var sz: Vector2 = Company.DEFS[kind].size
	if kind in ["kart_own", "circuit"]: sz = Vector2(150, 100) if kind == "circuit" else Vector2(120, 84)
	var bas := Basis(Vector3.UP, rot)
	var x := -sz.x / 2
	while x <= sz.x / 2:
		var z := -sz.y / 2
		while z <= sz.y / 2 + 10:
			if Roads.blocker_at(pos + bas * Vector3(x, 0, z), 1.0) != "": return "Gebäude im Weg"
			z += 4.0
		x += 4.0
	var inv := bas.inverse()
	for e in Roads.edges:
		for p in Roads.edges[e].pts:
			var l: Vector3 = inv * (p - pos)
			if absf(l.x) < sz.x / 2 + 5 and l.z > -sz.y / 2 - 5 and l.z < sz.y / 2 + 4: return "Straße im Weg"
	if pos.length() > 1100: return "Außerhalb der Karte"
	return ""

func place_building(kind: String, pos: Vector3, rot: float) -> Node3D:
	var def: Dictionary = Company.DEFS[kind]
	if not Economy.can_pay(def.cost) or can_place(kind, pos, rot) != "": return null
	Economy.add(-def.cost)
	var n: String = def.name
	var cnt := Company.of_kind(kind).size()
	if cnt > 0: n += " %d" % (cnt + 1)
	var b := _spawn(kind, n, pos, rot, {"cls": def.get("track", "kart"), "lvl": 50.0})
	Company.notify.emit("%s gebaut – mit Straße anschließen!" % n, "ok")
	Company.changed.emit()
	_clear_trees()
	return b

# --- Städte ------------------------------------------------------------------
func _city(c: Dictionary) -> void:
	var C: Vector3 = c.c; var s: float = c.s; var B := Basis(Vector3.UP, c.rot)
	var P := func(x: float, z: float) -> Vector3: return C + B * Vector3(x * s, 0, z * s)
	Roads.free_build = true
	_rb(P.call(-120, 0), P.call(120, 0), P.call(0, 22))
	_rb(P.call(-48, -75), P.call(-48, 80), null)
	_rb(P.call(52, -70), P.call(52, 72), P.call(70, 0))
	_rb(P.call(-48, 80), P.call(52, 72), P.call(0, 100))
	# Kundenwerkstatt an der Hauptstraße
	var t := Roads.find_edge(P.call(-85, 5), 30.0)
	if not t.is_empty():
		var e: Dictionary = Roads.edges[t.e]
		var tg: Vector3 = (Roads.bez(Roads.nodes[e.a].p, e.c1, e.c2, Roads.nodes[e.b].p, minf(t.t + 0.02, 1.0)) - t.p).normalized()
		var n := tg.cross(Vector3.UP) * -1.0
		var sz: Vector2 = Company.DEFS.customer.size
		var cen: Vector3 = t.p + n * (sz.y / 2 + 9 + 12)
		var rot := atan2(-n.x, -n.z)
		var b := _spawn("customer", "Kundenwerkstatt " + c.name, cen, rot)
		var sa := {"node": b.node, "p": Roads.nodes[b.node].p}
		var sb := Roads.resolve_spec(t.p)
		var cs := Roads.straight(sa.p, sb.p)
		Roads.build(sa, sb, cs[0], cs[1])
	Roads.free_build = false
	var ns := []
	for id in Roads.nodes:
		if Roads.nodes[id].anchor == "" and Roads.nodes[id].p.distance_to(C) < 160 * s: ns.append(id)
	Company.city_nodes[c.name] = ns
	# Häuser entlang der Straßen
	var rng := RandomNumberGenerator.new(); rng.seed = hash(c.name)
	for id in Roads.edges:
		var d: Dictionary = Roads.edges[id]
		if Roads.nodes[d.a].p.distance_to(C) > 170 * s: continue
		var pts: PackedVector3Array = d.pts
		var acc := 6.0
		for i in pts.size() - 1:
			acc += pts[i].distance_to(pts[i + 1])
			if acc < 13.0: continue
			acc = 0.0
			var tg := (pts[i + 1] - pts[i]).normalized(); var nr := tg.cross(Vector3.UP)
			for sd in [-1.0, 1.0]:
				var hp: Vector3 = pts[i] + nr * sd * 13.5
				if hp.distance_to(C) > 165 * s or rng.randf() < 0.12: continue
				if _near_end(hp, 30.0) or _near_junction(hp, 16.0) or Roads.blocker_at(hp, 6.0) != "" or _near_road(hp, 9.5): continue
				var dir: Vector3 = -nr * sd
				var rot := atan2(dir.x, dir.z)
				var sd2 := rng.randi()
				houses.append([hp.x, hp.z, rot, sd2])
				_house(hp, rot, sd2)

func _house(p: Vector3, rot: float, sd: int) -> void:
	var h := Art.kmodel("city-kit-suburban/building-type-" + Art.HOUSES[sd % Art.HOUSES.size()], 11.0)
	h.position = p; h.rotation.y = rot; add_child(h)
	Roads.blockers.append({"c": Vector2(p.x, p.z), "h": Vector2(5.5, 4.8), "r": -rot, "id": "house"})

func _rb(a: Vector3, b: Vector3, q) -> void:
	var sa := Roads.resolve_spec(a); var sb := Roads.resolve_spec(b, sa.get("node", -1))
	var cs: Array = Roads.curve(sa.p, q, sb.p) if q != null else Roads.straight(sa.p, sb.p)
	if Roads.build(sa, sb, cs[0], cs[1]).is_empty(): push_warning("Stadtstraße fehlgeschlagen: %s" % Roads.check(sa, sb, cs[0], cs[1]).why)

func _near_junction(p: Vector3, r: float) -> bool:
	for n in Roads.nodes:
		if Roads.degree(n) >= 2 and Roads.nodes[n].p.distance_to(p) < r: return true
	return false

func _near_end(p: Vector3, r: float) -> bool:
	for n in Roads.nodes:
		if Roads.degree(n) == 1 and Roads.nodes[n].anchor == "" and Roads.nodes[n].p.distance_to(p) < r: return true
	return false

func _near_road(p: Vector3, r: float) -> bool:
	for e in Roads.edges:
		for q in Roads.edges[e].pts:
			if q.distance_to(p) < r: return true
	return false

# --- Umgebung -----------------------------------------------------------------
func _environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new(); var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.36, 0.58, 0.88); sm.sky_horizon_color = Color(0.78, 0.86, 0.94)
	sm.ground_horizon_color = Color(0.7, 0.78, 0.82); sm.ground_bottom_color = Color(0.35, 0.45, 0.35); sm.sun_angle_max = 20
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.background_color = Color(0.56, 0.76, 0.96)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.75; env.ambient_light_sky_contribution = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.05; env.tonemap_white = 6.0
	env.ssao_enabled = true; env.ssao_radius = 2.5; env.ssao_intensity = 1.6
	env.glow_enabled = true; env.glow_intensity = 0.35; env.glow_bloom = 0.04
	env.fog_enabled = true; env.fog_light_color = Color(0.78, 0.86, 0.94); env.fog_density = 0.0006; env.fog_aerial_perspective = 0.4
	env.adjustment_enabled = true; env.adjustment_saturation = 1.12; env.adjustment_contrast = 1.04
	we.environment = env
	add_child(we)
	var sun: DirectionalLight3D = $Sun
	sun.rotation_degrees = Vector3(-52, -35, 0); sun.light_energy = 1.25; sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = Settings.shadows; sun.directional_shadow_max_distance = 420.0; sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	Weather.setup(sun, env, self)

func _ground() -> void:
	var k := Kit.new()
	var noise := FastNoiseLite.new(); noise.seed = 7; noise.frequency = 0.004
	var n2 := FastNoiseLite.new(); n2.seed = 11; n2.frequency = 0.02
	var S := 1400.0; var N := 112
	var cell := S * 2 / N
	var col := func(x: float, z: float) -> Color:
		var a := noise.get_noise_2d(x, z) * 0.5 + 0.5; var b := n2.get_noise_2d(x, z) * 0.5 + 0.5
		var c: Color = Art.PAL.grass.lerp(Art.PAL.grass2, a).lerp(Art.PAL.meadow, clampf((b - 0.6) * 2.5, 0, 0.6))
		var lk := Vector2((x - LAKE.c.x) / (LAKE.r.x + 16), (z - LAKE.c.z) / (LAKE.r.y + 16)).length()
		if lk < 1.0: c = c.lerp(Art.PAL.sand, clampf((1.0 - lk) * 4.0, 0, 1))
		return c
	for i in N:
		for j in N:
			var x0 := -S + i * cell; var z0 := -S + j * cell
			var p := [Vector3(x0, 0, z0), Vector3(x0 + cell, 0, z0), Vector3(x0 + cell, 0, z0 + cell), Vector3(x0, 0, z0 + cell)]
			var cc: Color = col.call(x0 + cell / 2, z0 + cell / 2)
			k.quad_up(p[0], p[1], p[2], p[3], cc)
	Art.mesh_node(self, k.commit())
	var w := Kit.new() # See
	for i in 40:
		var a0 := TAU * i / 40; var a1 := TAU * (i + 1) / 40
		w.tri_up(LAKE.c + Vector3(0, 0.15, 0), LAKE.c + Vector3(cos(a0) * LAKE.r.x, 0.15, sin(a0) * LAKE.r.y), LAKE.c + Vector3(cos(a1) * LAKE.r.x, 0.15, sin(a1) * LAKE.r.y), Art.PAL.water)
	var wm := StandardMaterial3D.new(); wm.vertex_color_use_as_albedo = true; wm.vertex_color_is_srgb = true; wm.roughness = 0.08; wm.metallic = 0.2
	Art.mesh_node(self, w.commit(), Vector3.ZERO, 0.0, wm)

func _trees_plant() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 99
	var noise := FastNoiseLite.new(); noise.seed = 3; noise.frequency = 0.006
	const TREES := ["tree_default", "tree_pineTallA", "tree_oak", "tree_detailed", "plant_bushLarge", "tree_fat", "tree_pineRoundC"]
	var per := [[], [], [], [], [], [], []]
	for i in 9000:
		var p := Vector3(rng.randf_range(-1300, 1300), 0, rng.randf_range(-1300, 1300))
		var n := noise.get_noise_2d(p.x, p.z)
		if n < 0.12 and rng.randf() > 0.04: continue
		if Roads.blocker_at(p, 8.0) != "": continue
		var city := false
		for c in CITIES: if p.distance_to(c.c) < 150 * c.s: city = true
		if city: continue
		var v: int = (1 if rng.randf() < 0.6 else 6) if n > 0.35 else [0, 2, 3, 4, 5][rng.randi() % 5]
		per[v].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(4.5, 7.5)), p))
	for v in TREES.size():
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Art.kmesh("nature-kit/" + TREES[v]); mm.instance_count = per[v].size()
		for i in per[v].size():
			mm.set_instance_transform(i, per[v][i])
			var b := Vector2i(floori(per[v][i].origin.x / 20.0), floori(per[v][i].origin.z / 20.0))
			if not _trees.has(b): _trees[b] = []
			_trees[b].append([mm, i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; add_child(mi)
		_tree_mm.append(mm)

## Bäume auf Straßen und Bauflächen ausblenden.
func _clear_trees() -> void:
	var hide := func(p: Vector3, r: float):
		var b := Vector2i(floori(p.x / 20.0), floori(p.z / 20.0))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for t in _trees.get(b + Vector2i(dx, dz), []):
					var mm: MultiMesh = t[0]
					var tf := mm.get_instance_transform(t[1])
					if tf.basis.get_scale().x > 0.01 and Vector2(tf.origin.x - p.x, tf.origin.z - p.z).length() < r:
						mm.set_instance_transform(t[1], Transform3D(Basis().scaled(Vector3.ONE * 0.001), tf.origin))
	for e in Roads.edges:
		for p in Roads.edges[e].pts: hide.call(p, 9.0)
	for n in Roads.nodes: hide.call(Roads.nodes[n].p, 10.0)
	for bl in Roads.blockers:
		if bl.id == "lake": continue
		var x: float = -bl.h.x
		while x <= bl.h.x:
			var z: float = -bl.h.y
			while z <= bl.h.y:
				hide.call(Vector3(bl.c.x, 0, bl.c.y) + Vector3(Vector2(x, z).rotated(-bl.r).x, 0, Vector2(x, z).rotated(-bl.r).y), 8.0)
				z += 10.0
			x += 10.0

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_F5: SaveSystem.save_game(self); Company.notify.emit("Gespeichert", "ok")
			KEY_F9:
				if SaveSystem.load_into_pending(): get_tree().reload_current_scene()
