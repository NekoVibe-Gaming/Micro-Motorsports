extends Node3D
## M1-Graybox: Lieferant -> Werkstatt verbinden, Transporter fahren, Stau bremst.
func _ready() -> void:
	var g := MeshInstance3D.new()
	var p := PlaneMesh.new(); p.size = Vector2(400, 400); g.mesh = p
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.55, 0.75, 0.45)
	g.material_override = gm; g.position.y = -0.05
	add_child(g)
	var Building := preload("res://scripts/building.gd")
	var ws := Building.new(); ws.kind = "workshop"; ws.cell = Vector3i(6, 0, 2)
	add_child(ws)
	for c in [Vector3i(-6, 0, -3), Vector3i(-5, 0, 5)]:
		var s := Building.new(); s.cell = c; s.target = ws
		add_child(s)
	var hud := Label.new(); hud.position = Vector2(12, 8)
	add_child(hud)
	Economy.changed.connect(func(): hud.text = "Geld: %d €   Ruf: %d" % [Economy.money, Economy.reputation])
	Economy.changed.emit()
