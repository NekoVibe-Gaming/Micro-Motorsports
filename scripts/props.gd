class_name Props
## Prozedurale Low-Poly-Bauten im Diorama-Stil (lokal: vorne = +Z). Meshes gecacht.
static func _c(key: String, f: Callable) -> ArrayMesh:
	if not Art._meshes.has(key):
		var k := Kit.new(); f.call(k); Art._meshes[key] = k.commit()
	return Art._meshes[key]

## Werkstatt/Garage: Satteldach, Rolltore vorne, Fenster, Schild.
static func garage(w: float, d: float, roof: Color, wall := Color(0.96, 0.93, 0.87), doors := 2) -> ArrayMesh:
	return _c("gar%s%s%s%d" % [w, d, roof.to_html(), doors], func(k: Kit):
		var h := 3.2
		k.bbox(Vector3(0, h / 2, 0), Vector3(w, h, d), wall, 0.12)
		k.box(Vector3(0, 0.18, 0), Vector3(w + 0.2, 0.36, d + 0.2), wall.darkened(0.25))
		k.roof(Vector3(0, h, 0), Vector3(w, 1.5, d), roof, 0.0, 0.35)
		var dw := (w - 1.2) / doors - 0.5
		for i in doors:
			var x := -w / 2 + 0.6 + (i + 0.5) * (w - 1.2) / doors
			k.box(Vector3(x, 1.25, d / 2 + 0.02), Vector3(dw, 2.5, 0.06), Color(0.3, 0.32, 0.36))
			for j in 5: k.box(Vector3(x, 0.3 + j * 0.48, d / 2 + 0.06), Vector3(dw, 0.05, 0.03), Color(0.42, 0.44, 0.48))
			k.box(Vector3(x, 2.6, d / 2 + 0.05), Vector3(dw + 0.2, 0.14, 0.08), roof.darkened(0.2))
		for sx in [-1.0, 1.0]:
			k.box(Vector3(sx * (w / 2 + 0.03), 1.9, 0), Vector3(0.06, 0.8, d * 0.4), Color(0.55, 0.72, 0.85))
		k.box(Vector3(0, h + 0.05, d / 2 + 0.25), Vector3(w * 0.45, 0.55, 0.12), roof.lightened(0.15)))

## Lagerhalle (Depot): flaches Pultdach, Laderampe, Tore.
static func warehouse(w: float, d: float, roof: Color) -> ArrayMesh:
	return _c("wh%s%s%s" % [w, d, roof.to_html()], func(k: Kit):
		var h := 4.0
		k.bbox(Vector3(0, h / 2, 0), Vector3(w, h, d), Color(0.9, 0.88, 0.84), 0.1)
		k.bbox(Vector3(0, h + 0.15, 0), Vector3(w + 0.5, 0.3, d + 0.5), roof, 0.08)
		for i in 4: k.box(Vector3(-w / 2 + (i + 0.5) * w / 4, h + 0.35, 0), Vector3(0.15, 0.12, d), roof.darkened(0.15))
		k.box(Vector3(0, 0.5, d / 2 + 0.8), Vector3(w * 0.8, 1.0, 1.6), Color(0.7, 0.69, 0.66))
		for i in 3:
			var x := -w / 3 + i * w / 3
			k.box(Vector3(x, 1.9, d / 2 + 0.02), Vector3(w / 3 - 0.8, 2.6, 0.06), Color(0.34, 0.36, 0.4))
			k.box(Vector3(x, 3.4, d / 2 + 0.3), Vector3(w / 3 - 0.4, 0.08, 0.7), roof))

## Tribüne mit Dach und Zuschauern (Länge entlang X, Blick nach -Z).
static func grandstand(l: float, seed := 1) -> ArrayMesh:
	return _c("gs%s%d" % [l, seed], func(k: Kit):
		var rng := RandomNumberGenerator.new(); rng.seed = seed
		for r in 4:
			var z := r * 0.9; var y := 0.4 + r * 0.55
			k.box(Vector3(0, y / 2, z), Vector3(l, y, 0.9), Color(0.82, 0.8, 0.77))
			k.box(Vector3(0, y + 0.08, z - 0.1), Vector3(l - 0.2, 0.16, 0.5), [Color(0.2, 0.45, 0.85), Color(0.95, 0.75, 0.2)][r % 2])
			var n := int(l / 0.55)
			for i in n:
				if rng.randf() < 0.35: continue
				var c := Color.from_hsv(rng.randf(), 0.55, 0.95)
				k.box(Vector3(-l / 2 + (i + 0.5) * l / n, y + 0.42, z + 0.05), Vector3(0.28, 0.42, 0.24), c)
				k.box(Vector3(-l / 2 + (i + 0.5) * l / n, y + 0.72, z + 0.05), Vector3(0.2, 0.2, 0.2), Color(0.96, 0.8, 0.65))
		for sx in [-1.0, 1.0]: for z in [-0.4, 3.2]: k.box(Vector3(sx * (l / 2 - 0.2), 2.4, z), Vector3(0.15, 4.8, 0.15), Color(0.9, 0.9, 0.92))
		k.bbox(Vector3(0, 4.85, 1.4), Vector3(l + 0.6, 0.18, 4.6), Color(0.95, 0.95, 0.96), 0.06)
		for i in int(l / 1.2): k.box(Vector3(-l / 2 + (i + 0.5) * 1.2, 4.7, -0.95), Vector3(1.2, 0.3, 0.06), [Art.PAL.kerb_r, Color.WHITE][i % 2]))

## Boxengebäude: flacher Bau mit Toren, Sponsorband.
static func pits(l: float) -> ArrayMesh:
	return _c("pit%s" % l, func(k: Kit):
		k.bbox(Vector3(0, 1.4, 0), Vector3(l, 2.8, 3.2), Color(0.94, 0.94, 0.95), 0.08)
		k.box(Vector3(0, 2.95, 0), Vector3(l + 0.3, 0.3, 3.5), Color(0.25, 0.27, 0.32))
		var n := int(l / 2.4)
		for i in n:
			k.box(Vector3(-l / 2 + (i + 0.5) * l / n, 1.05, 1.62), Vector3(l / n - 0.5, 2.1, 0.06), Color(0.3, 0.32, 0.36))
		k.box(Vector3(0, 2.45, 1.64), Vector3(l, 0.35, 0.06), Art.PAL.kerb_r)
		k.box(Vector3(l / 2 - 1.0, 3.9, 0), Vector3(1.4, 1.8, 1.4), Color(0.94, 0.94, 0.95))
		k.box(Vector3(l / 2 - 1.0, 4.3, 0.72), Vector3(1.2, 0.6, 0.04), Color(0.55, 0.72, 0.85)))

## Start/Ziel-Portal über Breite w (entlang X).
static func gantry(w: float) -> ArrayMesh:
	return _c("gan%s" % w, func(k: Kit):
		for sx in [-1.0, 1.0]: k.bbox(Vector3(sx * w / 2, 2.2, 0), Vector3(0.45, 4.4, 0.45), Color(0.92, 0.92, 0.94), 0.06)
		k.bbox(Vector3(0, 4.3, 0), Vector3(w + 0.6, 0.8, 0.4), Color(0.22, 0.23, 0.27), 0.05)
		for i in 12:
			for j in 2: k.box(Vector3(-w / 2 + (i + 0.5) * w / 12, 4.12 + j * 0.36, 0.22), Vector3(w / 12, 0.36, 0.02), Color.WHITE if (i + j) % 2 == 0 else Color(0.08, 0.08, 0.09))
		for i in 5: k.sphere(Vector3(-1.0 + i * 0.5, 3.75, 0.2), 0.13, Color(0.95, 0.2, 0.15), 6, 4))

static func tires(n := 3) -> ArrayMesh:
	return _c("tires%d" % n, func(k: Kit):
		for i in n: k.cyl(Vector3(0, i * 0.26, 0), 0.38, 0.26, Color(0.1, 0.1, 0.11) if i % 2 == 0 else Color(0.85, 0.85, 0.87), 12))

static func barrier(l: float) -> ArrayMesh:
	return _c("bar%s" % l, func(k: Kit):
		var n := int(l / 1.0)
		for i in n: k.bbox(Vector3(-l / 2 + (i + 0.5) * l / n, 0.35, 0), Vector3(l / n - 0.05, 0.7, 0.45), Art.PAL.kerb_r if i % 2 == 0 else Color(0.97, 0.97, 0.97), 0.08))

## Zelt (Pavillon) wie im Fahrerlager.
static func tent(col: Color) -> ArrayMesh:
	return _c("tent%s" % col.to_html(), func(k: Kit):
		for sx in [-1.0, 1.0]: for sz in [-1.0, 1.0]: k.box(Vector3(sx * 1.3, 1.1, sz * 1.3), Vector3(0.08, 2.2, 0.08), Color(0.85, 0.85, 0.87))
		k.cyl(Vector3(0, 2.2, 0), 2.1, 0.9, col, 8, 0.05)
		k.box(Vector3(0, 2.15, 0), Vector3(2.8, 0.18, 2.8), Color.WHITE))
