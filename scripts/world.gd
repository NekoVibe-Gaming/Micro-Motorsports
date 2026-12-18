class_name World
extends Node3D
## Diorama-Welt: Grasplatte mit Erdkanten, Teich, Bäume/Büsche/Felsen (weichen Straßen), Golden-Hour-Licht.
const BORDER := 6.0

func build(sun: DirectionalLight3D, env_node: WorldEnvironment) -> void:
	_env(sun, env_node)
	_ground()
	_fields()
	_scatter()

func _env(sun: DirectionalLight3D, we: WorldEnvironment) -> void:
	sun.rotation_degrees = Vector3(-42, -38, 0)
	sun.light_color = Color(1.0, 0.89, 0.74); sun.light_energy = 1.35
	sun.shadow_enabled = true; sun.shadow_blur = 1.6; sun.directional_shadow_max_distance = 320.0
	sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.2
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.98, 0.86, 0.68)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.84, 0.9); env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.05; env.tonemap_white = 6.0
	env.ssao_enabled = true; env.ssao_radius = 1.6; env.ssao_intensity = 1.6
	env.glow_enabled = true; env.glow_intensity = 0.25; env.glow_bloom = 0.04
	env.adjustment_enabled = true; env.adjustment_saturation = 1.08; env.adjustment_contrast = 1.04
	we.environment = env
	# Hintergrund-Verlauf (pfirsich → mint) als große Fläche unter der Welt
	var bg := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(3000, 3000); bg.mesh = pm
	var sm := ShaderMaterial.new(); var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded, fog_disabled; varying vec3 wp; void vertex(){ wp = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; } void fragment(){ float t = clamp((wp.z + 120.0)/420.0, 0.0, 1.0); ALBEDO = mix(vec3(0.98,0.84,0.66), vec3(0.62,0.80,0.70), t); }"
	sm.shader = sh; bg.material_override = sm; bg.position.y = -40.0; bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bg)

func _ground() -> void:
	var sz := Vector2(GridManager.SIZE) * GridManager.CELL + Vector2(BORDER, BORDER) * 2.0
	var k := Kit.new()
	k.box(Vector3(0, -0.1, 0), Vector3(sz.x, 0.2, sz.y), Art.PAL.grass)
	var top := MeshInstance3D.new(); top.mesh = k.commit()
	var gm := ShaderMaterial.new(); gm.shader = load("res://shaders/ground.gdshader")
	var nt := NoiseTexture2D.new(); nt.seamless = true; nt.noise = FastNoiseLite.new(); nt.width = 256; nt.height = 256
	gm.set_shader_parameter("noise_tex", nt)
	top.material_override = gm; add_child(top)
	# Erdkanten in Schichten
	var e := Kit.new()
	var layers := [[-0.2, -2.4, Color(0.55, 0.40, 0.27)], [-2.4, -5.0, Color(0.47, 0.33, 0.22)], [-5.0, -8.0, Color(0.40, 0.28, 0.19)]]
	for l in layers:
		var h: float = l[0] - l[1]
		e.box(Vector3(0, l[1] + h * 0.5, 0), Vector3(sz.x - 0.02, h, sz.y - 0.02), l[2])
	Art.mesh_node(self, e.commit())

## Felder (Reihen) und Feldwege als Deko; Felder weichen Straßen wie Bäume.
func _fields() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	var cols := [Color(0.86, 0.74, 0.36), Color(0.62, 0.74, 0.3), Color(0.74, 0.56, 0.36)]
	for f in 7:
		var sz := Vector2i(rng.randi_range(3, 5), rng.randi_range(2, 4))
		var at := Vector2i(rng.randi_range(2, GridManager.SIZE.x - 7), rng.randi_range(2, GridManager.SIZE.y - 6))
		var ok := true
		for x in range(at.x - 1, at.x + sz.x + 1):
			for y in range(at.y - 1, at.y + sz.y + 1):
				var c := Vector2i(x, y)
				if GridManager.blocked.has(c) or GridManager.roads.has(c) or GridManager.deco.has(c) or _near_entrance(c): ok = false
		if not ok: continue
		var col: Color = cols[f % 3]
		var mesh := _field_mesh(col, f % 2 == 0)
		for x in sz.x:
			for y in sz.y:
				var c := at + Vector2i(x, y)
				var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = Art.vmat(); mi.position = GridManager.to_world(c)
				add_child(mi); GridManager.add_deco(c, mi)

func _field_mesh(col: Color, rows_x: bool) -> ArrayMesh:
	var key := "field%s%s" % [col.to_html(), rows_x]
	if Art._meshes.has(key): return Art._meshes[key]
	var k := Kit.new(); var s := GridManager.CELL
	k.box(Vector3(0, 0.02, 0), Vector3(s, 0.04, s), col.darkened(0.25))
	for i in 5:
		var o := -s / 2 + (i + 0.5) * s / 5
		k.box(Vector3(o if rows_x else 0, 0.1, 0 if rows_x else o), Vector3(0.45, 0.18, s - 0.1) if rows_x else Vector3(s - 0.1, 0.18, 0.45), col)
	var m := k.commit(); Art._meshes[key] = m
	return m

## Bäume in Gruppen (Rauschen), Büsche, Felsen, Blumen – nur auf freien Zellen, weichen beim Straßenbau.
func _scatter() -> void:
	var n := FastNoiseLite.new(); n.seed = 4; n.frequency = 0.09
	var rng := RandomNumberGenerator.new(); rng.seed = 21
	var trees := ["tree_default", "tree_oak", "tree_cone", "tree_detailed", "tree_fat", "tree_cone_dark"]
	for x in GridManager.SIZE.x:
		for y in GridManager.SIZE.y:
			var c := Vector2i(x, y)
			if GridManager.roads.has(c) or GridManager.blocked.has(c) or _near_entrance(c): continue
			var v := n.get_noise_2d(x, y)
			var edge := x < 2 or y < 2 or x >= GridManager.SIZE.x - 2 or y >= GridManager.SIZE.y - 2
			var p := 0.0
			if v > 0.32: p = 0.9
			elif v > 0.2: p = 0.35
			elif edge: p = 0.3
			else: p = 0.006
			var r := rng.randf()
			var node: Node3D = null
			if r < p:
				var cone := y < GridManager.SIZE.y * 0.5 and x > GridManager.SIZE.x * 0.55
				var t: String = trees[rng.randi() % 3 + (3 if cone else 0)]
				node = Art.kmodel("nature-kit/" + t, rng.randf_range(2.6, 4.2))
			elif r < p + 0.035:
				node = Art.kmodel("nature-kit/" + ["plant_bushLarge", "plant_bush", "rock_largeA", "rock_smallC", "flower_redA", "flower_yellowB"][rng.randi() % 6], rng.randf_range(1.0, 2.0))
			if node == null: continue
			node.position = GridManager.to_world(c) + Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
			node.rotation.y = rng.randf() * TAU
			add_child(node)
			GridManager.add_deco(c, node)

## Terrassen-Hügel (Ellipse, 3 Stufen): blockiert, Wiese oben, Erdkanten, Bäume.
func hill(r: Rect2i, seed := 1) -> void:
	var a := GridManager.to_world(r.position); var b := GridManager.to_world(r.end - Vector2i.ONE)
	var c := (a + b) * 0.5
	var rad := Vector2(r.size) * GridManager.CELL * 0.5
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			var p := GridManager.to_world(Vector2i(x, y))
			if Vector2((p.x - c.x) / (rad.x + 1.5), (p.z - c.z) / (rad.y + 1.5)).length() <= 1.0:
				GridManager.blocked[Vector2i(x, y)] = self
				if GridManager.deco.has(Vector2i(x, y)): GridManager.deco[Vector2i(x, y)].queue_free(); GridManager.deco.erase(Vector2i(x, y))
	var k := Kit.new(); var n := 36
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	var jit: Array[float] = []
	for i in n: jit.append(rng.randf_range(0.9, 1.06))
	for l in 3:
		var s := 1.0 - l * 0.26; var y0 := l * 2.2; var y1 := y0 + 2.2
		var grass: Color = Art.PAL.grass.lightened(0.04 * l)
		for i in n:
			var t0 := TAU * i / n; var t1 := TAU * (i + 1) / n
			var e0 := Vector3(cos(t0) * rad.x, 0, sin(t0) * rad.y) * s * jit[i]; var e1 := Vector3(cos(t1) * rad.x, 0, sin(t1) * rad.y) * s * jit[(i + 1) % n]
			k.tri_up(c + Vector3(0, y1, 0), c + e1 + Vector3(0, y1, 0), c + e0 + Vector3(0, y1, 0), grass)
			k.wall(c + e0, c + e1, y0, y1, Color(0.66, 0.5, 0.34).darkened(0.06 * l), (e0 + e1).normalized())
	Art.mesh_node(self, k.commit())
	for i in 14:
		var t := rng.randf() * TAU; var rr := sqrt(rng.randf()) * 0.85
		var lvl := 0 if rr > 0.74 else (1 if rr > 0.48 else 2)
		var p := c + Vector3(cos(t) * rad.x, 0, sin(t) * rad.y) * rr * (1.0 - lvl * 0.26 if lvl > 0 else 0.95) + Vector3(0, (lvl + 1) * 2.2, 0)
		var m := Art.kmodel("nature-kit/" + ["tree_cone", "tree_cone_dark", "rock_largeB", "tree_default"][i % 4], rng.randf_range(2.4, 4.0))
		m.position = p; add_child(m)

## Teich (Ellipse) auf Zellbereich: blockiert, Sandufer + Wasser-Shader.
func lake(r: Rect2i) -> void:
	var a := GridManager.to_world(r.position); var b := GridManager.to_world(r.end - Vector2i.ONE)
	var c := (a + b) * 0.5
	var rad := Vector2(r.size) * GridManager.CELL * 0.5 - Vector2(0.6, 0.6)
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			var p := GridManager.to_world(Vector2i(x, y))
			if Vector2((p.x - c.x) / (rad.x + 2.0), (p.z - c.z) / (rad.y + 2.0)).length() <= 1.0: GridManager.blocked[Vector2i(x, y)] = self
	var k := Kit.new(); var w := Kit.new()
	var n := 48
	for i in n:
		var t0 := TAU * i / n; var t1 := TAU * (i + 1) / n
		var e0 := Vector3(cos(t0) * rad.x, 0, sin(t0) * rad.y); var e1 := Vector3(cos(t1) * rad.x, 0, sin(t1) * rad.y)
		k.tri_up(c + Vector3(0, 0.03, 0), c + e1 * 1.12 + Vector3(0, 0.03, 0), c + e0 * 1.12 + Vector3(0, 0.03, 0), Art.PAL.sand)
		w.tri_up(c + Vector3(0, 0.08, 0), c + e1 + Vector3(0, 0.08, 0), c + e0 + Vector3(0, 0.08, 0), Color.WHITE)
	Art.mesh_node(self, k.commit())
	var wm := ShaderMaterial.new(); wm.shader = load("res://shaders/water.gdshader")
	wm.set_shader_parameter("center", Vector2(c.x, c.z)); wm.set_shader_parameter("radii", rad)
	var nt := NoiseTexture2D.new(); nt.seamless = true; nt.noise = FastNoiseLite.new(); wm.set_shader_parameter("noise_tex", nt)
	var mi := MeshInstance3D.new(); mi.mesh = w.commit(); mi.material_override = wm; add_child(mi)
	for i in 6:
		var t := TAU * i / 6.0 + 0.4
		var rk := Art.kmodel("nature-kit/" + ["rock_smallA", "plant_bushSmall", "rock_smallFlatA"][i % 3], 1.2)
		rk.position = c + Vector3(cos(t) * rad.x * 1.1, 0, sin(t) * rad.y * 1.1); add_child(rk)

func _near_entrance(c: Vector2i) -> bool:
	for s in GridManager.sites:
		if s.has_method("entrance_cell") and (s.entrance_cell() - c).length_squared() <= 2: return true
	return false
