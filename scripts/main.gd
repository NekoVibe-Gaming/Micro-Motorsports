extends Node3D
## Startwelt: Stadt, 1 Werkstatt mit Basis-Kart, 1 Teile-Depot, 1 Sprint-Strecke. Verdrahtet Bauwerkzeug, Auswahl, HUD.
@onready var rig: Node3D = $CameraRig
var tool: BuildTool
var hud: Node
var world: World
var _kart_no := 0

func _ready() -> void:
	GridManager.reset(); PathManager.reset(); EconomyManager.reset(); GameClock.reset()
	var sun := DirectionalLight3D.new(); add_child(sun)
	var we := WorldEnvironment.new(); add_child(we)
	add_child(RoadView.new())
	world = World.new(); add_child(world)
	var town := Town.new(); town.rect = Rect2i(2, 2, 15, 12); add_child(town); town.place()
	var town2 := Town.new(); town2.rect = Rect2i(58, 36, 13, 12); town2.rows = [2, 7]; town2.cols = [1, 6, 11]; add_child(town2); town2.place()
	world.lake(Rect2i(19, 27, 8, 7))
	world.hill(Rect2i(42, 2, 12, 9), 3)
	world.hill(Rect2i(1, 34, 9, 6), 5)
	world.hill(Rect2i(57, 3, 13, 10), 7)
	world.lake(Rect2i(44, 32, 6, 5))
	var save := SaveSystem.pending; SaveSystem.pending = {}
	if save.is_empty():
		create_site("workshop", Rect2i(22, 7, 3, 2), Vector2i(1, 2))
		create_site("depot", Rect2i(5, 28, 3, 3), Vector2i(3, 1))
		create_site("sprint", Rect2i(34, 21, 18, 10), Vector2i(2, -1))
	else: _apply_save(save)
	world.build(sun, we)
	var half := Vector2(GridManager.SIZE) * GridManager.CELL * 0.5
	rig.bounds = Rect2(-half, half * 2.0)
	rig.position = GridManager.to_world(Vector2i(28, 16)); rig.zoom = 120.0; rig._zoom_target = 120.0
	tool = BuildTool.new(); tool.camera = rig.get_node("Camera3D"); add_child(tool)
	tool.place_site.connect(func(k, r, e): create_site(k, r, e))
	tool.clicked.connect(_on_click)
	hud = preload("res://ui/hud.gd").new(); hud.main = self; add_child(hud)

func create_site(kind: String, r: Rect2i, ent: Vector2i) -> Site:
	var s: Site
	match kind:
		"workshop":
			var w := Workshop.new(); _kart_no += 1
			w.car = PartsDB.stock_setup("Kart #%d" % _kart_no, Art.LIVERY[(_kart_no - 1) * 2 % Art.LIVERY.size()])
			s = w
		"depot": s = PartsDepot.new()
		"sprint", "drift", "rally", "gt":
			var t := RaceTrack.new()
			t.kind = {"sprint": RaceTrack.Kind.SPRINT, "drift": RaceTrack.Kind.DRIFT, "rally": RaceTrack.Kind.RALLY, "gt": RaceTrack.Kind.GT}[kind]
			t.title = {"sprint": "Sprint-Strecke", "drift": "Drift-Pass", "rally": "Rallye-Etappe", "gt": "GT-Ring"}[kind]
			t.laps = {"sprint": 3, "drift": 2, "rally": 2, "gt": 3}[kind]
			t.width = 6.4 if kind == "gt" else 5.2
			t.difficulty = get_tree().get_nodes_in_group("tracks").size() if kind == "sprint" else 1
			if t.difficulty > 0 and kind == "sprint": t.title = "Sprint-Strecke %d" % (t.difficulty + 1)
			t.race_started.connect(func(_t): Steam.unlock("FIRST_RACE"))
			t.race_finished.connect(func(_t, res):
				Audio.play("cheer")
				if res.any(func(x): return x.player and x.pos == 1): Steam.unlock("FIRST_WIN"))
			s = t
	s.rect = r; s.entrance = ent; s.set_meta("kind", kind)
	add_child(s); s.place()
	return s

func _on_click(p: Vector3, c: Vector2i) -> void:
	var best: Node3D = null; var bd := 5.0
	for v in get_tree().get_nodes_in_group("selectable_car"):
		var d := Vector2(v.global_position.x - p.x, v.global_position.z - p.z).length()
		if d < bd: bd = d; best = v
	if best: rig.follow_target(best); return
	var site = GridManager.blocked.get(c)
	if site is Workshop: hud.open_workshop(site)
	elif site is RaceTrack: hud.show_track(site)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause"): GameClock.speed = 0.0 if GameClock.speed > 0 else 1.0
	elif e.is_action_pressed("speed_1"): GameClock.speed = 1.0
	elif e.is_action_pressed("speed_2"): GameClock.speed = 2.0
	elif e.is_action_pressed("speed_3"): GameClock.speed = 3.0
	elif e.is_action_pressed("quicksave"): SaveSystem.save_game()
	elif e.is_action_pressed("quickload"): SaveSystem.load_game()
	elif e.is_action_pressed("garage"):
		var w := get_tree().get_nodes_in_group("workshops")
		if not w.is_empty(): hud.open_workshop(w[0])
	elif e.is_action_pressed("ui_cancel") and rig.follow: rig.follow_target(null)

func snapshot() -> Dictionary:
	var roads := []
	for c in GridManager.roads:
		if not GridManager.roads[c]: roads.append([c.x, c.y])
	var sites := []
	for s in get_tree().get_nodes_in_group("sites"):
		var d := {"kind": s.get_meta("kind"), "r": [s.rect.position.x, s.rect.position.y, s.rect.size.x, s.rect.size.y], "e": [s.entrance.x, s.entrance.y]}
		if s is Workshop: d.car = s.car.snapshot(); d.stock = s.stock
		if s is RaceTrack: d.record = s.record if s.record < INF else -1.0; d.holder = s.record_holder
		sites.append(d)
	return {"money": EconomyManager.money, "fame": EconomyManager.fame, "day": GameClock.day, "roads": roads, "sites": sites}

func _apply_save(d: Dictionary) -> void:
	for sd in d.sites:
		var r: Array = sd.r
		var s := create_site(sd.kind, Rect2i(r[0], r[1], r[2], r[3]), Vector2i(sd.e[0], sd.e[1]))
		if s is Workshop:
			var c := CarSetup.from_snapshot(sd.car); s.car.parts = c.parts; s.car.wear = c.wear; s.car.car_name = c.car_name; s.car.livery = c.livery
			s.car.emit_changed(); s.stock = int(sd.stock); s._update_crates()
		if s is RaceTrack and float(sd.record) > 0: s.record = float(sd.record); s.record_holder = sd.holder
	for c in d.roads: GridManager.place_road(Vector2i(c[0], c[1]))
	EconomyManager.money = int(d.money); EconomyManager.fame = int(d.fame); GameClock.day = int(d.day)
	EconomyManager.money_changed.emit(EconomyManager.money, 0); EconomyManager.fame_changed.emit(EconomyManager.fame)
