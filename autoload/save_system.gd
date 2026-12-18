extends Node
## Spielstand v5 (0.11): Straßennetz, Firma (Gebäude, Autos, Fahrer, Kalender), Uhr, Geld, Häuser.
signal saved
const PATH := "user://save.json"
const VERSION := 5
var pending := {} # wird von main.gd beim Aufbau angewendet
var started := false

func has_save(path := PATH) -> bool:
	return FileAccess.file_exists(path)

func snapshot(main: Node) -> Dictionary:
	return {"v": VERSION, "day": GameClock.day, "t": GameClock._t, "money": Economy.money, "roads": Roads.snapshot(),
		"company": Company.snapshot(), "houses": main.houses, "city_nodes": Company.city_nodes}

func save_game(main: Node, path := PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(snapshot(main)))
	saved.emit()
	return true

func load_into_pending(path := PATH) -> bool:
	if not has_save(path): return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary) or int(d.get("v", 0)) != VERSION: return false
	GameClock.day = int(d.day); GameClock._t = float(d.t)
	Economy.money = int(d.money)
	pending = d
	return true
