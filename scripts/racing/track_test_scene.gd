extends Node3D
## Test-Rennstrecke: Strecken-.glb + TrackController + N Karts (RacerMovement). Optional Spieler-Kart (Pfeiltasten).

@export var track_scene: PackedScene = preload("res://assets/models/tracks/kart_test/kart_track_test.glb")
@export var kart_scene: PackedScene = preload("res://assets/models/karts/starter/kart_starter_assembled.glb")
@export_range(1, 8) var racer_count: int = 6
@export var player_controlled: bool = false
@export var laps: int = 3
@export var auto_start: bool = true

const COLORS: Array[Color] = [Color("e8541a"), Color("1f6fd8"), Color("2fae4f"), Color("f2c230"), Color("c23bd4"), Color("e8e8e8"), Color("222222"), Color("2bc4c4")]

var track: TrackController
var hud: Label


func _ready() -> void:
	add_child(track_scene.instantiate())
	track = TrackController.new()
	track.name = "TrackController"
	track.laps = laps
	add_child(track)
	for i in racer_count:
		var r := RacerMovement.new()
		r.name = "Racer%d" % i
		r.racer_name = "Fahrer %d" % (i + 1)
		r.is_ai = not (player_controlled and i == racer_count - 1)
		r.pace = 1.0 - 0.03 * (racer_count - 1 - i)  # hinten Startende sind schneller -> Überholmanöver
		r.track = track
		var kart := kart_scene.instantiate()
		r.add_child(kart)
		_paint(kart, COLORS[i % COLORS.size()])
		add_child(r)
	_setup_view()
	track.positions_changed.connect(func(_o: Array[RacerMovement]) -> void: _update_hud())
	track.lap_completed.connect(func(_r: RacerMovement, _l: int, _t: float) -> void: _update_hud())
	if auto_start:
		track.start_race()


func _paint(kart: Node, c: Color) -> void:
	for mi: MeshInstance3D in kart.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m and m.resource_name == "Paint":
				var mm: StandardMaterial3D = m.duplicate()
				mm.albedo_color = c
				mi.set_surface_override_material(s, mm)


func _setup_view() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0, 52, 46)
	cam.fov = 40
	add_child(cam)
	cam.look_at(Vector3(0, 0, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -140, 0)
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.98, 0.84, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1.0, 0.9, 0.8)
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	hud = Label.new()
	hud.position = Vector2(24, 24)
	hud.add_theme_font_size_override("font_size", 22)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 6)
	var layer := CanvasLayer.new()
	layer.add_child(hud)
	add_child(layer)


func _update_hud() -> void:
	var t := "Runde / Platz\n"
	for r in track.order:
		var bl := track.best_lap(r)
		t += "%d. %s  R%d/%d  %s\n" % [track.position_of(r), r.racer_name, clampi(r.lap + 1, 0, track.laps), track.laps,
			"-" if bl == INF else "%.2fs" % bl]
	hud.text = t
