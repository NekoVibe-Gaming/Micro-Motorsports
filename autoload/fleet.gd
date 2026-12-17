extends Node
## Sim-LOD für ~2.000 Fahrzeuge: eine Schleife statt _process je Fahrzeug. Fahrzeuge weiter als LOD_DIST von der Kamera
## ticken nur jeden LOD_STEP-ten Frame (mit aufgelaufener dt). Darstellung: ein MultiMesh je Fahrzeugtyp (Vertex-Farben).
const LOD_DIST := 90.0
const LOD_STEP := 4
var vehicles: Array = []
var last_ms := 0.0 # Dauer des letzten Ticks (Performance-Test)
var _mm := {} # cargo -> MultiMeshInstance3D
var _frame := 0

func register(v: Node3D) -> void:
	vehicles.append(v)

func reset() -> void:
	vehicles.clear()

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_frame += 1
	var cam := get_viewport().get_camera_3d()
	var cp := cam.global_position if cam else Vector3.ZERO
	var far2 := LOD_DIST * LOD_DIST if cam else INF
	var i := vehicles.size() - 1
	while i >= 0:
		var v = vehicles[i]
		if not is_instance_valid(v):
			vehicles[i] = vehicles.back(); vehicles.pop_back()
		else:
			v.acc += dt
			if (_frame + i) % LOD_STEP == 0 or v.position.distance_squared_to(cp) < far2:
				var d: float = v.acc; v.acc = 0.0
				if not v.tick(d):
					vehicles[i] = vehicles.back(); vehicles.pop_back()
		i -= 1
	_draw()
	last_ms = (Time.get_ticks_usec() - t0) / 1000.0

func _draw() -> void:
	var n := {}
	for v in vehicles:
		var k: String = v.cargo
		if not _mm.has(k): _mm[k] = _make(k)
		var mm: MultiMesh = _mm[k].multimesh
		var j: int = n.get(k, 0)
		if j >= mm.instance_count: mm.instance_count = 0; mm.instance_count = j * 2 + 64 # wächst; Puffer neu
		mm.set_instance_transform(j, v.transform)
		n[k] = j + 1
	for k in _mm: _mm[k].multimesh.visible_instance_count = n.get(k, 0)

func _make(cargo: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh_for(cargo); mm.instance_count = 64
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = Art.mat(Color.WHITE)
	add_child(mi)
	return mi

## Fügt die Primitive aus Art.vehicle zu einem Mesh mit Vertex-Farben zusammen (Toon-Shader nutzt COLOR).
static func mesh_for(cargo: String) -> ArrayMesh:
	var tmp := Node3D.new(); Art.vehicle(tmp, cargo)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for m in tmp.get_children():
		var col: Color = m.material_override.get_shader_parameter("albedo")
		var a: Array = m.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var xf: Transform3D = m.transform
		for k in a[Mesh.ARRAY_INDEX]:
			st.set_color(col); st.set_normal((xf.basis * ns[k]).normalized()); st.add_vertex(xf * vs[k])
	tmp.free()
	return st.commit()
