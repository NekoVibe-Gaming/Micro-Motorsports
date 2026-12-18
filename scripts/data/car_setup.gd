class_name CarSetup
extends Resource
## Ein Fahrzeug: eingebaute Teile + Verschleiß je Slot. emit_changed() bei jeder Änderung.
const BASE := {"max_speed": 12.0, "acceleration": 4.0, "drift_grip": 7.0}
## Fahrzeugklassen: Basiswerte, Preis-/Ruhm-Faktor, Umbau (Kosten, Ruhm).
const CLASSES := {
	"kart": {"name": "Go-Kart", "base": {"max_speed": 12.0, "acceleration": 4.0, "drift_grip": 7.0}, "mult": 1.0, "cost": 0, "fame": 0},
	"rally": {"name": "Rallye", "base": {"max_speed": 15.5, "acceleration": 5.2, "drift_grip": 8.2}, "mult": 2.2, "cost": 6000, "fame": 90},
	"gt": {"name": "GT", "base": {"max_speed": 20.0, "acceleration": 6.8, "drift_grip": 9.6}, "mult": 4.0, "cost": 15000, "fame": 200},
}
const ORDER := ["kart", "rally", "gt"]
@export var car_class := "kart"
@export var car_name := "Kart #1"
@export var livery := Color(0.9, 0.2, 0.18)
@export var parts: Dictionary = {} ## Slot(int) -> CarPartData
var wear: Dictionary = {} ## Slot(int) -> float 0..1

func install(p: CarPartData) -> void:
	parts[p.slot] = p; wear[p.slot] = 0.0; emit_changed()

func part(slot: int) -> CarPartData:
	return parts.get(slot)

func condition() -> float:
	var w := 0.0
	for s in parts: w = maxf(w, wear.get(s, 0.0))
	return 1.0 - w

func broken() -> bool:
	return condition() <= 0.0

## Effektive Werte inkl. Verschleißabzug (bis −15 %).
func stats() -> Dictionary:
	var r: Dictionary = CLASSES[car_class].base.duplicate()
	var wr := 0.0
	for s in parts:
		var p: CarPartData = parts[s]
		r.max_speed += p.max_speed; r.acceleration += p.acceleration; r.drift_grip += p.drift_grip; wr += p.wear_rate
	var f := lerpf(0.85, 1.0, condition())
	r.max_speed *= f; r.acceleration *= f; r.drift_grip *= f
	r.wear_rate = wr / maxf(1.0, parts.size())
	return r

func add_wear(laps: int) -> void:
	for s in parts: wear[s] = clampf(wear.get(s, 0.0) + parts[s].wear_rate * laps, 0.0, 1.0)
	emit_changed()

## Slots mit Verschleiß ≥ Schwelle (Service nötig).
func worn_slots(th := 0.5) -> Array:
	return parts.keys().filter(func(s): return wear.get(s, 0.0) >= th)

func repair(slot: int) -> void:
	wear[slot] = 0.0; emit_changed()

func set_class(c: String) -> void:
	car_class = c
	for s in parts: wear[s] = 0.0
	emit_changed()

func class_name_de() -> String:
	return CLASSES[car_class].name

func snapshot() -> Dictionary:
	var p := {}
	for s in parts: p[str(s)] = parts[s].id
	return {"cls": car_class, "name": car_name, "livery": livery.to_html(), "parts": p, "wear": wear.duplicate()}

static func from_snapshot(d: Dictionary) -> CarSetup:
	var c := CarSetup.new(); c.car_name = d.name; c.livery = Color(d.livery); c.car_class = d.get("cls", "kart")
	for s in d.parts: c.parts[int(s)] = PartsDB.get_part(d.parts[s])
	for s in d.wear: c.wear[int(s)] = float(d.wear[s])
	return c
