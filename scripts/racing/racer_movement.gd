class_name RacerMovement
extends Node3D
## Fährt ein Fahrzeug entlang der TrackController-Mittellinie (Spline + seitliche Position lateral_offset ±5 m).
## KI: folgt der Ideallinie, erkennt langsamere Gegner, schert flüssig in die freie Lücke aus (Feder-Dämpfer statt
## Spursprung), nutzt Windschatten (slipstream_boost) und verteidigt leicht ihre Linie.
## Authority (Host für Bots, Owner-Peer für Spieler) simuliert; alle anderen interpolieren die
## synchronisierten Properties. Kompatibel mit MultiplayerSynchronizer (siehe create_synchronizer()).

signal overtake_started(target: RacerMovement, side: float)
signal overtaken(by: RacerMovement)

## Drehpunkt des Drifts (Vorderachse, lokal).
const DRIFT_PIVOT := Vector3(0, 0, -1.1)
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
## Max. Quergeschwindigkeit (m/s) und Querbeschleunigung (m/s²) beim Ausscheren.
@export var lateral_max_speed: float = 3.2
@export var lateral_accel: float = 7.0
@export var look_ahead: float = 14.0
@export var follow_gap: float = 2.6
@export var overtake_check: float = 12.0
@export var car_width: float = 1.5
## Windschatten: bis zu +slipstream_boost Top-Speed direkt hinter einem Gegner (abnehmend bis slipstream_range).
@export var slipstream_boost: float = 0.09
@export var slipstream_range: float = 16.0
@export var slipstream_width: float = 1.3
## 0..1: wie stark die KI auf Geraden zur Seite des Angreifers zieht.
@export_range(0.0, 1.0, 0.05) var defend_strength: float = 0.35
## Fallback ohne Ideallinien-Daten: Anteil der Kurveninnenseite.
@export var ideal_line_share: float = 0.55

@export_group("Schotter / Drift")
## Max. Heck-Ausbrechen (rad) auf losem Untergrund (TrackController.surface_grip < 1); 0 = aus.
@export var drift_max: float = 0.62
## Feder-Dämpfer des Driftwinkels (unterdämpft -> Heck pendelt nach).
@export var drift_stiffness: float = 7.0
@export var drift_damping: float = 3.2
## Querlast-Anteil (v²·k / Grip), ab dem das Heck kommt.
@export_range(0.0, 1.0, 0.05) var drift_onset: float = 0.35

@export_group("Spieler-Eingabe")
@export var action_left: StringName = &"ui_left"
@export var action_right: StringName = &"ui_right"
@export var action_brake: StringName = &"ui_down"
## Handbremse: provoziert Heck-Ausbrechen (nur Schotter), kostet Tempo.
@export var action_handbrake: StringName = &"ui_select"

# --- synchronisiert ---
var track_progress: float = 0.0
var lane_offset: float = 0.0
var current_speed: float = 0.0
var steer_angle: float = 0.0
## -1 = Startaufstellung hinter der Linie, 0 = Runde 1 läuft, n = n Runden fertig.
var lap: int = -1
## Seitliche Position in m (+ = rechts); Alias für das synchronisierte lane_offset.
var lateral_offset: float:
	get:
		return lane_offset
	set(v):
		lane_offset = v

# --- lokal ---
var racing: bool = false
var finished: bool = false
var target_lane: float = 0.0
var player_lane_input: float = 0.0
var lateral_velocity: float = 0.0
## 0..1: aktuelle Windschatten-Stärke (HUD/Kamera).
var slipstream: float = 0.0
## Driftwinkel des Fahrzeugs gegen die Fahrtrichtung (rad, + = Bug nach links), lokal aus synchronisierten Werten.
var drift_angle: float = 0.0
var handbrake: bool = false
var _drift_vel: float = 0.0
var _overtaking: RacerMovement
var _gap_lane: float = 0.0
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
	lateral_velocity = 0.0
	drift_angle = 0.0
	_drift_vel = 0.0
	_overtaking = null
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
	handbrake = not is_ai and track.surface_grip < 1.0 and InputMap.has_action(action_handbrake) and Input.is_action_pressed(action_handbrake)
	var slide := drift_amount()
	if handbrake or slide > 0.0:  # Querrutschen radiert Tempo
		target = minf(target, current_speed - (3.5 if handbrake else 1.6 * slide) * delta)
	# Windschatten: direkt hinter einem Gegner -> höherer Top-Speed auf Geraden
	slipstream = _slipstream_factor()
	if slipstream > 0.0 and target >= v_max * 0.98:
		target = v_max * (1.0 + slipstream_boost * slipstream)
	# Auffahren verhindern (nur wer seitlich überlappt)
	var ahead := track.find_ahead(self, follow_gap + current_speed * 0.4 + 2.0, car_width * 0.95)
	if not ahead.is_empty() and ahead.gap < follow_gap + current_speed * 0.15:
		var other: RacerMovement = ahead.racer
		target = minf(target, other.current_speed * (0.97 if ahead.gap < follow_gap * 0.7 else 1.0))
	var acc := stat(&"acceleration", acceleration) * (1.0 + slipstream * 0.4)
	if current_speed < target:
		current_speed = minf(target, current_speed + acc * delta)
	else:
		current_speed = maxf(target, current_speed - brk * delta)
	_update_lane(delta)
	_advance(current_speed * delta)


func _slipstream_factor() -> float:
	var best := 0.0
	for o in track.racers:
		if o == self:
			continue
		var gap := track.rel_distance(self, o)
		var dh := absf(o.lane_offset - lane_offset)
		if gap > 1.2 and gap < slipstream_range and dh < slipstream_width:
			best = maxf(best, (1.0 - gap / slipstream_range) * (1.0 - 0.6 * dh / slipstream_width))
	return clampf(best * 1.25, 0.0, 1.0)


## Ideallinie bei s: Blender-Daten, sonst Kurveninnenseite.
func ideal_lane(s: float) -> float:
	var lim := track.lane_limit()
	var h := track.ideal_offset(s)
	if is_nan(h):
		var k := track.curvature_at(s)
		h = -signf(k) * clampf(absf(k) * 12.0, 0.0, 1.0) * lim * ideal_line_share
	return clampf(h, -lim, lim)


## KI-Linienwahl: Ideallinie -> Lücke neben langsamerem Gegner -> Windschatten -> Verteidigen.
func _plan_line() -> void:
	var lim := track.lane_limit()
	var ideal := ideal_lane(track_progress + 4.0 + current_speed * 0.25)
	var desired := ideal
	if _overtaking:
		var rel := track.rel_distance(self, _overtaking)
		if rel < -3.0:
			_overtaking.overtaken.emit(self)
			_overtaking = null
		elif rel > overtake_check * 1.6:
			_overtaking = null
		elif track.lane_free(self, _gap_lane, 1.5, rel + 2.0, car_width + 0.2):
			desired = _gap_lane  # Lücke halten, bis vorbei
		else:
			_overtaking = null
	if _overtaking == null:
		var ahead := track.find_ahead(self, overtake_check + current_speed * 0.5, car_width + 0.5)
		if not ahead.is_empty():
			var other: RacerMovement = ahead.racer
			var closing := current_speed - other.current_speed
			if closing > 0.25 or max_speed() > other.max_speed() * 1.005 or slipstream > 0.35:
				var gap_lane := _find_gap(other, ideal, lim)
				if not is_nan(gap_lane):
					_gap_lane = gap_lane
					_overtaking = other
					desired = gap_lane
					overtake_started.emit(other, signf(gap_lane - other.lane_offset))
				elif absf(track.curvature_at(track_progress + look_ahead)) < 0.02:
					desired = other.lane_offset  # keine Lücke: im Windschatten anstellen
		else:
			desired = _defend(ideal, lim)
	target_lane = clampf(desired, -lim, lim)


## Freie Querposition neben/vor 'other' (Innenseite der nächsten Kurve bevorzugt), NAN wenn keine.
func _find_gap(other: RacerMovement, ideal: float, lim: float) -> float:
	var k := track.curvature_at(track_progress + look_ahead)
	var inside := -signf(k) if absf(k) > 0.02 else 0.0
	var best := NAN
	var best_cost := INF
	var h := -lim
	while h <= lim + 0.01:
		if absf(h - other.lane_offset) >= car_width + 0.35 and track.lane_free(self, h, 2.5, overtake_check, car_width + 0.25):
			var cost := absf(h - lane_offset) * 0.5 + absf(h - ideal) * 0.2 - h * inside * 0.15
			if cost < best_cost:
				best_cost = cost
				best = h
		h += 0.5
	return best


## Leicht verteidigen: auf Geraden ein Stück zur Seite des nahen Angreifers ziehen.
func _defend(ideal: float, lim: float) -> float:
	if defend_strength <= 0.0 or absf(track.curvature_at(track_progress + look_ahead)) > 0.02:
		return ideal
	var behind := track.find_behind(self, 9.0)
	if behind.is_empty():
		return ideal
	var att: RacerMovement = behind.racer
	if att.current_speed < current_speed - 0.3:
		return ideal
	return clampf(lerpf(ideal, att.lane_offset, defend_strength), -lim, lim)


## Nebeneinander: Querposition so begrenzen, dass sich überlappende Fahrzeuge nicht berühren.
func _side_clamp(goal: float) -> float:
	for o in track.racers:
		if o == self:
			continue
		var rel := track.rel_distance(self, o)
		if absf(rel) > 2.6:
			continue
		var min_gap := car_width + 0.15
		if o.lane_offset >= lane_offset:  # Gegner rechts
			goal = minf(goal, o.lane_offset - min_gap) if o.lane_offset - lane_offset < min_gap + 1.0 else goal
		else:
			goal = maxf(goal, o.lane_offset + min_gap) if lane_offset - o.lane_offset < min_gap + 1.0 else goal
	return goal


func _update_lane(delta: float) -> void:
	var lim := track.lane_limit()
	if not is_ai:
		var input := Input.get_axis(action_left, action_right) if player_lane_input == 0.0 else player_lane_input
		target_lane = clampf(lane_offset + input * 2.5, -lim, lim) if input != 0.0 else lane_offset + lateral_velocity * 0.15
	else:
		_plan_line()
	target_lane = clampf(_side_clamp(target_lane), -lim, lim)
	# Feder-Dämpfer statt Spursprung: Quergeschwindigkeit weich auf- und abbauen, langsam = wenig Querbewegung
	var v_lat_max := minf(lateral_max_speed * (1.4 if not is_ai else 1.0), current_speed * 0.4)
	var want := clampf((target_lane - lane_offset) * 2.0, -v_lat_max, v_lat_max)
	lateral_velocity = move_toward(lateral_velocity, want, lateral_accel * delta)
	_prev_lane = lane_offset
	# Heck draußen: Fahrzeug schiebt zur Kurvenaußenseite (Spieler muss gegenhalten, KI korrigiert über target_lane)
	var push := -signf(drift_angle) * drift_amount() * 1.4
	lane_offset = clampf(lane_offset + (lateral_velocity + push) * delta, -lim, lim)
	if absf(lane_offset) >= lim:
		lateral_velocity = 0.0
	var k_now := track.curvature_at(track_progress)
	# Lenkwinkel -1..1: Kurve (Links = negativ) + Querbewegung
	steer_angle = clampf(-k_now * 6.0 + lateral_velocity * 0.22 + drift_angle * 1.8, -1.0, 1.0)  # Gegenlenken im Drift


## 0..1: Anteil des aktuellen Driftwinkels am Maximum.
func drift_amount() -> float:
	return clampf(absf(drift_angle) / drift_max, 0.0, 1.0) if drift_max > 0.0 else 0.0


## Heck-Ausbrechen auf Schotter: Querlast über Grip -> Ziel-Driftwinkel, Feder-Dämpfer (pendelt nach).
func _update_drift(delta: float, s: float) -> void:
	var goal := 0.0
	if drift_max > 0.0 and track.surface_grip < 1.0:
		var k := track.curvature_at(s + current_speed * 0.2)
		var limit := stat(&"cornering_grip", cornering_grip) * 9.81 * 1.6 * track.surface_grip
		var load := current_speed * current_speed * absf(k) / maxf(limit, 0.1)
		var amt := smoothstep(drift_onset, 1.0, load) * clampf((current_speed - 4.0) / 8.0, 0.0, 1.0)
		if handbrake:
			amt = minf(amt * 1.4 + 0.35 * clampf(current_speed / 15.0, 0.0, 1.0), 1.25)
		goal = signf(k) * drift_max * amt
	_drift_vel += ((goal - drift_angle) * drift_stiffness - _drift_vel * drift_damping) * delta
	drift_angle = clampf(drift_angle + _drift_vel * delta, -drift_max * 1.3, drift_max * 1.3)


## 1 auf Curbs (Fahrbahnrand in Kurven), sonst 0 – für Kamera-Rütteln.
func curb_contact() -> float:
	if absf(lane_offset) < track.half_width - 1.4:
		return 0.0
	return clampf(absf(track.curvature_at(track_progress)) * 25.0, 0.0, 1.0)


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
	var yaw := -atan2(lateral_velocity, maxf(current_speed, 2.0))
	if racing:
		_update_drift(delta, s)
	var drift_b := Basis(Vector3.UP, drift_angle)
	t.origin += t.basis * (DRIFT_PIVOT - drift_b * DRIFT_PIVOT)  # um die Vorderachse drehen: Heck schwenkt aus
	t.basis = t.basis * Basis(Vector3.UP, clampf(yaw, -0.35, 0.35)) * drift_b
	global_transform = global_transform.interpolate_with(t, minf(1.0, delta * 20.0)) if racing else t
	if vehicle:
		vehicle.set_steer(steer_angle)
