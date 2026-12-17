extends Node
signal changed
var money := 2000
var reputation := 0
func reset() -> void:
	money = 2000; reputation = 0; changed.emit()
func add(m: int, r: int = 0) -> void:
	money += m; reputation += r; changed.emit()
func can_pay(m: int) -> bool:
	return money >= m
