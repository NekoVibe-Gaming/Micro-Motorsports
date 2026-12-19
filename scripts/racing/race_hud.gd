class_name RaceHUD
extends CanvasLayer
## Renn-Overlay: Platzierungen/Runden, Steuerhinweis, Ergebnis-Panel mit Rückkehr zur Werkstatt.

signal back_pressed

var track: TrackController
var player: RacerMovement
var _board: Label
var _center: Label
var _results: PanelContainer
var _results_text: Label
var _slip: Label
## Vom Spiel gesetzt, sobald der Spieler im Ziel ist (Preisgeld P1–6).
var prize: int = 0


func _ready() -> void:
	_board = _make_label(20)
	_board.position = Vector2(28, 24)
	add_child(_board)
	_center = _make_label(64)
	_center.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_center.position.y = 120
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_center)
	var hint := _make_label(16)
	hint.text = "← → ausscheren · ↓ bremsen · C Ego-Kamera"
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position += Vector2(28, -48)
	add_child(hint)
	_slip = _make_label(22)
	_slip.text = "WINDSCHATTEN"
	_slip.modulate = Color(0.55, 0.85, 1.0)
	_slip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_slip.position += Vector2(-70, -110)
	_slip.visible = false
	add_child(_slip)
	_results = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.96, 0.9, 0.95)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(26)
	_results.add_theme_stylebox_override("panel", sb)
	_results.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_results.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_results.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_results_text = Label.new()
	_results_text.add_theme_font_size_override("font_size", 20)
	_results_text.add_theme_color_override("font_color", Color("2b2b33"))
	box.add_child(_results_text)
	var b := Button.new()
	b.text = "Zurück zur Werkstatt"
	b.custom_minimum_size = Vector2(320, 50)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(func() -> void: back_pressed.emit())
	box.add_child(b)
	_results.add_child(box)
	_results.visible = false
	add_child(_results)


func bind(t: TrackController, p: RacerMovement) -> void:
	track = t
	player = p
	prize = 0
	_results.visible = false
	t.positions_changed.connect(func(_o: Array[RacerMovement]) -> void: _update_board())
	t.race_started.connect(func() -> void: _flash("LOS!"))
	t.racer_finished.connect(func(r: RacerMovement, place: int, _t: float) -> void:
		if r == player:
			_flash("P%d" % place))
	t.race_finished.connect(_show_results)
	_update_board()


func _process(_delta: float) -> void:
	_slip.visible = player != null and player.slipstream > 0.3
	if track and not track.running and track._countdown_left > 0.0:
		_center.text = str(ceili(track._countdown_left))


func _flash(t: String) -> void:
	_center.text = t
	var tw := create_tween()
	_center.modulate.a = 1.0
	tw.tween_interval(0.8)
	tw.tween_property(_center, "modulate:a", 0.0, 0.5)


func _update_board() -> void:
	var t := "Bergrennen · Bestzeit zählt\n" if track.point_to_point else "Runde %d/%d\n" % [clampi(player.lap + 1, 1, track.laps), track.laps]
	for r in track.order:
		t += ("▶ " if r == player else "   ") + "%d. %s\n" % [track.position_of(r), r.racer_name]
	_board.text = t


func _show_results(results: Array[Dictionary]) -> void:
	var t := "Ergebnis\n\n"
	for res in results:
		var bl: float = res.best_lap
		t += "%s P%d  %s  %.2fs  (beste %s)\n" % ["▶" if res.racer == player else "  ", res.place,
			res.racer.racer_name, res.time, "-" if bl == INF else "%.2fs" % bl]
	t += "\nPreisgeld: +%d $  (Kasse %d $)" % [prize, EconomyManager.money] if prize > 0 else "\nKein Preisgeld (nur P1–6)"
	_results_text.text = t
	_results.visible = true


func _make_label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	return l
