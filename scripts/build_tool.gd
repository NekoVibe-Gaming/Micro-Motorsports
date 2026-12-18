extends Node3D
## Bau-Werkzeug. mode: "" (Auswahl), "road" (gerade, jeder Winkel), "curve" (Start → Bogenpunkt → Ende),
## "demolish", "place:<kind>". Shift = Winkel in 15°-Schritten einrasten. Rechtsklick = abbrechen / zurück.
## Straßen schließen an Knoten (Fangkreis) oder mitten an Straßen an (automatische Kreuzung).
signal picked(what: Dictionary) # {building: id} | {car: id} | {}
signal hint(text: String)
@export var camera: Camera3D
var mode := ""
var _a: Dictionary = {} # Startpunkt-Spezifikation
var _q = null # Bogenpunkt (Kurve)
var _ghost := MeshInstance3D.new()
var _snap := MeshInstance3D.new()
var _ctrl := MeshInstance3D.new()
var _label := Label3D.new()
var _place := Node3D.new()
var _place_rot := 0.0
var _place_ok := false
var _hover_edge := -1
var last_check := {}
var main: Node

func _ready() -> void:
	for m in [_ghost, _snap, _ctrl]: add_child(m)
	var tm := TorusMesh.new(); tm.inner_radius = 2.6; tm.outer_radius = 3.4; tm.rings = 24
	_snap.mesh = tm; _snap.material_override = Art.mat(Color(1, 1, 1, 0.8)); _snap.visible = false
	var sm := SphereMesh.new(); sm.radius = 1.2; sm.height = 2.4
	_ctrl.mesh = sm; _ctrl.material_override = Art.mat(Color(1.0, 0.75, 0.2, 0.9)); _ctrl.visible = false
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _label.font_size = 56; _label.outline_size = 12; _label.pixel_size = 0.025
	_label.no_depth_test = true; _label.render_priority = 10; _label.visible = false
	add_child(_label); add_child(_place)

func set_mode(m: String) -> void:
	mode = m; _a = {}; _q = null; _place_rot = 0.0
	for c in _place.get_children(): c.queue_free()
	if m.begins_with("place:"): _make_place_ghost(m.substr(6))
	_ghost.visible = false; _label.visible = false; _ctrl.visible = false
	hint.emit(_hint())

func _hint() -> String:
	match mode:
		"road": return "Gerade Straße: Klick = Start, Klick = Ende (Kette) · Shift = 15°-Raster · Rechtsklick = Abbrechen"
		"curve": return "Kurve: Klick = Start, Klick = Bogenpunkt, Klick = Ende · Rechtsklick = Schritt zurück"
		"demolish": return "Abriss: Straße anklicken (50 % zurück)"
		"": return ""
	return "Gebäude setzen: Klick = bauen · R / Mausrad+Shift = drehen · Rechtsklick = Abbrechen"

func ground_hit():
	var mp := get_viewport().get_mouse_position()
	return Plane.PLANE_XZ.intersects_ray(camera.project_ray_origin(mp), camera.project_ray_normal(mp))

func _process(_dt: float) -> void:
	var hit = ground_hit()
	_snap.visible = false
	if hit == null: return
	if mode == "road" or mode == "curve": _road_preview(hit)
	elif mode == "demolish": _demolish_preview(hit)
	elif mode.begins_with("place:"): _place_preview(hit)

func _end_spec(hit: Vector3) -> Dictionary:
	var ign: int = _a.get("node", -1)
	var s := Roads.resolve_spec(hit, ign)
	if not s.has("node") and not s.has("edge") and not _a.is_empty() and Input.is_key_pressed(KEY_SHIFT):
		var base := 0.0
		if _a.has("node") and Roads.degree(_a.node) > 0:
			var t := -Roads.tangent_at(Roads.nodes[_a.node].e[0], _a.node); base = atan2(t.z, t.x)
		var d: Vector3 = hit - (_q if _q != null else _a.p)
		var ang := base + snappedf(atan2(d.z, d.x) - base, deg_to_rad(15))
		var o: Vector3 = _q if _q != null else _a.p
		s.p = o + Vector3(cos(ang), 0, sin(ang)) * Vector2(d.x, d.z).length()
	return s

func _road_preview(hit: Vector3) -> void:
	var s := _end_spec(hit) if not _a.is_empty() else Roads.resolve_spec(hit)
	if s.has("node") or s.has("edge"):
		_snap.visible = true; _snap.position = s.p + Vector3.UP * 0.4
	if _a.is_empty(): _ghost.visible = false; _label.visible = false; _ctrl.visible = false; return
	var a: Vector3 = _a.p
	var cs: Array
	if mode == "curve" and _q == null:
		cs = Roads.straight(a, s.p) # Bogenpunkt wählen: Leitlinie
	elif mode == "curve":
		cs = Roads.curve(a, _q, s.p)
	else:
		cs = Roads.straight(a, s.p)
	_ctrl.visible = _q != null
	if _q != null: _ctrl.position = _q + Vector3.UP * 0.6
	if mode == "curve" and _q == null:
		var pts := Roads.sample(a, cs[0], cs[1], s.p)
		_ghost.mesh = RoadView.preview_mesh(pts); _ghost.material_override = Art.ghost(true); _ghost.visible = true
		_label.visible = true; _label.position = s.p + Vector3.UP * 4; _label.modulate = Color(1, 0.9, 0.5)
		_label.text = "Bogenpunkt setzen"
		return
	last_check = Roads.check(_a, s, cs[0], cs[1])
	_ghost.mesh = RoadView.preview_mesh(last_check.pts); _ghost.material_override = Art.ghost(last_check.ok); _ghost.visible = true
	_label.visible = true; _label.position = s.p + Vector3.UP * 4
	_label.modulate = Color(0.75, 1, 0.8) if last_check.ok else Color(1, 0.55, 0.5)
	_label.text = "%d m · %s €%s" % [last_check.len, Company.fmt(last_check.cost), "" if last_check.ok else "\n" + last_check.why]
	if last_check.x.size() > 0 and last_check.ok: _label.text += "\n+%d Kreuzung%s" % [last_check.x.size(), "en" if last_check.x.size() > 1 else ""]

func _demolish_preview(hit: Vector3) -> void:
	var f := Roads.find_edge(hit, 6.0)
	_hover_edge = f.get("e", -1)
	_ghost.visible = _hover_edge >= 0
	if _ghost.visible:
		_ghost.mesh = RoadView.preview_mesh(Roads.edges[_hover_edge].pts); _ghost.material_override = Art.ghost(false)
		_label.visible = true; _label.position = f.p + Vector3.UP * 4; _label.modulate = Color(1, 0.7, 0.6)
		_label.text = "Abreißen +%s €" % Company.fmt(int(Roads.edges[_hover_edge].len * Roads.COST_M * 0.5))
	else: _label.visible = false

func _make_place_ghost(kind: String) -> void:
	var def: Dictionary = Company.DEFS[kind]
	var sz: Vector2 = def.size
	var b := BoxMesh.new(); b.size = Vector3(sz.x, 6, sz.y)
	var mi := MeshInstance3D.new(); mi.mesh = b; mi.position.y = 3; _place.add_child(mi)
	var e := CylinderMesh.new(); e.top_radius = 3; e.bottom_radius = 3; e.height = 0.4
	var en := MeshInstance3D.new(); en.mesh = e; en.position = Vector3(0, 0.3, sz.y / 2 + 9); en.material_override = Art.mat(Color(1, 1, 1, 0.8)); _place.add_child(en)

func _place_preview(hit: Vector3) -> void:
	var kind := mode.substr(6)
	var def: Dictionary = Company.DEFS[kind]
	var sz: Vector2 = def.size
	_place.position = Vector3(snappedf(hit.x, 1.0), 0, snappedf(hit.z, 1.0)); _place.rotation.y = _place_rot
	var why := ""
	if Company.tier < def.tier: why = "Ab Stufe %d" % def.tier
	elif not Economy.can_pay(def.cost): why = "Zu wenig Geld"
	else: why = main.can_place(kind, _place.position, _place_rot)
	_place_ok = why == ""
	(_place.get_child(0) as MeshInstance3D).material_override = Art.ghost(_place_ok)
	_label.visible = true; _label.position = _place.position + Vector3.UP * 12
	_label.modulate = Color(0.75, 1, 0.8) if _place_ok else Color(1, 0.55, 0.5)
	_label.text = "%s · %s €%s" % [def.name, Company.fmt(def.cost), "" if _place_ok else "\n" + why]

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_R and mode.begins_with("place:"):
		_place_rot += PI / 4; get_viewport().set_input_as_handled(); return
	if e is InputEventMouseButton and e.pressed and mode.begins_with("place:") and Input.is_key_pressed(KEY_SHIFT) and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_place_rot += PI / 12 * (1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1); get_viewport().set_input_as_handled(); return
	if not (e is InputEventMouseButton and e.pressed): return
	var hit = ground_hit()
	if hit == null: return
	if e.button_index == MOUSE_BUTTON_RIGHT:
		if mode == "curve" and _q != null: _q = null
		elif not _a.is_empty(): _a = {}; _ghost.visible = false; _label.visible = false; _ctrl.visible = false
		else: set_mode(""); picked.emit({})
		get_viewport().set_input_as_handled()
		return
	if e.button_index != MOUSE_BUTTON_LEFT: return
	get_viewport().set_input_as_handled()
	match mode:
		"": _pick(hit)
		"road", "curve": _road_click(hit)
		"demolish":
			if _hover_edge >= 0 and Roads.edges.has(_hover_edge):
				var d: Dictionary = Roads.edges[_hover_edge]
				if Roads.nodes[d.a].anchor != "" and Roads.nodes[d.b].anchor != "" and false: return
				Roads.remove(_hover_edge); Audio.play("build", 0.7); _hover_edge = -1
		_:
			if mode.begins_with("place:") and _place_ok:
				main.place_building(mode.substr(6), _place.position, _place_rot)
				Audio.play("build")
				set_mode("")

func _road_click(hit: Vector3) -> void:
	if _a.is_empty():
		_a = Roads.resolve_spec(hit); return
	if mode == "curve" and _q == null:
		var s := _end_spec(hit)
		_q = s.p; return
	var s := _end_spec(hit)
	var cs: Array = Roads.curve(_a.p, _q, s.p) if mode == "curve" else Roads.straight(_a.p, s.p)
	var made := Roads.build(_a, s, cs[0], cs[1])
	if made.is_empty():
		Audio.play("error"); return
	Audio.play("build")
	var last: int = made[made.size() - 1]
	var d: Dictionary = Roads.edges[last]
	_a = {"node": d.b, "p": Roads.nodes[d.b].p}
	_q = null
	if Roads.nodes[d.b].anchor != "": _a = {}; _ghost.visible = false; _label.visible = false

## Auswahl: Rennwagen in Garagen (Bildschirmnähe), sonst Gebäude unter dem Mauszeiger.
func _pick(hit: Vector3) -> void:
	var mp := get_viewport().get_mouse_position()
	for b in get_tree().get_nodes_in_group("buildings"):
		for s in b.car_spots:
			if camera.is_position_behind(s.pos): continue
			if camera.unproject_position(s.pos + Vector3.UP).distance_to(mp) < 34.0:
				picked.emit({"car": s.car}); Audio.play("click"); return
	var id := Roads.blocker_at(hit, 2.0)
	if id != "" and Company.bs.has(id):
		picked.emit({"building": id}); Audio.play("click"); return
	picked.emit({})
