class_name PartsDB
## Lädt alle CarPartData aus res://data/parts (auch im Export: .remap).
static var _all: Array[CarPartData] = []

static func all() -> Array[CarPartData]:
	if _all.is_empty():
		for f in DirAccess.get_files_at("res://data/parts"):
			f = f.trim_suffix(".remap")
			if f.ends_with(".tres"): _all.append(load("res://data/parts/" + f))
		_all.sort_custom(func(a, b): return a.slot < b.slot or (a.slot == b.slot and a.tier < b.tier))
	return _all

static func get_part(id: String) -> CarPartData:
	for p in all():
		if p.id == id: return p
	return null

static func for_slot(slot: int) -> Array:
	return all().filter(func(p): return p.slot == slot)

static func stock_setup(name: String, livery: Color) -> CarSetup:
	var c := CarSetup.new(); c.car_name = name; c.livery = livery
	for s in 4: c.install(for_slot(s)[0])
	return c
