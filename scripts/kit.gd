class_name Kit
extends RefCounted
## Mesh-Baukasten: sammelt Dreiecke mit Vertexfarben in einem SurfaceTool (ein Draw-Call je Modell).
## xf: aktuelle Transformation (für Teilgruppen, z. B. Rad, Flügel).
var st := SurfaceTool.new()
var xf := Transform3D()
var _n := 0

func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func v(p: Vector3, n: Vector3, c: Color) -> void:
	st.set_color(c); st.set_normal((xf.basis * n).normalized()); st.add_vertex(xf * p); _n += 1

func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	v(a, n, col); v(b, n, col); v(c, n, col)

## Viereck a-b-c-d gegen den Uhrzeigersinn von außen gesehen.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	tri(a, b, c, col); tri(a, c, d, col)

## Wie quad/tri, Normale zeigt immer nach oben (flache Bodenflächen).
func quad_up(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	if (c - a).cross(b - a).y < 0: quad(a, d, c, b, col)
	else: quad(a, b, c, d, col)

func tri_up(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	if (c - a).cross(b - a).y < 0: tri(a, c, b, col)
	else: tri(a, b, c, col)

## Senkrechte Wand entlang a→b von y0 bis y1; Außenseite = out (Richtung).
func wall(a: Vector3, b: Vector3, y0: float, y1: float, col: Color, out: Vector3) -> void:
	var q := [Vector3(a.x, y0, a.z), Vector3(a.x, y1, a.z), Vector3(b.x, y1, b.z), Vector3(b.x, y0, b.z)]
	if (q[2] - q[0]).cross(q[1] - q[0]).dot(out) < 0: quad(q[0], q[3], q[2], q[1], col)
	else: quad(q[0], q[1], q[2], q[3], col)

func box(pos: Vector3, size: Vector3, col: Color, rot_y := 0.0, top := Color(0, 0, 0, 0)) -> void:
	var h := size / 2.0
	var b := Basis(Vector3.UP, rot_y)
	var p := func(x, y, z): return pos + b * Vector3(x * h.x, y * h.y, z * h.z)
	var tc := col if top.a == 0 else top
	quad(p.call(-1, 1, -1), p.call(1, 1, -1), p.call(1, 1, 1), p.call(-1, 1, 1), tc.lightened(0.04))
	quad(p.call(-1, -1, 1), p.call(1, -1, 1), p.call(1, -1, -1), p.call(-1, -1, -1), col.darkened(0.3))
	quad(p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, -1, 1), col)
	quad(p.call(1, -1, -1), p.call(1, 1, -1), p.call(-1, 1, -1), p.call(-1, -1, -1), col)
	quad(p.call(1, -1, 1), p.call(1, 1, 1), p.call(1, 1, -1), p.call(1, -1, -1), col)
	quad(p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(-1, 1, 1), p.call(-1, -1, 1), col)

## Abgeschrägte Box (weichere Silhouette, z. B. Gebäudekanten, Fahrzeugteile).
func bbox(pos: Vector3, size: Vector3, col: Color, bev := 0.2, rot_y := 0.0) -> void:
	var h := size / 2.0
	var e := minf(bev, minf(h.x, minf(h.y, h.z)) * 0.9)
	var secs := []
	for y in [-h.y, h.y - e, h.y]:
		var i: float = 0.0 if y < h.y else e
		secs.append([y, h.x - i, h.z - i])
	var b := Basis(Vector3.UP, rot_y)
	var ring := func(s: Array) -> Array:
		var x: float = s[1]; var z: float = s[2]; var y: float = s[0]
		var k := minf(e, minf(x, z) * 0.9)
		return [Vector3(-x + k, y, z), Vector3(x - k, y, z), Vector3(x, y, z - k), Vector3(x, y, -z + k), Vector3(x - k, y, -z), Vector3(-x + k, y, -z), Vector3(-x, y, -z + k), Vector3(-x, y, z - k)].map(func(q): return pos + b * q)
	var rs := secs.map(ring)
	for j in rs.size() - 1:
		for i in 8:
			var i2 := (i + 1) % 8
			quad(rs[j][i], rs[j + 1][i], rs[j + 1][i2], rs[j][i2], col)
	var t: Array = rs[rs.size() - 1]
	for i in range(1, 7): tri(t[0], t[i + 1], t[i], col.lightened(0.04))
	var bt: Array = rs[0]
	for i in range(1, 7): tri(bt[0], bt[i], bt[i + 1], col.darkened(0.3))

## Senkrechter Zylinder/Kegel (Mitte unten = pos).
func cyl(pos: Vector3, r: float, h: float, col: Color, seg := 12, r_top := -1.0, cap := true) -> void:
	var rt := r if r_top < 0 else r_top
	for i in seg:
		var a0 := TAU * i / seg; var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
		var b0 := pos + d0 * r; var b1 := pos + d1 * r
		var t0 := pos + d0 * rt + Vector3.UP * h; var t1 := pos + d1 * rt + Vector3.UP * h
		var n0 := Vector3(d0.x, (r - rt) / h, d0.z).normalized(); var n1 := Vector3(d1.x, (r - rt) / h, d1.z).normalized()
		v(b0, n0, col); v(b1, n1, col); v(t1, n1, col)
		v(b0, n0, col); v(t1, n1, col); v(t0, n0, col)
		if cap and rt > 0.001: tri(pos + Vector3.UP * h, t0, t1, col.lightened(0.05))

## Rad: Achse entlang x. Reifen mit gerundeter Flanke + Felge.
func wheel(pos: Vector3, r: float, w: float, tire: Color, rim: Color, seg := 16) -> void:
	var prof := [[0.0, 0.62], [0.12, 0.92], [0.3, 1.0], [0.7, 1.0], [0.88, 0.92], [1.0, 0.62]]
	for i in seg:
		var a0 := TAU * i / seg; var a1 := TAU * (i + 1) / seg
		for j in prof.size() - 1:
			var p0: Array = prof[j]; var p1: Array = prof[j + 1]
			var x0: float = (p0[0] - 0.5) * w; var x1: float = (p1[0] - 0.5) * w
			var q := func(x: float, rr: float, a: float): return pos + Vector3(x, cos(a) * rr * r, sin(a) * rr * r)
			var nm := func(a: float, j2: int): return Vector3(0.0 if j2 in [1, 2, 3] else (-0.6 if j2 == 0 else 0.6), cos(a), sin(a)).normalized()
			var c0: Vector3 = q.call(x0, p0[1], a0); var c1: Vector3 = q.call(x1, p1[1], a0)
			var c2: Vector3 = q.call(x1, p1[1], a1); var c3: Vector3 = q.call(x0, p0[1], a1)
			v(c0, nm.call(a0, j), tire); v(c1, nm.call(a0, j), tire); v(c2, nm.call(a1, j), tire)
			v(c0, nm.call(a0, j), tire); v(c2, nm.call(a1, j), tire); v(c3, nm.call(a1, j), tire)
		for sx in [-1.0, 1.0]: # Felgen
			var cx: Vector3 = pos + Vector3(sx * w * 0.51, 0, 0)
			var e0 := cx + Vector3(0, cos(a0), sin(a0)) * r * 0.62; var e1 := cx + Vector3(0, cos(a1), sin(a1)) * r * 0.62
			var hub := cx + Vector3(sx * w * 0.04, 0, 0)
			var rc: Color = rim if i % 4 != 0 else rim.darkened(0.35)
			if sx > 0: tri(hub, e1, e0, rc)
			else: tri(hub, e0, e1, rc)

## Niedrig-poly Kugel/Ellipsoid (Bäume, Helme, Büsche). flat=true für Facetten-Look.
func sphere(pos: Vector3, r: float, col: Color, seg := 8, rings := 6, scl := Vector3.ONE, jitter := 0.0, seed := 0) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	var pts := []
	for j in rings + 1:
		var row := []
		var th := PI * j / rings
		for i in seg:
			var ph := TAU * i / seg + (0.5 * TAU / seg if j % 2 else 0.0)
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var k := 1.0 + (rng.randf_range(-jitter, jitter) if j > 0 and j < rings else 0.0)
			row.append(pos + d * r * k * scl)
		pts.append(row)
	for j in rings:
		for i in seg:
			var i2 := (i + 1) % seg
			var a: Vector3 = pts[j][i]; var b: Vector3 = pts[j][i2]; var c: Vector3 = pts[j + 1][i]; var d: Vector3 = pts[j + 1][i2]
			var sh := col.lightened(0.08 * (1.0 - float(j) / rings)).darkened(0.12 * float(j) / rings)
			if j % 2 == 0: tri(a, c, b, sh); tri(b, c, d, sh)
			else: tri(a, d, b, sh); tri(a, c, d, sh)

## Satteldach: Firstlinie entlang x (vor rot_y).
func roof(pos: Vector3, size: Vector3, col: Color, rot_y := 0.0, over := 0.4) -> void:
	var b := Basis(Vector3.UP, rot_y)
	var hx := size.x / 2 + over; var hz := size.z / 2 + over; var h := size.y
	var p := func(x, y, z): return pos + b * Vector3(x, y, z)
	var gable := col.lerp(Color(0.95, 0.92, 0.86), 0.75)
	quad(p.call(-hx, 0, hz), p.call(-hx, h, 0), p.call(hx, h, 0), p.call(hx, 0, hz), col)
	quad(p.call(hx, 0, -hz), p.call(hx, h, 0), p.call(-hx, h, 0), p.call(-hx, 0, -hz), col.darkened(0.08))
	tri(p.call(hx - over, 0, hz - over), p.call(hx - over, h * (1 - over / hz), 0), p.call(hx - over, 0, -hz + over), gable)
	tri(p.call(-hx + over, 0, -hz + over), p.call(-hx + over, h * (1 - over / hz), 0), p.call(-hx + over, 0, hz - over), gable)
	quad(p.call(-hx, -0.12, hz), p.call(hx, -0.12, hz), p.call(hx, -0.12, -hz), p.call(-hx, -0.12, -hz), col.darkened(0.4))

## Glatter Loft (Fahrzeugkarosserie): sections = [[z, half_w, y_bot, y_top, squareness], ...] von hinten nach vorne.
## colf(x_norm, y_norm, z_norm) -> Color für Lackierung (Streifen, Fenster).
func loft(secs: Array, colf: Callable, seg := 20, cap := true) -> void:
	var rings := []
	for s in secs:
		var row := []
		var hw: float = s[1]; var yb: float = s[2]; var yt: float = s[3]; var ex: float = s[4]
		var yc := (yb + yt) / 2.0; var hh := (yt - yb) / 2.0
		for i in seg:
			var a := TAU * i / seg
			var cx := cos(a); var sy := sin(a)
			var x := signf(cx) * pow(absf(cx), 2.0 / ex) * hw
			var y := signf(sy) * pow(absf(sy), 2.0 / ex) * hh
			row.append(Vector3(x, yc + y, s[0]))
		rings.append(row)
	var z0: float = secs[0][0]; var z1: float = secs[secs.size() - 1][0]
	var norm := func(j: int, i: int) -> Vector3:
		var jp := mini(j + 1, rings.size() - 1); var jm := maxi(j - 1, 0)
		var tz: Vector3 = rings[jp][i] - rings[jm][i]
		var tr: Vector3 = rings[j][(i + 1) % seg] - rings[j][(i - 1 + seg) % seg]
		var n := tr.cross(tz).normalized()
		return n
	var col := func(p: Vector3, j: int) -> Color:
		var s: Array = secs[j]
		return colf.call(p.x / maxf(s[1], 0.01), (p.y - s[2]) / maxf(s[3] - s[2], 0.01), (p.z - z0) / maxf(z1 - z0, 0.01))
	for j in rings.size() - 1:
		for i in seg:
			var i2 := (i + 1) % seg
			var a: Vector3 = rings[j][i]; var b: Vector3 = rings[j][i2]; var c: Vector3 = rings[j + 1][i2]; var d: Vector3 = rings[j + 1][i]
			var ca: Color = col.call((a + b + c + d) / 4.0, j)
			v(a, norm.call(j, i), ca); v(c, norm.call(j + 1, i2), ca); v(b, norm.call(j, i2), ca)
			v(a, norm.call(j, i), ca); v(d, norm.call(j + 1, i), ca); v(c, norm.call(j + 1, i2), ca)
	if cap:
		for e in [[0, Vector3.FORWARD], [rings.size() - 1, Vector3.BACK]]:
			var r: Array = rings[e[0]]
			var c0 := Vector3.ZERO
			for p in r: c0 += p
			c0 /= r.size()
			var cc: Color = col.call(c0, e[0]).darkened(0.1)
			for i in seg:
				if e[0] == 0: v(c0, e[1], cc); v(r[i], e[1], cc); v(r[(i + 1) % seg], e[1], cc)
				else: v(c0, e[1], cc); v(r[(i + 1) % seg], e[1], cc); v(r[i], e[1], cc)

## Band entlang Polyline (flach, Breite w, Höhe y) – Bordsteine, Markierungen.
## Durchgehendes Band (Gehrung an den Knicken → keine Lücken/Zacken in Kurven). closed: Polyline ist eine Schleife.
func ribbon(pts: PackedVector3Array, w0: float, w1: float, y: float, col: Color, colb := Color(0, 0, 0, 0), stripe := 0.0, closed := false) -> void:
	var nr := miter(pts, closed)
	for i in pts.size() - 1:
		var d := (pts[i + 1] - pts[i]); d.y = 0
		if d.length() < 0.001: continue
		var c := col if colb.a == 0 or int(i / maxf(stripe, 1)) % 2 == 0 else colb
		var a := pts[i]; var b := pts[i + 1]
		quad(a + nr[i] * w0 + Vector3.UP * y, b + nr[i + 1] * w0 + Vector3.UP * y, b + nr[i + 1] * w1 + Vector3.UP * y, a + nr[i] * w1 + Vector3.UP * y, c)

## Seitenvektoren je Punkt (rechts der Laufrichtung), mit Gehrungslänge (max. ×2).
static func miter(pts: PackedVector3Array, closed := false) -> PackedVector3Array:
	var n := pts.size()
	var out := PackedVector3Array(); out.resize(n)
	for i in n:
		var ip := i - 1; var inx := i + 1
		if closed:
			if i == 0: ip = n - 2
			if i == n - 1: inx = 1
		ip = maxi(ip, 0); inx = mini(inx, n - 1)
		var d1 := pts[i] - pts[ip]; var d2 := pts[inx] - pts[i]
		d1.y = 0; d2.y = 0
		if d1.length() < 0.001: d1 = d2
		if d2.length() < 0.001: d2 = d1
		var r1 := d1.normalized().cross(Vector3.UP); var r2 := d2.normalized().cross(Vector3.UP)
		var m := (r1 + r2).normalized()
		if m.length() < 0.5: m = r2
		out[i] = m / maxf(m.dot(r2), 0.5)
	return out

func commit(m: ArrayMesh = null) -> ArrayMesh:
	if _n == 0: return m if m else ArrayMesh.new()
	return st.commit(m)

func is_empty() -> bool:
	return _n == 0
