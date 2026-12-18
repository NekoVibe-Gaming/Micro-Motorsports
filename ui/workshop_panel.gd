extends PanelContainer
## Werkstatt-Menü: Kart in 3D (Drehteller, eigene Welt), Werte, Verschleiß, Kisten, Teile kaufen/einbauen (Modell ändert sich sofort).
var ws: Workshop
var hud: Node
var _car: CustomizableCar
var _pivot: Node3D
var _info: Label
var _bars := {}
var _wear := {}
var _slots: VBoxContainer
const MAXV := {"max_speed": 22.0, "acceleration": 10.0, "drift_grip": 17.0}

func _ready() -> void:
	add_theme_stylebox_override("panel", hud.card(16))
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 16); add_child(hb)
	# 3D-Vorschau
	var vc := SubViewportContainer.new(); vc.custom_minimum_size = Vector2(380, 380); vc.stretch = true; hb.add_child(vc)
	var vp := SubViewport.new(); vp.own_world_3d = true; vp.transparent_bg = false; vp.msaa_3d = Viewport.MSAA_4X; vc.add_child(vp)
	var we := WorldEnvironment.new(); var env := Environment.new(); env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.97, 0.9, 0.8); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.9, 0.88, 0.92); env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; we.environment = env; vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, -30, 0); sun.light_color = Color(1, 0.92, 0.8); sun.shadow_enabled = true; vp.add_child(sun)
	var cam := Camera3D.new(); cam.position = Vector3(0, 2.7, 5.4); cam.fov = 34; vp.add_child(cam); cam.look_at(Vector3(0, 0.3, 0))
	var k := Kit.new(); k.cyl(Vector3(0, -0.05, 0), 1.6, 0.05, Color(0.78, 0.77, 0.75), 40)
	_pivot = Node3D.new(); vp.add_child(_pivot)
	var plate := Node3D.new(); vp.add_child(plate); Art.mesh_node(plate, k.commit())
	_car = CustomizableCar.new(); _car.setup = ws.car; _pivot.add_child(_car)
	# Rechte Seite
	var vb := VBoxContainer.new(); vb.custom_minimum_size.x = 430; vb.add_theme_constant_override("separation", 6); hb.add_child(vb)
	var head := HBoxContainer.new(); vb.add_child(head)
	var t := Label.new(); t.text = "%s – %s" % [ws.site_name(), ws.car.car_name]; t.add_theme_font_size_override("font_size", 22); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(t)
	var x := Button.new(); x.text = "X"; x.pressed.connect(queue_free); head.add_child(x)
	_info = Label.new(); vb.add_child(_info)
	var grid := GridContainer.new(); grid.columns = 2; vb.add_child(grid)
	for s in [["max_speed", "Topspeed"], ["acceleration", "Beschleunigung"], ["drift_grip", "Kurven-Grip"]]:
		var l := Label.new(); l.text = s[1]; l.custom_minimum_size.x = 150; grid.add_child(l)
		var pb := ProgressBar.new(); pb.custom_minimum_size = Vector2(260, 14); pb.show_percentage = false; pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER; grid.add_child(pb)
		_bars[s[0]] = pb
	vb.add_child(HSeparator.new())
	_slots = VBoxContainer.new(); vb.add_child(_slots)
	ws.car.changed.connect(_refresh)
	ws.status_changed.connect(_refresh)
	_refresh()
	_center.call_deferred()

func _center() -> void:
	reset_size()
	position = (get_viewport_rect().size - size) * 0.5 + Vector2(0, -20)

func _exit_tree() -> void:
	if ws and is_instance_valid(ws):
		if ws.car.changed.is_connected(_refresh): ws.car.changed.disconnect(_refresh)
		if ws.status_changed.is_connected(_refresh): ws.status_changed.disconnect(_refresh)

func _process(dt: float) -> void:
	_pivot.rotate_y(dt * 0.6)

func _refresh() -> void:
	if not is_instance_valid(ws): queue_free(); return
	var st := ws.car.stats()
	_info.text = "%s · Zustand %d%% · Ersatzteil-Kisten %d/%d%s" % [ws.status_text(), int(ws.car.condition() * 100), ws.stock, Workshop.MAX_STOCK,
		" (+%d unterwegs)" % ws.ordered if ws.ordered > 0 else ""]
	for k in _bars: _bars[k].value = 100.0 * st[k] / MAXV[k]
	for c in _slots.get_children(): c.queue_free()
	var home := ws.state in ["home", "service"]
	_pivot.scale = Vector3.ONE * {"kart": 1.0, "rally": 0.58, "gt": 0.47}[ws.car.car_class]
	# Klasse / Umbau
	var crow := HBoxContainer.new(); _slots.add_child(crow)
	var cl := Label.new(); cl.text = "Klasse\n" + ws.car.class_name_de(); cl.custom_minimum_size.x = 92; cl.add_theme_font_size_override("font_size", 14); crow.add_child(cl)
	for cls in CarSetup.ORDER:
		var c: Dictionary = CarSetup.CLASSES[cls]
		var cb := Button.new(); cb.custom_minimum_size = Vector2(108, 50); cb.add_theme_font_size_override("font_size", 13)
		var cur: bool = ws.car.car_class == cls
		var lower: bool = CarSetup.ORDER.find(cls) < CarSetup.ORDER.find(ws.car.car_class)
		var lk: bool = EconomyManager.fame < c.fame
		cb.text = "Aktiv:\n" + c.name if cur else (c.name if lower else (c.name + "\nab Ruhm %d" % c.fame if lk else c.name + "-Umbau\n$%d" % c.cost))
		cb.disabled = cur or lower or lk or not home
		if cur: cb.add_theme_color_override("font_disabled_color", Color(0.15, 0.55, 0.25))
		cb.pressed.connect(func(): if ws.upgrade_class(cls): hud.part_bought())
		crow.add_child(cb)
	for s in 4:
		var row := HBoxContainer.new(); _slots.add_child(row)
		var cur := ws.car.part(s)
		var l := Label.new(); l.custom_minimum_size.x = 92
		l.text = "%s\n%d%% Verschl." % [CarPartData.slot_name(s), int(ws.car.wear.get(s, 0.0) * 100)]
		l.add_theme_font_size_override("font_size", 14); row.add_child(l)
		for p in PartsDB.for_slot(s):
			var b := Button.new(); b.custom_minimum_size = Vector2(108, 50); b.add_theme_font_size_override("font_size", 13)
			var locked: bool = EconomyManager.fame < p.unlock_fame
			var installed: bool = cur == p
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if installed: b.text = "Eingebaut:\n" + p.display_name; b.add_theme_color_override("font_disabled_color", Color(0.15, 0.55, 0.25))
			elif locked: b.text = "%s\nab Ruhm %d" % [p.display_name, p.unlock_fame]
			else: b.text = "%s\n$%d" % [p.display_name, p.cost]
			b.disabled = installed or locked or not home
			b.tooltip_text = "Topspeed %+.1f · Beschl. %+.1f · Grip %+.1f · Verschleiß %.0f%%/Runde" % [p.max_speed, p.acceleration, p.drift_grip, p.wear_rate * 100]
			b.pressed.connect(func():
				if EconomyManager.pay(p.cost):
					ws.car.install(p); hud.part_bought()
					EconomyManager.notify.emit("%s eingebaut" % p.display_name, "ok"))
			row.add_child(b)
	if not home:
		var w := Label.new(); w.text = "Teile können nur in der Werkstatt eingebaut werden."; w.modulate = Color(0.8, 0.3, 0.2); _slots.add_child(w)
