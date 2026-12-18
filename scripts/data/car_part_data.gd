class_name CarPartData
extends Resource
## Tuning-Teil: Werte + Optik. Werte addieren sich auf die Basis der Fahrzeugklasse.
enum Slot { ENGINE, TIRES, SPOILER, CHASSIS }
@export var id := ""
@export var display_name := ""
@export var slot: Slot = Slot.ENGINE
@export var max_speed := 0.0 ## m/s
@export var acceleration := 0.0 ## m/s²
@export var drift_grip := 0.0 ## Querbeschleunigung m/s²
@export var wear_rate := 0.04 ## Verschleiß je Runde (1.0 = defekt)
@export var cost := 0
@export var unlock_fame := 0
@export var tier := 0 ## 0 = Serie; steuert Optik (Größe/Farbe)
@export var model := "" ## optional Kenney-Pfad relativ zu assets/kenney, ohne .glb
@export var tint := Color(0.6, 0.6, 0.62)

static func slot_name(s: int) -> String:
	return ["Motor", "Reifen", "Spoiler", "Fahrwerk"][s]
