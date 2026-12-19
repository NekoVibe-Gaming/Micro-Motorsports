class_name LobbyOverlay
extends CanvasLayer
## Kompaktes Lobby-Overlay (Start/Garage): Solo spielen · Lobby hosten (Port 7777) · Beitreten (IP).
## Spielerliste aus NetworkManager.players; „Rennen starten“ nur beim Host.

signal solo_pressed
signal start_pressed

const ACCENT := Color("e8541a")

var panel: PanelContainer
var toggle_button: Button
var ip_edit: LineEdit
var status_label: Label
var start_button: Button
var leave_button: Button
var _list: VBoxContainer
var _mode_row: HBoxContainer


func _ready() -> void:
	layer = 5
	_build()
	NetworkManager.lobby_changed.connect(func(_p: Dictionary) -> void: refresh())
	NetworkManager.status_changed.connect(func(t: String) -> void: status_label.text = t)
	refresh()


func open(on: bool) -> void:
	panel.visible = on
	toggle_button.visible = not on


func hide_all() -> void:
	panel.visible = false
	toggle_button.visible = false


func refresh() -> void:
	var online := NetworkManager.online
	_mode_row.visible = not online
	ip_edit.get_parent().visible = not online
	leave_button.visible = online
	start_button.visible = NetworkManager.is_host()
	for c in _list.get_children():
		c.queue_free()
	for h in NetworkManager.humans():
		var row := HBoxContainer.new()
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(14, 14)
		dot.color = h.get("color", ACCENT)
		row.add_child(dot)
		var me: bool = h.peer_id == multiplayer.get_unique_id()
		row.add_child(_label("%s%s%s" % [h.name, "  (Host)" if h.peer_id == 1 else "", "  ← du" if me else ""], 16, Color("3a2f28")))
		_list.add_child(row)
	if online:
		var n := NetworkManager.players.size()
		_list.add_child(_label("%d/%d Spieler · %d KI füllt auf" % [n, NetworkManager.GRID_SIZE, maxi(0, NetworkManager.GRID_SIZE - n)], 14, Color("8a7a6a")))


func _build() -> void:
	toggle_button = _button("Mehrspieler", func() -> void: open(true))
	toggle_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	add_child(toggle_button)
	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.96, 0.9, 0.94)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size.x = 380
	panel.add_child(v)
	var head := HBoxContainer.new()
	var title := _label("Spielmodus", 20, Color("3a2f28"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button("–", func() -> void: open(false)))
	v.add_child(head)
	_mode_row = HBoxContainer.new()
	_mode_row.add_theme_constant_override("separation", 8)
	_mode_row.add_child(_button("Solo spielen", func() -> void:
		NetworkManager.leave()
		open(false)
		solo_pressed.emit(), true))
	_mode_row.add_child(_button("Lobby hosten", func() -> void: NetworkManager.host()))
	v.add_child(_mode_row)
	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 8)
	ip_edit = LineEdit.new()
	ip_edit.text = NetworkManager.DEFAULT_IP
	ip_edit.placeholder_text = "IP-Adresse"
	ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(ip_edit)
	join_row.add_child(_button("Beitreten", func() -> void: NetworkManager.join(ip_edit.text)))
	v.add_child(join_row)
	status_label = _label("", 14, Color("8a7a6a"))
	v.add_child(status_label)
	_list = VBoxContainer.new()
	v.add_child(_list)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	start_button = _button("Rennen starten", func() -> void: start_pressed.emit(), true)
	actions.add_child(start_button)
	leave_button = _button("Verlassen", func() -> void:
		NetworkManager.leave()
		status_label.text = "")
	actions.add_child(leave_button)
	v.add_child(actions)
	add_child(panel)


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
	b.custom_minimum_size.y = 40
	b.add_theme_font_size_override("font_size", 16)
	if primary:
		var sb := StyleBoxFlat.new()
		sb.bg_color = ACCENT
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(8)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(cb)
	return b
