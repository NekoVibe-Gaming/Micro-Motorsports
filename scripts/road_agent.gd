class_name RoadAgent
extends Node3D
## Fahrzeug auf dem Straßenraster: Bézier je Zelle (Kantenmitte → Zentrum → Kantenmitte), Rechtsverkehr.
## Reservierung je Zelle/Richtung (Kreuzung exklusiv) → Schlangen. Weiches Bremsen vor belegten Zellen und Kurven,
## Abstand zum Vordermann (Sichtkegel), Ein-/Ausblenden an Ein-/Ausfahrt, Neuberechnung bei Netzänderung.
signal arrived(agent: RoadAgent)
const LANE := 1.0
const GAP := 4.2 ## Abstand Mittelpunkt–Mittelpunkt in der Schlange
const ACCEL := 6.0
const DECEL := 9.0
const BEND_SPEED := 4.5
const GHOST_AFTER := 150.0 ## letzte Notlösung bei Dauerblockade: halbtransparent durchfahren
const MAX_AGENTS := 140
const SWEEP_CHECK := true
var axle := 0.85 ## halber Radstand (Überhang ~0.5 m, auch bei langen Lastern)
static var _cells := {} ## Vector2i -> Array[RoadAgent] (für Abstandsprüfung)
var path: Array[Vector2i] = []
var goal := Vector2i.ZERO
var payload := {}
var speed := 9.0
var model: Node3D
var v := 0.0
var _i := 0
var _s := 0.0
var _ghost := false
var _held: Array = [] ## [Pfad-Index, Schlüssel] – reservierte Zellen (aktuelle + vorab)
var _waited := 0.0
var _warn: Label3D
var _stuck := false
var _spawned := false
var _leaving := false
var _cell := Vector2i(-999, -999)
var half_len := 1.4 ## halbe Fahrzeuglänge (aus dem Modell)
var half_w := 0.75
var sweep_block: Node ## steht im Schwenkbereich meiner Abbiegefahrt
var dbg_target := 0.0
var _cyc_t := 0.0
var _cyc_n := 0
var dbg_front: Node
var block_key := Vector3i(0, 0, -1) ## zuletzt gescheiterter Schlüssel (Diagnose/Fairness)

static func count() -> int:
	var n := 0
	for c in _cells: n += _cells[c].size()
	return n

static func spawn(parent: Node, from: Vector2i, to: Vector2i, mdl: Node3D, data := {}, spd := 9.0) -> RoadAgent:
	var p := PathManager.find_path(from, to)
	if p.is_empty(): return null
	var a := RoadAgent.new()
	a.path = p; a.goal = to; a.payload = data; a.speed = spd; a.model = mdl
	parent.add_child(a)
	return a

func _ready() -> void:
	add_child(model)
	half_len = _model_half_len()
	half_w = _model_half_w()
	axle = maxf(0.6, half_len - 0.5)
	_warn = WorldFx.label("!", 110, Color(1.0, 0.78, 0.15)); _warn.position = Vector3(0, 3.6, 0); _warn.visible = false; add_child(_warn)
	PathManager.network_changed.connect(_on_net)
	add_to_group("road_agents")
	visible = false
	if path.size() < 2: _finish.call_deferred(); return
	_place()

func _model_half_len() -> float:
	var m := 0.0
	for g in model.find_children("*", "VisualInstance3D", true, false):
		var vi := g as VisualInstance3D
		var bb: AABB = (model.transform * _rel(vi)) * vi.get_aabb()
		m = maxf(m, maxf(absf(bb.position.z), absf(bb.end.z)))
	return clampf(m, 0.8, 2.2) if m > 0.0 else 1.4

func _model_half_w() -> float:
	var m := 0.0
	for g in model.find_children("*", "VisualInstance3D", true, false):
		var vi := g as VisualInstance3D
		var bb: AABB = (model.transform * _rel(vi)) * vi.get_aabb()
		m = maxf(m, maxf(absf(bb.position.x), absf(bb.end.x)))
	return clampf(m, 0.4, 1.2) if m > 0.0 else 0.75

func _rel(n: Node3D) -> Transform3D:
	var t := Transform3D()
	while n != model and n != null:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t

func _exit_tree() -> void:
	_release_all()
	_unregister()

func _release_all() -> void:
	for h in _held: PathManager.release(h[1], self)
	_held.clear()

func _holds(j: int) -> bool:
	return _held.any(func(h): return h[0] == j)

## Zellen ab j bis einschließlich der ersten Nicht-Kreuzung: nie in eine Kreuzung fahren, die man nicht verlassen kann.
func _try_claim(j: int) -> bool:
	var ks := []
	var jk := Vector3i(0, 0, -1) # erste Kreuzung der Kette
	while j < path.size():
		var k := PathManager.key(path[j], _dir(j), _din(j))
		if k.z >= 4 and jk.z < 0: jk = k
		if not _holds(j):
			if not PathManager.is_free(k, self) or (k.z >= 4 and PathManager.priority_other(k, self)):
				block_key = k
				# Längst Wartender an einer Kreuzung bekommt Vorrang (kein Aushungern durch Quer- oder Einfädelverkehr)
				if jk.z >= 0 and v < 0.05 and _waited > 1.0 and not _ghost: PathManager.want(jk, self, _waited, PathManager.holder(k))
				return false
			ks.append([j, k])
			# Schwenkbereich beim Abbiegen frei von stehenden Autos am Kreuzungsrand?
			if SWEEP_CHECK and k.z >= 4 and _din(j) != _dir(j) and not _sweep_free(j):
				block_key = k
				return false
		if k.z < 4:
			# Ausfahrt nach Kreuzung: dort muss ich komplett Platz haben (Heck aus der Kreuzung), sonst gar nicht einfahren
			if jk.z >= 0 and _room_from(j) < GAP + half_len + 0.6:
				block_key = k
				return false
			break
		j += 1
	for e in ks:
		PathManager.try_reserve(e[1], self); _held.append(e); PathManager.unwant(e[1], self)
	block_key = Vector3i(0, 0, -1)
	return true

## Zellen hinter mir freigeben, sobald auch das Heck sie verlassen hat.
func _release_behind() -> void:
	for h in _held.duplicate():
		if h[0] < _i - 1 or (h[0] == _i - 1 and _s > half_len + 0.1): PathManager.release(h[1], self); _held.erase(h)

func _unregister() -> void:
	if _cells.has(_cell):
		_cells[_cell].erase(self)
		if _cells[_cell].is_empty(): _cells.erase(_cell)

func _register() -> void:
	var c := path[_i]
	if c == _cell: return
	_unregister(); _cell = c
	if not _cells.has(c): _cells[c] = []
	_cells[c].append(self)

func _dir(i: int) -> int:
	var d := path[i + 1] - path[i] if i + 1 < path.size() else path[i] - path[i - 1]
	return GridManager.DIRS.find(d)

func _din(i: int) -> int:
	return GridManager.DIRS.find(path[i] - path[i - 1]) if i > 0 else -1

func _pts(i: int) -> Array:
	var c := GridManager.to_world(path[i])
	var a := c if i == 0 else (c + GridManager.to_world(path[i - 1])) * 0.5
	var b := c if i == path.size() - 1 else (c + GridManager.to_world(path[i + 1])) * 0.5
	# Start/Ziel in der Zellmitte (Einfahrt), gerade Linie
	if i == 0: return [c, c.lerp(b, 0.5), b]
	if i == path.size() - 1: return [a, a.lerp(c, 0.5), c]
	return [a, c, b]

## Zellkurve: gerade oder Viertelkreis um die Zellecke (wie die gezeichnete Straße) – Spurversatz bleibt parallel.
static func curve(a: Vector3, c: Vector3, b: Vector3, t: float) -> Vector3:
	var u0 := a - c; var u1 := b - c
	if absf(u0.normalized().dot(u1.normalized())) > 0.5: return a.lerp(b, t) if u0.length() > 0.01 and u1.length() > 0.01 else (a.lerp(c, t * 2.0) if t < 0.5 else c.lerp(b, t * 2.0 - 1.0))
	var corner := a + b - c
	var w0 := a - corner; var w1 := b - corner
	var ang := t * PI * 0.5
	return corner + w0 * cos(ang) + w1 * sin(ang)

static func curve_len(a: Vector3, c: Vector3, b: Vector3) -> float:
	var u0 := a - c; var u1 := b - c
	if u0.length() > 0.01 and u1.length() > 0.01 and absf(u0.normalized().dot(u1.normalized())) < 0.5: return u0.length() * PI * 0.5
	return u0.length() + u1.length()

func _bez(p: Array, t: float) -> Vector3:
	return curve(p[0], p[1], p[2], t)

func _cell_len(p: Array) -> float:
	return curve_len(p[0], p[1], p[2])

func _is_bend(i: int) -> bool:
	if i <= 0 or i >= path.size() - 1: return false
	return (path[i + 1] - path[i]) != (path[i] - path[i - 1])

## Abstand (entlang meines Pfads) zum nächsten Fahrzeug vor mir in meiner Spur, sonst INF.
## Spur = gleiche Ausfahrt oder gleiche Einfahrt in dieser Zelle; Gegen- und Querverkehr regeln die Reservierungen.
func _front_gap() -> float:
	var best := INF
	dbg_front = null
	var base := -_s
	for j in range(_i, mini(_i + 3, path.size())):
		for o in _cells.get(path[j], []):
			if o == self or not o._spawned or o._leaving or o._i >= o.path.size(): continue
			var same: bool = o._dir(o._i) == _dir(j) or (j > 0 and o._i > 0 and o._din(o._i) == _din(j))
			if not same: continue
			var d: float = base + o._s
			if d > 0.0 and d < best: best = d; dbg_front = o
		base += _cell_len(_pts(j))
	return best

## Wer blockiert mich gerade? (Halter des gescheiterten Schlüssels, sonst Vordermann)
func blocker() -> Node:
	if v > 0.05: return null
	if block_key.z >= 0:
		var h := PathManager.holder(block_key)
		if h != null and h != self: return h
		if is_instance_valid(sweep_block): return sweep_block
	return dbg_front if is_instance_valid(dbg_front) else null

## Steckt dieses Fahrzeug in einem Warte-Zyklus (alle stehen, jeder wartet auf den nächsten)?
func _in_cycle() -> bool:
	var cur: Node = blocker()
	for n in 40:
		if cur == null or not is_instance_valid(cur) or not cur is RoadAgent: return false
		if cur == self: return true
		cur = (cur as RoadAgent).blocker()
	return false

## Fahrzeugrechteck bei Bogenlänge s relativ zu Zelle i: [Mitte 2D, Richtung 2D].
func _pose(i: int, s: float) -> Array:
	var f := _at(i, s + axle); var r := _at(i, s - axle)
	var d := f - r
	return [Vector2((f.x + r.x) * 0.5, (f.z + r.z) * 0.5), Vector2(d.x, d.z).normalized()]

## Überstreicht meine Abbiegefahrt durch Zelle j ein stehendes Auto daneben?
func _sweep_free(j: int, from := -0.5, to := INF) -> bool:
	var near := []
	for dc in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		for o in _cells.get(path[j] + dc, []):
			if o == self or not o._spawned or o._leaving or o.v >= 0.5: continue
			if o.block_key.z >= 4 and Vector2i(o.block_key.x, o.block_key.y) == path[j]: continue # wartet auf diese Kreuzung → kein Zyklus
			near.append(o)
	if near.is_empty(): return true
	var l := _cell_len(_pts(j))
	var st := from
	while st <= minf(l + 0.5, to):
		var p := _pose(j, st)
		for o in near:
			var of: Vector3 = -o.basis.z
			if PathManager.obb_hit2(p[0], p[1], Vector2(half_len, half_w), Vector2(o.position.x, o.position.z), Vector2(of.x, of.z).normalized(), Vector2(o.half_len, o.half_w)):
				sweep_block = o
				return false
		st += 0.3
	return true

## Freier Weg in meiner Spur ab Beginn von Zelle j (bis zum nächsten Fahrzeug), max. ~3 Zellen.
func _room_from(j: int) -> float:
	var best := INF
	var base := 0.0
	for q in range(j, mini(j + 3, path.size())):
		for o in _cells.get(path[q], []):
			if o == self or not o._spawned or o._leaving or o._i >= o.path.size(): continue
			var same: bool = o._dir(o._i) == _dir(q) or (q > 0 and o._i > 0 and o._din(o._i) == _din(q))
			if same: best = minf(best, base + o._s)
		base += _cell_len(_pts(q))
		if base > best: break
	return best

## Keine Fahrzeuge (gleiche Richtung/querend) im Umkreis des Einfahrpunkts → sonst erst später erscheinen.
func _spawn_clear() -> bool:
	if path.size() < 2: return true
	var p := _pts(0)
	var tan: Vector3 = ((p[2] as Vector3) - (p[0] as Vector3)).normalized()
	var at: Vector3 = (p[0] as Vector3) + tan.cross(Vector3.UP) * LANE
	var at2 := Vector2(at.x, at.z); var t2 := Vector2(tan.x, tan.z)
	for c in [path[0], path[0] + Vector2i.UP, path[0] + Vector2i.DOWN, path[0] + Vector2i.LEFT, path[0] + Vector2i.RIGHT]:
		if not (PathManager.jocc.get(c, []) as Array).is_empty(): return false # angrenzende Kreuzung/Kurve gerade befahren
		for o in _cells.get(c, []):
			if o == self or not o._spawned or o._leaving: continue
			var of: Vector3 = -o.basis.z
			# Rechteck-Test mit Sicherheitsrand; vor mir in meiner Spur zusätzlich Mindestabstand
			if PathManager.obb_hit(at2, t2, Vector2(o.position.x, o.position.z), Vector2(of.x, of.z).normalized(), Vector2(half_len + 0.6, 0.85)): return false
			if of.dot(tan) > 0.3 and o.position.distance_to(at) < GAP + 0.6: return false
	return true

func _process(dt: float) -> void:
	dt *= GameClock.speed
	if dt == 0.0 or path.is_empty(): return
	if not _spawned:
		# Erst erscheinen, wenn Startzelle frei ist (keine Stapel an der Einfahrt)
		if _spawn_clear() and _try_claim(0):
			_spawned = true; _register(); _place(); visible = true
			model.scale = Vector3.ONE * 0.2
			create_tween().tween_property(model, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	if _stuck or _leaving: return
	var p := _pts(_i)
	var l := _cell_len(p)
	var rem := l - _s
	var target := speed * (BEND_SPEED / 9.0 * 1.6 if _is_bend(_i) else 1.0)
	target = minf(target, speed)
	if _i + 1 < path.size() and _is_bend(_i + 1): target = minf(target, sqrt(BEND_SPEED * BEND_SPEED + 2.0 * DECEL * maxf(rem, 0.0)))
	# Vorausschau: alle Zellen im Bremsweg vorab belegen; gelingt das nicht, rechtzeitig vor dieser Zelle anhalten
	block_key = Vector3i(0, 0, -1); sweep_block = null
	if _i + 1 < path.size():
		var dist := rem
		for j in range(_i + 1, mini(_i + 4, path.size())):
			if dist > v * v / (2.0 * DECEL) + 4.8: break
			if not _holds(j) and not _try_claim(j):
				if not _ghost:
					# vor Kreuzungen weiter zurück (abbiegende Autos schwenken), aber nie so weit, dass mein Heck in der Kreuzung hinter mir bleibt
					var margin: float = GAP - 2.0
					if PathManager.key(path[j], 0).z >= 4:
						margin = 2.8
						if j >= 2 and PathManager.key(path[j - 2], 0).z >= 4: margin = minf(margin, _cell_len(_pts(j - 1)) - half_len - 0.6)
					var stop := maxf(dist - margin, 0.0)
					target = minf(target, sqrt(2.0 * DECEL * stop) if stop > 0.05 else 0.0)
				break
			dist += _cell_len(_pts(j))
	# Vordermann
	var fg := _front_gap() if not _ghost else INF
	if fg < INF: target = minf(target, sqrt(2.0 * DECEL * maxf(fg - GAP, 0.0)))
	dbg_target = target
	v = move_toward(v, target, (ACCEL if v < target else DECEL * 1.5) * dt)
	if v < 0.05 and target < 0.05:
		v = 0.0; _waited += dt
		if _i + 1 < path.size(): PathManager.add_wait(path[_i + 1], dt)
	else: _waited = maxf(0.0, _waited - dt * 2.0)
	var ns := _s + v * dt
	if ns >= l:
		if _i >= path.size() - 1: _finish(); return
		if _holds(_i + 1) or _try_claim(_i + 1) or _ghost:
			_i += 1; _s = ns - l; _register(); _release_behind()
			if _ghost and _holds(_i): _set_ghost(false)
		else:
			_s = maxf(_s, l - 0.001); v = 0.0 # an der Kante halten, nie zurück
	else: _s = ns
	_release_behind()
	# Notlösung nur bei echtem Ring-Stau (Warte-Zyklus) oder extrem langer Blockade – normaler Stau wird ausgestanden
	if _waited > 6.0 and not _ghost:
		_cyc_t -= dt
		if _cyc_t <= 0.0:
			_cyc_t = 1.0
			_cyc_n = _cyc_n + 1 if _in_cycle() else 0
			if _cyc_n >= 4 or _waited > GHOST_AFTER: _set_ghost(true)
	_warn.visible = _waited > 3.0 and not _ghost
	_place()

func _set_ghost(on: bool) -> void:
	_ghost = on
	for m in model.find_children("*", "GeometryInstance3D", true, false): (m as GeometryInstance3D).transparency = 0.55 if on else 0.0
	if not on: _waited = 0.0

## Spurpunkt bei Bogenlänge s relativ zu Zelle i (läuft über Zellgrenzen hinweg).
func _at(i: int, s: float) -> Vector3:
	while s < 0.0 and i > 0:
		i -= 1; s += _cell_len(_pts(i))
	while i < path.size() - 1 and s > _cell_len(_pts(i)):
		s -= _cell_len(_pts(i)); i += 1
	var p := _pts(i)
	var t := clampf(s / maxf(_cell_len(p), 0.01), 0.0, 1.0)
	var tan := (_bez(p, minf(t + 0.02, 1.0)) - _bez(p, maxf(t - 0.02, 0.0))).normalized()
	return _bez(p, t) + tan.cross(Vector3.UP) * LANE

## Vorder- und Hinterachse laufen auf der Spur → Heck schwenkt in Kurven nicht in den Gegenverkehr.
func _place() -> void:
	var f := _at(_i, _s + axle); var r := _at(_i, _s - axle)
	var d := f - r
	if d.length() < 0.2: return
	position = (f + r) * 0.5
	basis = Basis.looking_at(d.normalized(), Vector3.UP)

func _on_net() -> void:
	var ok := true
	for j in range(_i, path.size()):
		if not GridManager.is_road(path[j]): ok = false; break
	if ok and not _stuck: return
	if not GridManager.is_road(path[_i]): _finish(); return # Straße unter dem Fahrzeug abgerissen
	var np := PathManager.find_path(path[_i], goal)
	if np.is_empty():
		_stuck = true; _warn.text = "?"; _warn.visible = true
		return
	_stuck = false; _warn.text = "!"
	# Neuer Pfad beginnt in der aktuellen Zelle; Position bleibt erhalten, wenn die Austrittsrichtung gleich bleibt
	var same := np.size() > 1 and _i + 1 < path.size() and np[1] == path[_i + 1]
	var prev: Vector2i = path[_i - 1] if _i > 0 else path[_i]
	if _i > 0 and not same: np.insert(0, prev) # Einfahrtsrichtung beibehalten (Bogen statt Sprung)
	var keep_i := 1 if (_i > 0 and not same) else 0
	var t := _s / maxf(_cell_len(_pts(_i)), 0.01)
	if same and _i > 0: np.insert(0, prev); keep_i = 1
	_release_all()
	path = np; _i = keep_i
	var ck := PathManager.key(path[_i], _dir(_i), _din(_i)); PathManager.try_reserve(ck, self); _held.append([_i, ck])
	_s = t * _cell_len(_pts(_i))

func jammed() -> bool:
	return _waited > 3.0 or _stuck

func _finish() -> void:
	if _leaving: return
	_leaving = true
	_release_all()
	arrived.emit(self)
	var tw := create_tween()
	tw.tween_property(model, "scale", Vector3.ONE * 0.1, 0.25)
	tw.tween_callback(queue_free)
