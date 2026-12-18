extends Node
## 0.11 Kerntests (headless): godot --headless -s tools/run.gd -- core_test
## Straßennetz (Kreuzungen, Anschluss, Abriss, Validierung), Lieferkette, Tuning, Rennsimulation, Speichern.
var fails := 0

func ok(c: bool, msg: String) -> void:
	if not c: fails += 1; print("FAIL: ", msg)
	else: print("ok: ", msg)

func _road(a: Vector3, b: Vector3, q = null) -> Array:
	var sa := Roads.resolve_spec(a); var sb := Roads.resolve_spec(b, sa.get("node", -1))
	var cs: Array = Roads.curve(sa.p, q, sb.p) if q != null else Roads.straight(sa.p, sb.p)
	var r := Roads.check(sa, sb, cs[0], cs[1])
	if not r.ok: print("  (Straße %s → %s: %s)" % [a, b, r.why])
	return Roads.build(sa, sb, cs[0], cs[1])

func _ready() -> void:
	var w := Node3D.new(); add_child(w); Traffic.root = w
	Roads.reset(); Company.reset(); Economy.money = 100000
	# --- Straßen
	ok(_road(Vector3(-100, 0, 0), Vector3(100, 0, 0)).size() == 1, "gerade Straße")
	var made := _road(Vector3(0, 0, -100), Vector3(0, 0, 100))
	ok(made.size() == 2, "Kreuzung teilt neue Straße (2 Kanten)")
	var center := Roads.find_node(Vector3.ZERO, 2.0)
	ok(center >= 0 and Roads.degree(center) == 4, "Kreuzungsknoten mit 4 Armen")
	ok(_road(Vector3(50, 0, 0), Vector3(50, 0, 60)).size() == 1 and Roads.degree(Roads.find_node(Vector3(50, 0, 0), 2.0)) == 3, "Anschluss mitten an Straße (T-Kreuzung)")
	ok(_road(Vector3(-90, 0, -50), Vector3(-20, 0, 90), Vector3(-90, 0, 90)).size() >= 2, "Kurve über Kontrollpunkt mit Kreuzungen")
	var r := Roads.check(Roads.resolve_spec(Vector3(-100, 0, 40)), Roads.resolve_spec(Vector3(-90, 0, 40.5)), Vector3(-70, 0, 120), Vector3(-120, 0, 120))
	ok(not r.ok and r.why == "Kurve zu eng", "zu enge Kurve abgelehnt (%s)" % r.why)
	var sa := Roads.resolve_spec(Vector3(100, 0, 0))
	var sb := Roads.resolve_spec(Vector3(40, 0, 8))
	var cs := Roads.straight(sa.p, sb.p)
	r = Roads.check(sa, sb, cs[0], cs[1])
	ok(not r.ok, "spitzer Winkel abgelehnt (%s)" % r.why)
	var a := Roads.find_node(Vector3(-100, 0, 0), 2.0); var b := Roads.find_node(Vector3(0, 0, 100), 2.0)
	ok(Roads.path(a, b).size() >= 2, "Weg über Kreuzung gefunden")
	var rp := Roads.route_pts(Roads.path(a, b))
	ok(rp.pts.size() > 20, "Fahrspur-Route mit Kreuzungsbogen")
	var e0: int = Roads.nodes[a].e[0]
	Roads.remove(e0)
	ok(Roads.path(a, b).is_empty(), "Abriss trennt Verbindung")
	# --- Gebäude + Lieferkette
	Roads.reset(); Company.reset(); Economy.money = 100000
	var sup := _bld("supplier", Vector3(-150, 0, 0)); var cust := _bld("customer", Vector3(150, 0, 0))
	var tun := _bld("engine", Vector3(0, 0, -150)); var ws := _bld("workshop", Vector3(0, 0, 150))
	var hub := Vector3(0, 0, 0)
	for id in [sup, cust, tun, ws]: _road(Roads.nodes[Company.bs[id].node].p, hub)
	ok(Company.connected(sup, cust) and Company.connected(tun, ws), "Gebäude über Netz verbunden")
	Company.bs[sup].raw = 20
	Company.orders.append({"id": "o1", "to": cust, "item": "raw", "qty": 3, "due": 99, "reward": 300, "state": "open", "sent": 0})
	Company.tier = 2
	Company.set_job(tun, "cam"); Company.set_target(tun, ws)
	var m0 := Economy.money
	GameClock.speed = 8.0
	for i in 1800:
		await get_tree().process_frame
		if Company.bs[ws].inv.size() > 0 and not Company.orders.any(func(o): return o.id == "o1"): break
	ok(not Company.orders.any(func(o): return o.id == "o1") and Company.rep > 0, "Rohteile an Kunden geliefert (Geld %d → %d)" % [m0, Economy.money])
	ok(Company.bs[ws].inv.size() > 0, "Tuningteil produziert und an Werkstatt geliefert")
	GameClock.speed = 1.0
	# --- Garage
	var cid := Company.buy_car(ws, "kart")
	ok(cid != "", "Kart gekauft")
	var r0: float = Company.car_stats(Company.cars[cid]).rating
	var pid: String = Company.bs[ws].inv[0].id
	ok(Company.install(cid, pid) and Company.car_stats(Company.cars[cid]).rating > r0, "Teil eingebaut erhöht Leistungsindex")
	Company.uninstall(cid, "engine")
	ok(is_equal_approx(Company.car_stats(Company.cars[cid]).rating, r0) and Company.bs[ws].inv.size() >= 1, "Ausbau zurück ins Lager")
	# --- Rennsimulation: bessere Werte → bessere Plätze im Schnitt
	var sum_hi := 0; var sum_lo := 0
	for i in 40:
		var ev := {"id": "t%d" % i, "cls": "kart", "lvl": 50.0, "laps": 10, "field": 10}
		for pair in [[80.0, 80.0], [35.0, 35.0]]:
			var me := {"name": "X", "team": "Dein Team", "car": pair[0], "pace": pair[1], "cons": 70.0, "wet": 50.0, "rel": 90.0, "me": true, "c": Color.RED}
			var res := Company.simulate(ev, me)
			var pos := 0
			for j in res.size(): if res[j].me: pos = j + 1
			if pair[0] > 50: sum_hi += pos
			else: sum_lo += pos
	ok(sum_hi < sum_lo, "Rennsim: starkes Paket im Schnitt vorne (%.1f vs %.1f)" % [sum_hi / 40.0, sum_lo / 40.0])
	# --- Streckenlayouts: keine Überlappung (Fahrbahn + Kies + Abstand)
	for cls in ["kart", "gt"]:
		var B := preload("res://scripts/building.gd")
		var sz := Vector2(120, 84) if cls == "kart" else Vector2(150, 100)
		var tw: float = B.TRACK_W[cls]; var gr := 2.5 if cls == "kart" else 4.0
		var L := B.layout(cls, sz.x / 2 - tw / 2 - 8, sz.y / 2 - tw / 2 - 8)
		var cum := [0.0]
		for i in range(1, L.size()): cum.append(cum[i - 1] + L[i - 1].distance_to(L[i]))
		var total: float = cum[cum.size() - 1]
		var need := tw + 2 * gr + 2.0
		var worst := 1e9
		for i in L.size():
			for j in range(i + 1, L.size()):
				var arc: float = minf(cum[j] - cum[i], total - (cum[j] - cum[i]))
				if arc > need * 2.5: worst = minf(worst, L[i].distance_to(L[j]))
		var inside := L.size() > 0
		for p in L: if absf(p.x) + tw / 2 + gr > sz.x / 2 or absf(p.z) + tw / 2 + gr > sz.y / 2: inside = false
		ok(worst >= need and inside, "Layout %s überlappt nicht (min. Abstand %.1f m, nötig %.1f m)" % [cls, worst, need])
	# --- Speichern (JSON-Rundlauf)
	var snap: Dictionary = JSON.parse_string(JSON.stringify({"roads": Roads.snapshot(), "company": Company.snapshot()}))
	var ne := Roads.edges.size(); var nc := Company.cars.size()
	Roads.restore(snap.roads); Company.restore(snap.company)
	ok(Roads.edges.size() == ne and Company.cars.size() == nc and Company.connected(sup, cust), "Speichern/Laden Rundlauf")
	print("FERTIG: %d Fehler" % fails)
	get_tree().quit(1 if fails > 0 else 0)

func _bld(kind: String, p: Vector3) -> String:
	var b := preload("res://scripts/building.gd").new()
	b.id = Company.uid("b"); b.kind = kind; b.bname = kind; b.position = p; b.rot = atan2(-p.x, -p.z)
	Traffic.root.add_child(b)
	return b.id
