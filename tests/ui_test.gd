extends SceneTree
## Headless M4: HUD-Werte, Auftrags-Feed, Werkzeugwechsel, Gebäude-Info, Wochenbericht-Popup, Straßen-Mesh.
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var GC = root.get_node("GameClock"); var hud = main.get_node("HUD"); var rb = main.get_node("RoadBuilder")
	var ok := true
	ok = ok and rb.build(Vector3i(-8,0,-4), Vector3i(2,0,0)) and rb.build(Vector3i(-7,0,5), Vector3i(2,0,0))
	ok = ok and rb.build(Vector3i(2,0,0), Vector3i(10,0,6)) and rb.build(Vector3i(0,0,12), Vector3i(10,0,6))
	ok = ok and get_nodes_in_group("road").size() == 4
	GC.speed = 10.0
	for i in 30: await process_frame
	ok = ok and hud.money.text.ends_with("€") and hud.feed.get_child_count() > 0
	hud.set_tool("info"); ok = ok and not rb.enabled
	hud.select(main.get_node("Werkstatt")); await process_frame; await process_frame
	ok = ok and hud.info_panel.visible and hud.info_label.text.begins_with("Werkstatt")
	hud.toggle_heatmap(); ok = ok and main.get_node("Heatmap").visible
	var frames := 0
	while GC.day < 8 and frames < 20000:
		await process_frame; frames += 1
	ok = ok and hud.report.visible and hud.report_label.text.contains("Woche 1")
	print("RESULT money=%s feed=%d report=%s" % [hud.money.text, hud.feed.get_child_count(), hud.report.visible])
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
