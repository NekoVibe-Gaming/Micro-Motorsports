class_name DioramaWorld
extends Node3D
## Spielbarer Loop: Welt-Übersicht -> Heim-Garage (Teile tauschen am 3D-Kart) -> Rennen auf dem Kart-Rundkurs
## gegen KI (+ MP-Peers) -> Ergebnis -> zurück in die Garage.

signal race_started(player: RacerMovement)
signal race_ended(results: Array[Dictionary])

@export var track_scene: PackedScene = preload("res://assets/models/tracks/kart_test/kart_track_test.glb")
@export var garage_scene: PackedScene = preload("res://assets/models/buildings/garage_home.glb")
## Garage steht südlich der Start-/Zielgeraden, Tor Richtung Strecke (-Z).
@export var garage_position: Vector3 = Vector3(12, 0, 37)
@export_range(2, 8) var grid_size: int = 6
@export var laps: int = 3
@export var player_name: String = "Du"
@export var player_color: Color = Color("e8541a")

const AI_COLORS: Array[Color] = [Color("1f6fd8"), Color("2fae4f"), Color("f2c230"), Color("c23bd4"), Color("2bc4c4"), Color("e8e8e8"), Color("222222")]
const AI_NAMES: PackedStringArray = ["Mila", "Jonas", "Rico", "Fenja", "Kalle", "Ines", "Bo"]

## Vom NetworkManager befüllt: Lobby-Konfigs der Peers {"peer_id": int, "name": String, "parts": [ids], "color": Color}.
var peer_configs: Array[Dictionary] = []

var camera: CameraDirector
var ui: GarageUI
var hud: RaceHUD
var kart: ModularVehicle
var track: TrackController
var player_racer: RacerMovement
var in_race: bool = false
var _garage: Node3D
var _kart_spot: Node3D


func _ready() -> void:
	if EconomyManager.money == EconomyManager.GAME_START_MONEY and EconomyManager.owned.is_empty(): EconomyManager.money = EconomyManager.START_MONEY
	EconomyManager.load_career()
	_build_environment()
	add_child(track_scene.instantiate())
	_garage = garage_scene.instantiate()
	_garage.position = garage_position
	add_child(_garage)
	_kart_spot = _garage.find_child("Mount_KART", true, false)
	kart = KartFactory.build({"color": player_color})
	_kart_spot.add_child(kart)
	camera = CameraDirector.new()
	add_child(camera)
	var k := _kart_spot.global_position
	# Kart links im Bild, Werkstatt-Panel rechts; Blick von vorn-rechts durchs Tor
	camera.garage_target = k + Vector3(-0.9, 0.2, 0.4)
	camera.garage_eye = k + Vector3(2.3, 1.9, -4.6)
	ui = GarageUI.new()
	add_child(ui)
	ui.set_vehicle(kart)
	ui.part_chosen.connect(_on_part_chosen)
	ui.view_pressed.connect(func(garage: bool) -> void: enter_garage() if garage else enter_world())
	ui.start_race_pressed.connect(start_race)
	hud = RaceHUD.new()
	hud.visible = false
	add_child(hud)
	hud.back_pressed.connect(end_race)
	camera.go_to(CameraDirector.Mode.WORLD, true)


func enter_world() -> void:
	ui.show_garage(false)
	camera.go_to(CameraDirector.Mode.WORLD)


func enter_garage() -> void:
	ui.show_garage(true)
	camera.go_to(CameraDirector.Mode.GARAGE)


func start_race() -> void:
	if in_race:
		return
	in_race = true
	ui.hide_all()
	track = TrackController.new()
	track.name = "TrackController"
	track.laps = laps
	add_child(track)
	# Startaufstellung: Peers + Spieler vorn in der Mitte, KI füllt auf (Host-Logik; SP = keine Peers).
	var slots := grid_size
	var ai_i := 0
	var player_slot := mini(2, slots - 1)
	var peer_i := 0
	for i in slots:
		var r := RacerMovement.new()
		r.name = "Racer%d" % i
		r.track = track
		if i == player_slot:
			player_racer = r
			r.racer_name = player_name
			r.is_ai = false
			kart.get_parent().remove_child(kart)
			kart.transform = Transform3D.IDENTITY
			r.vehicle = kart
			r.add_child(kart)
		elif peer_i < peer_configs.size():
			var cfg := peer_configs[peer_i]
			peer_i += 1
			r.racer_name = cfg.get("name", "Peer")
			r.is_ai = false
			r.set_multiplayer_authority(cfg.get("peer_id", 1))
			r.vehicle = KartFactory.build(cfg)
			r.add_child(r.vehicle)
		else:
			r.racer_name = AI_NAMES[ai_i % AI_NAMES.size()]
			r.pace = randf_range(0.95, 1.0)
			r.vehicle = KartFactory.build({"parts": _random_loadout(), "color": AI_COLORS[ai_i % AI_COLORS.size()]})
			r.add_child(r.vehicle)
			ai_i += 1
		add_child(r)
	hud.visible = true
	hud.bind(track, player_racer)
	track.racer_finished.connect(func(r: RacerMovement, place: int, _t: float) -> void:
		if r == player_racer:
			hud.prize = EconomyManager.award_place(place))
	track.race_finished.connect(func(res: Array[Dictionary]) -> void: race_ended.emit(res))
	camera.follow = player_racer
	camera.go_to(CameraDirector.Mode.RACE)
	track.start_race()
	race_started.emit(player_racer)


func end_race() -> void:
	if not in_race:
		return
	in_race = false
	kart.get_parent().remove_child(kart)
	kart.transform = Transform3D.IDENTITY
	kart.set_steer(0.0)
	_kart_spot.add_child(kart)
	for r in track.racers.duplicate():
		r.queue_free()
	track.queue_free()
	track = null
	player_racer = null
	camera.follow = null
	hud.visible = false
	enter_garage()


## Gekaufte Teile sofort einbauen; neue Teile kaufen, falls genug Geld.
func _on_part_chosen(p: PartResource) -> void:
	if EconomyManager.buy(p):
		kart.install(p)
	else:
		ui.show_hint("Zu wenig Geld: %s kostet %d $" % [p.display_name, p.price])
	ui.refresh_shop()
	ui._on_stats(kart.stats)


func _random_loadout() -> Array[StringName]:
	var ids: Array[StringName] = []
	for cat in KartFactory.SLOT_CATEGORIES:
		ids.append(KartFactory.parts_for(cat).pick_random().id)
	return ids


func _unhandled_input(e: InputEvent) -> void:
	if in_race or not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	# Klick auf die Garage (grob per Bodenpunkt) öffnet die Werkstatt
	var from := camera.project_ray_origin(e.position)
	var dir := camera.project_ray_normal(e.position)
	if absf(dir.y) < 0.001:
		return
	var hit := from + dir * (-from.y / dir.y)
	if camera.mode == CameraDirector.Mode.WORLD and Vector2(hit.x - garage_position.x, hit.z - garage_position.z).length() < 6.0:
		enter_garage()


func _build_environment() -> void:
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(240, 240)
	ground.mesh = pm
	ground.position.y = -0.06
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.55, 0.74, 0.40)
	gm.roughness = 1.0
	ground.material_override = gm
	add_child(ground)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -140, 0)
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.98, 0.84, 0.66)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1.0, 0.9, 0.8)
	e.ambient_light_energy = 0.65
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = Color(0.98, 0.84, 0.66)
	e.fog_density = 0.004
	env.environment = e
	add_child(env)
