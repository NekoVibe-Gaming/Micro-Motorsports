class_name Art
## 0.11 Grafik: PBR-Materialien mit Vertexfarben, prozedurale Modelle (Rennwagen je Klasse, Straßenfahrzeuge, Bäume).
## Alle Meshes werden gecacht (ein Mesh je Typ/Farbe).
const PAL := {
	"grass": Color(0.50, 0.66, 0.30), "grass2": Color(0.26, 0.44, 0.2), "meadow": Color(0.55, 0.62, 0.3),
	"asphalt": Color(0.24, 0.245, 0.26), "walk": Color(0.72, 0.71, 0.68), "curb": Color(0.86, 0.85, 0.82), "line": Color(0.96, 0.96, 0.93),
	"wall": Color(0.95, 0.92, 0.86), "roof": Color(0.80, 0.33, 0.27), "wood": Color(0.62, 0.45, 0.32),
	"leaf": Color(0.27, 0.56, 0.27), "leaf2": Color(0.45, 0.68, 0.25), "leaf3": Color(0.20, 0.45, 0.30), "trunk": Color(0.45, 0.32, 0.22),
	"glass": Color(0.16, 0.24, 0.34), "tire": Color(0.08, 0.08, 0.09), "rim": Color(0.78, 0.79, 0.82), "concrete": Color(0.78, 0.77, 0.74),
	"kerb_r": Color(0.88, 0.14, 0.14), "sand": Color(0.93, 0.84, 0.60), "water": Color(0.25, 0.55, 0.80), "rock": Color(0.56, 0.55, 0.56),
	"supplier": Color(0.98, 0.60, 0.16), "tuner": Color(0.58, 0.34, 0.92), "workshop": Color(0.18, 0.50, 0.92), "track": Color(0.90, 0.22, 0.28),
	"academy": Color(0.20, 0.70, 0.55), "hq": Color(0.15, 0.20, 0.30), "factory": Color(0.92, 0.42, 0.30), "city": Color(0.96, 0.90, 0.78),
	"cloud": Color(1, 1, 1), "dark": Color(0.12, 0.12, 0.14),
}
const LIVERY := [Color(0.90, 0.12, 0.15), Color(0.10, 0.40, 0.90), Color(0.98, 0.75, 0.10), Color(0.10, 0.65, 0.35), Color(0.95, 0.45, 0.10),
	Color(0.55, 0.20, 0.85), Color(0.95, 0.95, 0.95), Color(0.12, 0.12, 0.14), Color(0.10, 0.75, 0.85), Color(0.95, 0.35, 0.60)]
static var _mats := {}
static var _meshes := {}

## Einfarbiges Material (Partikel, Overlays).
static func mat(c: Color) -> StandardMaterial3D:
	var k := "c" + c.to_html()
	if not _mats.has(k):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.9
		if c.a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mats[k] = m
	return _mats[k]

## Vertexfarben, matt (Gelände, Gebäude, Straßen).
static func vmat() -> StandardMaterial3D:
	if not _mats.has("v"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.88
		_mats["v"] = m
	return _mats["v"]

## Lack: glänzend mit Klarlack (Fahrzeuge).
static func paint() -> StandardMaterial3D:
	if not _mats.has("p"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.32; m.metallic = 0.1
		m.clearcoat_enabled = true; m.clearcoat = 0.7; m.clearcoat_roughness = 0.15
		_mats["p"] = m
	return _mats["p"]

static func ghost(ok: bool) -> StandardMaterial3D:
	var k := "g%s" % ok
	if not _mats.has(k):
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.3, 0.9, 0.5, 0.55) if ok else Color(1.0, 0.3, 0.25, 0.55)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.no_depth_test = false
		_mats[k] = m
	return _mats[k]

static func mesh_node(parent: Node3D, m: Mesh, pos := Vector3.ZERO, rot_y := 0.0, mt: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.position = pos; mi.rotation.y = rot_y
	mi.material_override = mt if mt else vmat()
	parent.add_child(mi)
	return mi

## Lackierung: Grundfarbe, Mittelstreifen (Zweitfarbe), dunkler Unterboden.
static func _livery(c1: Color, c2: Color, stripe := 0.16) -> Callable:
	return func(x: float, y: float, _z: float) -> Color:
		if y < 0.12: return PAL.dark
		if absf(x) < stripe and y > 0.55: return c2
		if absf(x) > 0.9 and y > 0.3 and y < 0.45: return c2.darkened(0.1)
		return c1

static func _glass(_x: float, y: float, _z: float) -> Color:
	return PAL.dark if y < 0.12 else PAL.glass

## Kabine: Fenster dunkel, Dach in Lackfarbe, Säulen.
static func _cabin(c1: Color) -> Callable:
	return func(x: float, y: float, z: float) -> Color:
		if y > 0.86: return c1
		if y < 0.1: return c1
		if absf(z - 0.5) < 0.04 and absf(x) > 0.6: return c1 # B-Säule
		return PAL.glass

## Rennwagen je Klasse: kart, formula, gt, proto. Vorne = -Z. Ursprung am Boden, Mitte.
static func race_car(cls: String, c1: Color, c2: Color) -> ArrayMesh:
	var key := "rc%s%s%s" % [cls, c1.to_html(), c2.to_html()]
	if _meshes.has(key): return _meshes[key]
	var k := Kit.new()
	var tire: Color = PAL.tire; var rim: Color = PAL.rim
	var helmet := c2.lerp(Color.WHITE, 0.3)
	match cls:
		"kart":
			k.box(Vector3(0, 0.12, 0), Vector3(1.0, 0.06, 1.7), PAL.dark)
			k.loft([[-0.95, 0.42, 0.10, 0.30, 2.6], [-0.75, 0.50, 0.10, 0.34, 2.6], [-0.45, 0.30, 0.12, 0.30, 2.4]], _livery(c1, c2, 0.3), 14) # Frontverkleidung
			for sx in [-1.0, 1.0]: k.box(Vector3(sx * 0.62, 0.2, 0.05), Vector3(0.14, 0.18, 0.7), c1) # Seitenkästen
			k.box(Vector3(0, 0.3, 0.25), Vector3(0.42, 0.34, 0.36), PAL.dark) # Sitz
			k.box(Vector3(0, 0.62, 0.22), Vector3(0.36, 0.42, 0.3), c2.darkened(0.2)) # Fahrer
			k.sphere(Vector3(0, 0.95, 0.16), 0.17, helmet, 10, 7)
			k.box(Vector3(0, 0.88, 0.0), Vector3(0.26, 0.06, 0.04), PAL.glass)
			k.box(Vector3(0, 0.3, 0.82), Vector3(1.05, 0.12, 0.12), c1) # Heckstoßstange
			for p in [Vector3(-0.62, 0.15, -0.6), Vector3(0.62, 0.15, -0.6)]: k.wheel(p, 0.15, 0.2, tire, rim, 12)
			for p in [Vector3(-0.66, 0.17, 0.6), Vector3(0.66, 0.17, 0.6)]: k.wheel(p, 0.17, 0.28, tire, rim, 12)
		"formula":
			k.loft([[-2.35, 0.10, 0.22, 0.34, 2.2], [-1.9, 0.18, 0.18, 0.44, 2.4], [-1.1, 0.30, 0.12, 0.58, 2.6], [-0.4, 0.36, 0.08, 0.66, 2.8],
				[0.4, 0.36, 0.08, 0.62, 2.8], [1.2, 0.26, 0.10, 0.52, 2.6], [1.85, 0.14, 0.16, 0.40, 2.2]], _livery(c1, c2, 0.22), 18)
			for sx in [-1.0, 1.0]: # Seitenkästen
				k.xf = Transform3D(Basis(), Vector3(sx * 0.55, 0, 0))
				k.loft([[-0.5, 0.16, 0.10, 0.36, 3.0], [-0.2, 0.26, 0.08, 0.44, 3.0], [0.7, 0.22, 0.08, 0.38, 3.0], [1.3, 0.08, 0.10, 0.26, 2.4]], _livery(c1, c2, 0.0), 14)
			k.xf = Transform3D()
			k.loft([[-0.1, 0.12, 0.5, 0.95, 2.4], [0.3, 0.18, 0.5, 0.9, 2.4], [1.2, 0.08, 0.5, 0.62, 2.2]], _livery(c2, c1, 0.0), 12) # Airbox
			k.sphere(Vector3(0, 0.74, -0.35), 0.17, helmet, 10, 7)
			k.box(Vector3(0, 0.12, -2.3), Vector3(1.75, 0.05, 0.38), c2) # Frontflügel
			for sx in [-1.0, 1.0]:
				k.box(Vector3(sx * 0.88, 0.2, -2.3), Vector3(0.04, 0.2, 0.46), c1)
				k.box(Vector3(sx * 0.62, 0.62, 1.95), Vector3(0.04, 0.5, 0.55), c1) # Endplatten
			k.box(Vector3(0, 0.86, 1.95), Vector3(1.28, 0.06, 0.42), c2) # Heckflügel
			k.box(Vector3(0, 0.62, 1.85), Vector3(0.08, 0.45, 0.12), PAL.dark)
			for p in [Vector3(-0.78, 0.34, -1.45), Vector3(0.78, 0.34, -1.45)]: k.wheel(p, 0.34, 0.36, tire, rim)
			for p in [Vector3(-0.8, 0.38, 1.2), Vector3(0.8, 0.38, 1.2)]: k.wheel(p, 0.38, 0.48, tire, rim)
			k.box(Vector3(0, 0.3, -1.45), Vector3(1.3, 0.04, 0.06), PAL.dark); k.box(Vector3(0, 0.32, 1.2), Vector3(1.3, 0.04, 0.06), PAL.dark)
		"gt":
			k.loft([[-2.3, 0.82, 0.18, 0.52, 3.2], [-2.05, 0.95, 0.14, 0.70, 3.6], [-1.45, 1.02, 0.14, 0.80, 4.0], [-0.8, 0.97, 0.14, 0.84, 4.0],
				[0.0, 0.95, 0.14, 0.86, 4.0], [0.9, 0.98, 0.14, 0.90, 4.0], [1.55, 1.04, 0.14, 0.92, 4.0], [2.15, 0.96, 0.16, 0.86, 3.6], [2.35, 0.82, 0.22, 0.78, 3.0]], _livery(c1, c2, 0.2))
			k.loft([[-0.85, 0.74, 0.74, 0.86, 2.8], [-0.35, 0.72, 0.74, 1.24, 3.0], [0.45, 0.70, 0.74, 1.26, 3.0], [1.2, 0.64, 0.74, 1.04, 2.8], [1.6, 0.56, 0.74, 0.9, 2.4]], _cabin(c1), 18)
			for sx in [-1.0, 1.0]:
				k.box(Vector3(sx * 0.82, 0.98, -0.55), Vector3(0.18, 0.1, 0.12), c1) # Spiegel
				k.box(Vector3(sx * 1.0, 0.52, 0.1), Vector3(0.04, 0.42, 0.42), Color.WHITE) # Startnummernfeld
			for sx in [-1.0, 1.0]: k.box(Vector3(sx * 0.5, 0.28, 2.36), Vector3(0.14, 0.14, 0.12), PAL.rim)
			k.box(Vector3(0, 1.32, 2.05), Vector3(1.9, 0.06, 0.4), c2)
			for sx in [-1.0, 1.0]: k.box(Vector3(sx * 0.55, 1.08, 2.0), Vector3(0.06, 0.4, 0.2), PAL.dark)
			k.box(Vector3(0, 0.18, -2.25), Vector3(1.8, 0.05, 0.3), PAL.dark) # Splitter
			for z in [-1.45, 1.55]:
				for sx in [-1.0, 1.0]: k.wheel(Vector3(sx * 0.86, 0.36, z), 0.36, 0.36, tire, rim)
			for sx in [-1.0, 1.0]: k.box(Vector3(sx * 0.55, 0.62, -2.28), Vector3(0.36, 0.1, 0.04), Color(1, 0.97, 0.85)) # Scheinwerfer
		"proto":
			k.loft([[-2.45, 0.92, 0.14, 0.40, 3.4], [-2.0, 1.0, 0.12, 0.62, 3.6], [-1.4, 1.04, 0.12, 0.74, 3.8], [-0.6, 0.9, 0.12, 0.62, 3.8],
				[0.4, 0.92, 0.12, 0.66, 3.8], [1.4, 1.05, 0.12, 0.78, 3.8], [2.1, 1.0, 0.14, 0.72, 3.4], [2.45, 0.86, 0.2, 0.62, 3.0]], _livery(c1, c2, 0.24))
			k.loft([[-1.1, 0.4, 0.6, 0.7, 2.4], [-0.6, 0.55, 0.62, 1.12, 2.4], [0.2, 0.55, 0.62, 1.14, 2.4], [0.9, 0.38, 0.62, 0.9, 2.2]], _cabin(c1), 16)
			k.box(Vector3(0, 0.95, 1.4), Vector3(0.05, 0.6, 1.6), c2) # Finne
			k.box(Vector3(0, 1.12, 2.3), Vector3(1.95, 0.06, 0.38), c2)
			for sx in [-1.0, 1.0]: k.box(Vector3(sx * 0.98, 0.95, 2.3), Vector3(0.04, 0.36, 0.5), c1)
			for z in [-1.45, 1.5]:
				for sx in [-1.0, 1.0]: k.wheel(Vector3(sx * 0.88, 0.35, z), 0.35, 0.36, tire, rim)
			for sx in [-1.0, 1.0]: k.box(Vector3(sx * 0.6, 0.5, -2.38), Vector3(0.3, 0.06, 0.04), Color(1, 0.97, 0.85))
	var m := k.commit()
	_meshes[key] = m
	return m

## Straßenfahrzeuge: car, van, truck, transporter. Akzentfarbe = Firmenfarbe/Ladung.
static func road_vehicle(kind: String, c: Color, accent := Color(0.98, 0.6, 0.16)) -> ArrayMesh:
	var key := "rv%s%s%s" % [kind, c.to_html(), accent.to_html()]
	if _meshes.has(key): return _meshes[key]
	var k := Kit.new()
	var tire: Color = PAL.tire; var rim: Color = PAL.rim.darkened(0.2)
	match kind:
		"car":
			k.loft([[-1.95, 0.78, 0.22, 0.62, 3.2], [-1.6, 0.86, 0.2, 0.78, 3.6], [-0.7, 0.88, 0.2, 0.84, 3.8], [0.6, 0.88, 0.2, 0.86, 3.8], [1.7, 0.84, 0.22, 0.86, 3.4], [1.95, 0.76, 0.26, 0.82, 3.0]], _livery(c, c, 0.0))
			k.loft([[-0.75, 0.74, 0.8, 0.86, 2.6], [-0.3, 0.76, 0.8, 1.38, 3.0], [1.1, 0.76, 0.8, 1.4, 3.0], [1.6, 0.72, 0.8, 1.3, 2.6], [1.75, 0.66, 0.8, 0.9, 2.4]], _cabin(c), 16)
			for z in [-1.25, 1.25]:
				for sx in [-1.0, 1.0]: k.wheel(Vector3(sx * 0.8, 0.32, z), 0.32, 0.26, tire, rim, 12)
		"van":
			k.bbox(Vector3(0, 1.25, 0.35), Vector3(1.9, 2.0, 3.9), c, 0.25)
			k.loft([[-2.3, 0.9, 0.3, 0.9, 3.4], [-1.9, 0.95, 0.28, 1.25, 3.6], [-1.55, 0.95, 0.28, 1.7, 3.6]], _livery(c, c, 0.0), 16)
			k.box(Vector3(0, 1.85, -1.62), Vector3(1.75, 0.6, 0.06), PAL.glass)
			k.box(Vector3(0, 1.5, 0.4), Vector3(1.94, 0.35, 3.0), accent)
			for z in [-1.5, 1.6]:
				for sx in [-1.0, 1.0]: k.wheel(Vector3(sx * 0.85, 0.36, z), 0.36, 0.28, tire, rim, 12)
		"truck":
			k.bbox(Vector3(0, 1.45, -2.6), Vector3(2.3, 2.3, 1.8), c, 0.3)
			k.box(Vector3(0, 2.0, -3.52), Vector3(2.0, 0.8, 0.06), PAL.glass)
			k.box(Vector3(0, 0.55, 0.4), Vector3(1.6, 0.3, 6.6), PAL.dark)
			k.bbox(Vector3(0, 2.0, 0.9), Vector3(2.4, 2.6, 5.4), Color(0.95, 0.95, 0.93), 0.12)
			k.box(Vector3(0, 2.0, 0.9), Vector3(2.44, 0.6, 5.0), accent)
			for z in [-2.6, 0.6, 2.4]:
				for sx in [-1.0, 1.0]: k.wheel(Vector3(sx * 1.0, 0.45, z), 0.45, 0.4, tire, rim, 12)
		"transporter":
			k.bbox(Vector3(0, 1.5, -3.6), Vector3(2.4, 2.4, 1.9), c, 0.3)
			k.box(Vector3(0, 2.1, -4.57), Vector3(2.1, 0.8, 0.06), PAL.glass)
			k.box(Vector3(0, 0.55, 0.3), Vector3(1.6, 0.3, 8.4), PAL.dark)
			k.bbox(Vector3(0, 2.2, 0.8), Vector3(2.5, 3.0, 7.2), c, 0.15)
			k.box(Vector3(0, 2.5, 0.8), Vector3(2.54, 0.4, 6.8), accent)
			k.box(Vector3(0, 1.6, 0.8), Vector3(2.54, 0.12, 6.8), Color.WHITE)
			for z in [-3.6, 1.0, 2.6, 3.8]:
				for sx in [-1.0, 1.0]: k.wheel(Vector3(sx * 1.02, 0.46, z), 0.46, 0.4, tire, rim, 12)
	var m := k.commit()
	_meshes[key] = m
	return m

## Baum-Varianten für MultiMesh: 0 Laubbaum, 1 Nadelbaum, 2 Busch, 3 Birke.
static func tree(variant: int) -> ArrayMesh:
	var key := "tree%d" % variant
	if _meshes.has(key): return _meshes[key]
	var k := Kit.new()
	match variant:
		0:
			k.cyl(Vector3.ZERO, 0.35, 2.6, PAL.trunk, 6, 0.25)
			k.sphere(Vector3(0, 4.0, 0), 2.3, PAL.leaf, 9, 6, Vector3(1, 0.9, 1), 0.12, 1)
			k.sphere(Vector3(0.9, 5.2, 0.4), 1.5, PAL.leaf2, 8, 5, Vector3.ONE, 0.12, 2)
			k.sphere(Vector3(-0.8, 4.8, -0.6), 1.4, PAL.leaf.lightened(0.1), 8, 5, Vector3.ONE, 0.12, 3)
		1:
			k.cyl(Vector3.ZERO, 0.3, 1.6, PAL.trunk, 6, 0.22)
			for i in 3: k.cyl(Vector3(0, 1.4 + i * 1.6, 0), 2.2 - i * 0.55, 2.6, PAL.leaf3.lightened(i * 0.06), 9, 0.15)
		2:
			k.sphere(Vector3(0, 0.6, 0), 1.0, PAL.leaf2.darkened(0.1), 8, 5, Vector3(1.3, 0.75, 1.1), 0.15, 4)
			k.sphere(Vector3(0.7, 0.5, 0.3), 0.7, PAL.leaf2, 7, 5, Vector3.ONE, 0.15, 5)
		3:
			k.cyl(Vector3.ZERO, 0.18, 4.0, Color(0.92, 0.9, 0.86), 6, 0.12)
			k.sphere(Vector3(0, 4.6, 0), 1.4, PAL.leaf2.lightened(0.08), 8, 6, Vector3(1, 1.5, 1), 0.15, 6)
	var m := k.commit()
	_meshes[key] = m
	return m

## Wohnhaus (Varianten über seed): Grundkörper, Satteldach, Fenster, Tür, Schornstein.
static func house(seed: int) -> ArrayMesh:
	var key := "house%d" % (seed % 12)
	if _meshes.has(key): return _meshes[key]
	var r := RandomNumberGenerator.new(); r.seed = seed % 12
	var k := Kit.new()
	var walls := [Color(0.96, 0.92, 0.84), Color(0.98, 0.86, 0.70), Color(0.85, 0.90, 0.95), Color(0.96, 0.80, 0.76), Color(0.88, 0.94, 0.82)]
	var roofs := [Color(0.80, 0.33, 0.27), Color(0.35, 0.38, 0.45), Color(0.62, 0.36, 0.26), Color(0.30, 0.48, 0.55)]
	var w := r.randf_range(7, 10); var d := r.randf_range(6, 8); var h := r.randf_range(3.2, 6.4)
	var wc: Color = walls[r.randi() % walls.size()]; var rc: Color = roofs[r.randi() % roofs.size()]
	k.box(Vector3(0, 0.25, 0), Vector3(w + 0.6, 0.5, d + 0.6), PAL.concrete)
	k.box(Vector3(0, h / 2 + 0.5, 0), Vector3(w, h, d), wc)
	k.roof(Vector3(0, h + 0.5, 0), Vector3(w, r.randf_range(2.2, 3.4), d), rc, 0.0, 0.5)
	var floors := int(h / 3.0)
	for f in floors:
		for i in int(w / 2.6):
			var x := -w / 2 + 1.5 + i * 2.6
			for sz in [-1.0, 1.0]:
				k.box(Vector3(x, 0.5 + 1.6 + f * 3.0, sz * (d / 2 + 0.02)), Vector3(1.1, 1.2, 0.08), PAL.glass)
				k.box(Vector3(x, 0.5 + 0.95 + f * 3.0, sz * (d / 2 + 0.06)), Vector3(1.3, 0.12, 0.16), Color.WHITE)
	k.box(Vector3(w * 0.25, 1.6, d / 2 + 0.03), Vector3(1.1, 2.1, 0.1), PAL.wood)
	k.box(Vector3(-w * 0.25, h + 2.0, -d * 0.2), Vector3(0.7, 2.2, 0.7), Color(0.6, 0.35, 0.3))
	var m := k.commit()
	_meshes[key] = m
	return m

# --- Kenney-Modelle (CC0, assets/kenney) ---------------------------------------
const K := "res://assets/kenney/"
const KART := ["kart-oobi", "kart-oodi", "kart-ooli", "kart-oopi", "kart-oozi"]
const FORMULA := ["raceCarRed", "raceCarGreen", "raceCarOrange", "raceCarWhite"]
const CIVIL := ["sedan", "hatchback-sports", "suv", "taxi", "sedan-sports", "suv-luxury", "police"]
const HOUSES := ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p", "q", "r", "s", "t", "u"]
static var _scenes := {}
static var _bounds := {}

static func kscene(path: String) -> PackedScene:
	if not _scenes.has(path): _scenes[path] = load(K + path + ".glb")
	return _scenes[path]

static func _collect(n: Node, xf: Transform3D, acc: Array) -> void:
	var t := xf
	if n is Node3D: t = xf * (n as Node3D).transform
	if n is MeshInstance3D and n.mesh: acc.append(t * n.mesh.get_aabb())
	for c in n.get_children(): _collect(c, t, acc)

static func kbounds(path: String) -> AABB:
	if not _bounds.has(path):
		var s := kscene(path).instantiate()
		var acc := []; _collect(s, Transform3D(), acc)
		var a: AABB = acc[0]
		for b in acc: a = a.merge(b)
		s.free()
		_bounds[path] = a
	return _bounds[path]

## Kenney-Modell, auf Länge/Breite skaliert (größte waagerechte Kante = size), mittig, Boden y=0.
## yaw dreht das Modell (Kenney-Fahrzeuge schauen nach +Z → PI, damit vorne = -Z wie im Spiel).
static func kmodel(path: String, size: float, yaw := 0.0) -> Node3D:
	var a := kbounds(path)
	var s := size / maxf(a.size.x, a.size.z)
	var root := Node3D.new()
	var m := kscene(path).instantiate() as Node3D
	m.scale = Vector3.ONE * s
	m.position = -Vector3(a.position.x + a.size.x / 2, a.position.y, a.position.z + a.size.z / 2) * s
	var piv := Node3D.new(); piv.rotation.y = yaw
	piv.add_child(m); root.add_child(piv)
	return root

## Erstes Mesh eines Kenney-Modells (für MultiMesh, z. B. Bäume) + Skalierung auf Zielhöhe.
static func kmesh(path: String) -> Mesh:
	var key := "km" + path
	if _meshes.has(key): return _meshes[key]
	var s := kscene(path).instantiate()
	var found: Mesh = null
	var st := [s]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is MeshInstance3D and found == null: found = n.mesh
		st.append_array(n.get_children())
	s.free()
	_meshes[key] = found
	return found

static func race_model(cls: String, livery: int) -> Node3D:
	match cls:
		"kart": return kmodel("car-kit/" + KART[livery % KART.size()], 2.2, PI)
		"formula": return kmodel("racing-kit/" + FORMULA[livery % FORMULA.size()], 4.8, PI)
		"gt": return kmodel("car-kit/race", 4.7, PI)
	return kmodel("car-kit/race-future", 4.9, PI)

static func vehicle_model(kind: String, seed: int) -> Node3D:
	match kind:
		"van": return kmodel("car-kit/" + ["van", "delivery"][seed % 2], 5.2, PI)
		"truck": return kmodel("car-kit/truck", 7.5, PI)
		"transporter":
			var t := kmodel("car-kit/truck-flat", 8.5, PI)
			var rc := kmodel("car-kit/race", 4.2, PI); rc.position = Vector3(0, 1.45, 1.2); t.add_child(rc)
			return t
	return kmodel("car-kit/" + CIVIL[seed % CIVIL.size()], 2.7, PI)

static func livery_index(c1: String) -> int:
	return maxi(0, LIVERY.find(Color.from_string(c1, LIVERY[0])))

## Alle Meshes eines Kenney-Modells zu einem ArrayMesh (Kenney-Einheiten) – für MultiMesh.
static func kmerged(path: String) -> ArrayMesh:
	var key := "kx" + path
	if _meshes.has(key): return _meshes[key]
	var s := kscene(path).instantiate()
	var out := ArrayMesh.new()
	var st := [[s, Transform3D()]]
	while not st.is_empty():
		var it: Array = st.pop_back()
		var n: Node = it[0]
		var xf: Transform3D = it[1]
		if n is Node3D: xf = xf * (n as Node3D).transform
		if n is MeshInstance3D and n.mesh:
			var mi := n as MeshInstance3D
			var nb := xf.basis.inverse().transposed()
			for si in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(si)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for i in vs.size(): vs[i] = xf * vs[i]
				arr[Mesh.ARRAY_VERTEX] = vs
				if arr[Mesh.ARRAY_NORMAL] != null:
					var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
					for i in ns.size(): ns[i] = (nb * ns[i]).normalized()
					arr[Mesh.ARRAY_NORMAL] = ns
				arr[Mesh.ARRAY_TANGENT] = null
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				var m: Material = mi.get_surface_override_material(si)
				if m == null: m = mi.mesh.surface_get_material(si)
				if path.begins_with("nature-kit") and m is BaseMaterial3D: m = _natural(m)
				out.surface_set_material(out.get_surface_count() - 1, m)
		for c in n.get_children(): st.append([c, xf])
	s.free()
	_meshes[key] = out
	return out

static var _nat := {}
## Kenney-Natur-Farben (türkis) zu sattem Grün verschieben.
static func _natural(m: BaseMaterial3D) -> BaseMaterial3D:
	if _nat.has(m): return _nat[m]
	var c := m.albedo_color
	var out := m
	if c.s > 0.25 and c.h > 0.36 and c.h < 0.56:
		out = m.duplicate()
		var h := remap(c.h, 0.36, 0.56, 0.22, 0.33)
		out.albedo_color = Color.from_hsv(h, minf(c.s * 1.0, 0.7), c.v * 0.9)
	elif (c.h > 0.68 or c.h < 0.03) and c.s < 0.45 and c.s > 0.05:
		out = m.duplicate()
		out.albedo_color = Color.from_hsv(0.07, clampf(c.s + 0.15, 0.25, 0.5), c.v * 0.85)
	_nat[m] = out
	return out
