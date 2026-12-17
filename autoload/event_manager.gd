extends Node
## Wochenende: Sa/So Zuschauer-Rush (Städte → Strecke). Wochenwechsel: simuliertes Rennen + Wochenbericht.
signal race_finished(report: Dictionary)
const FIELD := 8
const PRIZES := [1000, 600, 400, 250, 150, 100, 50, 25]
const TICKET := 15
const UPKEEP_TILE := 1 # € pro Straßenkachel und Woche
const UPKEEP_RB := 10
var rng := RandomNumberGenerator.new()
var last_report := {}
var player_races := 0 # Rennen mit eigenem Starter

func _ready() -> void:
	GameClock.week_passed.connect(_on_week)

func is_weekend(day: int = GameClock.day) -> bool:
	return day % 7 >= 5

func _on_week(week: int) -> void:
	for t in get_tree().get_nodes_in_group("track"):
		race(t, week)

## Pace: eigene Wagen profitieren von Ruf, KI zufällig. Preisgeld nach Platz, Tickets nach Fans.
func race(track: Node, week: int) -> Dictionary:
	var field := []
	var n := mini(track.entries, FIELD)
	for i in n:
		field.append({"name": "Team %d" % (i + 1), "player": true, "pace": 50.0 + minf(Economy.reputation * 0.1, 20.0) + rng.randf() * 40.0})
	for i in FIELD - n:
		field.append({"name": "KI %d" % (i + 1), "player": false, "pace": 45.0 + rng.randf() * 50.0})
	field.sort_custom(func(a, b): return a.pace > b.pace)
	var prize := 0
	var rep: int = track.fans / 10 - (2 if n == 0 else 0)
	var places := []
	for i in field.size():
		if field[i].player:
			prize += PRIZES[i]; rep += maxi(0, 3 - i); places.append(i + 1)
	var tickets: int = track.fans * TICKET
	var upkeep: int = TrafficSim.edges.size() * UPKEEP_TILE + TrafficSim.roundabouts.size() * UPKEEP_RB
	Economy.add(prize + tickets - upkeep, rep)
	if places.size() > 0: player_races += 1
	last_report = {"upkeep": upkeep, "week": week, "track": track.name, "fans": track.fans, "tickets": tickets,
		"prize": prize, "rep": rep, "places": places, "winner": field[0].name}
	track.entries = 0; track.fans = 0
	race_finished.emit(last_report)
	return last_report

func report_text() -> String:
	if last_report.is_empty():
		return "Noch kein Rennen"
	var r := last_report
	var pl: String = ", ".join(r.places.map(func(p): return "P%d" % p)) if r.places.size() > 0 else "kein Starter"
	return "Woche %d · %s: %s · Sieger %s · Fans %d (%d €) · Preisgeld %d € · Unterhalt -%d € · Ruf %+d" % [r.week, r.track, pl, r.winner, r.fans, r.tickets, r.prize, r.upkeep, r.rep]
