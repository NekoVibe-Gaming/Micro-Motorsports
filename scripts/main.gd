extends Node3D
## Open World (M6/M7): Hügelland, Küste, Gebirge, Steppe, Metropole. Gesperrte Regionen unter Wolken; Gebäude erscheinen beim Freischalten.
## Spielstand: SaveSystem.apply_progress (vor Aufbau) + SaveSystem.apply (danach).
const REGION_BUILDINGS := {
	"coast": [["supplier", Vector3i(34, 0, -8), "Teile Hafen"], ["track", Vector3i(44, 0, 4), "Küstenring"], ["city", Vector3i(36, 0, 16), "Küstenstadt"]],
	"mountain": [["supplier", Vector3i(-12, 0, -30), "Teile Alm"], ["track", Vector3i(4, 0, -34), "Bergring"], ["city", Vector3i(12, 0, -46), "Bergdorf"]],
	"steppe": [["supplier", Vector3i(-40, 0, -6), "Teile Steppe"], ["track", Vector3i(-46, 0, 10), "Rallyepiste"], ["city", Vector3i(-32, 0, 20), "Oasenstadt"]],
	"metro": [["supplier", Vector3i(-14, 0, 38), "Teile Hafenviertel"], ["track", Vector3i(8, 0, 44), "Stadtkurs"], ["city", Vector3i(-4, 0, 54), "Metropole"],
		["city", Vector3i(14, 0, 56), "Neustadt"]]}
## Event-Art je Region: [Ticket-Faktor, Preisgeld-Faktor]
const TRACK_MULT := {"hills": [1.0, 1.0], "coast": [1.6, 1.2], "mountain": [1.0, 1.7], "steppe": [1.2, 2.2], "metro": [2.6, 1.8]}
const BUILDINGS := [["supplier", Vector3i(-8, 0, -4), "Teile Nord"], ["supplier", Vector3i(-7, 0, 5), "Teile Süd"],
	["workshop", Vector3i(2, 0, 0), "Werkstatt"], ["track", Vector3i(10, 0, 6), "Kartbahn"], ["city", Vector3i(0, 0, 12), "Hügelstadt"]]

var _trees: Array[MultiMesh] = []
var _spots: Array[Vector3] = []

## Bäume auf Straßen ausblenden (Straßenbau rodet). Aufruf nach Netz-Änderung.
func clear_trees() -> void:
	for mm in _trees:
		for i in _spots.size():
			var c := TrafficSim.snap(_spots[i])
			if TrafficSim.is_road(c) or TrafficSim.blocked.has(c):
				var t := mm.get_instance_transform(i)
				if t.basis.get_scale().x > 0.01: mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), t.origin))

func _ready() -> void:
	_environment()
	var g := MeshInstance3D.new()
	var p := PlaneMesh.new(); p.size = Vector2(1400, 1400); g.mesh = p
	g.material_override = Art.mat(Art.PAL.grass); g.position.y = -0.02
	add_child(g)
	SaveSystem.apply_progress()
	for d in BUILDINGS: _spawn(d[0], d[1], d[2])
	for id in Progress.regions: _spawn_region(id)
	for d in Progress.placed: _spawn(d[0], Vector3i(int(d[1]), 0, int(d[2])), d[3])
	_decorate()
	_region_decor()
	for id in Progress.REGIONS:
		if not Progress.regions.has(id): _cloud(id)
	Progress.region_unlocked.connect(_on_unlock)
	SaveSystem.apply(self)

## Alle festen Standorte (Strecken-Layouts weichen ihnen aus).
func sites() -> Array:
	var out := BUILDINGS.map(func(d): return d[1])
	for id in REGION_BUILDINGS: out += REGION_BUILDINGS[id].map(func(d): return d[1])
	return out

func _spawn(kind: String, c: Vector3i, n: String) -> Node:
	var b := preload("res://scripts/building.gd").new(); b.kind = kind; b.cell = c; b.name = n
	if kind == "circuit":
		b.kind = "track"; b.own = true; b.event = "Eigene Strecke"
	elif kind == "track":
		var reg := Progress.region_of(c)
		b.event = Progress.REGIONS[reg].event; b.ticket_mult = TRACK_MULT[reg][0]; b.prize_mult = TRACK_MULT[reg][1]
	add_child(b)
	return b

func _spawn_region(id: String) -> void:
	for d in REGION_BUILDINGS.get(id, []): _spawn(d[0], d[1], d[2])

func _on_unlock(id: String) -> void:
	_spawn_region(id)
	var c := get_node_or_null("Cloud_" + id)
	if c: c.queue_free()

## Spieler setzt Gebäude (Tier 2/3). Name fortlaufend je Art.
func place_building(kind: String, c: Vector3i) -> Node:
	if not Progress.can_place(kind, c): return null
	Economy.add(-Progress.PLACEABLE[kind][0])
	var n := "%s %d" % [preload("res://scripts/building.gd").NAMES[kind], get_tree().get_nodes_in_group(kind).size() + 1]
	Progress.placed.append([kind, c.x, c.z, n])
	return _spawn(kind, c, n)

## Wolkendecke über gesperrter Region (MultiMesh-Puffs).
func _cloud(id: String) -> void:
	var r: Array = Progress.REGIONS[id].rect
	var g := TrafficSim.GRID
	var pos: Array[Vector3] = []
	var rng := RandomNumberGenerator.new(); rng.seed = id.hash()
	for x in range(r[0], r[2] + 1, 5):
		for z in range(r[1], r[3] + 1, 5):
			pos.append(Vector3(x + rng.randf_range(0, 4), 0, z + rng.randf_range(0, 4)) * g)
	var sm := SphereMesh.new(); sm.radial_segments = 10; sm.rings = 5; sm.radius = 20; sm.height = 13
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = sm; mm.instance_count = pos.size()
	for i in pos.size():
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), pos[i] + Vector3.UP * rng.randf_range(8, 12)))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = "Cloud_" + id
	mi.material_override = Art.mat(Art.PAL.cloud); add_child(mi)

## Küste: Strand + Meer im Osten. Gebirge: Felskegel mit Schneekappen.
func _region_decor() -> void:
	var g := TrafficSim.GRID
	for id in ["steppe", "metro"]: # Bodenfarbe
		var rr: Array = Progress.REGIONS[id].rect
		var gp := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(rr[2] - rr[0] + 1, rr[3] - rr[1] + 1) * g; gp.mesh = pm
		gp.position = Vector3(rr[0] + rr[2], 0, rr[1] + rr[3]) * g / 2.0 + Vector3.UP * -0.01; gp.material_override = Art.mat(Art.PAL[id]); add_child(gp)
	var r2 := RandomNumberGenerator.new(); r2.seed = 33
	var sr: Array = Progress.REGIONS.steppe.rect
	for i in 18: # Felsen + Kakteen
		var c := Vector3i(r2.randi_range(sr[0], sr[2]), 0, r2.randi_range(sr[1], sr[3]))
		if REGION_BUILDINGS.steppe.any(func(d): return Vector3(d[1]).distance_to(Vector3(c)) < 11): continue
		if i % 2: Art.cyl(self, 0.5, 0.55, 3.4, Vector3(c) * g + Vector3.UP * 1.7, Art.PAL.leaf.darkened(0.15), 6)
		else: Art.box(self, Vector3(5, 2.2, 4), Vector3(c) * g + Vector3.UP * 0.9, Art.PAL.rock.lerp(Art.PAL.sand, 0.4), r2.randf() * PI)
	var mt: Array = Progress.REGIONS.metro.rect
	for i in 40: # Hochhäuser
		var c := Vector3i(r2.randi_range(mt[0], mt[2]), 0, r2.randi_range(mt[1] + 2, mt[3]))
		if REGION_BUILDINGS.metro.any(func(d): return Vector3(d[1]).distance_to(Vector3(c)) < 11): continue
		var h := r2.randf_range(8, 28)
		Art.box(self, Vector3(4.5, h, 4.5), Vector3(c) * g + Vector3.UP * h / 2, Art.PAL.tower if i % 3 else Art.PAL.wall)
	var cr: Array = Progress.REGIONS.coast.rect
	var sand := MeshInstance3D.new(); var sp := PlaneMesh.new(); sp.size = Vector2(5 * g, (cr[3] - cr[1] + 1) * g); sand.mesh = sp
	sand.position = Vector3((cr[2] - 2) * g, -0.01, (cr[1] + cr[3]) * g / 2.0); sand.material_override = Art.mat(Art.PAL.sand); add_child(sand)
	var sea := MeshInstance3D.new(); var wp := PlaneMesh.new(); wp.size = Vector2(300, 1400); sea.mesh = wp
	sea.position = Vector3((cr[2] + 1) * g + 150, 0.0, 0); sea.material_override = Art.mat(Art.PAL.water); add_child(sea)
	var mr: Array = Progress.REGIONS.mountain.rect
	var rng := RandomNumberGenerator.new(); rng.seed = 21
	var n := 0
	while n < 14:
		var c := Vector3i(rng.randi_range(mr[0], mr[2]), 0, rng.randi_range(mr[1], mr[3] - 6))
		if REGION_BUILDINGS.mountain.any(func(d): return Vector3(d[1]).distance_to(Vector3(c)) < 12): continue
		n += 1
		var h := rng.randf_range(16, 34)
		var m := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0; cm.bottom_radius = h * 0.7; cm.height = h; cm.radial_segments = 7; cm.rings = 1
		m.mesh = cm; m.position = Vector3(c) * g + Vector3.UP * h / 2; m.material_override = Art.mat(Art.PAL.rock); add_child(m)
		var cap := MeshInstance3D.new(); var sc := CylinderMesh.new(); sc.top_radius = 0; sc.bottom_radius = h * 0.7 * 0.3; sc.height = h * 0.3; sc.radial_segments = 7; sc.rings = 1
		cap.mesh = sc; cap.position.y = h * 0.35 + 0.05; cap.material_override = Art.mat(Art.PAL.snow); m.add_child(cap)

func _environment() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Art.PAL.sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.86, 0.87, 0.92); e.ambient_light_energy = 0.3
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_exposure = 0.95
	e.ssao_enabled = true; e.ssao_radius = 2.0; e.ssao_intensity = 1.6 # 1.0: Kontaktschatten, Tiefe
	e.glow_enabled = true; e.glow_intensity = 0.2; e.glow_bloom = 0.0; e.glow_hdr_threshold = 1.4
	e.adjustment_enabled = true; e.adjustment_saturation = 1.12; e.adjustment_contrast = 1.08
	var w := WorldEnvironment.new(); w.environment = e; add_child(w)
	var sun: DirectionalLight3D = $Sun
	sun.rotation_degrees = Vector3(-50, -35, 0); sun.light_color = Color(1.0, 0.95, 0.86); sun.light_energy = 1.35
	sun.shadow_enabled = Settings.shadows; sun.shadow_blur = 2.0; sun.directional_shadow_max_distance = 260.0
	Weather.setup(sun, e, self)

## Bäume (MultiMesh), Hügel und Teiche fern von Gebäuden. Deterministisch.
func _decorate() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var spots: Array[Vector3] = []
	while spots.size() < 260:
		var v := Vector3(rng.randf_range(-165, 165), 0, rng.randf_range(-135, 165))
		if Progress.region_of(TrafficSim.snap(v)) != "hills" or TrafficSim.blocked.has(TrafficSim.snap(v)): continue
		if BUILDINGS.all(func(d): return v.distance_to(Vector3(d[1]) * TrafficSim.GRID) > 14.0) and absf(v.x) + absf(v.z - 22) > 18.0 or v.length() > 105.0:
			spots.append(v)
	_spots = spots
	var trunk := CylinderMesh.new(); trunk.top_radius = 0.12; trunk.bottom_radius = 0.16; trunk.height = 0.6; trunk.radial_segments = 5; trunk.rings = 1
	var crown := CylinderMesh.new(); crown.top_radius = 0.0; crown.bottom_radius = 0.75; crown.height = 1.7; crown.radial_segments = 6; crown.rings = 1
	for part in [[trunk, Art.PAL.wood, 0.3], [crown, Art.PAL.leaf, 1.3]]:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = part[0]
		mm.instance_count = spots.size()
		var r2 := RandomNumberGenerator.new(); r2.seed = 11
		for i in spots.size():
			var s := r2.randf_range(1.6, 3.0)
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * s), spots[i] + Vector3.UP * part[2] * s))
			mm.set_instance_color(i, Color(1, 1, 1) if i % 3 else Color(1.15, 1.1, 0.85))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; _trees.append(mm)
		var m := Art.mat(part[1]).duplicate(); mi.material_override = m
		add_child(mi)
	for i in 9: # Hügel
		var h := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radial_segments = 12; sm.rings = 6
		var r := rng.randf_range(21, 42); sm.radius = r; sm.height = r * 0.7; h.mesh = sm
		var a := TAU * i / 9.0 + rng.randf() * 0.4
		h.position = Vector3(cos(a), 0, sin(a)) * rng.randf_range(130, 180) + Vector3(0, -r * 0.15, 22)
		if Progress.region_of(TrafficSim.snap(h.position)) != "hills": h.free(); continue
		h.material_override = Art.mat(Art.PAL.grass_dark if i % 2 else Art.PAL.grass.lerp(Art.PAL.leaf2, 0.5))
		add_child(h)
	var pond := MeshInstance3D.new(); var pm := CylinderMesh.new(); pm.top_radius = 9; pm.bottom_radius = 9; pm.height = 0.05; pm.radial_segments = 14
	pond.mesh = pm; pond.position = Vector3(-45, 0.0, 45); pond.material_override = Art.mat(Color(0.55, 0.78, 0.92)); add_child(pond)
