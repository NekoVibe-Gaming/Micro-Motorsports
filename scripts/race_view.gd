extends Node3D
## Sichtbares Renngeschehen auf der Strecke: am Event-Wochenende 8 Fahrzeuge (Karts bzw. kleine Rennwagen), unter der Woche 2 Testfahrer.
## Rein visuell; Ergebnis rechnet EventManager. Eigene Starter (entries) fahren in Team-Farbe.
const LIVERY := [Color(0.93, 0.36, 0.40), Color(0.35, 0.62, 0.95), Color(0.98, 0.78, 0.30), Color(0.40, 0.78, 0.55),
	Color(0.95, 0.58, 0.30), Color(0.62, 0.48, 0.92), Color(0.95, 0.95, 0.95), Color(0.25, 0.28, 0.35)]
static var _meshes := {}
var track: Node
var cars: Array = [] # {node, off, speed, lane}
var _n := -1

func _process(dt: float) -> void:
	if track.circuit == null: return
	var want := 8 if EventManager.is_weekend() else 2
	if want != _n: _spawn(want)
	var len: float = track.circuit.get_baked_length()
	var sp := minf(GameClock.speed, 2.0)
	for c in cars:
		c.off = fmod(c.off + c.speed * sp * dt, len)
		c.speed = lerpf(c.speed, c.base * (0.94 + 0.12 * sin(c.off * 0.05 + c.phase)), dt)
		var p: Vector3 = track.circuit.sample_baked(c.off)
		var q: Vector3 = track.circuit.sample_baked(fmod(c.off + 1.5, len))
		var f := (q - p).normalized()
		if f.length() < 0.5: continue
		var lane: float = c.lane + sin(c.off * 0.02 + c.phase) * 0.8
		c.node.position = p + f.cross(Vector3.UP) * lane + Vector3.UP * 0.1
		c.node.basis = Basis.looking_at(f, Vector3.UP)

func _spawn(n: int) -> void:
	_n = n
	for c in cars: c.node.queue_free()
	cars.clear()
	var kart: bool = track.event == "Kartrennen"
	var len: float = track.circuit.get_baked_length()
	for i in n:
		var col: Color = LIVERY[i % LIVERY.size()]
		if i < track.entries: col = Art.PAL.car_t if track.quality_sum > track.entries else Art.PAL.car
		var k := "%s_%s" % ["k" if kart else "r", col.to_html()]
		if not _meshes.has(k): _meshes[k] = Art.merged(func(nd): Art.kart_model(nd, col) if kart else Art.racecar_model(nd, col))
		var m := MeshInstance3D.new(); m.mesh = _meshes[k]; m.material_override = Art.mat(Color.WHITE)
		m.scale = Vector3.ONE * (1.4 if kart else 1.1) # leicht überzeichnet: aus der Spielkamera lesbar
		add_child(m)
		var base := (11.0 if kart else 16.0) * (1.0 - i * 0.012)
		cars.append({"node": m, "off": fmod(len - i * 5.0, len), "speed": base, "base": base, "lane": 1.2 if i % 2 else -1.2, "phase": i * 1.7})
