extends Node
## M6/M7 Progression: Tiers (Lizenzen) und Regionen (Landlizenzen). Zellen außerhalb freigeschalteter Regionen sind gesperrt.
signal changed
signal region_unlocked(id: String)
const TIERS := [ # [Rolle, Geld, Ruf, Neu]
	["Teilelieferant", 0, 0, "Landstraße, Ampel, Transporter"],
	["Werkstatt-Betreiber", 5000, 50, "Kreisel, Brücke, Tunnel, eigene Werkstatt"],
	["Tuner & Rennteam", 12000, 250, "Tuningfirma, Depot, Schnellstraße, Prioritätsspur, eigenes Team"],
	["Hersteller", 50000, 700, "Fabrik, Wagenverkauf an Städte, Überführung"],
	["Motorsport-Manager", 200000, 2000, "Eigene Strecken (Editor), Rennserie, Sponsoren, Streckenmiete"]]
## Regionen in Rasterzellen: [x0, z0, x1, z1]. cost_mult = Straßenbaukosten (Gebirge: Tunnel).
const REGIONS := {
	"hills": {"name": "Hügelland", "rect": [-22, -18, 22, 28], "money": 0, "rep": 0, "tier": 1, "cost_mult": 1, "event": "Kartrennen"},
	"coast": {"name": "Küste", "rect": [23, -18, 56, 28], "money": 4000, "rep": 60, "tier": 2, "cost_mult": 1, "event": "Langstrecke"},
	"mountain": {"name": "Gebirge", "rect": [-22, -52, 22, -19], "money": 12000, "rep": 120, "tier": 2, "cost_mult": 2, "event": "Bergrennen"},
	"steppe": {"name": "Steppe", "rect": [-56, -18, -23, 28], "money": 40000, "rep": 450, "tier": 4, "cost_mult": 1, "event": "Rallye"},
	"metro": {"name": "Metropole", "rect": [-22, 29, 22, 62], "money": 150000, "rep": 1200, "tier": 5, "cost_mult": 2, "event": "Stadtkurs"}}
## Platzierbare Gebäude: [Kosten, Tier]
const PLACEABLE := {"workshop": [3000, 2], "tuner": [8000, 3], "depot": [2500, 3], "factory": [30000, 4], "circuit": [60000, 5]}
const FEATURE_TIER := {"roundabout": 2, "bridge": 2, "tunnel": 2, "expressway": 3, "priority": 3, "team": 3, "overpass": 4, "car_sales": 4, "series": 5}
var tier := 1
var regions := ["hills"]
var placed: Array = [] # [kind, x, z, name]
var team_races := 0 # Rennen mit eigenem Team (ab Tier 3)
var layouts := {} # Name eigener Strecke -> [[x, z], ...] (Streckeneditor, Tier 5)

func reset() -> void:
	tier = 1; regions = ["hills"]; placed = []; team_races = 0; layouts = {}; changed.emit()

func has(feature: String) -> bool:
	return tier >= FEATURE_TIER.get(feature, 1)

func region_of(c: Vector3i) -> String:
	for id in REGIONS:
		var r: Array = REGIONS[id].rect
		if c.x >= r[0] and c.x <= r[2] and c.z >= r[1] and c.z <= r[3]: return id
	return ""

func is_open(c: Vector3i) -> bool:
	return regions.has(region_of(c))

func cost_mult(c: Vector3i) -> int:
	var id := region_of(c)
	return REGIONS[id].cost_mult if id != "" else 1

func team_level() -> int:
	return 0 if not has("team") else mini(5, 1 + team_races / 3)

func next_tier() -> Array:
	return TIERS[tier] if tier < TIERS.size() else []

func can_tier_up() -> bool:
	var n := next_tier()
	return not n.is_empty() and Economy.money >= n[1] and Economy.reputation >= n[2]

func tier_up() -> bool:
	if not can_tier_up(): return false
	Economy.add(-next_tier()[1]); tier += 1; changed.emit()
	return true

func can_unlock(id: String) -> bool:
	var r: Dictionary = REGIONS[id]
	return not regions.has(id) and tier >= r.tier and Economy.money >= r.money and Economy.reputation >= r.rep

func unlock(id: String, free := false) -> bool:
	if not free and not can_unlock(id): return false
	if regions.has(id): return false
	if not free: Economy.add(-REGIONS[id].money)
	regions.append(id); region_unlocked.emit(id); changed.emit()
	return true

func can_place(kind: String, c: Vector3i) -> bool:
	if not PLACEABLE.has(kind) or tier < PLACEABLE[kind][1] or not is_open(c) or TrafficSim.blocked.has(c) or not Economy.can_pay(PLACEABLE[kind][0]): return false
	var gap := 5 if kind == "circuit" else 3
	for b in get_tree().get_nodes_in_group("building"):
		if maxi(absi(b.cell.x - c.x), absi(b.cell.z - c.z)) < gap: return false
	return true
