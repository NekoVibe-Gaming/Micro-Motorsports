class_name DioramaWorld
extends Node3D
## Spielbarer Loop: Welt-Übersicht -> Heim-Garage (Teile tauschen am 3D-Kart) -> Rennen auf dem Kart-Rundkurs
## gegen KI (+ MP-Peers) -> Ergebnis -> zurück in die Garage.
## Region 2 (Gebirge): Schotter-Tuner am Bergfuß (Rallye-Auto, Klasse 2) -> Hillclimb Tal -> Gipfel (Einzelstart, Bestzeit).

signal race_started(player: RacerMovement)
signal race_ended(results: Array[Dictionary])

@export var track_scene: PackedScene = preload("res://assets/models/tracks/kart_test/kart_track_test.glb")
@export var garage_scene: PackedScene = preload("res://assets/models/buildings/garage_home.glb")
## Garage steht südlich der Start-/Zielgeraden, Tor Richtung Strecke (-Z).
@export var garage_position: Vector3 = Vector3(12, 0, 37)
@export_range(2, 8) var grid_size: int = 6
@export_group("Region 2: Gebirge")
@export var mountain_scene: PackedScene = preload("res://assets/models/tracks/hillclimb/hillclimb_mountain.glb")
@export var workshop_scene: PackedScene = preload("res://assets/models/buildings/workshop_gravel.glb")
@export var transporter_scene: PackedScene = preload("res://assets/models/vehicles/transporter.glb")
@export_file("*.json") var hillclimb_json: String = "res://assets/models/tracks/hillclimb/hillclimb_centerline.json"
## Region-Ursprung (Blender-Origin der Bergstrecke), Werkstatt am Bergfuß, Tor Richtung Berg (-Z).
@export var mountain_position: Vector3 = Vector3(0, 0, -660)
@export var workshop_position: Vector3 = Vector3(-64, 0, -646)
@export var gravel_grip: float = 0.8
@export_group("Welt (860 x 1000 m: Terrain, Landstraße, Kleinstadt, Deko)")
## Diorama-Insel + Hauptstraße/Vorplätze (tools/blender/world_island.py, Layout in world_layout.py).
@export var island_scene: PackedScene = preload("res://assets/models/world/island.glb")
@export var kart_dressing_scene: PackedScene = preload("res://assets/models/world/kart_dressing.glb")
@export var visitor_car_scene: PackedScene = preload("res://assets/models/vehicles/visitor_car.glb")
## Kleinstadt Talhausen (tools/blender/world_town.py) + Verkehr/Passanten-Wege.
@export var town_scene: PackedScene = preload("res://assets/models/world/town.glb")
@export var flora_scene: PackedScene = preload("res://assets/models/world/flora.glb")
@export_file("*.json") var flora_json: String = "res://assets/models/world/flora.json"
@export var civil_car_scene: PackedScene = preload("res://assets/models/vehicles/civilcar.glb")
@export var police_scene: PackedScene = preload("res://assets/models/vehicles/police_car.glb")
@export var fire_scene: PackedScene = preload("res://assets/models/vehicles/fire_truck.glb")
@export var pedestrian_scene: PackedScene = preload("res://assets/models/world/pedestrian.glb")
## Verkehr: Landstraße Garage <-> Schotter-Tuner ("country") + zwei Stadt-Blockschleifen, gemeinsame Kreuzungen.
@export_file("*.json") var traffic_json: String = "res://assets/models/world/town_traffic.json"
@export var parked_transporter: Transform3D = Transform3D(Basis.IDENTITY, Vector3(33, 0.05, 33))
@export_group("")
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
## Aktive Disziplin: &"kart" (Heim-Garage, Rundkurs) | &"hillclimb" (Schotter-Tuner, Bergrennen).
var event: StringName = &"kart"
var rally: ModularVehicle
var traffic: TrafficLoop
var town_traffic: Array[TrafficLoop] = []
var pedestrians: Pedestrians
var _rotors: Array[Node3D] = []
var spectators: Array[Node3D] = []
## Fotoblitze an den Zuschauergruppen des Gebirgspasses (folgt im Bergrennen dem Spieler).
var photo_flash: PhotoFlash
var _rally_spot: Node3D
var _workshop: Node3D
var _home_cam: Array[Vector3] = []
var _clock: float = 0.0
var _garage: Node3D
var _kart_spot: Node3D


func _ready() -> void:
	_build_environment()
	var island := island_scene.instantiate()
	add_child(island)
	WorldMaterials.apply(island)
	for r in island.find_children("Rotor_*", "", true, false):
		_rotors.append(r as Node3D)
	add_child(track_scene.instantiate())
	_build_town()
	var deco := kart_dressing_scene.instantiate()
	deco.name = "KartDressing"
	add_child(deco)
	_collect_spectators(deco)
	var parked := transporter_scene.instantiate() as Node3D
	parked.name = "ParkedTransporter"
	parked.transform = parked_transporter
	add_child(parked)
	_garage = garage_scene.instantiate()
	_garage.position = garage_position
	add_child(_garage)
	_kart_spot = _garage.find_child("Mount_KART", true, false)
	kart = KartFactory.build(local_config())
	_kart_spot.add_child(kart)
	_build_mountain_region()
	camera = CameraDirector.new()
	add_child(camera)
	var k := _kart_spot.global_position
	# Kart links im Bild, Werkstatt-Panel rechts; Blick von vorn-rechts durchs Tor
	camera.garage_target = k + Vector3(-0.9, 0.2, 0.4)
	camera.garage_eye = k + Vector3(2.3, 1.9, -4.6)
	_home_cam = [camera.garage_target, camera.garage_eye]
	# Welt-Übersicht: Club-Tal vorn, Landstraße mit Flussbrücke zur Kleinstadt (WASD/Rechtsklick ziehen, Mausrad zoomt)
	camera.world_target = Vector3(-10, 0, -60)
	camera.world_offset = Vector3(70, 190, 200)
	camera.world_fov = 40.0
	ui = GarageUI.new()
	add_child(ui)
	ui.set_vehicle(kart)
	ui.part_chosen.connect(_on_part_chosen)
	ui.view_pressed.connect(func(garage: bool) -> void: enter_garage() if garage else enter_world())
	ui.mountain_pressed.connect(enter_mountain_garage)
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
		event = NetworkManager.event
		_begin_race(rng_seed))
	camera.go_to(CameraDirector.Mode.WORLD, true)


## Eigene Lobby-Konfig: eingebaute Teile + Lack- und Fahrer-Farben.
func local_config() -> Dictionary:
	return {"name": player_name, "parts": KartFactory.loadout_of(kart) if kart else KartFactory.DEFAULT_LOADOUT,
		"rally": RallyFactory.loadout_of(rally) if rally else RallyFactory.DEFAULT_LOADOUT,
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
	event = &"kart"
	ui.set_factory(KartFactory, "Werkstatt")
	ui.set_vehicle(kart)
	camera.garage_target = _home_cam[0]
	camera.garage_eye = _home_cam[1]
	ui.show_garage(true)
	camera.go_to(CameraDirector.Mode.GARAGE)


## Spezialisten-Werkstatt am Bergfuß: Rallye-Auto tunen, Start = Bergrennen.
func enter_mountain_garage() -> void:
	event = &"hillclimb"
	ui.set_factory(RallyFactory, "Schotter-Tuner")
	ui.set_vehicle(rally)
	var c := _rally_spot.global_position
	camera.garage_target = c + Vector3(-1.4, 0.7, 0.2)
	camera.garage_eye = c + Vector3(1.6, 2.4, -7.6)
	ui.show_garage(true)
	camera.go_to(CameraDirector.Mode.GARAGE)


func is_hillclimb() -> bool:
	return event == &"hillclimb"


## Fahrzeug der aktiven Disziplin.
func active_vehicle() -> ModularVehicle:
	return rally if is_hillclimb() else kart


## SP: sofort starten. MP: nur der Host startet, alle Peers bauen dieselbe Aufstellung über NetworkManager.race_start.
func start_race() -> void:
	if in_race:
		return
	if NetworkManager.online:
		if not NetworkManager.start_race(event):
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
	var hc := is_hillclimb()
	var factory: GDScript = RallyFactory if hc else KartFactory
	var mine := active_vehicle()
	track = TrackController.new()
	track.name = "TrackController"
	track.laps = laps
	if hc:  # offene Schotter-Etappe, Path3D region-lokal
		track.centerline_json = hillclimb_json
		track.position = mountain_position
		track.surface_grip = gravel_grip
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
				mine.get_parent().remove_child(mine)
				mine.transform = Transform3D.IDENTITY
				r.vehicle = mine
			else:
				r.racer_name = cfg.get("name", "Peer")
				var vc := cfg.duplicate()
				if hc:
					vc["parts"] = cfg.get("rally", RallyFactory.DEFAULT_LOADOUT)
				r.vehicle = factory.call(&"build", vc)
			r.add_child(r.vehicle)
		else:
			r.racer_name = AI_NAMES[ai_i % AI_NAMES.size()]
			r.pace = rng.randf_range(0.95, 1.0)
			r.vehicle = factory.call(&"build", {"parts": _random_loadout(rng, factory), "color": AI_COLORS[ai_i % AI_COLORS.size()],
				"suit": AI_COLORS[(ai_i + 3) % AI_COLORS.size()]})
			r.add_child(r.vehicle)
			ai_i += 1
		add_child(r)
		if hc:
			GravelDust.attach(r.vehicle, r)
	camera.race_offset = Vector3(0, 3.4, 8.2) if hc else Vector3(0, 2.4, 5.2)
	if hc:  # Bestzeit-Wertung: Preisgeld erst nach der letzten Etappenzeit (vor der HUD-Ergebnisliste)
		track.race_finished.connect(func(res: Array[Dictionary]) -> void:
			for e in res:
				if e.racer == player_racer:
					hud.prize = EconomyManager.award_place(e.place))
	hud.visible = true
	hud.bind(track, player_racer)
	track.racer_finished.connect(func(r: RacerMovement, place: int, _t: float) -> void:
		if r == player_racer and not hc:
			hud.prize = EconomyManager.award_place(place))
	track.race_finished.connect(func(res: Array[Dictionary]) -> void: race_ended.emit(res))
	camera.follow = player_racer
	photo_flash.target = player_racer if hc else null
	camera.go_to(CameraDirector.Mode.RACE)
	track.start_race()
	race_started.emit(player_racer)


func end_race() -> void:
	if not in_race:
		return
	in_race = false
	photo_flash.target = null
	var mine := active_vehicle()
	mine.get_parent().remove_child(mine)
	mine.transform = Transform3D.IDENTITY
	mine.set_steer(0.0)
	(_rally_spot if is_hillclimb() else _kart_spot).add_child(mine)
	var dust := mine.get_node_or_null(^"GravelDust")
	if dust:
		dust.free()
	for r in track.racers.duplicate():
		r.queue_free()
	track.queue_free()
	track = null
	player_racer = null
	camera.follow = null
	hud.visible = false
	lobby.open(false)
	_refresh_guest_karts()
	enter_mountain_garage() if is_hillclimb() else enter_garage()


## Gekaufte Teile sofort einbauen; neue Teile kaufen, falls genug Geld.
func _on_part_chosen(p: PartResource) -> void:
	var v := active_vehicle()
	if EconomyManager.buy(p):
		v.install(p)
		NetworkManager.set_local_config(local_config())
	else:
		ui.show_hint("Zu wenig Geld: %s kostet %d $" % [p.display_name, p.price])
	ui.refresh_shop()
	ui._on_stats(v.stats)


func _random_loadout(rng: RandomNumberGenerator, factory: GDScript = KartFactory) -> Array[StringName]:
	var ids: Array[StringName] = []
	for cat in KartFactory.SLOT_CATEGORIES:
		var opts: Array[PartResource] = factory.call(&"parts_for", cat)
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
	elif camera.mode == CameraDirector.Mode.WORLD and Vector2(hit.x - workshop_position.x, hit.z - workshop_position.z).length() < 8.0:
		enter_mountain_garage()


## Region 2: Bergstrecke, Schotter-Tuner mit Rallye-Auto, Deko-Verkehr zwischen Club-Tal und Berg-Basis.
func _build_mountain_region() -> void:
	var m := mountain_scene.instantiate() as Node3D
	m.name = "MountainRegion"
	m.position = mountain_position
	add_child(m)
	WorldMaterials.apply(m, 150.0)
	_collect_spectators(m)
	photo_flash = PhotoFlash.new()
	photo_flash.name = "PhotoFlash"
	add_child(photo_flash)
	var groups: Array[Node3D] = []
	for n in m.find_children("Spectators_*", "", true, false):
		groups.append(n as Node3D)
	photo_flash.setup(groups)
	_workshop = workshop_scene.instantiate() as Node3D
	_workshop.position = workshop_position
	add_child(_workshop)
	_rally_spot = _workshop.find_child("Mount_CAR", true, false)
	rally = RallyFactory.build({"parts": RallyFactory.DEFAULT_LOADOUT, "color": player_color, "suit": player_suit, "helmet": player_helmet})
	_rally_spot.add_child(rally)
	traffic = _traffic("Traffic", "country", [transporter_scene, civil_car_scene, visitor_car_scene, police_scene, civil_car_scene,
		transporter_scene, visitor_car_scene, civil_car_scene, fire_scene, civil_car_scene, visitor_car_scene, civil_car_scene], 14.0)


## Kleinstadt + Flora + Stadtverkehr (Polizei/Feuerwehr mit Blaulicht) + Passanten.
func _build_town() -> void:
	var town := town_scene.instantiate()
	town.name = "Town"
	add_child(town)
	var flora := Flora.new()
	flora.name = "Flora"
	flora.mesh_scene = flora_scene
	flora.points_json = flora_json
	add_child(flora)
	town_traffic = [_traffic("TownTrafficA", "town_a", [police_scene, civil_car_scene, visitor_car_scene, civil_car_scene], 8.0),
		_traffic("TownTrafficB", "town_b", [fire_scene, civil_car_scene, civil_car_scene, visitor_car_scene, civil_car_scene], 8.0)]
	pedestrians = Pedestrians.new()
	pedestrians.name = "Pedestrians"
	pedestrians.mesh_scene = pedestrian_scene
	pedestrians.path_json = traffic_json
	add_child(pedestrians)


func _traffic(n: String, key: String, scenes: Array[PackedScene], v: float) -> TrafficLoop:
	var t := TrafficLoop.new()
	t.name = n
	t.path_json = traffic_json
	t.loop_key = key
	t.vehicle_scenes = scenes
	t.untinted = [police_scene, fire_scene]
	t.tints = [Color("e8541a"), Color("f2c230"), Color("1f6fd8"), Color("c23b3b"), Color("e8e8e8"), Color("2fae4f"), Color("26a6a6")]
	t.count = scenes.size()
	t.speed = v
	add_child(t)
	return t


## Zuschauergruppen (Spectators_*) einer Region fürs Hüpfen registrieren.
func _collect_spectators(region: Node) -> void:
	for n in region.find_children("Spectators_*", "", true, false):
		n.set_meta(&"y0", (n as Node3D).position.y)
		spectators.append(n as Node3D)


## Zuschauer hüpfen leicht (je Gruppe phasenversetzt), stärker während eines Bergrennens.
func _process(delta: float) -> void:
	_clock += delta
	var amp := 0.12 if in_race and is_hillclimb() else 0.04
	for i in spectators.size():
		var sp := spectators[i]
		sp.position.y = float(sp.get_meta(&"y0")) + absf(sin(_clock * 5.0 + i * 1.7)) * amp
	for i in _rotors.size():
		_rotors[i].rotate_object_local(Vector3.BACK, delta * (1.1 + 0.15 * i))


func _build_environment() -> void:
	# Golden Hour: tiefe warme Sonne, kühles Umgebungslicht -> klare dunkle Schatten, satte Farben (ACES)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-34, -128, 0)
	sun.light_color = Color(1.0, 0.80, 0.58)
	sun.light_energy = 2.1
	sun.shadow_enabled = true
	sun.shadow_opacity = 1.0
	sun.shadow_blur = 1.4
	sun.shadow_bias = 0.04
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.45
	sun.directional_shadow_max_distance = 420.0
	add_child(sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.36, 0.56, 0.82)
	sky_mat.sky_horizon_color = Color(0.98, 0.80, 0.62)
	sky_mat.ground_horizon_color = Color(0.98, 0.82, 0.66)
	sky_mat.ground_bottom_color = Color(0.93, 0.76, 0.60)
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 0.3
	e.ambient_light_color = Color(0.74, 0.78, 0.86)
	e.ambient_light_energy = 0.55
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.9
	e.tonemap_white = 6.0
	e.ssao_enabled = true
	e.ssao_radius = 2.0
	e.ssao_intensity = 3.0
	e.ssao_power = 1.6
	e.ssao_detail = 0.6
	e.ssil_enabled = true
	e.ssil_radius = 4.0
	e.ssil_intensity = 0.7
	# Glow/Bloom: Laternen, Blaulicht, Brems-/Scheinwerfer (Emission > 1) leuchten, Szene bleibt klar
	e.glow_enabled = true
	e.glow_normalized = true
	e.glow_intensity = 0.7
	e.glow_strength = 1.05
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.15
	e.glow_hdr_scale = 2.2
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	for lv in 7:
		e.set_glow_level(lv, [0.0, 1.0, 0.8, 0.9, 0.6, 0.0, 0.0][lv])
	e.adjustment_enabled = true
	e.adjustment_brightness = 1.02
	e.adjustment_contrast = 1.18
	e.adjustment_saturation = 1.08
	e.fog_enabled = true
	e.fog_light_color = Color(0.98, 0.84, 0.70)
	e.fog_density = 0.00028
	e.fog_aerial_perspective = 0.2
	e.fog_sky_affect = 0.0
	var env := WorldEnvironment.new()
	env.environment = e
	add_child(env)
