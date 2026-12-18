extends Node
## 0.11 Firmenlogik: Gebäude-Katalog (Anno-Kategorien), Produktion & Lieferketten, Tuningteile, Rennwagen,
## Fahrer, Rennkalender + Rennsimulation nach Werten, Kundenaufträge, Stufen (Teilelieferant → Motorsport-Manager).
signal changed
signal notify(text: String, kind: String)
signal race_done(ev: Dictionary)
signal tier_up(t: int)

const TIERS := [
	{"name": "Teilelieferant", "rep": 0}, {"name": "Tuning-Betrieb", "rep": 40}, {"name": "Rennteam", "rep": 120},
	{"name": "Rennwagen-Hersteller", "rep": 300}, {"name": "Motorsport-Manager", "rep": 650}]
const CATS := [["roads", "Straßen"], ["prod", "Produktion"], ["shop", "Werkstätten"], ["sport", "Motorsport"]]
## Gebäude: Name, Kategorie, Stufe, Preis, Größe (x, z), Beschreibung.
const DEFS := {
	"supplier": {"name": "Teilelieferant", "cat": "prod", "tier": 1, "cost": 3000, "size": Vector2(26, 18),
		"desc": "Stellt Rohteile her (1 alle 6 Std., Lager 24). Transporter beliefern Kundenwerkstätten in den Städten und deine Tuningbetriebe."},
	"workshop": {"name": "Fahrzeugwerkstatt", "cat": "shop", "tier": 1, "cost": 8000, "size": Vector2(30, 22), "bays": 3,
		"desc": "Garage mit 3 Stellplätzen. Hier stehen deine Rennwagen: Teile einbauen, Werte ansehen, Fahrgestelle kaufen und Wagen verkaufen."},
	"engine": {"name": "Motorentuner", "cat": "prod", "tier": 2, "cost": 6000, "size": Vector2(24, 18),
		"desc": "Baut Motor- und Getriebeteile aus Rohteilen. Wähle das Teil und wohin es geliefert wird."},
	"chassis": {"name": "Fahrwerksspezialist", "cat": "prod", "tier": 2, "cost": 6000, "size": Vector2(24, 18),
		"desc": "Baut Fahrwerke und Bremsen aus Rohteilen. Wähle das Teil und wohin es geliefert wird."},
	"tires": {"name": "Reifenhandel", "cat": "prod", "tier": 2, "cost": 4500, "size": Vector2(22, 16),
		"desc": "Fertigt Sport- bis Rennreifen. Mehr Grip, aber weiche Mischungen kosten Haltbarkeit."},
	"aero": {"name": "Aero-Studio", "cat": "prod", "tier": 3, "cost": 9000, "size": Vector2(24, 20),
		"desc": "Windkanal: Splitter, Flügel und Aero-Pakete für mehr Abtrieb."},
	"academy": {"name": "Fahrerakademie", "cat": "sport", "tier": 3, "cost": 10000, "size": Vector2(28, 22),
		"desc": "Jede Woche neue Fahrer zur Auswahl. Fahrer mit Pace, Konstanz und Regen-Können verpflichten."},
	"factory": {"name": "Rennwagen-Manufaktur", "cat": "shop", "tier": 4, "cost": 25000, "size": Vector2(38, 26), "bays": 5,
		"desc": "Große Garage (5 Plätze). Fahrgestelle 25 % günstiger, Verkaufspreis +20 %."},
	"kart_own": {"name": "Eigene Kartbahn", "cat": "sport", "tier": 4, "cost": 18000, "size": Vector2(120, 84), "track": "kart",
		"desc": "Deine eigene Strecke: veranstaltet wöchentliche Kart-Events. Fans aus den Städten bringen Ticketgeld."},
	"circuit": {"name": "Eigene Rennstrecke", "cat": "sport", "tier": 5, "cost": 60000, "size": Vector2(150, 100), "track": "gt",
		"desc": "Großer Rundkurs mit Tribüne. Wöchentliche GT-Events, Ticket- und Sponsoreinnahmen. Staus = weniger Fans!"},
	# Nicht baubar (Welt):
	"hq": {"name": "Teamzentrale", "cat": "", "tier": 1, "cost": 0, "size": Vector2(24, 18),
		"desc": "Dein Firmensitz: Übersicht über Fahrer, Finanzen und Fortschritt. Nachwuchsfahrer verpflichten."},
	"customer": {"name": "Kundenwerkstatt", "cat": "", "tier": 1, "cost": 0, "size": Vector2(16, 12),
		"desc": "Werkstatt in der Stadt. Bestellt Rohteile (später Tuningteile). Pünktliche Lieferung = Geld + Ruf."},
	"track": {"name": "Rennstrecke", "cat": "", "tier": 1, "cost": 0, "size": Vector2(120, 84),
		"desc": "Fremde Strecke mit Rennkalender. Melde Fahrer + Wagen an; der Renntransporter muss vor dem Renntag ankommen."},
}
## Fahrzeugklassen: Basiswerte, Preis, Basis-Rundenzeit.
const CLASSES := {
	"kart": {"name": "Kart", "tier": 1, "price": 3500, "lap": 48.0, "base": {"power": 15, "grip": 50, "aero": 5, "rel": 82, "weight": 160}},
	"formula": {"name": "Formel Junior", "tier": 2, "price": 20000, "lap": 82.0, "base": {"power": 160, "grip": 60, "aero": 40, "rel": 76, "weight": 480}},
	"gt": {"name": "GT", "tier": 3, "price": 48000, "lap": 96.0, "base": {"power": 480, "grip": 62, "aero": 35, "rel": 80, "weight": 1250}},
	"proto": {"name": "Prototyp", "tier": 4, "price": 120000, "lap": 88.0, "base": {"power": 650, "grip": 72, "aero": 70, "rel": 72, "weight": 950}},
}
const SLOTS := {"engine": "Motor", "gearbox": "Getriebe", "suspension": "Fahrwerk", "brakes": "Bremsen", "tires": "Reifen", "aero": "Aero"}
## Tuningteile: Gebäude, Slot, Stufe, Rohteile, Tage, Kosten, Boni in %.
const PARTS := {
	"cam": {"name": "Sportnockenwelle", "b": "engine", "slot": "engine", "lvl": 1, "raw": 2, "days": 0.8, "cost": 250, "fx": {"power": 6, "rel": -2}},
	"turbo": {"name": "Turbo-Kit", "b": "engine", "slot": "engine", "lvl": 2, "raw": 4, "days": 1.6, "cost": 900, "fx": {"power": 14, "rel": -5}},
	"racemotor": {"name": "Rennmotor", "b": "engine", "slot": "engine", "lvl": 3, "raw": 7, "days": 2.5, "cost": 2600, "fx": {"power": 24, "rel": -3}},
	"shortgear": {"name": "Kurze Übersetzung", "b": "engine", "slot": "gearbox", "lvl": 1, "raw": 2, "days": 0.6, "cost": 200, "fx": {"power": 3, "grip": 1}},
	"seqgear": {"name": "Sequenzielles Getriebe", "b": "engine", "slot": "gearbox", "lvl": 2, "raw": 4, "days": 1.4, "cost": 800, "fx": {"power": 6, "rel": 4}},
	"sportsusp": {"name": "Sportfahrwerk", "b": "chassis", "slot": "suspension", "lvl": 1, "raw": 2, "days": 0.7, "cost": 220, "fx": {"grip": 5}},
	"coilover": {"name": "Gewindefahrwerk", "b": "chassis", "slot": "suspension", "lvl": 2, "raw": 4, "days": 1.4, "cost": 850, "fx": {"grip": 10}},
	"racesusp": {"name": "Rennfahrwerk", "b": "chassis", "slot": "suspension", "lvl": 3, "raw": 6, "days": 2.2, "cost": 2200, "fx": {"grip": 16, "weight": -2}},
	"sportbrake": {"name": "Sportbremsen", "b": "chassis", "slot": "brakes", "lvl": 1, "raw": 2, "days": 0.6, "cost": 200, "fx": {"grip": 3, "rel": 3}},
	"carbonbrake": {"name": "Carbonbremsen", "b": "chassis", "slot": "brakes", "lvl": 2, "raw": 5, "days": 1.8, "cost": 1400, "fx": {"grip": 7, "rel": 6, "weight": -2}},
	"sporttire": {"name": "Sportreifen", "b": "tires", "slot": "tires", "lvl": 1, "raw": 1, "days": 0.5, "cost": 150, "fx": {"grip": 5}},
	"semislick": {"name": "Semi-Slicks", "b": "tires", "slot": "tires", "lvl": 2, "raw": 2, "days": 0.9, "cost": 500, "fx": {"grip": 10, "rel": -2}},
	"slick": {"name": "Rennslicks", "b": "tires", "slot": "tires", "lvl": 3, "raw": 3, "days": 1.2, "cost": 1100, "fx": {"grip": 15, "rel": -3}},
	"splitter": {"name": "Frontsplitter", "b": "aero", "slot": "aero", "lvl": 1, "raw": 2, "days": 0.8, "cost": 400, "fx": {"aero": 8}},
	"wing": {"name": "Heckflügel", "b": "aero", "slot": "aero", "lvl": 2, "raw": 4, "days": 1.5, "cost": 1200, "fx": {"aero": 16, "weight": 1}},
	"aeropack": {"name": "Aero-Paket", "b": "aero", "slot": "aero", "lvl": 3, "raw": 7, "days": 2.6, "cost": 3200, "fx": {"aero": 26, "weight": 2}},
}
const FIRST := ["Lena", "Max", "Mia", "Jonas", "Sofia", "Luca", "Emma", "Noah", "Hanna", "Felix", "Lea", "Tim", "Nina", "Paul", "Clara", "Ben", "Ida", "Erik", "Maja", "Jan", "Aiko", "Mateo", "Zoe", "Ravi"]
const LAST := ["Berger", "Kraus", "Vogel", "Hartmann", "Lang", "Seidel", "Brandt", "Roth", "Kühn", "Fuchs", "Winter", "Sommer", "Kaiser", "Lorenz", "Haas", "Ortega", "Tanaka", "Novak", "Rossi", "Lind"]
const TEAMS := ["Blitz Racing", "Team Asphalt", "Kurvenwerk", "Nordschleifer", "Green Flag", "Turbo Kids", "Apex Crew", "Box Box Box", "Ölwechsel GP", "Rote Laterne"]

var rep := 0
var tier := 1
var bs := {} # Gebäudezustand: id -> {kind, name, x, z, rot, node, raw, job, repeat, prog, target, inv, incoming}
var nodes_of := {} # id -> Building-Node (Laufzeit)
var cars := {} # id -> {id, cls, name, c1, c2, loc, status, parts}
var drivers := {} # id -> {id, name, pace, cons, wet, exp, salary, busy}
var events: Array = [] # Rennkalender
var orders: Array = [] # Kundenaufträge
var candidates: Array = []
var results: Array = [] # letzte Rennergebnisse (kurz)
var city_nodes := {} # Stadtname -> [Straßenknoten]
var _uid := 1
var _t := 0.0
var _traffic_t := 0.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	GameClock.day_passed.connect(_on_day)
	rng.seed = 4711

func reset() -> void:
	rep = 0; tier = 1; bs.clear(); nodes_of.clear(); cars.clear(); drivers.clear(); events.clear(); orders.clear()
	candidates.clear(); results.clear(); city_nodes.clear(); _uid = 1; rng.seed = 4711

func uid(p: String) -> String:
	_uid += 1
	return "%s%d" % [p, _uid]

func tier_name(t := tier) -> String:
	return TIERS[t - 1].name

func next_rep() -> int:
	return TIERS[tier].rep if tier < TIERS.size() else -1

func add_rep(r: int) -> void:
	rep = maxi(0, rep + r)
	while tier < TIERS.size() and rep >= TIERS[tier].rep:
		tier += 1
		notify.emit("Neue Stufe: %s!" % tier_name(), "tier")
		tier_up.emit(tier)
	changed.emit()

# --- Gebäude ---------------------------------------------------------------
func register(id: String, kind: String, name: String, pos: Vector3, rot: float, node: int) -> void:
	if not bs.has(id):
		bs[id] = {"kind": kind, "name": name, "x": pos.x, "z": pos.z, "rot": rot, "node": node, "raw": 0, "job": "", "repeat": true,
			"prog": 0.0, "target": "", "inv": [], "incoming": 0, "running": false}
	else:
		bs[id].node = node

func of_kind(kind: String) -> Array:
	var out := []
	for id in bs: if bs[id].kind == kind: out.append(id)
	return out

func workshops() -> Array:
	return of_kind("workshop") + of_kind("factory")

func connected(a: String, b: String) -> bool:
	return bs.has(a) and bs.has(b) and Roads.connected(bs[a].node, bs[b].node)

func is_linked(id: String) -> bool:
	return Roads.degree(bs[id].node) > 0

func recipes_for(kind: String) -> Array:
	var out := []
	for p in PARTS:
		if PARTS[p].b == kind: out.append(p)
	return out

func recipe_unlocked(p: String) -> bool:
	return PARTS[p].lvl <= tier

func set_job(id: String, recipe: String) -> void:
	bs[id].job = recipe; bs[id].prog = 0.0; bs[id].running = false
	changed.emit()

func set_target(id: String, target: String) -> void:
	bs[id].target = target
	changed.emit()

# --- Teile & Autos ---------------------------------------------------------
func make_part(recipe: String) -> Dictionary:
	var r: Dictionary = PARTS[recipe]
	return {"id": uid("p"), "r": recipe, "name": r.name, "slot": r.slot, "lvl": r.lvl, "fx": r.fx}

func part_value(p: Dictionary) -> int:
	return int(PARTS[p.r].cost * 2.2 + PARTS[p.r].raw * 90)

func car_stats(c: Dictionary) -> Dictionary:
	var base: Dictionary = CLASSES[c.cls].base
	var b := {"power": 0.0, "grip": 0.0, "aero": 0.0, "rel": 0.0, "weight": 0.0}
	for s in c.parts:
		var p = c.parts[s]
		if p is Dictionary:
			for k in p.fx: b[k] += p.fx[k]
	var rating := clampf(50.0 + b.power * 0.8 + b.grip * 0.9 + b.aero * 0.6 + b.rel * 0.25 - b.weight * 0.5, 1.0, 100.0)
	return {"power": int(base.power * (1.0 + b.power / 100.0)), "grip": int(base.grip * (1.0 + b.grip / 100.0)),
		"aero": int(base.aero * (1.0 + b.aero / 100.0)), "rel": clampi(int(base.rel + b.rel), 5, 99),
		"weight": int(base.weight * (1.0 + b.weight / 100.0)), "rating": rating, "bonus": b}

func car_value(c: Dictionary) -> int:
	var v: float = CLASSES[c.cls].price * (0.55 + car_stats(c).rating / 100.0 * 0.9)
	if bs.has(c.loc) and bs[c.loc].kind == "factory": v *= 1.2
	return int(v)

func cars_at(ws: String) -> Array:
	var out := []
	for id in cars:
		if cars[id].loc == ws and cars[id].status == "garage": out.append(id)
	return out

func bays(ws: String) -> int:
	return DEFS[bs[ws].kind].get("bays", 3)

func chassis_price(cls: String, ws: String) -> int:
	return int(CLASSES[cls].price * (0.75 if bs[ws].kind == "factory" else 1.0))

func buy_car(ws: String, cls: String) -> String:
	var price := chassis_price(cls, ws)
	if CLASSES[cls].tier > tier: notify.emit("Klasse noch gesperrt", "err"); return ""
	if cars_at(ws).size() >= bays(ws): notify.emit("Garage voll", "err"); return ""
	if not Economy.can_pay(price): notify.emit("Zu wenig Geld", "err"); return ""
	Economy.add(-price)
	var id := uid("c")
	var n := cars.size()
	cars[id] = {"id": id, "cls": cls, "name": "%s #%d" % [CLASSES[cls].name, n + 1], "c1": Art.LIVERY[n % Art.LIVERY.size()].to_html(),
		"c2": Color.WHITE.to_html(), "loc": ws, "status": "garage", "parts": {}, "races": 0, "wins": 0}
	changed.emit()
	return id

func install(car_id: String, part_id: String) -> bool:
	var c: Dictionary = cars[car_id]
	if c.status != "garage": return false
	var inv: Array = bs[c.loc].inv
	for i in inv.size():
		if inv[i].id == part_id:
			var p: Dictionary = inv[i]
			inv.remove_at(i)
			if c.parts.get(p.slot) is Dictionary: inv.append(c.parts[p.slot])
			c.parts[p.slot] = p
			changed.emit()
			return true
	return false

func uninstall(car_id: String, slot: String) -> void:
	var c: Dictionary = cars[car_id]
	if c.status != "garage" or not (c.parts.get(slot) is Dictionary): return
	bs[c.loc].inv.append(c.parts[slot]); c.parts.erase(slot)
	changed.emit()

func sell_car(car_id: String) -> void:
	var c: Dictionary = cars[car_id]
	if c.status != "garage": return
	var v := car_value(c)
	Economy.add(v); add_rep(2 + CLASSES[c.cls].tier)
	for ev in events: if ev.get("car", "") == car_id and ev.state == "open": ev.erase("car"); ev.erase("driver")
	cars.erase(car_id)
	notify.emit("%s verkauft: %s €" % [c.name, fmt(v)], "cash")
	changed.emit()

func sell_part(ws: String, part_id: String) -> void:
	var inv: Array = bs[ws].inv
	for i in inv.size():
		if inv[i].id == part_id:
			var v := int(part_value(inv[i]) * 0.6)
			Economy.add(v); inv.remove_at(i); changed.emit(); return

# --- Fahrer ----------------------------------------------------------------
func new_driver(level: float) -> Dictionary:
	var pace := clampi(int(rng.randfn(level, 7)), 20, 99)
	var cons := clampi(int(rng.randfn(level, 10)), 20, 99)
	var wet := clampi(int(rng.randfn(level - 5, 12)), 10, 99)
	return {"id": uid("d"), "name": "%s %s" % [FIRST[rng.randi() % FIRST.size()], LAST[rng.randi() % LAST.size()]],
		"pace": pace, "cons": cons, "wet": wet, "exp": 0, "age": rng.randi_range(16, 34), "salary": int(80 + pow(maxf(pace + cons - 60, 0), 1.6) * 0.9)}

func driver_rating(d: Dictionary) -> int:
	return int(d.pace * 0.6 + d.cons * 0.3 + d.wet * 0.1)

func hire(d: Dictionary) -> bool:
	var fee: int = d.salary * 4
	if not Economy.can_pay(fee): notify.emit("Zu wenig Geld", "err"); return false
	Economy.add(-fee)
	drivers[d.id] = d
	candidates.erase(d)
	notify.emit("%s verpflichtet" % d.name, "ok")
	changed.emit()
	return true

func fire(id: String) -> void:
	for ev in events: if ev.get("driver", "") == id and ev.state == "open": ev.erase("car"); ev.erase("driver")
	drivers.erase(id)
	changed.emit()

func refresh_candidates() -> void:
	candidates.clear()
	var lvl := 48.0 + tier * 7.0
	for i in 4: candidates.append(new_driver(lvl + rng.randf_range(-8, 10)))

# --- Rennkalender ----------------------------------------------------------
## Strecken-Gebäude registrieren ihren Kalender über ensure_events.
func ensure_events(track: String) -> void:
	var b: Dictionary = bs[track]
	var mine := events.filter(func(e): return e.track == track and e.state == "open")
	var last_day := GameClock.day + 2
	for e in mine: last_day = maxi(last_day, e.day)
	var cls: String = b.get("cls", "kart")
	var lvl: float = b.get("lvl", 45.0)
	while mine.size() < 2:
		last_day += rng.randi_range(4, 7)
		var prize := int(CLASSES[cls].price * 0.35 * (0.6 + lvl / 100.0))
		var ev := {"id": uid("e"), "track": track, "cls": cls, "day": last_day, "fee": int(prize * 0.08), "prize": prize,
			"lvl": lvl + rng.randf_range(-4, 6), "laps": 10 if cls == "kart" else 12, "field": 10, "state": "open",
			"title": "%s %s" % [["Pokal", "Cup", "Trophy", "Grand Prix", "Sprint"][rng.randi() % 5], b.name.split(" ")[0]]}
		events.append(ev); mine.append(ev)

func track_events(track: String) -> Array:
	return events.filter(func(e): return e.track == track and e.state == "open")

## Anmeldung: Wagen + Fahrer. Startet den Renntransporter. Rückgabe: Fehlertext oder "".
func enter(ev: Dictionary, car_id: String, driver_id: String) -> String:
	if not cars.has(car_id) or not drivers.has(driver_id): return "Wagen und Fahrer wählen"
	var c: Dictionary = cars[car_id]
	if c.cls != ev.cls: return "Falsche Klasse (%s nötig)" % CLASSES[ev.cls].name
	if c.status != "garage": return "Wagen ist unterwegs"
	for e in events:
		if e.state == "open" and e != ev and (e.get("car", "") == car_id or e.get("driver", "") == driver_id) and absi(e.day - ev.day) < 2: return "Wagen/Fahrer schon gemeldet"
	if not Economy.can_pay(ev.fee): return "Zu wenig Geld"
	if not connected(c.loc, ev.track): return "Keine Straßenverbindung zur Strecke"
	Economy.add(-ev.fee)
	ev.car = car_id; ev.driver = driver_id
	_ship_car(car_id, ev.track)
	notify.emit("%s gemeldet für %s (Tag %d)" % [c.name, ev.title, ev.day], "ok")
	changed.emit()
	return ""

func _ship_car(car_id: String, to: String) -> void:
	var c: Dictionary = cars[car_id]
	var from: String = c.loc
	c.status = "transit"
	var v = Traffic.spawn(bs[from].node, bs[to].node, "transporter", Color.from_string(c.c1, Color.RED), Color.WHITE, _car_arrived, {"car": car_id, "to": to})
	if v == null: c.status = "garage"
	changed.emit()

func _car_arrived(d: Dictionary) -> void:
	if not cars.has(d.car): return
	var c: Dictionary = cars[d.car]
	c.loc = d.to
	c.status = "garage" if bs[d.to].kind in ["workshop", "factory"] else "track"
	changed.emit()

func home_of(car_id: String) -> String:
	var ws := workshops()
	for w in ws:
		if cars_at(w).size() < bays(w) and connected(cars[car_id].loc, w): return w
	return ws[0] if ws.size() else ""

## Simuliert ein Rennen: Rundenzeiten aus Wagen-Rating + Fahrerwerten + Zufall, Ausfälle nach Zuverlässigkeit.
func simulate(ev: Dictionary, me: Dictionary = {}) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = hash(ev.id)
	var base: float = CLASSES[ev.cls].lap
	var wet: bool = Weather.kind == "rain"
	var field := []
	var n: int = ev.field - (1 if not me.is_empty() else 0)
	for i in n:
		field.append({"name": "%s %s" % [FIRST[r.randi() % FIRST.size()], LAST[r.randi() % LAST.size()]], "team": TEAMS[i % TEAMS.size()],
			"car": clampf(r.randfn(ev.lvl, 7), 15, 98), "pace": clampf(r.randfn(ev.lvl, 9), 15, 99), "cons": r.randf_range(45, 90),
			"wet": r.randf_range(30, 90), "rel": r.randf_range(70, 92), "me": false, "c": Art.LIVERY[(i + 2) % Art.LIVERY.size()]})
	if not me.is_empty(): field.append(me)
	for f in field:
		var pace: float = lerpf(f.pace, f.wet, 0.6) if wet else f.pace
		var t := 0.0
		var dnf := -1
		for lap in ev.laps:
			var lt: float = base * (1.0 - (f.car - 50.0) * 0.0016 - (pace - 50.0) * 0.0014)
			lt += r.randfn(0.0, base * 0.004 * (1.7 - f.cons / 100.0))
			if r.randf() < (100.0 - f.rel) / 100.0 * 0.03: dnf = lap; break
			t += lt
		f.time = t; f.dnf = dnf
	field.sort_custom(func(a, b):
		if (a.dnf < 0) != (b.dnf < 0): return a.dnf < 0
		if a.dnf >= 0: return a.dnf > b.dnf
		return a.time < b.time)
	return field

func _run_race(ev: Dictionary) -> void:
	ev.state = "done"
	var me := {}
	var ok := false
	if ev.has("car") and cars.has(ev.car) and drivers.has(ev.driver):
		var c: Dictionary = cars[ev.car]; var d: Dictionary = drivers[ev.driver]
		ok = c.status == "track" and c.loc == ev.track
		if ok:
			var st := car_stats(c)
			me = {"name": d.name, "team": "Dein Team", "car": st.rating, "pace": float(d.pace), "cons": float(d.cons), "wet": float(d.wet),
				"rel": float(st.rel), "me": true, "c": Color.from_string(c.c1, Color.RED), "cls": c.cls, "car_id": c.id}
		else:
			notify.emit("%s: Wagen nicht rechtzeitig angekommen – nicht gestartet!" % ev.title, "err")
			add_rep(-3)
	var res := simulate(ev, me)
	ev.res = res
	if ok:
		var pos := 0
		for i in res.size(): if res[i].me: pos = i + 1
		var share := [1.0, 0.6, 0.4, 0.28, 0.2, 0.14, 0.1, 0.07, 0.05, 0.04]
		var money := int(ev.prize * share[pos - 1]) if res[pos - 1].dnf < 0 else 0
		var tmult: int = CLASSES[ev.cls].tier
		Economy.add(money)
		add_rep(maxi(0, 7 - pos) * tmult + 1)
		ev.pos = pos; ev.money = money
		var c: Dictionary = cars[ev.car]; var d: Dictionary = drivers[ev.driver]
		c.races += 1; if pos == 1: c.wins += 1
		d.exp += 1
		if d.exp % 3 == 0: d.pace = mini(99, d.pace + 1); d.cons = mini(99, d.cons + 1)
		results.push_front({"title": ev.title, "pos": pos, "money": money, "day": ev.day, "dnf": res[pos - 1].dnf >= 0})
		if results.size() > 20: results.pop_back()
		# Rücktransport
		var home := home_of(ev.car)
		if home != "": get_tree().create_timer(6.0).timeout.connect(func(): if cars.has(ev.car) and cars[ev.car].status == "track": _ship_car(ev.car, home))
	race_done.emit(ev)
	ensure_events(ev.track)
	changed.emit()

## Eigene Strecke: Event-Einnahmen aus angereisten Fans.
func _own_event(track: String) -> void:
	var b: Dictionary = bs[track]
	var fans: int = b.get("fans", 0)
	var ticket := 35 if b.kind == "circuit" else 18
	var sponsor := (2500 if b.kind == "circuit" else 800) + rep * 2
	Economy.add(fans * ticket + sponsor)
	add_rep(2 + fans / 8)
	notify.emit("%s: %d Fans, Einnahmen %s €" % [b.name, fans, fmt(fans * ticket + sponsor)], "cash")
	b.fans = 0

# --- Aufträge --------------------------------------------------------------
func _new_order(cust: String) -> void:
	var item := "raw"
	var qty := rng.randi_range(2, 4)
	var reward := qty * 140
	if tier >= 2 and rng.randf() < 0.45:
		var pool := PARTS.keys().filter(func(p): return PARTS[p].lvl <= mini(tier - 1, 3) and not of_kind(PARTS[p].b).is_empty())
		if pool.size() > 0:
			item = pool[rng.randi() % pool.size()]; qty = 1
			reward = int(part_value({"r": item}) * 1.5)
	var days := rng.randi_range(3, 5) + (4 if GameClock.day < 7 else 0)
	orders.append({"id": uid("o"), "to": cust, "item": item, "qty": qty, "due": GameClock.day + days, "reward": reward, "state": "open", "sent": 0})
	changed.emit()

func orders_for(cust: String) -> Array:
	return orders.filter(func(o): return o.to == cust and o.state != "done")

func item_name(item: String) -> String:
	return "Rohteile" if item == "raw" else PARTS[item].name

# --- Takt ------------------------------------------------------------------
func _process(dt: float) -> void:
	var gdt := dt * GameClock.speed
	if gdt <= 0: return
	var days := gdt / GameClock.DAY_SECONDS
	for id in bs:
		var b: Dictionary = bs[id]
		match b.kind:
			"supplier":
				if is_linked(id) or true: b.prog += days / 0.25
				while b.prog >= 1.0:
					b.prog -= 1.0
					if b.raw < 24: b.raw += 1
			"engine", "chassis", "tires", "aero":
				_produce(id, b, days)
	_t -= gdt
	if _t <= 0:
		_t = 0.5
		_dispatch()
	_traffic_t -= gdt
	if _traffic_t <= 0:
		_traffic_t = maxf(0.6, 3.0 - GameClock.day * 0.04)
		_commuters()

func _produce(id: String, b: Dictionary, days: float) -> void:
	if b.job == "" or not recipe_unlocked(b.job): return
	var r: Dictionary = PARTS[b.job]
	if not b.running:
		if b.raw >= r.raw and Economy.can_pay(r.cost):
			b.raw -= r.raw; Economy.add(-r.cost); b.running = true; b.prog = 0.0
		return
	b.prog += days / r.days
	if b.prog >= 1.0:
		b.running = false; b.prog = 0.0
		var p := make_part(b.job)
		b.inv.append(p)
		if not b.repeat: b.job = ""
		changed.emit()

func _dispatch() -> void:
	# 1) Kundenaufträge mit Rohteilen aus Lieferanten bedienen
	for o in orders:
		if o.state != "open": continue
		if o.item == "raw":
			var src := _best_source(o.to, func(s): return bs[s].kind == "supplier" and bs[s].raw >= o.qty)
			if src != "":
				bs[src].raw -= o.qty
				if _send(src, o.to, "van", {"order": o.id, "qty": o.qty}): o.state = "sent"
				else: bs[src].raw += o.qty
		else:
			var src := _best_source(o.to, func(s): return bs[s].kind == PARTS[o.item].b and bs[s].inv.any(func(p): return p.r == o.item) and bs[s].target == "")
			if src != "":
				var inv: Array = bs[src].inv
				var idx := -1
				for i in inv.size(): if inv[i].r == o.item: idx = i; break
				var p: Dictionary = inv[idx]; inv.remove_at(idx)
				if _send(src, o.to, "van", {"order": o.id, "part": p}): o.state = "sent"
				else: inv.append(p)
	# 2) Tuningbetriebe: Rohteile nachliefern, fertige Teile ausliefern
	for id in bs:
		var b: Dictionary = bs[id]
		if not b.kind in ["engine", "chassis", "tires", "aero"]: continue
		if b.job != "":
			var need: int = PARTS[b.job].raw * 2
			if b.raw + b.incoming < need:
				var src := _best_source(id, func(s): return bs[s].kind == "supplier" and bs[s].raw >= 2)
				if src != "":
					var q: int = mini(6, bs[src].raw)
					bs[src].raw -= q
					if _send(src, id, "truck", {"raw": q}): b.incoming += q
					else: bs[src].raw += q
		if b.target != "" and bs.has(b.target) and not b.inv.is_empty():
			var p: Dictionary = b.inv[0]
			if _send(id, b.target, "van", {"part": p}): b.inv.remove_at(0)

## Nächste verbundene Quelle (nach Luftlinie vorsortiert, dann Weg prüfen).
func _best_source(to: String, ok: Callable) -> String:
	var cands := []
	for s in bs: if ok.call(s): cands.append(s)
	var tp := Vector2(bs[to].x, bs[to].z)
	cands.sort_custom(func(a, b): return Vector2(bs[a].x, bs[a].z).distance_to(tp) < Vector2(bs[b].x, bs[b].z).distance_to(tp))
	for s in cands:
		if connected(s, to): return s
	return ""

func _send(from: String, to: String, kind: String, cargo: Dictionary) -> bool:
	var col := Art.PAL.supplier if kind == "truck" else Color(0.95, 0.95, 0.93)
	var acc: Color = Art.PAL.get(bs[from].kind, Art.PAL.supplier)
	cargo.to = to
	return Traffic.spawn(bs[from].node, bs[to].node, kind, col, acc, _delivered, cargo) != null

func _delivered(c: Dictionary) -> void:
	if not bs.has(c.to): return
	var b: Dictionary = bs[c.to]
	if c.has("order"):
		for o in orders:
			if o.id != c.order: continue
			o.state = "done"
			var late: bool = GameClock.day > o.due
			var pay: int = int(o.reward * (0.4 if late else 1.0))
			Economy.add(pay); add_rep(0 if late else (1 if o.item == "raw" else 2))
			notify.emit("%s an %s: +%s €%s" % [item_name(o.item), b.name, fmt(pay), " (verspätet)" if late else ""], "cash")
		orders = orders.filter(func(o): return o.state != "done")
	elif c.has("raw"):
		b.raw += c.raw; b.incoming = maxi(0, b.incoming - c.raw)
	elif c.has("part"):
		b.inv.append(c.part)
		notify.emit("%s angekommen: %s" % [c.part.name, b.name], "ok")
	elif c.has("fan"):
		b.fans = b.get("fans", 0) + 3
	changed.emit()

## Hintergrundverkehr + Fans: Autos zwischen Stadt-Knoten, an Event-Tagen zu eigenen Strecken.
func _commuters() -> void:
	if Traffic.vehicles.size() > 90: return
	var cities := city_nodes.keys()
	if cities.is_empty(): return
	var c: String = cities[rng.randi() % cities.size()]
	var ns: Array = city_nodes[c]
	if ns.is_empty(): return
	var s: int = ns[rng.randi() % ns.size()]
	if not Roads.nodes.has(s): return
	var cols := [Color(0.85, 0.85, 0.88), Color(0.3, 0.35, 0.45), Color(0.75, 0.2, 0.2), Color(0.2, 0.45, 0.75), Color(0.95, 0.8, 0.3), Color(0.3, 0.6, 0.4)]
	# Fans zu eigenen Strecken in den 2 Tagen vor dem Event
	for id in bs:
		var b: Dictionary = bs[id]
		if b.kind in ["kart_own", "circuit"] and b.get("next", 0) - GameClock.day <= 2 and rng.randf() < 0.7:
			Traffic.spawn(s, b.node, "car", cols[rng.randi() % cols.size()], Color.WHITE, _delivered, {"fan": true, "to": id})
			return
	var oc: String = cities[rng.randi() % cities.size()]
	var tn: Array = city_nodes[oc]
	var t: int = tn[rng.randi() % tn.size()]
	if t != s and Roads.nodes.has(t): Traffic.spawn(s, t, "car", cols[rng.randi() % cols.size()], Color.WHITE, Callable())

func _on_day(day: int) -> void:
	for ev in events.duplicate():
		if ev.state == "open" and ev.day <= day: _run_race(ev)
	for id in bs:
		var b: Dictionary = bs[id]
		if b.kind in ["kart_own", "circuit"]:
			if b.get("next", 0) == 0: b.next = day + 6
			if day >= b.next: _own_event(id); b.next = day + 7
	for c in of_kind("customer"):
		if orders_for(c).size() < 2 and rng.randf() < 0.55: _new_order(c)
	for o in orders:
		if o.state == "open" and day > o.due + 2:
			o.state = "done"; add_rep(-2)
			notify.emit("Auftrag verfallen: %s" % bs[o.to].name, "err")
	orders = orders.filter(func(o): return o.state != "done")
	if day % 7 == 0:
		var sal := 0
		for d in drivers.values(): sal += d.salary
		var upkeep := bs.size() * 40
		Economy.add(-sal - upkeep)
		notify.emit("Woche %d: Gehälter %s €, Unterhalt %s €" % [day / 7, fmt(sal), fmt(upkeep)], "info")
		refresh_candidates()
	changed.emit()

static func fmt(v: int) -> String:
	var s := str(absi(v)); var o := ""
	while s.length() > 3: o = "." + s.substr(s.length() - 3) + o; s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + o

# --- Speichern -------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"rep": rep, "tier": tier, "bs": bs, "cars": cars, "drivers": drivers, "events": events.map(func(e):
		var x: Dictionary = e.duplicate(); x.erase("res"); return x), "orders": orders, "cand": candidates, "results": results, "uid": _uid}

func restore(s: Dictionary) -> void:
	rep = int(s.rep); tier = int(s.tier); bs = s.bs; cars = s.cars; drivers = s.drivers; events = s.events; orders = s.orders
	candidates = s.cand; results = s.results; _uid = int(s.uid)
	for id in bs:
		for k in ["node", "raw", "incoming"]: if bs[id].has(k): bs[id][k] = int(bs[id][k])
	for c in cars.values():
		if c.status == "transit": c.status = "garage" if bs.has(c.loc) and bs[c.loc].kind in ["workshop", "factory"] else "track"
	for e in events: e.day = int(e.day)
	for o in orders:
		o.due = int(o.due)
		if o.state == "sent": o.state = "open"
	changed.emit()
