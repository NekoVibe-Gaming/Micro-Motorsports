class_name KartFactory
extends RefCounted
## Starter-Kart als ModularVehicle aus dem Blender-.glb + Teile-Katalog: je Kategorie Standard (gratis) + Pro (kaufbar, eigenes Blender-Mesh).

const KART_GLB := "res://assets/models/karts/starter/kart_starter_assembled.glb"
## Pro-Stufe (tools/blender/kart_parts_pro.py)
const PRO_DIR := "res://assets/models/karts/starter/"
const SLOT_CATEGORIES: Array[PartResource.Category] = [
	PartResource.Category.ENGINE, PartResource.Category.TIRES, PartResource.Category.AERO]
const DEFAULT_LOADOUT: Array[StringName] = [&"engine_starter", &"tires_standard", &"aero_starter"]

static var _catalog: Array[PartResource] = []


static func catalog() -> Array[PartResource]:
	if not _catalog.is_empty():
		return _catalog
	var kart := (load(KART_GLB) as PackedScene).instantiate()
	var engine_mesh := (kart.find_child("KartEngine_Starter", true, false) as MeshInstance3D).mesh
	var spoiler_mesh := (kart.find_child("KartSpoiler_Starter", true, false) as MeshInstance3D).mesh
	kart.free()
	var pro := func(f: String) -> Mesh: return _first_mesh(PRO_DIR + f)
	var E := PartResource.Category.ENGINE
	var T := PartResource.Category.TIRES
	var A := PartResource.Category.AERO
	var slick := _part(&"tires_slick", "Slicks breit", T, 450, {&"cornering_grip": 0.24, &"braking": 2.0, &"top_speed": -2.0},
		pro.call("kart_wheel_front_pro.glb"), Vector3.ONE, {})
	slick.mesh_rear = pro.call("kart_wheel_rear_pro.glb")
	_catalog = [
		_part(&"engine_starter", "Serienmotor 6 PS", E, 0, {}, engine_mesh, Vector3.ONE, {}),
		_part(&"engine_twinturbo", "Twin-Turbo 14 PS", E, 650, {&"top_speed": 15.0, &"acceleration": 3.0, &"weight": 6.0},
			pro.call("kart_engine_pro.glb"), Vector3.ONE, {}),
		_part(&"tires_standard", "Serienreifen", T, 0, {}, null, Vector3.ONE, {}),
		slick,
		_part(&"aero_none", "Ohne Spoiler", A, 0, {&"top_speed": 3.0, &"cornering_grip": -0.08, &"weight": -2.0},
			null, Vector3.ONE, {}),
		_part(&"aero_starter", "Standard-Flügel", A, 0, {}, spoiler_mesh, Vector3.ONE, {}),
		_part(&"aero_carbon", "Carbon-Flügel", A, 550, {&"cornering_grip": 0.16, &"braking": 1.0, &"top_speed": -3.0},
			pro.call("kart_spoiler_pro.glb"), Vector3.ONE, {}),
	]
	return _catalog


static func _first_mesh(path: String) -> Mesh:
	var n := (load(path) as PackedScene).instantiate()
	var mi := n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var m := mi.mesh
	n.free()
	return m


static func _part(id: StringName, label: String, cat: PartResource.Category, price: int,
		mods: Dictionary, mesh: Mesh, scale: Vector3, tints: Dictionary) -> PartResource:
	var p := PartResource.new()
	p.id = id
	p.display_name = label
	p.category = cat
	p.price = price
	p.vehicle_classes = ["kart"]
	for k: StringName in mods:
		p.set(k, mods[k])
	p.mesh = mesh
	p.mesh_transform = Transform3D(Basis.from_scale(scale), Vector3.ZERO)
	p.tints.assign(tints)
	return p


static func find_part(id: StringName) -> PartResource:
	for p in catalog():
		if p.id == id:
			return p
	return null


static func parts_for(cat: PartResource.Category) -> Array[PartResource]:
	return catalog().filter(func(p: PartResource) -> bool: return p.category == cat)


## Baut ein Kart; config = {"parts": [ids], "color": Color, "suit": Color, "helmet": Color} (gleiches Format wie Lobby-Konfig im MP).
static func build(config: Dictionary = {}) -> ModularVehicle:
	var v := ModularVehicle.new()
	v.name = "Kart"
	var kart := (load(KART_GLB) as PackedScene).instantiate()
	v.add_child(kart)
	# Gebackene Starter-Teile entfernen, Mounts als Marker3D anlegen
	for n in ["KartEngine_Starter", "KartSpoiler_Starter"]:
		var baked := kart.find_child(n, true, false)
		baked.get_parent().remove_child(baked)
		baked.free()
	for cat: PartResource.Category in [PartResource.Category.ENGINE, PartResource.Category.AERO]:
		var m := Marker3D.new()
		m.name = "Marker"
		kart.find_child("Mount_" + PartResource.Category.keys()[cat], true, false).add_child(m)
		v.mounts[cat] = m
	for pos in ["FL", "FR", "RL", "RR"]:
		v.tire_mounts.append(kart.find_child("Mount_TIRES_" + pos, true, false))
	v.paint_targets.append(kart.find_child("Body", true, false))
	v.driver_node = kart.find_child("Driver", true, false)
	v.steering_wheel = kart.find_child("SteeringWheel", true, false)
	for id: StringName in config.get("parts", DEFAULT_LOADOUT):
		var p := find_part(id)
		if p:
			v.starting_parts.append(p)
	var paint := PartResource.new()
	paint.id = &"paint_custom"
	paint.category = PartResource.Category.PAINT
	paint.paint_color = config.get("color", Color("e8541a"))
	v.starting_parts.append(paint)
	apply_driver_colors(v, config)
	return v


## Fahrer-Farben aus der Konfig ("suit", "helmet") auf die Material-Slots Suit/Helmet legen.
static func apply_driver_colors(v: ModularVehicle, config: Dictionary) -> void:
	if v.driver_node == null:
		return
	var slots := {"Suit": config.get("suit"), "Helmet": config.get("helmet")}
	for mi: MeshInstance3D in v.driver_node.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(s)
			var c: Variant = slots.get(base.resource_name if base else "")
			if c is Color and base is StandardMaterial3D:
				var m := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
				m.albedo_color = c
				mi.set_surface_override_material(s, m)


static func loadout_of(v: ModularVehicle) -> Array[StringName]:
	var ids: Array[StringName] = []
	for cat in SLOT_CATEGORIES:
		var p: PartResource = v.installed.get(cat)
		if p:
			ids.append(p.id)
	return ids
