# Kartstrecke (~110x75 m, 12 m breit) – headless: python3 tools/blender/track_kart_test.py -- <out_dir> [render_dir]
# (oder blender -b -P ... -- <out_dir>). Exportiert kart_track_test.glb + kart_track_test_centerline.json (Godot-Koordinaten).
# Achsen: Blender Z up, glTF Y-up -> Godot (x, z, -y). 1 BU = 1 m. Fahrtrichtung gegen den Uhrzeigersinn (von oben).
import bpy, bmesh, sys, math, json, os
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "assets/models/tracks/kart_test"
RENDER = argv[1] if len(argv) > 1 else ""

bpy.ops.wm.read_factory_settings(use_empty=True)
SC = bpy.context.scene

HALF_W = 6.0      # halbe Fahrbahnbreite (12 m, 3-4 Karts nebeneinander)
CURB_W = 1.4      # Curb ragt CURB_IN m in die Fahrbahn (Apex-Curbs auf der Ideallinie)
CURB_IN = 0.5
RAIL_OFF = 9.6    # Leitplanke ab Mittellinie
IDEAL_LIM = 5.0   # max. Querversatz der Ideallinie (= RacerMovement lateral ±5 m)
STEP = 0.5        # Abtastung Mittellinie (m)
# Kontrollpunkte (Blender XY), Catmull-Rom geschlossen. Start/Ziel auf der unteren Geraden, Fahrt nach +X.
# Lange Start-Ziel-Gerade (Windschatten), 2 Haarnadeln (Kreismittel), S-Passage im Infield.
CTRL = [(12, -13), (45, -13), (64, -12), (78, -5), (83, 10), (83, 28), (82, 42), (77.6, 52.6), (67, 57), (56.4, 52.6),
	(52, 42), (48, 31), (38, 25), (26, 26), (16, 33), (13, 46), (8.6, 56.6), (-2, 61), (-12.6, 56.6), (-17, 46), (-24, 30),
	(-28, 10), (-25, -5), (-12, -13)]

PAL = {
	"Asphalt": ((0.085, 0.09, 0.10), 0.85), "Line": ((0.95, 0.95, 0.92), 0.6),
	"CurbRed": ((0.85, 0.12, 0.10), 0.55), "CurbWhite": ((0.95, 0.95, 0.93), 0.55),
	"Grass": ((0.20, 0.45, 0.11), 1.0), "Runoff": ((0.78, 0.70, 0.52), 0.95),
	"Rail": ((0.72, 0.74, 0.78), 0.3), "Post": ((0.30, 0.31, 0.34), 0.5),
	"Tire": ((0.06, 0.06, 0.07), 0.9), "ArchBlue": ((0.12, 0.34, 0.78), 0.5),
	"Checker": ((0.05, 0.05, 0.05), 0.6),
	"Rubber": ((0.035, 0.035, 0.04), 0.7), "RubberLight": ((0.06, 0.062, 0.07), 0.8),
}
MAT = {}
for n, (c, r) in PAL.items():
	mt = bpy.data.materials.new(n)
	mt.use_nodes = True
	b = mt.node_tree.nodes["Principled BSDF"]
	b.inputs["Base Color"].default_value = (*c, 1)
	b.inputs["Roughness"].default_value = r
	b.inputs["Metallic"].default_value = 0.8 if n == "Rail" else 0.0
	mt.diffuse_color = (*c, 1)
	MAT[n] = mt


# ---------- Mittellinie ----------
def catmull(p0, p1, p2, p3, t):
	t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)


def centerline():
	c = [Vector(p) for p in CTRL]
	dense = []
	n = len(c)
	for i in range(n):
		for k in range(40):
			dense.append(catmull(c[i - 1], c[i], c[(i + 1) % n], c[(i + 2) % n], k / 40))
	# gleichmäßig nach Bogenlänge neu abtasten, Start bei CTRL[0]
	cum = [0.0]
	for i in range(1, len(dense) + 1):
		cum.append(cum[-1] + (dense[i % len(dense)] - dense[i - 1]).length)
	total = cum[-1]
	cnt = int(total / STEP)
	pts, j = [], 0
	for i in range(cnt):
		s = total * i / cnt
		while cum[j + 1] < s:
			j += 1
		a, b = dense[j], dense[(j + 1) % len(dense)]
		pts.append(a.lerp(b, (s - cum[j]) / max(cum[j + 1] - cum[j], 1e-6)))
	return pts, total


PTS, LENGTH = centerline()
N = len(PTS)
TAN = [(PTS[(i + 1) % N] - PTS[i - 1]).normalized() for i in range(N)]
RIGHT = [Vector((t.y, -t.x)) for t in TAN]  # rechts zur Fahrtrichtung


def curvature(i, span=6):
	a, b = TAN[i - span], TAN[(i + span) % N]
	ang = math.atan2(a.x * b.y - a.y * b.x, a.dot(b))
	return ang / (2 * span * STEP)  # >0 = Linkskurve


CURV = [curvature(i) for i in range(N)]


def off(i, d, z=0.0):
	p = PTS[i] + RIGHT[i] * d
	return Vector((p.x, p.y, z))


def new_obj(name, bm, mats):
	me = bpy.data.meshes.new(name)
	bm.to_mesh(me)
	bm.free()
	for m in mats:
		me.materials.append(MAT[m])
	o = bpy.data.objects.new(name, me)
	SC.collection.objects.link(o)
	return o


def ribbon(bm, d0, d1, z, idx_from=0, idx_to=None, mat_fn=None, closed=True, z1=None):
	"""Band zwischen Querversatz d0..d1. mat_fn(i) -> Material-Index je Segment."""
	idx_to = N if idx_to is None else idx_to
	z1 = z if z1 is None else z1
	rng = list(range(idx_from, idx_to + (1 if not closed else 0)))
	rows = [(bm.verts.new(off(i % N, d0, z)), bm.verts.new(off(i % N, d1, z1))) for i in rng]
	segs = len(rows) if closed else len(rows) - 1
	for k in range(segs):
		a, b = rows[k], rows[(k + 1) % len(rows)]
		f = bm.faces.new((a[0], a[1], b[1], b[0]) if d1 < d0 else (a[0], b[0], b[1], a[1]))
		f.material_index = mat_fn(rng[k]) if mat_fn else 0


# ---------- Bodenplatte + Auslauf ----------
def build_ground():
	bm = bmesh.new()
	bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=1)
	for v in bm.verts:
		v.co = Vector((27.5 + v.co.x * 72, 23.5 + v.co.y * 54, -0.02))
	o = new_obj("Ground", bm, ["Grass"])
	bm = bmesh.new()  # Kies-Auslauf außen an engen Kurven
	for i in range(N):
		if abs(CURV[i]) > 0.06:
			s = -1 if CURV[i] > 0 else 1  # außen
			a = [off(i, s * (HALF_W + CURB_W), 0.003), off(i, s * (RAIL_OFF - 0.3), 0.003)]
			b = [off((i + 1) % N, s * (HALF_W + CURB_W), 0.003), off((i + 1) % N, s * (RAIL_OFF - 0.3), 0.003)]
			vs = [bm.verts.new(p) for p in (a[0], a[1], b[1], b[0])]
			f = bm.faces.new(vs if s < 0 else vs[::-1])
	bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.01)
	r = new_obj("Runoff", bm, ["Runoff"])
	return [o, r]


# ---------- Fahrbahn, Linien, Curbs ----------
def build_road():
	bm = bmesh.new()
	ribbon(bm, -HALF_W, HALF_W, 0.0)
	road = new_obj("Road", bm, ["Asphalt"])
	bm = bmesh.new()  # weiße Randlinien
	ribbon(bm, -HALF_W, -HALF_W + 0.18, 0.006)
	ribbon(bm, HALF_W - 0.18, HALF_W, 0.006)
	lines = new_obj("RoadLines", bm, ["Line"])
	# Start/Ziel: Schachbrett 2 Reihen x 12
	bm = bmesh.new()
	cols, depth = 12, 0.5
	for r in range(2):
		for c in range(cols):
			if (r + c) % 2:
				continue
			d0 = -HALF_W + 2 * HALF_W * c / cols
			d1 = -HALF_W + 2 * HALF_W * (c + 1) / cols
			o0 = r * depth - depth
			o1 = o0 + depth
			vs = [bm.verts.new(Vector((PTS[0].x + o, PTS[0].y, 0.008)) + Vector((RIGHT[0].x, RIGHT[0].y, 0)) * d)
				for o, d in ((o0, d0), (o1, d0), (o1, d1), (o0, d1))]
			bm.faces.new(vs[::-1])
	checker = new_obj("StartLine", bm, ["Line"])
	# Startaufstellung: 8 Boxen versetzt hinter der Linie
	bm = bmesh.new()
	for g in range(8):
		back = 4.0 + g * 3.2
		lat = -2.2 if g % 2 == 0 else 2.2
		c = PTS[0] - TAN[0] * back + RIGHT[0] * lat
		for (a, b) in (((-0.8, 0.1), (0.8, 0.22)), ((-0.8, 0.1), (-0.68, 1.6)), ((0.68, 0.1), (0.8, 1.6))):
			vs = [bm.verts.new(Vector((p.x, p.y, 0.008))) for p in (
				c + RIGHT[0] * a[0] - TAN[0] * a[1], c + RIGHT[0] * b[0] - TAN[0] * a[1],
				c + RIGHT[0] * b[0] - TAN[0] * b[1], c + RIGHT[0] * a[0] - TAN[0] * b[1])]
			bm.faces.new(vs)
	grid = new_obj("GridBoxes", bm, ["Line"])
	for o in (checker, grid):
		for f in o.data.polygons:
			if f.normal.z < 0:
				f.flip()
	# Curbs: Kurven (|k| > Schwelle), rot/weiß je 1.5 m, leicht erhöht, nach außen abfallend
	bm = bmesh.new()
	run = int(2.0 / STEP)
	stripe = lambda i: (i // run) % 2
	in_curve = [abs(CURV[i]) > 0.045 for i in range(N)]
	for side in (-1, 1):
		i = 0
		while i < N:
			if not in_curve[i]:
				i += 1
				continue
			j = i
			while j < N and in_curve[j]:
				j += 1
			a, b = max(i - 4, 0), min(j + 4, N - 1)
			if side < 0:
				ribbon(bm, -HALF_W + CURB_IN, -HALF_W - CURB_W + CURB_IN, 0.07, a, b, stripe, False, 0.012)
			else:
				ribbon(bm, HALF_W - CURB_IN, HALF_W + CURB_W - CURB_IN, 0.07, a, b, stripe, False, 0.012)
			i = j
	curbs = new_obj("Curbs", bm, ["CurbRed", "CurbWhite"])
	for f in curbs.data.polygons:
		if f.normal.z < 0:
			f.flip()
	for o in (road, lines):
		for f in o.data.polygons:
			if f.normal.z < 0:
				f.flip()
	return [road, lines, checker, grid, curbs]


# ---------- Leitplanken (Armco) + Reifenstapel ----------
def offset_line(d):
	"""Versatzlinie ohne Selbstüberschneidung (innen glätten, wenn Radius < Versatz)."""
	pts = [off(i, d) for i in range(N)]
	for _ in range(30):
		bad = False
		for i in range(N):
			p = Vector((pts[i].x, pts[i].y))
			# zu nah an der Mittellinie? -> auf Mindestabstand schieben
			for k in range(-40, 41, 2):
				q = PTS[(i + k) % N]
				if (p - q).length < abs(d) - 0.05:
					p = q + (p - q).normalized() * abs(d)
					bad = True
			pts[i] = Vector((p.x, p.y, 0))
		if not bad:
			break
	# Glätten + ausdünnen (1 m)
	out = []
	for i in range(0, N, 2):
		acc = Vector()
		for k in range(-2, 3):
			acc += pts[(i + k) % N]
		out.append(acc / 5)
	return out


def pit_gap(p):
	"""Lücke in der Außen-Leitplanke: Boxengassen-Anbindung zur Heim-Garage (Godot x 9.2..14.8, z > 20)."""
	return 8.6 < p.x < 15.4 and p.y < -20.0


def build_rails():
	bm = bmesh.new()
	for d in (-RAIL_OFF, RAIL_OFF):
		ln = offset_line(d)
		m = len(ln)
		for h0, h1 in ((0.32, 0.52), (0.58, 0.72)):
			rows = [(bm.verts.new((p.x, p.y, h0)), bm.verts.new((p.x, p.y, h1))) for p in ln]
			for k in range(m):
				if pit_gap(ln[k]) or pit_gap(ln[(k + 1) % m]):
					continue
				a, b = rows[k], rows[(k + 1) % m]
				bm.faces.new((a[0], b[0], b[1], a[1]))
	rail = new_obj("Guardrail", bm, ["Rail"])
	sol = rail.modifiers.new("Solid", "SOLIDIFY")
	sol.thickness, sol.offset = 0.05, 0.0
	bm = bmesh.new()
	for d in (-RAIL_OFF, RAIL_OFF):
		ln = offset_line(d)
		for k in range(0, len(ln), 3):
			p = ln[k]
			if pit_gap(p):
				continue
			bmesh.ops.create_cube(bm, size=1, matrix=__import__("mathutils").Matrix.Translation((p.x, p.y, 0.36))
				@ __import__("mathutils").Matrix.Diagonal((0.1, 0.1, 0.72, 1)))
	posts = new_obj("RailPosts", bm, ["Post"])
	# Reifenstapel an der Außenseite der engsten Kurven
	bm = bmesh.new()
	for i in range(0, N, 3):
		if abs(CURV[i]) > 0.09:
			s = -1 if CURV[i] > 0 else 1
			p = off(i, s * (RAIL_OFF - 0.45))
			for h in range(2):
				bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.3, radius2=0.3, depth=0.22,
					matrix=__import__("mathutils").Matrix.Translation((p.x, p.y, 0.12 + h * 0.23)))
	tires = new_obj("TireStacks", bm, ["Tire"])
	return [rail, posts, tires]


# ---------- Start/Ziel-Bogen ----------
def build_arch():
	from mathutils import Matrix
	bm = bmesh.new()
	ang = math.atan2(TAN[0].y, TAN[0].x)
	rot = Matrix.Rotation(ang, 4, "Z")
	base = Matrix.Translation((PTS[0].x, PTS[0].y, 0)) @ rot
	span = HALF_W + 1.6
	for s in (-1, 1):
		bmesh.ops.create_cube(bm, size=1, matrix=base @ Matrix.Translation((0, s * span, 2.2)) @ Matrix.Diagonal((0.7, 0.7, 4.4, 1)))
	bmesh.ops.create_cube(bm, size=1, matrix=base @ Matrix.Translation((0, 0, 4.7)) @ Matrix.Diagonal((0.8, 2 * span + 0.7, 1.1, 1)))
	arch = new_obj("StartArch", bm, ["ArchBlue"])
	bev = arch.modifiers.new("Bevel", "BEVEL")
	bev.width, bev.segments = 0.08, 2
	# Schachbrett-Banner beidseitig
	bm = bmesh.new()
	cols, rows = 16, 2
	w, h = 2 * span - 0.4, 0.8
	for side in (-1, 1):
		for r in range(rows):
			for c in range(cols):
				if (r + c) % 2:
					continue
				y0 = -w / 2 + w * c / cols
				z0 = 4.3 + h * r / rows
				x = side * 0.41
				q = [(x, y0, z0), (x, y0 + w / cols, z0), (x, y0 + w / cols, z0 + h / rows), (x, y0, z0 + h / rows)]
				vs = [bm.verts.new(base @ Vector(v)) for v in q]
				bm.faces.new(vs if side > 0 else vs[::-1])
	flag = new_obj("StartArchChecker", bm, ["Checker"])
	return [arch, flag]


# ---------- Ideallinie (minimale Krümmung), Reifenspuren, Bremspunkt-Schilder ----------
def racing_line():
	px, py = [p.x for p in PTS], [p.y for p in PTS]
	rx, ry = [r.x for r in RIGHT], [r.y for r in RIGHT]
	h = [0.0] * N
	for stride in (24, 12, 6, 3, 1):
		for _ in range(250):
			for i in range(N):
				# biharmonisch: 2. Ableitung glätten -> minimale Krümmung (außen-innen-außen)
				q = [(i + k * stride) % N for k in (-2, -1, 1, 2)]
				X = [px[j] + rx[j] * h[j] for j in q]
				Y = [py[j] + ry[j] * h[j] for j in q]
				tx = (4 * (X[1] + X[2]) - X[0] - X[3]) / 6 - px[i]
				ty = (4 * (Y[1] + Y[2]) - Y[0] - Y[3]) / 6 - py[i]
				h[i] = max(-IDEAL_LIM, min(IDEAL_LIM, tx * rx[i] + ty * ry[i]))
	return h


IDEAL = racing_line()


def build_tire_marks():
	"""Gummi-Abrieb auf der Ideallinie: 2 Radspuren, in Brems-/Kurvenzonen dunkler und breiter."""
	bm = bmesh.new()
	zone = [max(abs(CURV[(i + k) % N]) for k in range(-6, 40, 3)) for i in range(N)]
	for wheel in (-0.55, 0.55):
		rows = []
		for i in range(N):
			w = 0.14 + min(zone[i] * 2.5, 0.16)
			c = IDEAL[i] + wheel
			rows.append((bm.verts.new(off(i, c - w, 0.004)), bm.verts.new(off(i, c + w, 0.004))))
		for i in range(N):
			a, b = rows[i], rows[(i + 1) % N]
			f = bm.faces.new((a[0], b[0], b[1], a[1]))
			f.material_index = 0 if zone[i] > 0.035 else 1
	o = new_obj("TireMarks", bm, ["Rubber", "RubberLight"])
	for f in o.data.polygons:
		if f.normal.z < 0:
			f.flip()
	return o


def build_brake_boards():
	"""Bremspunkt-Schilder (75/50/25 m) außen vor jeder Kurve, zum anfahrenden Fahrer gedreht."""
	from mathutils import Matrix
	bm, txt = bmesh.new(), bmesh.new()
	dg = bpy.context.evaluated_depsgraph_get()
	entries, i = [], 0
	strong = [abs(CURV[k]) > 0.05 for k in range(N)]
	for k in range(N):
		if strong[k] and not strong[k - 1] and not any(strong[(k - j) % N] for j in range(2, 50)):
			entries.append(k)
	for e in entries:
		s = 1 if CURV[e] > 0 else -1  # Linkskurve -> Schild rechts (außen)
		for dist in (75, 50, 25):
			k = (e - int(dist / STEP)) % N
			if any(abs(CURV[(k + j) % N]) > 0.04 for j in range(0, int(dist / STEP) - 6, 2)):
				continue
			t, r = TAN[k], RIGHT[k]
			base = off(k, s * (HALF_W + 2.0))
			M = Matrix(((r.x, 0, -t.x, base.x), (r.y, 0, -t.y, base.y), (0, 1, 0, 0), (0, 0, 0, 1)))
			bmesh.ops.create_cube(bm, size=1, matrix=M @ Matrix.Translation((0, 0.55, 0.06)) @ Matrix.Diagonal((0.08, 1.1, 0.08, 1)))
			bmesh.ops.create_cube(bm, size=1, matrix=M @ Matrix.Translation((0, 1.35, 0)) @ Matrix.Diagonal((1.0, 0.7, 0.06, 1)))
			bmesh.ops.create_cube(bm, size=1, matrix=M @ Matrix.Translation((0, 1.35, 0.035)) @ Matrix.Diagonal((0.86, 0.56, 0.01, 1)))
			cu = bpy.data.curves.new("BB", "FONT")
			cu.body, cu.align_x, cu.align_y, cu.size, cu.extrude = str(dist), "CENTER", "CENTER", 0.42, 0.006
			ob = bpy.data.objects.new("BB", cu)
			SC.collection.objects.link(ob)
			dg.update()
			me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
			me.transform(M @ Matrix.Translation((0, 1.33, 0.042)))
			txt.from_mesh(me)
			bpy.data.objects.remove(ob)
	boards = new_obj("BrakeBoards", bm, ["CurbWhite", "CurbRed"])
	# Material: Pfosten/Rahmen rot (1), Tafel weiß (0) -> je Würfel 6 Flächen in Reihenfolge Pfosten, Rahmen, Tafel
	for f in boards.data.polygons:
		f.material_index = 0 if (f.index // 6) % 3 == 2 else 1
	text = new_obj("BrakeBoardText", txt, ["Checker"])
	return [boards, text]


objs = build_ground() + build_road() + build_rails() + build_arch() + [build_tire_marks()] + build_brake_boards()
root = bpy.data.objects.new("KartTrackTest", None)
SC.collection.objects.link(root)
for o in objs:
	o.parent = root

os.makedirs(OUT, exist_ok=True)
bpy.ops.object.select_all(action="DESELECT")
for o in [root] + objs:
	o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "kart_track_test.glb"), export_format="GLB", use_selection=True,
	export_apply=True, export_yup=True, export_cameras=False, export_lights=False)

# Mittellinie für Godot-Path3D (Godot-Koordinaten, jede 2. Probe = 1 m)
cl = {"length": round(LENGTH, 3), "half_width": HALF_W, "closed": True,
	"points": [[round(p.x, 3), 0.0, round(-p.y, 3)] for p in PTS[::2]],
	"ideal": [round(h, 2) for h in IDEAL[::2]]}
with open(os.path.join(OUT, "kart_track_test_centerline.json"), "w") as f:
	json.dump(cl, f, separators=(",", ":"))
mn = min(abs(1 / k) for k in CURV if abs(k) > 1e-4)
print(f"TRACK length={LENGTH:.1f}m points={len(cl['points'])} min_radius={mn:.1f}m")

if RENDER:
	os.makedirs(RENDER, exist_ok=True)
	w = bpy.data.worlds.new("W"); SC.world = w; w.use_nodes = True
	w.node_tree.nodes["Background"].inputs[0].default_value = (1.0, 0.82, 0.62, 1)
	w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
	sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
	sun.data.energy, sun.data.color, sun.data.angle = 3.5, (1.0, 0.85, 0.65), math.radians(8)
	sun.rotation_euler = (math.radians(50), 0, math.radians(-140))
	SC.collection.objects.link(sun)
	cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
	SC.collection.objects.link(cam); SC.camera = cam
	SC.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in
		bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "CYCLES"
	if SC.render.engine == "CYCLES":
		SC.cycles.samples, SC.cycles.use_denoising = 24, True
	SC.render.resolution_x, SC.render.resolution_y = 1280, 720
	SC.view_settings.view_transform = "AgX"

	def shot(name, loc, target, lens=35):
		cam.data.lens = lens
		cam.location = loc
		cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
		SC.render.filepath = os.path.join(RENDER, name)
		bpy.ops.render.render(write_still=True)

	shot("track_overview.png", (0, -62, 58), (0, -2, 0), 30)
	p0 = PTS[0]
	shot("track_startarch.png", (p0.x - 16, p0.y - 8, 4), (p0.x, p0.y, 2), 30)
