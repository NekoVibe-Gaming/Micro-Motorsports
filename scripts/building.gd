extends Node3D
## Gebäude: Modell je Art (Kit-Mesh), Einfahrt als Straßenknoten vor der Front (+Z lokal),
## Garagenplätze mit sichtbaren Rennwagen, Strecken mit Layout + sichtbaren Rennen, Status-Schild.
var id := ""
var kind := ""
var bname := ""
var rot := 0.0
var size := Vector2(20, 16)
var node := -1
var cls := "kart" # Strecken
var lvl := 45.0
var car_spots: Array = [] # [{pos: Vector3 (global), car: id}]
var _cars := Node3D.new()
var _label := Label3D.new()
var _race_cars: Array = []
var _race_t := -1.0
var _race_d := 30.0
var _loop := PackedVector3Array()
var _loop_cum := PackedFloat32Array()
var _ambient: Array = []
const TRACK_W := {"kart": 8.0, "formula": 11.0, "gt": 12.0, "proto": 12.0}

func _ready() -> void:
	add_to_group("buildings")
	position.y = 0
	rotation.y = rot
	var def: Dictionary = Company.DEFS[kind]
	if def.has("track") or kind == "track":
		if def.has("track"): cls = def.track
		size = Vector2(150, 100) if cls in ["gt", "proto", "formula"] else Vector2(120, 84)
	else:
		size = def.size
	var front := global_transform * Vector3(0, 0, size.y / 2 + 9.0)
	if node < 0 or not Roads.nodes.has(node):
		node = Roads.add_node(front, id)
	Roads.blockers.append({"c": Vector2(position.x, position.z), "h": size / 2 + Vector2(1, 1), "r": -rot, "id": id})
	Company.register(id, kind, bname, position, rot, node)
	Company.nodes_of[id] = self
	var b: Dictionary = Company.bs[id]
	if kind in ["track", "kart_own", "circuit"]:
		b.cls = cls; b.lvl = lvl
		if kind == "track": Company.ensure_events(id)
	_build_model()
	add_child(_cars)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _label.font_size = 44; _label.outline_size = 12; _label.pixel_size = 0.0006; _label.fixed_size = true
	_label.modulate = Color.WHITE; _label.outline_modulate = Color(0.1, 0.12, 0.18, 0.85); _label.no_depth_test = true
	_label.position = Vector3(0, 16 if size.x < 60 else 22, 0); _label.render_priority = 5
	add_child(_label)
	Company.changed.connect(_refresh)
	Company.race_done.connect(_on_race)
	_refresh()

static func entrance_pos(pos: Vector3, rot_y: float, sz: Vector2) -> Vector3:
	return pos + Basis(Vector3.UP, rot_y) * Vector3(0, 0, sz.y / 2 + 9.0)

func _refresh() -> void:
	if not Company.bs.has(id): return
	var b: Dictionary = Company.bs[id]
	var t := bname
	var linked := Roads.degree(node) > 0
	match kind:
		"supplier": t += "\nRohteile %d/24" % b.raw
		"engine", "chassis", "tires", "aero":
			t += "\n" + (Company.PARTS[b.job].name if b.job != "" else "Kein Auftrag")
		"customer":
			var os := Company.orders_for(id)
			if os.size() > 0:
				var o: Dictionary = os[0]
				t = "%s\n%d× %s – Tag %d" % [bname, o.qty, Company.item_name(o.item), o.due]
				_label.modulate = Color(1, 0.85, 0.4) if o.due - GameClock.day <= 1 else Color.WHITE
			else: _label.modulate = Color.WHITE
		"track":
			var evs := Company.track_events(id)
			if evs.size() > 0: t += "\n%s · Tag %d" % [Company.CLASSES[cls].name, evs[0].day]
	if not linked and kind != "customer": t += "\n⚠ Nicht angeschlossen"
	_label.text = t
	if kind in ["workshop", "factory"]: _show_cars()

# --- Garagen ----------------------------------------------------------------
func _bay_pos(i: int) -> Vector3:
	var n: int = Company.DEFS[kind].bays
	var w := size.x / n
	return Vector3(-size.x / 2 + w * (i + 0.5), 0.26, size.y / 2 - 5.0)

func _show_cars() -> void:
	for c in _cars.get_children(): c.queue_free()
	car_spots.clear()
	var ids := Company.cars_at(id)
	for i in ids.size():
		var c: Dictionary = Company.cars[ids[i]]
		var p := _bay_pos(i)
		var m := Art.race_model(c.cls, Art.livery_index(c.c1)); m.position = p; m.rotation.y = PI
		_cars.add_child(m)
		car_spots.append({"pos": global_transform * p, "car": c.id})

# --- Modelle ----------------------------------------------------------------
func _build_model() -> void:
	var k := Kit.new()
	var hx := size.x / 2; var hz := size.y / 2
	var acc: Color = Art.PAL.get(kind, Art.PAL.workshop)
	var conc: Color = Art.PAL.concrete
	if not kind in ["track", "kart_own", "circuit"]:
		k.box(Vector3(0, 0.08, 0), Vector3(size.x + 4, 0.16, size.y + 4), conc.darkened(0.05)) # Grundstück
		k.box(Vector3(0, 0.1, hz + 4.5), Vector3(8, 0.2, 9.5), conc) # Zufahrt
	match kind:
		"hq": _hq(k, hx, hz, acc)
		"supplier": _supplier(k, hx, hz, acc)
		"workshop", "factory": _garage(k, hx, hz, acc)
		"engine", "chassis", "tires", "aero": _tuner(k, hx, hz, acc)
		"academy": _academy(k, hx, hz, acc)
		"customer": _customer(k, hx, hz)
		"track", "kart_own", "circuit": _track(k)
	Art.mesh_node(self, k.commit())

func _windows(k: Kit, x0: float, x1: float, y: float, z: float, h: float, step: float, face := 1.0) -> void:
	var x := x0
	while x < x1 - step * 0.5:
		k.box(Vector3(x + step / 2, y, z + face * 0.05), Vector3(step * 0.7, h, 0.12), Art.PAL.glass)
		x += step

func _hq(k: Kit, hx: float, hz: float, acc: Color) -> void:
	_pylon(k, Vector3(hx - 2, 0, hz - 1), acc)
	var w := Art.PAL.wall
	k.bbox(Vector3(-2, 5.5, -2), Vector3(hx * 1.4, 11, hz * 1.2), w, 0.4)
	for f in 3:
		k.box(Vector3(-2, 2.3 + f * 3.4, -2 + hz * 0.6 + 0.02), Vector3(hx * 1.3, 1.8, 0.1), Art.PAL.glass)
		k.box(Vector3(-2, 2.3 + f * 3.4, -2 - hz * 0.6 - 0.02), Vector3(hx * 1.3, 1.8, 0.1), Art.PAL.glass)
	k.box(Vector3(-2, 11.3, -2), Vector3(hx * 1.45, 0.6, hz * 1.25), acc)
	k.box(Vector3(-2, 12.8, -2 + hz * 0.4), Vector3(8, 2.4, 0.4), Color(0.95, 0.3, 0.2))
	k.box(Vector3(-2, 1.6, -2 + hz * 0.6 + 1.2), Vector3(5, 0.3, 2.6), acc) # Vordach
	for i in 3:
		var x := hx - 2.0 - i * 1.6
		k.cyl(Vector3(x, 0, hz - 1), 0.08, 9, Art.PAL.rim)
		k.box(Vector3(x + 0.7, 8.2, hz - 1), Vector3(1.4, 0.9, 0.05), Art.LIVERY[i])
	for i in 4: # Parkplatz
		k.box(Vector3(hx - 3.5, 0.18, -hz + 2 + i * 3.2), Vector3(4.5, 0.02, 0.15), Art.PAL.line)

## Kenney-Gebäude als Hauptkörper (Industrie-Kit), skaliert auf die Grundfläche.
func _kenney(path: String, w: float, pos: Vector3, yaw := 0.0) -> void:
	var m := Art.kmodel(path, w, yaw); m.position = pos; add_child(m)

## Pylon-Schild in Firmenfarbe vor dem Gebäude.
func _pylon(k: Kit, pos: Vector3, acc: Color) -> void:
	k.box(pos + Vector3(0, 3.0, 0), Vector3(0.5, 6.0, 0.5), Color(0.3, 0.32, 0.36))
	k.bbox(pos + Vector3(0, 6.6, 0), Vector3(3.6, 2.4, 0.5), acc, 0.15)
	k.box(pos + Vector3(0, 6.6, 0.27), Vector3(3.0, 1.6, 0.04), Color(0.98, 0.98, 0.96))

func _supplier(k: Kit, hx: float, hz: float, acc: Color) -> void:
	_kenney("city-kit-industrial/building-a", size.x * 0.75, Vector3(-hx * 0.2, 0.15, -2))
	_pylon(k, Vector3(hx - 3, 0, hz - 2), acc)
	for i in 5: # Paletten + Kisten
		var p := Vector3(hx - 3.5, 0, -hz + 2.5 + i * 2.6)
		k.box(p + Vector3(0, 0.25, 0), Vector3(2.0, 0.2, 2.0), Art.PAL.wood)
		for j in (i % 3) + 1: k.box(p + Vector3(0, 0.75 + j * 1.0, 0), Vector3(1.7, 0.95, 1.7), acc.lerp(Art.PAL.wood, 0.5 if j % 2 else 0.0))
	var sc := Art.kmodel("city-kit-industrial/shipping-container-a", 6.0, PI / 2); sc.position = Vector3(-hx + 2, 0.15, hz - 3); add_child(sc)

func _garage(k: Kit, hx: float, hz: float, acc: Color) -> void:
	var n: int = Company.DEFS[kind].bays
	var w := size.x / n
	var h := 7.0 if kind == "workshop" else 9.0
	var wall := Color(0.93, 0.93, 0.92)
	var zf := hz - 10.0 # Hallenfront; davor Vorplatz mit Stellplätzen
	var d := zf + hz
	k.box(Vector3(0, h / 2, -hz + d / 2), Vector3(size.x, h, d), wall)
	k.box(Vector3(0, h + 0.2, -hz + d / 2), Vector3(size.x + 0.6, 0.4, d + 0.6), Color(0.58, 0.6, 0.64))
	for i in n:
		var x := -hx + w * (i + 0.5)
		k.box(Vector3(x, 2.6, zf + 0.02), Vector3(w - 1.6, 5.0, 0.06), Color(0.16, 0.17, 0.2)) # offenes Tor (dunkles Inneres)
		k.box(Vector3(x, 5.25, zf + 0.15), Vector3(w - 1.4, 0.3, 0.3), Color(0.72, 0.74, 0.77)) # Torrolle
		k.box(Vector3(x, 0.22, zf + 4.5), Vector3(w - 1.2, 0.04, 8.6), Color(0.52, 0.54, 0.57)) # Stellplatz
		for sx in [-1.0, 1.0]: k.box(Vector3(x + sx * (w / 2 - 0.6), 0.25, zf + 4.5), Vector3(0.15, 0.02, 8.6), Color(0.98, 0.8, 0.2))
		k.box(Vector3(x + w * 0.38, 0.9, zf + 1.2), Vector3(0.7, 1.4, 0.5), Color(0.85, 0.15, 0.15)) # Werkzeugwagen
	k.box(Vector3(0, h - 0.8, zf + 0.3), Vector3(size.x + 0.2, 1.4, 0.6), acc) # Firmenband
	if kind == "factory":
		for i in 4: k.roof(Vector3(-hx + 4.5 + i * 9.5, h + 0.4, -hz + d / 2), Vector3(8, 2.2, d * 0.6), Color(0.6, 0.62, 0.66), 0.0, 0.1)
		k.cyl(Vector3(hx - 4, h, -hz + 4), 1.0, 8, Color(0.7, 0.4, 0.35), 10)
	var sw := minf(size.x * 0.6, 16)
	k.box(Vector3(0, h + 1.8, zf - 1.0), Vector3(sw, 2.6, 0.4), Color(0.12, 0.14, 0.2)) # Schild
	k.box(Vector3(0, h + 1.8, zf - 0.78), Vector3(sw - 0.6, 1.8, 0.06), acc)
	for i in 3: # Reifenstapel
		for j in 4: k.cyl(Vector3(-hx - 1.0, 0.2 + j * 0.42, zf + 1.5 + i * 1.3), 0.55, 0.38, Art.PAL.tire, 10, -1)

const TUNER_MODEL := {"engine": "building-m", "chassis": "building-c", "tires": "building-e", "aero": "building-g"}
func _tuner(k: Kit, hx: float, hz: float, acc: Color) -> void:
	_kenney("city-kit-industrial/" + TUNER_MODEL[kind], size.x * 0.8, Vector3(0, 0.15, -2))
	_pylon(k, Vector3(hx - 2.5, 0, hz - 1.5), acc)
	match kind:
		"tires":
			for i in 3:
				for j in 5: k.cyl(Vector3(-hx + 1.5, 0.2 + j * 0.45, hz - 2 - i * 1.5), 0.6, 0.42, Art.PAL.tire, 10, -1)
		"engine":
			var t := Art.kmodel("city-kit-industrial/detail-tank", 4.0); t.position = Vector3(-hx + 2.5, 0.15, hz - 3); add_child(t)
		"aero":
			k.cyl(Vector3(-hx + 3, 0.15, hz - 3), 2.0, 4.5, Color(0.8, 0.82, 0.85), 14)
		"chassis":
			for i in 4: k.cyl(Vector3(-hx + 2, 0.2 + i * 0.5, hz - 3), 0.9, 0.25, Color(0.95, 0.75, 0.1), 10)

func _academy(k: Kit, hx: float, hz: float, acc: Color) -> void:
	k.bbox(Vector3(-hx * 0.45, 4, -hz * 0.3), Vector3(size.x * 0.45, 8, size.y * 0.55), Art.PAL.wall, 0.3)
	k.box(Vector3(-hx * 0.45, 4.5, -hz * 0.3 + size.y * 0.275 + 0.05), Vector3(size.x * 0.4, 5, 0.1), Art.PAL.glass)
	k.box(Vector3(-hx * 0.45, 8.3, -hz * 0.3), Vector3(size.x * 0.47, 0.6, size.y * 0.57), acc)
	var c := Vector3(hx * 0.45, 0, 0)
	k.cyl(c, 7.0, 0.22, Art.PAL.asphalt, 24) # Schleuderplatte
	k.cyl(c, 6.2, 0.24, Color(0.35, 0.55, 0.75), 24)
	for i in 8:
		var a := TAU * i / 8
		k.cyl(c + Vector3(cos(a) * 4.5, 0.24, sin(a) * 4.5), 0.25, 0.6, Color(0.98, 0.5, 0.1), 6, 0.02)

func _customer(k: Kit, hx: float, hz: float) -> void:
	k.box(Vector3(0, 3, -1), Vector3(size.x * 0.85, 6, size.y * 0.7), Color(0.92, 0.9, 0.85))
	k.box(Vector3(0, 2.0, -1 + size.y * 0.35 + 0.05), Vector3(5, 3.8, 0.12), Color(0.3, 0.32, 0.35))
	k.box(Vector3(0, 6.3, -1), Vector3(size.x * 0.9, 0.6, size.y * 0.75), Color(0.2, 0.55, 0.35))
	k.box(Vector3(0, 7.3, -1 + size.y * 0.3), Vector3(7, 1.4, 0.3), Color(0.98, 0.98, 0.95))
	k.box(Vector3(hx - 2, 1.2, hz - 2), Vector3(0.8, 2.2, 0.6), Color(0.9, 0.2, 0.2)) # Zapfsäule

# --- Strecken ---------------------------------------------------------------
func _track(k: Kit) -> void:
	var tw: float = TRACK_W[cls]
	var hx := size.x / 2; var hz := size.y / 2
	k.box(Vector3(0, 0.05, 0), Vector3(size.x, 0.1, size.y), Color(0.5, 0.72, 0.35)) # Rasen
	_loop = layout(cls, hx - tw / 2 - 8, hz - tw / 2 - 8)
	_loop_cum = PackedFloat32Array([0.0])
	for i in range(1, _loop.size()): _loop_cum.append(_loop_cum[i - 1] + _loop[i - 1].distance_to(_loop[i]))
	var gr := 2.5 if cls == "kart" else 4.0 # Kiesbett-Breite
	k.ribbon(_loop, -tw / 2 - gr, tw / 2 + gr, 0.11, Color(0.86, 0.8, 0.62), Color(0, 0, 0, 0), 0.0, true) # Kiesbett
	k.ribbon(_loop, -tw / 2, tw / 2, 0.14, Art.PAL.asphalt, Color(0, 0, 0, 0), 0.0, true)
	k.ribbon(_loop, -tw / 2 + 0.3, -tw / 2 + 0.5, 0.15, Color.WHITE, Color(0, 0, 0, 0), 0.0, true) # Randlinien
	k.ribbon(_loop, tw / 2 - 0.5, tw / 2 - 0.3, 0.15, Color.WHITE, Color(0, 0, 0, 0), 0.0, true)
	# Randsteine (rot/weiß) durchgehend in Kurven, auf der Kurvenaußen- und -innenseite
	var n := _loop.size()
	var nr := Kit.miter(_loop, true)
	for i in n - 1:
		var a0 := _loop[(i - 1 + n - 1) % (n - 1)]; var b0 := _loop[i]; var c0 := _loop[i + 1]
		if (b0 - a0).angle_to(c0 - b0) < 0.06: continue
		var col: Color = Art.PAL.kerb_r if (i / 1) % 2 == 0 else Color.WHITE
		for sd in [[-tw / 2 - 1.2, -tw / 2], [tw / 2, tw / 2 + 1.2]]:
			var u := Vector3.UP * 0.17
			k.quad(b0 + nr[i] * sd[0] + u, c0 + nr[i + 1] * sd[0] + u, c0 + nr[i + 1] * sd[1] + u, b0 + nr[i] * sd[1] + u, col)
	# Start/Ziel (Karomuster) + Boxengasse + Tribüne an der Startgeraden
	var s0 := _loop[0]; var s1 := _loop[1]
	var fw := (s1 - s0).normalized(); var rt := fw.cross(Vector3.UP)
	for i in 8:
		for j in 2:
			var p := s0 + rt * (-tw / 2 + tw * (i + 0.5) / 8) + fw * (j - 0.5) * 0.9
			k.box(p + Vector3.UP * 0.16, Vector3(tw / 8, 0.02, 0.9), Color.WHITE if (i + j) % 2 else Art.PAL.dark, -atan2(fw.z, fw.x) + PI / 2)
	var gant := s0 + Vector3.UP * 6
	for sx in [-1.0, 1.0]: k.box(s0 + rt * sx * (tw / 2 + 1) + Vector3.UP * 3, Vector3(0.6, 6, 0.6), Art.PAL.dark)
	k.box(gant, Vector3(0.8, 1.2, tw + 2.6), Art.PAL.track, -atan2(fw.z, fw.x))
	for i in 10: # Reifenstapel/Barrieren in Kurven
		var p := _loop[(i * (n - 1)) / 10 + 3]
		var q := _loop[mini((i * (n - 1)) / 10 + 4, n - 1)]
		var r := (q - p).normalized().cross(Vector3.UP)
		var br := Art.kmodel("racing-kit/" + ("barrierRed" if i % 2 else "barrierWhite"), 5.0, -atan2((q - p).z, (q - p).x) + PI / 2)
		br.position = p + r * (tw / 2 + gr + 2.0); add_child(br)
	var ang := -atan2(fw.z, fw.x)
	var big := cls != "kart"
	var out := 1.0 if (s0 + rt).length() > s0.length() else -1.0 # Seite außerhalb der Runde
	var ro := rt * out
	for i in (5 if big else 3): # Tribünen (Kenney Racing Kit)
		var g := Art.kmodel("racing-kit/" + ("grandStandCovered" if big else "grandStand"), 8.0, ang + (PI / 2 if out < 0 else -PI / 2))
		g.position = s0 + fw * (4 + i * 8.5) + ro * (tw / 2 + 10); add_child(g)
	for i in (5 if big else 2): # Boxengaragen
		var g := Art.kmodel("racing-kit/pitsGarage", 6.5, ang + (PI / 2 if out < 0 else -PI / 2))
		g.position = s0 - fw * (8 + i * 6.8) + ro * (tw / 2 + 9); add_child(g)
	for i in 4:
		var lp := Art.kmodel("racing-kit/lightPostLarge", 2.0); lp.position = s0 + fw * (-30 + i * 18) + ro * (tw / 2 + 4); add_child(lp)
	for i in 14: # Fahnen/Banner rund um die Strecke
		var p := _loop[(i * (n - 1)) / 14]
		var q := _loop[mini((i * (n - 1)) / 14 + 1, n - 1)]
		var r := (q - p).normalized().cross(Vector3.UP)
		k.box(p - r * (tw / 2 + gr + 2.5) + Vector3.UP * 0.6, Vector3(6, 1.2, 0.3), Art.LIVERY[i % Art.LIVERY.size()], -atan2((q - p).z, (q - p).x))
	_ambient_cars()

## Geschlossenes Layout aus Kontrollpunkten (Catmull-Rom), Varianten je Klasse.
static func layout(cls: String, ax: float, az: float) -> PackedVector3Array:
	var cp: Array
	if cls == "kart":
		cp = [[-0.45, 0.9], [0.45, 0.9], [0.92, 0.55], [0.9, -0.45], [0.5, -0.9], [0.1, -0.45], [-0.3, -0.9], [-0.85, -0.75], [-0.95, 0.2]]
	else:
		cp = [[-0.3, 0.88], [0.5, 0.88], [0.92, 0.6], [0.95, -0.2], [0.65, -0.85], [0.1, -0.6], [-0.2, -0.9], [-0.8, -0.75], [-0.95, 0.0], [-0.8, 0.6]]
	var pts := []
	for c in cp: pts.append(Vector3(c[0] * ax, 0, c[1] * az))
	var out := PackedVector3Array()
	var m := pts.size()
	for i in m:
		var p0: Vector3 = pts[(i - 1 + m) % m]; var p1: Vector3 = pts[i]; var p2: Vector3 = pts[(i + 1) % m]; var p3: Vector3 = pts[(i + 2) % m]
		var steps := maxi(4, int(p1.distance_to(p2) / 3.0))
		for j in steps:
			var t := float(j) / steps
			var t2 := t * t; var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(out[0])
	return out

func _loop_at(d: float) -> Transform3D:
	var L: float = _loop_cum[_loop_cum.size() - 1]
	d = fposmod(d, L)
	var i := _loop_cum.bsearch(d) - 1
	i = clampi(i, 0, _loop.size() - 2)
	var f := (d - _loop_cum[i]) / maxf(_loop_cum[i + 1] - _loop_cum[i], 0.001)
	var p := _loop[i].lerp(_loop[i + 1], f)
	var dir := (_loop[i + 1] - _loop[i]).normalized()
	return Transform3D(Basis.looking_at(dir, Vector3.UP), p + Vector3.UP * 0.14)

func _ambient_cars() -> void:
	for i in 2:
		var mi := Art.race_model(cls, i * 3 + 1); add_child(mi)
		_ambient.append(mi)

func _on_race(ev: Dictionary) -> void:
	if ev.track != id or _loop.is_empty(): return
	for c in _race_cars: c.node.queue_free()
	_race_cars.clear()
	var res: Array = ev.res
	var tmin: float = res[0].time if res[0].dnf < 0 else 1.0
	for i in res.size():
		var r: Dictionary = res[i]
		var col: Color = r.c
		var mi := Art.race_model(cls, Art.LIVERY.find(col) if Art.LIVERY.has(col) else i); add_child(mi)
		var lane: float = (float(i % 3) - 1.0) * TRACK_W[cls] * 0.25
		_race_cars.append({"node": mi, "frac": tmin / maxf(r.time, tmin) if r.dnf < 0 else float(r.dnf) / ev.laps, "dnf": r.dnf >= 0, "lane": lane, "grid": i})
	_race_t = 0.0
	for a in _ambient: a.visible = false

func _process(dt: float) -> void:
	if _loop.is_empty(): return
	var L: float = _loop_cum[_loop_cum.size() - 1]
	if _race_t >= 0.0:
		_race_t += dt
		var laps := 3.0 # sichtbar gekürzt
		var k := minf(_race_t / _race_d, 1.0)
		for c in _race_cars:
			var prog: float = laps * L * k * (c.frac if not c.dnf else 1.0)
			if c.dnf: prog = minf(prog, laps * L * c.frac)
			prog -= c.grid * 7.0
			var tf := _loop_at(maxf(prog, -c.grid * 7.0))
			tf.origin += tf.basis.x * c.lane
			c.node.transform = tf
		if _race_t > _race_d + 6.0:
			for c in _race_cars: c.node.queue_free()
			_race_cars.clear(); _race_t = -1.0
			for a in _ambient: a.visible = true
		return
	var t := Time.get_ticks_msec() / 1000.0
	for i in _ambient.size():
		_ambient[i].transform = _loop_at(t * (18.0 + i * 3.0) + i * L * 0.5)
