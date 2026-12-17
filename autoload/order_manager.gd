extends Node
## Aufträge: {to: Node, cargo: String, amount, sent, delivered, deadline: int (Tag), reward, rep, buffer, q}
## buffer = interne Nachschub-Aufträge (Depot/Tuner): ohne Belohnung/Strafe, niedrige Priorität.
const QUALITY_BONUS := 0.6 # Belohnung × (1 + 0.6 × (Qualität-1)), Tuning = Qualität 2
signal changed
signal delivered(o: Dictionary) # Auftrag vollständig erfüllt
var orders: Array[Dictionary] = []
var done := 0 # erfüllte Aufträge (Telemetrie)
var expired := 0

func _ready() -> void:
	GameClock.day_passed.connect(_on_day)

func create(to: Node, cargo: String, amount: int, days: int, reward: int, rep := 2, buffer := false) -> void:
	orders.append({"to": to, "cargo": cargo, "amount": amount, "sent": 0, "delivered": 0,
		"deadline": GameClock.day + days, "reward": reward, "rep": rep, "buffer": buffer, "q": 1})
	changed.emit()

func has_open(to: Node, cargo: String) -> bool:
	return orders.any(func(o): return o.to == to and o.cargo == cargo)

## Offene, noch nicht vollständig versendete Aufträge für eine Fracht (älteste zuerst).
func pending(cargo: String) -> Array:
	return orders.filter(func(o): return o.cargo == cargo and o.sent < o.amount)

func deliver(o: Dictionary, q := 1) -> void:
	if not orders.has(o):
		return # abgelaufen
	o.delivered += 1; o.q = maxi(o.q, q)
	if o.delivered >= o.amount:
		orders.erase(o)
		delivered.emit(o)
		if not o.buffer:
			done += 1
			Economy.add(int(o.reward * (1.0 + QUALITY_BONUS * (o.q - 1))), o.rep * o.q)
	changed.emit()

func days_left(o: Dictionary) -> int:
	return o.deadline - GameClock.day

func _on_day(day: int) -> void:
	for o in orders.duplicate():
		if day > o.deadline:
			orders.erase(o)
			if o.buffer: continue
			expired += 1
			Economy.add(-o.reward / 4, -3)
	changed.emit()
