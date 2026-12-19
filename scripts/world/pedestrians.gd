class_name Pedestrians
extends MultiMeshInstance3D
## Passanten auf den Gehwegen: ein MultiMesh (Mesh aus pedestrian.glb, Slot "Shirt" je Instanz eingefärbt),
## Wegpunkt-Schleifen aus town_traffic.json ("sidewalks"), Schritt-Wippen + leichtes Schwanken.

@export var mesh_scene: PackedScene
@export_file("*.json") var path_json: String = ""
@export_range(0, 400) var count: int = 90
@export var shirt_colors: Array[Color] = [Color("d8432f"), Color("2f6fd8"), Color("f2c230"), Color("2fae6f"), Color("f2f2ee"),
	Color("8a4fc2"), Color("ef8a2a"), Color("26a6a6")]

var _loops: Array[Curve3D] = []
var _state: PackedFloat32Array = []  # je Passant: loop, s, speed, dir, phase
var _t: float = 0.0


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path_json))
	for w: Array in data.get("sidewalks", []):
		var c := Curve3D.new()
		c.bake_interval = 0.5
		for p: Array in w:
			c.add_point(Vector3(p[0], p[1], p[2]))
		c.add_point(Vector3(w[0][0], w[0][1], w[0][2]))
		_loops.append(c)
	var src := mesh_scene.instantiate()
	var mesh := ((src.find_child("Pedestrian", true, false) as MeshInstance3D).mesh as ArrayMesh).duplicate() as ArrayMesh
	src.free()
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s) as StandardMaterial3D
		if m and m.resource_name == "Shirt":
			m = m.duplicate() as StandardMaterial3D
			m.vertex_color_use_as_albedo = true
			mesh.surface_set_material(s, m)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = count if not _loops.is_empty() else 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_state.resize(multimesh.instance_count * 5)
	for i in multimesh.instance_count:
		var l := rng.randi_range(0, _loops.size() - 1)
		_state[i * 5] = l
		_state[i * 5 + 1] = rng.randf() * _loops[l].get_baked_length()
		_state[i * 5 + 2] = rng.randf_range(1.0, 1.6)
		_state[i * 5 + 3] = 1.0 if rng.randf() < 0.5 else -1.0
		_state[i * 5 + 4] = rng.randf() * TAU
		multimesh.set_instance_color(i, shirt_colors[i % shirt_colors.size()].lerp(Color.WHITE, rng.randf() * 0.15))


func _process(delta: float) -> void:
	_t += delta
	for i in multimesh.instance_count:
		var c := _loops[int(_state[i * 5])]
		var length := c.get_baked_length()
		var dir := _state[i * 5 + 3]
		var s := fposmod(_state[i * 5 + 1] + _state[i * 5 + 2] * dir * delta, length)
		_state[i * 5 + 1] = s
		var p := c.sample_baked(s)
		var q := c.sample_baked(fposmod(s + dir * 0.6, length))
		var ph := _t * _state[i * 5 + 2] * 5.5 + _state[i * 5 + 4]
		# Seitlich versetzt (Gegenverkehr auf dem Gehweg) + Wippen
		var fwd := (q - p).normalized() if q.distance_squared_to(p) > 0.0001 else Vector3.FORWARD
		var side := fwd.cross(Vector3.UP) * 0.45 * dir
		var b := Basis.looking_at(fwd, Vector3.UP).rotated(fwd, sin(ph) * 0.06)
		multimesh.set_instance_transform(i, Transform3D(b, p + side + Vector3.UP * absf(sin(ph)) * 0.06))
