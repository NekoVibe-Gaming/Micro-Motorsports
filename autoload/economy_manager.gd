extends Node
## Geld, Ruhm, Renn-Rang. Signale für HUD/Audio.
signal money_changed(money: int, delta: int)
signal fame_changed(fame: int)
signal rank_up(rank: int)
signal notify(text: String, kind: String) ## kind: info, ok, warn, cash, record
const RANKS := ["Hobby", "Regional", "National", "Profi", "Legende"]
const RANK_FAME := [0, 30, 90, 200, 400]
var money := 3000
var fame := 0

func reset() -> void:
	money = 3000; fame = 0; money_changed.emit(money, 0); fame_changed.emit(fame)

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
