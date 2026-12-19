class_name Flora
extends Node3D
## Landschafts-Bäume als MultiMesh: Meshes aus flora.glb (TreeA/TreeB/Pine), Positionen aus flora.json
## ({Name: [[x, y, z, scale, yaw], ...]}, von tools/blender/world_island.py erzeugt).

@export var mesh_scene: PackedScene
@export_file("*.json") var points_json: String = ""


func _ready() -> void:
	var src := mesh_scene.instantiate()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(points_json))
	for kind: String in data:
		var mi := src.find_child(kind, true, false) as MeshInstance3D
		if mi == null:
			continue
		var pts: Array = data[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mi.mesh
		mm.instance_count = pts.size()
		for i in pts.size():
			var p: Array = pts[i]
			var b := Basis(Vector3.UP, p[4]).scaled(Vector3.ONE * float(p[3]))
			mm.set_instance_transform(i, Transform3D(b, Vector3(p[0], p[1], p[2])))
		var inst := MultiMeshInstance3D.new()
		inst.name = kind
		inst.multimesh = mm
		add_child(inst)
	src.free()
