class_name RoadAgent
extends Node3D
## Fahrzeug auf dem Straßenraster: Bézier je Zelle (Kantenmitte → Zentrum → Kantenmitte), Rechtsverkehr,
## Reservierung je Zelle/Richtung (Kreuzung exklusiv) → Stau-Schlangen. Neuberechnung bei Netzänderung.
signal arrived(agent: RoadAgent)
const LANE := 0.85
const FORCE_AFTER := 6.0
var path: Array[Vector2i] = []
var goal := Vector2i.ZERO
var payload := {}
var speed := 9.0
var model: Node3D
var _i := 0
var _s := 0.0
var _key := Vector3i(-1, -1, -1)
var _waited := 0.0
var _warn: Label3D
var _v := 0.0
var _stuck := false

static func spawn(parent: Node, from: Vector2i, to: Vector2i, mdl: Node3D, data := {}, spd := 9.0) -> RoadAgent:
	var p := PathManager.find_path(from, to)
	if p.is_empty(): return null
	var a := RoadAgent.new()
	a.path = p; a.goal = to; a.payload = data; a.speed = spd; a.model = mdl
	parent.add_child(a)
	return a

func _ready() -> void:
	add_child(model)
	_warn = WorldFx.label("!", 110, Color(1.0, 0.78, 0.15)); _warn.position = Vector3(0, 3.6, 0); _warn.visible = false; add_child(_warn)
	PathManager.network_changed.connect(_on_net)
	if path.size() == 1: _finish.call_deferred(); return
	_key = PathManager.key(path[0], _dir(0))
	PathManager.try_reserve(_key, self)
	_place()

func _exit_tree() -> void:
	PathManager.release(_key, self)

func _dir(i: int) -> int:
	var d := path[mini(i + 1, path.size() - 1)] - path[i] if i + 1 < path.size() else path[i] - path[i - 1]
	return GridManager.DIRS.find(d)

func _pts(i: int) -> Array:
	var c := GridManager.to_world(path[i])
	var a := c if i == 0 else (c + GridManager.to_world(path[i - 1])) * 0.5
	var b := c if i == path.size() - 1 else (c + GridManager.to_world(path[i + 1])) * 0.5
	if i == 0: a = c - (b - c)
	if i == path.size() - 1: b = c + (c - a)
	return [a, c, b]

func _bez(p: Array, t: float) -> Vector3:
	return (p[0] as Vector3).lerp(p[1], t).lerp((p[1] as Vector3).lerp(p[2], t), t)

func _cell_len(p: Array) -> float:
	return (p[0] as Vector3).distance_to(p[1]) + (p[1] as Vector3).distance_to(p[2])

func _process(dt: float) -> void:
	if _stuck or path.is_empty(): return
	dt *= GameClock.speed
	if dt == 0.0: return
	var p := _pts(_i)
	var l := _cell_len(p)
	var bend := absf(((p[1] - p[0]) as Vector3).normalized().dot(((p[2] - p[1]) as Vector3).normalized())) < 0.5
	var target := speed * (0.6 if bend else 1.0)
	var blocked := false
	if _s >= l:
		if _i >= path.size() - 1: _finish(); return
		var k := PathManager.key(path[_i + 1], _dir(_i + 1))
		if PathManager.try_reserve(k, self) or _waited > FORCE_AFTER:
			PathManager.release(_key, self); _key = k
			_i += 1; _s -= l; _waited = 0.0
		else:
			blocked = true; _s = l
	if blocked:
		_v = 0.0; _waited += dt
		PathManager.add_wait(path[_i + 1], dt)
	else:
		_v = move_toward(_v, target, 10.0 * dt)
		_s += _v * dt
	_warn.visible = _waited > 2.0
	_place()

func _place() -> void:
	var p := _pts(_i)
	var l := _cell_len(p)
	var t := clampf(_s / maxf(l, 0.01), 0.0, 1.0)
	var pos := _bez(p, t)
	var tan := (_bez(p, minf(t + 0.05, 1.0)) - _bez(p, maxf(t - 0.05, 0.0))).normalized()
	if tan.length() < 0.1: return
	var right := tan.cross(Vector3.UP)
	position = pos + right * LANE
	basis = Basis.looking_at(tan, Vector3.UP)

func _on_net() -> void:
	var ok := true
	for j in range(_i, path.size()):
		if not GridManager.is_road(path[j]): ok = false; break
	if ok and not _stuck: return
	var np := PathManager.find_path(path[_i], goal) if GridManager.is_road(path[_i]) else ([] as Array[Vector2i])
	if np.is_empty():
		_stuck = true; _warn.text = "?"; _warn.visible = true
		if not GridManager.is_road(path[_i]): _finish() # Straße unter dem Fahrzeug weg → direkt zustellen
		return
	_stuck = false; _warn.text = "!"
	var t := _s / maxf(_cell_len(_pts(_i)), 0.01)
	path = np; _i = 0; _s = t * _cell_len(_pts(0))

func jammed() -> bool:
	return _waited > 2.0 or _stuck

func _finish() -> void:
	set_process(false)
	arrived.emit(self)
	queue_free()
