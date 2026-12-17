extends Node3D
## M3: Lieferkette + Wochenzyklus: Sa/So Zuschauer-Rush aus der Stadt, Wochenwechsel = simuliertes Rennen.
## Tasten: Leertaste Pause, 1/2/3 Tempo.
var _hud := Label.new()

func _ready() -> void:
	var g := MeshInstance3D.new()
	var p := PlaneMesh.new(); p.size = Vector2(400, 400); g.mesh = p
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.55, 0.75, 0.45)
	g.material_override = gm; g.position.y = -0.05
	add_child(g)
	var B := preload("res://scripts/building.gd")
	for d in [["supplier", Vector3i(-8, 0, -4), "Teile Nord"], ["supplier", Vector3i(-7, 0, 5), "Teile Süd"],
			["workshop", Vector3i(2, 0, 0), "Werkstatt"], ["track", Vector3i(10, 0, 6), "Kartbahn"], ["city", Vector3i(0, 0, 12), "Hügelstadt"]]:
		var b := B.new(); b.kind = d[0]; b.cell = d[1]; b.name = d[2]
		add_child(b)
	_hud.position = Vector2(12, 8)
	add_child(_hud)

func _process(_dt: float) -> void:
	var speed := "Pause" if GameClock.speed == 0 else "%dx" % GameClock.speed
	var wd: String = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"][GameClock.day % 7]
	_hud.text = "Woche %d · %s%s · %s\nGeld: %d €   Ruf: %d   Aufträge: %d\nLetztes Rennen: %s" % [
		GameClock.day / 7 + 1, wd, " · EVENT-WOCHENENDE" if EventManager.is_weekend() else "", speed,
		Economy.money, Economy.reputation, OrderManager.orders.size(), EventManager.report_text()]

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_SPACE: GameClock.speed = 1.0 if GameClock.speed == 0 else 0.0
			KEY_1: GameClock.speed = 1.0
			KEY_2: GameClock.speed = 2.0
			KEY_3: GameClock.speed = 3.0
