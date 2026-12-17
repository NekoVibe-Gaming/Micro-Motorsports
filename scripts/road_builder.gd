extends Node3D
## Nur aktiv wenn enabled. mode "road": Linksklick Start, zweiter Klick baut (Kette), Rechtsklick abbrechen.
## mode "demolish": Klick auf Segment reißt ab (50 % zurück). mode "roundabout": Klick auf Straßenknoten.
## mode "expressway": wie road, 2 Spuren (Tier 3). mode "place:<kind>": Gebäude setzen (Tier 2–5).
## mode "overpass" (Tier 4): Überführung, kreuzt andere Straßen kreuzungsfrei. mode "layout" (Tier 5): Streckeneditor –
## Linksklick setzt Kontrollpunkte für layout_target, Rechtsklick schließt die Runde (>= 4 Punkte).
const COST_PER_TILE := 10
const EXPRESS_PER_TILE := 25
const ROUNDABOUT_COST := 150
const OVERPASS_PER_TILE := 60
const OVERPASS := 3 # = TrafficSim.OVERPASS
## 0.9: Ampel (mode "light", Klick auf Knoten), Brücke [B] / Tunnel [T] (kreuzungsfrei, T2), Prioritätsspur [P] (T3).
const LIGHT_COST := 80
const LANES := {"expressway": 2, "overpass": 3, "bridge": 4, "tunnel": 5, "priority": 6}
const TILE_COST := {2: EXPRESS_PER_TILE, 3: OVERPASS_PER_TILE, 4: 35, 5: 40, 6: 18}
const FEATURE := {2: "expressway", 3: "overpass", 4: "bridge", 5: "tunnel", 6: "priority"}
const LIFT := {3: 2.0, 4: 2.2}
var lights := {} # Vector3i -> Node3D (Mast), Lampen [x-Achse, z-Achse]
@export var camera: Camera3D
var enabled := true
var mode := "road"
var segments: Array[Dictionary] = [] # {a, b, mesh, lanes, cost}
var rbs := {} # Vector3i -> Mesh
var _start = null # Vector3i oder null
var layout_target: Node = null
var layout_pts: Array = [] # Streckeneditor: [[x, z], ...]
var _preview := MeshInstance3D.new()
signal layout_done(ok: bool, chk: Dictionary)
var _mat: Material
var _ghost := MeshInstance3D.new()
var _net := MeshInstance3D.new() # ebenerdiges Straßennetz als ein Mesh (Gehweg, Asphalt, Markierungen, Haltelinien)
var _dirty := false
const GROUND := [1, 2, 6]

func _ready() -> void:
	_mat = Art.mat(Art.PAL.asphalt)
	_ghost.mesh = BoxMesh.new()
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(1, 1, 1, 0.4)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost.material_override = gm
	_ghost.visible = false
	add_child(_ghost)
	_net.material_override = Art.mat(Color.WHITE); add_child(_net)
	TrafficSim.network_changed.connect(func(): _dirty = true)
	_preview.mesh = ImmediateMesh.new(); _preview.material_override = Art.mat(Art.PAL.kerb_r); add_child(_preview)

func _mouse_cell():
	var mp := get_viewport().get_mouse_position()
	var hit = Plane.PLANE_XZ.intersects_ray(camera.project_ray_origin(mp), camera.project_ray_normal(mp))
	return null if hit == null else TrafficSim.snap(hit)

func _process(_dt: float) -> void:
	if _dirty: _dirty = false; _rebuild_net()
	var c = _mouse_cell()
	if not enabled: _start = null
	if not (mode == "road" or LANES.has(mode)): _start = null
	if mode != "layout": layout_pts.clear()
	var im := _preview.mesh as ImmediateMesh
	im.clear_surfaces()
	if layout_pts.size() > 0 and c != null:
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for p in layout_pts + [[c.x, c.z], layout_pts[0]]: im.surface_add_vertex(Vector3(p[0], 0.3, p[1]) * Vector3(TrafficSim.GRID, 1, TrafficSim.GRID))
		im.surface_end()
	_ghost.visible = _start != null and c != null and c != _start
	if _ghost.visible:
		_place_segment(_ghost, _start, c)
	var ph := TrafficSim.light_green(Vector3.RIGHT)
	for l in lights.values():
		l.get_child(0).material_override = Art.mat(Color(0.45, 0.85, 0.5) if ph else Art.PAL.kerb_r)
		l.get_child(1).material_override = Art.mat(Art.PAL.kerb_r if ph else Color(0.45, 0.85, 0.5))

func _unhandled_input(e: InputEvent) -> void:
	if not (enabled and e is InputEventMouseButton and e.pressed):
		return
	if e.button_index == MOUSE_BUTTON_RIGHT:
		_start = null
		if mode == "layout" and layout_target and layout_pts.size() >= 4:
			var chk: Dictionary = layout_target.layout_check(layout_pts)
			var ok: bool = layout_target.set_layout(layout_pts.duplicate())
			layout_done.emit(ok, chk)
			if ok: layout_pts.clear()
	elif e.button_index == MOUSE_BUTTON_LEFT:
		var c = _mouse_cell()
		if c == null:
			return
		if mode == "demolish":
			demolish_at(c); return
		if mode == "roundabout":
			place_roundabout(c); return
		if mode == "light":
			place_light(c); return
		if mode == "layout":
			layout_pts.append([c.x, c.z]); return
		if mode.begins_with("place:"):
			get_parent().place_building(mode.substr(6), c); return
		if _start == null:
			_start = c
		elif c != _start:
			build(_start, c, false, LANES.get(mode, 1))
			_start = c

## Baukosten: Kacheln × Preis × Regionsfaktor (Gebirge = Tunnel ×2). -1 = gesperrte Region.
func cost_of(a: Vector3i, b: Vector3i, lanes := 1) -> int:
	var cost := 0
	var cells := TrafficSim.segment_cells(a, b)
	for i in cells.size():
		if not Progress.is_open(cells[i]) or (TrafficSim.blocked.has(cells[i]) and not lanes in TrafficSim.CROSSFREE): return -1
		if i > 0: cost += TILE_COST.get(lanes, COST_PER_TILE) * (1 if lanes == TrafficSim.TUNNEL else Progress.cost_mult(cells[i]))
	return cost

## Baut Straße a→b mit Mesh, falls bezahlbar und Region frei.
func build(a: Vector3i, b: Vector3i, free := false, lanes := 1) -> bool:
	if FEATURE.has(lanes) and not (free or Progress.has(FEATURE[lanes])): return false
	var cost := cost_of(a, b, lanes)
	if a == b or cost < 0 or not (free or Economy.can_pay(cost)):
		return false
	if not free: Economy.add(-cost)
	if lanes in GROUND: # Darstellung übernimmt das Netz-Mesh
		var n := Node3D.new(); n.add_to_group("road"); add_child(n)
		TrafficSim.add_road(a, b, lanes)
		segments.append({"a": a, "b": b, "mesh": n, "lanes": lanes, "cost": cost})
		return true
	var m := MeshInstance3D.new(); m.mesh = BoxMesh.new()
	m.material_override = Art.mat(Art.PAL.rock.darkened(0.3)) if lanes == TrafficSim.TUNNEL else _mat
	m.add_child(_line(0.0, Art.PAL.kerb_r if lanes == TrafficSim.PRIORITY else Art.PAL.line)); add_child(m); m.add_to_group("road")
	if lanes == 2 or lanes == TrafficSim.BRIDGE: m.add_child(_line(-1.2)); m.add_child(_line(1.2))
	_place_segment(m, a, b, lanes)
	var half := Vector3(a).distance_to(Vector3(b)) * TrafficSim.GRID / 2.0
	if LIFT.has(lanes): # Pfeiler
		for z in [-0.6, 0.6]:
			Art.cyl(m, 0.35, 0.45, LIFT[lanes], Vector3(0, -LIFT[lanes] / 2, z * half), Art.PAL.wall, 8)
	if lanes == TrafficSim.BRIDGE: # Geländer + Fahrbahnrand: aus der Spielkamera gut erkennbar
		m.material_override = Art.mat(Art.PAL.asphalt.lightened(0.25))
		for x in [-TrafficSim.ROAD_W / 2, TrafficSim.ROAD_W / 2]:
			var r := Art.box(m, Vector3(0.18, 0.45, half * 2.0 + 2.5), Vector3(x, 0.25, 0), Art.PAL.wall); r.set_meta("rail", true)
			var k := Art.box(m, Vector3(0.2, 0.08, half * 2.0 + 2.5), Vector3(x, 0.5, 0), Art.PAL.kerb_r); k.set_meta("rail", true)
		for z in [-0.2, 0.2]:
			Art.cyl(m, 0.3, 0.4, LIFT[lanes], Vector3(0, -LIFT[lanes] / 2, z * half), Art.PAL.wall, 8)
	if lanes == TrafficSim.TUNNEL: # Portale
		for z in [-1.0, 1.0]:
			Art.cyl(m, 3.4, 3.8, 2.8, Vector3(0, 1.4, z * half), Art.PAL.rock, 4).rotation.y = PI / 4
	TrafficSim.add_road(a, b, lanes)
	segments.append({"a": a, "b": b, "mesh": m, "lanes": lanes, "cost": cost})
	return true

func _line(x: float, col := Art.PAL.line) -> MeshInstance3D:
	var l := MeshInstance3D.new(); l.mesh = BoxMesh.new(); l.material_override = Art.mat(col); l.position.x = x
	return l

static func _len(a: Vector3i, b: Vector3i) -> int:
	return maxi(absi(b.x - a.x), absi(b.z - a.z))

## Reißt das Segment ab, das Zelle c am nächsten liegt (Erstattung 50 %).
func demolish_at(c: Vector3i) -> bool:
	var p := Vector2(c.x, c.z)
	var best := -1; var bd := 0.6
	for i in segments.size():
		var s: Dictionary = segments[i]
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(s.a.x, s.a.z), Vector2(s.b.x, s.b.z)))
		if d < bd: bd = d; best = i
	if best < 0:
		return false
	var s: Dictionary = segments.pop_at(best)
	s.mesh.queue_free()
	TrafficSim.remove_road(s.a, s.b, s.lanes)
	Economy.add(s.cost / 2)
	for r in rbs.keys():
		if not TrafficSim.is_road(r): _remove_rb(r)
	for r in lights.keys():
		if not TrafficSim.is_road(r): _remove_light(r)
	return true

func place_roundabout(c: Vector3i, free := false) -> bool:
	if rbs.has(c) or not TrafficSim.is_road(c) or not (free or (Progress.has("roundabout") and Economy.can_pay(ROUNDABOUT_COST))):
		return false
	if not free: Economy.add(-ROUNDABOUT_COST)
	var m := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = TrafficSim.GRID * 0.62; cm.bottom_radius = TrafficSim.GRID * 0.62; cm.height = 0.12; cm.radial_segments = 16; cm.rings = 1; m.mesh = cm
	m.material_override = _mat; m.position = Vector3(c) * TrafficSim.GRID + Vector3.UP * 0.01
	var isl := MeshInstance3D.new(); var im := CylinderMesh.new()
	im.top_radius = TrafficSim.GRID * 0.26; im.bottom_radius = TrafficSim.GRID * 0.28; im.height = 0.3; im.radial_segments = 12; im.rings = 1; isl.mesh = im
	isl.material_override = Art.mat(Art.PAL.grass_dark); isl.position.y = 0.1; m.add_child(isl)
	add_child(m); rbs[c] = m
	TrafficSim.set_roundabout(c, true)
	return true

## Ampel auf Straßenknoten (nicht auf Kreisel).
func place_light(c: Vector3i, free := false) -> bool:
	if lights.has(c) or rbs.has(c) or not TrafficSim.is_road(c) or not (free or (Progress.has("light") and Economy.can_pay(LIGHT_COST))):
		return false
	if not free: Economy.add(-LIGHT_COST)
	var pole := Node3D.new(); pole.position = Vector3(c) * TrafficSim.GRID + Vector3(1, 0, 1) * TrafficSim.ROAD_W * 0.62; add_child(pole); pole.scale = Vector3.ONE * 1.6
	Art.cyl(pole, 0.25, 0.25, 0.25, Vector3(-0.15, 1.75, 0), Art.PAL.tire, 8) # Lampe x
	Art.cyl(pole, 0.25, 0.25, 0.25, Vector3(0.15, 1.75, 0), Art.PAL.tire, 8) # Lampe z
	Art.cyl(pole, 0.08, 0.1, 1.6, Vector3(0, 0.8, 0), Art.PAL.tire, 6)
	lights[c] = pole
	TrafficSim.set_light(c, true)
	return true

func _remove_light(c: Vector3i) -> void:
	lights[c].queue_free(); lights.erase(c); TrafficSim.set_light(c, false)

func _remove_rb(c: Vector3i) -> void:
	rbs[c].queue_free(); rbs.erase(c); TrafficSim.set_roundabout(c, false)

## Für SaveSystem.
func to_data() -> Dictionary:
	return {"roads": segments.map(func(s): return [s.a.x, s.a.z, s.b.x, s.b.z, s.lanes]),
		"roundabouts": rbs.keys().map(func(c): return [c.x, c.z]), "lights": lights.keys().map(func(c): return [c.x, c.z])}

func from_data(d: Dictionary) -> void:
	for r in d.get("roads", []): build(Vector3i(r[0], 0, r[1]), Vector3i(r[2], 0, r[3]), true, int(r[4]) if r.size() > 4 else 1)
	for r in d.get("roundabouts", []): place_roundabout(Vector3i(r[0], 0, r[1]), true)
	for r in d.get("lights", []): place_light(Vector3i(r[0], 0, r[1]), true)

func clear() -> void:
	for s in segments: s.mesh.queue_free(); TrafficSim.remove_road(s.a, s.b, s.lanes)
	segments.clear()
	for r in rbs.keys(): _remove_rb(r)
	for r in lights.keys(): _remove_light(r)

func _place_segment(m: MeshInstance3D, a: Vector3i, b: Vector3i, lanes := 1) -> void:
	var pa := Vector3(a) * TrafficSim.GRID
	var pb := Vector3(b) * TrafficSim.GRID
	var dist := pa.distance_to(pb)
	(m.mesh as BoxMesh).size = Vector3(TrafficSim.ROAD_W * (1.35 if lanes == 2 else 1.0), 0.1, dist + TrafficSim.ROAD_W)
	for l in m.get_children(): # Mittellinie(n)
		if l.mesh is BoxMesh and not l.has_meta("rail"): (l.mesh as BoxMesh).size = Vector3(0.14, 0.02, dist); l.position.y = 0.06
	m.position = (pa + pb) / 2.0 + Vector3.UP * LIFT.get(lanes, 0.0)
	m.look_at_from_position(m.position, pb, Vector3.UP)

## Netz-Mesh aus den ebenerdigen Kanten: Gehweg (breit, hell), Asphalt, gestrichelte Mittellinie (Schnellstraße: doppelt),
## Kreuzungen ohne Mittellinie mit Haltelinien. Ein Mesh mit Vertex-Farben (Toon-Shader).
func _rebuild_net() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
	var g := TrafficSim.GRID
	var w := TrafficSim.ROAD_W
	var nodes := {}
	var es := []
	for e in TrafficSim.ground:
		var pa: Vector3 = TrafficSim.graph.get_point_position(e.x); var pb: Vector3 = TrafficSim.graph.get_point_position(e.y)
		var ca := TrafficSim.snap(pa); var cb := TrafficSim.snap(pb)
		var ww := w * (1.35 if TrafficSim.wide.has(ca) and TrafficSim.wide.has(cb) else 1.0)
		es.append([pa, pb, ca, cb, ww]); nodes[ca] = maxf(nodes.get(ca, 0.0), ww); nodes[cb] = maxf(nodes.get(cb, 0.0), ww)
	var walk := Art.PAL.walk; var asph := Art.PAL.asphalt; var line := Art.PAL.line
	for l in [[walk, 1.0, 0.03], [asph, 0.0, 0.06]]:
		for e in es: _quad(st, e[0], e[1], e[4] / 2.0 + l[1], l[2], l[0])
		for c in nodes: _disc(st, Vector3(c) * g, nodes[c] / 2.0 + l[1], l[2], l[0])
	for e in es:
		var ja: bool = TrafficSim.degree(e[2]) > 2; var jb: bool = TrafficSim.degree(e[3]) > 2
		var ew: float = e[4]; var e0: Vector3 = e[0]; var e1: Vector3 = e[1]
		var d: Vector3 = (e1 - e0).normalized(); var len: float = e0.distance_to(e1)
		var s0: float = ew * 0.55 if ja else 0.0; var s1: float = len - (ew * 0.55 if jb else 0.0)
		var pr := TrafficSim.prio.has(e[2]) and TrafficSim.prio.has(e[3])
		var col: Color = Art.PAL.kerb_r if pr else (Art.PAL.lane_y if e[4] > w else line)
		var right := d.cross(Vector3.UP)
		var offs := [-0.12, 0.12] if e[4] > w else [0.0]
		var t: float = s0
		while t < s1 - 0.05:
			var t2: float = minf(t + (s1 - s0 if ew > w else 1.0), s1)
			for o in offs: _quad(st, e[0] + d * t + right * o, e[0] + d * t2 + right * o, 0.06, 0.075, col)
			t = t2 + 0.8
		for j in [[ja, e[0], d], [jb, e[1], -d]]: # Haltelinie auf der ankommenden Spur
			if not j[0]: continue
			var dd: Vector3 = j[2]; var rr := (-dd).cross(Vector3.UP)
			var p0: Vector3 = j[1] + dd * (e[4] * 0.55) + rr * 0.15
			_quad(st, p0, p0 + rr * (e[4] / 2.0 - 0.3), 0.12, 0.075, line)
	_net.mesh = st.commit() if es.size() > 0 else null
	if get_parent().has_method("clear_trees"): get_parent().clear_trees()

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, hw: float, y: float, col: Color) -> void:
	var r := (b - a).normalized().cross(Vector3.UP) * hw
	var v := [a - r, b - r, b + r, a + r]
	st.set_color(col)
	for k in [0, 1, 2, 0, 2, 3]: st.add_vertex(v[k] + Vector3.UP * y)

func _disc(st: SurfaceTool, c: Vector3, r: float, y: float, col: Color) -> void:
	st.set_color(col)
	for i in 12:
		var a0 := TAU * i / 12.0; var a1 := TAU * (i + 1) / 12.0
		for p in [Vector3.ZERO, Vector3(cos(a1), 0, sin(a1)) * r, Vector3(cos(a0), 0, sin(a0)) * r]: st.add_vertex(c + p + Vector3.UP * y)
