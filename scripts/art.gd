class_name Art
## M4 Style-Pass: Pastellpalette, Toon-Material, Low-Poly-Dioramen aus Primitiven (keine externen Assets).
const PAL := {
	"grass": Color(0.40, 0.66, 0.30), "grass_dark": Color(0.32, 0.56, 0.26), "asphalt": Color(0.27, 0.27, 0.29),
	"line": Color(0.96, 0.96, 0.94), "wall": Color(0.94, 0.92, 0.88), "roof": Color(0.86, 0.30, 0.26),
	"wood": Color(0.72, 0.55, 0.40), "leaf": Color(0.22, 0.55, 0.30), "leaf2": Color(0.48, 0.72, 0.28),
	"supplier": Color(0.98, 0.58, 0.18), "workshop": Color(0.20, 0.52, 0.92), "track": Color(0.90, 0.22, 0.28),
	"city": Color(0.96, 0.90, 0.78), "parts": Color(0.99, 0.80, 0.20), "car": Color(0.90, 0.16, 0.20),
	"fan": Color(0.30, 0.56, 0.95), "glass": Color(0.30, 0.42, 0.55), "tire": Color(0.13, 0.13, 0.15),
	"sky": Color(0.56, 0.76, 0.96), "kerb_r": Color(0.88, 0.16, 0.16),
	"tuner": Color(0.55, 0.32, 0.90), "depot": Color(0.30, 0.70, 0.55), "car_t": Color(0.58, 0.24, 0.92),
	"sand": Color(0.95, 0.84, 0.58), "water": Color(0.22, 0.58, 0.86), "rock": Color(0.56, 0.55, 0.58), "snow": Color(0.97, 0.97, 1.0),
	"cloud": Color(1.0, 1.0, 1.0), "factory": Color(0.92, 0.42, 0.30), "steppe": Color(0.82, 0.70, 0.42),
	"metro": Color(0.78, 0.78, 0.82), "walk": Color(0.70, 0.70, 0.68), "runoff": Color(0.52, 0.74, 0.36), "lane_y": Color(0.98, 0.82, 0.35), "tower": Color(0.70, 0.78, 0.90),
}
const TOON := preload("res://shaders/toon.gdshader")
static var _mats := {}

static func mat(c: Color) -> ShaderMaterial:
	var k := c.to_html()
	if not _mats.has(k):
		var m := ShaderMaterial.new(); m.shader = TOON; m.set_shader_parameter("albedo", c)
		_mats[k] = m
	return _mats[k]

static func box(parent: Node3D, size: Vector3, pos: Vector3, c: Color, rot_y := 0.0) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = size
	return _add(parent, b, pos, c, rot_y)

static func cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, c: Color, seg := 8) -> MeshInstance3D:
	var m := CylinderMesh.new(); m.top_radius = r_top; m.bottom_radius = r_bot; m.height = h
	m.radial_segments = seg; m.rings = 1
	return _add(parent, m, pos, c)

static func roof(parent: Node3D, size: Vector3, pos: Vector3, c: Color, rot_y := 0.0) -> MeshInstance3D:
	var p := PrismMesh.new(); p.size = size
	return _add(parent, p, pos, c, rot_y)

static func _add(parent: Node3D, mesh: Mesh, pos: Vector3, c: Color, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.position = pos; mi.rotation.y = rot_y
	mi.material_override = mat(c)
	parent.add_child(mi)
	return mi

static func house(p: Node3D, pos: Vector3, s := 1.0, wall := PAL.wall, roof_c := PAL.roof) -> void:
	box(p, Vector3(1.6, 1.2, 1.4) * s, pos + Vector3(0, 0.6 * s, 0), wall)
	roof(p, Vector3(1.8, 0.8, 1.5) * s, pos + Vector3(0, 1.6 * s, 0), roof_c)

static func tree(p: Node3D, pos: Vector3, s := 1.0, c := PAL.leaf) -> void:
	cyl(p, 0.12 * s, 0.16 * s, 0.6 * s, pos + Vector3(0, 0.3 * s, 0), PAL.wood, 5)
	cyl(p, 0.0, 0.7 * s, 1.6 * s, pos + Vector3(0, 1.3 * s, 0), c, 6)

## Diorama je Gebäudetyp. Grundplatte in Typfarbe als Lesbarkeits-Code.
static func building(p: Node3D, kind: String) -> void:
	var base: Color = PAL[kind]
	match kind:
		"supplier":
			box(p, Vector3(4.2, 0.2, 3.4), Vector3(0, 0.1, 0), base.lightened(0.3))
			box(p, Vector3(2.6, 1.6, 2.0), Vector3(-0.5, 1.0, -0.3), PAL.wall)
			roof(p, Vector3(2.8, 0.6, 2.1), Vector3(-0.5, 2.1, -0.3), base, PI / 2)
			for i in 3:
				box(p, Vector3(0.6, 0.6, 0.6), Vector3(1.3, 0.5 + (0.6 if i == 2 else 0.0), 0.6 + (0.65 if i == 1 else 0.0)), PAL.wood)
		"workshop":
			box(p, Vector3(4.2, 0.2, 3.4), Vector3(0, 0.1, 0), base.lightened(0.3))
			box(p, Vector3(3.2, 1.8, 2.2), Vector3(0, 1.1, -0.3), PAL.wall)
			box(p, Vector3(1.2, 1.2, 0.1), Vector3(-0.7, 0.8, 0.82), base.darkened(0.15))
			box(p, Vector3(1.2, 1.2, 0.1), Vector3(0.7, 0.8, 0.82), base.darkened(0.15))
			box(p, Vector3(3.4, 0.25, 2.4), Vector3(0, 2.1, -0.3), base)
			cyl(p, 0.15, 0.15, 1.0, Vector3(1.2, 2.6, -1.0), PAL.tire, 6)
		"track": # Fahrerlager: Boxengebäude, Tribüne, Fahnen (Strecke selbst: circuit_mesh)
			box(p, Vector3(5.0, 0.2, 4.0), Vector3(0, 0.1, 0), PAL.walk)
			box(p, Vector3(4.0, 1.2, 1.4), Vector3(0, 0.8, -1.1), PAL.wall)
			for i in 4: box(p, Vector3(0.8, 0.8, 0.05), Vector3(-1.5 + i, 0.6, -0.38), PAL.tire)
			box(p, Vector3(4.2, 0.15, 1.6), Vector3(0, 1.48, -1.1), base)
			for i in 3: box(p, Vector3(3.6, 0.3, 0.45), Vector3(0, 0.25 + i * 0.3, 0.8 + i * 0.4), PAL.wall.darkened(0.05 * i))
			roof(p, Vector3(3.8, 0.35, 1.5), Vector3(0, 1.5, 1.2), base)
			for x in [-2.2, 2.2]:
				box(p, Vector3(0.06, 2.0, 0.06), Vector3(x, 1.0, 1.7), PAL.line)
				box(p, Vector3(0.6, 0.4, 0.04), Vector3(x + 0.3, 1.8, 1.7), PAL.kerb_r)
		"tuner":
			box(p, Vector3(4.2, 0.2, 3.4), Vector3(0, 0.1, 0), base.lightened(0.3))
			box(p, Vector3(3.0, 1.4, 2.2), Vector3(0, 0.9, -0.3), PAL.wall)
			box(p, Vector3(3.2, 0.3, 2.4), Vector3(0, 1.75, -0.3), base)
			box(p, Vector3(1.6, 1.0, 0.1), Vector3(0, 0.7, 0.82), base.darkened(0.2))
			box(p, Vector3(0.2, 1.4, 0.2), Vector3(1.6, 0.8, 1.2), PAL.tire) # Prüfstand-Säule
			box(p, Vector3(1.0, 0.25, 0.5), Vector3(1.0, 2.2, -0.3), PAL.kerb_r) # Spoiler-Schild
		"depot":
			box(p, Vector3(4.2, 0.2, 3.4), Vector3(0, 0.1, 0), base.lightened(0.3))
			box(p, Vector3(3.4, 1.6, 2.4), Vector3(0, 0.9, -0.2), base)
			roof(p, Vector3(3.6, 0.5, 2.5), Vector3(0, 1.95, -0.2), PAL.wall, PI / 2)
			for i in 4:
				box(p, Vector3(0.55, 0.55, 0.55), Vector3(-1.4 + i * 0.7, 0.45, 1.25), PAL.wood)
		"factory":
			box(p, Vector3(6.0, 0.2, 4.4), Vector3(0, 0.1, 0), base.lightened(0.3))
			box(p, Vector3(4.6, 1.8, 2.8), Vector3(0, 1.1, -0.4), PAL.wall)
			for i in 3: # Sheddach
				roof(p, Vector3(1.5, 0.7, 2.9), Vector3(-1.5 + i * 1.5, 2.35, -0.4), base, 0.0)
			cyl(p, 0.25, 0.3, 2.6, Vector3(2.0, 1.5, -1.4), PAL.rock, 8)
			for i in 3:
				box(p, Vector3(0.9, 0.3, 1.4), Vector3(-1.6 + i * 1.2, 0.35, 1.4), PAL.car)
		"city":
			box(p, Vector3(5.0, 0.15, 5.0), Vector3(0, 0.07, 0), base.darkened(0.08))
			var roofs := [PAL.roof, Color(0.55, 0.65, 0.88), Color(0.95, 0.72, 0.45), PAL.roof]
			var spots := [Vector3(-1.3, 0, -1.3), Vector3(1.3, 0, -1.2), Vector3(-1.2, 0, 1.3), Vector3(1.4, 0, 1.4)]
			for i in 4:
				house(p, spots[i], 0.9 + 0.25 * (i % 2), PAL.wall, roofs[i])
			box(p, Vector3(1.0, 3.2, 1.0), Vector3(0, 1.6, 0), Color(0.85, 0.88, 0.95))

## Rennstrecke als Band entlang der Kurve: Auslauf (hell), Curbs rot/weiß, Asphalt, Start/Ziel kariert. Vertex-Farben.
static func circuit_mesh(cv: Curve3D, w: float) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
	var len := cv.get_baked_length()
	var n := int(len / 1.0)
	var pts := []; var rs := []
	for i in n:
		var o := len * i / n
		var p := cv.sample_baked(o); var q := cv.sample_baked(fmod(o + 0.5, len))
		pts.append(p); rs.append((q - p).normalized().cross(Vector3.UP))
	var bands := [[-w / 2 - 4.0, w / 2 + 4.0, 0.04, PAL.runoff], [-w / 2 - 0.7, w / 2 + 0.7, 0.07, Color.WHITE], [-w / 2, w / 2, 0.1, PAL.asphalt.darkened(0.1)]]
	for bd in bands:
		for i in n:
			var j := (i + 1) % n
			var col: Color = bd[3]
			if col == Color.WHITE: col = PAL.kerb_r if (i / 2) % 2 == 0 else PAL.line
			st.set_color(col)
			var v := [pts[i] + rs[i] * bd[0], pts[j] + rs[j] * bd[0], pts[j] + rs[j] * bd[1], pts[i] + rs[i] * bd[1]]
			for k in [0, 1, 2, 0, 2, 3]: st.add_vertex(v[k] + Vector3.UP * bd[2])
	for c in 8: # Start/Ziel
		for r in 2:
			st.set_color(PAL.line if (c + r) % 2 == 0 else PAL.tire)
			var x0 := -w / 2 + w * c / 8.0; var x1 := -w / 2 + w * (c + 1) / 8.0
			var p: Vector3 = pts[0]; var f: Vector3 = (pts[1] - pts[0]).normalized() * 0.6; var rr: Vector3 = rs[0]
			var v := [p + rr * x0 + f * r, p + rr * x0 + f * (r + 1), p + rr * x1 + f * (r + 1), p + rr * x1 + f * r]
			for k in [0, 1, 2, 0, 2, 3]: st.add_vertex(v[k] + Vector3.UP * 0.12)
	return st.commit()

## Mehrere Primitive (build(node)) zu einem Mesh mit Vertex-Farben zusammenfassen (Toon-Shader nutzt COLOR).
static func merged(build: Callable) -> ArrayMesh:
	var tmp := Node3D.new(); build.call(tmp)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for m in tmp.get_children():
		var col: Color = m.material_override.get_shader_parameter("albedo")
		var a: Array = m.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var xf: Transform3D = m.transform
		for k in a[Mesh.ARRAY_INDEX]:
			st.set_color(col); st.set_normal((xf.basis * ns[k]).normalized()); st.add_vertex(xf * vs[k])
	tmp.free()
	return st.commit()

## 1.0 Fahrzeuge (vorne = -Z, ~1,5 m breit). cargo: parts (Transporter), truck (LKW), kart (Pickup + Anhänger mit Kart),
## racecar (Renntransporter mit Rennwagen), carrier (Autotransporter Fabrik), fan (PKW). Suffix _t = getunt (lila Lackierung).
static func vehicle(p: Node3D, cargo: String) -> void:
	var tuned := cargo.ends_with("_t")
	var k := cargo.trim_suffix("_t")
	var livery: Color = PAL.car_t if tuned else PAL.car
	match k:
		"parts":
			box(p, Vector3(1.5, 1.4, 2.4), Vector3(0, 1.0, 0.35), PAL.parts)
			box(p, Vector3(1.45, 1.0, 0.8), Vector3(0, 0.8, -1.2), PAL.wall)
			box(p, Vector3(1.3, 0.45, 0.05), Vector3(0, 1.05, -1.61), PAL.glass)
			_wheels(p, [-1.0, 1.0], 0.7)
		"truck":
			box(p, Vector3(1.6, 1.5, 1.3), Vector3(0, 1.15, -1.95), PAL.supplier)
			box(p, Vector3(1.45, 0.5, 0.05), Vector3(0, 1.45, -2.61), PAL.glass)
			box(p, Vector3(1.7, 1.9, 3.4), Vector3(0, 1.45, 0.6), PAL.wall)
			box(p, Vector3(1.72, 0.25, 3.42), Vector3(0, 0.6, 0.6), PAL.parts)
			_wheels(p, [-1.9, 0.6, 1.7], 0.78)
		"kart":
			box(p, Vector3(1.5, 0.6, 2.6), Vector3(0, 0.75, -1.2), PAL.workshop)
			box(p, Vector3(1.4, 0.6, 1.2), Vector3(0, 1.3, -1.6), PAL.workshop.lightened(0.15))
			box(p, Vector3(1.3, 0.4, 0.05), Vector3(0, 1.35, -2.21), PAL.glass)
			box(p, Vector3(0.1, 0.1, 0.6), Vector3(0, 0.5, 0.3), PAL.tire) # Deichsel
			box(p, Vector3(1.4, 0.12, 1.9), Vector3(0, 0.55, 1.5), PAL.rock)
			kart_model(p, livery, Vector3(0, 0.62, 1.5))
			_wheels(p, [-2.0, -0.5], 0.7); _wheels(p, [1.5], 0.75, 0.3)
		"racecar":
			box(p, Vector3(1.7, 1.9, 1.7), Vector3(0, 1.3, -2.3), PAL.wall)
			box(p, Vector3(1.72, 0.3, 1.72), Vector3(0, 0.6, -2.3), livery)
			box(p, Vector3(1.55, 0.55, 0.05), Vector3(0, 1.65, -3.16), PAL.glass)
			box(p, Vector3(1.6, 0.18, 4.2), Vector3(0, 0.6, 0.8), PAL.rock)
			racecar_model(p, livery, Vector3(0, 0.7, 0.9))
			_wheels(p, [-2.4, 0.4, 2.2], 0.82)
		"carrier":
			box(p, Vector3(1.6, 1.5, 1.3), Vector3(0, 1.15, -2.9), PAL.factory)
			box(p, Vector3(1.45, 0.5, 0.05), Vector3(0, 1.45, -3.56), PAL.glass)
			box(p, Vector3(1.6, 0.18, 5.0), Vector3(0, 0.6, 0.4), PAL.rock)
			box(p, Vector3(1.6, 0.12, 4.0), Vector3(0, 1.6, 0.9), PAL.rock)
			for z in [-1.4, 0.4, 2.2]: box(p, Vector3(1.2, 0.5, 1.6), Vector3(0, 0.95, z), PAL.car)
			for z in [0.0, 1.8]: box(p, Vector3(1.2, 0.5, 1.6), Vector3(0, 1.95, z), livery)
			_wheels(p, [-3.0, 1.6, 2.6], 0.78)
		_:
			box(p, Vector3(1.4, 0.6, 2.3), Vector3(0, 0.6, 0), PAL.fan)
			box(p, Vector3(1.3, 0.5, 1.3), Vector3(0, 1.1, 0.2), PAL.fan.lightened(0.2))
			box(p, Vector3(1.32, 0.35, 1.0), Vector3(0, 1.1, 0.15), PAL.glass)
			_wheels(p, [-0.75, 0.75], 0.68)

static func _wheels(p: Node3D, zs: Array, x: float, r := 0.38) -> void:
	for z in zs:
		for sx in [-x, x]:
			var w := cyl(p, r, r, 0.28, Vector3(sx, r, z), PAL.tire, 10)
			w.rotation.z = PI / 2

## Kart (≈1,2 × 1,9 m): Chassis, Sitz, Fahrer mit Helm, breite Räder. Auch für sichtbare Rennen.
static func kart_model(p: Node3D, c: Color, at := Vector3.ZERO) -> void:
	box(p, Vector3(1.1, 0.12, 1.7), at + Vector3(0, 0.18, 0), PAL.tire)
	box(p, Vector3(1.0, 0.18, 0.4), at + Vector3(0, 0.25, -0.7), c)
	box(p, Vector3(0.5, 0.4, 0.4), at + Vector3(0, 0.4, 0.25), c)
	cyl(p, 0.17, 0.17, 0.3, at + Vector3(0, 0.8, 0.15), c.lightened(0.5), 10)
	for z in [-0.6, 0.6]:
		for sx in [-0.55, 0.55]:
			var w := cyl(p, 0.16, 0.16, 0.2, at + Vector3(sx, 0.16, z), PAL.tire, 8); w.rotation.z = PI / 2

## Kleiner Rennwagen (≈1,6 × 3,4 m): Keilnase, Cockpit, Heckflügel.
static func racecar_model(p: Node3D, c: Color, at := Vector3.ZERO) -> void:
	box(p, Vector3(1.4, 0.35, 3.2), at + Vector3(0, 0.4, 0), c)
	box(p, Vector3(1.0, 0.2, 0.9), at + Vector3(0, 0.38, -1.9), c.lightened(0.15))
	box(p, Vector3(0.6, 0.35, 0.9), at + Vector3(0, 0.75, 0.1), PAL.tire)
	cyl(p, 0.18, 0.18, 0.3, at + Vector3(0, 0.95, 0.05), PAL.wall, 10)
	box(p, Vector3(1.5, 0.08, 0.45), at + Vector3(0, 1.05, 1.45), c.darkened(0.2))
	for sx in [-0.55, 0.55]: box(p, Vector3(0.06, 0.45, 0.3), at + Vector3(sx, 0.8, 1.45), PAL.tire)
	box(p, Vector3(1.6, 0.06, 0.4), at + Vector3(0, 0.3, -2.25), c.darkened(0.2))
	for z in [-1.1, 1.0]:
		for sx in [-0.75, 0.75]:
			var w := cyl(p, 0.3, 0.3, 0.3, at + Vector3(sx, 0.3, z), PAL.tire, 10); w.rotation.z = PI / 2
