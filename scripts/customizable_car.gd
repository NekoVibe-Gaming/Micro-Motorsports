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

func _ready() -> void:
	body = Node3D.new(); body.name = "Body"; add_child(body)
	for n in MOUNTS:
		var m := Marker3D.new(); m.name = n; m.position = MOUNTS[n]; body.add_child(m); _mounts[n] = m
	_parts_root = Node3D.new(); body.add_child(_parts_root)
	rebuild()

func mount(n: String) -> Marker3D:
	return _mounts[n]

func rebuild() -> void:
	if setup == null or body == null: return
	var sig := "%s|" % setup.livery.to_html()
	for s in 4: sig += (setup.part(s).id if setup.part(s) else "-") + ","
	if sig == _sig: return # nur Verschleiß geändert
	_sig = sig
	for c in _parts_root.get_children(): c.free()
	for n in _mounts:
		for c in _mounts[n].get_children(): c.free()
	var ch := setup.part(CarPartData.Slot.CHASSIS)
	var lower := 0.035 * (ch.tier if ch else 0)
	body.position.y = -lower
	Art.mesh_node(_parts_root, _chassis_mesh(setup.livery, ch.tint if ch and ch.tier > 0 else setup.livery), Vector3.ZERO, 0.0, Art.paint())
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

func _engine(p: CarPartData) -> void:
	if p == null: return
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
		var d := (0.36 if not rear else 0.42) * (1.0 + 0.06 * t)
		var w := Art.kmodel(path, d, 0.0 if n.ends_with("R") else PI)
		w.position.y = lower # Räder bleiben am Boden
		mount(n).add_child(w)

func _spoiler(p: CarPartData) -> void:
	if p == null or p.tier == 0: return
	var k := Kit.new(); var t := p.tier
	var w := 0.9 + 0.3 * t; var h := 0.12 + 0.14 * t
	for x in [-0.2, 0.2]: k.box(Vector3(x, h * 0.5, 0), Vector3(0.04, h, 0.08), Color(0.2, 0.2, 0.22))
	k.bbox(Vector3(0, h, 0.02), Vector3(w, 0.04, 0.26 + 0.06 * t), p.tint, 0.015)
	if t >= 2: for x in [-w / 2, w / 2]: k.box(Vector3(x, h + 0.04, 0.02), Vector3(0.03, 0.18, 0.34), setup.livery)
	Art.mesh_node(mount("SpoilerMount"), k.commit(), Vector3.ZERO, 0.0, Art.paint())
