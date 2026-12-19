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
@export var player_suit: Color = Color("2b3a55")
@export var player_helmet: Color = Color("f2f2f2")

const AI_COLORS: Array[Color] = [Color("1f6fd8"), Color("2fae4f"), Color("f2c230"), Color("c23bd4"), Color("2bc4c4"), Color("e8e8e8"), Color("222222")]
const AI_NAMES: PackedStringArray = ["Mila", "Jonas", "Rico", "Fenja", "Kalle", "Ines", "Bo"]

## Menschliche Fahrer fürs nächste Rennen (NetworkManager.humans(): {"peer_id", "name", "parts", "color", "suit", "helmet"}).
## Leer = Solo (nur lokaler Spieler).
var peer_configs: Array[Dictionary] = []
var lobby: LobbyOverlay
## Karts der Mitspieler neben dem eigenen Stellplatz (peer_id -> Kart).
var guest_karts: Dictionary[int, ModularVehicle] = {}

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
	_build_environment()
	add_child(track_scene.instantiate())
	_garage = garage_scene.instantiate()
	_garage.position = garage_position
	add_child(_garage)
	_kart_spot = _garage.find_child("Mount_KART", true, false)
	kart = KartFactory.build(local_config())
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
	lobby = LobbyOverlay.new()
	add_child(lobby)
	lobby.start_pressed.connect(start_race)
	NetworkManager.set_local_config(local_config())
	NetworkManager.lobby_changed.connect(func(_p: Dictionary) -> void: _refresh_guest_karts())
	NetworkManager.race_start.connect(func(humans: Array[Dictionary], rng_seed: int) -> void:
		peer_configs = humans
		_begin_race(rng_seed))
	camera.go_to(CameraDirector.Mode.WORLD, true)


## Eigene Lobby-Konfig: eingebaute Teile + Lack- und Fahrer-Farben.
func local_config() -> Dictionary:
	return {"name": player_name, "parts": KartFactory.loadout_of(kart) if kart else KartFactory.DEFAULT_LOADOUT,
		"color": player_color, "suit": player_suit, "helmet": player_helmet}


## Mitspieler-Karts in der Garage spiegeln (neu gebaut bei jeder Lobby-Änderung, z. B. Teilewechsel).
func _refresh_guest_karts() -> void:
	for k: ModularVehicle in guest_karts.values():
		k.queue_free()
	guest_karts.clear()
	if in_race:
		return
	var i := 0
	for h in NetworkManager.humans():
		if h.peer_id == multiplayer.get_unique_id():
			continue
		var g := KartFactory.build(h)
		g.name = "Guest%d" % h.peer_id
		g.position = Vector3((1.0 if i % 2 == 0 else -1.0) * (1.7 + 1.7 * (i / 2)), 0, 0)
		_kart_spot.add_child(g)
		guest_karts[h.peer_id] = g
		i += 1


func enter_world() -> void:
	ui.show_garage(false)
	camera.go_to(CameraDirector.Mode.WORLD)


func enter_garage() -> void:
	ui.show_garage(true)
	camera.go_to(CameraDirector.Mode.GARAGE)


## SP: sofort starten. MP: nur der Host startet, alle Peers bauen dieselbe Aufstellung über NetworkManager.race_start.
func start_race() -> void:
	if in_race:
		return
	if NetworkManager.online:
		if not NetworkManager.start_race():
			ui.show_hint("Der Host startet das Rennen")
		return
	peer_configs = []
	_begin_race(randi())


func _begin_race(rng_seed: int) -> void:
	if in_race:
		return
	in_race = true
	ui.hide_all()
	lobby.hide_all()
	_refresh_guest_karts()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	track = TrackController.new()
	track.name = "TrackController"
	track.laps = laps
	add_child(track)
	# Startaufstellung (auf allen Peers identisch, Knotennamen = Sync-Pfade): Menschen nach peer_id ab Platz 3
	# (bzw. so weit vorn wie nötig), KI füllt bis grid_size auf. Solo = nur der lokale Spieler.
	var my_id := multiplayer.get_unique_id()
	var humans: Array[Dictionary] = peer_configs.duplicate()
	if humans.is_empty():
		humans.append({"peer_id": my_id})
	var slots := maxi(grid_size, humans.size())
	var first_human := clampi(2, 0, slots - humans.size())
	var ai_i := 0
	for i in slots:
		var r := RacerMovement.new()
		r.name = "Racer%d" % i
		r.track = track
		var h := i - first_human
		if h >= 0 and h < humans.size():
			var cfg := humans[h]
			var pid: int = cfg.get("peer_id", 1)
			r.is_ai = false
			r.set_multiplayer_authority(pid)
			if pid == my_id:
				player_racer = r
				r.racer_name = player_name
				kart.get_parent().remove_child(kart)
				kart.transform = Transform3D.IDENTITY
				r.vehicle = kart
			else:
				r.racer_name = cfg.get("name", "Peer")
				r.vehicle = KartFactory.build(cfg)
			r.add_child(r.vehicle)
		else:
			r.racer_name = AI_NAMES[ai_i % AI_NAMES.size()]
			r.pace = rng.randf_range(0.95, 1.0)
			r.vehicle = KartFactory.build({"parts": _random_loadout(rng), "color": AI_COLORS[ai_i % AI_COLORS.size()],
				"suit": AI_COLORS[(ai_i + 3) % AI_COLORS.size()]})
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
	lobby.open(false)
	_refresh_guest_karts()
	enter_garage()


## Gekaufte Teile sofort einbauen; neue Teile kaufen, falls genug Geld.
func _on_part_chosen(p: PartResource) -> void:
	if EconomyManager.buy(p):
		kart.install(p)
		NetworkManager.set_local_config(local_config())
	else:
		ui.show_hint("Zu wenig Geld: %s kostet %d $" % [p.display_name, p.price])
	ui.refresh_shop()
	ui._on_stats(kart.stats)


func _random_loadout(rng: RandomNumberGenerator) -> Array[StringName]:
	var ids: Array[StringName] = []
	for cat in KartFactory.SLOT_CATEGORIES:
		var opts := KartFactory.parts_for(cat)
		ids.append(opts[rng.randi_range(0, opts.size() - 1)].id)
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
