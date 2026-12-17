extends Node
## Wochenende: Sa/So Zuschauer-Rush (Städte → Strecke). Wochenwechsel: simuliertes Rennen + Wochenbericht.
signal race_finished(report: Dictionary)
const FIELD := 8
const PRIZES := [600, 350, 220, 140, 90, 60, 30, 15] # M6 gestrafft
const TICKET := 8
const TUNE_PACE := 12.0 # Pace je Qualitätsstufe über 1 (Tuning)
const TEAM_PACE := 3.0 # Pace je Team-Level (Tier 3)
const UPKEEP_TILE := 2 # € pro Straßenkachel und Woche (M6: 2)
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
	var bonus := minf(Economy.reputation * 0.05, 15.0) + Progress.team_level() * TEAM_PACE
	if n > 0: bonus += TUNE_PACE * (float(track.quality_sum) / track.entries - 1.0)
	for i in n:
		field.append({"name": "Team %d" % (i + 1), "player": true, "pace": 45.0 + bonus + rng.randf() * 40.0})
	for i in FIELD - n:
		field.append({"name": "KI %d" % (i + 1), "player": false, "pace": 45.0 + rng.randf() * 50.0})
	field.sort_custom(func(a, b): return a.pace > b.pace)
	var prize := 0
	var rep: int = track.fans / 20 - (2 if n == 0 else 0)
	var places := []
	for i in field.size():
		if field[i].player:
			prize += int(PRIZES[i] * track.prize_mult); rep += maxi(0, 2 - i); places.append(i + 1)
	var tickets: int = int(track.fans * TICKET * track.ticket_mult)
	var upkeep: int = 0
	if track == get_tree().get_first_node_in_group("track"): # Unterhalt einmal pro Woche
		upkeep = TrafficSim.edges.size() * UPKEEP_TILE + TrafficSim.wide.size() * UPKEEP_TILE + TrafficSim.roundabouts.size() * UPKEEP_RB
	Economy.add(prize + tickets - upkeep, rep)
	if places.size() > 0:
		player_races += 1
		if Progress.has("team"): Progress.team_races += 1
	last_report = {"upkeep": upkeep, "week": week, "track": track.name, "event": track.event, "tuned": track.quality_sum - n, "fans": track.fans, "tickets": tickets,
		"prize": prize, "rep": rep, "places": places, "winner": field[0].name}
	track.entries = 0; track.fans = 0; track.quality_sum = 0
	race_finished.emit(last_report)
	return last_report

func report_text() -> String:
	if last_report.is_empty():
		return "Noch kein Rennen"
	var r := last_report
	var pl: String = ", ".join(r.places.map(func(p): return "P%d" % p)) if r.places.size() > 0 else "kein Starter"
	return "Woche %d · %s: %s · Sieger %s · Fans %d (%d €) · Preisgeld %d € · Unterhalt -%d € · Ruf %+d" % [r.week, r.track, pl, r.winner, r.fans, r.tickets, r.prize, r.upkeep, r.rep]
