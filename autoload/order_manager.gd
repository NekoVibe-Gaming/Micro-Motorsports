extends Node
## Aufträge: {to: Node, cargo: String, amount, sent, delivered, deadline: int (Tag), reward}
signal changed
var orders: Array[Dictionary] = []
var done := 0 # erfüllte Aufträge (Telemetrie)
var expired := 0

func _ready() -> void:
	GameClock.day_passed.connect(_on_day)

func create(to: Node, cargo: String, amount: int, days: int, reward: int) -> void:
	orders.append({"to": to, "cargo": cargo, "amount": amount, "sent": 0, "delivered": 0,
		"deadline": GameClock.day + days, "reward": reward})
	changed.emit()

func has_open(to: Node, cargo: String) -> bool:
	return orders.any(func(o): return o.to == to and o.cargo == cargo)

## Offene, noch nicht vollständig versendete Aufträge für eine Fracht (älteste zuerst).
func pending(cargo: String) -> Array:
	return orders.filter(func(o): return o.cargo == cargo and o.sent < o.amount)

func deliver(o: Dictionary) -> void:
	if not orders.has(o):
		return # abgelaufen
	o.delivered += 1
	if o.delivered >= o.amount:
		orders.erase(o); done += 1
		Economy.add(o.reward, 5)
	changed.emit()

func days_left(o: Dictionary) -> int:
	return o.deadline - GameClock.day

func _on_day(day: int) -> void:
	for o in orders.duplicate():
		if day > o.deadline:
			orders.erase(o); expired += 1
			Economy.add(-o.reward / 4, -3)
	changed.emit()
