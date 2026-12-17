extends Node3D
## M2: Lieferkette Teile -> Werkstatt -> Rennwagen -> Strecke mit Deadlines.
## Tasten: Leertaste Pause, 1/2/3 Tempo.
var _hud := Label.new()

func _ready() -> void:
	var g := MeshInstance3D.new()
	var p := PlaneMesh.new(); p.size = Vector2(400, 400); g.mesh = p
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.55, 0.75, 0.45)
	g.material_override = gm; g.position.y = -0.05
	add_child(g)
	var B := preload("res://scripts/building.gd")
	for d in [["supplier", Vector3i(-8, 0, -4)], ["supplier", Vector3i(-7, 0, 5)],
			["workshop", Vector3i(2, 0, 0)], ["track", Vector3i(10, 0, 6)]]:
		var b := B.new(); b.kind = d[0]; b.cell = d[1]
		add_child(b)
	_hud.position = Vector2(12, 8)
	add_child(_hud)

func _process(_dt: float) -> void:
	var speed := "Pause" if GameClock.speed == 0 else "%dx" % GameClock.speed
	_hud.text = "Woche %d · Tag %d · %s\nGeld: %d €   Ruf: %d   Aufträge: %d" % [
		GameClock.day / 7 + 1, GameClock.day % 7 + 1, speed, Economy.money, Economy.reputation, OrderManager.orders.size()]

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_SPACE: GameClock.speed = 1.0 if GameClock.speed == 0 else 0.0
			KEY_1: GameClock.speed = 1.0
			KEY_2: GameClock.speed = 2.0
			KEY_3: GameClock.speed = 3.0
