class_name WorldFx
## Lesbarkeit in der 3D-Welt: aufsteigende Beträge, Icons, Ladebalken.
static var _px: ImageTexture

static func popup(parent: Node, pos: Vector3, text: String, col := Color(0.2, 0.75, 0.3)) -> void:
	var l := label(text, 64, col)
	parent.add_child(l); l.global_position = pos
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "global_position", pos + Vector3(0, 4.0, 0), 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(1.0)
	tw.chain().tween_callback(l.queue_free)

static func label(text: String, size := 48, col := Color.WHITE) -> Label3D:
	var l := Label3D.new(); l.text = text; l.font_size = size; l.pixel_size = 0.01; l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.fixed_size = false
	l.outline_size = 14; l.outline_modulate = Color(0.1, 0.1, 0.12, 0.85); l.render_priority = 5; l.outline_render_priority = 4
	l.font = SystemFont.new(); (l.font as SystemFont).font_weight = 800
	return l

## Ladebalken (zwei Billboard-Sprites, Vordergrund per Region gekürzt).
static func bar(parent: Node3D, pos: Vector3, col := Color(0.3, 0.85, 0.4)) -> Sprite3D:
	if _px == null:
		var img := Image.create(100, 12, false, Image.FORMAT_RGBA8); img.fill(Color.WHITE); _px = ImageTexture.create_from_image(img)
	var bg := Sprite3D.new(); bg.texture = _px; bg.pixel_size = 0.022; bg.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bg.modulate = Color(0.1, 0.1, 0.12, 0.8); bg.no_depth_test = true; bg.render_priority = 3; bg.position = pos
	var fg := Sprite3D.new(); fg.texture = _px; fg.pixel_size = 0.022; fg.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fg.modulate = col; fg.no_depth_test = true; fg.render_priority = 4; fg.centered = false; fg.offset = Vector2(-50, -6)
	fg.region_enabled = true; fg.region_rect = Rect2(0, 0, 0, 12); fg.position = Vector3(0, 0, 0.01)
	bg.add_child(fg); parent.add_child(bg); bg.visible = false
	return bg

static func set_bar(b: Sprite3D, v: float) -> void:
	b.visible = v > 0.0 and v < 1.0
	(b.get_child(0) as Sprite3D).region_rect = Rect2(2, 2, clampf(v, 0, 1) * 96, 8)
	(b.get_child(0) as Sprite3D).offset = Vector2(-48, -4)
