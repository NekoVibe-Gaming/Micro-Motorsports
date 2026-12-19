class_name CameraDirector
extends Camera3D
## Sanfte Kamera-Fahrten zwischen Welt-Übersicht, Werkstatt und Renn-Kamera (Verfolger).
## Ziel wird jeden Frame neu berechnet -> Übergänge auch auf bewegte Ziele (Kart im Rennen) weich.

signal arrived(mode: Mode)

enum Mode { WORLD, GARAGE, RACE }

@export var world_eye: Vector3 = Vector3(4, 62, 78)
@export var world_target: Vector3 = Vector3(4, 0, 15)
@export var world_fov: float = 38.0
@export var garage_fov: float = 42.0
@export var race_fov: float = 58.0
@export var race_offset: Vector3 = Vector3(0, 2.4, 5.2)
@export var blend_time: float = 1.6

var mode: Mode = Mode.WORLD
## Werkstatt: Blickpunkt (Kart) und Augenposition.
var garage_target: Vector3
var garage_eye: Vector3
## Renn-Kamera folgt diesem Node (Spieler-Kart).
var follow: Node3D

var _from: Transform3D
var _from_fov: float
var _t: float = 1.0
var _race_smooth: Transform3D


func go_to(m: Mode, instant: bool = false) -> void:
	mode = m
	_from = global_transform
	_from_fov = fov
	_t = 1.0 if instant else 0.0
	if m == Mode.RACE and follow:
		_race_smooth = _race_xform()
	if instant:
		_apply(1.0)
		arrived.emit(m)


func _process(delta: float) -> void:
	if mode == Mode.RACE and follow:
		_race_smooth = _race_smooth.interpolate_with(_race_xform(), 1.0 - exp(-5.0 * delta))
	if _t < 1.0:
		_t = minf(1.0, _t + delta / blend_time)
		_apply(_t)
		if _t >= 1.0:
			arrived.emit(mode)
	else:
		_apply(1.0)


func _apply(t: float) -> void:
	var k := ease(t, -2.2)  # ease-in-out
	global_transform = _from.interpolate_with(_target_xform(), k)
	fov = lerpf(_from_fov, _target_fov(), k)


func _target_xform() -> Transform3D:
	match mode:
		Mode.GARAGE:
			return Transform3D.IDENTITY.translated(garage_eye).looking_at(garage_target)
		Mode.RACE:
			if follow:
				return _race_smooth
	return Transform3D.IDENTITY.translated(world_eye).looking_at(world_target)


func _target_fov() -> float:
	return [world_fov, garage_fov, race_fov][mode]


func _race_xform() -> Transform3D:
	var g := follow.global_transform
	var eye := g * race_offset
	return Transform3D.IDENTITY.translated(eye).looking_at(g * Vector3(0, 0.6, -6.0))
