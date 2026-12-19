class_name RallyFactory
extends RefCounted
## Klasse 2: Rallye-/Bergrenn-Auto als ModularVehicle (tools/blender/rally_car.py) + Teilekatalog Serie / Schotter-Pro.
## Gleiche API wie KartFactory (catalog, find_part, parts_for, build, loadout_of), damit GarageUI/Lobby beide nutzen.

const CAR_GLB := "res://assets/models/cars/rally/rally_car_assembled.glb"
const DIR := "res://assets/models/cars/rally/"
const SLOT_CATEGORIES: Array[PartResource.Category] = KartFactory.SLOT_CATEGORIES
const DEFAULT_LOADOUT: Array[StringName] = [&"r_engine_std", &"r_tires_std", &"r_aero_std"]
const BASE_STATS: Dictionary[StringName, float] = {
	&"top_speed": 100.0, &"acceleration": 7.0, &"cornering_grip": 1.0, &"braking": 11.0, &"weight": 980.0}

static var _catalog: Array[PartResource] = []


static func catalog() -> Array[PartResource]:
	if not _catalog.is_empty():
		return _catalog
	var m := func(f: String) -> Mesh: return KartFactory._first_mesh(DIR + f)
	var E := PartResource.Category.ENGINE
	var T := PartResource.Category.TIRES
	var A := PartResource.Category.AERO
	_catalog = [
		_p(&"r_engine_std", "Sauger 1.6 L", E, 0, {}, m.call("rally_engine_std.glb")),
		_p(&"r_engine_turbo", "Turbo 2.0 L", E, 900, {&"top_speed": 18.0, &"acceleration": 2.5, &"weight": 25.0}, m.call("rally_engine_turbo.glb")),
		_p(&"r_tires_std", "Straßenreifen", T, 0, {}, null),
		_p(&"r_tires_gravel", "Schotter-Reifen", T, 600, {&"cornering_grip": 0.28, &"braking": 1.5, &"top_speed": -3.0}, m.call("rally_wheel_gravel.glb")),
		_p(&"r_aero_std", "Dachspoiler", A, 0, {}, m.call("rally_wing_std.glb")),
		_p(&"r_aero_bigwing", "Großer Heckflügel", A, 750, {&"cornering_grip": 0.14, &"braking": 0.8, &"top_speed": -4.0, &"weight": 8.0},
			m.call("rally_wing_big.glb")),
	]
	return _catalog


static func _p(id: StringName, label: String, cat: PartResource.Category, price: int, mods: Dictionary, mesh: Mesh) -> PartResource:
	var p := KartFactory._part(id, label, cat, price, mods, mesh, Vector3.ONE, {})
	p.vehicle_classes = ["rally"]
	return p


static func find_part(id: StringName) -> PartResource:
	for p in catalog():
		if p.id == id:
			return p
	return null


static func parts_for(cat: PartResource.Category) -> Array[PartResource]:
	return catalog().filter(func(p: PartResource) -> bool: return p.category == cat)


## config wie KartFactory.build: {"parts", "color", "suit", "helmet"}.
static func build(config: Dictionary = {}) -> ModularVehicle:
	var v := ModularVehicle.new()
	v.name = "RallyCar"
	v.vehicle_class = &"rally"
	v.base_stats = BASE_STATS.duplicate()
	v.max_lean_deg = 6.0
	var car := (load(CAR_GLB) as PackedScene).instantiate()
	v.add_child(car)
	for n in ["RallyEngine_Std", "RallyWing_Std"]:  # gebackene Serienteile -> Teile-System
		var baked := car.find_child(n, true, false)
		baked.get_parent().remove_child(baked)
		baked.free()
	for cat: PartResource.Category in [PartResource.Category.ENGINE, PartResource.Category.AERO]:
		var mk := Marker3D.new()
		mk.name = "Marker"
		car.find_child("Mount_" + PartResource.Category.keys()[cat], true, false).add_child(mk)
		v.mounts[cat] = mk
	for pos in ["FL", "FR", "RL", "RR"]:
		v.tire_mounts.append(car.find_child("Mount_TIRES_" + pos, true, false))
	v.paint_targets.append(car.find_child("Body", true, false))
	v.driver_node = car.find_child("Driver", true, false)
	for id: StringName in config.get("parts", DEFAULT_LOADOUT):
		var p := find_part(id)
		if p:
			v.starting_parts.append(p)
	var paint := PartResource.new()
	paint.id = &"paint_custom"
	paint.category = PartResource.Category.PAINT
	paint.paint_color = config.get("color", Color("1f6fd8"))
	v.starting_parts.append(paint)
	KartFactory.apply_driver_colors(v, config)
	return v


static func loadout_of(v: ModularVehicle) -> Array[StringName]:
	var ids: Array[StringName] = []
	for cat in SLOT_CATEGORIES:
		var p: PartResource = v.installed.get(cat)
		if p:
			ids.append(p.id)
	return ids
