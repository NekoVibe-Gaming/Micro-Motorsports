extends SceneTree
## Headless M7 Balancing: Bot spielt die Progression mit Ausbau (Regionen, Gebäude, Straßen) bis Tier 5 + Serie.
## Misst die Spielwoche je Tier-Aufstieg. Ziele (Korridor): T2 W4–7, T3 W10–18, T4 W22–36, T5 W40–65.
## Aufruf: godot --headless --fixed-fps 60 -s tests/progression_test.gd
const MAX_WEEKS := 80
const TARGET := {2: [4, 7], 3: [10, 18], 4: [22, 36], 5: [40, 65]}
var main; var PR; var EC; var EM; var rb
func _roads(list: Array) -> void:
	for r in list: rb.build(Vector3i(r[0],0,r[1]), Vector3i(r[2],0,r[3]))
func _cost(list: Array) -> int:
	var s := 0
	for r in list: s += maxi(absi(r[2] - r[0]), absi(r[3] - r[1])) * 20 # vor Freischaltung unbekannt: großzügig (Gebirge ×2)
	return s
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	await process_frame
	var GC = root.get_node("GameClock"); EC = root.get_node("Economy"); PR = root.get_node("Progress"); EM = root.get_node("EventManager")
	EM.rng.seed = 3; root.get_node("Telemetry").enabled = false
	main.get_node("HUD").close_menu(); rb = main.get_node("RoadBuilder")
	_roads([[-8,-4,2,0], [-7,5,2,0], [2,0,10,6], [0,12,10,6]])
	var COAST := [[34,-8,38,-5], [36,16,46,16], [46,16,46,4], [46,4,44,4], [38,-5,44,-5], [44,-5,44,4]]
	var T3B := [[2,0,6,-2], [6,-2,10,6], [-8,-4,-2,-6], [-2,-6,2,0]]
	var MTN := [[-12,-30,-4,-30], [-4,-30,4,-34], [12,-46,2,-46], [2,-46,2,-34], [2,-34,4,-34]]
	var FAC := [[-8,-4,-14,0], [-7,5,-14,0], [-14,0,0,12]]
	var STP := [[-40,-6,-36,0], [-36,0,-50,0], [-50,0,-50,10], [-50,10,-46,10], [-36,0,-26,0], [-26,0,-26,20], [-26,20,-32,20]]
	var CIR := [[0,12,-14,20]]
	## Schritte in Reihenfolge: [Name, Kosten-Reserve, Aktion]
	var steps := [
		["tier2", func(): return PR.tier_up()],
		["coast", func(): return EC.money >= 4000 + 3000 + _cost(COAST) and PR.unlock("coast") and main.place_building("workshop", Vector3i(38,0,-5)) != null and (func(): _roads(COAST); return true).call()],
		["tier3", func(): return PR.tier_up()],
		["tuner+depot", func(): return EC.money >= 10500 + _cost(T3B) and main.place_building("tuner", Vector3i(6,0,-2)) != null and main.place_building("depot", Vector3i(-2,0,-6)) != null and (func(): _roads(T3B); return true).call()],
		["mountain", func(): return EC.money >= 15000 + _cost(MTN) and PR.unlock("mountain") and main.place_building("workshop", Vector3i(-4,0,-30)) != null and (func(): _roads(MTN); return true).call()],
		["tier4", func(): return PR.tier_up()],
		["factory", func(): return EC.money >= 30000 + _cost(FAC) and main.place_building("factory", Vector3i(-14,0,0)) != null and (func(): _roads(FAC); return true).call()],
		["steppe", func(): return EC.money >= 43000 + _cost(STP) and PR.unlock("steppe") and main.place_building("workshop", Vector3i(-36,0,0)) != null and (func(): _roads(STP); return true).call()],
		["tier5", func(): return PR.tier_up()],
		["circuit", func():
			if EC.money < 60000 + 7000 + 20000: return false
			var ci = main.place_building("circuit", Vector3i(-14,0,20)); _roads(CIR)
			return ci != null and ci.set_layout([[-20,14],[-8,14],[-8,24],[-14,27],[-20,24]]) and EM.start_series(["Eigene Strecke 1", "Rallyepiste", "Bergring", "Kartbahn"])]]
	var at := {}
	GC.day_passed.connect(func(d):
		if steps.is_empty(): return
		if steps[0][1].call():
			at[steps[0][0]] = d / 7 + 1; print("STEP %s week=%d money=%d rep=%d" % [steps[0][0], d / 7 + 1, EC.money, EC.reputation]); steps.pop_front())
	GC.week_passed.connect(func(w):
		await process_frame
		if w % 4 == 0: print("WEEK %d money=%d rep=%d tier=%d" % [w, EC.money, EC.reputation, PR.tier]))
	GC.speed = 10.0
	var frames := 0
	while GC.day < MAX_WEEKS * 7 + 1 and not (steps.is_empty() and EM.season > 0 and EM.series.is_empty()) and frames < 2000000:
		await process_frame; frames += 1
	var ok := true
	for t in TARGET:
		var w: int = at.get("tier%d" % t, -1)
		var inside: bool = w >= TARGET[t][0] and w <= TARGET[t][1]
		print("TIER %d week=%d target=%s %s" % [t, w, TARGET[t], "ok" if inside else "OUT"])
		ok = ok and inside
	print("RESULT money=%d rep=%d tier=%d week=%d seasons=%d" % [EC.money, EC.reputation, PR.tier, GC.day / 7, EM.season])
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
