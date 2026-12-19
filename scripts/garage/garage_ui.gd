class_name GarageUI
extends CanvasLayer
## Werkstatt-Panel: Teile per Klick tauschen (Motor/Reifen/Spoiler), Stat-Balken, "Rennen starten".
## Welt-Leiste: Wechsel Welt <-> Werkstatt. Kennt das Kart nur über set_vehicle(); meldet Aktionen per Signal.

signal part_chosen(part: PartResource)
signal start_race_pressed
signal view_pressed(garage: bool)
## Welt-Leiste: Spezialisten-Werkstatt am Berg (Region 2).
signal mountain_pressed

const CAT_LABELS := {PartResource.Category.ENGINE: "Motor", PartResource.Category.TIRES: "Reifen",
	PartResource.Category.AERO: "Spoiler"}
const STAT_ROWS := [[&"top_speed", "Topspeed", 50.0, 85.0, "%.0f km/h"], [&"acceleration", "Beschleunigung", 6.0, 13.0, "%.1f"],
	[&"cornering_grip", "Kurvengrip", 0.8, 1.5, "%.2f g"], [&"braking", "Bremse", 8.0, 15.0, "%.1f"]]
const ACCENT := Color("e8541a")

var panel: PanelContainer
var world_bar: HBoxContainer
var start_button: Button
var _part_buttons: Dictionary[StringName, Button] = {}
var _bars: Dictionary[StringName, ProgressBar] = {}
var _values: Dictionary[StringName, Label] = {}
var _vehicle: ModularVehicle
var money_label: Label
var _hint: Label
## Teilekatalog (KartFactory / RallyFactory: gleiche statische API) + Panel-Titel.
var factory: GDScript = KartFactory
var title: String = "Werkstatt"


func _ready() -> void:
	_build_world_bar()
	_build_panel()
	_build_money()
	show_garage(false)
	EconomyManager.money_changed.connect(func(_m: int) -> void: refresh_shop())
	refresh_shop()


## Kontostand oben + Preise/Besitz auf den Teile-Buttons.
func refresh_shop() -> void:
	money_label.text = "%d $" % EconomyManager.money
	for id in _part_buttons:
		var p: PartResource = factory.call(&"find_part", id)
		var b := _part_buttons[id]
		b.text = p.display_name if EconomyManager.owns(p) else "%s\n%d $" % [p.display_name, p.price]
		b.modulate = Color.WHITE if EconomyManager.can_afford(p) else Color(1, 1, 1, 0.5)
		b.tooltip_text = "Gekauft" if EconomyManager.owns(p) else "Kaufen: %d $" % p.price


func show_hint(t: String) -> void:
	_hint.text = t
	_hint.modulate.a = 1.0
	create_tween().tween_property(_hint, "modulate:a", 0.0, 0.6).set_delay(1.6)


func _build_money() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("fbf6ee")
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(8)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", sb)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 16)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	money_label = _label("", 24, Color("2f8a3e"))
	box.add_child(money_label)
	add_child(box)


func set_vehicle(v: ModularVehicle) -> void:
	if _vehicle and _vehicle.stats_changed.is_connected(_on_stats):
		_vehicle.stats_changed.disconnect(_on_stats)
	_vehicle = v
	v.stats_changed.connect(_on_stats)
	_on_stats(v.stats)


## Katalog wechseln (Heim-Garage <-> Schotter-Tuner): Panel neu aufbauen.
func set_factory(f: GDScript, panel_title: String) -> void:
	if f == factory and panel_title == title:
		return
	factory = f
	title = panel_title
	var was := panel.visible
	panel.queue_free()
	_part_buttons.clear()
	_bars.clear()
	_values.clear()
	_build_panel()
	panel.visible = was
	refresh_shop()


func show_garage(on: bool) -> void:
	panel.visible = on
	world_bar.visible = not on


func hide_all() -> void:
	panel.visible = false
	world_bar.visible = false


func _build_world_bar() -> void:
	world_bar = HBoxContainer.new()
	world_bar.add_theme_constant_override("separation", 12)
	world_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	world_bar.position += Vector2(-280, -90)
	world_bar.add_child(_button("Zur Werkstatt", func() -> void: view_pressed.emit(true)))
	world_bar.add_child(_button("Berg: Schotter-Tuner", func() -> void: mountain_pressed.emit()))
	world_bar.add_child(_button("Rennen starten", func() -> void: start_race_pressed.emit(), true))
	add_child(world_bar)


func _build_panel() -> void:
	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.96, 0.9, 0.94)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(22)
	sb.shadow_color = Color(0, 0, 0, 0.18)
	sb.shadow_size = 10
	panel.add_theme_stylebox_override("panel", sb)
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -440
	panel.offset_right = -36
	panel.offset_top = 36
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(_label(title, 30, Color("2b2b33")))
	for cat: PartResource.Category in KartFactory.SLOT_CATEGORIES:
		box.add_child(_label(CAT_LABELS[cat], 18, Color("6b6258")))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var group := ButtonGroup.new()
		for p: PartResource in factory.call(&"parts_for", cat):
			var b := _button(p.display_name, func() -> void: part_chosen.emit(p))
			b.toggle_mode = true
			b.button_group = group
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 15)
			_style_toggle(b)
			row.add_child(b)
			_part_buttons[p.id] = b
		box.add_child(row)
	box.add_child(HSeparator.new())
	for s: Array in STAT_ROWS:
		var row := HBoxContainer.new()
		var l := _label(s[1], 16, Color("2b2b33"))
		l.custom_minimum_size.x = 130
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.min_value = s[2]
		bar.max_value = s[3]
		bar.step = 0.01
		bar.custom_minimum_size = Vector2(150, 14)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := StyleBoxFlat.new()
		fill.bg_color = ACCENT
		fill.set_corner_radius_all(7)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.1)
		bg.set_corner_radius_all(7)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", bg)
		row.add_child(bar)
		var v := _label("", 15, Color("6b6258"))
		v.custom_minimum_size.x = 80
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(v)
		box.add_child(row)
		_bars[s[0]] = bar
		_values[s[0]] = v
	_hint = _label("", 15, Color("c0392b"))
	box.add_child(_hint)
	box.add_child(HSeparator.new())
	start_button = _button("Rennen starten", func() -> void: start_race_pressed.emit(), true)
	box.add_child(start_button)
	box.add_child(_button("Zur Welt", func() -> void: view_pressed.emit(false)))
	add_child(panel)


func _on_stats(stats: Dictionary[StringName, float]) -> void:
	for s: Array in STAT_ROWS:
		var val: float = stats.get(s[0], 0.0)
		_bars[s[0]].value = val
		_values[s[0]].text = s[4] % val
	if _vehicle:
		var ids: Array[StringName] = factory.call(&"loadout_of", _vehicle)
		for id in _part_buttons:
			_part_buttons[id].set_pressed_no_signal(ids.has(id))


func _style_toggle(b: Button) -> void:
	for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb := StyleBoxFlat.new()
		var on: bool = st.contains("pressed")
		sb.bg_color = ACCENT if on else Color("e9e0d2")
		if st == "hover":
			sb.bg_color = Color("ddd2c0")
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(6)
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", Color("2b2b33"))
	b.add_theme_color_override("font_hover_color", Color("2b2b33"))
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)


func _label(t: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l


func _button(t: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 52 if primary else 38
	b.add_theme_font_size_override("font_size", 22 if primary else 16)
	if primary:
		for st in ["normal", "hover", "pressed"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = ACCENT.lightened(0.12 if st == "hover" else 0.0).darkened(0.15 if st == "pressed" else 0.0)
			sb.set_corner_radius_all(12)
			sb.set_content_margin_all(10)
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_color_override("font_color", Color.WHITE)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.pressed.connect(cb)
	return b
