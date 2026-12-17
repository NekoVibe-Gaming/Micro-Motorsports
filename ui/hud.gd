extends CanvasLayer
## HUD: oben Status + Tempo, rechts Auftrags-Feed, links Ziele, unten Bau-Toolbar, Gebäude-Panel, Wochenbericht, Menü.
## Tasten: Leertaste Pause, 1/2/3 Tempo, R Straße, K Kreisel, X Abriss, I Info, H Heatmap, F5/F9 Speichern/Laden, Esc Menü.
const WD := ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
const CARGO := {"parts": ["Teile", Art.PAL.parts], "car": ["Rennwagen", Art.PAL.car]}
@export var builder: Node
@export var heatmap: Node3D
@export var camera: Camera3D
var money := Label.new()
var rep := Label.new()
var date := Label.new()
var badge := Label.new()
var feed := VBoxContainer.new()
var info_panel := PanelContainer.new()
var info_label := Label.new()
var report := PanelContainer.new()
var report_label := Label.new()
var tools := {}
var selected: Node = null
var _speed_btns := {}
var _t := 0.0
var menu := PanelContainer.new()
var menu_box := VBoxContainer.new()
var goals_label := Label.new()
var toast := Label.new()
var _toast_t := 0.0
var _speed_before := 1.0

func _ready() -> void:
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.theme = _theme()
	add_child(root)
	# Oben
	var top := _panel(root, Control.PRESET_CENTER_TOP, Vector2(0, 12))
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 22); top.add_child(hb)
	for l in [money, rep, date, badge]: hb.add_child(l)
	badge.add_theme_color_override("font_color", Art.PAL.track.darkened(0.2))
	for s in [0.0, 1.0, 2.0, 3.0]:
		var b := _btn(hb, "II" if s == 0.0 else "%d×" % s, func(): GameClock.speed = s)
		b.toggle_mode = true; _speed_btns[s] = b
	# Rechts: Aufträge
	var right := _panel(root, Control.PRESET_TOP_RIGHT, Vector2(-12, 80))
	var rv := VBoxContainer.new(); right.add_child(rv)
	var h := Label.new(); h.text = "Aufträge"; h.add_theme_font_size_override("font_size", 22); rv.add_child(h)
	feed.custom_minimum_size.x = 260; rv.add_child(feed)
	# Unten: Toolbar
	var bot := _panel(root, Control.PRESET_CENTER_BOTTOM, Vector2(0, -12))
	var tb := HBoxContainer.new(); bot.add_child(tb)
	tools.road = _btn(tb, "Straße [R]", func(): set_tool("road"))
	tools.roundabout = _btn(tb, "Kreisel [K]", func(): set_tool("roundabout"))
	tools.demolish = _btn(tb, "Abriss [X]", func(): set_tool("demolish"))
	tools.info = _btn(tb, "Info [I]", func(): set_tool("info"))
	tools.heat = _btn(tb, "Verkehr [H]", toggle_heatmap)
	for k in tools: tools[k].toggle_mode = true
	# Gebäude-Info
	info_panel = _panel(root, Control.PRESET_BOTTOM_LEFT, Vector2(12, -12))
	info_panel.add_child(info_label); info_panel.visible = false
	# Wochenbericht
	report = _panel(root, Control.PRESET_CENTER, Vector2.ZERO)
	var vb := VBoxContainer.new(); report.add_child(vb)
	var rh := Label.new(); rh.text = "Wochenbericht"; rh.add_theme_font_size_override("font_size", 26); vb.add_child(rh)
	vb.add_child(report_label)
	_btn(vb, "Weiter", func(): report.visible = false)
	report.visible = false
	# Ziele (Onboarding)
	var gp := _panel(root, Control.PRESET_TOP_LEFT, Vector2(12, 80))
	var gv := VBoxContainer.new(); gp.add_child(gv)
	var gh := Label.new(); gh.text = "Ziele"; gh.add_theme_font_size_override("font_size", 22); gv.add_child(gh)
	gv.add_child(goals_label)
	# Toast + Menü
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); toast.position.y -= 90; toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(toast)
	menu = _panel(root, Control.PRESET_CENTER, Vector2.ZERO); menu.add_child(menu_box)
	menu_box.custom_minimum_size.x = 320; menu_box.add_theme_constant_override("separation", 10)
	SaveSystem.saved.connect(func(): show_toast("Gespeichert"))
	if not SaveSystem.started: open_menu(true)
	else: menu.visible = false
	EventManager.race_finished.connect(show_report)
	OrderManager.changed.connect(_rebuild_feed)
	GameClock.day_passed.connect(func(_d): _rebuild_feed())
	set_tool("road")
	_rebuild_feed()

func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	var p := StyleBoxFlat.new(); p.bg_color = Color(1.0, 0.98, 0.94, 0.92); p.set_corner_radius_all(14)
	p.set_content_margin_all(12); p.shadow_color = Color(0.3, 0.25, 0.4, 0.15); p.shadow_size = 6
	t.set_stylebox("panel", "PanelContainer", p)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var b := StyleBoxFlat.new(); b.set_corner_radius_all(10); b.set_content_margin_all(8)
		b.bg_color = {"normal": Color(0.92, 0.90, 0.96), "hover": Color(0.86, 0.90, 0.98), "pressed": Art.PAL.workshop, "hover_pressed": Art.PAL.workshop.lightened(0.1)}[st]
		t.set_stylebox(st, "Button", b)
	t.set_color("font_color", "Label", Color(0.27, 0.24, 0.33))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", Color(0.27, 0.24, 0.33))
	return t

func _panel(root: Control, preset: int, off: Vector2) -> PanelContainer:
	var p := PanelContainer.new(); root.add_child(p)
	p.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset in [Control.PRESET_CENTER_TOP, Control.PRESET_CENTER_BOTTOM, Control.PRESET_CENTER] else (Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_TOP_RIGHT else Control.GROW_DIRECTION_END)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN if preset in [Control.PRESET_CENTER_BOTTOM, Control.PRESET_BOTTOM_LEFT] else (Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER else Control.GROW_DIRECTION_END)
	p.position += off
	return p

func _btn(parent: Control, text: String, f: Callable) -> Button:
	var b := Button.new(); b.text = text; b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(f); parent.add_child(b)
	return b

func set_tool(t: String) -> void:
	builder.enabled = t in ["road", "roundabout", "demolish"]
	if builder.enabled: builder.mode = t
	for k in ["road", "roundabout", "demolish", "info"]: tools[k].button_pressed = t == k
	if builder.enabled: select(null)

## Titel (title=true) oder Pause-Menü. Pausiert die Uhr.
func open_menu(title := false) -> void:
	for c in menu_box.get_children(): c.queue_free()
	var h := Label.new(); h.text = "Micro Motorsports" if title else "Pause"
	h.add_theme_font_size_override("font_size", 34); h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; menu_box.add_child(h)
	if not menu.visible: _speed_before = maxf(GameClock.speed, 1.0)
	GameClock.speed = 0.0
	if title:
		_btn(menu_box, "Neues Spiel", close_menu)
		if SaveSystem.has_save(): _btn(menu_box, "Fortsetzen", func(): SaveSystem.started = true; SaveSystem.load_game())
	else:
		_btn(menu_box, "Weiter", close_menu)
		_btn(menu_box, "Speichern [F5]", func(): SaveSystem.save(); close_menu())
		if SaveSystem.has_save(): _btn(menu_box, "Laden [F9]", SaveSystem.load_game)
		_btn(menu_box, "Neues Spiel", SaveSystem.new_game)
	_btn(menu_box, "Beenden", func(): get_tree().quit())
	menu.visible = true

func close_menu() -> void:
	SaveSystem.started = true
	menu.visible = false; GameClock.speed = _speed_before

func show_toast(t: String) -> void:
	toast.text = t; _toast_t = 2.0

## Onboarding-Ziele der Startregion, zustandsbasiert (überleben Laden).
func goals() -> Array:
	var main := builder.get_parent()
	var w: Node = main.get_node_or_null("Werkstatt"); var k: Node = main.get_node_or_null("Kartbahn"); var c: Node = main.get_node_or_null("Hügelstadt")
	var linked := func(a: Node, b: Node) -> bool: return a != null and b != null and TrafficSim.route(a.cell, b.cell).size() >= 2
	return [["Teilelieferant → Werkstatt verbinden", get_tree().get_nodes_in_group("supplier").any(func(s): return linked.call(s, w))],
		["Werkstatt → Kartbahn verbinden", linked.call(w, k)],
		["Hügelstadt → Kartbahn (Zuschauer)", linked.call(c, k)],
		["Erstes Rennen mit eigenem Wagen", EventManager.player_races > 0],
		["Werkstatt-Lizenz: 5.000 € + 50 Ruf", Economy.money >= 5000 and Economy.reputation >= 50]]

func toggle_heatmap() -> void:
	heatmap.visible = not heatmap.visible
	tools.heat.button_pressed = heatmap.visible

func select(b: Node) -> void:
	selected = b
	info_panel.visible = b != null
	if b != null: info_label.text = b.info()

func show_report(r: Dictionary) -> void:
	var pl: String = ", ".join(r.places.map(func(p): return "P%d" % p)) if r.places.size() > 0 else "kein eigener Starter"
	report_label.text = "Woche %d · %s\nSieger: %s\nEigene Plätze: %s\nZuschauer: %d  →  Tickets %d €\nPreisgeld: %d €\nStraßenunterhalt: -%d €\nRuf: %+d" % [r.week, r.track, r.winner, pl, r.fans, r.tickets, r.prize, r.upkeep, r.rep]
	report.visible = true

func _rebuild_feed() -> void:
	for c in feed.get_children(): c.queue_free()
	if OrderManager.orders.is_empty():
		var l := Label.new(); l.text = "Keine offenen Aufträge"; l.modulate.a = 0.6; feed.add_child(l)
	for o in OrderManager.orders:
		var row := HBoxContainer.new(); feed.add_child(row)
		var dot := ColorRect.new(); dot.custom_minimum_size = Vector2(10, 32); dot.color = CARGO[o.cargo][1]; row.add_child(dot)
		var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(v)
		var l := Label.new(); l.text = "%s → %s  %d/%d" % [CARGO[o.cargo][0], o.to.name, o.delivered, o.amount]; v.add_child(l)
		var bar := ProgressBar.new(); bar.show_percentage = false; bar.custom_minimum_size.y = 6
		var left := OrderManager.days_left(o)
		bar.max_value = 6; bar.value = clampi(left, 0, 6)
		var fill := StyleBoxFlat.new(); fill.set_corner_radius_all(3); fill.bg_color = Color(0.5, 0.82, 0.55) if left > 2 else (Color(1.0, 0.8, 0.35) if left > 0 else Color(0.95, 0.4, 0.4))
		bar.add_theme_stylebox_override("fill", fill); v.add_child(bar)

func _process(dt: float) -> void:
	_t += dt
	if _t < 0.1: return
	_t = 0.0
	money.text = "%s €" % _fmt(Economy.money)
	rep.text = "Ruf %d" % Economy.reputation
	date.text = "Woche %d · %s" % [GameClock.day / 7 + 1, WD[GameClock.day % 7]]
	badge.text = "EVENT-WOCHENENDE" if EventManager.is_weekend() else ""
	for s in _speed_btns: _speed_btns[s].button_pressed = GameClock.speed == s
	if selected != null and is_instance_valid(selected): info_label.text = selected.info()
	var gl := goals(); var txt := ""
	for g in gl: txt += ("✔ " if g[1] else "○ ") + g[0] + "\n"
	if gl.all(func(g): return g[1]): txt += "Vertical Slice geschafft!"
	goals_label.text = txt.strip_edges()
	_toast_t -= 0.1; toast.visible = _toast_t > 0.0

static func _fmt(n: int) -> String:
	var s := str(absi(n)); var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out; s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE: GameClock.speed = 1.0 if GameClock.speed == 0 else 0.0
			KEY_1: GameClock.speed = 1.0
			KEY_2: GameClock.speed = 2.0
			KEY_3: GameClock.speed = 3.0
			KEY_R: set_tool("road")
			KEY_I: set_tool("info")
			KEY_K: set_tool("roundabout")
			KEY_X: set_tool("demolish")
			KEY_F5: SaveSystem.save()
			KEY_F9: SaveSystem.load_game()
			KEY_H: toggle_heatmap()
			KEY_ESCAPE:
				if menu.visible:
					if SaveSystem.started: close_menu()
				elif selected != null or report.visible: select(null); report.visible = false
				else: open_menu()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not builder.enabled:
		var hit = Plane.PLANE_XZ.intersects_ray(camera.project_ray_origin(e.position), camera.project_ray_normal(e.position))
		if hit == null: return
		var best: Node = null
		for b in get_tree().get_nodes_in_group("building"):
			if b.position.distance_to(hit) < (5.0 if best == null else best.position.distance_to(hit)): best = b
		select(best)
