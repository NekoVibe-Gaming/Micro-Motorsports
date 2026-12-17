extends MeshInstance3D
## supplier: liefert "parts" | workshop: bestellt parts, baut daraus "car" | track: bestellt cars für das Wochenend-Event
## city: schickt am Wochenende Zuschauer ("fan") zur nächsten erreichbaren Strecke
const RECIPE := 3 # Teile pro Rennwagen
const BUILD_TIME := 6.0
const FANS_PER_DAY := 12
const MAX_ENTRIES := 2 # Starter pro Event
const FAN_INTERVAL := 1.2
const COLORS := {"supplier": Color(0.95, 0.6, 0.3), "workshop": Color(0.4, 0.7, 0.95), "track": Color(0.9, 0.35, 0.45), "city": Color(0.85, 0.85, 0.8)}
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

func _ready() -> void:
	var b := BoxMesh.new()
	b.size = Vector3(6, 1, 4) if kind == "track" else Vector3(3, 2, 3)
	mesh = b
	add_to_group(kind)
	var m := StandardMaterial3D.new(); m.albedo_color = COLORS[kind]
	material_override = m
	position = Vector3(cell) * TrafficSim.GRID + Vector3.UP
	TrafficSim.node_at(cell)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 2.5; _label.font_size = 48; _label.outline_size = 8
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

func _update_label() -> void:
	var t := ""
	for o in OrderManager.orders:
		if o.to == self:
			t = "%s %d/%d · %dT" % ["Teile" if o.cargo == "parts" else "Wagen", o.delivered, o.amount, OrderManager.days_left(o)]
	if kind == "track":
		t += "\nStarter %d · Fans %d" % [entries, fans]
	if kind == "workshop" and _build >= 0.0:
		t += "\nBaut %d%%" % int(_build / BUILD_TIME * 100)
	_label.text = t
