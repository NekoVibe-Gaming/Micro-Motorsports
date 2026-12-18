class_name CustomizableCar
extends Node3D
## Modulares Kart: Marker3D-Anbaupunkte, Teile-Meshes werden bei CarSetup.changed live getauscht. Vorne = -Z.
@export var setup: CarSetup:
	set(v):
		if setup and setup.changed.is_connected(rebuild): setup.changed.disconnect(rebuild)
		setup = v
		if setup: setup.changed.connect(rebuild)
		if is_inside_tree(): rebuild()
var body: Node3D ## Drift-Pivot (Chassis dreht sich darin ein)
var _mounts := {}
var _parts_root: Node3D
var _sig := ""

const MOUNTS := {"EngineMount": Vector3(0, 0.22, 0.62), "WheelFL": Vector3(-0.52, 0.0, -0.58), "WheelFR": Vector3(0.52, 0.0, -0.58),
	"WheelRL": Vector3(-0.56, 0.0, 0.58), "WheelRR": Vector3(0.56, 0.0, 0.58), "SpoilerMount": Vector3(0, 0.5, 0.92)}
## Anbaupunkte je Klasse (Rallye/GT: Motor = Hutzen auf der Haube). Radgröße [vorne, hinten].
const CLASS_MOUNTS := {
	"rally": {"EngineMount": Vector3(0, 0.72, -0.95), "WheelFL": Vector3(-0.72, 0.0, -1.0), "WheelFR": Vector3(0.72, 0.0, -1.0),
		"WheelRL": Vector3(-0.72, 0.0, 1.0), "WheelRR": Vector3(0.72, 0.0, 1.0), "SpoilerMount": Vector3(0, 1.18, 1.3)},
	"gt": {"EngineMount": Vector3(0, 0.6, -1.15), "WheelFL": Vector3(-0.82, 0.0, -1.3), "WheelFR": Vector3(0.82, 0.0, -1.3),
		"WheelRL": Vector3(-0.84, 0.0, 1.3), "WheelRR": Vector3(0.84, 0.0, 1.3), "SpoilerMount": Vector3(0, 0.82, 1.85)},
}
const WHEEL := {"kart": [0.36, 0.42], "rally": [0.66, 0.66], "gt": [0.7, 0.74]}

func _ready() -> void:
	body = Node3D.new(); body.name = "Body"; add_child(body)
	for n in MOUNTS:
		var m := Marker3D.new(); m.name = n; m.position = MOUNTS[n]; body.add_child(m); _mounts[n] = m
	_parts_root = Node3D.new(); body.add_child(_parts_root)
	rebuild()

## Darstellungsmaßstab in der Welt (Karts größer für Lesbarkeit).
static func view_scale(cls: String) -> float:
	return 1.5 if cls == "kart" else 1.0

func mount(n: String) -> Marker3D:
	return _mounts[n]

func rebuild() -> void:
	if setup == null or body == null: return
	var sig := "%s|%s|" % [setup.livery.to_html(), setup.car_class]
	for s in 4: sig += (setup.part(s).id if setup.part(s) else "-") + ","
	if sig == _sig: return # nur Verschleiß geändert
	_sig = sig
	for c in _parts_root.get_children(): c.free()
	for n in _mounts:
		for c in _mounts[n].get_children(): c.free()
	var cm: Dictionary = CLASS_MOUNTS.get(setup.car_class, MOUNTS)
	for n in _mounts: _mounts[n].position = cm[n]
	var ch := setup.part(CarPartData.Slot.CHASSIS)
	var lower := 0.035 * (ch.tier if ch else 0)
	body.position.y = -lower
	var pods := ch.tint if ch and ch.tier > 0 else setup.livery
	var bm := _chassis_mesh(setup.livery, pods) if setup.car_class == "kart" else _car_mesh(setup.car_class, setup.livery, pods)
	Art.mesh_node(_parts_root, bm, Vector3.ZERO, 0.0, Art.paint())
	_engine(setup.part(CarPartData.Slot.ENGINE))
	_wheels(setup.part(CarPartData.Slot.TIRES), lower)
	_spoiler(setup.part(CarPartData.Slot.SPOILER))

static func _chassis_mesh(c1: Color, pods: Color) -> ArrayMesh:
	var key := "kart%s%s" % [c1.to_html(), pods.to_html()]
	if Art._meshes.has(key): return Art._meshes[key]
	var k := Kit.new(); var d: Color = Art.PAL.dark
	k.bbox(Vector3(0, 0.12, 0), Vector3(0.9, 0.06, 1.75), d, 0.03) # Bodenplatte
	k.bbox(Vector3(0, 0.2, -0.82), Vector3(0.95, 0.16, 0.22), c1, 0.06) # Frontspoiler
	k.bbox(Vector3(0, 0.26, -0.5), Vector3(0.42, 0.2, 0.5), c1, 0.08) # Nase
	for sx in [-1.0, 1.0]: k.bbox(Vector3(sx * 0.42, 0.22, 0.05), Vector3(0.16, 0.16, 0.75), pods, 0.06) # Seitenkästen
	k.bbox(Vector3(0, 0.2, 0.9), Vector3(1.0, 0.12, 0.12), d, 0.04) # Heckstoßfänger
	k.bbox(Vector3(0, 0.34, 0.22), Vector3(0.4, 0.34, 0.34), d, 0.08) # Sitz
	k.bbox(Vector3(0, 0.58, 0.18), Vector3(0.34, 0.34, 0.26), c1.darkened(0.35), 0.1) # Fahrer
	k.sphere(Vector3(0, 0.86, 0.14), 0.15, Color(0.96, 0.96, 0.96), 10, 8)
	k.box(Vector3(0, 0.86, 0.01), Vector3(0.2, 0.07, 0.04), Color(0.1, 0.12, 0.16)) # Visier
	k.cyl(Vector3(0, 0.5, -0.16), 0.11, 0.03, d, 10) # Lenkrad
	var m := k.commit(); Art._meshes[key] = m
	return m

## Rallye (Kompakter mit Dachlicht, Schmutzfänger) / GT (flach, breit, Splitter). Vorne = -Z.
static func _car_mesh(cls: String, c1: Color, accent: Color) -> ArrayMesh:
	var key := "car%s%s%s" % [cls, c1.to_html(), accent.to_html()]
	if Art._meshes.has(key): return Art._meshes[key]
	var k := Kit.new(); var d: Color = Art.PAL.dark; var g: Color = Art.PAL.glass
	if cls == "rally":
		k.bbox(Vector3(0, 0.5, 0), Vector3(1.62, 0.56, 3.3), c1, 0.18)
		k.bbox(Vector3(0, 0.95, 0.25), Vector3(1.42, 0.5, 1.8), g, 0.14)
		k.bbox(Vector3(0, 1.22, 0.25), Vector3(1.36, 0.06, 1.6), c1, 0.03)
		k.box(Vector3(0, 0.52, 0), Vector3(1.64, 0.14, 3.0), accent) # Seitenstreifen
		k.box(Vector3(0, 0.6, -1.66), Vector3(1.4, 0.18, 0.05), d) # Kühlergrill
		for x in [-0.5, -0.17, 0.17, 0.5]: k.cyl(Vector3(x, 1.26, -0.5), 0.09, 0.1, Color(1, 0.95, 0.7), 8) # Dachscheinwerfer
		for sx in [-1.0, 1.0]: k.box(Vector3(sx * 0.72, 0.28, 1.35), Vector3(0.3, 0.3, 0.04), d) # Schmutzfänger
		k.box(Vector3(0, 0.98, -0.66), Vector3(1.1, 0.24, 0.05), Color(0.95, 0.95, 0.95)) # Startnummer-Feld
	else:
		k.bbox(Vector3(0, 0.42, 0), Vector3(1.86, 0.48, 4.1), c1, 0.2)
		k.bbox(Vector3(0, 0.75, 0.25), Vector3(1.3, 0.38, 1.7), g, 0.16)
		k.box(Vector3(0, 0.2, -2.1), Vector3(1.9, 0.06, 0.4), d) # Splitter
		k.box(Vector3(0, 0.44, 0), Vector3(1.88, 0.1, 3.6), accent) # Streifen
		for sx in [-1.0, 1.0]: k.box(Vector3(sx * 0.94, 0.42, 0.6), Vector3(0.06, 0.22, 0.7), d) # Seitenlufteinlass
		k.box(Vector3(0, 0.64, -1.0), Vector3(0.35, 0.02, 1.5), Color(0.96, 0.96, 0.96)) # Mittelstreifen
	var m := k.commit(); Art._meshes[key] = m
	return m

func _engine(p: CarPartData) -> void:
	if p == null: return
	if setup.car_class != "kart":
		if p.tier == 0: return
		var hk := Kit.new()
		hk.bbox(Vector3(0, 0.04, 0), Vector3(0.5 + 0.1 * p.tier, 0.12 + 0.05 * p.tier, 0.7), p.tint, 0.04) # Hutze
		hk.box(Vector3(0, 0.08 + 0.025 * p.tier, -0.36), Vector3(0.4, 0.08, 0.03), Color(0.1, 0.1, 0.11))
		Art.mesh_node(mount("EngineMount"), hk.commit(), Vector3.ZERO, 0.0, Art.paint())
		return
	var t := p.tier; var s := 1.0 + 0.22 * t
	var k := Kit.new()
	k.bbox(Vector3(0, 0.1 * s, 0), Vector3(0.34, 0.24, 0.28) * s, p.tint, 0.05)
	k.cyl(Vector3(0.12 * s, 0.24 * s, 0.05), 0.04, 0.14 + 0.05 * t, Color(0.75, 0.75, 0.78), 8) # Zylinder
	k.cyl(Vector3(-0.2 * s, 0.08, 0.1), 0.035 + 0.01 * t, 0.06, Color(0.3, 0.3, 0.32), 8) # Auspuff
	if t >= 1: k.bbox(Vector3(0, 0.26 * s, -0.06), Vector3(0.2, 0.08, 0.12), Color(0.15, 0.15, 0.17), 0.03) # Luftfilter
	if t >= 2: for x in [-0.08, 0.08]: k.cyl(Vector3(x, 0.3 * s, 0.08), 0.03, 0.12, Color(0.85, 0.85, 0.88), 8) # Ansaugtrichter
	Art.mesh_node(mount("EngineMount"), k.commit(), Vector3.ZERO, 0.0, Art.paint())

func _wheels(p: CarPartData, lower: float) -> void:
	var path := p.model if p and p.model != "" else "car-kit/wheel-default"
	var t := p.tier if p else 0
	for n: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var rear: bool = n.begins_with("WheelR")
		var ws: Array = WHEEL.get(setup.car_class, WHEEL.kart)
		var d: float = (ws[1] if rear else ws[0]) * (1.0 + 0.06 * t)
		var w := Art.kmodel(path, d, 0.0 if n.ends_with("R") else PI)
		w.position.y = lower # Räder bleiben am Boden
		mount(n).add_child(w)

func _spoiler(p: CarPartData) -> void:
	if p == null or p.tier == 0: return
	var k := Kit.new(); var t := p.tier
	var w := (0.9 if setup.car_class == "kart" else 1.5) + 0.3 * t; var h := 0.12 + 0.14 * t
	for x in [-0.2, 0.2]: k.box(Vector3(x, h * 0.5, 0), Vector3(0.04, h, 0.08), Color(0.2, 0.2, 0.22))
	k.bbox(Vector3(0, h, 0.02), Vector3(w, 0.04, 0.26 + 0.06 * t), p.tint, 0.015)
	if t >= 2: for x in [-w / 2, w / 2]: k.box(Vector3(x, h + 0.04, 0.02), Vector3(0.03, 0.18, 0.34), setup.livery)
	Art.mesh_node(mount("SpoilerMount"), k.commit(), Vector3.ZERO, 0.0, Art.paint())
