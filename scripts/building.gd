extends MeshInstance3D
## Graybox-Gebäude. Lieferanten schicken Transporter zum Ziel, sobald eine Route existiert.
@export var kind := "supplier" # supplier | workshop
@export var cell := Vector3i.ZERO
@export var target: Node
@export var interval := 3.0
var _t := 0.0

func _ready() -> void:
	var b := BoxMesh.new(); b.size = Vector3(3, 2, 3); mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.6, 0.3) if kind == "supplier" else Color(0.4, 0.7, 0.95)
	material_override = m
	position = Vector3(cell) * TrafficSim.GRID + Vector3.UP
	TrafficSim.node_at(cell)

func _process(dt: float) -> void:
	if kind != "supplier" or target == null:
		return
	_t += dt * GameClock.speed
	if _t < interval:
		return
	_t = 0.0
	var p := TrafficSim.route(cell, target.cell)
	if p.size() < 2:
		return
	var v := preload("res://scripts/vehicle.gd").new()
	v.path = p
	v.arrived.connect(func(): Economy.add(50, 1))
	get_parent().add_child(v)
