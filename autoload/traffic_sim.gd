extends Node
## Straßengraph: AStar3D. Kanten-Gewicht = Länge * Stau-Faktor.
var graph := AStar3D.new()
var _next_id := 0
func add_node(pos: Vector3) -> int:
	var id := _next_id; _next_id += 1
	graph.add_point(id, pos); return id
func connect_nodes(a: int, b: int) -> void:
	graph.connect_points(a, b, true)
func route(a: int, b: int) -> PackedVector3Array:
	return graph.get_point_path(a, b)
