class_name TrafficLoop
extends Path3D
## Deko-Verkehr: geschlossene Path3D-Schleife (z. B. Club-Tal <-> Berg-Basis) mit Fahrbahnband und
## N Fahrzeugen (PackedScene), die gleichmäßig verteilt pendeln und in Kurven abbremsen.
## Mit path_json: Schleife aus Blender (rechte Spur der Hauptstraße hin/zurück + Wendekreise), ohne eigenes Fahrbahnband.
## Alle Schleifen teilen eine Registry: Abstands-Check (Fahrzeug voraus, auch fremde Schleifen) und Kreuzungs-Reservierung
## (wer zuerst kommt, fährt; andere warten vor der Haltelinie). Fahrzeuge mit SirenL/SirenR blinken blau (Glow + OmniLight).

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
## Schlüssel in path_json["loops"] (z. B. &"country", &"town_a"); leer = altes Format "traffic_loop".
@export var loop_key: String = ""
## Fahrzeuge ohne Lack-Tönung (Polizei, Feuerwehr) behalten ihre Originalfarben.
@export var untinted: Array[PackedScene] = []
@export var min_gap: float = 3.0
@export var look_ahead: float = 14.0

var movers: Array[PathFollow3D] = []
var _junction_spans: Array[Vector3] = []  # (s_in, s_out, junction_id)
var _sirens: Array[Dictionary] = []
var _t: float = 0.0

static var _all: Array[PathFollow3D] = []
static var _junction_owner: Dictionary = {}
static var junctions: PackedVector3Array = []
static var junction_radius: float = 8.0


func _ready() -> void:
	if path_json != "":
		points = load_points(path_json, loop_key)
		build_road_mesh = false
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path_json))
		for j: Array in data.get("junctions", []):
			if not junctions.has(Vector3(j[0], j[1], j[2])):
				junctions.append(Vector3(j[0], j[1], j[2]))
		junction_radius = data.get("junction_radius", junction_radius)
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
			var sc := vehicle_scenes[i % vehicle_scenes.size()]
			var v := sc.instantiate() as Node3D
			v.name = "Vehicle"
			f.add_child(v)
			if not untinted.has(sc):
				_tint(v, tints[i % tints.size()] if not tints.is_empty() else Color.WHITE)
			_setup_sirens(v, i)
		f.set_meta(&"v", speed)
		f.set_meta(&"stuck", 0.0)
		movers.append(f)
		_all.append(f)
	_build_junction_spans()


func _exit_tree() -> void:
	for f in movers:
		_all.erase(f)
		for k in _junction_owner.keys():
			if _junction_owner[k] == f:
				_junction_owner.erase(k)


func _process(delta: float) -> void:
	_t += delta
	var length := curve.get_baked_length()
	for f in movers:
		# vor Kurven langsamer (Richtungsänderung über 10 m)
		var a := curve.sample_baked_with_rotation(f.progress, true).basis.z
		var b := curve.sample_baked_with_rotation(fposmod(f.progress + 10.0, length), true).basis.z
		var k := clampf(1.0 - a.dot(b), 0.0, 1.0)
		var target := speed * lerpf(1.0, 0.45, clampf(k * 4.0, 0.0, 1.0))
		var stuck: float = f.get_meta(&"stuck")
		if stuck < 6.0:  # nach 6 s Stillstand kurz "durchschlängeln" (Deadlock-Schutz)
			target = minf(target, _gap_limit(f))
			target = minf(target, _junction_limit(f, length))
		var v: float = f.get_meta(&"v")
		v = move_toward(v, target, (9.0 if target < v else 3.5) * delta)
		f.set_meta(&"v", v)
		f.set_meta(&"stuck", 0.0 if v > 0.3 else (stuck + delta if stuck < 8.0 else 0.0))
		f.progress += v * delta
	_animate_sirens()


## Höchstgeschwindigkeit wegen Fahrzeug voraus (alle Schleifen, gleiche Fahrtrichtung, gleiche Spur).
func _gap_limit(f: PathFollow3D) -> float:
	var p := f.global_position
	var fwd := -f.global_basis.z
	var right := f.global_basis.x
	var lim := INF
	for o in _all:
		if o == f or not is_instance_valid(o):
			continue
		var d := o.global_position - p
		var along := d.dot(fwd)
		if along <= 0.0 or along > look_ahead or absf(d.dot(right)) > 1.6 or fwd.dot(-o.global_basis.z) < 0.3:
			continue
		lim = minf(lim, maxf(0.0, (along - min_gap - 4.0) / (look_ahead - min_gap - 4.0)) * speed)
	return lim


## Kreuzung: reservieren, wenn frei; sonst vor der Einfahrt anhalten. Freigabe nach Ausfahrt.
func _junction_limit(f: PathFollow3D, length: float) -> float:
	var lim := INF
	for span in _junction_spans:
		var j := int(span.z)
		var to_in := fposmod(span.x - f.progress, length)
		var inside := fposmod(f.progress - span.x, length) < fposmod(span.y - span.x, length)
		var holder: Variant = _junction_owner.get(j)
		if holder != null and not is_instance_valid(holder):
			_junction_owner.erase(j)
			holder = null
		if inside:
			if holder == null:
				_junction_owner[j] = f
		elif holder == f:
			_junction_owner.erase(j)
		elif to_in < 9.0:
			if holder == null:
				_junction_owner[j] = f
			else:
				lim = minf(lim, maxf(0.0, to_in - 1.5) * 1.2)
	return lim


func _build_junction_spans() -> void:
	_junction_spans.clear()
	var length := curve.get_baked_length()
	for j in junctions.size():
		var c := junctions[j]
		var s_in := -1.0
		var s := 0.0
		while s < length:
			var inside := curve.sample_baked(s).distance_to(c) < junction_radius
			if inside and s_in < 0.0:
				s_in = s
			elif not inside and s_in >= 0.0:
				_junction_spans.append(Vector3(s_in, s, j))
				s_in = -1.0
			s += 1.0
		if s_in >= 0.0:
			_junction_spans.append(Vector3(s_in, length, j))


## Blaulicht: SirenL/SirenR abwechselnd hell (eigene Material-Kopien) + kleines blaues OmniLight.
func _setup_sirens(v: Node3D, i: int) -> void:
	var l := v.find_child("SirenL", true, false) as MeshInstance3D
	var r := v.find_child("SirenR", true, false) as MeshInstance3D
	if l == null or r == null:
		return
	var mats: Array[StandardMaterial3D] = []
	for mi in [l, r]:
		var m := (mi.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.emission_enabled = true
		m.emission = Color(0.15, 0.35, 1.0)
		mi.set_surface_override_material(0, m)
		mats.append(m)
	var light := OmniLight3D.new()
	light.light_color = Color(0.2, 0.4, 1.0)
	light.omni_range = 7.0
	light.position = (l.get_aabb().get_center() + r.get_aabb().get_center()) * 0.5 + Vector3(0, 0.4, 0)
	v.add_child(light)
	_sirens.append({"mats": mats, "light": light, "phase": i * 0.37})


func _animate_sirens() -> void:
	for s in _sirens:
		var t := fmod(_t * 2.6 + float(s.phase), 1.0)
		var on_l := t < 0.5 and fmod(t * 8.0, 2.0) < 1.0
		var on_r := t >= 0.5 and fmod(t * 8.0, 2.0) < 1.0
		var mats: Array = s.mats
		(mats[0] as StandardMaterial3D).emission_energy_multiplier = 14.0 if on_l else 0.4
		(mats[1] as StandardMaterial3D).emission_energy_multiplier = 14.0 if on_r else 0.4
		(s.light as OmniLight3D).light_energy = 3.0 if (on_l or on_r) else 0.0


static func load_points(path: String, key: String = "") -> PackedVector3Array:
	var out := PackedVector3Array()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var pts: Array = data.get("loops", {}).get(key, []) if key != "" else data.get("traffic_loop", [])
	for p: Array in pts:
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
