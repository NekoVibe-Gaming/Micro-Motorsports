class_name BuildTool
extends Node3D
## Bauwerkzeug: Straße ziehen (links), löschen (rechts / Abriss), Gebäude setzen (T = drehen). Auswahl ohne Werkzeug.
signal tool_changed(tool: String)
signal clicked(world_pos: Vector3, cell: Vector2i)
signal place_site(kind: String, rect: Rect2i, entrance: Vector2i)
const SITES := {
	"workshop": {"size": Vector2i(3, 2), "cost": 2500, "fame": 20, "name": "Werkstatt", "desc": "Eigene Werkstatt mit neuem Kart. Braucht Ersatzteile vom Depot."},
	"depot": {"size": Vector2i(3, 3), "cost": 1500, "fame": 10, "name": "Teile-Depot", "desc": "Liefert Ersatzteil-Kisten per Lkw an verbundene Werkstätten."},
	"sprint": {"size": Vector2i(18, 10), "cost": 4500, "fame": 35, "name": "Sprint-Strecke", "desc": "Weitere Sprint-Strecke für Kart und Rallye."},
	"drift": {"size": Vector2i(13, 13), "cost": 8000, "fame": 60, "name": "Drift-Pass", "desc": "Kurvige Drift-Strecke, alle Klassen, höhere Prämien."},
	"rally": {"size": Vector2i(17, 12), "cost": 12000, "fame": 90, "name": "Rallye-Etappe", "desc": "Schotter-Etappe für Rallye und GT."},
	"gt": {"size": Vector2i(22, 13), "cost": 25000, "fame": 200, "name": "GT-Ring", "desc": "Großer GT-Ring, nur GT-Wagen, höchste Prämien."},
}
@export var camera: Camera3D
var tool := ""
var site_kind := ""
var rot := 0
var _drag := 0 ## 1 = bauen, 2 = löschen
var _last := Vector2i(-99, -99)
var _ghost: MeshInstance3D
var _hover := Vector2i.ZERO

func _ready() -> void:
	_ghost = MeshInstance3D.new(); _ghost.visible = false; add_child(_ghost)

func set_tool(t: String, kind := "") -> void:
	tool = t; site_kind = kind; _drag = 0
	_ghost.visible = t != ""
	tool_changed.emit(t)

static func entrance_for(size: Vector2i, r: int) -> Vector2i:
	return [Vector2i(size.x / 2, size.y), Vector2i(size.x, size.y / 2), Vector2i(size.x / 2, -1), Vector2i(-1, size.y / 2)][r % 4]

func _site_rect(c: Vector2i) -> Rect2i:
	var sz: Vector2i = SITES[site_kind].size
	return Rect2i(c - sz / 2, sz)

func _mouse_cell() -> Vector2i:
	var mp := get_viewport().get_mouse_position()
	var hit = Plane.PLANE_XZ.intersects_ray(camera.project_ray_origin(mp), camera.project_ray_normal(mp))
	return GridManager.to_cell(hit) if hit != null else Vector2i(-99, -99)

func _process(_dt: float) -> void:
	if tool == "": return
	_hover = _mouse_cell()
	var k := Kit.new()
	if tool == "site":
		var r := _site_rect(_hover)
		var e := r.position + entrance_for(r.size, rot)
		var ok := GridManager.area_free(r) and GridManager.in_bounds(e) and not GridManager.blocked.has(e)
		var a := GridManager.to_world(r.position); var b := GridManager.to_world(r.end - Vector2i.ONE)
		k.box((a + b) * 0.5 + Vector3(0, 0.15, 0), Vector3(r.size.x, 0, r.size.y) * GridManager.CELL + Vector3(0, 0.2, 0), Color.WHITE)
		k.box(GridManager.to_world(e) + Vector3(0, 0.2, 0), Vector3(3.6, 0.3, 3.6), Color.WHITE)
		_ghost.material_override = Art.ghost(ok)
	else:
		var ok: bool = GridManager.can_place_road(_hover) if tool == "road" else (GridManager.is_road(_hover) and not GridManager.roads[_hover])
		k.box(GridManager.to_world(_hover) + Vector3(0, 0.15, 0), Vector3(3.8, 0.2, 3.8), Color.WHITE)
		_ghost.material_override = Art.ghost(ok if tool == "road" else not ok)
	_ghost.mesh = k.commit()
	if _drag > 0 and _hover != _last: _stroke(_last, _hover); _last = _hover

## Zieht von a nach b in 4er-Nachbarschaft (erst X, dann Y).
func _stroke(a: Vector2i, b: Vector2i) -> void:
	var c := a
	var guard := 0
	while c != b and guard < 200:
		guard += 1
		if c.x != b.x: c.x += signi(b.x - c.x)
		else: c.y += signi(b.y - c.y)
		_apply(c)

func _apply(c: Vector2i) -> void:
	if _drag == 1:
		if GridManager.can_place_road(c):
			if EconomyManager.pay(GridManager.ROAD_COST): GridManager.place_road(c)
			else: _drag = 0
	elif _drag == 2:
		if GridManager.remove_road(c): EconomyManager.earn(GridManager.ROAD_COST / 2)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("road"): set_tool("" if tool == "road" else "road"); return
	if e.is_action_pressed("demolish"): set_tool("" if tool == "remove" else "remove"); return
	if e.is_action_pressed("rotate"): rot = (rot + 1) % 4; return
	if e.is_action_pressed("ui_cancel") and tool != "": set_tool(""); get_viewport().set_input_as_handled(); return
	if not e is InputEventMouseButton: return
	var mb := e as InputEventMouseButton
	if mb.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]: return
	if not mb.pressed: _drag = 0; return
	var c := _mouse_cell()
	if tool == "":
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var mp := get_viewport().get_mouse_position()
			var hit = Plane.PLANE_XZ.intersects_ray(camera.project_ray_origin(mp), camera.project_ray_normal(mp))
			if hit != null: clicked.emit(hit, c)
		return
	if tool == "site":
		if mb.button_index == MOUSE_BUTTON_RIGHT: set_tool(""); return
		var r := _site_rect(c)
		var en := r.position + entrance_for(r.size, rot)
		if GridManager.area_free(r) and GridManager.in_bounds(en) and not GridManager.blocked.has(en):
			if EconomyManager.pay(SITES[site_kind].cost):
				place_site.emit(site_kind, r, entrance_for(r.size, rot)); set_tool("")
		else: EconomyManager.notify.emit("Hier ist kein Platz", "warn")
		return
	_drag = 1 if (mb.button_index == MOUSE_BUTTON_LEFT and tool == "road") else 2
	_last = c; _apply(c)
