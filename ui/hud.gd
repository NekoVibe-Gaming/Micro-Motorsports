extends CanvasLayer
## HUD: oben Status + Tempo, rechts Auftrags-Feed, links Ziele, unten Bau-Toolbar, Gebäude-Panel, Wochenbericht, Menü.
## Tasten: Leertaste Pause, 1/2/3 Tempo, R Straße, S Schnellstraße, K Kreisel, X Abriss, I Info, H Heatmap, L Lizenzen,
## F5/F9 Speichern/Laden, Esc Menü. M6: Lizenz-Panel (Tiers + Regionen), Gebäude setzen (Werkstatt/Tuner/Depot).
## M7: Fabrik + Überführung [U] (T4), eigene Strecke + Streckeneditor [E] + Rennserie im Lizenz-Panel (T5).
const WD := ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
const CARGO := {"parts": ["Teile", Art.PAL.parts], "car": ["Rennwagen", Art.PAL.car]}
@export var builder: Node
@export var heatmap: Node3D
@export var camera: Camera3D
var _rebind := "" # Aktion, die auf die nächste Taste wartet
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
var license := PanelContainer.new()
var license_box := VBoxContainer.new()
var _sold := 0 # an Städte verkaufte Wagen (Ziel Tier 4)
## Werkzeug -> benötigtes Tier
const TOOL_TIER := {"roundabout": 2, "bridge": 2, "tunnel": 2, "priority": 3, "expressway": 3, "place:workshop": 2, "place:tuner": 3, "place:depot": 3,
	"overpass": 4, "place:factory": 4, "place:circuit": 5, "layout": 5}
const MODES := ["road", "expressway", "overpass", "bridge", "tunnel", "priority", "roundabout", "light", "demolish", "info", "layout", "place:workshop", "place:tuner", "place:depot", "place:factory", "place:circuit"]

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
	var tb := HFlowContainer.new(); tb.custom_minimum_size.x = 1500; tb.alignment = FlowContainer.ALIGNMENT_CENTER; bot.add_child(tb) # 2 Reihen
	tools.road = _btn(tb, "Straße [R]", func(): set_tool("road"))
	tools.expressway = _btn(tb, "Schnellstraße [S]", func(): set_tool("expressway"))
	tools.overpass = _btn(tb, "Überführung [U]", func(): set_tool("overpass"))
	tools.bridge = _btn(tb, "Brücke [B]", func(): set_tool("bridge"))
	tools.tunnel = _btn(tb, "Tunnel [T]", func(): set_tool("tunnel"))
	tools.priority = _btn(tb, "Prioritätsspur [P]", func(): set_tool("priority"))
	tools.roundabout = _btn(tb, "Kreisel [K]", func(): set_tool("roundabout"))
	tools.light = _btn(tb, "Ampel [G]", func(): set_tool("light"))
	for k in ["workshop", "tuner", "depot", "factory", "circuit"]:
		tools["place:" + k] = _btn(tb, "", func(): set_tool("place:" + k))
	Settings.changed.connect(_place_labels); _place_labels()
	Settings.changed.connect(_relabel); _relabel()
	tools.layout = _btn(tb, "Editor [E]", func(): set_tool("layout"))
	tools.demolish = _btn(tb, "Abriss [X]", func(): set_tool("demolish"))
	tools.info = _btn(tb, "Info [I]", func(): set_tool("info"))
	tools.heat = _btn(tb, "Verkehr [H]", toggle_heatmap)
	tools.license = _btn(tb, "Lizenzen [L]", toggle_license)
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
	# Lizenzen (Tiers + Regionen)
	license = _panel(root, Control.PRESET_CENTER_LEFT, Vector2(12, 0)); license.add_child(license_box)
	license_box.custom_minimum_size.x = 340; license.visible = false
	Progress.changed.connect(_rebuild_license); Economy.changed.connect(_rebuild_license)
	_rebuild_license()
	# Toast + Menü
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); toast.position.y -= 90; toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(toast)
	menu = _panel(root, Control.PRESET_CENTER, Vector2.ZERO); menu.add_child(menu_box)
	menu_box.custom_minimum_size.x = 320; menu_box.add_theme_constant_override("separation", 10)
	SaveSystem.saved.connect(func(): show_toast("Gespeichert"))
	if not SaveSystem.started: open_menu(true)
	else: menu.visible = false
	EventManager.week_finished.connect(show_report)
	OrderManager.changed.connect(_rebuild_feed)
	OrderManager.delivered.connect(func(o): if o.to.kind == "city": _sold += 1)
	GameClock.day_passed.connect(func(_d): _rebuild_feed())
	builder.layout_done.connect(func(ok, chk):
		if ok: show_toast("Layout gebaut · Bewertung %.2f · %d €" % [chk.rating, chk.cost])
		elif chk.is_empty(): show_toast("Ungültig: 4–16 Punkte, max. %d Felder von der Strecke, Länge 16–90" % preload("res://scripts/building.gd").LAYOUT_RANGE)
		else: show_toast("Zu teuer: %d €" % chk.cost))
	set_tool("road")
	_rebuild_feed()
	if SaveSystem.started and SaveSystem.pending.is_empty() and not Settings.tutorial_done: start_tutorial()

func _place_labels() -> void:
	var names := {"workshop": "Werkstatt", "tuner": "Tuner", "depot": "Depot", "factory": "Fabrik", "circuit": "Strecke"}
	for k in names: tools["place:" + k].text = "%s %s €" % [tr(names[k]), _fmt(Progress.PLACEABLE[k][0])]

## Tutorial oben Mitte unter der Statusleiste.
func start_tutorial() -> void:
	var r := get_child(0) as Control
	var old := r.get_node_or_null("Tutorial"); if old: old.free()
	var t := preload("res://ui/tutorial.gd").new(); t.name = "Tutorial"; t.hud = self
	r.add_child(t)
	t.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	t.grow_horizontal = Control.GROW_DIRECTION_BOTH; t.position.y += 80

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
	b.pressed.connect(func(): Audio.play("click")); b.pressed.connect(f); parent.add_child(b)
	return b

func set_tool(t: String) -> void:
	if Progress.tier < TOOL_TIER.get(t, 1): show_toast("Ab Tier %d [L]" % TOOL_TIER[t]); Audio.play("error"); return
	if t == "layout":
		var target: Node = selected if selected != null and is_instance_valid(selected) and selected.is_in_group("circuit") else get_tree().get_first_node_in_group("circuit")
		if target == null: show_toast("Erst eigene Strecke bauen"); return
		builder.layout_target = target
		show_toast("%s: Punkte klicken, Rechtsklick schließt die Runde" % Loc.n(target.name))
	builder.enabled = t != "info"
	if builder.enabled: builder.mode = t
	for k in MODES: tools[k].button_pressed = t == k
	if builder.enabled and t != "layout": select(null)

## Titel (title=true) oder Pause-Menü. Pausiert die Uhr.
func open_menu(title := false) -> void:
	for c in menu_box.get_children(): c.queue_free()
	var h := Label.new(); h.text = "Micro Motorsports" if title else "Pause"
	h.add_theme_font_size_override("font_size", 34); h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; menu_box.add_child(h)
	if not menu.visible: _speed_before = maxf(GameClock.speed, 1.0)
	GameClock.speed = 0.0
	if title:
		_btn(menu_box, "Neues Spiel", func():
			close_menu()
			if not Settings.tutorial_done: start_tutorial())
		if SaveSystem.has_save(): _btn(menu_box, "Fortsetzen", func(): SaveSystem.started = true; SaveSystem.load_game())
		_btn(menu_box, "Garage & Rennen (Prototyp)", func():
			GameClock.speed = 1.0; get_tree().change_scene_to_file("res://scenes/world/diorama_world.tscn"))
	else:
		_btn(menu_box, "Weiter", close_menu)
		_btn(menu_box, "Speichern [F5]", func(): SaveSystem.save(); close_menu())
		if SaveSystem.has_save(): _btn(menu_box, "Laden [F9]", SaveSystem.load_game)
		_btn(menu_box, "Neues Spiel", SaveSystem.new_game)
	_btn(menu_box, "Einstellungen", open_settings.bind(title))
	_btn(menu_box, "Beenden", func(): get_tree().quit())
	menu.visible = true

## Einstellungen im Menü: Lautstärken, Vollbild, VSync, Schatten, Tutorial neu starten.
func open_settings(title := false) -> void:
	for c in menu_box.get_children(): c.queue_free()
	var h := Label.new(); h.text = "Einstellungen"; h.add_theme_font_size_override("font_size", 30); menu_box.add_child(h)
	for b in [["Master", "Gesamt"], ["Music", "Musik"], ["SFX", "Effekte"], ["Engine", "Motoren"]]:
		var row := HBoxContainer.new(); menu_box.add_child(row)
		var l := Label.new(); l.text = b[1]; l.custom_minimum_size.x = 110; row.add_child(l)
		var sl := HSlider.new(); sl.max_value = 1.0; sl.step = 0.05; sl.value = Settings.vol[b[0]]; sl.name = b[0]
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sl.focus_mode = Control.FOCUS_NONE
		sl.value_changed.connect(func(v): Settings.set_value(b[0], v)); row.add_child(sl)
	var lr := HBoxContainer.new(); menu_box.add_child(lr)
	var ll := Label.new(); ll.text = "Sprache"; ll.custom_minimum_size.x = 110; lr.add_child(ll)
	var ob := OptionButton.new(); ob.name = "lang"; ob.focus_mode = Control.FOCUS_NONE; lr.add_child(ob)
	for o in [["", "Auto"], ["de", "Deutsch"], ["en", "English"]]: ob.add_item(o[1])
	ob.selected = ["", "de", "en"].find(Settings.lang)
	ob.item_selected.connect(func(i): Settings.set_value("lang", ["", "de", "en"][i]); open_settings(title))
	for o in [["fullscreen", "Vollbild"], ["vsync", "VSync"], ["shadows", "Schatten"], ["daynight", "Tag/Nacht"]]:
		var cb := CheckBox.new(); cb.text = o[1]; cb.button_pressed = Settings.get(o[0]); cb.focus_mode = Control.FOCUS_NONE; cb.name = o[0]
		cb.toggled.connect(func(on): Settings.set_value(o[0], on)); menu_box.add_child(cb)
	_btn(menu_box, "Tastenbelegung", open_keys.bind(title))
	_btn(menu_box, "Tutorial neu starten", func():
		Settings.set_value("tutorial_done", false); close_menu(); start_tutorial())
	_btn(menu_box, "Zurück", open_menu.bind(title))

const KEY_LABELS := {"cam_up": "Kamera hoch", "cam_down": "Kamera runter", "cam_left": "Kamera links", "cam_right": "Kamera rechts",
	"cam_rot_l": "Drehen links", "cam_rot_r": "Drehen rechts", "road": "Straße", "expressway": "Schnellstraße", "overpass": "Überführung",
	"bridge": "Brücke", "tunnel": "Tunnel", "priority": "Prioritätsspur", "roundabout": "Kreisel", "light": "Ampel", "layout": "Editor",
	"demolish": "Abriss", "info": "Info", "heatmap": "Verkehr", "license": "Lizenzen", "pause": "Pause", "speed_1": "Tempo 1",
	"speed_2": "Tempo 2", "speed_3": "Tempo 3", "quicksave": "Schnellspeichern", "quickload": "Schnellladen"}

func _do(a: String) -> void:
	match a:
		"pause": GameClock.speed = 1.0 if GameClock.speed == 0 else 0.0
		"speed_1", "speed_2", "speed_3": GameClock.speed = float(a.right(1))
		"heatmap": toggle_heatmap()
		"license": toggle_license()
		"quicksave": SaveSystem.save()
		"quickload": SaveSystem.load_game()
		_: set_tool(a)

## Tastenbelegung: Klick auf Taste, dann neue Taste drücken (Esc bricht ab). Doppelte werden getauscht.
func open_keys(title := false) -> void:
	for c in menu_box.get_children(): c.queue_free()
	var h := Label.new(); h.text = "Tastenbelegung"; h.add_theme_font_size_override("font_size", 30); menu_box.add_child(h)
	var g := GridContainer.new(); g.columns = 4; menu_box.add_child(g)
	for a in Settings.keys:
		var l := Label.new(); l.text = KEY_LABELS.get(a, a); l.custom_minimum_size.x = 150; g.add_child(l)
		var b := Button.new(); b.name = a; b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size.x = 90
		b.text = "…" if _rebind == a else Settings.key_name(a); b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.pressed.connect(func(): _rebind = a; open_keys(title)); g.add_child(b)
	_btn(menu_box, "Standard", func(): Settings.reset_keys(); open_keys(title))
	_btn(menu_box, "Zurück", open_settings.bind(title))

## Werkzeug-Buttons zeigen die aktuelle Taste.
func _relabel() -> void:
	for t in tools:
		var a: String = {"heat": "heatmap"}.get(t, t)
		if Settings.keys.has(a) and tools[t] is Button:
			var b: Button = tools[t]
			if not b.has_meta("src"): b.set_meta("src", b.text)
			var src: String = b.get_meta("src")
			b.text = tr(src).left(tr(src).rfind("[")) + "[%s]" % Settings.key_name(a)

func close_menu() -> void:
	SaveSystem.started = true
	menu.visible = false; GameClock.speed = _speed_before

func show_toast(t: String) -> void:
	toast.text = t; _toast_t = 2.0

## Ziele je Tier, zustandsbasiert (überleben Laden).
func goals(t: int = Progress.tier) -> Array:
	var main := builder.get_parent()
	var has := func(k: String) -> bool: return get_tree().get_nodes_in_group(k).size() > 0
	if t == 2:
		return [["Küste oder Gebirge freischalten [L]", Progress.regions.size() > 1],
			["Zweite Werkstatt bauen", get_tree().get_nodes_in_group("workshop").size() > 1],
			["Rennen auf einer zweiten Strecke", get_tree().get_nodes_in_group("track").size() > 1 and EventManager.player_races > 1],
			[_lic(3), Progress.tier >= 3]]
	if t >= 5:
		return [["Eigene Strecke bauen", has.call("circuit")],
			[tr("Layout im Streckeneditor zeichnen [E]").replace("[E]", "[%s]" % Settings.key_name("layout")), get_tree().get_nodes_in_group("circuit").any(func(c): return c.rating > 0)],
			["Rennserie planen [L]", EventManager.season > 0],
			["Metropole freischalten", Progress.regions.has("metro")],
			["Eine Meisterschaft beenden", EventManager.season > 1 or (EventManager.season == 1 and EventManager.series.is_empty())]]
	if t == 4:
		return [["Fabrik bauen", has.call("factory")],
			["Wagen an eine Stadt verkaufen", OrderManager.done > 0 and Progress.has("car_sales") and _sold > 0],
			["Überführung bauen [U]", builder.segments.any(func(sg): return sg.lanes == TrafficSim.OVERPASS)],
			["Steppe freischalten", Progress.regions.has("steppe")],
			[_lic(5), Progress.tier >= 5]]
	if t >= 3:
		return [["Tuningfirma bauen", has.call("tuner")],
			["Depot als Puffer bauen", has.call("depot")],
			["Getunten Wagen ins Rennen schicken", EventManager.last_report.get("tuned", 0) > 0 or Progress.team_races > 2],
			["Küste und Gebirge freischalten", Progress.regions.has("coast") and Progress.regions.has("mountain")],
			["Team-Level 3", Progress.team_level() >= 3],
			[_lic(4), Progress.tier >= 4]]
	var w: Node = main.get_node_or_null("Werkstatt"); var k: Node = main.get_node_or_null("Kartbahn"); var c: Node = main.get_node_or_null("Hügelstadt")
	var linked := func(a: Node, b: Node) -> bool: return a != null and b != null and TrafficSim.route(a.cell, b.cell).size() >= 2
	return [["Teilelieferant → Werkstatt verbinden", get_tree().get_nodes_in_group("supplier").any(func(s): return linked.call(s, w))],
		["Werkstatt → Kartbahn verbinden", linked.call(w, k)],
		["Hügelstadt → Kartbahn (Zuschauer)", linked.call(c, k)],
		["Erstes Rennen mit eigenem Wagen", EventManager.player_races > 0],
		[_lic(2), Progress.tier >= 2]]

func _lic(t: int) -> String:
	var d: Array = Progress.TIERS[t - 1]
	return tr("%s-Lizenz: %s € + %s Ruf [L]") % [tr(d[0]), _fmt(d[1]), _fmt(d[2])]

func toggle_license() -> void:
	license.visible = not license.visible
	tools.license.button_pressed = license.visible
	_rebuild_license()

func _rebuild_license() -> void:
	if not license.visible: return
	for c in license_box.get_children(): c.queue_free()
	var h := Label.new(); h.add_theme_font_size_override("font_size", 22)
	h.text = tr("Tier %d · %s") % [Progress.tier, tr(Progress.TIERS[Progress.tier - 1][0])]; license_box.add_child(h)
	var n := Progress.next_tier()
	if not n.is_empty():
		var b := _btn(license_box, tr("Tier %d: %s\n%s € + %d Ruf → %s") % [Progress.tier + 1, tr(n[0]), _fmt(n[1]), n[2], tr(n[3])], func():
			if Progress.tier_up(): show_toast("Tier %d freigeschaltet" % Progress.tier))
		b.disabled = not Progress.can_tier_up()
	var rh := Label.new(); rh.text = "Regionen"; rh.add_theme_font_size_override("font_size", 20); license_box.add_child(rh)
	for id in Progress.REGIONS:
		var r: Dictionary = Progress.REGIONS[id]
		if Progress.regions.has(id):
			var l := Label.new(); l.text = "✔ %s (%s)" % [tr(r.name), tr(r.event)]; license_box.add_child(l)
		else:
			var b := _btn(license_box, tr("%s (%s): %s € + %d Ruf · ab Tier %d") % [tr(r.name), tr(r.event), _fmt(r.money), r.rep, r.tier], func():
				if Progress.unlock(id): show_toast("%s freigeschaltet" % tr(r.name)))
			b.disabled = not Progress.can_unlock(id)
	if not Progress.has("series"): return
	var sh := Label.new(); sh.text = "Rennserie"; sh.add_theme_font_size_override("font_size", 20); license_box.add_child(sh)
	if EventManager.series.is_empty():
		var cal := series_calendar()
		var b := _btn(license_box, tr("Saison planen: %s\n%s €") % [" → ".join(cal.map(Loc.n)), _fmt(EventManager.SERIES_FEE)], func():
			if EventManager.start_series(series_calendar()): show_toast("Saison %d geplant" % EventManager.season))
		b.disabled = cal.size() < 2 or not Economy.can_pay(EventManager.SERIES_FEE) or get_tree().get_nodes_in_group("circuit").is_empty()
	else:
		var se := EventManager.series
		var l := Label.new(); l.text = tr("Saison %d · Runde %d/%d · nächste: %s\n%s") % [se.season, se.round + 1, se.calendar.size(), EventManager.series_track(),
			"\n".join(EventManager.standings().slice(0, 5).map(func(e): return "%s  %d" % [Loc.n(e[0]), e[1]]))]
		license_box.add_child(l)

## Standard-Kalender: eigene Strecken zuerst, dann Strecken mit höchstem Preisgeld-Faktor, max. 6 Runden.
func series_calendar() -> Array:
	var t := get_tree().get_nodes_in_group("track")
	t.sort_custom(func(a, b): return a.own and not b.own or (a.own == b.own and a.prize_mult > b.prize_mult))
	return t.slice(0, 6).map(func(n): return String(n.name))

func toggle_heatmap() -> void:
	heatmap.visible = not heatmap.visible
	tools.heat.button_pressed = heatmap.visible

func select(b: Node) -> void:
	selected = b
	info_panel.visible = b != null
	if b != null: info_label.text = b.info()

func show_report(_w: Dictionary) -> void:
	report_label.text = EventManager.week_text()
	report.visible = true

func _rebuild_feed() -> void:
	for c in feed.get_children(): c.queue_free()
	if OrderManager.orders.is_empty():
		var l := Label.new(); l.text = "Keine offenen Aufträge"; l.modulate.a = 0.6; feed.add_child(l)
	for o in OrderManager.orders:
		if o.buffer: continue
		var row := HBoxContainer.new(); feed.add_child(row)
		var dot := ColorRect.new(); dot.custom_minimum_size = Vector2(10, 32); dot.color = CARGO[o.cargo][1]; row.add_child(dot)
		var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(v)
		var l := Label.new(); l.text = "%s → %s  %d/%d" % [tr(CARGO[o.cargo][0]), Loc.n(o.to.name), o.delivered, o.amount]; v.add_child(l)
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
	rep.text = tr("Ruf %d") % Economy.reputation
	date.text = tr("Woche %d · %s") % [GameClock.day / 7 + 1, tr(WD[GameClock.day % 7])] + " · " + tr(Weather.NAMES[Weather.kind])
	badge.text = "EVENT-WOCHENENDE" if EventManager.is_weekend() else ""
	for s in _speed_btns: _speed_btns[s].button_pressed = GameClock.speed == s
	if selected != null and is_instance_valid(selected): info_label.text = selected.info()
	var gl := goals(); var txt := ""
	for g in gl: txt += ("✔ " if g[1] else "○ ") + tr(g[0]) + "\n"
	if gl.all(func(g): return g[1]): txt += tr("Tier %d gemeistert!") % Progress.tier
	for k in TOOL_TIER: tools[k].disabled = Progress.tier < TOOL_TIER[k]
	goals_label.text = txt.strip_edges()
	_toast_t -= 0.1; toast.visible = _toast_t > 0.0

static func _fmt(n: int) -> String:
	var s := str(absi(n)); var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out; s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if _rebind != "":
			if e.keycode != KEY_ESCAPE: Settings.bind_key(_rebind, e.physical_keycode if e.physical_keycode else e.keycode)
			_rebind = ""; open_keys(); get_viewport().set_input_as_handled(); return
		for a in Settings.keys:
			if not a.begins_with("cam_") and e.is_action_pressed(a): _do(a); return
		if e.keycode == KEY_ESCAPE:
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
