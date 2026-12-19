class_name KartFactory
extends RefCounted
## Starter-Kart als ModularVehicle aus dem Blender-.glb + Teile-Katalog Tier 1 (Motor, Reifen, Spoiler).
## Varianten nutzen die Starter-Meshes mit Skalierung + Material-Tints, bis eigene Blender-Varianten existieren.

const KART_GLB := "res://assets/models/karts/starter/kart_starter_assembled.glb"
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
	var E := PartResource.Category.ENGINE
	var T := PartResource.Category.TIRES
	var A := PartResource.Category.AERO
	_catalog = [
		_part(&"engine_starter", "Starter 6 PS", E, 0, {}, engine_mesh, Vector3.ONE, {}),
		_part(&"engine_sport", "Sport 9 PS", E, 450, {&"top_speed": 8.0, &"acceleration": 1.5, &"weight": 3.0},
			engine_mesh, Vector3(1.12, 1.12, 1.12), {"Engine": Color("d8432b")}),
		_part(&"engine_racing", "Racing 13 PS", E, 1200, {&"top_speed": 16.0, &"acceleration": 3.0, &"weight": 7.0},
			engine_mesh, Vector3(1.25, 1.25, 1.25), {"Engine": Color("f2c230"), "Exhaust": Color("3a3a3a")}),
		_part(&"tires_standard", "Serie", T, 0, {}, null, Vector3.ONE, {}),
		_part(&"tires_soft", "Soft", T, 300, {&"cornering_grip": 0.12, &"braking": 1.0, &"top_speed": -1.0},
			null, Vector3(1.2, 1.03, 1.03), {"Rim": Color("f2c230")}),
		_part(&"tires_slick", "Slicks breit", T, 700, {&"cornering_grip": 0.24, &"braking": 2.0, &"top_speed": -2.0},
			null, Vector3(1.5, 1.06, 1.06), {"Rim": Color("e8e8e8"), "Tire": Color("1b1b1d")}),
		_part(&"aero_none", "Ohne Spoiler", A, 0, {&"top_speed": 3.0, &"cornering_grip": -0.08, &"weight": -2.0},
			null, Vector3.ONE, {}),
		_part(&"aero_starter", "Starter-Flügel", A, 0, {}, spoiler_mesh, Vector3.ONE, {}),
		_part(&"aero_big", "Großer Flügel", A, 600, {&"cornering_grip": 0.16, &"braking": 1.0, &"top_speed": -3.0},
			spoiler_mesh, Vector3(1.15, 1.6, 1.3), {"Accent": Color("1f6fd8")}),
	]
	return _catalog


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


## Baut ein Kart; config = {"parts": [ids], "color": Color} (gleiches Format wie Lobby-Konfig im MP).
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
	for id: StringName in config.get("parts", DEFAULT_LOADOUT):
		var p := find_part(id)
		if p:
			v.starting_parts.append(p)
	var paint := PartResource.new()
	paint.id = &"paint_custom"
	paint.category = PartResource.Category.PAINT
	paint.paint_color = config.get("color", Color("e8541a"))
	v.starting_parts.append(paint)
	return v


static func loadout_of(v: ModularVehicle) -> Array[StringName]:
	var ids: Array[StringName] = []
	for cat in SLOT_CATEGORIES:
		var p: PartResource = v.installed.get(cat)
		if p:
			ids.append(p.id)
	return ids
