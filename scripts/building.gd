extends Node3D
## supplier: liefert "parts" | workshop: bestellt parts, baut daraus "car" | track: bestellt cars für das Wochenend-Event
## city: schickt am Wochenende Zuschauer ("fan") zur nächsten erreichbaren Strecke
const RECIPE := 3 # Teile pro Rennwagen
const BUILD_TIME := 6.0
const FANS_PER_DAY := 12
const MAX_ENTRIES := 2 # Starter pro Event
const FAN_INTERVAL := 1.2
const NAMES := {"supplier": "Teilelieferant", "workshop": "Werkstatt", "track": "Rennstrecke", "city": "Stadt"}
@export var kind := "supplier"
@export var cell := Vector3i.ZERO
@export var interval := 3.0
var parts := 0
var cars := 0
var entries := 0 # Starter fürs nächste Rennen (Strecke)
var fans := 0 # angekommene Zuschauer (Strecke)
var _fans_today := 0
var _t := 0.0
var _build := -1.0
var _label := Label3D.new()
var _ring := MeshInstance3D.new() # Deadline-Ring: grün → rot

func _ready() -> void:
	Art.building(self, kind)
	add_to_group(kind); add_to_group("building")
	position = Vector3(cell) * TrafficSim.GRID
	_ring.mesh = TorusMesh.new(); _ring.scale = Vector3.ONE * 3.2; _ring.position.y = 0.3
	_ring.visible = false; add_child(_ring)
	TrafficSim.node_at(cell)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 4.0; _label.font_size = 40; _label.outline_size = 10
	_label.modulate = Color(0.25, 0.22, 0.3); _label.outline_modulate = Color(1, 1, 1, 0.9)
	add_child(_label)
	GameClock.day_passed.connect(_on_day)
	_on_day(GameClock.day)

func _on_day(day: int) -> void:
	_fans_today = 0
	if kind == "workshop" and not OrderManager.has_open(self, "parts") and parts < RECIPE:
		OrderManager.create(self, "parts", RECIPE, 4, 150)
	elif kind == "track" and entries < MAX_ENTRIES and not OrderManager.has_open(self, "car"):
		OrderManager.create(self, "car", 1, maxi(1, 6 - day % 7), 300) # bis Sonntag

func _process(dt: float) -> void:
	dt *= GameClock.speed
	_t += dt
	if kind == "workshop":
		if _build < 0.0 and parts >= RECIPE:
			parts -= RECIPE; _build = 0.0
		if _build >= 0.0:
			_build += dt
			if _build >= BUILD_TIME:
				_build = -1.0; cars += 1
	if _t >= interval:
		_t = 0.0
		if kind == "supplier": _dispatch("parts")
		elif kind == "workshop" and cars > 0 and _dispatch("car"): cars -= 1
	if kind == "city" and EventManager.is_weekend() and _fans_today < FANS_PER_DAY and _t >= FAN_INTERVAL:
		_t = 0.0
		_send_fan()
	_update_label()

func _dispatch(cargo: String) -> bool:
	for o in OrderManager.pending(cargo):
		var p := TrafficSim.route(cell, o.to.cell)
		if p.size() < 2:
			continue
		o.sent += 1
		var v := preload("res://scripts/vehicle.gd").new()
		v.path = p; v.cargo = cargo
		v.arrived.connect(func(): o.to.receive(cargo); OrderManager.deliver(o))
		get_parent().add_child(v)
		return true
	return false

func _send_fan() -> void:
	var best := PackedVector3Array()
	for t in get_tree().get_nodes_in_group("track"):
		var p := TrafficSim.route(cell, t.cell)
		if p.size() >= 2 and (best.is_empty() or p.size() < best.size()):
			best = p
	if best.is_empty():
		return
	_fans_today += 1
	var v := preload("res://scripts/vehicle.gd").new()
	v.path = best; v.cargo = "fan"
	var dest := TrafficSim.snap(best[best.size() - 1])
	v.arrived.connect(func():
		for t in get_tree().get_nodes_in_group("track"):
			if t.cell == dest: t.receive("fan"))
	get_parent().add_child(v)

func receive(cargo: String) -> void:
	match cargo:
		"parts": parts += 1
		"car": if kind == "track": entries += 1
		"fan": fans += 1

## Kurzinfo fürs Gebäude-Panel.
func info() -> String:
	var t: String = name if name == NAMES[kind] else "%s · %s" % [name, NAMES[kind]]
	match kind:
		"supplier": t += "\nLiefert Teile alle %.0fs" % interval
		"workshop": t += "\nTeile %d/%d · Wagen fertig %d%s" % [parts, RECIPE, cars, (" · Baut %d%%" % int(_build / BUILD_TIME * 100)) if _build >= 0.0 else ""]
		"track": t += "\nStarter %d/%d · Fans %d" % [entries, MAX_ENTRIES, fans]
		"city": t += "\nZuschauer heute %d/%d" % [_fans_today, FANS_PER_DAY]
	return t

func _update_label() -> void:
	var t := ""
	var urgent := -1
	for o in OrderManager.orders:
		if o.to == self:
			t = "%s %d/%d · %dT" % ["Teile" if o.cargo == "parts" else "Wagen", o.delivered, o.amount, OrderManager.days_left(o)]
			urgent = OrderManager.days_left(o) if urgent < 0 else mini(urgent, OrderManager.days_left(o))
	_ring.visible = urgent >= 0
	if _ring.visible:
		_ring.material_override = Art.mat(Color(0.5, 0.82, 0.55).lerp(Color(0.95, 0.4, 0.4), clampf(1.0 - urgent / 4.0, 0.0, 1.0)))
	if kind == "track":
		t += "\nStarter %d · Fans %d" % [entries, fans]
	if kind == "workshop" and _build >= 0.0:
		t += "\nBaut %d%%" % int(_build / BUILD_TIME * 100)
	_label.text = t
