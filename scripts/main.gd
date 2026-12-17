extends Node3D
## Startregion Hügelland (Vertical Slice M5): Gebäude, Deko, HUD; Spielstand via SaveSystem.apply.
const BUILDINGS := [["supplier", Vector3i(-8, 0, -4), "Teile Nord"], ["supplier", Vector3i(-7, 0, 5), "Teile Süd"],
	["workshop", Vector3i(2, 0, 0), "Werkstatt"], ["track", Vector3i(10, 0, 6), "Kartbahn"], ["city", Vector3i(0, 0, 12), "Hügelstadt"]]

func _ready() -> void:
	_environment()
	var g := MeshInstance3D.new()
	var p := PlaneMesh.new(); p.size = Vector2(400, 400); g.mesh = p
	g.material_override = Art.mat(Art.PAL.grass); g.position.y = -0.02
	add_child(g)
	var B := preload("res://scripts/building.gd")
	for d in BUILDINGS:
		var b := B.new(); b.kind = d[0]; b.cell = d[1]; b.name = d[2]
		add_child(b)
	_decorate()
	SaveSystem.apply(self)

func _environment() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Art.PAL.sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.85, 0.82, 0.95); e.ambient_light_energy = 0.3
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var w := WorldEnvironment.new(); w.environment = e; add_child(w)
	var sun: DirectionalLight3D = $Sun
	sun.rotation_degrees = Vector3(-50, -35, 0); sun.light_color = Color(1.0, 0.95, 0.86); sun.light_energy = 1.35
	sun.shadow_blur = 2.0; sun.directional_shadow_max_distance = 150.0

## Bäume (MultiMesh), Hügel und Teiche fern von Gebäuden. Deterministisch.
func _decorate() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var spots: Array[Vector3] = []
	while spots.size() < 260:
		var v := Vector3(rng.randf_range(-110, 110), 0, rng.randf_range(-90, 110))
		if BUILDINGS.all(func(d): return v.distance_to(Vector3(d[1]) * TrafficSim.GRID) > 9.0) and absf(v.x) + absf(v.z - 15) > 12.0 or v.length() > 70.0:
			spots.append(v)
	var trunk := CylinderMesh.new(); trunk.top_radius = 0.12; trunk.bottom_radius = 0.16; trunk.height = 0.6; trunk.radial_segments = 5; trunk.rings = 1
	var crown := CylinderMesh.new(); crown.top_radius = 0.0; crown.bottom_radius = 0.75; crown.height = 1.7; crown.radial_segments = 6; crown.rings = 1
	for part in [[trunk, Art.PAL.wood, 0.3], [crown, Art.PAL.leaf, 1.3]]:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = part[0]
		mm.instance_count = spots.size()
		var r2 := RandomNumberGenerator.new(); r2.seed = 11
		for i in spots.size():
			var s := r2.randf_range(0.8, 1.6)
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * s), spots[i] + Vector3.UP * part[2] * s))
			mm.set_instance_color(i, Color(1, 1, 1) if i % 3 else Color(1.15, 1.1, 0.85))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
		var m := Art.mat(part[1]).duplicate(); mi.material_override = m
		add_child(mi)
	for i in 9: # Hügel
		var h := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radial_segments = 12; sm.rings = 6
		var r := rng.randf_range(14, 28); sm.radius = r; sm.height = r * 0.7; h.mesh = sm
		var a := TAU * i / 9.0 + rng.randf() * 0.4
		h.position = Vector3(cos(a), 0, sin(a)) * rng.randf_range(85, 120) + Vector3(0, -r * 0.15, 15)
		h.material_override = Art.mat(Art.PAL.grass_dark if i % 2 else Art.PAL.grass.lerp(Art.PAL.leaf2, 0.5))
		add_child(h)
	var pond := MeshInstance3D.new(); var pm := CylinderMesh.new(); pm.top_radius = 6; pm.bottom_radius = 6; pm.height = 0.05; pm.radial_segments = 14
	pond.mesh = pm; pond.position = Vector3(-30, 0.0, 30); pond.material_override = Art.mat(Color(0.55, 0.78, 0.92)); add_child(pond)
