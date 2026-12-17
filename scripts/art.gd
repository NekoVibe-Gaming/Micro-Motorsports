class_name Art
## M4 Style-Pass: Pastellpalette, Toon-Material, Low-Poly-Dioramen aus Primitiven (keine externen Assets).
const PAL := {
	"grass": Color(0.50, 0.70, 0.45), "grass_dark": Color(0.42, 0.62, 0.40), "asphalt": Color(0.38, 0.39, 0.45),
	"line": Color(0.97, 0.95, 0.88), "wall": Color(0.97, 0.93, 0.85), "roof": Color(0.88, 0.48, 0.45),
	"wood": Color(0.72, 0.55, 0.40), "leaf": Color(0.42, 0.68, 0.48), "leaf2": Color(0.58, 0.76, 0.45),
	"supplier": Color(0.98, 0.70, 0.42), "workshop": Color(0.48, 0.72, 0.95), "track": Color(0.93, 0.45, 0.52),
	"city": Color(0.96, 0.90, 0.78), "parts": Color(0.99, 0.84, 0.40), "car": Color(0.93, 0.36, 0.40),
	"fan": Color(0.52, 0.66, 0.96), "glass": Color(0.72, 0.86, 0.95), "tire": Color(0.22, 0.22, 0.26),
	"sky": Color(0.78, 0.88, 0.96), "kerb_r": Color(0.92, 0.35, 0.35),
	"tuner": Color(0.70, 0.56, 0.92), "depot": Color(0.62, 0.80, 0.70), "car_t": Color(0.70, 0.45, 0.95),
	"sand": Color(0.96, 0.88, 0.68), "water": Color(0.50, 0.76, 0.92), "rock": Color(0.68, 0.66, 0.70), "snow": Color(0.97, 0.97, 1.0),
	"cloud": Color(1.0, 1.0, 1.0), "factory": Color(0.95, 0.62, 0.55), "steppe": Color(0.86, 0.78, 0.55),
	"metro": Color(0.78, 0.78, 0.82), "walk": Color(0.86, 0.84, 0.80), "lane_y": Color(0.98, 0.82, 0.35), "tower": Color(0.70, 0.78, 0.90),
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
		"track":
			box(p, Vector3(8.0, 0.2, 5.4), Vector3(0, 0.1, 0), PAL.grass_dark)
			box(p, Vector3(7.0, 0.12, 0.9), Vector3(0, 0.26, -1.8), PAL.asphalt)
			box(p, Vector3(7.0, 0.12, 0.9), Vector3(0, 0.26, 1.8), PAL.asphalt)
			box(p, Vector3(0.9, 0.12, 4.5), Vector3(-3.1, 0.26, 0), PAL.asphalt)
			box(p, Vector3(0.9, 0.12, 4.5), Vector3(3.1, 0.26, 0), PAL.asphalt)
			for i in 7:
				box(p, Vector3(0.5, 0.14, 0.15), Vector3(-3.0 + i, 0.27, -1.3), PAL.kerb_r if i % 2 == 0 else PAL.line)
			box(p, Vector3(3.0, 0.8, 0.9), Vector3(0, 0.6, 0), PAL.wall) # Tribüne
			roof(p, Vector3(3.2, 0.5, 1.0), Vector3(0, 1.25, 0), base)
			box(p, Vector3(0.1, 1.2, 0.1), Vector3(2.0, 0.8, -1.8), PAL.line)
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

## Kleiner Spielzeugwagen (überproportionierte Räder). cargo bestimmt Form/Farbe.
static func vehicle(p: Node3D, cargo: String) -> void:
	var c: Color = PAL.get(cargo, PAL.parts)
	match cargo:
		"parts": # Transporter
			box(p, Vector3(1.0, 0.7, 1.9), Vector3(0, 0.55, 0), c)
			box(p, Vector3(0.95, 0.35, 0.5), Vector3(0, 0.8, -0.65), PAL.glass)
		"car", "car_t": # Autotransporter mit Rennwagen (getunt = lila)
			box(p, Vector3(1.2, 0.3, 3.0), Vector3(0, 0.4, 0), PAL.wall)
			box(p, Vector3(0.9, 0.3, 1.5), Vector3(0, 0.7, 0.4), c)
			box(p, Vector3(1.1, 0.7, 0.8), Vector3(0, 0.75, -1.1), PAL.workshop)
		"carrier": # Autotransporter der Fabrik (3 Wagen)
			box(p, Vector3(1.2, 0.3, 3.6), Vector3(0, 0.4, 0.2), PAL.wall)
			for i in 3: box(p, Vector3(0.9, 0.3, 0.95), Vector3(0, 0.7 + (0.35 if i == 1 else 0.0), 1.3 - i * 1.0), PAL.car)
			box(p, Vector3(1.1, 0.8, 0.8), Vector3(0, 0.8, -1.5), PAL.factory)
		_: # Zuschauer-PKW
			box(p, Vector3(0.8, 0.4, 1.4), Vector3(0, 0.4, 0), c)
			box(p, Vector3(0.7, 0.3, 0.7), Vector3(0, 0.75, 0.05), PAL.glass)
	for z in [-0.5, 0.5]:
		for x in [-0.45, 0.45]:
			var w := cyl(p, 0.24, 0.24, 0.18, Vector3(x, 0.24, z), PAL.tire, 8)
			w.rotation.z = PI / 2
