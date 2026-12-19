extends CanvasLayer
## 0.11 HUD: Kopfleiste, Baumenü mit Kategorien (Anno-Stil), Info-Panel je Gebäude, Garage/Wagen-Fenster mit 3D-Vorschau,
## Rennanmeldung (Fahrer + Wagen), Rennergebnis, Team-Übersicht, Meldungen, Pause-/Titelmenü.
@export var tool: Node3D
@export var camera: Camera3D
var main: Node3D
var theme := Theme.new()
var _top_tier: Label; var _top_rep: ProgressBar; var _top_rep_l: Label; var _top_money: Label; var _top_day: Label; var _top_jam: Label
var _speed_btns: Array = []
var _menu_cards: HBoxContainer
var _cat := ""
var _hint: Label
var _info: PanelContainer
var _info_box: VBoxContainer
var _sel := {}
var _dirty := false
var _dirty_t := 0.0
var _carwin: PanelContainer
var _car_id := ""
var _car_vp: SubViewport
var _car_mi: Node3D
var _car_box: VBoxContainer
var _dialog: PanelContainer
var _toasts: VBoxContainer
var _pause: PanelContainer
var _road_view: Node

const CAT_COL := {"roads": Color(0.55, 0.58, 0.65), "prod": Color(0.98, 0.6, 0.16), "shop": Color(0.2, 0.55, 0.95), "sport": Color(0.92, 0.25, 0.3), "team": Color(0.25, 0.75, 0.55)}

func setup(m: Node3D) -> void:
	main = m
	_road_view = m.get_node("RoadView")
	_theme()
	_build_top()
	_build_menu()
	_build_info()
	_build_carwin()
	_toasts = VBoxContainer.new(); _toasts.position = Vector2(16, 80); _toasts.add_theme_constant_override("separation", 6); add_child(_toasts)
	Company.changed.connect(func(): _dirty = true)
	Company.notify.connect(toast)
	Company.race_done.connect(_race_result)
	Economy.changed.connect(_update_top)
	tool.picked.connect(select)
	tool.hint.connect(func(t): _hint.text = t; _hint.get_parent().visible = t != "")
	if not SaveSystem.started:
		SaveSystem.started = true
		_title()

# --- Stil -----------------------------------------------------------------------
func _sb(c: Color, r := 10, m := 10, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); s.set_content_margin_all(m)
	if border.a > 0: s.border_color = border; s.set_border_width_all(2)
	s.shadow_color = Color(0, 0, 0, 0.25); s.shadow_size = 4 if c.a > 0.5 else 0
	return s

func _theme() -> void:
	theme.default_font_size = 17
	theme.set_stylebox("panel", "PanelContainer", _sb(Color(0.09, 0.11, 0.16, 0.97), 14, 12))
	theme.set_stylebox("normal", "Button", _sb(Color(0.19, 0.23, 0.31), 8, 8))
	theme.set_stylebox("hover", "Button", _sb(Color(0.27, 0.33, 0.44), 8, 8))
	theme.set_stylebox("pressed", "Button", _sb(Color(0.95, 0.48, 0.16), 8, 8))
	theme.set_stylebox("disabled", "Button", _sb(Color(0.14, 0.15, 0.18), 8, 8))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", Color(0.94, 0.95, 0.97))
	theme.set_color("font_disabled_color", "Button", Color(0.5, 0.52, 0.56))
	theme.set_color("font_color", "Label", Color(0.93, 0.94, 0.96))
	theme.set_stylebox("background", "ProgressBar", _sb(Color(0.2, 0.22, 0.27), 6, 0))
	theme.set_stylebox("fill", "ProgressBar", _sb(Color(0.98, 0.62, 0.18), 6, 0))
	theme.set_stylebox("normal", "OptionButton", _sb(Color(0.19, 0.23, 0.31), 8, 8))
	theme.set_stylebox("hover", "OptionButton", _sb(Color(0.27, 0.33, 0.44), 8, 8))
	theme.set_stylebox("panel", "TooltipPanel", _sb(Color(0.08, 0.09, 0.12, 0.96), 8, 10))
	theme.set_color("font_color", "TooltipLabel", Color(0.93, 0.94, 0.96))

func _panel(parent: Node = self) -> PanelContainer:
	var p := PanelContainer.new(); p.theme = theme; parent.add_child(p)
	return p

func _lbl(parent: Node, t: String, size := 17, col := Color(0.93, 0.94, 0.96), wrap := -1.0) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	if wrap < 0 and parent is VBoxContainer and parent.get_meta("wrap", 0.0) > 0: wrap = parent.get_meta("wrap")
	if wrap > 0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = wrap
	parent.add_child(l)
	return l

func _btn(parent: Node, t: String, cb: Callable, enabled := true, tip := "") -> Button:
	var b := Button.new(); b.text = t; b.disabled = not enabled; b.tooltip_text = tip
	b.pressed.connect(func(): Audio.play("click"); cb.call())
	parent.add_child(b)
	return b

func _hbox(parent: Node, sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", sep); parent.add_child(h)
	return h

func _vbox(parent: Node, sep := 6) -> VBoxContainer:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", sep); parent.add_child(v)
	return v

func _bar(parent: Node, label: String, val: float, maxv: float, txt: String, col := Color(0.98, 0.62, 0.18)) -> void:
	var h := _hbox(parent)
	var l := _lbl(h, label, 15, Color(0.7, 0.74, 0.8)); l.custom_minimum_size.x = 110
	var pb := ProgressBar.new(); pb.max_value = maxv; pb.value = val; pb.show_percentage = false; pb.custom_minimum_size = Vector2(150, 14)
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER; pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.add_theme_stylebox_override("fill", _sb(col, 6, 0))
	h.add_child(pb)
	var v := _lbl(h, txt, 15); v.custom_minimum_size.x = 70; v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _center(c: Control) -> void:
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH; c.grow_vertical = Control.GROW_DIRECTION_BOTH
	var f := func(): if is_instance_valid(c): c.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	f.call_deferred()
	c.visibility_changed.connect(f.call_deferred)

func _sep(parent: Node) -> void:
	var s := HSeparator.new(); s.add_theme_constant_override("separation", 10); parent.add_child(s)

# --- Kopfleiste ---------------------------------------------------------------------
func _build_top() -> void:
	var p := _panel()
	var h := _hbox(p, 18)
	_top_tier = _lbl(h, "", 18); _top_tier.custom_minimum_size.x = 260
	var rv := _vbox(h, 2)
	_top_rep_l = _lbl(rv, "", 13, Color(0.75, 0.78, 0.85))
	_top_rep = ProgressBar.new(); _top_rep.custom_minimum_size = Vector2(170, 10); _top_rep.show_percentage = false; rv.add_child(_top_rep)
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(sp)
	_top_money = _lbl(h, "", 24, Color(0.55, 0.95, 0.6))
	_top_day = _lbl(h, "", 17)
	_top_jam = _lbl(h, "", 15, Color(1, 0.75, 0.5))
	var sp2 := Control.new(); sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(sp2)
	for s in [[0.0, "II"], [1.0, "▶"], [2.0, "▶▶"], [4.0, "▶▶▶"]]:
		var sv: float = s[0]
		var b := _btn(h, s[1], func(): GameClock.speed = sv; _update_top())
		b.custom_minimum_size.x = 48; b.toggle_mode = true
		_speed_btns.append([b, sv])
	_btn(h, "Team", func(): select({"team": true}))
	_btn(h, "Menü", _pause_menu)
	p.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 8)
	_update_top()

func _update_top() -> void:
	if _top_tier == null: return
	_top_tier.text = "Stufe %d · %s" % [Company.tier, Company.tier_name()]
	var nr := Company.next_rep()
	var lo: int = Company.TIERS[Company.tier - 1].rep
	_top_rep.max_value = maxi(1, (nr if nr > 0 else Company.rep) - lo); _top_rep.value = Company.rep - lo
	_top_rep_l.text = "Ruf %d / %s" % [Company.rep, str(nr) if nr > 0 else "max"]
	_top_money.text = "%s €" % Company.fmt(Economy.money)
	_top_money.add_theme_color_override("font_color", Color(0.55, 0.95, 0.6) if Economy.money >= 0 else Color(1, 0.45, 0.4))
	_top_day.text = "Tag %d · Woche %d · %s" % [GameClock.day + 1, GameClock.day / 7 + 1, Weather.NAMES.get(Weather.kind, "")]
	for s in _speed_btns: s[0].set_pressed_no_signal(is_equal_approx(GameClock.speed, s[1]))

# --- Baumenü (Kategorien) ----------------------------------------------------------------
func _build_menu() -> void:
	var bot := VBoxContainer.new(); bot.add_theme_constant_override("separation", 8); bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bot)
	var hc := CenterContainer.new(); hc.mouse_filter = Control.MOUSE_FILTER_IGNORE; bot.add_child(hc)
	var hp := _panel(hc)
	hp.add_theme_stylebox_override("panel", _sb(Color(0.09, 0.11, 0.16, 0.8), 10, 8))
	_hint = _lbl(hp, "", 15, Color(1, 0.9, 0.7)); hp.visible = false
	var mc := CenterContainer.new(); mc.mouse_filter = Control.MOUSE_FILTER_IGNORE; bot.add_child(mc)
	var p := _panel(mc)
	var v := _vbox(p, 8)
	_menu_cards = _hbox(v, 8); _menu_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	var tabs := _hbox(v, 6); tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	for c in Company.CATS + [["team", "Team"]]:
		var id: String = c[0]
		var b := _btn(tabs, c[1], func(): _show_cat(id))
		b.custom_minimum_size = Vector2(150, 40)
		var st := _sb(Color(0.19, 0.23, 0.31), 8, 8); st.border_color = CAT_COL[id]; st.border_width_bottom = 4
		b.add_theme_stylebox_override("normal", st)
	_show_cat("roads")
	bot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 10)
	bot.grow_vertical = Control.GROW_DIRECTION_BEGIN

func _show_cat(id: String) -> void:
	if id == "team": select({"team": true}); return
	_cat = id
	for c in _menu_cards.get_children(): c.queue_free()
	if id == "roads":
		_card("Straße", "Gerade Straße in jedem Winkel. Schließt an Straßen und Kreuzungen an.\nTaste: R", "%d €/m" % Roads.COST_M, "road", 1)
		_card("Kurve", "Bogen über einen Kontrollpunkt: Start → Bogenpunkt → Ende.\nTaste: C", "%d €/m" % Roads.COST_M, "curve", 1)
		_card("Abriss", "Straßenstück entfernen (50 % zurück).\nTaste: X", "", "demolish", 1)
		_card("Stauansicht", "Färbt Straßen nach Auslastung (grün → rot).\nTaste: H", "", "heat", 1)
		return
	for k in Company.DEFS:
		var d: Dictionary = Company.DEFS[k]
		if d.cat != id: continue
		_card(d.name, d.desc, "%s €" % Company.fmt(d.cost), "place:" + k, d.tier)

func _card(title: String, desc: String, cost: String, mode: String, tier: int) -> void:
	var locked := Company.tier < tier
	var b := Button.new()
	b.custom_minimum_size = Vector2(160, 92)
	b.text = "%s\n%s" % [title, ("Stufe %d" % tier) if locked else cost]
	b.tooltip_text = desc + ("\n\nFreischaltung: Stufe %d (%s)" % [tier, Company.tier_name(tier)] if locked else "")
	b.disabled = locked
	var st := _sb(Color(0.16, 0.19, 0.26), 10, 8); st.border_color = CAT_COL[_cat]; st.border_width_top = 5
	b.add_theme_stylebox_override("normal", st)
	var sh := st.duplicate(); sh.bg_color = Color(0.25, 0.3, 0.4); b.add_theme_stylebox_override("hover", sh)
	b.toggle_mode = mode != "heat"
	b.button_pressed = tool.mode == mode
	b.pressed.connect(func():
		Audio.play("click")
		if mode == "heat": _road_view.heat_on = not _road_view.heat_on; return
		set_tool("" if tool.mode == mode else mode))
	_menu_cards.add_child(b)

func set_tool(m: String) -> void:
	tool.set_mode(m)
	if m != "": _close_info()
	_show_cat(_cat)

# --- Info-Panel -------------------------------------------------------------------------
func _build_info() -> void:
	_info = _panel()
	_info.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_info.offset_left = -440; _info.offset_right = -10; _info.offset_top = 78; _info.offset_bottom = -170
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; _info.add_child(sc)
	_info_box = _vbox(sc, 8); _info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _info_box.set_meta("wrap", 390.0)
	_info.visible = false

func select(what: Dictionary) -> void:
	if what.has("car"): open_car(what.car); return
	_sel = what
	_info.visible = not what.is_empty()
	_rebuild_info()

func _close_info() -> void:
	_sel = {}; _info.visible = false

func _process(dt: float) -> void:
	_dirty_t -= dt
	if _dirty and _dirty_t <= 0:
		_dirty = false; _dirty_t = 0.4
		_update_top()
		if _info.visible: _rebuild_info()
		if _carwin.visible: _rebuild_car()
	if _car_mi and _carwin.visible: _car_mi.rotate_y(dt * 0.6)
	if Engine.get_process_frames() % 30 == 0:
		_update_top()
		_top_jam.text = "Stau: %d" % Traffic.jammed() if Traffic.jammed() > 3 else ""
		if _info.visible and _sel.has("building") and Company.bs.has(_sel.building) and Company.bs[_sel.building].kind in ["engine", "chassis", "tires", "aero", "supplier"]: _rebuild_info()

func _header(t: String, sub: String, col: Color) -> void:
	var h := _hbox(_info_box)
	var cb := ColorRect.new(); cb.color = col; cb.custom_minimum_size = Vector2(8, 44); h.add_child(cb)
	var v := _vbox(h, 0); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl(v, t, 22); _lbl(v, sub, 14, Color(0.7, 0.74, 0.8))
	_btn(h, "✕", _close_info).custom_minimum_size = Vector2(36, 36)

func _rebuild_info() -> void:
	for c in _info_box.get_children(): c.queue_free()
	if _sel.has("team"): _team_panel(); return
	if not _sel.has("building") or not Company.bs.has(_sel.building): _info.visible = false; return
	var id: String = _sel.building
	var b: Dictionary = Company.bs[id]
	var def: Dictionary = Company.DEFS[b.kind]
	_header(b.name, def.name, Art.PAL.get(b.kind, Art.PAL.workshop))
	_lbl(_info_box, def.desc, 15, Color(0.8, 0.83, 0.88))
	if b.kind != "customer":
		var linked := Company.is_linked(id)
		_lbl(_info_box, "● Straßenanschluss: %s" % ("verbunden" if linked else "fehlt – Straße zur Einfahrt bauen"), 15, Color(0.5, 0.9, 0.55) if linked else Color(1, 0.55, 0.45))
	_sep(_info_box)
	match b.kind:
		"supplier": _supplier_panel(id, b)
		"engine", "chassis", "tires", "aero": _tuner_panel(id, b)
		"workshop", "factory": _garage_panel(id, b)
		"customer": _customer_panel(id, b)
		"track", "kart_own", "circuit": _track_panel(id, b)
		"academy": _academy_panel()
		"hq": _team_panel(false)

func _supplier_panel(id: String, b: Dictionary) -> void:
	_bar(_info_box, "Lager", b.raw, 24, "%d / 24" % b.raw)
	_bar(_info_box, "Nächstes Teil", b.prog, 1.0, "%d %%" % int(b.prog * 100), Color(0.4, 0.75, 1.0))
	_lbl(_info_box, "Beliefert automatisch: offene Kundenaufträge und Tuningbetriebe, die Rohteile brauchen (nur mit Straßenverbindung).", 14, Color(0.7, 0.74, 0.8))
	var open := Company.orders.filter(func(o): return o.item == "raw" and o.state == "open")
	if open.size() > 0:
		_lbl(_info_box, "Wartende Aufträge", 16)
		for o in open: _lbl(_info_box, "• %d× an %s – bis Tag %d%s" % [o.qty, Company.bs[o.to].name, o.due + 1, "" if Company.connected(id, o.to) else "  (keine Verbindung!)"], 14)

func _tuner_panel(id: String, b: Dictionary) -> void:
	_lbl(_info_box, "Was soll gebaut werden?", 18)
	for r in Company.recipes_for(b.kind):
		var p: Dictionary = Company.PARTS[r]
		var ok := Company.recipe_unlocked(r)
		var fx := ", ".join(p.fx.keys().map(func(k): return "%s %+d%%" % [{"power": "Leistung", "grip": "Grip", "aero": "Aero", "rel": "Zuverl.", "weight": "Gewicht"}[k], p.fx[k]]))
		var bt := _btn(_info_box, "%s  (%s · St. %d)\n%s · %d Rohteile · %s € · %.1f Tage" % [p.name, Company.SLOTS[p.slot], p.lvl, fx, p.raw, Company.fmt(p.cost), p.days],
			func(): Company.set_job(id, "" if b.job == r else r), ok, "" if ok else "Ab Stufe %d" % p.lvl)
		bt.toggle_mode = true; bt.set_pressed_no_signal(b.job == r); bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if b.job != "":
		var r: Dictionary = Company.PARTS[b.job]
		_bar(_info_box, "Fortschritt", b.prog, 1.0, "%d %%" % int(b.prog * 100) if b.running else "wartet", Color(0.6, 0.45, 0.95))
		_bar(_info_box, "Rohteile", b.raw, r.raw * 2, "%d (+%d)" % [b.raw, b.incoming], Color(0.98, 0.62, 0.18))
		var rp := CheckButton.new(); rp.text = "Dauerauftrag"; rp.button_pressed = b.repeat; rp.toggled.connect(func(on): b.repeat = on); _info_box.add_child(rp)
	_sep(_info_box)
	_lbl(_info_box, "Liefern an", 18)
	var opts := [["", "Lager / Kundenaufträge"]]
	for w in Company.workshops(): opts.append([w, Company.bs[w].name])
	for o in opts:
		var t: String = o[0]
		var bt := _btn(_info_box, o[1] + ("" if t == "" or Company.connected(id, t) else "  (keine Verbindung)"), func(): Company.set_target(id, t))
		bt.toggle_mode = true; bt.set_pressed_no_signal(b.target == t); bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if b.inv.size() > 0:
		_sep(_info_box)
		_lbl(_info_box, "Fertige Teile im Lager (%d)" % b.inv.size(), 16)
		for p in b.inv:
			var pid: String = p.id
			var h := _hbox(_info_box)
			_lbl(h, "• %s" % p.name, 15).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_btn(h, "Verkaufen %s €" % Company.fmt(int(Company.part_value(p) * 0.6)), func(): Company.sell_part(id, pid))

func _garage_panel(id: String, b: Dictionary) -> void:
	var cs := Company.cars_at(id)
	_lbl(_info_box, "Garage %d / %d" % [cs.size(), Company.bays(id)], 18)
	for cid in cs:
		var c: Dictionary = Company.cars[cid]
		var st := Company.car_stats(c)
		var bt := _btn(_info_box, "%s   ·   Leistungsindex %d" % [c.name, int(st.rating)], func(): open_car(cid))
		bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var sb := _sb(Color(0.16, 0.19, 0.26), 8, 8); sb.border_color = Color.from_string(c.c1, Color.RED); sb.border_width_left = 6
		bt.add_theme_stylebox_override("normal", sb)
	for cid in Company.cars:
		var c: Dictionary = Company.cars[cid]
		if c.status != "garage" and c.loc == id or (c.status == "transit"): _lbl(_info_box, "↔ %s unterwegs" % c.name, 14, Color(0.7, 0.74, 0.8))
	_sep(_info_box)
	_lbl(_info_box, "Fahrgestell kaufen", 18)
	for cls in Company.CLASSES:
		var d: Dictionary = Company.CLASSES[cls]
		var ok: bool = d.tier <= Company.tier
		_btn(_info_box, "%s – %s €" % [d.name, Company.fmt(Company.chassis_price(cls, id))] if ok else "%s – ab Stufe %d" % [d.name, d.tier],
			func(): var n := Company.buy_car(id, cls); if n != "": open_car(n), ok).alignment = HORIZONTAL_ALIGNMENT_LEFT
	_sep(_info_box)
	_lbl(_info_box, "Teile-Lager (%d)" % b.inv.size(), 18)
	if b.inv.is_empty(): _lbl(_info_box, "Leer. Tuningbetriebe liefern hierher, wenn du sie auf diese Werkstatt einstellst.", 14, Color(0.7, 0.74, 0.8))
	for p in b.inv: _lbl(_info_box, "• %s (%s, St. %d)" % [p.name, Company.SLOTS[p.slot], p.lvl], 15)

func _customer_panel(id: String, _b: Dictionary) -> void:
	var os := Company.orders_for(id)
	_lbl(_info_box, "Aufträge", 18)
	if os.is_empty(): _lbl(_info_box, "Gerade keine Bestellung.", 15)
	for o in os:
		var left: int = o.due - GameClock.day
		_lbl(_info_box, "%d× %s\nBelohnung %s € · fällig Tag %d (%s)%s" % [o.qty, Company.item_name(o.item), Company.fmt(o.reward), o.due + 1,
			"heute" if left <= 0 else "in %d Tagen" % left, "\nUnterwegs…" if o.state == "sent" else ""], 15, Color(1, 0.85, 0.5) if left <= 1 else Color(0.93, 0.94, 0.96))

func _track_panel(id: String, b: Dictionary) -> void:
	if b.kind != "track":
		_lbl(_info_box, "Nächstes eigenes Event: Tag %d" % (b.get("next", GameClock.day + 6) + 1), 18)
		_lbl(_info_box, "Fans angereist: %d" % b.get("fans", 0), 16)
		_lbl(_info_box, "Fans kommen in den 2 Tagen vor dem Event aus allen verbundenen Städten. Staus kosten Zuschauer!", 14, Color(0.7, 0.74, 0.8))
		return
	_lbl(_info_box, "Klasse: %s · Feldstärke ~%d" % [Company.CLASSES[b.cls].name, int(b.lvl)], 16)
	_lbl(_info_box, "Rennkalender", 18)
	for ev in Company.track_events(id):
		var box := _vbox(_info_box, 4)
		_lbl(box, "%s – Tag %d" % [ev.title, ev.day + 1], 17, Color(1, 0.85, 0.5))
		_lbl(box, "Startgeld %s € · Preisgeld bis %s € · %d Runden" % [Company.fmt(ev.fee), Company.fmt(ev.prize), ev.laps], 14)
		if ev.has("car"):
			var c = Company.cars.get(ev.car); var d = Company.drivers.get(ev.driver)
			if c and d: _lbl(box, "Gemeldet: %s mit %s (%s)" % [d.name, c.name, {"garage": "in der Garage", "transit": "unterwegs", "track": "an der Strecke"}.get(c.status, "")], 14, Color(0.5, 0.9, 0.55))
		else:
			var e2: Dictionary = ev
			_btn(box, "Anmelden…", func(): _entry_dialog(e2))
		_sep(_info_box)
	if Company.results.size() > 0:
		_lbl(_info_box, "Letzte Ergebnisse", 16)
		for r in Company.results.slice(0, 4): _lbl(_info_box, "• %s: %s" % [r.title, "Ausfall" if r.dnf else "P%d (+%s €)" % [r.pos, Company.fmt(r.money)]], 14)

func _academy_panel() -> void:
	_lbl(_info_box, "Fahrer zur Auswahl (neue jede Woche)", 18)
	for d in Company.candidates:
		_driver_card(_info_box, d)
		var dd: Dictionary = d
		_btn(_info_box, "Verpflichten (%s € Ablöse)" % Company.fmt(d.salary * 4), func(): Company.hire(dd))
		_sep(_info_box)

func _driver_card(parent: Node, d: Dictionary) -> void:
	var v := _vbox(parent, 2)
	_lbl(v, "%s (%d J.) · Gehalt %s €/Woche" % [d.name, d.age, Company.fmt(d.salary)], 16)
	_bar(v, "Pace", d.pace, 100, str(d.pace), Color(0.95, 0.4, 0.3))
	_bar(v, "Konstanz", d.cons, 100, str(d.cons), Color(0.4, 0.75, 1.0))
	_bar(v, "Regen", d.wet, 100, str(d.wet), Color(0.45, 0.85, 0.75))

func _team_panel(header := true) -> void:
	if header: _header("Team", "%s · Stufe %d" % [Company.tier_name(), Company.tier], CAT_COL.team)
	_lbl(_info_box, "Fahrer (%d)" % Company.drivers.size(), 18)
	for id in Company.drivers:
		var d: Dictionary = Company.drivers[id]
		_driver_card(_info_box, d)
		_lbl(_info_box, "Rennen: %d" % d.exp, 13, Color(0.7, 0.74, 0.8))
		if Company.drivers.size() > 1:
			var did: String = id
			_btn(_info_box, "Entlassen", func(): Company.fire(did))
	if Company.of_kind("academy").is_empty():
		_lbl(_info_box, "Nachwuchs (ohne Akademie, schwächer):", 15)
		if Company.candidates.size() > 0:
			var d: Dictionary = Company.candidates[Company.candidates.size() - 1].duplicate()
			d.pace = maxi(20, d.pace - 8); d.cons = maxi(20, d.cons - 8); d.salary = int(d.salary * 0.7)
			_driver_card(_info_box, d)
			_btn(_info_box, "Verpflichten (%s €)" % Company.fmt(d.salary * 4), func(): Company.candidates.pop_back(); Company.hire(d))
	_sep(_info_box)
	_lbl(_info_box, "Rennwagen (%d)" % Company.cars.size(), 18)
	for id in Company.cars:
		var c: Dictionary = Company.cars[id]
		var cid: String = id
		_btn(_info_box, "%s · Index %d · %s" % [c.name, int(Company.car_stats(c).rating), Company.bs[c.loc].name if Company.bs.has(c.loc) else ""], func(): open_car(cid)).alignment = HORIZONTAL_ALIGNMENT_LEFT
	_sep(_info_box)
	var sal := 0
	for d in Company.drivers.values(): sal += d.salary
	_lbl(_info_box, "Wöchentlich: Gehälter %s €, Unterhalt %s €" % [Company.fmt(sal), Company.fmt(Company.bs.size() * 40)], 15)
	var nr := Company.next_rep()
	if nr > 0: _lbl(_info_box, "Nächste Stufe: %s bei %d Ruf" % [Company.tier_name(Company.tier + 1), nr], 15, Color(1, 0.85, 0.5))

# --- Wagenfenster (Garage) -------------------------------------------------------------
func _build_carwin() -> void:
	_carwin = _panel()
	_carwin.set_anchors_preset(Control.PRESET_CENTER)
	_carwin.custom_minimum_size = Vector2(900, 600); _center(_carwin)
	var h := _hbox(_carwin, 16)
	var left := _vbox(h, 8)
	var svc := SubViewportContainer.new(); svc.custom_minimum_size = Vector2(400, 300); svc.stretch = true; left.add_child(svc)
	_car_vp = SubViewport.new(); _car_vp.own_world_3d = true; _car_vp.transparent_bg = false; _car_vp.msaa_3d = Viewport.MSAA_4X; svc.add_child(_car_vp)
	var env := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.2, 0.23, 0.3)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.75, 0.85); e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.environment = e; _car_vp.add_child(env)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-45, -30, 0); l.light_energy = 1.3; l.shadow_enabled = true; _car_vp.add_child(l)
	var fl := Kit.new(); fl.cyl(Vector3(0, -0.06, 0), 3.6, 0.06, Color(0.32, 0.34, 0.38), 40)
	var floor_mi := MeshInstance3D.new(); floor_mi.mesh = fl.commit(); floor_mi.material_override = Art.vmat(); _car_vp.add_child(floor_mi)
	_car_mi = Node3D.new(); _car_vp.add_child(_car_mi)
	var cam := Camera3D.new(); cam.fov = 35; _car_vp.add_child(cam); cam.position = Vector3(0, 3.2, 8.0); cam.rotation_degrees = Vector3(-20, 0, 0)
	_car_box = _vbox(left, 4)
	var right := _vbox(h, 6); right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.name = "Right"
	_carwin.visible = false

func open_car(id: String) -> void:
	_car_id = id
	_carwin.visible = true
	_rebuild_car()

func _rebuild_car() -> void:
	if not Company.cars.has(_car_id): _carwin.visible = false; return
	var c: Dictionary = Company.cars[_car_id]
	for x in _car_mi.get_children(): x.queue_free()
	_car_mi.add_child(Art.race_model(c.cls, Art.livery_index(c.c1)))
	var sc := 1.6 if c.cls == "kart" else 1.0
	_car_mi.scale = Vector3.ONE * sc
	for x in _car_box.get_children(): x.queue_free()
	var st := Company.car_stats(c)
	var base: Dictionary = Company.CLASSES[c.cls].base
	_bar(_car_box, "Leistung", st.power, base.power * 1.5, "%d PS" % st.power, Color(0.95, 0.4, 0.3))
	_bar(_car_box, "Grip", st.grip, base.grip * 1.6, str(st.grip), Color(0.4, 0.75, 1.0))
	_bar(_car_box, "Aero", st.aero, base.aero * 1.6, str(st.aero), Color(0.6, 0.45, 0.95))
	_bar(_car_box, "Zuverlässigkeit", st.rel, 100, "%d %%" % st.rel, Color(0.45, 0.85, 0.55))
	_bar(_car_box, "Gewicht", st.weight, base.weight * 1.2, "%d kg" % st.weight, Color(0.7, 0.72, 0.76))
	_bar(_car_box, "Leistungsindex", st.rating, 100, "%d" % int(st.rating), Color(0.98, 0.75, 0.2))
	var right: VBoxContainer = _carwin.get_child(0).get_node("Right")
	for x in right.get_children(): x.queue_free()
	var hh := _hbox(right)
	var tv := _vbox(hh, 0); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl(tv, c.name, 24)
	var where: String = {"garage": "in der Garage: " + (Company.bs[c.loc].name if Company.bs.has(c.loc) else ""), "transit": "unterwegs (Renntransporter)", "track": "an der Strecke"}.get(c.status, "")
	_lbl(tv, "%s · %s · Rennen %d · Siege %d" % [Company.CLASSES[c.cls].name, where, c.races, c.wins], 14, Color(0.7, 0.74, 0.8))
	_btn(hh, "✕", func(): _carwin.visible = false).custom_minimum_size = Vector2(36, 36)
	var inv: Array = Company.bs[c.loc].inv if c.status == "garage" and Company.bs.has(c.loc) else []
	var sc2 := ScrollContainer.new(); sc2.custom_minimum_size = Vector2(0, 430); sc2.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; right.add_child(sc2)
	var list := _vbox(sc2, 6); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for slot in Company.SLOTS:
		var p = c.parts.get(slot)
		var row := _hbox(list)
		var sl := _lbl(row, Company.SLOTS[slot], 15, Color(0.7, 0.74, 0.8)); sl.custom_minimum_size.x = 90
		var pl := _lbl(row, p.name + " (St. %d)" % p.lvl if p is Dictionary else "Serie", 16, Color(1, 0.85, 0.5) if p is Dictionary else Color(0.93, 0.94, 0.96))
		pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var s2: String = slot
		if p is Dictionary and c.status == "garage": _btn(row, "Ausbauen", func(): Company.uninstall(_car_id, s2))
		for q in inv:
			if q.slot != slot: continue
			var qid: String = q.id
			var r2 := _hbox(list)
			var sp := Control.new(); sp.custom_minimum_size.x = 90; r2.add_child(sp)
			_btn(r2, "↑ %s einbauen (St. %d)" % [q.name, q.lvl], func(): Company.install(_car_id, qid)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sep(right)
	var bot := _hbox(right)
	_lbl(bot, "Wert: %s €" % Company.fmt(Company.car_value(c)), 18).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(bot, "Lackierung", func():
		var i := Art.LIVERY.find(Color.from_string(c.c1, Color.RED))
		c.c1 = Art.LIVERY[(i + 1) % Art.LIVERY.size()].to_html(); Company.changed.emit())
	_btn(bot, "Verkaufen", func(): Company.sell_car(_car_id); _carwin.visible = false, c.status == "garage")

# --- Rennanmeldung -----------------------------------------------------------------------
func _entry_dialog(ev: Dictionary) -> void:
	if _dialog: _dialog.queue_free()
	_dialog = _panel(); _dialog.set_anchors_preset(Control.PRESET_CENTER)
	_dialog.custom_minimum_size = Vector2(560, 0); _center(_dialog)
	var v := _vbox(_dialog, 10)
	_lbl(v, "Anmeldung: %s" % ev.title, 22)
	_lbl(v, "%s · Tag %d · %d Runden · Startgeld %s € · Preisgeld bis %s €" % [Company.CLASSES[ev.cls].name, ev.day + 1, ev.laps, Company.fmt(ev.fee), Company.fmt(ev.prize)], 15, Color(0.75, 0.78, 0.85))
	_lbl(v, "Fahrer", 16)
	var od := OptionButton.new(); od.theme = theme; v.add_child(od)
	var dids := Company.drivers.keys()
	for id in dids:
		var d: Dictionary = Company.drivers[id]
		od.add_item("%s – Pace %d, Konstanz %d, Regen %d" % [d.name, d.pace, d.cons, d.wet])
	_lbl(v, "Rennwagen (%s)" % Company.CLASSES[ev.cls].name, 16)
	var oc := OptionButton.new(); oc.theme = theme; v.add_child(oc)
	var cids := Company.cars.keys().filter(func(id): return Company.cars[id].cls == ev.cls)
	for id in cids:
		var c: Dictionary = Company.cars[id]
		oc.add_item("%s – Index %d%s" % [c.name, int(Company.car_stats(c).rating), "" if c.status == "garage" else " (unterwegs)"])
	if cids.is_empty(): _lbl(v, "Kein passender Wagen. Kaufe ein %s-Fahrgestell in einer Werkstatt." % Company.CLASSES[ev.cls].name, 14, Color(1, 0.6, 0.5))
	_lbl(v, "Die KI fährt nach den Werten von Fahrer und Wagen. Der Renntransporter muss vor dem Renntag an der Strecke sein.", 14, Color(0.7, 0.74, 0.8))
	var msg := _lbl(v, "", 15, Color(1, 0.6, 0.5))
	var h := _hbox(v)
	_btn(h, "Melden", func():
		if dids.is_empty() or cids.is_empty(): msg.text = "Fahrer und Wagen nötig"; return
		var err := Company.enter(ev, cids[oc.selected], dids[od.selected])
		if err != "": msg.text = err
		else: _dialog.queue_free(); _dialog = null)
	_btn(h, "Abbrechen", func(): _dialog.queue_free(); _dialog = null)

func _race_result(ev: Dictionary) -> void:
	if not ev.has("pos"): return
	if _dialog: _dialog.queue_free()
	_dialog = _panel(); _dialog.set_anchors_preset(Control.PRESET_CENTER)
	_dialog.custom_minimum_size = Vector2(620, 0); _center(_dialog)
	var v := _vbox(_dialog, 6)
	_lbl(v, "Ergebnis: %s" % ev.title, 24)
	var me: Dictionary = ev.res[ev.pos - 1]
	_lbl(v, ("Ausfall in Runde %d" % (me.dnf + 1)) if me.dnf >= 0 else "Platz %d · Preisgeld %s €" % [ev.pos, Company.fmt(ev.money)], 20, Color(1, 0.85, 0.3) if ev.pos <= 3 and me.dnf < 0 else Color(0.93, 0.94, 0.96))
	_sep(v)
	var lead: float = ev.res[0].time
	for i in ev.res.size():
		var r: Dictionary = ev.res[i]
		var t := "DNF" if r.dnf >= 0 else (_laptime(r.time) if i == 0 else "+%.2fs" % (r.time - lead))
		var row := _hbox(v)
		var cr := ColorRect.new(); cr.color = r.c; cr.custom_minimum_size = Vector2(10, 22); row.add_child(cr)
		var l := _lbl(row, "%2d.  %s" % [i + 1, r.name], 16, Color(1, 0.85, 0.3) if r.me else Color(0.93, 0.94, 0.96)); l.custom_minimum_size.x = 260
		_lbl(row, r.team, 14, Color(0.7, 0.74, 0.8)).custom_minimum_size.x = 170
		_lbl(row, t, 15)
	_btn(v, "Weiter", func(): _dialog.queue_free(); _dialog = null)

func _laptime(t: float) -> String:
	return "%d:%05.2f" % [int(t / 60), fmod(t, 60.0)]

# --- Meldungen, Menüs ------------------------------------------------------------------------
func toast(text: String, kind: String) -> void:
	var p := _panel(_toasts)
	var col: Color = {"cash": Color(0.2, 0.55, 0.3, 0.92), "err": Color(0.6, 0.2, 0.18, 0.92), "tier": Color(0.75, 0.5, 0.1, 0.95)}.get(kind, Color(0.12, 0.15, 0.22, 0.92))
	p.add_theme_stylebox_override("panel", _sb(col, 8, 8))
	_lbl(p, text, 15).autowrap_mode = TextServer.AUTOWRAP_OFF
	if kind == "tier": _show_cat(_cat)
	while _toasts.get_child_count() > 6: _toasts.get_child(0).queue_free(); _toasts.remove_child(_toasts.get_child(0))
	get_tree().create_timer(5.0).timeout.connect(func(): if is_instance_valid(p): p.queue_free())

func _pause_menu() -> void:
	if _pause: _pause.queue_free(); _pause = null; GameClock.speed = 1.0; return
	GameClock.speed = 0.0
	_pause = _panel(); _center(_pause)
	var v := _vbox(_pause, 10); v.custom_minimum_size.x = 300
	_lbl(v, "Pause", 26).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn(v, "Weiter", _pause_menu)
	_btn(v, "Speichern (F5)", func(): SaveSystem.save_game(main); toast("Gespeichert", "ok"))
	_btn(v, "Laden (F9)", func(): if SaveSystem.load_into_pending(): get_tree().reload_current_scene(), SaveSystem.has_save())
	_btn(v, "Neues Spiel", func(): SaveSystem.pending = {}; get_tree().reload_current_scene())
	_btn(v, "Beenden", func(): get_tree().quit())

func _title() -> void:
	GameClock.speed = 0.0
	var bg := ColorRect.new(); bg.color = Color(0.05, 0.07, 0.1, 0.55); bg.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var p := _panel(bg); _center(p)
	var v := _vbox(p, 12); v.custom_minimum_size.x = 460
	_lbl(v, "MICRO MOTORSPORTS", 40, Color(1, 0.62, 0.2)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl(v, "Vom Teilelieferanten zum Motorsport-Manager", 16, Color(0.75, 0.78, 0.85)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn(v, "Neues Spiel", func(): bg.queue_free(); GameClock.speed = 1.0; toast("Tipp: Verbinde 'Teile Müller' per Straße mit der Kundenwerkstatt in Hügelstadt.", "info"))
	_btn(v, "Spiel laden", func(): if SaveSystem.load_into_pending(): bg.queue_free(); get_tree().reload_current_scene(), SaveSystem.has_save())
	_btn(v, "Garage & Rennen (Prototyp)", func():
		GameClock.speed = 1.0; get_tree().change_scene_to_file("res://scenes/world/diorama_world.tscn"))
	_btn(v, "Beenden", func(): get_tree().quit())

func close_title() -> void:
	for c in get_children():
		if c is ColorRect: c.queue_free()
	GameClock.speed = 1.0

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo): return
	match e.keycode:
		KEY_R: if not tool.mode.begins_with("place:"): set_tool("road")
		KEY_C: set_tool("curve")
		KEY_X: set_tool("demolish")
		KEY_H: _road_view.heat_on = not _road_view.heat_on
		KEY_SPACE: GameClock.speed = 0.0 if GameClock.speed > 0 else 1.0; _update_top()
		KEY_1: GameClock.speed = 1.0; _update_top()
		KEY_2: GameClock.speed = 2.0; _update_top()
		KEY_3: GameClock.speed = 4.0; _update_top()
		KEY_ESCAPE:
			if tool.mode != "": set_tool("")
			elif _carwin.visible: _carwin.visible = false
			elif _info.visible: _close_info()
			else: _pause_menu()
