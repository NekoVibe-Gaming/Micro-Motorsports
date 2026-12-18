class_name Site
extends Node3D
## Basis für Gebäude auf dem Raster: Fläche (rect) + feste Einfahrtszelle (Straße).
signal status_changed
@export var rect := Rect2i(0, 0, 2, 2)
@export var entrance := Vector2i(0, 2) ## relativ zu rect.position
var icon: Label3D

func place() -> void:
	GridManager.occupy(rect, self)
	GridManager.place_road(entrance_cell(), true)
	position = center()
	add_to_group("sites")
	_build()
	icon = WorldFx.label("", 72); icon.position = Vector3(0, 9, 0); add_child(icon)
	GridManager.add_site(self)

func entrance_cell() -> Vector2i:
	return rect.position + entrance

func center() -> Vector3:
	var a := GridManager.to_world(rect.position); var b := GridManager.to_world(rect.end - Vector2i.ONE)
	return (a + b) * 0.5

## Blickrichtung zur Einfahrt (für Modelle).
func facing() -> float:
	var d := GridManager.to_world(entrance_cell()) - center()
	return atan2(d.x, d.z)

func _build() -> void:
	pass

func set_icon(t: String, col := Color.WHITE) -> void:
	icon.text = t; icon.modulate = col

func site_name() -> String:
	return "Gebäude"
