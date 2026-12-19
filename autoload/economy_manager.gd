extends Node
## Geld, Ruhm, Renn-Rang (Hauptspiel) + Kasse/Teilekauf des Garage-Prototyps (user://career.cfg). Signale für HUD/Audio.
signal money_changed(money: int, delta: int)
signal fame_changed(fame: int)
signal rank_up(rank: int)
signal notify(text: String, kind: String) ## kind: info, ok, warn, cash, record
signal part_bought(id: StringName)
const RANKS := ["Hobby", "Regional", "National", "Profi", "Legende"]
const RANK_FAME := [0, 30, 90, 200, 400]
const GAME_START_MONEY := 3000
const START_MONEY := 500 ## Garage-Prototyp
const PRIZES: Array[int] = [400, 280, 200, 140, 100, 60]
const SAVE_PATH := "user://career.cfg"
var money := GAME_START_MONEY
var fame := 0
var owned: Dictionary[StringName, bool] = {}
## false in Tests: nichts auf die Platte schreiben/lesen.
var persist: bool = true

## Hauptspiel: Neustart.
func reset() -> void:
	money = GAME_START_MONEY; fame = 0; money_changed.emit(money, 0); fame_changed.emit(fame)

## Garage-Prototyp: Karriere neu.
func reset_career() -> void:
	money = START_MONEY
	owned.clear()
	_save()
	money_changed.emit(money, 0)

## Garage-Prototyp: gespeicherte Karriere laden.
func load_career() -> void:
	if persist: _load()

func rank() -> int:
	var r := 0
	for i in RANK_FAME.size():
		if fame >= RANK_FAME[i]: r = i
	return r

func can_pay(m: int) -> bool:
	return money >= m

func pay(m: int) -> bool:
	if money < m: notify.emit("Zu wenig Geld", "warn"); return false
	money -= m; money_changed.emit(money, -m)
	return true

func earn(m: int) -> void:
	money += m; money_changed.emit(money, m)

func add_fame(f: int) -> void:
	var r := rank()
	fame += f; fame_changed.emit(fame)
	if rank() > r:
		rank_up.emit(rank()); notify.emit("Neuer Rang: " + RANKS[rank()], "record")

func owns(part: PartResource) -> bool:
	return part.price <= 0 or owned.has(part.id)

func can_afford(part: PartResource) -> bool:
	return owns(part) or money >= part.price

func buy(part: PartResource) -> bool:
	if owns(part): return true
	if money < part.price: return false
	money -= part.price
	owned[part.id] = true
	_save()
	part_bought.emit(part.id)
	money_changed.emit(money, -part.price)
	return true

func prize_for(place: int) -> int:
	return PRIZES[place - 1] if place >= 1 and place <= PRIZES.size() else 0

func award_place(place: int) -> int:
	var p := prize_for(place)
	if p > 0:
		money += p
		_save()
		money_changed.emit(money, p)
	return p

func _save() -> void:
	if not persist: return
	var cfg := ConfigFile.new()
	cfg.set_value("career", "money", money)
	cfg.set_value("career", "owned", PackedStringArray(owned.keys()))
	cfg.save(SAVE_PATH)

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK: return
	money = cfg.get_value("career", "money", START_MONEY)
	for id: String in cfg.get_value("career", "owned", PackedStringArray()):
		owned[StringName(id)] = true
