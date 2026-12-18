class_name WorldDeco
extends Node3D
## 0.12 Welt-Oberfläche: Gelände mit Bergkranz, See mit Wasser-Shader, Bodenbewuchs in Chunks,
## Felder mit Zäunen, Ringbahn mit fahrenden Zügen, Windpark, Solarpark, Wolken mit Schatten.
const FLAT_R := 1140.0 # bis hier flach (Spielfläche)
const PLAY_R := 1040.0 # Straßen/Gebäude nur innerhalb
const RAIL_R := 1108.0
const CHUNK := 160.0
var main: Node3D
var areas: Array = [] # [{c: Vector2, h: Vector2, r: float}] – Felder usw. (kein Bewuchs)
var _blades: Array[Node3D] = []
var _trains: Array = []
var _clouds: Array[Node3D] = []
var _noise_tex: NoiseTexture2D
static var _n1: FastNoiseLite
static var _n2: FastNoiseLite
static var _n3: FastNoiseLite

static func _init_noise() -> void:
	if _n1: return
	_n1 = FastNoiseLite.new(); _n1.seed = 21; _n1.frequency = 0.0011
	_n2 = FastNoiseLite.new(); _n2.seed = 22; _n2.frequency = 0.0023; _n2.fractal_octaves = 4
	_n3 = FastNoiseLite.new(); _n3.seed = 23; _n3.frequency = 0.009

## Geländehöhe (ohne See-Mulde). Innerhalb FLAT_R exakt 0.
static func height(x: float, z: float) -> float:
	_init_noise()
	var r := sqrt(x * x + z * z)
	if r < FLAT_R: return 0.0
	var r0 := FLAT_R + (_n1.get_noise_2d(x, z) * 0.5 + 0.5) * 110.0
	var t := clampf((r - r0) / 430.0, 0.0, 1.0)
	if t <= 0.0: return 0.0
	var ridge := 1.0 - absf(_n2.get_noise_2d(x, z))
	var s := t * t * (3.0 - 2.0 * t)
	return s * (120.0 + 260.0 * ridge * ridge) + t * _n3.get_noise_2d(x, z) * 14.0

func _lake_k(x: float, z: float) -> float:
	var L: Dictionary = main.LAKE
	return Vector2((x - L.c.x) / L.r.x, (z - L.c.z) / L.r.y).length()

func _ready() -> void:
	_noise_tex = NoiseTexture2D.new(); _noise_tex.seamless = true; _noise_tex.width = 512; _noise_tex.height = 512
	_noise_tex.generate_mipmaps = true
	var fn := FastNoiseLite.new(); fn.frequency = 0.012; fn.fractal_octaves = 4; _noise_tex.noise = fn

# --- statische Welt (vor den Spielobjekten) -------------------------------------------
func build_static() -> void:
	_terrain()
	_water()
	_mountain_forest()
	_railway()
	_windfarm()
	_clouds_make()

func _terrain() -> void:
	var xs := PackedFloat32Array()
	var x := -2800.0
	while x < -1200.0: xs.append(x); x += 40.0
	x = -1200.0
	while x < 1200.0: xs.append(x); x += 10.0
	x = 1200.0
	while x <= 2800.0: xs.append(x); x += 40.0
	var n := xs.size()
	var nz := FastNoiseLite.new(); nz.seed = 7; nz.frequency = 0.004
	var n2 := FastNoiseLite.new(); n2.seed = 11; n2.frequency = 0.02
	var hs := PackedFloat32Array(); hs.resize(n * n)
	for j in n:
		for i in n:
			var h := height(xs[i], xs[j])
			var lk := _lake_k(xs[i], xs[j])
			if lk < 0.97: h -= 0.5 + 3.0 * clampf((0.97 - lk) * 3.0, 0.0, 1.0)
			hs[j * n + i] = h
	var vs := PackedVector3Array(); vs.resize(n * n)
	var ns := PackedVector3Array(); ns.resize(n * n)
	var cs := PackedColorArray(); cs.resize(n * n)
	var P: Dictionary = Art.PAL
	var forest := Color(0.24, 0.42, 0.22); var rock := Color(0.52, 0.5, 0.48); var rock2 := Color(0.42, 0.4, 0.4); var snow := Color(0.95, 0.96, 0.98)
	for j in n:
		for i in n:
			var k := j * n + i
			var h := hs[k]
			var il := maxi(i - 1, 0); var ir := mini(i + 1, n - 1); var jd := maxi(j - 1, 0); var ju := mini(j + 1, n - 1)
			var nrm := Vector3((hs[j * n + il] - hs[j * n + ir]) / (xs[ir] - xs[il]), 1.0, (hs[jd * n + i] - hs[ju * n + i]) / (xs[ju] - xs[jd])).normalized()
			vs[k] = Vector3(xs[i], h, xs[j]); ns[k] = nrm
			var a := nz.get_noise_2d(xs[i], xs[j]) * 0.5 + 0.5; var b := n2.get_noise_2d(xs[i], xs[j]) * 0.5 + 0.5
			var c: Color = P.grass.lerp(P.grass2, a).lerp(P.meadow, clampf((b - 0.6) * 2.5, 0, 0.6))
			var lk := _lake_k(xs[i], xs[j])
			if lk < 1.12: c = c.lerp(P.sand, clampf((1.12 - lk) * 6.0, 0, 1))
			if lk < 0.9: c = c.lerp(Color(0.45, 0.42, 0.3), clampf((0.9 - lk) * 4.0, 0, 1))
			if h > 2.0:
				c = c.lerp(forest, clampf(h / 40.0, 0, 0.8))
				var steep := 1.0 - nrm.y
				c = c.lerp(rock.lerp(rock2, b), clampf((h - 55.0) / 45.0 + steep * 2.6 - 0.35, 0, 1))
				c = c.lerp(snow, clampf((h - 250.0) / 40.0 + (a - 0.5) * 0.8, 0, 1) * clampf(nrm.y * 1.6 - 0.4, 0, 1))
			cs[k] = c
	var idx := PackedInt32Array()
	for j in n - 1:
		for i in n - 1:
			var k := j * n + i
			idx.append_array([k, k + 1, k + n, k + 1, k + n + 1, k + n])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs; arr[Mesh.ARRAY_NORMAL] = ns; arr[Mesh.ARRAY_COLOR] = cs; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/ground.gdshader"); sm.set_shader_parameter("noise_tex", _noise_tex)
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = sm; mi.name = "Terrain"
	add_child(mi)

func _water() -> void:
	var L: Dictionary = main.LAKE
	var vs := PackedVector3Array(); var idx := PackedInt32Array()
	var A := 64; var R := 14
	A = 96
	vs.append(Vector3(L.c.x, 0.07, L.c.z))
	for r in range(1, R + 1):
		var f := float(r) / R * 1.0
		for a in A:
			var t := TAU * a / A
			vs.append(Vector3(L.c.x + cos(t) * L.r.x * f, 0.07, L.c.z + sin(t) * L.r.y * f))
	for a in A:
		idx.append_array([0, 1 + (a + 1) % A, 1 + a])
	for r in range(1, R):
		var o := 1 + (r - 1) * A; var o2 := o + A
		for a in A:
			var a1 := (a + 1) % A
			idx.append_array([o + a, o + a1, o2 + a, o + a1, o2 + a1, o2 + a])
	var ns := PackedVector3Array(); ns.resize(vs.size()); ns.fill(Vector3.UP)
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs; arr[Mesh.ARRAY_NORMAL] = ns; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/water.gdshader")
	sm.set_shader_parameter("center", Vector2(L.c.x, L.c.z)); sm.set_shader_parameter("radii", L.r)
	sm.set_shader_parameter("noise_tex", _noise_tex)
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = sm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# Steg, Kanu, Seerosen, Schilf
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var ang := 2.6
	var shore := Vector3(L.c.x + cos(ang) * L.r.x * 1.0, 0, L.c.z + sin(ang) * L.r.y * 1.0)
	var lc: Vector3 = L.c
	var inward: Vector3 = (lc - shore).normalized(); inward.y = 0
	for i in 5:
		var d := Art.kmodel("nature-kit/bridge_wood", 4.2, atan2(inward.x, inward.z))
		d.position = shore + inward * (i * 4.1 - 2.0) + Vector3(0, 0.25, 0); add_child(d)
	var cn := Art.kmodel("nature-kit/canoe", 5.0, atan2(inward.x, inward.z) + 1.3)
	cn.position = shore + inward * 12.0 + inward.cross(Vector3.UP) * 3.5 + Vector3(0, -0.1, 0); add_child(cn)
	var lil: Array = []
	var reed: Array = []
	for i in 160:
		var t := rng.randf() * TAU
		var f := rng.randf_range(0.6, 0.86)
		var p := Vector3(L.c.x + cos(t) * L.r.x * f, 0.1, L.c.z + sin(t) * L.r.y * f)
		if p.distance_to(shore) < 14.0: continue
		lil.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(5, 9)), p))
	for i in 260:
		var t := rng.randf() * TAU
		var f := rng.randf_range(0.97, 1.08)
		var p := Vector3(L.c.x + cos(t) * L.r.x * f, -0.1, L.c.z + sin(t) * L.r.y * f)
		if p.distance_to(shore) < 9.0: continue
		reed.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(3.5, 6)), p))
	_mm("nature-kit/lily_large", lil, false)
	_mm("nature-kit/plant_flatTall", reed, false)

func _mm(path: String, xf: Array, shadow := true, vis := 0.0, reg := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Art.kmerged(path)
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		if reg: main.reg_deco(mm, i, (xf[i] as Transform3D).origin)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis > 0.0: mi.visibility_range_end = vis; mi.visibility_range_end_margin = 30.0
	add_child(mi)
	return mi

func _mountain_forest() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	var dn := FastNoiseLite.new(); dn.seed = 4; dn.frequency = 0.004
	const PINES := ["tree_pineTallA", "tree_pineRoundC", "tree_pineDefaultA", "tree_cone_dark", "tree_pineTallC"]
	var per := [[], [], [], [], []]
	var rocks := [[], [], []]
	for i in 60000:
		if per[0].size() + per[1].size() + per[2].size() + per[3].size() + per[4].size() > 16000: break
		var a := rng.randf() * TAU; var r := rng.randf_range(1125.0, 2000.0)
		var x := cos(a) * r; var z := sin(a) * r
		var h := height(x, z)
		if h > 150.0 + dn.get_noise_2d(z, x) * 40.0: continue
		var dens := dn.get_noise_2d(x, z) * 0.5 + 0.5
		if h < 1.0 and dens < 0.45: continue
		if rng.randf() > dens * 1.6: continue
		var slope := (height(x + 3, z) - h) / 3.0
		if absf(slope) > 0.9: continue
		var v := rng.randi() % 5
		per[v].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(8.0, 15.0)), Vector3(x, h - 0.4, z)))
	for i in 900:
		var a := rng.randf() * TAU; var r := rng.randf_range(1200.0, 2400.0)
		var x := cos(a) * r; var z := sin(a) * r
		var h := height(x, z)
		if h < 30.0: continue
		rocks[i % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(14.0, 38.0)), Vector3(x, h - 3.0, z)))
	for v in PINES.size(): _mm("nature-kit/" + PINES[v], per[v])
	for v in 3: _mm("nature-kit/" + ["rock_largeA", "rock_largeC", "rock_tallB"][v], rocks[v])

# --- Ringbahn ---------------------------------------------------------------------------
func _railway() -> void:
	var pts := PackedVector3Array()
	var N := 2400
	for i in N:
		var t := TAU * i / N
		pts.append(Vector3(cos(t) * RAIL_R, 0, sin(t) * RAIL_R))
	var k := Kit.new()
	k.ribbon(pts, -9.5, 9.5, 0.06, Color(0.52, 0.47, 0.42), Color(0, 0, 0, 0), 0.0, true)
	for off in [-4.0, 4.0]:
		k.ribbon(pts, off - 2.4, off + 2.4, 0.22, Color(0.46, 0.44, 0.42), Color(0, 0, 0, 0), 0.0, true)
	for off in [-4.0, 4.0]:
		for s in [-1.25, 1.25]:
			k.ribbon(pts, off + s - 0.09, off + s + 0.09, 0.56, Color(0.68, 0.66, 0.64), Color(0, 0, 0, 0), 0.0, true)
	Art.mesh_node(self, k.commit())
	var sl: Array = []
	var bm := BoxMesh.new(); bm.size = Vector3(3.4, 0.22, 0.5)
	for off in [-4.0, 4.0]:
		var r: float = RAIL_R + off
		var cnt := int(TAU * r / 1.15)
		for i in cnt:
			var t := TAU * i / cnt
			sl.append(Transform3D(Basis(Vector3.UP, -t), Vector3(cos(t) * r, 0.33, sin(t) * r)))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = bm; mm.instance_count = sl.size()
	for i in sl.size(): mm.set_instance_transform(i, sl[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = Art.mat(Color(0.36, 0.27, 0.2))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	_train(["train-diesel-a", "train-carriage-container-red", "train-carriage-container-blue", "train-carriage-tank", "train-carriage-lumber",
		"train-carriage-coal", "train-carriage-container-green", "train-carriage-box", "train-carriage-tank-large", "train-diesel-c"], RAIL_R - 4.0, 13.0, 0.3)
	_train(["train-electric-city-a", "train-electric-city-b", "train-electric-city-b", "train-electric-city-c"], RAIL_R + 4.0, -21.0, 3.4)

func _train(parts: Array, r: float, speed: float, ang: float) -> void:
	var cars: Array = []
	var offs: Array = []
	var acc := 0.0
	const S := 3.3
	for i in parts.size():
		var path: String = "train-kit/" + parts[i]
		var ln := Art.kbounds(path).size.z * S
		var yaw := PI if speed > 0 else 0.0
		if i == parts.size() - 1 and parts[i].begins_with("train-diesel"): yaw += PI
		var car := Art.kmodel(path, maxf(Art.kbounds(path).size.x, Art.kbounds(path).size.z) * S, yaw)
		add_child(car)
		acc += ln / 2
		offs.append(acc)
		acc += ln / 2 + 0.5
		cars.append(car)
	_trains.append({"cars": cars, "offs": offs, "r": r, "v": speed, "a": ang})

func _move_trains(dt: float) -> void:
	for t in _trains:
		t.a = wrapf(t.a + t.v / t.r * dt, 0.0, TAU)
		var sg := signf(t.v)
		for i in t.cars.size():
			var a: float = t.a - sg * t.offs[i] / t.r
			var p := Vector3(cos(a) * t.r, 0.56, sin(a) * t.r)
			var tg := Vector3(-sin(a), 0, cos(a)) * sg
			(t.cars[i] as Node3D).transform = Transform3D(Basis.looking_at(tg), p)

# --- Windpark auf den Hügeln ------------------------------------------------------------
func _windfarm() -> void:
	for i in 9:
		var a := 2.15 + i * 0.075
		var r := 1290.0 + (i % 2) * 70.0
		var x := cos(a) * r; var z := sin(a) * r
		var wm := Art.kmodel("city-kit-industrial/windmill", 1.13 * 21.0, 0.0)
		wm.position = Vector3(x, height(x, z) - 0.5, z)
		wm.rotation.y = -a + PI # Rotor Richtung Zentrum
		add_child(wm)
		var bl := wm.find_child("blades", true, false)
		if bl: _blades.append(bl); (bl as Node3D).rotate_x(i * 0.7)

# --- Wolken -----------------------------------------------------------------------------
func _clouds_make() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 12
	var cm := StandardMaterial3D.new(); cm.albedo_color = Color(1, 1, 1); cm.roughness = 1.0
	cm.emission_enabled = true; cm.emission = Color(0.55, 0.58, 0.62)
	var sp := SphereMesh.new(); sp.radial_segments = 16; sp.rings = 8
	for i in 22:
		var c := Node3D.new()
		for j in rng.randi_range(4, 7):
			var mi := MeshInstance3D.new(); mi.mesh = sp; mi.material_override = cm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var s := rng.randf_range(40.0, 75.0)
			mi.scale = Vector3(s * 1.4, s * 0.45, s)
			mi.position = Vector3(rng.randf_range(-60, 60), rng.randf_range(-6, 8), rng.randf_range(-30, 30))
			c.add_child(mi)
		c.position = Vector3(rng.randf_range(-2200, 2200), rng.randf_range(620, 720), rng.randf_range(-2200, 2200))
		add_child(c); _clouds.append(c)

func _process(dt: float) -> void:
	for b in _blades: b.rotate_x(dt * 1.6)
	_move_trains(dt)
	for c in _clouds:
		c.position.x += dt * 5.0
		if c.position.x > 2300.0: c.position.x = -2300.0

# --- dynamische Deko (nach dem Aufbau der Welt) ------------------------------------------
func populate() -> void:
	_fields()
	_solar()
	_cover()

func free_at(p: Vector3, margin := 0.0) -> bool:
	for a in areas:
		var l: Vector2 = (Vector2(p.x, p.z) - a.c).rotated(-a.r)
		if absf(l.x) < a.h.x + margin and absf(l.y) < a.h.y + margin: return false
	return true

func _site_ok(c: Vector3, rot: float, hs: Vector2) -> bool:
	if c.length() > PLAY_R - 60.0: return false
	if _lake_k(c.x, c.z) < 1.6: return false
	if not free_at(c, maxf(hs.x, hs.y) + 10.0): return false
	var b := Basis(Vector3.UP, rot)
	var x := -hs.x
	while x <= hs.x:
		var z := -hs.y
		while z <= hs.y:
			var p := c + b * Vector3(x, 0, z)
			if Roads.blocker_at(p, 6.0) != "" or main._near_road(p, 9.0): return false
			z += 8.0
		x += 8.0
	return true

func _fields() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 31
	const CROPS := [["crops_wheatStageB", 4.2, 2.3], ["crops_cornStageD", 3.0, 2.6], ["crops_leafsStageB", 3.6, 2.2], ["crops_wheatStageA", 4.0, 2.2], ["crop_pumpkin", 3.2, 3.0]]
	var per := [[], [], [], [], []]
	var fences: Array = []
	var k := Kit.new()
	for c in main.CITIES:
		var made := 0
		for tries in 40:
			if made >= 3: break
			var a := rng.randf() * TAU
			var d: float = rng.randf_range(190.0, 290.0) * c.s
			var cen: Vector3 = c.c + Vector3(cos(a) * d, 0, sin(a) * d)
			var hs := Vector2(rng.randf_range(26, 40), rng.randf_range(18, 26))
			var rot := rng.randf() * PI
			if not _site_ok(cen, rot, hs): continue
			made += 1
			areas.append({"c": Vector2(cen.x, cen.z), "h": hs + Vector2(2, 2), "r": rot})
			var b := Basis(Vector3.UP, rot)
			var cv := rng.randi() % CROPS.size()
			var sp: float = CROPS[cv][2]
			# Ackerboden mit Furchen
			var dirt := Color(0.48, 0.34, 0.22); var dirt2 := Color(0.4, 0.28, 0.18)
			var z := -hs.y
			var row := 0
			while z < hs.y:
				var z1 := minf(z + sp * 0.5, hs.y)
				var col := dirt if row % 2 == 0 else dirt2
				k.quad_up(cen + b * Vector3(-hs.x, 0.04, z), cen + b * Vector3(hs.x, 0.04, z), cen + b * Vector3(hs.x, 0.04, z1), cen + b * Vector3(-hs.x, 0.04, z1), col)
				z = z1; row += 1
			z = -hs.y + sp * 0.5
			while z < hs.y - 1.0:
				var x := -hs.x + 1.5
				while x < hs.x - 1.0:
					var p := cen + b * Vector3(x + rng.randf_range(-0.3, 0.3), 0.04, z)
					per[cv].append(Transform3D(b.rotated(Vector3.UP, rng.randf_range(-0.2, 0.2) + (rng.randi() % 2) * PI).scaled(Vector3.ONE * CROPS[cv][1] * rng.randf_range(0.85, 1.1)), p))
					x += sp * 0.95
				z += sp
			# Zaun rundum (Lücke als Tor)
			var fl := 3.0
			for side in 4:
				var ax := (side % 2) == 0
				var L: float = hs.x if ax else hs.y
				var W: float = hs.y if ax else hs.x
				var sgn := 1.0 if side < 2 else -1.0
				var t := -L + fl / 2
				while t < L:
					if side == 0 and absf(t) < 4.0: t += fl; continue
					var lp := Vector3(t, 0, sgn * (W + 1.0)) if ax else Vector3(sgn * (W + 1.0), 0, t)
					var yaw := rot + (0.0 if ax else PI / 2)
					fences.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * fl), cen + b * lp))
					t += fl
	Art.mesh_node(self, k.commit())
	for v in CROPS.size():
		if per[v].size() > 0: _mm("nature-kit/" + CROPS[v][0], per[v], true, 0.0, true)
	if fences.size() > 0: _mm("nature-kit/fence_simple", fences, true, 0.0, true)

func _solar() -> void:
	var cen := Vector3(800, 0, 480); var rot := 0.55
	var hs := Vector2(62, 34)
	if not _site_ok(cen, rot, hs):
		cen = Vector3(-820, 0, 420)
		if not _site_ok(cen, rot, hs): return
	areas.append({"c": Vector2(cen.x, cen.z), "h": hs, "r": rot})
	Roads.blockers.append({"c": Vector2(cen.x, cen.z), "h": hs, "r": -rot, "id": "solar"})
	var b := Basis(Vector3.UP, rot)
	var xf: Array = []
	for i in 10:
		for j in 6:
			xf.append(Transform3D(b.scaled(Vector3.ONE * 7.0), cen + b * Vector3(-54 + i * 12.0, 0.05, -27 + j * 10.8)))
	_mm("city-kit-industrial/solar-panel-landscape-group", xf)
	var fx: Array = []
	var k := Kit.new()
	k.quad_up(cen + b * Vector3(-hs.x, 0.03, -hs.y), cen + b * Vector3(hs.x, 0.03, -hs.y), cen + b * Vector3(hs.x, 0.03, hs.y), cen + b * Vector3(-hs.x, 0.03, hs.y), Color(0.5, 0.6, 0.38))
	Art.mesh_node(self, k.commit())
	for side in 4:
		var ax := (side % 2) == 0
		var L: float = hs.x if ax else hs.y
		var W: float = hs.y if ax else hs.x
		var sgn := 1.0 if side < 2 else -1.0
		var t := -L + 1.5
		while t < L:
			var lp := Vector3(t, 0, sgn * W) if ax else Vector3(sgn * W, 0, t)
			fx.append(Transform3D(Basis(Vector3.UP, rot + (0.0 if ax else PI / 2)).scaled(Vector3.ONE * 3.0), cen + b * lp))
			t += 3.0
	_mm("nature-kit/fence_planks", fx)

## Bodenbewuchs in Chunks mit Sichtweite: Gras, Blumen, Steine, Pilze, Büsche.
func _cover() -> void:
	const TYPES := [["grass_large", 520, 4.0, 7.0, 0], ["grass_leafsLarge", 120, 3.5, 6.0, 0], ["flower_redA", 0, 3.5, 5.5, 1], ["flower_yellowA", 0, 3.5, 5.5, 1],
		["flower_purpleB", 0, 3.5, 5.5, 1], ["stone_smallC", 14, 3.0, 6.0, 0], ["mushroom_redGroup", 5, 3.0, 4.5, 2], ["plant_bushSmall", 18, 3.0, 5.0, 0]]
	var fn := FastNoiseLite.new(); fn.seed = 9; fn.frequency = 0.012
	var meshes: Array[ArrayMesh] = []
	for t in TYPES: meshes.append(Art.kmerged("nature-kit/" + t[0]))
	var nC := int(ceil(PLAY_R / CHUNK)) + 1
	for cx in range(-nC, nC):
		for cz in range(-nC, nC):
			var c0 := Vector2(cx * CHUNK, cz * CHUNK)
			var mid := c0 + Vector2(CHUNK / 2, CHUNK / 2)
			if mid.length() > PLAY_R + 60.0: continue
			var near_bl: Array = []
			for bl in Roads.blockers:
				if (bl.c as Vector2).distance_to(mid) < CHUNK * 0.75 + (bl.h as Vector2).length() + 5.0: near_bl.append(bl)
			var rng := RandomNumberGenerator.new(); rng.seed = hash(Vector2i(cx, cz))
			for ti in TYPES.size():
				var T: Array = TYPES[ti]
				var cnt: int = T[1]
				if T[4] == 1: cnt = 200
				var xf: Array = []
				for i in cnt:
					var p := Vector3(c0.x + rng.randf() * CHUNK, 0.0, c0.y + rng.randf() * CHUNK)
					var nv := fn.get_noise_2d(p.x, p.z)
					if T[4] == 1 and nv < 0.25 + (ti - 2) * 0.05: continue
					if T[4] == 2 and nv > -0.3: continue
					if p.length() > PLAY_R + 50.0: continue
					if _lake_k(p.x, p.z) < 1.12: continue
					if not free_at(p): continue
					var bad := false
					for bl in near_bl:
						var l: Vector2 = (Vector2(p.x, p.z) - bl.c).rotated(-bl.r)
						if absf(l.x) < bl.h.x + 2.0 and absf(l.y) < bl.h.y + 2.0: bad = true; break
					if bad: continue
					xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(T[2], T[3])), p))
				if xf.is_empty(): continue
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = meshes[ti]; mm.instance_count = xf.size()
				for i in xf.size():
					mm.set_instance_transform(i, xf[i]); main.reg_deco(mm, i, (xf[i] as Transform3D).origin)
				var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if ti < 5 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				mi.visibility_range_end = 420.0 if ti >= 5 else 330.0
				mi.visibility_range_end_margin = 40.0
				add_child(mi)
