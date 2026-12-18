extends Node
## Spielstand user://save.json: Geld, Ruhm, Straßen, Gebäude, Karts, Rekorde. Laden = Szene neu + Daten anwenden.
signal saved
const PATH := "user://save.json"
const VERSION := 13
var pending: Dictionary = {}

func save_game() -> void:
	var main := get_tree().current_scene
	if main == null or not main.has_method("snapshot"): return
	var d: Dictionary = main.snapshot(); d.v = VERSION
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(d)); f.close()
	EconomyManager.notify.emit("Gespeichert", "info")
	saved.emit()

func load_game() -> void:
	if not FileAccess.file_exists(PATH): EconomyManager.notify.emit("Kein Spielstand", "warn"); return
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not d is Dictionary or int(d.get("v", 0)) != VERSION: EconomyManager.notify.emit("Spielstand inkompatibel", "warn"); return
	pending = d
	get_tree().reload_current_scene()
