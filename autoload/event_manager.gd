extends Node
## Wochenende: Sa/So Zuschauer-Rush (Städte → Strecke). Wochenwechsel: simuliertes Rennen je Strecke + Wochenbericht.
## M7 (Tier 5): Rennserie mit Kalender (eine Strecke pro Woche zählt), Meisterschaftspunkte, Sponsoren, Streckenmiete.
signal race_finished(report: Dictionary)
signal week_finished(summary: Dictionary)
const POINTS := [10, 6, 4, 3, 2, 1]
const SERIES_FEE := 20000 # Saison-Startgebühr
const SERIES_FANS := 1.5 # Ticket-Faktor am Serien-Wochenende
const SPONSOR_BASE := 1500 # €/Woche während Serie, + Ruf × SPONSOR_REP
const SPONSOR_REP := 2
const RENT := 1500 # €/Woche × Bewertung je eigener Strecke mit Layout
const CHAMP_PRIZE := [60000, 30000, 15000] # Meisterschaft P1–P3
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
var last_week := {}
## Serie: {calendar: [Streckennamen], round: int, season: int, points: {Team: Punkte}} – leer = keine Serie
var series := {}
var season := 0 # gestartete Saisons

func _ready() -> void:
	GameClock.week_passed.connect(_on_week)

func is_weekend(day: int = GameClock.day) -> bool:
	return day % 7 >= 5

func _on_week(week: int) -> void:
	var upkeep: int = TrafficSim.edges.size() * UPKEEP_TILE + TrafficSim.wide.size() * UPKEEP_TILE + (TrafficSim.roundabouts.size() + TrafficSim.lights.size()) * UPKEEP_RB
	var rent_sum := 0
	for c in get_tree().get_nodes_in_group("circuit"): rent_sum += rent(c)
	var sponsor := SPONSOR_BASE + Economy.reputation * SPONSOR_REP if not series.is_empty() else 0
	Economy.add(rent_sum + sponsor - upkeep)
	var races := []
	var round_track := series_track()
	for t in get_tree().get_nodes_in_group("track"):
		races.append(race(t, week, t.name == round_track))
	var champ := _series_round(races) if round_track != "" else ""
	last_week = {"week": week, "races": races, "upkeep": upkeep, "rent": rent_sum, "sponsor": sponsor, "series": champ}
	week_finished.emit(last_week)

func rent(c: Node) -> int:
	return int(RENT * c.rating)

## Serie planen: Kalender aus Streckennamen (2–8 Runden, mind. eine eigene Strecke). Kostet Startgebühr.
func start_series(calendar: Array) -> bool:
	if not Progress.has("series") or not series.is_empty() or calendar.size() < 2 or calendar.size() > 8 or not Economy.can_pay(SERIES_FEE): return false
	var main := get_tree().current_scene
	if not calendar.all(func(n): return main.get_node_or_null(NodePath(n)) != null and main.get_node(NodePath(n)).is_in_group("track")): return false
	if not calendar.any(func(n): return main.get_node(NodePath(n)).own): return false
	Economy.add(-SERIES_FEE)
	season += 1
	series = {"calendar": calendar, "round": 0, "season": season, "points": {}}
	return true

func series_track() -> String:
	return "" if series.is_empty() else series.calendar[series.round]

## Punkte der Serienrunde vergeben; nach letzter Runde Meister küren, Preisgeld, Serie endet (neu planen).
func _series_round(races: Array) -> String:
	var r: Dictionary = races.filter(func(x): return x.series)[0] if races.any(func(x): return x.series) else {}
	if r.is_empty(): return ""
	for i in mini(r.order.size(), POINTS.size()):
		var team: String = "Du" if r.order[i] == "player" else r.order[i]
		series.points[team] = series.points.get(team, 0) + POINTS[i]
	series.round += 1
	if series.round < series.calendar.size(): return ""
	var table := standings()
	var pos := table.find_custom(func(e): return e[0] == "Du")
	var txt := tr("Meister: %s") % Loc.n(table[0][0])
	if pos >= 0 and pos < CHAMP_PRIZE.size():
		Economy.add(CHAMP_PRIZE[pos], 60 - pos * 20); txt += tr(" · Du P%d (+%d €)") % [pos + 1, CHAMP_PRIZE[pos]]
	series = {}
	return txt

func standings() -> Array:
	if series.is_empty(): return []
	var t := []
	for k in series.points: t.append([k, series.points[k]])
	t.sort_custom(func(a, b): return a[1] > b[1])
	return t

## Pace: eigene Wagen profitieren von Ruf, KI zufällig. Preisgeld nach Platz, Tickets nach Fans.
func race(track: Node, week: int, in_series := false) -> Dictionary:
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
	var tickets: int = int(track.fans * TICKET * track.ticket_mult * (SERIES_FANS if in_series else 1.0))
	Economy.add(prize + tickets, rep)
	if places.size() > 0:
		player_races += 1
		if Progress.has("team"): Progress.team_races += 1
	var order := []
	for f in field: order.append("player" if f.player else f.name)
	last_report = {"series": in_series, "order": order, "week": week, "track": track.name, "event": track.event, "tuned": track.quality_sum - n, "fans": track.fans, "tickets": tickets,
		"prize": prize, "rep": rep, "places": places, "winner": field[0].name}
	track.entries = 0; track.fans = 0; track.quality_sum = 0
	race_finished.emit(last_report)
	return last_report

func report_text() -> String:
	if last_report.is_empty():
		return "Noch kein Rennen"
	var r := last_report
	var pl: String = ", ".join(r.places.map(func(p): return "P%d" % p)) if r.places.size() > 0 else "kein Starter"
	return tr("Woche %d · %s: %s · Sieger %s · Fans %d (%d €) · Preisgeld %d € · Ruf %+d") % [r.week, Loc.n(r.track), pl, Loc.n(r.winner), r.fans, r.tickets, r.prize, r.rep]

## Mehrzeiliger Wochenbericht über alle Strecken (HUD).
func week_text() -> String:
	if last_week.is_empty(): return "Noch kein Rennen"
	var w := last_week
	var t := tr("Woche %d\n") % w.week
	for r in w.races:
		var pl: String = ", ".join(r.places.map(func(p): return "P%d" % p)) if r.places.size() > 0 else "–"
		t += tr("%s%s (%s): %s · Sieger %s · Fans %d → %d € · Preisgeld %d € · Ruf %+d\n") % ["★ " if r.series else "", Loc.n(r.track), tr(r.event), pl, Loc.n(r.winner), r.fans, r.tickets, r.prize, r.rep]
	t += tr("Straßenunterhalt: -%d €") % w.upkeep
	if w.rent > 0: t += tr(" · Streckenmiete: +%d €") % w.rent
	if w.sponsor > 0: t += tr(" · Sponsoren: +%d €") % w.sponsor
	if not series.is_empty(): t += tr("\nSerie Saison %d · Runde %d/%d · %s") % [series.season, series.round, series.calendar.size(), ", ".join(standings().slice(0, 3).map(func(e): return "%s %d" % [Loc.n(e[0]), e[1]]))]
	if w.series != "": t += "\n" + w.series
	return t
