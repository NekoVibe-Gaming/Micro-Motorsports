class_name ModularVehicle
extends Node3D
## Montiert PartResources an Marker3D-Mountpoints, summiert Stats, neigt den Fahrer beim Lenken.

signal part_installed(part: PartResource)
signal part_removed(category: PartResource.Category)
signal stats_changed(stats: Dictionary[StringName, float])

@export var vehicle_class: StringName = &"kart"
@export var base_stats: Dictionary[StringName, float] = {
	&"top_speed": 60.0, &"acceleration": 8.0, &"cornering_grip": 1.0, &"braking": 10.0, &"weight": 150.0,
}
@export var mounts: Dictionary[PartResource.Category, Marker3D] = {}
## Karosserie-Meshes, die von PAINT-Teilen eingefärbt werden.
@export var paint_targets: Array[MeshInstance3D] = []
## Rad-Mounts (Kinder = Rad-Meshes). TIRES-Teile skalieren sie per mesh_transform.basis und färben per tints.
@export var tire_mounts: Array[Node3D] = []
@export var engine_audio: AudioStreamPlayer3D
@export var starting_parts: Array[PartResource] = []

@export_group("Driver")
@export var driver_node: Node3D
@export_range(0.0, 30.0, 0.5) var max_lean_deg: float = 10.0
@export_range(0.0, 20.0, 0.5) var max_head_yaw_deg: float = 6.0
@export_range(0.5, 20.0, 0.5) var lean_speed: float = 6.0
## Lenkrad (dreht um seine lokale Säulenachse +Y), trägt die Handschuhe -> sichtbare Lenkbewegung.
@export var steering_wheel: Node3D
@export_range(0.0, 180.0, 1.0) var max_wheel_deg: float = 75.0

var installed: Dictionary[PartResource.Category, PartResource] = {}
var stats: Dictionary[StringName, float] = {}

var _steer: float = 0.0
var _lean: float = 0.0
var _driver_rest: Basis = Basis.IDENTITY
var _wheel_rest: Basis = Basis.IDENTITY
var _wheel_angle: float = 0.0
var _mesh_nodes: Dictionary[PartResource.Category, MeshInstance3D] = {}
var _paint_mat: StandardMaterial3D
var _tire_rest: Dictionary[Node3D, Basis] = {}
var _wheel_mesh_rest: Dictionary[MeshInstance3D, Mesh] = {}


func _ready() -> void:
	if driver_node:
		_driver_rest = driver_node.basis
	if steering_wheel:
		_wheel_rest = steering_wheel.basis
	for m in tire_mounts:
		_tire_rest[m] = m.basis
	for part in starting_parts:
		install(part)
	_recalc()


func _process(delta: float) -> void:
	if steering_wheel:
		_wheel_angle = lerpf(_wheel_angle, _steer, 1.0 - exp(-12.0 * delta))
		steering_wheel.basis = _wheel_rest * Basis(Vector3.UP, deg_to_rad(max_wheel_deg) * _wheel_angle)
	if not driver_node:
		return
	_lean = lerpf(_lean, _steer, 1.0 - exp(-lean_speed * delta))
	# Rollen in die Kurve (Fliehkraft nach außen = Neigung zur Kurveninnenseite), Kopf blickt leicht mit.
	var roll := deg_to_rad(max_lean_deg) * _lean
	var yaw := deg_to_rad(max_head_yaw_deg) * _lean
	driver_node.basis = _driver_rest * Basis.from_euler(Vector3(0.0, yaw, roll))


## steer: -1 (links) .. 1 (rechts). Vom VehicleController/AIRacer pro Frame gesetzt.
func set_steer(steer: float) -> void:
	_steer = clampf(steer, -1.0, 1.0)


func install(part: PartResource) -> bool:
	if part == null or not part.fits(vehicle_class):
		return false
	if installed.has(part.category):
		_clear_visual(part.category)
	installed[part.category] = part
	_apply_visual(part)
	_apply_audio()
	_recalc()
	part_installed.emit(part)
	return true


func uninstall(category: PartResource.Category) -> void:
	if not installed.has(category):
		return
	installed.erase(category)
	_clear_visual(category)
	_apply_audio()
	_recalc()
	part_removed.emit(category)


func get_stat(key: StringName) -> float:
	return stats.get(key, 0.0)


func _recalc() -> void:
	stats = base_stats.duplicate()
	for part: PartResource in installed.values():
		var mods := part.get_modifiers()
		for key: StringName in mods:
			stats[key] = stats.get(key, 0.0) + mods[key]
	stats_changed.emit(stats)


func _apply_visual(part: PartResource) -> void:
	if part.category == PartResource.Category.PAINT:
		_apply_paint(part)
	if part.category == PartResource.Category.TIRES and not tire_mounts.is_empty():
		_apply_tires(part)
		return
	if part.mesh == null:
		return
	var marker: Marker3D = mounts.get(part.category)
	if marker == null:
		push_warning("ModularVehicle: kein Mountpoint für Kategorie %d" % part.category)
		return
	var mi := MeshInstance3D.new()
	mi.name = "Part_%s" % part.id
	mi.mesh = part.mesh
	mi.transform = part.mesh_transform
	mi.material_override = part.material_override
	marker.add_child(mi)
	_mesh_nodes[part.category] = mi
	_tint(mi, part.tints)


## tire_mounts-Reihenfolge FL, FR, RL, RR: Index >= 2 = Hinterachse (mesh_rear).
func _apply_tires(part: PartResource) -> void:
	for i in tire_mounts.size():
		var m := tire_mounts[i]
		if not _tire_rest.has(m):
			_tire_rest[m] = m.basis
		m.basis = _tire_rest[m] * part.mesh_transform.basis
		var swap: Mesh = part.mesh_rear if i >= 2 and part.mesh_rear else part.mesh
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			if swap:
				if not _wheel_mesh_rest.has(mi):
					_wheel_mesh_rest[mi] = mi.mesh
				mi.mesh = swap
			_tint(mi, part.tints)


## Färbt Surfaces, deren Material-Name in tints steht (Surface-Override, Original bleibt unangetastet).
func _tint(mi: MeshInstance3D, tints: Dictionary[String, Color]) -> void:
	for s in mi.mesh.get_surface_count():
		mi.set_surface_override_material(s, null)
		var m := mi.mesh.surface_get_material(s)
		if m and tints.has(m.resource_name) and m is BaseMaterial3D:
			var mm: BaseMaterial3D = m.duplicate()
			mm.albedo_color = tints[m.resource_name]
			mi.set_surface_override_material(s, mm)


func _clear_visual(category: PartResource.Category) -> void:
	if _mesh_nodes.has(category):
		_mesh_nodes[category].queue_free()
		_mesh_nodes.erase(category)
	if category == PartResource.Category.TIRES:
		for m: Node3D in _tire_rest:
			m.basis = _tire_rest[m]
			for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
				if _wheel_mesh_rest.has(mi):
					mi.mesh = _wheel_mesh_rest[mi]
				_tint(mi, {})
	if category == PartResource.Category.PAINT:
		for target in paint_targets:
			target.material_override = null


func _apply_paint(part: PartResource) -> void:
	if part.material_override:
		for target in paint_targets:
			target.material_override = part.material_override
		return
	if _paint_mat == null:
		_paint_mat = StandardMaterial3D.new()
		_paint_mat.roughness = 0.55
	_paint_mat.albedo_color = part.paint_color
	for target in paint_targets:
		target.material_override = _paint_mat


func _apply_audio() -> void:
	if engine_audio == null:
		return
	var pitch := 1.0
	var stream: AudioStream = null
	for cat: PartResource.Category in [PartResource.Category.ENGINE, PartResource.Category.EXHAUST]:
		var part: PartResource = installed.get(cat)
		if part == null:
			continue
		pitch *= part.sound_pitch
		if part.engine_sound:
			stream = part.engine_sound # Auspuff überschreibt Motor
	if stream and engine_audio.stream != stream:
		var was_playing := engine_audio.playing
		engine_audio.stream = stream
		if was_playing:
			engine_audio.play()
	engine_audio.pitch_scale = pitch
