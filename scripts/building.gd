extends MeshInstance3D
## supplier: liefert "parts" | workshop: bestellt parts, baut daraus "car" | track: bestellt cars für das Wochenend-Event
const RECIPE := 3 # Teile pro Rennwagen
const BUILD_TIME := 6.0
const COLORS := {"supplier": Color(0.95, 0.6, 0.3), "workshop": Color(0.4, 0.7, 0.95), "track": Color(0.9, 0.35, 0.45)}
@export var kind := "supplier"
@export var cell := Vector3i.ZERO
@export var interval := 3.0
var parts := 0
var cars := 0
var _t := 0.0
var _build := -1.0
var _label := Label3D.new()

func _ready() -> void:
	var b := BoxMesh.new()
	b.size = Vector3(6, 1, 4) if kind == "track" else Vector3(3, 2, 3)
	mesh = b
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
	if kind == "workshop" and not OrderManager.has_open(self, "parts") and parts < RECIPE:
		OrderManager.create(self, "parts", RECIPE, 4, 150)
	elif kind == "track" and not OrderManager.has_open(self, "car"):
		OrderManager.create(self, "car", 1, 6 - day % 7 + 1, 600) # bis Wochenende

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

func receive(cargo: String) -> void:
	if cargo == "parts": parts += 1

func _update_label() -> void:
	var t := ""
	for o in OrderManager.orders:
		if o.to == self:
			t = "%s %d/%d · %dT" % ["Teile" if o.cargo == "parts" else "Wagen", o.delivered, o.amount, OrderManager.days_left(o)]
	if kind == "workshop" and _build >= 0.0:
		t += "\nBaut %d%%" % int(_build / BUILD_TIME * 100)
	_label.text = t
