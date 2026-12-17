extends Node
const PATH := "user://save.json"
const VERSION := 1
func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"v": VERSION, "day": GameClock.day, "money": Economy.money, "rep": Economy.reputation}))
