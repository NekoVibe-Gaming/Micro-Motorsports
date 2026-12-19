class_name RacerMovement
extends Node3D
## Fährt ein Fahrzeug entlang der TrackController-Mittellinie (Spline + h_offset).
## Authority (Host für Bots, Owner-Peer für Spieler) simuliert; alle anderen interpolieren die
## synchronisierten Properties. Kompatibel mit MultiplayerSynchronizer (siehe create_synchronizer()).

signal overtake_started(target: RacerMovement, side: float)
signal overtaken(by: RacerMovement)

const SYNC_PROPS: PackedStringArray = ["track_progress", "lane_offset", "current_speed", "steer_angle", "lap"]

@export var track: TrackController
## Optional: Stats (top_speed km/h, acceleration m/s², braking m/s², cornering_grip g) + Fahrer-Neigung.
@export var vehicle: ModularVehicle
@export var racer_name: String = "Racer"
@export var is_ai: bool = true
## Erstellt beim _ready einen MultiplayerSynchronizer für SYNC_PROPS.
@export var auto_sync: bool = true

@export_group("Fahrwerte (ohne ModularVehicle)")
@export var top_speed_kmh: float = 60.0
@export var acceleration: float = 8.0
@export var braking: float = 10.0
@export var cornering_grip: float = 1.0

@export_group("KI / Überholen")
## 0..1: Zufallsstreuung der KI-Pace (0.97 = 3 % langsamer).
@export_range(0.8, 1.05, 0.005) var pace: float = 1.0
@export var lane_change_speed: float = 2.5
@export var look_ahead: float = 14.0
@export var follow_gap: float = 2.6
@export var overtake_check: float = 9.0
@export var car_width: float = 1.5
@export var slipstream_bonus: float = 0.04
@export var ideal_line_share: float = 0.55

@export_group("Spieler-Eingabe")
@export var action_left: StringName = &"ui_left"
@export var action_right: StringName = &"ui_right"
@export var action_brake: StringName = &"ui_down"

# --- synchronisiert ---
var track_progress: float = 0.0
var lane_offset: float = 0.0
var current_speed: float = 0.0
var steer_angle: float = 0.0
## -1 = Startaufstellung hinter der Linie, 0 = Runde 1 läuft, n = n Runden fertig.
var lap: int = -1

# --- lokal ---
var racing: bool = false
var finished: bool = false
var target_lane: float = 0.0
var player_lane_input: float = 0.0
var _overtaking: RacerMovement
var _prev_lane: float = 0.0
var _net_progress: float = 0.0


func _ready() -> void:
	if auto_sync:
		create_synchronizer()
	if track:
		track.register_racer(self)


func _exit_tree() -> void:
	if track:
		track.unregister_racer(self)


## MultiplayerSynchronizer als Kind; Authority wird über set_multiplayer_authority() vom NetworkManager gesetzt.
func create_synchronizer() -> MultiplayerSynchronizer:
	var sync := MultiplayerSynchronizer.new()
	sync.name = "RacerSync"
	var cfg := SceneReplicationConfig.new()
	for p in SYNC_PROPS:
		var np := NodePath(".:" + p)
		cfg.add_property(np)
		cfg.property_set_spawn(np, true)
		cfg.property_set_replication_mode(np,
			SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE if p == "lap" else SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	sync.replication_config = cfg
	sync.root_path = NodePath("..")
	sync.set_multiplayer_authority(get_multiplayer_authority())
	add_child(sync)
	return sync


func place_on_grid(s: float, h: float) -> void:
	lap = -1 if s < track.start_s else 0
	track_progress = track.wrap_progress(s)
	_net_progress = track_progress
	lane_offset = h
	target_lane = h
	current_speed = 0.0
	finished = false
	racing = false
	global_transform = track.sample_transform(track_progress, lane_offset)


func stat(key: StringName, fallback: float) -> float:
	return vehicle.get_stat(key) if vehicle else fallback


func max_speed() -> float:
	return stat(&"top_speed", top_speed_kmh) / 3.6 * pace


func _physics_process(delta: float) -> void:
	if track == null or track.length <= 0.0:
		return
	if is_multiplayer_authority():
		if racing:
			_simulate(delta)
	else:
		_interpolate(delta)
	_apply_pose(delta)


func _simulate(delta: float) -> void:
	var v_max := max_speed()
	if finished:
		v_max *= 0.45  # Auslaufrunde
	# Kurvengeschwindigkeit: v = sqrt(grip * g * r), Bremspunkt über look_ahead-Fenster
	var grip := stat(&"cornering_grip", cornering_grip) * 9.81 * 1.6 * track.surface_grip
	var brk := stat(&"braking", braking)
	var target := v_max
	var step := 2.0
	var d := 0.0
	while d <= look_ahead + current_speed * 0.6:
		var k := absf(track.curvature_at(track_progress + d))
		if k > 0.001:
			var v_corner := sqrt(grip / k) * pace
			# v² = v_corner² + 2·a·d -> max. Geschwindigkeit jetzt, um bis d abzubremsen
			target = minf(target, sqrt(v_corner * v_corner + 2.0 * brk * d))
		d += step
	if not is_ai and Input.is_action_pressed(action_brake):
		target = minf(target, current_speed * 0.5)
	# Hintermann/Windschatten/Überholen
	var ahead := track.find_ahead(self, overtake_check + current_speed * 0.4, car_width)
	if not ahead.is_empty():
		var other: RacerMovement = ahead.racer
		var gap: float = ahead.gap
		if gap < 8.0 and target >= v_max * 0.99:  # Windschatten auf Geraden
			target = v_max * (1.0 + slipstream_bonus)
		if gap < follow_gap + current_speed * 0.15:
			target = minf(target, other.current_speed)  # auffahren verhindern
		if is_ai:
			_try_overtake(other)
	if _overtaking:
		var rel := track.wrap_progress(_overtaking.track_progress - track_progress + track.length * 0.5) - track.length * 0.5
		if rel > 0.0 and rel < 8.0 and target >= v_max * 0.99:  # Windschatten trägt beim Ausscheren
			target = v_max * (1.0 + slipstream_bonus)
		if rel < -3.0:
			_overtaking.overtaken.emit(self)
			_overtaking = null
		elif rel > overtake_check * 1.5:
			_overtaking = null
	var acc := stat(&"acceleration", acceleration)
	if current_speed < target:
		current_speed = minf(target, current_speed + acc * delta)
	else:
		current_speed = maxf(target, current_speed - brk * delta)
	_update_lane(delta)
	_advance(current_speed * delta)


func _try_overtake(other: RacerMovement) -> void:
	if _overtaking == other:
		return
	if max_speed() < other.max_speed() * 1.005:  # nur echte Pace-Vorteile nutzen
		return
	var lim := track.lane_limit()
	for side: float in _sides_by_preference(other):
		var lane := clampf(other.lane_offset + side * (car_width + 0.4), -lim, lim)
		if absf(lane - other.lane_offset) < car_width * 0.9:
			continue
		if track.lane_free(self, lane, 3.0, overtake_check, car_width):
			target_lane = lane
			_overtaking = other
			overtake_started.emit(other, side)
			return


## Innenseite der nächsten Kurve zuerst (kürzerer Weg), sonst Seite mit mehr Platz.
func _sides_by_preference(other: RacerMovement) -> Array[float]:
	var k := track.curvature_at(track_progress + look_ahead)
	var first := -1.0
	if absf(k) > 0.02:
		first = -1.0 if k > 0.0 else 1.0
	elif other.lane_offset <= 0.0:
		first = 1.0
	return [first, -first]


func _update_lane(delta: float) -> void:
	var lim := track.lane_limit()
	if not is_ai:
		var input := Input.get_axis(action_left, action_right) if player_lane_input == 0.0 else player_lane_input
		target_lane = clampf(lane_offset + input * lim, -lim, lim) if input != 0.0 else lane_offset
	elif _overtaking == null:
		# Ideallinie: Kurveninnenseite, auf Geraden Mitte; nur wenn die Spur frei ist
		var k := track.curvature_at(track_progress + look_ahead * 0.6)
		var ideal := clampf(-signf(k) * clampf(absf(k) * 12.0, 0.0, 1.0) * lim * ideal_line_share, -lim, lim)
		if track.lane_free(self, ideal, 2.0, 5.0, car_width):
			target_lane = ideal
	target_lane = clampf(target_lane, -lim, lim)
	_prev_lane = lane_offset
	lane_offset = move_toward(lane_offset, target_lane, lane_change_speed * delta)
	var lat_v := (lane_offset - _prev_lane) / maxf(delta, 1e-4)
	var k_now := track.curvature_at(track_progress)
	# Lenkwinkel -1..1: Kurve (Links = negativ) + Spurwechsel
	steer_angle = clampf(-k_now * 6.0 + lat_v * 0.25, -1.0, 1.0)


func _advance(ds: float) -> void:
	var before := track_progress
	if track.point_to_point:  # offen: Startlinie -> lap 0, Ziellinie -> lap 1, am Streckenende stehen bleiben
		track_progress = minf(track_progress + ds, track.length)
		if before < track.start_s and track_progress >= track.start_s:
			lap = 0
		if before < track.finish_s and track_progress >= track.finish_s:
			lap = 1
		if track_progress >= track.length:
			current_speed = 0.0
		return
	track_progress = track.wrap_progress(track_progress + ds)
	if track_progress < before - track.length * 0.5:  # Linie überfahren
		lap += 1


## Nicht-Authority: weich dem synchronisierten Stand folgen (Wrap-sicher).
func _interpolate(delta: float) -> void:
	var diff := track.wrap_progress(track_progress - _net_progress + track.length * 0.5) - track.length * 0.5
	_net_progress = track.wrap_progress(_net_progress + current_speed * delta + diff * minf(1.0, delta * 10.0))


func _apply_pose(delta: float) -> void:
	var s := track_progress if is_multiplayer_authority() else _net_progress
	var t := track.sample_transform(s, lane_offset)
	# Fahrtrichtung inkl. Spurwechsel: kleiner Gierwinkel zur Querbewegung
	var yaw := -atan2((target_lane - lane_offset) * 0.35, maxf(current_speed, 2.0) * 0.25)
	t.basis = t.basis * Basis(Vector3.UP, clampf(yaw, -0.35, 0.35))
	global_transform = global_transform.interpolate_with(t, minf(1.0, delta * 20.0)) if racing else t
	if vehicle:
		vehicle.set_steer(steer_angle)
