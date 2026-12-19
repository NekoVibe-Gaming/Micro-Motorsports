class_name TrafficLoop
extends Path3D
## Deko-Verkehr: geschlossene Path3D-Schleife (z. B. Club-Tal <-> Berg-Basis) mit Fahrbahnband und
## N Fahrzeugen (PackedScene), die gleichmäßig verteilt pendeln und in Kurven abbremsen.
## Mit path_json: Schleife aus Blender (rechte Spur der Hauptstraße hin/zurück + Wendekreise), ohne eigenes Fahrbahnband.

@export var points: PackedVector3Array = []
@export_file("*.json") var path_json: String = ""
## Fahrzeuge reihum (z. B. Transporter, Besucher-Auto).
@export var vehicle_scenes: Array[PackedScene] = []
@export_range(0, 8) var count: int = 2
@export var build_road_mesh: bool = true
@export var speed: float = 9.0
@export var road_width: float = 4.2
@export var road_color: Color = Color(0.52, 0.47, 0.42)
@export var tints: Array[Color] = [Color("e8541a"), Color("1f6fd8")]

var movers: Array[PathFollow3D] = []


func _ready() -> void:
	if path_json != "":
		points = load_points(path_json)
		build_road_mesh = false
	if curve == null or curve.point_count < 2:
		curve = _smooth_loop(points)
	if build_road_mesh:
		_build_road()
	var length := curve.get_baked_length()
	for i in count:
		var f := PathFollow3D.new()
		f.name = "Mover%d" % i
		f.loop = true
		f.progress = length * i / maxf(count, 1)
		add_child(f)
		if not vehicle_scenes.is_empty():
			var v := vehicle_scenes[i % vehicle_scenes.size()].instantiate() as Node3D
			f.add_child(v)
			_tint(v, tints[i % tints.size()] if not tints.is_empty() else Color.WHITE)
		movers.append(f)


func _process(delta: float) -> void:
	for f in movers:
		# vor Kurven langsamer (Richtungsänderung über 10 m)
		var a := curve.sample_baked_with_rotation(f.progress, true).basis.z
		var b := curve.sample_baked_with_rotation(fposmod(f.progress + 10.0, curve.get_baked_length()), true).basis.z
		var k := clampf(1.0 - a.dot(b), 0.0, 1.0)
		f.progress += speed * lerpf(1.0, 0.45, clampf(k * 4.0, 0.0, 1.0)) * delta


static func load_points(path: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for p: Array in data.get("traffic_loop", []):
		out.append(Vector3(p[0], p[1], p[2]))
	return out


static func _smooth_loop(pts: PackedVector3Array) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 0.5
	var n := pts.size()
	for i in n + 1:
		var t := (pts[(i + 1) % n] - pts[(i - 1 + n) % n]) / 5.0
		c.add_point(pts[i % n], -t, t)
	return c


func _build_road() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := curve.get_baked_length()
	var steps := int(length / 1.5)
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for i in steps + 1:
		var t := curve.sample_baked_with_rotation(fposmod(i * length / steps, length), true)
		var l := t.origin - t.basis.x * road_width * 0.5 + Vector3.UP * 0.02
		var r := t.origin + t.basis.x * road_width * 0.5 + Vector3.UP * 0.02
		if i > 0:
			for v in [prev_l, l, r, prev_l, r, prev_r]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		prev_l = l
		prev_r = r
	var mi := MeshInstance3D.new()
	mi.name = "ServiceRoad"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = road_color
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)


static func _tint(n: Node, c: Color) -> void:
	var body := n.find_child("Body", true, false) as MeshInstance3D
	if body == null:
		return
	for s in body.mesh.get_surface_count():
		var base := body.mesh.surface_get_material(s) as StandardMaterial3D
		if base and base.resource_name == "Paint":
			var m := base.duplicate() as StandardMaterial3D
			m.albedo_color = c
			body.set_surface_override_material(s, m)
