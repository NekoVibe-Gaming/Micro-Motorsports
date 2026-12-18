extends CanvasLayer
## HUD: Status (Rang/Ruhm/Geld), Zeitsteuerung, Bauleiste, Rennkalender, Meldungen, Follow-Cam-Anzeige, Ziele, Werkstatt-Menü.
var main: Node
var _money: Label
var _rank: Label
var _fame: ProgressBar
var _day: Label
var _tracks: VBoxContainer
var _feed: VBoxContainer
var _follow: PanelContainer
var _follow_l: Label
var _goal: Label
var _tools := {}
var _speed_btns := []
var _panel: Control
var _t := 0.0
var _won := false
var _bought := false
const INK := Color(0.16, 0.17, 0.2)
const ACCENT := Color(0.95, 0.5, 0.18)

static func card(pad := 12, col := Color(1, 1, 1, 0.94)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = col; s.set_corner_radius_all(14)
	s.shadow_color = Color(0.25, 0.18, 0.1, 0.18); s.shadow_size = 8; s.shadow_offset = Vector2(0, 3)
	s.set_content_margin_all(pad)
	return s

func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 17
	t.set_color("font_color", "Label", INK)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var b := StyleBoxFlat.new(); b.set_corner_radius_all(10); b.set_content_margin_all(8)
		b.bg_color = {"normal": Color(0.96, 0.95, 0.93), "hover": Color(1, 0.93, 0.84), "pressed": Color(1, 0.82, 0.62), "disabled": Color(0.9, 0.9, 0.9, 0.7), "focus": Color(0, 0, 0, 0)}[st]
		if st == "focus": b.draw_center = false
		t.set_stylebox(st, "Button", b)
	t.set_color("font_color", "Button", INK); t.set_color("font_hover_color", "Button", INK); t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.5, 0.52))
	var pb := StyleBoxFlat.new(); pb.bg_color = Color(0.88, 0.87, 0.85); pb.set_corner_radius_all(6)
	var pf := StyleBoxFlat.new(); pf.bg_color = ACCENT; pf.set_corner_radius_all(6)
	t.set_stylebox("background", "ProgressBar", pb); t.set_stylebox("fill", "ProgressBar", pf)
	t.set_font_size("font_size", "ProgressBar", 1)
	return t

func _ready() -> void:
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme(); add_child(root)
	# Status oben links
	var top := _panel_at(root, Control.PRESET_TOP_LEFT, Vector2(16, 16))
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 14); top.add_child(hb)
	_rank = Label.new(); hb.add_child(_rank)
	_fame = ProgressBar.new(); _fame.custom_minimum_size = Vector2(110, 10); _fame.show_percentage = false; _fame.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hb.add_child(_fame)
	hb.add_child(VSeparator.new())
	_money = Label.new(); _money.add_theme_font_size_override("font_size", 24); hb.add_child(_money)
	_day = Label.new(); _day.modulate = Color(1, 1, 1, 0.6); hb.add_child(_day)
	# Zeit oben rechts
	var tp := _panel_at(root, Control.PRESET_TOP_RIGHT, Vector2(-16, 16))
	var th := HBoxContainer.new(); tp.add_child(th)
	for sp in [[0.0, "II"], [1.0, ">"], [2.0, ">>"], [3.0, ">>>"]]:
		var b := Button.new(); b.text = sp[1]; b.custom_minimum_size = Vector2(44, 40)
		b.pressed.connect(func(): GameClock.speed = sp[0]); th.add_child(b); _speed_btns.append([b, sp[0]])
	# Rennkalender rechts
	var rp := _panel_at(root, Control.PRESET_TOP_RIGHT, Vector2(-16, 86))
	_tracks = VBoxContainer.new(); _tracks.add_theme_constant_override("separation", 8); _tracks.custom_minimum_size.x = 250; rp.add_child(_tracks)
	# Ziele links
	var gp := _panel_at(root, Control.PRESET_TOP_LEFT, Vector2(16, 84))
	_goal = Label.new(); _goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _goal.custom_minimum_size.x = 280; gp.add_child(_goal)
	# Bauleiste unten
	# Baumenü im Anno-Stil: Kategorie-Reiter unten, Karten der Kategorie darüber
	var bp := _panel_at(root, Control.PRESET_CENTER_BOTTOM, Vector2(0, -16))
	var bv := VBoxContainer.new(); bv.add_theme_constant_override("separation", 8); bp.add_child(bv)
	_cards = HBoxContainer.new(); _cards.add_theme_constant_override("separation", 8); _cards.alignment = BoxContainer.ALIGNMENT_CENTER; bv.add_child(_cards)
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 6); tabs.alignment = BoxContainer.ALIGNMENT_CENTER; bv.add_child(tabs)
	for c in CATS:
		var id: String = c[0]
		var tb := Button.new(); tb.text = c[1]; tb.custom_minimum_size = Vector2(140, 36); tb.toggle_mode = true
		var st := StyleBoxFlat.new(); st.bg_color = Color(0.96, 0.95, 0.93); st.set_corner_radius_all(8); st.set_content_margin_all(6)
		st.border_color = c[2]; st.border_width_bottom = 4
		var sp := st.duplicate(); sp.bg_color = c[2].lightened(0.55)
		tb.add_theme_stylebox_override("normal", st); tb.add_theme_stylebox_override("pressed", sp); tb.add_theme_stylebox_override("hover", sp)
		tb.pressed.connect(func(): _show_cat(id))
		tabs.add_child(tb); _tabs[id] = tb
	_show_cat("roads")
	# Meldungen oben Mitte
	_feed = VBoxContainer.new(); _feed.set_anchors_preset(Control.PRESET_CENTER_TOP); _feed.position = Vector2(-200, 18); _feed.custom_minimum_size.x = 400
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(_feed)
	# Follow-Cam unten links
	_follow = _panel_at(root, Control.PRESET_BOTTOM_LEFT, Vector2(16, -100)); _follow.visible = false
	_follow_l = Label.new(); _follow_l.add_theme_font_size_override("font_size", 18); _follow.add_child(_follow_l)
	EconomyManager.money_changed.connect(func(_m, _d): _refresh_top())
	EconomyManager.fame_changed.connect(func(_f): _refresh_top(); _refresh_tools())
	EconomyManager.notify.connect(_notify)
	main.tool.tool_changed.connect(func(_t): _refresh_tools())
	_refresh_top(); _refresh_tools()
	for t in get_tree().get_nodes_in_group("tracks"): _hook_track(t)
	GridManager.site_added.connect(func(s): if s is RaceTrack: _hook_track(s))

func _hook_track(t: RaceTrack) -> void:
	t.race_finished.connect(func(tr, res):
		for r in res:
			if r.player:
				_notify("%s: %s P%d  +$%d" % [tr.title, r.name, r.pos, r.money], "cash")
				if r.pos == 1: _won = true)

func _panel_at(root: Control, preset: int, off: Vector2) -> PanelContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", card())
	root.add_child(p)
	p.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN if preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT] else (Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER_BOTTOM else Control.GROW_DIRECTION_END)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN if preset in [Control.PRESET_CENTER_BOTTOM, Control.PRESET_BOTTOM_LEFT] else Control.GROW_DIRECTION_END
	p.position += off
	p.set_meta("off", off); p.set_meta("preset", preset)
	return p

const CATS := [["roads", "Straßen", Color(0.45, 0.47, 0.52)], ["logistics", "Logistik", Color(0.25, 0.5, 0.85)],
	["shops", "Werkstätten", Color(0.86, 0.3, 0.24)], ["sport", "Motorsport", Color(0.95, 0.6, 0.15)]]
var _cards: HBoxContainer
var _tabs := {}
var _cat := "roads"

func _show_cat(id: String) -> void:
	_cat = id
	for t in _tabs: _tabs[t].set_pressed_no_signal(t == id)
	for c in _cards.get_children(): c.queue_free()
	_tools.clear()
	var col: Color = CATS.filter(func(c): return c[0] == id)[0][2]
	match id:
		"roads":
			_tool_btn(_cards, "road", "Straße", "R · $%d/Feld" % GridManager.ROAD_COST, "Straßen ziehen (links), löschen (rechts). Verbindet Gebäude, Strecken und Städte.", col)
			_tool_btn(_cards, "remove", "Abriss", "X · +50 %", "Straßenfelder entfernen, 50 % Erstattung.", col)
		"logistics":
			_tool_btn(_cards, "site:depot", "", "", BuildTool.SITES.depot.desc, col)
		"shops":
			_tool_btn(_cards, "site:workshop", "", "", BuildTool.SITES.workshop.desc, col)
			var g := Button.new(); g.text = "Tuning\n[G]"; g.custom_minimum_size = Vector2(130, 64); g.tooltip_text = "Werkstatt-Menü: Teile, Klassen-Umbau, Zustand."
			g.add_theme_stylebox_override("normal", _card_style(col))
			g.pressed.connect(func(): var w := get_tree().get_nodes_in_group("workshops"); if not w.is_empty(): open_workshop(w[0]))
			_cards.add_child(g)
		"sport":
			for k in ["sprint", "drift", "rally", "gt"]: _tool_btn(_cards, "site:" + k, "", "", BuildTool.SITES[k].desc, col)
	_refresh_tools()

func _card_style(col: Color) -> StyleBoxFlat:
	var st := StyleBoxFlat.new(); st.bg_color = Color(0.97, 0.96, 0.94); st.set_corner_radius_all(10); st.set_content_margin_all(8)
	st.border_color = col; st.border_width_top = 5
	return st

func _tool_btn(parent: Node, id: String, title: String, sub: String, desc := "", col := Color.GRAY) -> void:
	var b := Button.new(); b.text = title + "\n" + sub; b.custom_minimum_size = Vector2(130, 64); b.toggle_mode = true; b.tooltip_text = desc
	b.add_theme_stylebox_override("normal", _card_style(col))
	var sp := _card_style(col); sp.bg_color = col.lightened(0.6); b.add_theme_stylebox_override("pressed", sp); b.add_theme_stylebox_override("hover", sp)
	b.pressed.connect(func():
		if id.begins_with("site:"):
			var k := id.substr(5)
			main.tool.set_tool("" if main.tool.site_kind == k and main.tool.tool == "site" else "site", k)
		else: main.tool.set_tool("" if main.tool.tool == id else id))
	parent.add_child(b); _tools[id] = b

func _refresh_tools() -> void:
	for id in _tools:
		var b: Button = _tools[id]
		var active: bool = (main.tool.tool == id) or (id.begins_with("site:") and main.tool.tool == "site" and main.tool.site_kind == id.substr(5))
		b.set_pressed_no_signal(active)
		if id.begins_with("site:"):
			var s: Dictionary = BuildTool.SITES[id.substr(5)]
			var locked: bool = EconomyManager.fame < s.fame
			b.disabled = locked
			b.text = s.name + "\n" + ("Ruhm %d nötig" % s.fame if locked else "$%d" % s.cost)

func _refresh_top() -> void:
	var r := EconomyManager.rank()
	_rank.text = "Rang: " + EconomyManager.RANKS[r]
	var lo: int = EconomyManager.RANK_FAME[r]
	var hi: int = EconomyManager.RANK_FAME[mini(r + 1, EconomyManager.RANK_FAME.size() - 1)]
	_fame.value = 100.0 if hi == lo else 100.0 * (EconomyManager.fame - lo) / (hi - lo)
	_fame.tooltip_text = "Ruhm %d / %d" % [EconomyManager.fame, hi]
	_money.text = "$" + _fmt(EconomyManager.money)
	_money.modulate = Color(0.85, 0.25, 0.2) if EconomyManager.money < 0 else Color.WHITE

static func _fmt(n: int) -> String:
	var s := str(absi(n)); var o := ""
	while s.length() > 3: o = "." + s.right(3) + o; s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + o

func _notify(text: String, kind: String) -> void:
	var p := PanelContainer.new()
	var col: Color = {"warn": Color(1, 0.9, 0.86), "record": Color(1, 0.95, 0.75), "cash": Color(0.9, 1, 0.9)}.get(kind, Color(1, 1, 1))
	p.add_theme_stylebox_override("panel", card(8, col))
	var l := Label.new(); l.text = text; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; p.add_child(l)
	_feed.add_child(p)
	if _feed.get_child_count() > 4: _feed.get_child(0).queue_free()
	var tw := p.create_tween(); tw.tween_interval(3.5); tw.tween_property(p, "modulate:a", 0.0, 0.6); tw.tween_callback(p.queue_free)

func _process(dt: float) -> void:
	_t += dt
	for b in _speed_btns: b[0].set_pressed_no_signal(GameClock.speed == b[1]); b[0].toggle_mode = true
	_follow_update()
	if _t < 0.25: return
	_t = 0.0
	_day.text = "Tag %d" % (GameClock.day + 1)
	_tracks_update()
	_goal.text = "Ziel: " + _goal_text()

func _tracks_update() -> void:
	var ts := get_tree().get_nodes_in_group("tracks")
	while _tracks.get_child_count() < ts.size():
		var l := Label.new(); l.add_theme_font_size_override("font_size", 14); _tracks.add_child(l)
	for i in ts.size():
		var t: RaceTrack = ts[i]
		var l: Label = _tracks.get_child(i)
		var st := ""
		match t.state:
			"waiting": st = "Start in %ds" % ceili(t.time_to_start())
			"countdown": st = "Startampel!"
			"racing": st = "Rennen läuft"
		var ours := t.waiting.size()
		var rec := "–" if t.record == INF else RaceTrack.fmt_time(t.record)
		var last := ""
		for r in t.last_results:
			if r.player: last += " · P%d" % r.pos
		l.text = "%s · %s\n%d im Fahrerlager · %d Fans · Rekord %s%s" % [t.title, st, ours, t.fans.size(), rec, last]

func _follow_update() -> void:
	if main.rig.follow == null or not is_instance_valid(main.rig.follow):
		_follow.visible = false
		return
	var f: Node3D = main.rig.follow
	if f is RaceRunner and (f as RaceRunner)._leaving: # Rennen vorbei → Kamera frei
		main.rig.follow_target(null); _follow.visible = false
		return
	_follow.visible = true
	if f.has_method("info"):
		var i: Dictionary = f.info()
		_follow_l.text = "Kamera: %s · %s\nP%d/%d   %d km/h   Runde %d/%d\nZeit %s   Beste %s\nRekord %s\n[Esc] Kamera lösen" % [i.name, i.track, i.pos, i.of, i.kmh, i.lap, i.laps,
			RaceTrack.fmt_time(i.time), "–" if i.best == INF else RaceTrack.fmt_time(i.best), "–" if i.record == INF else RaceTrack.fmt_time(i.record)]
	else:
		var c: CarSetup = f.get_meta("car", null)
		_follow_l.text = "Kamera: %s · Teamtransporter\n%s\n[Esc] Kamera lösen" % [c.car_name if c else "Fahrzeug", "STAU!" if f.jammed() else "unterwegs"]

func _goal_text() -> String:
	var ws: Array = get_tree().get_nodes_in_group("workshops")
	var tr: Array = get_tree().get_nodes_in_group("tracks")
	var dp: Array = get_tree().get_nodes_in_group("depots")
	var towns: Array = get_tree().get_nodes_in_group("towns")
	if ws.is_empty() or tr.is_empty(): return "Freies Spiel"
	var w: Workshop = ws[0]
	if not PathManager.connected(w.entrance_cell(), tr[0].entrance_cell()):
		return "Verbinde die Werkstatt mit der Sprint-Strecke.\nStraße [R], mit links ziehen, rechts löschen."
	if not dp.is_empty() and not PathManager.connected(dp[0].entrance_cell(), w.entrance_cell()):
		return "Verbinde das Teile-Depot mit der Werkstatt – verschlissene Teile brauchen Nachschub."
	if not towns.is_empty() and not towns[0].road_cells.is_empty() and not PathManager.connected(towns[0].road_cells[0], tr[0].entrance_cell()):
		return "Verbinde die Stadt mit der Strecke: Zuschauer bringen Ticket-Geld (aber auch Verkehr)."
	if not _won: return "Gewinne ein Rennen. Klick auf ein Kart = Kamera folgt."
	if not _bought: return "Kaufe ein Tuning-Teil in der Werkstatt [G]."
	if EconomyManager.rank() < 1: return "Erreiche Rang Regional (%d/30 Ruhm)." % EconomyManager.fame
	if ws.size() < 2 and tr.size() < 2: return "Expandiere: zweite Werkstatt, neue Strecke oder Drift-Pass bauen."
	return "Werde Legende: %d/%d Ruhm. Halte die Straßen staufrei!" % [EconomyManager.fame, EconomyManager.RANK_FAME[-1]]

func open_workshop(w: Workshop) -> void:
	if _panel and is_instance_valid(_panel): _panel.queue_free()
	_panel = preload("res://ui/workshop_panel.gd").new()
	_panel.ws = w; _panel.hud = self
	$"..".get_node("CameraRig").follow_target(null)
	add_child(_panel)
	_panel.theme = get_child(0).theme

func show_track(t: RaceTrack) -> void:
	_notify("%s · %d Runden · Preisgeld bis $%d" % [t.title, t.laps, t.prize_base()], "info")

func part_bought() -> void:
	_bought = true
