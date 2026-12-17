extends Node
## JSON-Spielstand, versioniert. Speichert Uhr, Geld/Ruf, Straßen, Kreisverkehre, Gebäude- und Auftragsstatus.
## Laden = Welt zurücksetzen, Szene neu laden, Daten in main._ready anwenden.
signal saved
const PATH := "user://save.json"
const VERSION := 4
var pending := {} # wird von main.gd nach dem Aufbau angewendet
var started := false # Titelmenü nur beim ersten Start

func _ready() -> void:
	GameClock.week_passed.connect(func(_w): save()) # Autosave

func has_save(path := PATH) -> bool:
	return FileAccess.file_exists(path)

func snapshot() -> Dictionary:
	var main := get_tree().current_scene
	var b := {}
	for n in get_tree().get_nodes_in_group("building"):
		b[n.name] = {"parts": n.parts, "cars": n.cars, "entries": n.entries, "fans": n.fans, "tuned": n.tuned, "quality_sum": n.quality_sum}
	return {"v": VERSION, "day": GameClock.day, "money": Economy.money, "rep": Economy.reputation, "races": EventManager.player_races,
		"tier": Progress.tier, "regions": Progress.regions, "placed": Progress.placed, "team": Progress.team_races,
		"layouts": Progress.layouts, "series": EventManager.series, "season": EventManager.season,
		"net": main.get_node("RoadBuilder").to_data() if main and main.has_node("RoadBuilder") else {},
		"buildings": b,
		"orders": OrderManager.orders.map(func(o): return {"to": String(o.to.name), "cargo": o.cargo, "amount": o.amount,
			"delivered": o.delivered, "deadline": o.deadline, "reward": o.reward, "rep": o.rep, "buffer": o.buffer, "q": o.q})}

func save(path := PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(snapshot()))
	f.close(); saved.emit()
	return true

## Liest Datei, setzt Welt zurück und lädt die Hauptszene neu.
func load_game(path := PATH) -> bool:
	if not has_save(path): return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary or int(d.get("v", 0)) < 2: return false
	reset_world()
	pending = d
	get_tree().reload_current_scene()
	return true

func new_game() -> void:
	reset_world(); pending = {}
	get_tree().reload_current_scene()

func reset_world() -> void:
	GameClock.reset(); Economy.reset(); Progress.reset(); TrafficSim.reset(); Fleet.reset(); OrderManager.orders.clear(); EventManager.player_races = 0
	EventManager.series = {}; EventManager.season = 0; EventManager.last_week = {}; EventManager.last_report = {}
	OrderManager.done = 0; OrderManager.expired = 0

## Fortschritt vor dem Gebäudeaufbau (main spawnt Regionen/platzierte Gebäude danach).
func apply_progress() -> void:
	if pending.is_empty(): return
	Progress.tier = int(pending.get("tier", 1)); Progress.team_races = int(pending.get("team", 0))
	Progress.layouts = {}
	for k in pending.get("layouts", {}): Progress.layouts[k] = pending.layouts[k].map(func(p): return [int(p[0]), int(p[1])])
	Progress.regions = Array(pending.get("regions", ["hills"])); Progress.placed = Array(pending.get("placed", [])).map(func(d): return [d[0], int(d[1]), int(d[2]), d[3]])

## Aufruf aus main._ready, nachdem Gebäude stehen.
func apply(main: Node) -> void:
	if pending.is_empty(): return
	var d := pending; pending = {}
	GameClock.day = int(d.day)
	main.get_node("RoadBuilder").from_data(d.get("net", {}))
	Economy.money = int(d.money); Economy.reputation = int(d.rep); EventManager.player_races = int(d.get("races", 0))
	EventManager.season = int(d.get("season", 0)); EventManager.series = {}
	var se: Dictionary = d.get("series", {})
	if not se.is_empty():
		var pts := {}
		for k in se.points: pts[k] = int(se.points[k])
		EventManager.series = {"calendar": Array(se.calendar), "round": int(se.round), "season": int(se.season), "points": pts}
	for n in d.get("buildings", {}):
		var b := main.get_node_or_null(NodePath(n))
		if b: for k in d.buildings[n]: b.set(k, int(d.buildings[n][k]))
	OrderManager.orders.clear()
	for o in d.get("orders", []):
		var to := main.get_node_or_null(NodePath(o.to))
		if to: OrderManager.orders.append({"to": to, "cargo": o.cargo, "amount": int(o.amount), "sent": int(o.delivered),
			"delivered": int(o.delivered), "deadline": int(o.deadline), "reward": int(o.reward),
			"rep": int(o.get("rep", 2)), "buffer": bool(o.get("buffer", false)), "q": int(o.get("q", 1))})
	OrderManager.changed.emit(); Economy.changed.emit()
