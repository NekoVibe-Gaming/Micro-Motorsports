# Region 2 Gebirge: Schotter-Bergrennen (Point-to-Point Tal -> Gipfel) mit Serpentinen, Leitplanken, Felsen, Nadelbäumen,
# Zuschauergruppen, Start-/Zielbogen. Headless: python3 tools/blender/track_hillclimb.py [-- out_dir [render_dir]]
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

HW = 3.4            # halbe Fahrbahnbreite
LEG_X, R_PIN = 34.0, 8.0
CLIMB = 42.0        # Höhenmeter Start -> Ziel
FLAT = 40.0         # flache Startzone (Startaufstellung)
for n, c, r in (("Gravel", (0.62, 0.47, 0.32), 0.95), ("Grass", (0.20, 0.45, 0.11), 1.0), ("Rock", (0.40, 0.36, 0.32), 0.9),
		("Snow", (0.95, 0.94, 0.92), 0.7), ("Pine", (0.18, 0.38, 0.24), 0.9), ("Bark", (0.36, 0.25, 0.17), 0.9),
		("Rail", (0.80, 0.82, 0.84), 0.35), ("Post", (0.25, 0.25, 0.27), 0.6), ("Banner", (0.93, 0.33, 0.08), 0.5),
		("Check", (0.08, 0.08, 0.09), 0.6), ("Skin", (0.93, 0.74, 0.60), 0.6)):
	mat(n, c, r)
CROWD = ["Crowd%d" % i for i in range(5)]
for n, c in zip(CROWD, ((0.85, 0.20, 0.15), (0.15, 0.40, 0.80), (0.97, 0.78, 0.15), (0.20, 0.60, 0.35), (0.95, 0.95, 0.92))):
	mat(n, c, 0.7)


# ---------- Mittellinie: Startgerade, 4 Haarnadeln, Gipfelkurve ----------
def centerline(step=0.5):
	pts = []

	def line(a, b):
		a, b = np.array(a, float), np.array(b, float)
		n = max(2, int(np.linalg.norm(b - a) / step))
		pts.extend(a + (b - a) * t for t in np.linspace(0, 1, n, endpoint=False))

	def arc(c, r, a0, a1):
		n = max(4, int(abs(a1 - a0) * r / step))
		pts.extend(np.array(c) + r * np.array([math.cos(a), math.sin(a)]) for a in np.linspace(a0, a1, n, endpoint=False))

	line((-62, 0), (LEG_X, 0))
	y = 0.0
	for i in range(4):
		side = 1 if i % 2 == 0 else -1
		arc((side * LEG_X, y + R_PIN), R_PIN, -math.pi / 2, math.pi / 2) if side > 0 else arc((-LEG_X, y + R_PIN), R_PIN, -math.pi / 2, -3 * math.pi / 2)
		y += 2 * R_PIN
		line((side * LEG_X, y), (-side * LEG_X if i < 3 else -6, y))
	arc((-6, y + 10), 10, -math.pi / 2, 0)
	line((4, y + 10), (4, y + 30))
	pts.append(np.array((4.0, y + 30)))
	p = np.array(pts)
	seg = np.linalg.norm(np.diff(p, axis=0), axis=1)
	s = np.concatenate([[0], np.cumsum(seg)])
	h = np.clip((s - FLAT) / (s[-1] - FLAT - 18), 0, 1)
	h = CLIMB * (h * h * (3 - 2 * h) * 0.35 + h * 0.65)  # sanfter Einstieg, oben flacher Zielbereich
	return p, s, h


P, S, H = centerline()
LENGTH = float(S[-1])
DIR = np.gradient(P, axis=0)
DIR /= np.linalg.norm(DIR, axis=1)[:, None]
NRM = np.stack([DIR[:, 1], -DIR[:, 0]], 1)  # rechts in Fahrtrichtung


def sstep(a, b, x):
	t = np.clip((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)


ROAD_L = np.array([(x - W.MOUNTAIN[0], W.MOUNTAIN[1] - z) for x, z in W.catmull(W.ROAD_CTRL, 2.0)])


def height(xy):
	"""Gelände: Straße exakt, Böschungen glatt, außen Berg mit Gipfel; Ränder laufen auf 0 aus."""
	xy = np.atleast_2d(xy)
	out = np.empty(len(xy))
	for a in range(0, len(xy), 2000):
		q = xy[a:a + 2000]
		d = np.linalg.norm(q[:, None, :] - P[None, ::2, :], axis=2)
		dmin = d.min(1)
		hn = H[::2][d.argmin(1)]
		w = np.exp(-(d / 7.0) ** 2) + 1e-12
		hk = (w @ H[::2]) / w.sum(1)
		w2 = np.exp(-(d / 20.0) ** 2) + 1e-12
		far = (w2 @ H[::2]) / w2.sum(1) * (1 - sstep(12, 60, dmin))
		peak = 16 * np.exp(-((q[:, 0] - 4) ** 2 + (q[:, 1] - 100) ** 2) / (2 * 20 ** 2)) * sstep(8, 25, dmin)
		noise = (np.sin(q[:, 0] * 0.21) * np.cos(q[:, 1] * 0.17) + 0.5 * np.sin(q[:, 0] * 0.53 + q[:, 1] * 0.41)) * 1.4 * sstep(8, 20, dmin)
		mount = far + peak + noise * (far > 2)
		h = hn - 0.05 + (hk - hn + 0.05) * sstep(HW + 0.8, HW + 4.5, dmin)
		h = h + (mount - h) * sstep(HW + 4.5, 15, dmin)
		# zum Inselrand hin flach auslaufen (Diorama-Küste)
		edge = np.array([W.island_d(x, -y + W.MOUNTAIN[1]) for x, y in q])
		# Hauptstraße + Werkstatt-Vorplatz eben halten
		dr = np.min(np.linalg.norm(q[:, None, :] - ROAD_L[None, :, :], axis=2), axis=1)
		x0, z0, x1, z1 = W.WORKSHOP_LOT
		lx, ly = np.maximum(np.maximum(x0 - q[:, 0], q[:, 0] - x1), 0), np.maximum(np.maximum((W.MOUNTAIN[1] - z1) - q[:, 1], q[:, 1] - (W.MOUNTAIN[1] - z0)), 0)
		flat = sstep(W.ROAD_HW + 1.0, W.ROAD_HW + 8.0, dr) * sstep(1.0, 8.0, np.hypot(lx, ly))
		out[a:a + 2000] = np.maximum(h, 0.0) * sstep(5.0, 22.0, -edge) * flat
	return out


def on_land(x, y, margin=6.0, pad=-1.0):
	"""Blender-lokal (Bergregion) -> Welt; True = auf der Insel und (pad >= 0) nicht auf Hauptstraße/Vorplätzen."""
	wx, wz = x + W.MOUNTAIN[0], -y + W.MOUNTAIN[1]
	return W.island_d(wx, wz) < -margin and (pad < 0 or not W.keep_out(wx, wz, pad))


def G(x, y, z):
	"""Blender -> Godot-Koordinaten."""
	return [round(float(x), 3), round(float(z), 3), round(float(-y), 3)]


# ---------- Terrain ----------
def build_terrain(step=1.8):
	xs = np.arange(-100, 100.01, step)
	ys = np.arange(-40, 150.01, step)
	gx, gy = np.meshgrid(xs, ys)
	q = np.stack([gx.ravel(), gy.ravel()], 1)
	hz = height(q)
	verts = [(x, y, z) for (x, y), z in zip(q, hz)]
	nx = len(xs)
	faces = []
	for j in range(len(ys) - 1):
		for i in range(nx - 1):
			a = j * nx + i
			if on_land(xs[i] + step / 2, ys[j] + step / 2, 4.5):  # außerhalb der Insel: kein Terrain
				faces.append((a, a + 1, a + nx + 1, a + nx))
	o = mesh_from("Terrain", verts, faces, "Grass", 40)
	for n in ("Rock", "Snow"):
		o.data.materials.append(mat(n))
	for f in o.data.polygons:
		z = sum(o.data.vertices[v].co.z for v in f.vertices) / 4
		f.material_index = 2 if z > CLIMB + 9 else (1 if f.normal.z < 0.62 else 0)
	return o, q, hz


# ---------- Straße (Schotterband) ----------
def build_road():
	verts, faces = [], []
	for i in range(len(P)):
		for side in (-1, 1):
			x, y = P[i] + NRM[i] * side * HW
			verts.append((x, y, H[i] + 0.06))
	for i in range(len(P) - 1):
		a = 2 * i
		faces.append((a, a + 2, a + 3, a + 1))
	return mesh_from("Road", verts, faces, "Gravel", 30)


# ---------- Leitplanken talseitig ----------
def build_rails():
	parts, run = [], []
	off = HW + 0.9
	idx = np.arange(0, len(P), 4)
	for side in (-1, 1):
		q = P[idx] + NRM[idx] * side * (HW + 3.0)
		drop = H[idx] - height(q)
		on = (drop > 0.4) & (S[idx] > 8)
		for k, i in enumerate(idx):
			if on[k]:
				run.append(i)
			if (not on[k] or k == len(idx) - 1) and len(run) > 1:
				pts = [Vector((*(P[j] + NRM[j] * side * off), H[j])) for j in run]
				for a, b in zip(pts, pts[1:]):
					parts.append(hull("beam", [a + Vector((0, 0, z)) for z in (0.45, 0.70)] + [b + Vector((0, 0, z)) for z in (0.45, 0.70)] +
						[a + Vector((0, 0, 0.57)) + (b - a).cross(Vector((0, 0, 1))).normalized() * 0.08 * side,
						b + Vector((0, 0, 0.57)) + (b - a).cross(Vector((0, 0, 1))).normalized() * 0.08 * side], "Rail", 0, 0))
				for a in pts[::2]:
					parts.append(box("post", (0.12, 0.12, 0.8), a + Vector((0, 0, 0.3)), "Post", 0.01))
			if not on[k]:
				run = []
		run = []
	return join("Guardrails", parts, smooth_angle=20)


# ---------- Deko: Felsen, Nadelbäume, Zuschauer ----------
def scatter(q, hz, n, dmin_road, hmin, hmax=1e9):
	out = []
	d = np.min(np.linalg.norm(q[:, None, :] - P[None, ::6, :], axis=2), axis=1)
	ok = np.where((d > dmin_road) & (hz > hmin) & (hz < hmax))[0]
	ok = np.array([i for i in ok if on_land(q[i, 0], q[i, 1], 6.0, 2.5)])
	for i in rng.choice(ok, size=min(n, len(ok)), replace=False):
		j = rng.normal(0, 0.6, 2)
		out.append((q[i, 0] + j[0], q[i, 1] + j[1], hz[i]))
	return out


def build_rocks(spots):
	parts = []
	for k, (x, y, z) in enumerate(spots):
		r = random.uniform(0.6, 2.2)
		pts = [(x + random.uniform(-r, r), y + random.uniform(-r, r), z - 0.3 + random.uniform(0, r * 1.1)) for _ in range(9)]
		parts.append(hull(f"rock{k}", pts, "Rock", 0.08, 1))
	return join("Rocks", parts, smooth_angle=25)


def cone(name, c, r, h, m, seg=8):
	return hull(name, [(c[0] + r * math.cos(a), c[1] + r * math.sin(a), c[2]) for a in np.linspace(0, 2 * math.pi, seg, endpoint=False)] + [(c[0], c[1], c[2] + h)], m, 0.0, 0)


def build_pines(spots):
	trunks, crowns = [], []
	for k, (x, y, z) in enumerate(spots):
		s = random.uniform(0.75, 1.4)
		trunks.append(cyl(f"tr{k}", 0.18 * s, 1.4 * s, (x, y, z + 0.5 * s), "Z", "Bark", 6, 0))
		for t, (r, hh) in enumerate(((1.6, 2.2), (1.25, 2.0), (0.85, 1.8))):
			crowns.append(cone(f"cr{k}{t}", (x, y, z + (0.9 + t * 1.15) * s), r * s, hh * s, "Pine", 8))
	return join("Pines", trunks + crowns, smooth_angle=10)


def build_spectators(groups):
	objs = []
	for g, (x, y, z, face) in enumerate(groups):
		parts = []
		for k in range(9):
			px, py = x + random.uniform(-2.5, 2.5), y + random.uniform(-1.6, 1.6)
			pz = float(height(np.array([[px, py]]))[0])
			hgt = random.uniform(1.55, 1.85)
			parts.append(capsule(f"b{k}", (px, py, pz + 0.45), (px, py, pz + hgt - 0.45), 0.2, 0.22, random.choice(CROWD), 8))
			parts.append(blob(f"h{k}", (px, py, pz + hgt - 0.12), 0.14, "Skin", (1, 1, 1), 8, 5))
		fx, fy = x + 1.5, y
		fz = float(height(np.array([[fx, fy]]))[0])
		parts.append(tube("pole", (fx, fy, fz), (fx, fy, fz + 3.2), 0.025, "Post"))
		parts.append(box("flag", (0.02, 0.9, 0.55), (fx, fy - 0.47, fz + 2.9), random.choice(CROWD[:4]), 0.005))
		o = join(f"Spectators_{g}", parts, origin=(x, y, z), smooth_angle=40)
		o.location = (x, y, z)
		objs.append(o)
	return objs


def build_arch(name, i, check):
	x, y = P[i]
	n = Vector((*NRM[i], 0))
	base = Vector((x, y, H[i]))
	parts = []
	for s in (-1, 1):
		parts.append(box(f"post{s}", (0.35, 0.35, 5.0), base + n * s * (HW + 0.8) + Vector((0, 0, 2.5)), "Post", 0.03))
	ang = math.atan2(NRM[i][1], NRM[i][0])
	ban = box("banner", (2 * HW + 2.0, 0.25, 0.9), (0, 0, 0), "Banner", 0.03)
	parts.append(ban)
	if check:
		for k in range(14):
			for r in range(2):
				if (k + r) % 2 == 0:
					parts.append(box(f"c{k}{r}", ((2 * HW + 1.6) / 14, 0.27, 0.32), ((k - 6.5) * (2 * HW + 1.6) / 14, 0, (r - 0.5) * 0.36), "Check", 0))
	for p in parts[2:]:
		p.data.transform(Matrix.Translation(base + Vector((0, 0, 4.7))) @ Matrix.Rotation(ang, 4, "Z"))
	return join(name, parts, smooth_angle=30)


terrain, Q, HZ = build_terrain()
road = build_road()
rails = build_rails()
rocks = build_rocks(scatter(Q, HZ, 90, HW + 4, 0.5))
pines = build_pines(scatter(Q, HZ, 260, HW + 5, 0.8, CLIMB + 8) + [p for p in ((x + random.uniform(-6, 6), random.uniform(-38, -18), 0) for x in range(-95, 96, 9)) if on_land(p[0], p[1], 7.0, 2.5)])
# Zuschauer: an den Haarnadeln bergseitig + an Start und Ziel
I_START = int(np.searchsorted(S, FLAT))
I_FINISH = int(np.searchsorted(S, LENGTH - 14))
groups = []
pins = [i for i in range(1, len(P) - 1) if abs(DIR[i, 0]) < 0.05 and abs(P[i, 0]) > LEG_X]
for i in pins[::max(1, len(pins) // 4)][:4] + [I_START + 10, I_FINISH - 6, len(P) // 2]:
	apex = abs(P[i, 0]) > LEG_X
	gx, gy = P[i] + (np.array([math.copysign(HW + 5.5, P[i, 0]), 0]) if apex else -NRM[i] * (HW + 4.5))
	groups.append((gx, gy, float(height(np.array([[gx, gy]]))[0]), 0))
spect = build_spectators(groups)
arch_s, arch_f = build_arch("StartArch", I_START, False), build_arch("FinishArch", I_FINISH, True)


# ---------- Verkleidung der Übergänge Schotter <-> Hang (eigener Zufall, Bestand bleibt identisch) ----------
rng2 = np.random.default_rng(31)


def build_edge_rocks():
	"""Fels-Gruppen an Einschnitten (bergseitig höher als die Fahrbahn) direkt neben dem Schotterband."""
	acc = Acc()
	for i in range(int(np.searchsorted(S, 20)), len(P) - 8, 7):
		for side in (-1, 1):
			q = P[i] + NRM[i] * side * (HW + 1.9)
			gz = float(height(q[None])[0])
			if gz - H[i] < 0.3 or rng2.random() < 0.25:
				continue
			for _ in range(int(rng2.integers(2, 4))):
				c = q + DIR[i] * rng2.normal(0, 1.1) + NRM[i] * side * abs(rng2.normal(0.4, 0.5))
				r = float(rng2.uniform(0.45, 1.3))
				z = float(height(c[None])[0])
				acc.hull([(c[0] + rng2.uniform(-r, r), c[1] + rng2.uniform(-r, r), z - 0.35 + rng2.uniform(0, r * 1.2)) for _ in range(9)], "Rock")
	return acc.finish("EdgeRocks", bev=0.06)


def build_dense_pines():
	"""Dichter Nadelwald als Band entlang der Serpentinen (5-16 m neben der Fahrbahn)."""
	acc = Acc()
	pts = rng2.uniform([-90, -10], [90, 135], (5000, 2))
	d = np.min(np.linalg.norm(pts[:, None, :] - P[None, ::6, :], axis=2), axis=1)
	n = 0
	for (x, y), dd in zip(pts, d):
		if n >= 340 or not (HW + 5.5 < dd < HW + 16) or not on_land(x, y, 8.0, 2.5):
			continue
		z = float(height(np.array([[x, y]]))[0])
		if z > CLIMB + 8:
			continue
		s = float(rng2.uniform(0.7, 1.35))
		acc.hull([(x + 0.18 * s * math.cos(a), y + 0.18 * s * math.sin(a), z + h) for a in np.linspace(0, 6.28, 6, endpoint=False) for h in (-0.2, 1.4 * s)], "Bark")
		for t, (r, hh) in enumerate(((1.6, 2.2), (1.25, 2.0), (0.85, 1.8))):
			acc.hull([(x + r * s * math.cos(a), y + r * s * math.sin(a), z + (0.9 + t * 1.15) * s) for a in np.linspace(0, 6.28, 8, endpoint=False)]
				+ [(x, y, z + (0.9 + t * 1.15 + hh) * s)], "Pine")
		n += 1
	return acc.finish("PinesDense", smooth_angle=10)


def build_hairpin_camps(groups):
	"""Zelt + weißer Zuschauerzaun an jeder Zuschauergruppe (Haarnadeln, Start, Ziel)."""
	acc = Acc()
	for n, c in (("TentA", (0.88, 0.20, 0.14)), ("TentB", (0.14, 0.38, 0.80)), ("Fence", (0.97, 0.97, 0.95)), ("Steel", (0.28, 0.29, 0.32))):
		mat(n, c, 0.6)
	for g, (x, y, z, _) in enumerate(groups):
		i = int(np.argmin(np.linalg.norm(P - np.array([x, y]), axis=1)))
		away = np.array([x, y]) - P[i]
		away /= np.linalg.norm(away) + 1e-9
		tc = np.array([x, y]) + away * 3.6 + DIR[i] * 3.5
		tz = float(height(tc[None])[0])
		for a in (-1.4, 1.4):
			for b in (-1.4, 1.4):
				acc.box((tc[0] + a, tc[1] + b, tz + 1.0), (0.07, 0.07, 2.4), "Steel")
		acc.hull([(tc[0] + a, tc[1] + b, tz + 2.1) for a in (-1.5, 1.5) for b in (-1.5, 1.5)] + [(tc[0], tc[1], tz + 2.9)], "TentA" if g % 2 else "TentB")
		# Zaun zwischen Zuschauern und Strecke
		f0 = np.array([x, y]) - away * 2.2
		ln = [f0 + DIR[i] * t for t in np.linspace(-4, 4, 6)]
		zs = [float(height(p[None])[0]) for p in ln]
		for hh in (0.45, 0.95):
			acc.quad_strip([(p[0], p[1], z + hh) for p, z in zip(ln, zs)], [(p[0], p[1], z + hh + 0.15) for p, z in zip(ln, zs)], "Fence", True)
		for p, z in zip(ln, zs):
			acc.box((p[0], p[1], z + 0.5), (0.09, 0.09, 1.3), "Fence")
	return acc.finish("HairpinCamps", bev=0.015)


edge_rocks, dense, camps = build_edge_rocks(), build_dense_pines(), build_hairpin_camps(groups)
root = empty("Hillclimb", (0, 0, 0))
for o in [terrain, road, rails, rocks, pines, arch_s, arch_f, edge_rocks, dense, camps] + spect:
	o.parent = root
os.makedirs(OUT, exist_ok=True)
export([root], f"{OUT}/hillclimb_mountain.glb")
json.dump({"length": round(LENGTH, 2), "half_width": HW, "closed": False, "start_s": round(float(S[I_START]), 2),
	"finish_s": round(float(S[I_FINISH]), 2), "points": [G(x, y, h) for (x, y), h in zip(P[::4], H[::4])] + [G(*P[-1], H[-1])]},
	open(f"{OUT}/hillclimb_centerline.json", "w"))
print("hillclimb length %.1f m, start %.1f, finish %.1f, climb %.1f m" % (LENGTH, S[I_START], S[I_FINISH], H[-1]))

if RENDER:
	shot = render_setup(ground=0, samples=24)
	shot(f"{RENDER}/hillclimb_overview.png", (60, -120, 110), (0, 40, 15), 32)
	shot(f"{RENDER}/hillclimb_pin.png", (55, -8, 22), (30, 20, 12), 35)
