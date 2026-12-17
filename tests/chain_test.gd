extends SceneTree
## Headless: baut Straßen, simuliert, prüft Kette bis Strecke.
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var TS = root.get_node("TrafficSim"); var GC = root.get_node("GameClock"); var EC = root.get_node("Economy"); var OM = root.get_node("OrderManager")
	TS.add_road(Vector3i(-8,0,-4), Vector3i(2,0,0))
	TS.add_road(Vector3i(-7,0,5), Vector3i(2,0,0))
	TS.add_road(Vector3i(2,0,0), Vector3i(10,0,6))
	GC.speed = 3.0
	for i in 3000:
		await process_frame
	print("RESULT money=%d rep=%d day=%d orders=%d" % [EC.money, EC.reputation, GC.day, OM.orders.size()])
	quit()
