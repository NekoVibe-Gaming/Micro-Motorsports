class_name RoadView
extends Node3D
## Zeichnet das Straßennetz als ein Mesh: Asphalt, Gehwege mit Bordstein, Mittel-/Randlinien,
## Kreuzungsflächen, Haltelinien, Zebrastreifen, Wendekreise. Optional Stau-Overlay [H].
const Y_ASP := 0.10
const Y_WALK := 0.2
const Y_MARK := 0.115
var _mi := MeshInstance3D.new()
var _heat := MeshInstance3D.new()
var heat_on := false
var _dirty := true
var _lamps := MultiMeshInstance3D.new()
var _lights := MultiMeshInstance3D.new()
var _ht := 0.0

func _ready() -> void:
	_mi.material_override = Art.vmat(); add_child(_mi)
	var hm := StandardMaterial3D.new(); hm.vertex_color_use_as_albedo = true; hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_heat.material_override = hm; add_child(_heat)
	Roads.changed.connect(func(): _dirty = true)
	add_child(_lamps); add_child(_lights)

func _process(dt: float) -> void:
	if _dirty: _dirty = false; rebuild()
	_ht -= dt
	if _ht <= 0:
		_ht = 0.5
		_heat.visible = heat_on
		if heat_on: _rebuild_heat()

func rebuild() -> void:
	var k := Kit.new()
	var R := Roads
	var A: Color = Art.PAL.asphalt; var W: Color = Art.PAL.walk; var C: Color = Art.PAL.curb; var L: Color = Art.PAL.line
	var hw := R.HALF_W; var ww := R.WALK
	for e in R.edges:
		var d: Dictionary = R.edges[e]
		var s := R.trim_at(d.a); var t := R.trim_at(d.b)
		var pts := R.trim(d.pts, s, t)
		k.ribbon(pts, -hw, hw, Y_ASP, A)
		k.ribbon(pts, -hw - ww, -hw, Y_WALK, W)
		k.ribbon(pts, hw, hw + ww, Y_WALK, W)
		_curbs(k, pts, hw, ww, C)
		var mk := R.trim(pts, 5.0 if R.degree(d.a) >= 3 else 0.0, 5.0 if R.degree(d.b) >= 3 else 0.0)
		k.ribbon(mk, -0.09, 0.09, Y_MARK, L, A, 1.0)
		k.ribbon(mk, -hw + 0.3, -hw + 0.45, Y_MARK, L)
		k.ribbon(mk, hw - 0.45, hw - 0.3, Y_MARK, L)
	for n in R.nodes:
		var dg := R.degree(n)
		var p: Vector3 = R.nodes[n].p
		if dg == 0:
			_disc(k, p, hw + 0.8, Y_ASP, Art.PAL.concrete.darkened(0.1)); _disc(k, p, hw + 0.8 + ww, Y_ASP - 0.03, W)
		elif dg == 1 and R.nodes[n].anchor == "":
			_cap(k, n, hw, ww, A, W, C)
		elif dg == 1:
			_disc(k, p, hw, Y_ASP - 0.01, A)
		else:
			_junction(k, n, hw, ww, A, W, C, L)
	_mi.mesh = k.commit()
	_furniture()

## Straßenlaternen alle ~34 m (abwechselnd links/rechts), Ampeln an Kreuzungen ab 3 Armen.
func _furniture() -> void:
	var R := Roads
	var lamps: Array = []
	var lights: Array = []
	var off := R.HALF_W + R.WALK * 0.55
	for e in R.edges:
		var d: Dictionary = R.edges[e]
		var pts := R.trim(d.pts, R.trim_at(d.a) + 4.0, R.trim_at(d.b) + 4.0)
		var acc := 10.0
		var side := 1.0 if (e as int) % 2 == 0 else -1.0
		for i in pts.size() - 1:
			var dd := pts[i + 1] - pts[i]; dd.y = 0
			var ln := dd.length()
			if ln < 0.01: continue
			acc += ln
			if acc >= 34.0:
				acc = 0.0
				var r := dd.normalized().cross(Vector3.UP)
				var p := pts[i] + r * side * off
				lamps.append(Transform3D(Basis.looking_at(-r * side).scaled(Vector3.ONE * 11.0), Vector3(p.x, Y_WALK, p.z)))
				side = -side
	for n in R.nodes:
		if R.degree(n) < 3 or R.nodes[n].anchor != "": continue
		var tr := R.trim_at(n)
		for e in R.nodes[n].e:
			var d: Dictionary = R.edges[e]
			var pts: PackedVector3Array = d.pts.duplicate()
			if d.b == n: pts.reverse()
			var tp := R.trim(pts, tr, 0.0)
			if tp.size() < 2: continue
			var T := tp[1] - tp[0]; T.y = 0; T = T.normalized()
			var rr := T.cross(Vector3.UP)
			var p := tp[0] + T * 1.0 - rr * off
			lights.append(Transform3D(Basis.looking_at(-T).scaled(Vector3.ONE * 9.5), Vector3(p.x, Y_WALK, p.z)))
	_fill(_lamps, "city-kit-roads/light-curved", lamps)
	_fill(_lights, "city-kit-roads/traffic-light", lights)

func _fill(mi: MultiMeshInstance3D, path: String, xf: Array) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Art.kmerged(path)
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	mi.multimesh = mm

func _curbs(k: Kit, pts: PackedVector3Array, hw: float, ww: float, C: Color) -> void:
	for i in pts.size() - 1:
		var dd := pts[i + 1] - pts[i]; dd.y = 0
		if dd.length() < 0.01: continue
		var r := dd.normalized().cross(Vector3.UP)
		for sx in [-1.0, 1.0]:
			var a: Vector3 = pts[i] + r * sx * hw; var b: Vector3 = pts[i + 1] + r * sx * hw
			k.wall(a, b, Y_ASP, Y_WALK, C, -r * sx)
			var a2: Vector3 = pts[i] + r * sx * (hw + ww); var b2: Vector3 = pts[i + 1] + r * sx * (hw + ww)
			k.wall(a2, b2, 0.0, Y_WALK, C.darkened(0.15), r * sx)

func _disc(k: Kit, p: Vector3, r: float, y: float, c: Color, seg := 20) -> void:
	for i in seg:
		var a0 := TAU * i / seg; var a1 := TAU * (i + 1) / seg
		k.tri_up(p + Vector3(0, y, 0), p + Vector3(cos(a0) * r, y, sin(a0) * r), p + Vector3(cos(a1) * r, y, sin(a1) * r), c)

## Sackgasse: Wendekreis.
func _cap(k: Kit, n: int, hw: float, ww: float, A: Color, W: Color, C: Color) -> void:
	var p: Vector3 = Roads.nodes[n].p
	var tg := Roads.tangent_at(Roads.nodes[n].e[0], n)
	var r := tg.cross(Vector3.UP)
	var seg := 10
	for i in seg:
		var a0 := PI * i / seg; var a1 := PI * (i + 1) / seg
		var d0 := r * cos(a0) - tg * sin(a0); var d1 := r * cos(a1) - tg * sin(a1)
		k.tri_up(p + Vector3.UP * Y_ASP, p + d0 * hw + Vector3.UP * Y_ASP, p + d1 * hw + Vector3.UP * Y_ASP, A)
		k.quad_up(p + d0 * hw + Vector3.UP * Y_WALK, p + d0 * (hw + ww) + Vector3.UP * Y_WALK, p + d1 * (hw + ww) + Vector3.UP * Y_WALK, p + d1 * hw + Vector3.UP * Y_WALK, W)
		k.wall(p + d0 * hw, p + d1 * hw, Y_ASP, Y_WALK, C, -(d0 + d1))
		k.wall(p + d0 * (hw + ww), p + d1 * (hw + ww), 0.0, Y_WALK, C.darkened(0.15), d0 + d1)

func _junction(k: Kit, n: int, hw: float, ww: float, A: Color, W: Color, C: Color, L: Color) -> void:
	var p: Vector3 = Roads.nodes[n].p
	var tr := Roads.trim_at(n)
	var arms := []
	for e in Roads.nodes[n].e:
		var d: Dictionary = Roads.edges[e]
		var pts: PackedVector3Array = d.pts.duplicate()
		if d.b == n: pts.reverse()
		var tp := Roads.trim(pts, tr, 0.0)
		var E := tp[0]; var T := (tp[1] - tp[0]); T.y = 0; T = T.normalized()
		arms.append({"E": E, "T": T, "R": T.cross(Vector3.UP), "ang": atan2(T.z, T.x)})
	arms.sort_custom(func(a, b): return a.ang < b.ang)
	# Asphaltfläche: Fächer über alle Ecken (konvex sortiert um den Knoten)
	var corners := []
	for a in arms:
		corners.append(a.E - a.R * hw); corners.append(a.E + a.R * hw)
	var cen := Vector3.ZERO
	for c in corners: cen += c
	cen /= corners.size()
	corners.sort_custom(func(u, w): return atan2(u.z - cen.z, u.x - cen.x) < atan2(w.z - cen.z, w.x - cen.x))
	for i in corners.size():
		var c0: Vector3 = corners[i]; var c1: Vector3 = corners[(i + 1) % corners.size()]
		k.tri_up(Vector3(cen.x, Y_ASP, cen.z), Vector3(c0.x, Y_ASP, c0.z), Vector3(c1.x, Y_ASP, c1.z), A)
	# Gehweg-Ecken zwischen benachbarten Armen (Bogen)
	for i in arms.size():
		var a: Dictionary = arms[i]; var b: Dictionary = arms[(i + 1) % arms.size()]
		var i0: Vector3 = a.E + a.R * hw; var i1: Vector3 = b.E - b.R * hw
		var o0: Vector3 = a.E + a.R * (hw + ww); var o1: Vector3 = b.E - b.R * (hw + ww)
		var gap: float = wrapf(b.ang - a.ang, 0.0, TAU)
		if arms.size() == 2 and gap > PI * 1.05: # Außenseite einer Kurve: Bogen um den Knoten
			var m := 6
			var prev_i := i0; var prev_o := o0
			for j in range(1, m + 1):
				var f := float(j) / m
				var ang: float = a.ang + PI / 2 + (gap - PI) * f
				var dir := Vector3(cos(ang), 0, sin(ang))
				var ci := p + dir * hw; var co := p + dir * (hw + ww)
				if j == m: ci = i1; co = o1
				k.tri_up(Vector3(p.x, Y_ASP, p.z), Vector3(prev_i.x, Y_ASP, prev_i.z), Vector3(ci.x, Y_ASP, ci.z), A)
				k.quad_up(_y(prev_i, Y_WALK), _y(prev_o, Y_WALK), _y(co, Y_WALK), _y(ci, Y_WALK), W)
				k.wall(prev_i, ci, Y_ASP, Y_WALK, C, p - (prev_i + ci) / 2)
				k.wall(prev_o, co, 0.0, Y_WALK, C.darkened(0.15), (prev_o + co) / 2 - p)
				prev_i = ci; prev_o = co
			continue
		# Innere Ecke: Bordsteinbogen als Bézier (Kurvenradius statt Spitze)
		var m := 6
		var ctrl := _corner(i0, a.T, i1, b.T)
		var ctrl_o := _corner(o0, a.T, o1, b.T)
		var prev_i := i0; var prev_o := o0
		for j in range(1, m + 1):
			var f := float(j) / m
			var ci := i0.lerp(ctrl, f).lerp(ctrl.lerp(i1, f), f)
			var co := o0.lerp(ctrl_o, f).lerp(ctrl_o.lerp(o1, f), f)
			k.tri_up(Vector3(cen.x, Y_ASP, cen.z), _y(prev_i, Y_ASP), _y(ci, Y_ASP), A)
			k.quad_up(_y(prev_i, Y_WALK), _y(prev_o, Y_WALK), _y(co, Y_WALK), _y(ci, Y_WALK), W)
			k.wall(prev_i, ci, Y_ASP, Y_WALK, C, cen - (prev_i + ci) / 2)
			k.wall(prev_o, co, 0.0, Y_WALK, C.darkened(0.15), (prev_o + co) / 2 - cen)
			prev_i = ci; prev_o = co
	if arms.size() >= 3: # Haltelinien + Zebrastreifen
		for a in arms:
			var E: Vector3 = a.E; var T: Vector3 = a.T; var Rr: Vector3 = a.R
			var s0 := E + T * 0.3 - Rr * 0.1; var s1 := E + T * 0.3 - Rr * (hw - 0.3)
			k.quad_up(_y(s0, Y_MARK), _y(s1, Y_MARK), _y(s1 + T * 0.45, Y_MARK), _y(s0 + T * 0.45, Y_MARK), L)
			var x := -hw + 0.6
			while x < hw - 0.5:
				var b0 := E + T * 1.3 + Rr * x
				k.quad_up(_y(b0, Y_MARK), _y(b0 + Rr * 0.5, Y_MARK), _y(b0 + Rr * 0.5 + T * 2.6, Y_MARK), _y(b0 + T * 2.6, Y_MARK), L)
				x += 1.0

## Kontrollpunkt für den Eckbogen: Schnitt der Bordsteinlinien (Richtung zum Knoten = -T).
func _corner(p0: Vector3, t0: Vector3, p1: Vector3, t1: Vector3) -> Vector3:
	var x = Geometry2D.line_intersects_line(Vector2(p0.x, p0.z), Vector2(-t0.x, -t0.z), Vector2(p1.x, p1.z), Vector2(-t1.x, -t1.z))
	if x == null: return (p0 + p1) / 2
	var q := Vector3(x.x, 0, x.y)
	if q.distance_to(p0) > Roads.JUNC * 2.5: return (p0 + p1) / 2
	return q

func _y(v: Vector3, y: float) -> Vector3:
	return Vector3(v.x, y, v.z)

func _rebuild_heat() -> void:
	var k := Kit.new()
	for e in Roads.edges:
		var d: Dictionary = Roads.edges[e]
		var dens: float = d.load * 8.0 / maxf(d.len, 8.0)
		var c := Color(0.2, 0.85, 0.3, 0.55).lerp(Color(1.0, 0.8, 0.1, 0.6), clampf(dens * 2.0, 0, 1)).lerp(Color(0.95, 0.15, 0.1, 0.7), clampf(dens * 2.0 - 1.0, 0, 1))
		k.ribbon(Roads.trim(d.pts, Roads.trim_at(d.a), Roads.trim_at(d.b)), -1.2, 1.2, 0.3, c)
	_heat.mesh = k.commit()

## Vorschau-Mesh für geplante Straße.
static func preview_mesh(pts: PackedVector3Array) -> ArrayMesh:
	var k := Kit.new()
	k.ribbon(pts, -Roads.HALF_W - Roads.WALK, Roads.HALF_W + Roads.WALK, 0.35, Color.WHITE)
	return k.commit()
