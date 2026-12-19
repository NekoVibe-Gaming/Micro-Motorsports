class_name PartResource
extends Resource
## Tuning-Teil als .tres: Stat-Modifikatoren, Preis, sichtbares Mesh, optional Sound/Lack.

enum Category { ENGINE, TIRES, EXHAUST, AERO, PAINT }

const STAT_KEYS: PackedStringArray = ["top_speed", "acceleration", "cornering_grip", "braking", "weight"]

@export var id: StringName
@export var display_name: String
@export var category: Category = Category.ENGINE
@export var manufacturer_id: StringName
## Leer = für alle Fahrzeugklassen (kart, rally, bike, truck, gt ...).
@export var vehicle_classes: PackedStringArray = []
@export_range(0, 1000000, 1) var price: int = 0

@export_group("Stats (additiv)")
@export var top_speed: float = 0.0
@export var acceleration: float = 0.0
@export var cornering_grip: float = 0.0
@export var braking: float = 0.0
@export var weight: float = 0.0

@export_group("Visuals")
@export var mesh: Mesh
## TIRES: Mesh der Hinterräder (mesh = Vorderräder); null = mesh für alle.
@export var mesh_rear: Mesh
@export var mesh_transform: Transform3D = Transform3D.IDENTITY
@export var material_override: Material
## Nur Category.PAINT: färbt die Karosserie.
@export var paint_color: Color = Color.WHITE
## Materialslot-Name (z. B. "Engine", "Rim") -> Farbe; färbt Teil-Mesh bzw. Räder (TIRES) um.
@export var tints: Dictionary[String, Color] = {}

@export_group("Audio")
## ENGINE/EXHAUST: ersetzt den Motorsound (null = unverändert).
@export var engine_sound: AudioStream
@export_range(0.5, 2.0, 0.01) var sound_pitch: float = 1.0


func fits(vehicle_class: StringName) -> bool:
	return vehicle_classes.is_empty() or vehicle_classes.has(String(vehicle_class))


func get_modifiers() -> Dictionary[StringName, float]:
	return {
		&"top_speed": top_speed,
		&"acceleration": acceleration,
		&"cornering_grip": cornering_grip,
		&"braking": braking,
		&"weight": weight,
	}
