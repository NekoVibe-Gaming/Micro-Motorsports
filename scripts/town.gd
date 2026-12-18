class_name Town
extends Node3D
## Stadt: festes Straßenraster + Häuser. Schickt vor Rennen Zuschauer zu verbundenen Strecken (Ticket-Einnahmen, Verkehr)
## und erzeugt etwas Stadtverkehr.
@export var rect := Rect2i(2, 2, 15, 12)
@export var rows: Array[int] = [3, 8] ## relativ
@export var cols: Array[int] = [2, 7, 12]
var road_cells: Array[Vector2i] = []
var _sent := {} ## Track-Instanz-ID -> Renn-Nr.
var _t := 0.0
var _amb := 0
var _queue: Array = []

func place() -> void:
	add_to_group("towns")
	for y in rows:
		for x in range(cols[0], cols[-1] + 1): _road(Vector2i(x, y))
	for x in cols:
		for y in range(0, rect.size.y): _road(Vector2i(x, y))
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	for x in rect.size.x:
		for y in rect.size.y:
			var c := rect.position + Vector2i(x, y)
			if GridManager.roads.has(c) or GridManager.blocked.has(c): continue
			var face := -1
			for i in 4:
				if GridManager.is_road(c + GridManager.DIRS[i]): face = i; break
			if face < 0:
				if rng.randf() < 0.5: _tree(c, rng)
				continue
			GridManager.blocked[c] = self
			var d: Vector2i = GridManager.DIRS[face]
			var h := Art.kmodel("city-kit-suburban/building-type-" + "abcdefghijklmnopqrstu"[rng.randi() % 21], 3.7, atan2(d.x, d.y))
			h.position = GridManager.to_world(c) - Vector3(d.x, 0, d.y) * 0.15
			add_child(h)

func _road(r: Vector2i) -> void:
	var c := rect.position + r
	if GridManager.place_road(c, true): road_cells.append(c)

func _tree(c: Vector2i, rng: RandomNumberGenerator) -> void:
	var t := Art.kmodel("nature-kit/" + ["tree_default", "tree_oak", "tree_detailed"][rng.randi() % 3], 2.6 + rng.randf())
	t.position = GridManager.to_world(c) + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
	add_child(t)
	GridManager.add_deco(c, t)

func _process(dt: float) -> void:
	dt *= GameClock.speed
	if dt == 0.0: return
	_t += dt
	if not _queue.is_empty() and _t > 0.7:
		_t = 0.0
		var q: Dictionary = _queue.pop_front()
		_send_fan(q.track, q.from)
	if _queue.is_empty() and _t > 3.0:
		_t = 0.0
		_ambient()
	for tr in get_tree().get_nodes_in_group("tracks"):
		var tts: float = tr.time_to_start()
		if tts > 14.0 and tts < 40.0 and _sent.get(tr.get_instance_id(), -1) != tr.race_no:
			_sent[tr.get_instance_id()] = tr.race_no
			var origin := _exit_toward(tr.entrance_cell())
			if origin == Vector2i(-1, -1): continue
			if RoadAgent.count() > RoadAgent.MAX_AGENTS: continue
			for i in tr.fan_demand(): _queue.append({"track": tr, "from": road_cells[randi() % road_cells.size()]})

func _exit_toward(c: Vector2i) -> Vector2i:
	for r in road_cells:
		if PathManager.connected(r, c): return r
	return Vector2i(-1, -1)

func _send_fan(tr: Node3D, from: Vector2i) -> void:
	if not is_instance_valid(tr): return
	var a := RoadAgent.spawn(get_parent(), from, tr.entrance_cell(), Art.vehicle_model("car", randi()), {"home": from}, 10.0)
	if a: a.arrived.connect(func(ag): tr.fan_arrived(ag.payload.home))

func _ambient() -> void:
	if _amb >= 4 or road_cells.size() < 2 or RoadAgent.count() > RoadAgent.MAX_AGENTS * 0.6: return
	var a := RoadAgent.spawn(get_parent(), road_cells.pick_random(), road_cells.pick_random(), Art.vehicle_model("car", randi()), {}, 8.0)
	if a:
		_amb += 1; a.arrived.connect(func(_a): _amb -= 1)
