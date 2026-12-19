class_name Flora
extends Node3D
## Landschafts-Bäume als MultiMesh: Meshes aus flora.glb (TreeA/TreeB/Pine), Positionen aus flora.json
## ({Name: [[x, y, z, scale, yaw], ...]}, von tools/blender/world_island.py erzeugt).

@export var mesh_scene: PackedScene
@export_file("*.json") var points_json: String = ""
## Sichtweite für Gras/Blumen-MultiMeshes (m, Abstand zum AABB-Zentrum der ganzen Gruppe).
@export var grass_range: float = 900.0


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
		if kind.begins_with("Grass") or kind.begins_with("Flower"):
			# Bodendecker: kein Schattenwurf, blendet in der Ferne aus (Tausende Instanzen)
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			inst.visibility_range_end = grass_range
			inst.visibility_range_end_margin = grass_range * 0.25
			inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(inst)
	src.free()
