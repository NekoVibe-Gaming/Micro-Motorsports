extends Node
## Kasse des Garage-Renn-Loops: Startgeld, Preisgeld P1–6, gekaufte Teile (gespeichert in user://career.cfg).

signal money_changed(money: int)
signal part_bought(id: StringName)

const START_MONEY := 500
const PRIZES: Array[int] = [400, 280, 200, 140, 100, 60]
const SAVE_PATH := "user://career.cfg"

var money: int = START_MONEY
var owned: Dictionary[StringName, bool] = {}
## false in Tests: nichts auf die Platte schreiben/lesen.
var persist: bool = true


func _ready() -> void:
	if persist:
		_load()


func reset() -> void:
	money = START_MONEY
	owned.clear()
	_save()
	money_changed.emit(money)


func owns(part: PartResource) -> bool:
	return part.price <= 0 or owned.has(part.id)


func can_afford(part: PartResource) -> bool:
	return owns(part) or money >= part.price


func buy(part: PartResource) -> bool:
	if owns(part):
		return true
	if money < part.price:
		return false
	money -= part.price
	owned[part.id] = true
	_save()
	part_bought.emit(part.id)
	money_changed.emit(money)
	return true


func prize_for(place: int) -> int:
	return PRIZES[place - 1] if place >= 1 and place <= PRIZES.size() else 0


func award_place(place: int) -> int:
	var p := prize_for(place)
	if p > 0:
		money += p
		_save()
		money_changed.emit(money)
	return p


func _save() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("career", "money", money)
	cfg.set_value("career", "owned", PackedStringArray(owned.keys()))
	cfg.save(SAVE_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	money = cfg.get_value("career", "money", START_MONEY)
	for id: String in cfg.get_value("career", "owned", PackedStringArray()):
		owned[StringName(id)] = true
