extends Node3D
func _ready() -> void:
	var g := MeshInstance3D.new()
	var p := PlaneMesh.new(); p.size = Vector2(200, 200)
	g.mesh = p; add_child(g)
