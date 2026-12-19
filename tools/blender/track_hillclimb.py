# Region 2 Gebirgspass: Schotter-Bergrennen (Point-to-Point Bergdorf -> Gipfel), 10,4 m breite Serpentinen mit 6 Haarnadeln,
# Stützmauern, Holzbrücken über eine Schlucht, Felshänge, Leitplanken, Zuschauer hinter Absperrband, Campingbusse,
# dichter Nadelwald, Bergdorf (Chalets, Kapelle, Brunnen) und großer Gitter-Zielbogen am Gipfel.
# Headless: python3 tools/blender/track_hillclimb.py [-- out_dir [render_dir]]
# Blender XY = Boden (+Y = Richtung Gipfel = Godot -Z). Mittellinie -> *_centerline.json in Godot-Koordinaten (region-lokal).
import sys, os, json, random
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mm_lib import *
import world_layout as W

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "assets/models/tracks/hillclimb"
RENDER = argv[1] if len(argv) > 1 else ""
random.seed(7)
rng = np.random.default_rng(7)

HW = 5.2             # halbe Fahrbahnbreite (10,4 m)
R_PIN = 11.0         # Haarnadel-Radius (Mittellinie)
XW, XE = -105.0, 105.0
GRADE = 0.088        # Steigung auf den Geraden, Haarnadeln flacher
FLAT = 40.0          # flache Startzone (Startaufstellung)
X0, X1, Y0, Y1 = -205.0, 205.0, -40.0, 262.0   # Region (Blender-lokal)
VILLAGE = (-150.0, -40.0, -40.0, 4.0)           # Bergdorf (eben)
for n, c, r in (("Gravel", (0.60, 0.46, 0.32), 0.95), ("Ruts", (0.45, 0.34, 0.24), 0.95), ("Grass", (0.24, 0.44, 0.13), 1.0),
		("Rock", (0.43, 0.40, 0.37), 0.9), ("RockDark", (0.33, 0.30, 0.28), 0.9), ("Snow", (0.95, 0.95, 0.97), 0.6), ("Pine", (0.15, 0.34, 0.21), 0.9),
		("PineDark", (0.10, 0.26, 0.17), 0.9), ("Bark", (0.36, 0.25, 0.17), 0.9), ("Rail", (0.80, 0.82, 0.84), 0.35),
		("Post", (0.25, 0.25, 0.27), 0.6), ("Banner", (0.93, 0.33, 0.08), 0.5), ("Check", (0.08, 0.08, 0.09), 0.6),
		("White", (0.96, 0.96, 0.94), 0.6), ("Skin", (0.93, 0.74, 0.60), 0.6), ("Stone", (0.62, 0.58, 0.52), 0.9),
		("StoneCap", (0.72, 0.69, 0.64), 0.85), ("Wood", (0.52, 0.34, 0.19), 0.85), ("Plank", (0.62, 0.45, 0.28), 0.9),
		("Water", (0.22, 0.48, 0.62), 0.15), ("TapeRed", (0.90, 0.10, 0.08), 0.5), ("Plaster", (0.94, 0.91, 0.84), 0.8),
		("Roof", (0.45, 0.17, 0.11), 0.7), ("Glass", (0.10, 0.14, 0.18), 0.2), ("Tire", (0.06, 0.06, 0.065), 0.85),
		("Steel", (0.30, 0.31, 0.34), 0.4), ("Canvas", (0.95, 0.62, 0.15), 0.7)):
	mat(n, c, r)
CROWD = ["Crowd%d" % i for i in range(6)]
for n, c in zip(CROWD, ((0.85, 0.20, 0.15), (0.15, 0.40, 0.80), (0.97, 0.78, 0.15), (0.20, 0.60, 0.35), (0.95, 0.95, 0.92), (0.55, 0.25, 0.65))):
	mat(n, c, 0.7)
VAN = [("VanA", (0.30, 0.62, 0.72)), ("VanB", (0.95, 0.55, 0.15)), ("VanC", (0.55, 0.70, 0.35)), ("VanD", (0.85, 0.25, 0.22))]
for n, c in VAN:
	mat(n, c, 0.45)


def sstep(a, b, x):
	t = np.clip((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)


# ---------- Mittellinie: Startgerade, 6 Haarnadeln, Gipfelkurve ----------
def centerline(step=0.5):
	pts, pin = [], []

	def leg(x0, y0, x1, y1, wig, ph):
		n = max(2, int(abs(x1 - x0) / step))
		for t in np.linspace(0, 1, n, endpoint=False):
			y = y0 + (y1 - y0) * (3 * t * t - 2 * t ** 3) + wig * math.sin(math.pi * t) ** 2 * math.sin(2 * math.pi * t * 1.5 + ph)
			pts.append((x0 + (x1 - x0) * t, y))
			pin.append(False)

	def hairpin(cx, cy, east):
		a0, a1 = (-math.pi / 2, math.pi / 2) if east else (-math.pi / 2, -3 * math.pi / 2)
		n = int(math.pi * R_PIN / step)
		for a in np.linspace(a0, a1, n, endpoint=False):
			pts.append((cx + R_PIN * math.cos(a), cy + R_PIN * math.sin(a)))
			pin.append(True)

	# y je Bein an West-/Ost-Ende: Haarnadel-Ende 2R, offenes Ende 40 m Abstand -> gleichmäßiger Hang
	yw, ye = 10.0, 30.0
	leg(-80, yw, XE, ye, 3.0, 0.0)
	for i in range(6):
		east = i % 2 == 0
		if east:
			hairpin(XE, ye + R_PIN, True)
			ye += 2 * R_PIN
			yw += 40.0
			leg(XE, ye, XW, yw, 4.0, 1.1 * i)
		else:
			hairpin(XW, yw + R_PIN, False)
			yw += 2 * R_PIN
			ye += 40.0
			x_end = 0.0 if i == 5 else XE
			leg(XW, yw, x_end, ye if i < 5 else yw + 6.0, 4.0 if i < 5 else 2.0, 0.7 * i)
	# Gipfel: sanfte Linkskurve auf das Plateau, Zielbogen, Auslauf
	y = pts[-1][1]
	for a in np.linspace(-math.pi / 2, 0, int(math.pi / 2 * 16 / step), endpoint=False):
		pts.append((0 + 16 * math.cos(a), y + 16 + 16 * math.sin(a)))
		pin.append(False)
	for t in np.linspace(0, 1, int(26 / step)):
		pts.append((16.0, y + 16 + 26 * t))
		pin.append(False)
	p = np.array(pts)
	seg = np.linalg.norm(np.diff(p, axis=0), axis=1)
	s = np.concatenate([[0], np.cumsum(seg)])
	g = np.where(np.array(pin), GRADE * 0.55, GRADE) * sstep(FLAT - 5, FLAT + 25, s) * (1 - sstep(s[-1] - 40, s[-1] - 22, s))
	h = np.concatenate([[0], np.cumsum(g[1:] * seg)])
	return p, s, h, np.array(pin)


P, S, H, PIN = centerline()
LENGTH = float(S[-1])
DIR = np.gradient(P, axis=0)
DIR /= np.linalg.norm(DIR, axis=1)[:, None]
NRM = np.stack([DIR[:, 1], -DIR[:, 0]], 1)  # rechts in Fahrtrichtung
HMAX = float(H[-1])
ROAD_L = np.array([(x - W.MOUNTAIN[0], W.MOUNTAIN[1] - z) for x, z in W.catmull(W.ROAD_CTRL, 2.0)])
ROAD_L = ROAD_L[(ROAD_L[:, 0] > X0 - 20) & (ROAD_L[:, 1] > Y0 - 20)]
# Höhe je y (Mittel über die Beine) -> Bergmassiv außerhalb der Serpentinen
_YB = np.linspace(Y0, Y1, 60)
_HB = np.array([H[np.abs(P[:, 1] - y) < 14].mean() if np.any(np.abs(P[:, 1] - y) < 14) else np.nan for y in _YB])
_HB = np.interp(_YB, _YB[~np.isnan(_HB)], _HB[~np.isnan(_HB)])
_HB = np.maximum.accumulate(_HB)
PEAKS = [(-55, 236, 38, 62), (62, 242, 44, 74), (150, 214, 40, 40), (-150, 212, 42, 46), (178, 120, 38, 24), (-178, 125, 40, 28), (8, 252, 30, 52)]
# Schlucht: von oben durch die Beine 2-4 (Holzbrücken), unten als Bach ins Tal
GORGE_Y = (22.0, 150.0)


def gorge_x(y):
	return 64.0 + 6.0 * np.sin(np.asarray(y) * 0.06)


def gorge_depth(y):
	y = np.asarray(y)
	return 30.0 * sstep(36, 52, y) * (1 - sstep(118, 146, y))


def natural(q):
	"""Bergfläche ohne Fahrbahnband: Serpentinen-Fläche (glatt), Massiv, Gipfel, Felsrauschen, Schlucht."""
	x, y = q[:, 0], q[:, 1]
	out = np.empty(len(q))
	near_i = np.empty(len(q), int)
	for a in range(0, len(q), 1500):
		qq = q[a:a + 1500]
		d = np.linalg.norm(qq[:, None, :] - P[None, ::3, :], axis=2)
		dmin = d.min(1)
		near_i[a:a + 1500] = d.argmin(1) * 3
		w = np.exp(-(d / 9.0) ** 2) + 1e-12
		ht = (w @ H[::3]) / w.sum(1)
		xx, yy = x[a:a + 1500], y[a:a + 1500]
		mass = np.interp(yy, _YB, _HB) * (1 - sstep(125, 200, np.abs(xx))) * (1 - sstep(-10, -38, yy) * 0)
		mass = mass + 34 * sstep(170, 250, yy) * (1 - sstep(140, 200, np.abs(xx)))
		for px, py, r, ph in PEAKS:
			mass = mass + ph * np.exp(-((xx - px) ** 2 + (yy - py) ** 2) / (2 * r * r))
		wt = 1 - sstep(10, 34, dmin)
		h = ht * wt + mass * (1 - wt)
		rough = (np.sin(xx * 0.21) * np.cos(yy * 0.17) + 0.6 * np.sin(xx * 0.53 + yy * 0.41) + 0.35 * np.sin(xx * 1.1 - yy * 0.9))
		h = h + rough * (1.0 + h * 0.025) * sstep(HW + 3, HW + 12, dmin)
		gd = gorge_depth(yy) * np.exp(-((xx - gorge_x(yy)) / 8.5) ** 2)
		h = h - gd
		out[a:a + 1500] = h
	return out, near_i


def height(q, with_band=True):
	"""Gelände: Fahrbahn exakt (außer Brücken), Bergdorf/Hauptstraße eben, zum Rand der Region und zur Küste flach."""
	q = np.atleast_2d(np.asarray(q, float))
	m, ni = natural(q)
	if with_band:
		dn = np.linalg.norm(q - P[ni], axis=1)
		# genauer: nächster Punkt im Umfeld des groben Treffers
		for k in range(-3, 4):
			j = np.clip(ni + k, 0, len(P) - 1)
			dk = np.linalg.norm(q - P[j], axis=1)
			better = dk < dn
			ni, dn = np.where(better, j, ni), np.where(better, dk, dn)
		band = (1 - sstep(HW + 1.0, HW + 2.4, dn)) * (~BRIDGE[ni])
		m = m + (H[ni] - 0.05 - m) * band
	x, y = q[:, 0], q[:, 1]
	edge = np.array([W.island_d(a + W.MOUNTAIN[0], -b + W.MOUNTAIN[1]) for a, b in q])
	dr = np.min(np.linalg.norm(q[:, None, :] - ROAD_L[None, :, :], axis=2), axis=1)
	vx = np.maximum(np.maximum(VILLAGE[0] - x, x - VILLAGE[2]), 0)
	vy = np.maximum(np.maximum(VILLAGE[1] - y, y - VILLAGE[3]), 0)
	flat = sstep(W.ROAD_HW + 1.0, W.ROAD_HW + 10.0, dr) * sstep(0.0, 14.0, np.hypot(vx, vy))
	rim = sstep(0, 22, X1 - np.abs(x)) * sstep(0, 14, y - Y0)
	return np.maximum(m, 0.0) * flat * rim * sstep(1.0, 9.0, -edge)


def on_land(x, y, margin=6.0, pad=-1.0):
	"""Blender-lokal (Bergregion) -> Welt; True = auf der Insel und (pad >= 0) nicht auf Hauptstraße/Vorplätzen."""
	wx, wz = x + W.MOUNTAIN[0], -y + W.MOUNTAIN[1]
	return W.island_d(wx, wz) < -margin and (pad < 0 or not W.keep_out(wx, wz, pad))


def H1(x, y):
	return float(height(np.array([[x, y]]))[0])


def G(x, y, z):
	"""Blender -> Godot-Koordinaten."""
	return [round(float(x), 3), round(float(z), 3), round(float(-y), 3)]


# Brücken: Fahrbahn > 3 m über der Schlucht, je Seite 5 m Auflager
_nat_c, _ = natural(P)
BRIDGE = (H - _nat_c) > 3.0
BRIDGE = np.convolve(BRIDGE.astype(float), np.ones(21), "same") > 0
SPANS = []
_i = 0
while _i < len(P):
	if BRIDGE[_i]:
		_j = _i
		while _j + 1 < len(P) and BRIDGE[_j + 1]:
			_j += 1
		SPANS.append((_i, _j))
		_i = _j + 1
	else:
		_i += 1


# ---------- Terrain ----------
def build_terrain(step=1.4):
	xs = np.arange(X0, X1 + 0.01, step)
	ys = np.arange(Y0, Y1 + 0.01, step)
	gx, gy = np.meshgrid(xs, ys)
	q = np.stack([gx.ravel(), gy.ravel()], 1)
	hz = height(q)
	verts = [(x, y, z) for (x, y), z in zip(q, hz)]
	nx = len(xs)
	faces = []
	for j in range(len(ys) - 1):
		for i in range(nx - 1):
			if on_land(xs[i] + step / 2, ys[j] + step / 2, 3.0):
				a = j * nx + i
				faces.append((a, a + 1, a + nx + 1, a + nx))
	o = mesh_from("Terrain", verts, faces, "Grass", 40)
	# Weiche Vertex-Farben (Almwiese hell/dunkel, Waldboden, höher gelblich-trocken); Fels/Schnee per Pixel im Godot-Shader
	x, y = q[:, 0], q[:, 1]
	n1 = np.sin(x * 0.021 + np.sin(y * 0.017) * 1.6) * np.cos(y * 0.023 - 0.5)
	n2 = np.sin((x - y) * 0.061 + 1.3) * np.cos((x + y) * 0.047)
	t = lambda a, b, v: np.clip((v - a) / (b - a), 0, 1)[:, None]
	col = np.array([0.22, 0.48, 0.10]) + (np.array([0.42, 0.62, 0.15]) - np.array([0.22, 0.48, 0.10])) * t(-0.2, 0.9, n1 + 0.3 * n2)
	col = col + (np.array([0.12, 0.32, 0.09]) - col) * t(0.2, 0.9, -n1 - 0.5 * n2) * 0.6
	col = col + (np.array([0.55, 0.56, 0.26]) - col) * t(HMAX - 20, HMAX + 25, hz + 8 * n2) * 0.7
	me = o.data
	me.materials.clear()
	tm = bpy.data.materials.get("TerrainBlend") or bpy.data.materials.new("TerrainBlend")
	tm.use_nodes = True
	vc = tm.node_tree.nodes.new("ShaderNodeVertexColor")
	vc.layer_name = "Col"
	tm.node_tree.links.new(vc.outputs["Color"], tm.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
	me.materials.append(tm)
	ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
	rgba = np.ones((len(verts), 4), dtype=np.float32)
	rgba[:, :3] = col
	ca.data.foreach_set("color", rgba.ravel())
	return o, q, hz


# ---------- Fahrbahn (Schotter, Brückenbohlen) + Fahrspuren ----------
def build_road():
	verts, faces = [], []
	for i in range(len(P)):
		for side in (-1, 1):
			x, y = P[i] + NRM[i] * side * HW
			verts.append((x, y, H[i] + 0.06))
	for i in range(len(P) - 1):
		a = 2 * i
		faces.append((a, a + 2, a + 3, a + 1))
	o = mesh_from("Road", verts, faces, "Gravel", 30)
	o.data.materials.append(mat("Plank"))
	for k, f in enumerate(o.data.polygons):
		f.material_index = 1 if BRIDGE[k] and BRIDGE[k + 1] else 0
	acc = Acc()
	for c in (-1.7, 1.7):
		run = [i for i in range(0, len(P), 2)]
		L = [(*(P[i] + NRM[i] * (c - 0.45)), H[i] + 0.075) for i in run]
		R = [(*(P[i] + NRM[i] * (c + 0.45)), H[i] + 0.075) for i in run]
		acc.quad_strip(L, R, "Ruts")
	return o, acc.finish("GravelRuts")


def runs(mask):
	out, cur = [], []
	for k, v in enumerate(mask):
		if v:
			cur.append(k)
		elif cur:
			out.append(cur)
			cur = []
	if cur:
		out.append(cur)
	return [r for r in out if len(r) > 1]


# ---------- Stützmauern, Leitplanken ----------
IDX = np.arange(0, len(P), 4)


def side_ground(side, off):
	q = P[IDX] + NRM[IDX] * side * off
	return height(q, with_band=False)


def build_walls_rails():
	walls, rails = Acc(), Acc()
	stats = [0, 0]
	for side in (-1, 1):
		g = np.maximum(side_ground(side, HW + 2.8), np.minimum(side_ground(side, HW + 5.5), H[IDX] + 4.0))
		gv = side_ground(side, HW + 5.5)
		g = np.where(gv < H[IDX], np.minimum(side_ground(side, HW + 2.8), gv), g)
		h = H[IDX]
		br = BRIDGE[IDX]
		late = S[IDX] > 6
		# Stützmauer: Gelände > 1.2 m über/unter der Fahrbahn
		for r in runs((np.abs(g - h) > 1.2) & ~br & late):
			off = HW + 1.45
			top = [min(g[k] + 0.25, h[k] + 4.2) if g[k] > h[k] else h[k] + 0.45 for k in r]
			bot = [min(h[k], g[k]) - 0.6 for k in r]
			pi = [IDX[k] for k in r]
			for o2 in (off - 0.4, off + 0.4):
				walls.quad_strip([(*(P[i] + NRM[i] * side * o2), b) for i, b in zip(pi, bot)], [(*(P[i] + NRM[i] * side * o2), t) for i, t in zip(pi, top)], "Stone", True)
			walls.quad_strip([(*(P[i] + NRM[i] * side * (off - 0.5)), t + 0.12) for i, t in zip(pi, top)],
				[(*(P[i] + NRM[i] * side * (off + 0.5)), t + 0.12) for i, t in zip(pi, top)], "StoneCap", True)
			for i, t in zip(pi, top):
				walls.quad_strip([(*(P[i] + NRM[i] * side * (off - 0.5)), t), (*(P[i] + NRM[i] * side * (off + 0.5)), t)],
					[(*(P[i] + NRM[i] * side * (off - 0.5)), t + 0.12), (*(P[i] + NRM[i] * side * (off + 0.5)), t + 0.12)], "StoneCap", True)
			stats[0] += len(r) * 2
		# Leitplanke talseitig
		for r in runs((g < h - 0.6) & ~br & late):
			pi = [IDX[k] for k in r]
			off = HW + 0.55
			for z0, z1 in ((0.42, 0.58), (0.58, 0.74)):
				rails.quad_strip([(*(P[i] + NRM[i] * side * off), H[i] + z0) for i in pi], [(*(P[i] + NRM[i] * side * (off + (0.07 if z1 > 0.6 else 0.0))), H[i] + z1) for i in pi], "Rail", True)
			for i in pi[::2]:
				c = P[i] + NRM[i] * side * (off + 0.12)
				rails.box((c[0], c[1], H[i] + 0.25), (0.12, 0.12, 0.9), "Post", math.atan2(DIR[i, 1], DIR[i, 0]))
			stats[1] += len(r) * 2
	print("walls %.0f m, rails %.0f m" % tuple(stats))
	return walls.finish("RetainingWalls"), rails.finish("Guardrails")


# ---------- Holzbrücken über die Schlucht ----------
def build_bridges():
	acc = Acc()
	for a, b in SPANS:
		idx = list(range(a, b + 1, 2))
		# Tragwerk unter den Bohlen + Seitenbalken
		for side in (-1, 1):
			acc.quad_strip([(*(P[i] + NRM[i] * side * (HW + 0.1)), H[i] - 0.7) for i in idx], [(*(P[i] + NRM[i] * side * (HW + 0.1)), H[i] + 0.12) for i in idx], "Wood", True)
		acc.quad_strip([(*(P[i] - NRM[i] * (HW + 0.1)), H[i] - 0.7) for i in idx], [(*(P[i] + NRM[i] * (HW + 0.1)), H[i] - 0.7) for i in idx], "Wood", True)
		# Geländer: Pfosten + 2 Holme
		for side in (-1, 1):
			off = HW + 0.25
			for z0 in (0.55, 1.05):
				acc.quad_strip([(*(P[i] + NRM[i] * side * off), H[i] + z0) for i in idx], [(*(P[i] + NRM[i] * side * off), H[i] + z0 + 0.16) for i in idx], "Wood", True)
			for i in idx[::4]:
				c = P[i] + NRM[i] * side * off
				acc.box((c[0], c[1], H[i] + 0.6), (0.18, 0.18, 1.25), "Wood", math.atan2(DIR[i, 1], DIR[i, 0]))
		# Holzböcke (Trestles) bis zum Schluchtgrund, alle 5 m, mit Andreaskreuzen
		for i in range(a + 6, b - 5, 10):
			yaw = math.atan2(DIR[i, 1], DIR[i, 0])
			feet = []
			for o in (-HW + 0.6, -HW / 3, HW / 3, HW - 0.6):
				c = P[i] + NRM[i] * o
				gz = H1(*c) - 0.5
				if H[i] - gz < 1.0:
					continue
				acc.box((c[0], c[1], (gz + H[i] - 0.7) / 2), (0.32, 0.32, H[i] - 0.7 - gz), "Wood", yaw)
				feet.append((c, gz))
			for (c0, z0), (c1, z1) in zip(feet, feet[1:]):
				top = H[i] - 0.9
				lvl = max(z0, z1)
				z = top
				while z - 3.2 > lvl:
					for p0, p1 in (((c0, z), (c1, z - 3.2)), ((c0, z - 3.2), (c1, z))):
						u = Vector((*p1[0], p1[1])) - Vector((*p0[0], p0[1]))
						nn = u.cross(Vector((*DIR[i], 0))).normalized() * 0.1
						w = Vector((*DIR[i], 0)) * 0.08
						A, B = Vector((*p0[0], p0[1])), Vector((*p1[0], p1[1]))
						acc.hull([A + nn + w, A - nn + w, A + nn - w, A - nn - w, B + nn + w, B - nn + w, B + nn - w, B - nn - w], "Wood")
					z -= 3.2
		# Steinwiderlager an beiden Enden
		for i in (a, b):
			c = P[i]
			acc.box((c[0], c[1], H[i] - 2.0), (2.4, 2 * HW + 1.6, 4.0), "Stone", math.atan2(DIR[i, 1], DIR[i, 0]))
	return acc.finish("WoodBridges", bev=0.02)


def build_stream():
	ys = np.arange(-30.0, GORGE_Y[1] + 8, 2.0)
	xs = gorge_x(ys) + np.where(ys < 36, (36 - ys) * 0.35, 0)
	pts = []
	for x, y in zip(xs, ys):
		z = height(np.array([[x, y]]), with_band=False)[0]
		if not on_land(x, y, 4.0):
			continue
		pts.append((x, y, z))
	acc = Acc()
	L, R = [], []
	for k, (x, y, z) in enumerate(pts):
		a, b = pts[max(k - 1, 0)], pts[min(k + 1, len(pts) - 1)]
		d = np.array([b[0] - a[0], b[1] - a[1]])
		n = np.array([d[1], -d[0]]) / (np.linalg.norm(d) + 1e-9)
		hz = min(H1(x + n[0] * 1.4, y + n[1] * 1.4), H1(x - n[0] * 1.4, y - n[1] * 1.4), z)
		L.append((x - n[0] * 1.3, y - n[1] * 1.3, hz + 0.25))
		R.append((x + n[0] * 1.3, y + n[1] * 1.3, hz + 0.25))
	acc.quad_strip(L, R, "Water")
	return acc.finish("Stream")


# ---------- Deko-Verteilung ----------
def road_dist(q):
	return np.min(np.linalg.norm(q[:, None, :] - P[None, ::6, :], axis=2), axis=1)


def slope_ok(x, y, lim=0.35):
	e = 1.2
	h = height(np.array([[x - e, y], [x + e, y], [x, y - e], [x, y + e]]))
	return math.hypot(h[1] - h[0], h[3] - h[2]) / (2 * e) < lim


def in_village(x, y, pad=0.0):
	return VILLAGE[0] - pad <= x <= VILLAGE[2] + pad and VILLAGE[1] - pad <= y <= VILLAGE[3] + pad


def build_forest(n_max=1900):
	acc = Acc()
	pts = rng.uniform([X0 + 8, Y0 + 4], [X1 - 8, Y1 - 10], (14000, 2))
	d = road_dist(pts)
	hz = height(pts)
	n = 0
	for (x, y), dd, z in zip(pts, d, hz):
		if n >= n_max or dd < HW + 4.5 or z > HMAX + 14 or z < 0.3 or in_village(x, y, 4) or abs(x - gorge_x(y)) < 3.0:
			continue
		if not on_land(x, y, 8.0, 2.5) or not slope_ok(x, y, 0.85):
			continue
		if dd > 40 and rng.random() < 0.35:
			continue
		s = float(rng.uniform(0.8, 1.6)) * (1.15 if dd > 20 else 1.0)
		acc.hull([(x + 0.2 * s * math.cos(a), y + 0.2 * s * math.sin(a), z + hh) for a in np.linspace(0, 6.28, 6, endpoint=False) for hh in (-0.4, 1.5 * s)], "Bark")
		m = "Pine" if rng.random() < 0.55 else "PineDark"
		for t, (r, h2) in enumerate(((1.7, 2.4), (1.3, 2.2), (0.9, 2.0))):
			acc.hull([(x + r * s * math.cos(a), y + r * s * math.sin(a), z + (1.0 + t * 1.25) * s) for a in np.linspace(0, 6.28, 7, endpoint=False)]
				+ [(x, y, z + (1.0 + t * 1.25 + h2) * s)], m)
		n += 1
	print("pines", n)
	return acc.finish("PineForest", smooth_angle=10)


def build_rocks():
	"""Felsbrocken an Steilhängen und als Kanten an Einschnitten."""
	acc = Acc()
	pts = rng.uniform([X0 + 10, Y0 + 20], [X1 - 10, Y1 - 6], (9000, 2))
	d = road_dist(pts)
	k = 0
	for (x, y), dd in zip(pts, d):
		if k >= 700 or dd < HW + 3.0 or not on_land(x, y, 6.0, 2.5) or in_village(x, y, 6):
			continue
		if slope_ok(x, y, 0.75) and rng.random() < 0.85:
			continue
		z = H1(x, y)
		r = float(rng.uniform(0.8, 3.4))
		acc.hull([(x + rng.uniform(-r, r), y + rng.uniform(-r, r), z - 0.6 + rng.uniform(0, r * 1.3)) for _ in range(10)], "Rock")
		k += 1
	print("rocks", k)
	return acc.finish("Rocks", bev=0.05)


# ---------- Zuschauer hinter rot-weißem Absperrband ----------
def spectator_spots():
	"""(Index Mittellinie, Seite) je Gruppe: Haarnadel-Außenseite, Start, Brücken, Gipfel."""
	spots = []
	pins = runs(PIN)
	for r in pins:
		i = r[len(r) // 2]
		spots.append((i, -1 if P[i, 0] > 0 else 1))  # Außenseite (links in Fahrtrichtung = außen bei Rechtskehre)
		spots.append((r[0] - 30, 1 if P[i, 0] > 0 else -1))
	spots.append((int(np.searchsorted(S, FLAT + 12)), -1))
	spots.append((int(np.searchsorted(S, LENGTH - 30)), -1))
	spots.append((int(np.searchsorted(S, LENGTH - 34)), 1))
	for a, b in SPANS:
		spots.append((b + 20, 1))
	return spots


def build_spectators():
	objs, tape, groups = [], Acc(), []
	for g, (i, side) in enumerate(spectator_spots()):
		i = int(np.clip(i, 0, len(P) - 1))
		# Außenseite einer Haarnadel: Normale zeigt radial nach außen
		n = NRM[i] * side
		base = P[i] + n * (HW + 6.5)
		if not on_land(*base, 6.0) or abs(H1(*base) - H[i]) > 5.0:
			base = P[i] + n * (HW + 4.8)
		bz = H1(*base)
		parts = []
		for k in range(int(rng.integers(10, 16))):
			off = DIR[i] * rng.uniform(-5.5, 5.5) + n * rng.uniform(-0.8, 1.8)
			px, py = base + off
			pz = H1(px, py)
			hgt = rng.uniform(1.55, 1.88)
			c = random.choice(CROWD)
			parts.append(capsule(f"b{k}", (px, py, pz + 0.45), (px, py, pz + hgt - 0.45), 0.2, 0.22, c, 8))
			parts.append(blob(f"h{k}", (px, py, pz + hgt - 0.12), 0.14, "Skin", (1, 1, 1), 8, 5))
			if rng.random() < 0.3:  # Kamera / Arm hoch
				parts.append(box(f"cam{k}", (0.16, 0.1, 0.1), (px + n[0] * -0.2, py + n[1] * -0.2, pz + hgt + 0.05), "Check", 0.005))
		fx, fy = base + n * 2.2
		fz = H1(fx, fy)
		parts.append(tube("pole", (fx, fy, fz), (fx, fy, fz + 3.6), 0.03, "Post"))
		parts.append(box("flag", (0.02, 1.0, 0.6), (fx, fy - 0.52, fz + 3.25), random.choice(CROWD[:4]), 0.005))
		o = join(f"Spectators_{g}", parts, origin=(base[0], base[1], bz), smooth_angle=40)
		o.location = (base[0], base[1], bz)
		objs.append(o)
		groups.append((base, i, n))
		# Absperrband: Pfosten alle 2.5 m, Band in 0.5-m-Segmenten rot/weiß
		line = [P[i] + n * (HW + 3.0) + DIR[i] * t for t in np.linspace(-8, 8, 33)]
		zs = [H1(*p) for p in line]
		for k, (p, z) in enumerate(zip(line, zs)):
			if k % 5 == 0:
				tape.box((p[0], p[1], z + 0.5), (0.07, 0.07, 1.1), "White")
		for k in range(len(line) - 1):
			a, b = line[k], line[k + 1]
			tape.quad_strip([(a[0], a[1], zs[k] + 0.92), (b[0], b[1], zs[k + 1] + 0.92)], [(a[0], a[1], zs[k] + 1.0), (b[0], b[1], zs[k + 1] + 1.0)],
				"TapeRed" if k % 2 == 0 else "White", True)
	return objs, tape.finish("BarrierTape"), groups


def van(acc, x, y, yaw, col):
	z = H1(x, y)
	cs, sn = math.cos(yaw), math.sin(yaw)
	T = lambda u, v, w: (x + u * cs - v * sn, y + u * sn + v * cs, z + w)
	L, B = 4.8, 1.9
	acc.hull([T(u * L / 2 * k, v * B / 2, w) for u in (-1, 1) for v in (-1, 1) for (k, w) in ((1.0, 0.45), (1.0, 1.25), (0.94, 1.25))], col)
	acc.hull([T(u * L / 2 * k, v * B / 2 * 0.98, w) for u in (-1, 1) for v in (-1, 1) for (k, w) in ((0.97, 1.25), (0.92, 2.15), (0.78, 2.3))], "White")
	acc.hull([T(u * L / 2 * 0.93, v * B / 2 * 1.002, w) for u in (-1, 1) for v in (-1, 1) for w in (1.4, 1.85)], "Glass")
	acc.hull([T(L / 2 * 0.99 * u, v * B / 2 * 0.85, w) for u in (0.97, 1.003) for v in (-1, 1) for w in (1.35, 2.0)], "Glass")
	for u in (-1.55, 1.55):
		for v in (-1, 1):
			c = T(u, v * B / 2 * 0.92, 0.38)
			acc.hull([(c[0] + 0.36 * math.cos(a) * cs - v * 0.14 * sn * s, c[1] + 0.36 * math.cos(a) * sn + v * 0.14 * cs * s, c[2] + 0.36 * math.sin(a))
				for a in np.linspace(0, 6.28, 10, endpoint=False) for s in (-1, 1)], "Tire")
	# Markise + Campingtisch, 2 Stühle
	acc.hull([T(u, B / 2 + 0.05, 2.15) for u in (-1.6, 1.6)] + [T(u, B / 2 + 2.2, 1.85) for u in (-1.6, 1.6)] + [T(u, B / 2 + 0.05, 2.08) for u in (-1.6, 1.6)], "Canvas")
	for u in (-1.5, 1.5):
		acc.box(T(u, B / 2 + 2.15, 0.95), (0.05, 0.05, 1.9), "Steel", yaw)
	acc.box(T(0, B / 2 + 1.2, 0.7), (0.9, 0.6, 0.05), "White", yaw)
	for u in (-0.8, 0.8):
		acc.box(T(u, B / 2 + 1.25, 0.4), (0.45, 0.45, 0.06), random.choice(CROWD), yaw)
		acc.box(T(u, B / 2 + 1.47, 0.65), (0.45, 0.05, 0.5), random.choice(CROWD), yaw)


def build_campers(groups):
	acc = Acc()
	placed = []
	for base, i, n in groups:
		for tries in range(60):
			c = base + n * rng.uniform(5, 22) * (1 if tries % 3 else -0.6) + DIR[i] * rng.uniform(-22, 22)
			if not on_land(*c, 8.0, 3.0) or road_dist(c[None])[0] < HW + 5 or not slope_ok(*c, 0.32):
				continue
			if any(np.linalg.norm(c - p) < 7 for p in placed):
				continue
			van(acc, c[0], c[1], math.atan2(DIR[i, 1], DIR[i, 0]) + rng.uniform(-0.4, 0.4), random.choice(VAN)[0])
			placed.append(c)
			if len([p for p in placed if np.linalg.norm(p - base) < 40]) >= 2:
				break
	# Wiese am Bergdorf: Camping-Platz
	for k in range(5):
		c = np.array([-140.0 + k * 7.5, 2.0 + (k % 2) * 1.5])
		van(acc, c[0], c[1], -math.pi / 2 + rng.uniform(-0.2, 0.2), VAN[k % 4][0])
		placed.append(c)
	print("campers", len(placed))
	return acc.finish("Campers", bev=0.03)


# ---------- Bergdorf: Chalets, Kapelle, Brunnen ----------
def chalet(acc, x, y, yaw, w=7.0, d=9.0):
	z = H1(x, y)
	cs, sn = math.cos(yaw), math.sin(yaw)
	T = lambda u, v, h: (x + u * cs - v * sn, y + u * sn + v * cs, z + h)
	acc.hull([T(u * w / 2, v * d / 2, h) for u in (-1, 1) for v in (-1, 1) for h in (-0.5, 3.0)], "Plaster")
	acc.hull([T(u * w / 2, v * d / 2, h) for u in (-1, 1) for v in (-1, 1) for h in (3.0, 5.4)], "Wood")
	acc.hull([T(u * (w / 2 + 0.9), v * (d / 2 + 0.9), 5.3) for u in (-1, 1) for v in (-1, 1)] + [T(0, v * (d / 2 + 0.9), 8.0) for v in (-1, 1)]
		+ [T(u * (w / 2 + 0.9), v * (d / 2 + 0.9), 5.6) for u in (-1, 1) for v in (-1, 1)], "Roof")
	# Balkon + Fenster mit Läden
	acc.hull([T(u * (w / 2 + 0.1), -d / 2 - v, h) for u in (-1, 1) for v in (0, 1.2) for h in (3.0, 3.15)], "Wood")
	acc.hull([T(u * (w / 2 + 0.1), -d / 2 - 1.2, h) for u in (-1, 1) for h in (3.15, 4.0)] + [T(u * (w / 2 + 0.1), -d / 2 - 1.1, h) for u in (-1, 1) for h in (3.15, 4.0)], "Wood")
	for u in (-1.8, 1.8):
		for h in (1.5, 4.2):
			acc.box(T(u, -d / 2 - 0.03, h), (1.0, 0.08, 1.1), "Glass", yaw)
			acc.box(T(u - 0.75, -d / 2 - 0.05, h), (0.4, 0.08, 1.15), "Roof", yaw)
			acc.box(T(u + 0.75, -d / 2 - 0.05, h), (0.4, 0.08, 1.15), "Roof", yaw)
	acc.box(T(0, -d / 2 - 0.03, 1.1), (1.2, 0.1, 2.2), "Wood", yaw)
	# Holzstapel
	acc.box(T(w / 2 + 0.6, 0, 0.6), (0.9, d * 0.7, 1.2), "Bark", yaw)


def build_village():
	acc = Acc()
	for x, y, yaw in ((-98, -6, 0.0), (-112, -22, 0.15), (-100, -33, 0.0), (-126, -8, -0.2), (-128, -31, 0.1), (-142, -18, 0.3), (-114, 0, 0.0)):
		chalet(acc, x, y, yaw)
	# Kapelle mit Spitzturm
	x, y = -140.0, -2.0
	z = H1(x, y)
	acc.box((x, y, z + 2.2), (6, 9, 5.0), "Plaster")
	acc.hull([(x + u * 3.6, y + v * 5, z + 4.6) for u in (-1, 1) for v in (-1, 1)] + [(x, y + v * 5, z + 7.4) for v in (-1, 1)], "Roof")
	acc.box((x, y - 6, z + 4.5), (3, 3, 9.5), "Plaster")
	acc.hull([(x + u * 1.8, y - 6 + v * 1.8, z + 9.2) for u in (-1, 1) for v in (-1, 1)] + [(x, y - 6, z + 14.5)], "Roof")
	# Brunnen am Dorfplatz
	x, y = -92.0, -20.0
	z = H1(x, y)
	acc.cyl((x, y, z + 0.4), 1.8, 0.8, "Stone", 14)
	acc.cyl((x, y, z + 0.72), 1.55, 0.1, "Water", 14)
	acc.cyl((x, y, z + 1.4), 0.18, 2.2, "Stone", 8)
	return acc.finish("Village", bev=0.03)


# ---------- Start-/Zielbogen ----------
def build_arch(name, i, big):
	x, y = P[i]
	n = Vector((*NRM[i], 0))
	d = Vector((*DIR[i], 0))
	base = Vector((x, y, H[i]))
	acc = Acc()
	span = HW + (1.6 if big else 0.9)
	top = 8.5 if big else 5.0
	tw = 0.7 if big else 0.18
	for s in (-1, 1):
		c = base + n * s * span
		if big:  # Gitterturm: 4 Rohre + Diagonalen
			for a in (-1, 1):
				for b in (-1, 1):
					p = c + n * a * tw + d * b * tw
					acc.hull([p + Vector((u, v, 0)) * 0.09 for u in (-1, 1) for v in (-1, 1)] + [p + Vector((u, v, top)) * 1 + Vector((u * 0.09, v * 0.09, 0)) - Vector((u, v, 0)) for u in (-1, 1) for v in (-1, 1)][:0]
						+ [p + Vector((u * 0.09, v * 0.09, top)) for u in (-1, 1) for v in (-1, 1)], "Steel")
			for k in range(int(top / 1.4)):
				for a in (-1, 1):
					p0, p1 = c + n * a * tw + d * -tw + Vector((0, 0, k * 1.4)), c + n * a * tw + d * tw + Vector((0, 0, k * 1.4 + 1.4))
					acc.hull([p0 + Vector((0, 0, e)) for e in (-0.05, 0.05)] + [p1 + Vector((0, 0, e)) for e in (-0.05, 0.05)]
						+ [p0 + n * 0.05, p1 + n * 0.05], "Steel")
			acc.box(c + Vector((0, 0, 0.3)), (2 * tw + 0.6, 2 * tw + 0.6, 0.6), "Stone", math.atan2(d.y, d.x))
		else:
			acc.box(c + Vector((0, 0, top / 2)), (0.35, 0.35, top), "Post", math.atan2(d.y, d.x))
	yaw = math.atan2(n.y, n.x)
	bh = 1.8 if big else 0.9
	c = base + Vector((0, 0, top - bh / 2 + 0.2))
	acc.box(c, (2 * span + (2 * tw if big else 0.4), 0.35, bh), "Banner", yaw)
	if big:
		cols = 22
		for k in range(cols):
			for r in range(3):
				if (k + r) % 2 == 0:
					u = (k - (cols - 1) / 2) * (2 * span) / cols
					acc.box(c + n * u + Vector((0, 0, (r - 1) * 0.42)) + d * 0.0, ((2 * span) / cols, 0.38, 0.4), "Check", yaw)
		for s in (-1, 1):  # Fahnen auf den Türmen
			p = base + n * s * span + Vector((0, 0, top + 0.2))
			acc.box(p + Vector((0, 0, 1.2)), (0.06, 0.06, 2.4), "Post")
			acc.box(p + Vector((0, 0, 1.95)) + n * s * 0.55, (1.0, 0.03, 0.65), "Check", yaw)
	return acc.finish(name, bev=0.015)


def build_summit_stands(i):
	"""Kleine Tribüne + Zeitnehmer-Häuschen am Gipfel."""
	acc = Acc()
	yaw = math.atan2(DIR[i, 1], DIR[i, 0])
	for s, w in ((-1, 14.0),):
		c = P[i] + NRM[i] * s * (HW + 6.5) - DIR[i] * 10
		z = H1(*c)
		for k in range(4):
			acc.box((*(c + NRM[i] * s * k * 0.9), z + 0.3 + k * 0.45), (w, 0.9, 0.6 + k * 0.9), "Stone" if k == 0 else "Wood", yaw)
		acc.box((*(c + NRM[i] * s * 4.0), z + 3.0), (w + 0.4, 0.2, 6.0), "Wood", yaw)
	c = P[i] + NRM[i] * (HW + 4.0) + DIR[i] * 4
	z = H1(*c)
	acc.box((c[0], c[1], z + 1.3), (3.0, 3.0, 2.6), "Plaster", yaw)
	acc.box((c[0], c[1], z + 2.8), (3.6, 3.6, 0.3), "Roof", yaw)
	acc.box((*(c - NRM[i] * 1.52), z + 1.7), (2.2, 0.05, 0.9), "Glass", yaw)
	return acc.finish("SummitStands", bev=0.02)


I_START = int(np.searchsorted(S, FLAT))
I_FINISH = int(np.searchsorted(S, LENGTH - 18))
print("bridges", [(round(float(S[a])), round(float(S[b]))) for a, b in SPANS])
terrain, Q, HZ = build_terrain()
road, ruts = build_road()
walls, rails = build_walls_rails()
bridges = build_bridges()
stream = build_stream()
spect, tape, GROUPS = build_spectators()
campers = build_campers(GROUPS)
forest = build_forest()
rocks = build_rocks()
village = build_village()
arch_s, arch_f = build_arch("StartArch", I_START, False), build_arch("FinishArch", I_FINISH, True)
stands = build_summit_stands(I_FINISH)
root = empty("Hillclimb", (0, 0, 0))
for o in [terrain, road, ruts, walls, rails, bridges, stream, tape, campers, forest, rocks, village, arch_s, arch_f, stands] + spect:
	o.parent = root
os.makedirs(OUT, exist_ok=True)
export([root], f"{OUT}/hillclimb_mountain.glb")
json.dump({"length": round(LENGTH, 2), "half_width": HW, "closed": False, "start_s": round(float(S[I_START]), 2),
	"finish_s": round(float(S[I_FINISH]), 2), "bridges": [[round(float(S[a]), 1), round(float(S[b]), 1)] for a, b in SPANS],
	"hairpins": [round(float(S[r[len(r) // 2]]), 1) for r in runs(PIN)],
	"points": [G(x, y, h) for (x, y), h in zip(P[::4], H[::4])] + [G(*P[-1], H[-1])]},
	open(f"{OUT}/hillclimb_centerline.json", "w"))
print("hillclimb length %.1f m, start %.1f, finish %.1f, climb %.1f m, spectators %d" % (LENGTH, S[I_START], S[I_FINISH], H[-1], len(spect)))

if RENDER:
	shot = render_setup(ground=0, samples=16)
	shot(f"{RENDER}/hillclimb_overview.png", (80, -260, 230), (0, 110, 60), 35)
	shot(f"{RENDER}/hillclimb_pin.png", (150, 0, 50), (100, 40, 20), 35)
