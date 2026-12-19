# Diorama-Insel + Hauptstraße + Vorplätze + Kartbahn-Deko + Besucher-Auto + Verkehrsschleife (JSON).
# Headless: python3 tools/blender/world_island.py [-- assets_models_root]   (pip install bpy)
# Layout (Godot-Weltkoordinaten) in world_layout.py. Blender (x, y, z) = Godot (x, -z, y).
import sys, os, json, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mm_lib import *
import world_layout as W

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ROOT = argv[0] if argv else "assets/models"
random.seed(21)
for n, c, r in (("Grass", (0.24, 0.50, 0.12), 1.0), ("Grass2", (0.33, 0.58, 0.15), 1.0), ("Meadow", (0.50, 0.62, 0.20), 1.0),
		("FieldYellow", (0.93, 0.76, 0.16), 1.0), ("FieldBrown", (0.50, 0.33, 0.18), 1.0), ("FieldGreen", (0.18, 0.44, 0.13), 1.0),
		("Snow", (0.95, 0.95, 0.97), 0.7), ("Forest", (0.14, 0.34, 0.12), 1.0), ("Gravel", (0.62, 0.55, 0.46), 0.95), ("Sand", (0.88, 0.77, 0.55), 0.95), ("SandWet", (0.66, 0.56, 0.40), 0.9),
		("Water", (0.06, 0.36, 0.50), 0.3), ("Foam", (0.80, 0.92, 0.90), 0.4), ("Soil", (0.47, 0.31, 0.18), 1.0),
		("SoilDark", (0.30, 0.20, 0.13), 1.0), ("Rock", (0.33, 0.32, 0.31), 0.9), ("Asphalt", (0.075, 0.08, 0.09), 0.9),
		("Line", (0.95, 0.95, 0.92), 0.6), ("LineYellow", (0.97, 0.78, 0.15), 0.6), ("Concrete", (0.70, 0.69, 0.66), 0.9),
		("Wood", (0.45, 0.32, 0.20), 0.8), ("FerryRed", (0.80, 0.16, 0.12), 0.5), ("FerryWhite", (0.95, 0.95, 0.93), 0.5),
		("Fence", (0.97, 0.97, 0.95), 0.5), ("Leaf", (0.22, 0.48, 0.15), 0.9), ("Leaf2", (0.36, 0.60, 0.18), 0.9),
		("LeafDark", (0.13, 0.34, 0.12), 0.9), ("Bark", (0.36, 0.25, 0.17), 0.9), ("Steel", (0.28, 0.29, 0.32), 0.5),
		("Roof", (0.93, 0.93, 0.91), 0.6), ("SeatA", (0.12, 0.36, 0.80), 0.5), ("SeatB", (0.86, 0.18, 0.14), 0.5),
		("Banner", (0.93, 0.33, 0.08), 0.5), ("TentRed", (0.88, 0.20, 0.14), 0.7), ("TentBlue", (0.14, 0.38, 0.80), 0.7),
		("TentYellow", (0.97, 0.78, 0.15), 0.7), ("TentWhite", (0.96, 0.96, 0.94), 0.7), ("Tire", (0.06, 0.06, 0.065), 0.85),
		("Skin", (0.93, 0.74, 0.60), 0.6), ("Glass", (0.16, 0.24, 0.30), 0.1), ("Trim", (0.08, 0.08, 0.09), 0.7),
		("Lamp", (1.0, 0.93, 0.75), 0.3), ("Rim", (0.78, 0.78, 0.80), 0.3)):
	mat(n, c, r)
CROWD = [mat("Crowd%d" % i, c, 0.7).name for i, c in enumerate(((0.85, 0.20, 0.15), (0.15, 0.40, 0.80), (0.97, 0.78, 0.15),
	(0.20, 0.60, 0.35), (0.95, 0.95, 0.92), (0.55, 0.25, 0.65)))]
CARS = [mat("Car%d" % i, c, 0.4).name for i, c in enumerate(((0.85, 0.15, 0.12), (0.12, 0.35, 0.78), (0.95, 0.95, 0.93),
	(0.97, 0.75, 0.12), (0.18, 0.55, 0.38), (0.25, 0.26, 0.29)))]


def B(x, z, y=0.0):
	"""Godot-Welt (x, z, Höhe) -> Blender."""
	return (x, -z, y)


# ---------- Welt-Terrain: Hügel, Bergkulisse, Fluss, Bucht, Felder; Wasser-Tablett mit Erdkante ----------
import numpy as np


def sst(a, b, x):
	t = np.clip((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3 - 2 * t)


def poly_dist(q, pts):
	"""Distanz vieler Punkte q (N, 2) zur Punktwolke pts (Polylinie dicht abgetastet)."""
	P = np.array(pts)
	out = np.empty(len(q))
	for i in range(0, len(q), 4000):
		out[i:i + 4000] = np.sqrt(((q[i:i + 4000, None, :] - P[None, :, :]) ** 2).sum(2)).min(1)
	return out


def rect_dist(q, r):
	dx = np.maximum(np.maximum(r[0] - q[:, 0], q[:, 0] - r[2]), 0)
	dz = np.maximum(np.maximum(r[1] - q[:, 1], q[:, 1] - r[3]), 0)
	return np.hypot(dx, dz)


# Bergkulisse / Hügel: (x, z, Radius, Höhe)
PEAKS = [(-250, -650, 120, 88), (-320, -850, 100, 110), (300, -860, 110, 120), (-215, -880, 60, 90), (225, -890, 60, 95), (-340, -520, 95, 62), (-170, -770, 80, 70), (-330, -740, 90, 74), (250, -750, 110, 80),
	(380, -660, 75, 52), (-360, -250, 110, 34), (-300, -40, 95, 24), (330, -150, 100, 30), (-200, -420, 80, 26),
	(250, 10, 80, 18), (-150, 30, 60, 12)]
ROAD_D = W.catmull(W.ROAD_CTRL, 3.0) + [p for t in W.town_streets() for p in W.catmull(t, 3.0)]
RIVER_D = W.catmull(W.RIVER_CTRL, 3.0)


def terrain_h(q, with_info=False):
	"""Godot-Höhe (y) für Punkte q (N, 2) = (x, z)."""
	x, z = q[:, 0], q[:, 1]
	isl = np.array([W.island_d(a, b) for a, b in q])
	dr, rv = poly_dist(q, ROAD_D), poly_dist(q, RIVER_D)
	hills = 3.5 + 2.6 * np.sin(x * 0.012 + 1.3) * np.cos(z * 0.010) + 1.8 * np.sin(x * 0.027 + z * 0.021) + 0.9 * np.sin(x * 0.061 - z * 0.047)
	for px, pz, r, h in PEAKS:
		hills = hills + h * np.exp(-((x - px) ** 2 + (z - pz) ** 2) / (2 * r * r)) * (1 + 0.16 * np.sin(x * 0.023 + z * 0.017) + 0.06 * np.sin(x * 0.05 - z * 0.06))
	mask = sst(W.ROAD_HW + 4, 45, dr) * sst(0, 28, rect_dist(q, W.TOWN_RECT)) * sst(0, 34, rect_dist(q, W.KART_RECT))
	mask = mask * sst(0, 34, rect_dist(q, W.MOUNTAIN_RECT)) * sst(4, 50, -isl) * sst(W.RIVER_HW + 2, W.RIVER_HW + 32, rv)
	y = -0.08 + np.maximum(hills, 0) * mask
	y = y - 2.6 * (1 - sst(W.RIVER_HW - 2.5, W.RIVER_HW + 2.5, rv)) * sst(1, 8, -isl)
	y = y - 2.6 * sst(-7, 6, isl)
	return (y, isl, dr, rv) if with_info else y


def build_terrain(step=4.0):
	x0, z0, x1, z1 = W.ISLAND_C[0] - W.ISLAND_HALF[0] - 12, W.ISLAND_C[1] - W.ISLAND_HALF[1] - 12, W.ISLAND_C[0] + W.ISLAND_HALF[0] + 12, W.ISLAND_C[1] + W.ISLAND_HALF[1] + 12
	xs, zs = np.arange(x0, x1 + 0.01, step), np.arange(z0, z1 + 0.01, step)
	gx, gz = np.meshgrid(xs, zs)
	q = np.stack([gx.ravel(), gz.ravel()], 1)
	y, isl, dr, rv = terrain_h(q, True)
	nx, nz = len(xs), len(zs)
	Y = y.reshape(nz, nx)
	verts = [(float(a), float(-b), float(c)) for (a, b), c in zip(q, y)]
	faces, mats = [], []
	names = ["Grass", "Grass2", "Meadow", "FieldYellow", "FieldBrown", "FieldGreen", "Sand", "SandWet", "Rock", "Snow", "Foam", "Forest"]
	rng = np.random.default_rng(5)
	cell_kind = rng.choice([1, 2, 3, 4, 5, 0, 0, 1], size=(64, 64))
	I = isl.reshape(nz, nx)
	DR, RV = dr.reshape(nz, nx), rv.reshape(nz, nx)
	for j in range(nz - 1):
		for i in range(nx - 1):
			if I[j, i] > W.TRAY - 6:
				continue
			yc = (Y[j, i] + Y[j, i + 1] + Y[j + 1, i] + Y[j + 1, i + 1]) / 4
			sl = max(abs(Y[j, i + 1] - Y[j, i]), abs(Y[j + 1, i] - Y[j, i]), abs(Y[j + 1, i + 1] - Y[j, i])) / step
			cx, cz = xs[i] + step / 2, zs[j] + step / 2
			if -1.05 < yc < -0.55:
				m = 10
			elif yc < -0.2 and RV[j, i] > W.RIVER_HW + 3:
				m = 6
			elif yc < 0.2 and RV[j, i] < W.RIVER_HW + 4:
				m = 7
			elif yc > 58 - 6 * math.sin(cx * 0.05):
				m = 9
			elif sl > 0.75 or yc > 34 + 5 * math.sin(cz * 0.07):
				m = 8
			elif yc > 0.6 or DR[j, i] < 14 or I[j, i] > -14:
				m = 0 if math.sin(cx * 0.031) * math.cos(cz * 0.027) + 0.4 * math.sin(cx * 0.11 + cz * 0.07) > 0.25 else 1
			else:
				m = int(cell_kind[int((cx + 600) // 48) % 64, int((cz + 1000) // 36) % 64])
			faces.append((j * nx + i, j * nx + i + 1, (j + 1) * nx + i + 1, (j + 1) * nx + i))
			mats.append(m)
	me = bpy.data.meshes.new("Terrain")
	me.from_pydata(verts, [], faces)
	for n in names:
		me.materials.append(mat(n))
	me.polygons.foreach_set("material_index", mats)
	me.update()
	o = bpy.data.objects.new("Terrain", me)
	SC.collection.objects.link(o)
	bpy.ops.object.select_all(action="DESELECT")
	bpy.context.view_layer.objects.active = o
	o.select_set(True)
	bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
	return o


def contour(o, n=720, f=W.rect_d):
	"""Isolinie f == o (Strahlen vom Weltzentrum, Bisektion; f sternförmig)."""
	cx, cz = W.ISLAND_C
	out = []
	for k in range(n):
		a = 2 * math.pi * k / n
		lo, hi = 0.0, 900.0
		for _ in range(32):
			m = (lo + hi) / 2
			lo, hi = (m, hi) if f(cx + m * math.cos(a), cz + m * math.sin(a)) < o else (lo, m)
		out.append((cx + lo * math.cos(a), cz + lo * math.sin(a), a))
	return out


def build_island():
	acc = Acc()
	tray = contour(W.TRAY)
	fw = acc.bm.faces.new([acc.bm.verts.new(B(x, z, -0.8)) for x, z, _ in tray][::-1])
	fw.material_index = acc._mi("Water")
	# Erdkante: Schichten mit welliger Grenze
	bands = [(-0.8, "SandWet"), (-1.4, "Soil"), (-4.3, "SoilDark"), (-5.6, "Rock"), (-12.0, None)]
	for (ya, m), (yb, _) in zip(bands, bands[1:]):
		wav = lambda y, a: y + (0.3 * math.sin(a * 13) + 0.18 * math.sin(a * 31) if -11 < y < -0.9 else 0)
		up = [B(x, z, wav(ya, a)) for x, z, a in tray]
		dn = [B(x, z, wav(yb, a)) for x, z, a in tray]
		acc.quad_strip(dn + dn[:1], up + up[:1], m, want=lambda c: (c.x - W.ISLAND_C[0], c.y + W.ISLAND_C[1], 0))
	return acc.finish("Island")


# ---------- Hauptstraße, Vorplätze, Parkplätze, Boxengassen-Anbindung, Anleger ----------
def build_road():
	acc = Acc()
	fr = W.frames(W.road_pts())
	y = W.ROAD_Y

	def side(d, yy=y):
		return [B(p[0] + r[0] * d, p[1] + r[1] * d, yy) for p, _, r in fr]

	acc.quad_strip(side(-W.ROAD_HW), side(W.ROAD_HW), "Asphalt")
	lots = (W.GARAGE_LOT, W.WORKSHOP_LOT)
	for s in (-1, 1):  # Randlinien, offen an den Einfahrten
		run = []
		for k, (p, _, r) in enumerate(fr):
			e = (p[0] + r[0] * s * (W.ROAD_HW - 0.3), p[1] + r[1] * s * (W.ROAD_HW - 0.3))
			if not any(W.in_rect(e[0], e[1], lot, 1.0) for lot in lots + (W.TOWN_RECT,)) and k < len(fr) - 1:
				run.append(k)
			elif len(run) > 1:
				a = [fr[i] for i in run]
				acc.quad_strip([B(p[0] + r[0] * s * (W.ROAD_HW - 0.38), p[1] + r[1] * s * (W.ROAD_HW - 0.38), y + 0.008) for p, _, r in a],
					[B(p[0] + r[0] * s * (W.ROAD_HW - 0.22), p[1] + r[1] * s * (W.ROAD_HW - 0.22), y + 0.008) for p, _, r in a], "Line")
				run = []
			else:
				run = []
	for k in range(0, len(fr) - 3, 6):  # Mittellinie gestrichelt (3 m / 3 m)
		a = fr[k:k + 4]
		acc.quad_strip([B(p[0] - r[0] * 0.07, p[1] - r[1] * 0.07, y + 0.008) for p, _, r in a],
			[B(p[0] + r[0] * 0.07, p[1] + r[1] * 0.07, y + 0.008) for p, _, r in a], "Line")
	for x0, z0, x1, z1 in lots + (W.PIT_LANE,):
		acc.box(B((x0 + x1) / 2, (z0 + z1) / 2, 0.025), (x1 - x0, z1 - z0, 0.05), "Asphalt")
	# Parkbuchten (2.7 x 5 m): Garage Nordrand, Werkstatt Südrand
	for x0, z0, dz in ((17.0, 26.0, 1), (-76.0, -30.0, -1)):
		for i in range(6):
			x = x0 + i * 2.7
			acc.box(B(x, z0 + dz * 2.6, 0.055), (0.12, 5.0, 0.01), "Line")
		acc.box(B(x0 + 6.75, z0 + dz * 5.15, 0.055), (13.5, 0.12, 0.01), "Line")
	# Boxengasse: gelbe Randlinien + Halte-Linie zur Strecke
	px0, pz0, px1, pz1 = W.PIT_LANE
	for x in (px0 + 0.2, px1 - 0.2):
		acc.box(B(x, (pz0 + pz1) / 2, 0.055), (0.15, pz1 - pz0, 0.01), "LineYellow")
	for i in range(8):
		acc.box(B(px0 + 0.35 + i * 0.75, pz0 + 0.6, 0.056), (0.37, 0.4, 0.01), "Line" if i % 2 else "SeatB")
	# Fähranleger an der Küsten-Zufahrt
	sx, sz = W.ROAD_CTRL[0]
	acc.box(B(sx, sz + 6.5, -0.12), (8.0, 13.0, 0.3), "Concrete")
	for dx in (-3.4, 3.4):
		for dz in (2, 6.5, 11):
			acc.cyl(B(sx + dx, sz + dz, -1.6), 0.3, 2.8, "Wood", 8)
		for dz in (1, 5, 9, 12.5):
			acc.cyl(B(sx + dx * 1.08, sz + dz, 0.25), 0.15, 0.45, "Steel", 8)
	fz = sz + 20.0  # Autofähre
	acc.box(B(sx, fz, -0.55), (8.0, 15.0, 1.4), "FerryRed")
	acc.box(B(sx, fz, 0.35), (8.2, 15.2, 0.4), "FerryWhite")
	acc.box(B(sx, fz, 0.6), (6.8, 14.0, 0.12), "Asphalt")
	for dx in (-3.5, 3.5):
		acc.box(B(sx + dx, fz, 1.0), (0.7, 13.6, 0.9), "FerryWhite")
	acc.box(B(sx + 3.5, fz + 4, 2.8), (1.4, 4.0, 2.6), "FerryWhite")
	acc.box(B(sx + 3.5, fz + 4, 3.1), (1.5, 4.1, 0.7), "Glass")
	acc.box(B(sx, fz - 8.2, 0.4), (6.0, 2.4, 0.15), "Steel")
	return acc.finish("MainRoad", bev=0.0)


# ---------- Kartbahn-Umgebung ----------
KC = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/models/tracks/kart_test/kart_track_test_centerline.json")))
KP = [(p[0], p[2]) for p in KC["points"]]
# Tribünen: (Frontmitte x, z, Länge, Blickrichtung-Yaw in Blender: 0 = Godot +Z, pi = -Z, -pi/2 = -X)
STANDS = [(-14.0, 24.0, 16.0, math.pi), (8.0, 2.4, 14.0, 0.0), (44.0, 2.4, 16.0, 0.0)]


def stand_rect(s, pad=0.0):
	x, z, L, yaw = s
	if abs(math.sin(yaw)) > 0.5:
		return (x - pad, z - L / 2 - pad, x + 4.8 + pad, z + L / 2 + pad)
	dz = 4.8 if yaw > 1 else -4.8
	return (x - L / 2 - pad, min(z, z + dz) - pad, x + L / 2 + pad, max(z, z + dz) + pad)


def build_stand(acc, crowd, s):
	x0, z0, L, yaw = s
	bx, by, _ = B(x0, z0)
	cs, sn = math.cos(yaw), math.sin(yaw)
	T = lambda p: (bx + p[0] * cs - p[1] * sn, by + p[0] * sn + p[1] * cs, p[2])
	for r in range(4):
		h = 0.35 + r * 0.45
		acc.hull([T((x, 0.4 + r * 0.9 + y, z)) for x in (-L / 2, L / 2) for y in (-0.45, 0.45) for z in (0, h)], "Concrete")
		acc.hull([T((x, 0.55 + r * 0.9 + y, h + z)) for x in (-L / 2 + 0.2, L / 2 - 0.2) for y in (-0.18, 0.18) for z in (0, 0.14)],
			"SeatA" if r % 2 else "SeatB")
		for k in range(int(L / 0.62)):
			if random.random() < 0.7:
				px, py = -L / 2 + 0.45 + k * 0.62 + random.uniform(-0.08, 0.08), 0.62 + r * 0.9
				c = random.choice(CROWD)
				crowd.hull([T(q) for q in sphere_pts((px, py, h + 0.5), 0.2, 6, 3, (1, 0.8, 1.6))], c)
				crowd.hull([T(q) for q in sphere_pts((px, py, h + 0.98), 0.13, 6, 3)], "Skin")
	acc.hull([T((x, 4.1 + y, z)) for x in (-L / 2, L / 2) for y in (0, 0.2) for z in (0, 3.2)], "Steel")
	for x in (-L / 2 + 0.1, 0, L / 2 - 0.1):
		for y in (0.15, 4.1):
			acc.hull([T((x + a, y + b, z)) for a in (-0.08, 0.08) for b in (-0.08, 0.08) for z in (0, 4.2)], "Steel")
	acc.hull([T((x, y, z)) for x in (-L / 2 - 0.3, L / 2 + 0.3) for y, z in ((-0.4, 4.2), (4.5, 4.6), (-0.4, 4.35), (4.5, 4.75))], "Roof")
	acc.hull([T((x, -0.42, z)) for x in (-L * 0.32, L * 0.32) for z in (3.55, 4.15)] + [T((x, -0.5, z)) for x in (-L * 0.32, L * 0.32) for z in (3.55, 4.15)], "Banner")


def tree(acc, x, z, s):
	bx, by, _ = B(x, z)
	acc.hull([(bx + 0.2 * s * math.cos(a), by + 0.2 * s * math.sin(a), h) for a in (k * 1.047 for k in range(6)) for h in (0, 2.4 * s)], "Bark")
	m = random.choice(("Leaf", "Leaf", "Leaf2", "LeafDark"))
	acc.blob((bx, by, 3.0 * s), 1.7 * s, m, (1, 1, 0.95))
	for _ in range(2):
		acc.blob((bx + random.uniform(-0.9, 0.9) * s, by + random.uniform(-0.9, 0.9) * s, (3.4 + random.uniform(0, 1.2)) * s),
			random.uniform(0.9, 1.3) * s, m)


def bush(acc, x, z):
	bx, by, _ = B(x, z)
	m = random.choice(("Leaf", "Leaf2", "LeafDark"))
	for _ in range(random.randint(1, 3)):
		r = random.uniform(0.45, 0.9)
		acc.blob((bx + random.uniform(-0.6, 0.6), by + random.uniform(-0.6, 0.6), r * 0.6), r, m, (1, 1, 0.8), 7, 4)


def tent(acc, x, z, m, yaw=0.0):
	bx, by, _ = B(x, z)
	for a in (-1.45, 1.45):
		for b in (-1.45, 1.45):
			acc.box((bx + a, by + b, 1.1), (0.07, 0.07, 2.2), "Steel")
	acc.hull([(bx + a, by + b, 2.2) for a in (-1.55, 1.55) for b in (-1.55, 1.55)] + [(bx, by, 3.0)], m)
	acc.box((bx, by, 2.08), (3.12, 3.12, 0.26), m)
	acc.box((bx, by, 0.72), (1.8, 0.7, 0.05), "TentWhite")
	for a in (-0.7, 0.7):
		acc.box((bx + a, by, 0.36), (0.05, 0.6, 0.72), "Steel")


def tires(acc, x, z, n=4):
	bx, by, _ = B(x, z)
	for j in range(n):
		acc.cyl((bx, by, 0.11 + j * 0.23), 0.32, 0.22, "Tire", 10)


def car(acc, x, z, yaw, paint):
	"""Besucher-Auto (Kompaktwagen 3.9 x 1.7 m), Front +Y lokal."""
	bx, by, _ = B(x, z)
	cs, sn = math.cos(yaw), math.sin(yaw)
	T = lambda p: (bx + p[0] * cs - p[1] * sn, by + p[0] * sn + p[1] * cs, p[2])
	car_parts(lambda pts, m: acc.hull([T(p) for p in pts], m), paint)


def car_parts(H, paint):
	H([(x, y, z) for x in (-0.85, 0.85) for y, z in ((-1.95, 0.35), (-1.95, 0.95), (1.95, 0.35), (1.85, 0.85))], paint)
	H([(x, y, z) for x in (-0.78, 0.78) for y, z in ((-1.75, 0.9), (-1.55, 1.45), (0.55, 1.45), (1.05, 0.9))], paint)
	H([(x, y, z) for x in (-0.80, 0.80) for y, z in ((-1.6, 1.0), (-1.45, 1.38), (0.5, 1.38), (0.95, 1.0))], "Glass")
	for s in (-1, 1):
		for y in (-1.25, 1.25):
			H([(s * a, y + 0.34 * math.cos(t), 0.34 + 0.34 * math.sin(t)) for a in (0.62, 0.9) for t in (k * 0.785 for k in range(8))], "Tire")
		H([(s * 0.5 + a, 1.96, z) for a in (-0.18, 0.18) for z in (0.7, 0.82)] + [(s * 0.5 + a, 1.9, z) for a in (-0.18, 0.18) for z in (0.7, 0.82)], "Lamp")
	H([(x, y, z) for x in (-0.86, 0.86) for y in (-2.0, -1.9) for z in (0.3, 0.5)], "Trim")
	H([(x, y, z) for x in (-0.86, 0.86) for y in (1.9, 2.0) for z in (0.3, 0.5)], "Trim")


def build_kart_dressing():
	acc, crowd_objs = Acc(), []
	for i, s in enumerate(STANDS):
		crowd = Acc()
		build_stand(acc, crowd, s)
		crowd_objs.append(crowd.finish("Spectators_K%d" % i))
	rects = [stand_rect(s, 1.2) for s in STANDS]
	blocked = lambda x, z, pad=0.5: W.keep_out(x, z, pad) or any(W.in_rect(x, z, r) for r in rects)
	# weiße Zaun-Barrieren in 11.8 m Abstand zur Mittellinie (nur wo frei)
	fr = W.frames(KP + KP[:1])
	for s in (-1, 1):
		pts = []
		for p, _, r in fr:
			q = (p[0] + r[0] * s * 11.8, p[1] + r[1] * s * 11.8)
			ok = W.dist_to_poly(q[0], q[1], KP) > 11.5 and not blocked(q[0], q[1], 0.8)
			pts.append(q if ok else None)
		for a, b in zip(pts, pts[1:]):
			if a and b:
				for yy in (0.45, 0.95):
					acc.quad_strip([B(a[0], a[1], yy), B(b[0], b[1], yy)], [B(a[0], a[1], yy + 0.16), B(b[0], b[1], yy + 0.16)], "Fence", True)
		for k, q in enumerate(pts):
			if q and k % 2 == 0:
				acc.box(B(q[0], q[1], 0.6), (0.09, 0.09, 1.2), "Fence")
	# Fahrerlager: Zelte, Reifenstapel, Tische
	x0, z0, x1, z1 = W.PADDOCK
	cols = ("TentRed", "TentBlue", "TentYellow", "TentWhite", "TentBlue", "TentRed")
	for i, (tx, tz) in enumerate(((-2.2, 30.0), (1.6, 30.0), (5.0, 30.2), (-2.2, 35.0), (1.6, 35.2), (-2.0, 40.0))):
		tent(acc, tx, tz, cols[i])
	acc.box(B((x0 + x1) / 2, (z0 + z1) / 2, 0.015), (x1 - x0, z1 - z0, 0.03), "Sand")
	for tx, tz in ((4.8, 34.2), (5.6, 35.0), (4.8, 35.8), (3.2, 41.0), (7.3, 29.0), (7.3, 30.6), (7.3, 32.2)):
		tires(acc, tx, tz, random.randint(3, 5))
	for tx, tz in ((16.6, 33.6), (16.6, 35.0)):  # Reifen neben dem Garagen-Seiteneingang
		tires(acc, tx, tz, 4)
	# Parkende Besucher-Autos
	for i in (0, 1, 3, 4):
		car(acc, 18.35 + i * 2.7, 28.6, math.pi, CARS[i])
	for i in (0, 2, 3):
		car(acc, -74.65 + i * 2.7, -32.6, 0.0, CARS[(i + 3) % len(CARS)])
	# Baumgruppen + Sträucher (Club-Tal, nördlich bis zum Bergfuß; Allee entlang der Hauptstraße)
	trees = Acc()
	valid = lambda x, z, pad: W.island_d(x, z) < -7 and z > -20 and W.dist_to_poly(x, z, KP, 2) > 14.0 and not blocked(x, z, pad)
	n = 0
	while n < 60:
		cx, cz = random.uniform(-90, 90), random.uniform(-20, 80)
		if not valid(cx, cz, 3.0):
			continue
		n += 1
		for _ in range(random.randint(3, 8)):
			x, z = cx + random.gauss(0, 3.2), cz + random.gauss(0, 3.2)
			if valid(x, z, 2.0):
				tree(trees, x, z, random.uniform(0.8, 1.35))
	for p, _, r in W.frames(W.road_pts())[8:-30:13]:
		for s in (-1, 1):
			x, z = p[0] + r[0] * s * 7.0, p[1] + r[1] * s * 7.0
			if valid(x, z, 0.5):
				tree(trees, x, z, random.uniform(0.85, 1.1))
	k = 0
	while k < 140:
		x, z = random.uniform(-90, 90), random.uniform(-20, 80)
		if valid(x, z, 1.0):
			bush(trees, x, z)
			k += 1
	return [acc.finish("KartDressing", bev=0.02), trees.finish("Trees", smooth_angle=50)] + crowd_objs


# ---------- Flussbrücke (automatisch an jeder Kreuzung Landstraße/Fluss) ----------
def build_bridges():
	acc = Acc()
	fr = W.frames(W.road_pts())
	on = [W.RIVER_IDX.dist(p[0], p[1]) < W.RIVER_HW + 5 for p, _, _ in fr]
	segs, cur = [], []
	for k, f in enumerate(on):
		if f:
			cur.append(k)
		elif cur:
			segs.append(cur)
			cur = []
	hw = W.ROAD_HW + 0.9
	for sg in segs:
		a = [fr[i] for i in range(max(sg[0] - 3, 0), min(sg[-1] + 4, len(fr)))]
		E = lambda d, yy: [B(p[0] + r[0] * d, p[1] + r[1] * d, yy) for p, _, r in a]
		acc.quad_strip(E(-hw, -0.75), E(hw, -0.75), "Concrete", want=(0, 0, -1))
		for s in (-1, 1):  # Seitenwangen, Brüstung mit Kappe, Geländer
			acc.quad_strip(E(s * hw, -0.75), E(s * hw, 0.95), "Concrete", True)
			acc.quad_strip(E(s * (hw - 0.45), 0.06), E(s * (hw - 0.45), 0.95), "Concrete", True)
			acc.quad_strip(E(s * (hw - 0.5), 0.95), E(s * (hw + 0.05), 0.95), "BridgeCap", True)
			acc.quad_strip(E(s * (hw - 0.2), 1.35), E(s * (hw - 0.2), 1.42), "Steel", True)
			for p, _, r in a[::2]:
				acc.box(B(p[0] + r[0] * s * (hw - 0.2), p[1] + r[1] * s * (hw - 0.2), 1.15), (0.09, 0.09, 0.42), "Steel")
		for t in (0.33, 0.66):  # Flusspfeiler
			p, d, r = a[int(len(a) * t)]
			acc.hull([B(p[0] + r[0] * u + d[0] * v, p[1] + r[1] * u + d[1] * v, h) for u in (-hw + 0.6, hw - 0.6) for v in (-0.8, 0.8)
				for h in (-3.0, -0.75)], "Concrete")
	return acc.finish("Bridges", bev=0.05)


# ---------- Landschafts-Flora (MultiMesh in Godot) + Windräder ----------
def flora_points():
	"""Wälder/Haine auf den Hügeln, Allee an der Landstraße. -> {TreeA|TreeB|Pine: [[x, y, z, scale, yaw], ...]}"""
	rnd = random.Random(9)
	cand = []
	for i in range(-430, 431, 7):
		for j in range(-810, 81, 7):
			x, z = i + rnd.uniform(-3, 3), j + rnd.uniform(-3, 3)
			f = math.sin(x * 0.013 + 0.7) * math.cos(z * 0.011 - 0.4) + 0.6 * math.sin(x * 0.037 - z * 0.029) + 0.3 * math.sin(x * 0.09 + z * 0.08)
			if f > 0.55 or rnd.random() < 0.015:
				cand.append((x, z))
	for p, _, r in W.frames(W.road_pts())[::11]:  # Allee
		for s in (-1, 1):
			cand.append((p[0] + r[0] * s * 8.5, p[1] + r[1] * s * 8.5))
	q = np.array(cand)
	y, isl, dr, rv = terrain_h(q, True)
	out = {"TreeA": [], "TreeB": [], "Pine": []}
	for (x, z), h, d, a, b in zip(cand, y, isl, dr, rv):
		if d > -10 or a < W.ROAD_HW + 4 or b < W.RIVER_HW + 3 or h > 40 or h < 0.0:
			continue
		if any(W.in_rect(x, z, r, 6) for r in (W.TOWN_RECT, W.MOUNTAIN_RECT, W.KART_RECT)):
			continue
		kind = "Pine" if h > 14 or z < -560 else ("TreeA" if rnd.random() < 0.6 else "TreeB")
		out[kind].append([round(x, 2), round(float(h) - 0.05, 2), round(z, 2), round(rnd.uniform(0.8, 1.35), 2), round(rnd.uniform(0, 6.28), 2)])
	return out


def build_flora_meshes():
	objs = []
	for name, kind in (("TreeA", 0), ("TreeB", 1), ("Pine", 2)):
		a = Acc()
		if kind == 2:
			a.hull([(0.22 * math.cos(t), 0.22 * math.sin(t), h) for t in (k * 1.047 for k in range(6)) for h in (0, 1.6)], "Bark")
			for k, (z0, r) in enumerate(((1.2, 1.9), (2.6, 1.55), (3.9, 1.15), (5.0, 0.75))):
				a.hull([(r * math.cos(t), r * math.sin(t), z0) for t in (i * 0.785 + k * 0.3 for i in range(8))] + [(0, 0, z0 + 2.0)], "Pine")
		else:
			a.hull([(0.24 * math.cos(t), 0.24 * math.sin(t), h) for t in (k * 1.047 for k in range(6)) for h in (0, 2.6)], "Bark")
			m = "Leaf" if kind == 0 else "Leaf2"
			a.blob((0, 0, 3.2), 1.8, m, (1, 1, 0.95), 10, 6)
			for dx, dy, dz, r in ((0.9, 0.3, 3.9, 1.2), (-0.8, -0.5, 3.7, 1.15), (0.1, 0.8, 4.5, 1.0)):
				a.blob((dx, dy, dz), r, m if kind == 0 else "LeafDark", (1, 1, 1), 9, 5)
		objs.append(a.finish(name, smooth_angle=60, bev=0.0))
	return objs


TURBINES = [(-300, -60), (-330, -110), (330, -180), (360, -120), (-230, -430)]


def build_turbines():
	acc, rotors = Acc(), []
	hs = terrain_h(np.array(TURBINES, dtype=float))
	for k, ((x, z), h) in enumerate(zip(TURBINES, hs)):
		bx, by, _ = B(x, z)
		acc.hull([(bx + r * math.cos(t), by + r * math.sin(t), h + zz) for t in (i * 0.524 for i in range(12)) for r, zz in ((1.1, -0.5), (0.55, 34))], "TentWhite")
		acc.hull([(bx + u, by + v, h + w) for u in (-0.9, 0.9) for v in (-1.2, 3.4) for w in (33.4, 35.6)], "TentWhite")
		ro = Acc()
		ro.blob((0, 0, 0), 0.75, "TentWhite", (1, 1.4, 1), 10, 6)
		for i in range(3):
			t = i * 2.094
			c, s = math.cos(t), math.sin(t)
			ro.hull([(c * l - s * w, 0.0 + d, s * l + c * w) for l, w in ((0.4, -0.45), (0.4, 0.45), (6.0, -0.75), (6.0, 0.3), (17.0, 0.0), (17.0, -0.25))
				for d in (-0.12, 0.12)], "TentWhite" if i else "TentWhite")
			ro.hull([(c * l - s * w, d, s * l + c * w) for l, w in ((14.5, -0.3), (14.5, 0.12), (17.05, 0.0), (17.05, -0.26)) for d in (-0.14, 0.14)], "SeatB")
		o = ro.finish("Rotor_%d" % k, smooth_angle=40)
		o.location = (bx, by - 1.0, h + 34.5)
		rotors.append(o)
	return [acc.finish("WindTurbines", smooth_angle=40, bev=0.03)] + rotors


def build_visitor_car():
	root = empty("VisitorCar", (0, 0, 0))
	a = Acc()
	car_parts(a.hull, "Paint")
	b = a.finish("Body", smooth_angle=0, bev=0.04)
	b.parent = root
	return root


mat("Paint", (0.93, 0.33, 0.08), 0.4)
mat("BridgeCap", (0.84, 0.83, 0.80), 0.8)
mat("Pine", (0.16, 0.36, 0.22), 0.9)
island, road, terrain = build_island(), build_road(), build_terrain()
export([island, road, terrain, build_bridges()] + build_turbines(), f"{ROOT}/world/island.glb")
bpy.ops.object.select_all(action="DESELECT")
export(build_flora_meshes(), f"{ROOT}/world/flora.glb")
json.dump(flora_points(), open(f"{ROOT}/world/flora.json", "w"))
deco = build_kart_dressing()
bpy.ops.object.select_all(action="DESELECT")
export(deco, f"{ROOT}/world/kart_dressing.glb")
export([build_visitor_car()], f"{ROOT}/vehicles/visitor_car.glb")
json.dump({"closed": True, "traffic_loop": [[round(x, 2), W.ROAD_Y, round(z, 2)] for x, z in W.traffic_loop()]},
	open(f"{ROOT}/world/main_road.json", "w"))
print("world_island ok")
