extends MultiMeshInstance3D
## Verkehrs-Overlay (H): Scheibe je Straßenknoten, grün → gelb → rot nach Fahrzeuglast.
var _t := 0.0

func _ready() -> void:
	var d := CylinderMesh.new(); d.top_radius = 1.6; d.bottom_radius = 1.6; d.height = 0.05; d.radial_segments = 12; d.rings = 1
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.no_depth_test = true
	d.material = m
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_colors = true; multimesh.mesh = d
	visible = false

static func heat(load: int) -> Color:
	var x := clampf(load / 4.0, 0.0, 1.0)
	return (Color(0.45, 0.85, 0.5) .lerp(Color(1.0, 0.85, 0.35), x * 2.0) if x < 0.5 else Color(1.0, 0.85, 0.35).lerp(Color(0.95, 0.3, 0.3), x * 2.0 - 1.0)) * Color(1, 1, 1, 0.75)

func _process(dt: float) -> void:
	_t += dt
	if not visible or _t < 0.25:
		return
	_t = 0.0
	var ids: Dictionary = TrafficSim._ids
	multimesh.instance_count = ids.size()
	var i := 0
	for c in ids:
		multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(c) * TrafficSim.GRID + Vector3.UP * 0.2))
		multimesh.set_instance_color(i, heat(TrafficSim.vload.get(ids[c], 0)))
		i += 1
