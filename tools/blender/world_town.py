# Kleinstadt "Talhausen" an der Landstraße: Stadtstraßen, Gehwege mit Bordstein, Marktplatz mit Brunnen/Ständen, Tankstelle,
# Polizeiwache, Feuerwehrwache, Wohnhäuser, Cafés, Laternen (Glow), Kleinkram (Hydranten, Schilder, Bänke, Blumenkästen),
# Hafen-Steg. Dazu Fahrzeuge (Zivil, Polizei, Feuerwehr mit Blaulicht SirenL/SirenR), Passant (MultiMesh) und
# world/town_traffic.json (Verkehrsschleifen, Kreuzungen, Gehweg-Schleifen).
# Headless: python3 tools/blender/world_town.py [-- assets_models_root]   (pip install bpy)
import sys, os, json, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mm_lib import *
import world_layout as W

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ROOT = argv[0] if argv else "assets/models"
random.seed(33)
HW, SW, CH, RY = W.ROAD_HW, W.SIDEWALK, W.CURB_H, W.ROAD_Y
X, S1, S2, WX, EX = W.TOWN_X, W.TOWN_S1, W.TOWN_S2, W.TOWN_W, W.TOWN_E


def glow(n, c, e):
	m = mat(n, c, 0.4)
	b = m.node_tree.nodes["Principled BSDF"]
	b.inputs["Emission Color"].default_value = (*c, 1)
	b.inputs["Emission Strength"].default_value = e
	return m


for n, c, r in (("Asphalt", (0.075, 0.08, 0.09), 0.9), ("Line", (0.95, 0.95, 0.92), 0.6), ("Curb", (0.74, 0.73, 0.70), 0.85),
		("Sidewalk", (0.66, 0.62, 0.58), 0.95), ("Cobble", (0.36, 0.31, 0.27), 0.95), ("CobbleDark", (0.22, 0.19, 0.17), 0.95),
		("Plinth", (0.38, 0.36, 0.35), 0.9), ("Frame", (0.96, 0.95, 0.92), 0.5), ("Glass", (0.20, 0.33, 0.42), 0.08),
		("Door", (0.42, 0.24, 0.14), 0.6), ("RoofRed", (0.70, 0.22, 0.13), 0.75), ("RoofSlate", (0.22, 0.25, 0.30), 0.7),
		("RoofOrange", (0.86, 0.42, 0.18), 0.75), ("Brick", (0.66, 0.24, 0.17), 0.85), ("Steel", (0.30, 0.31, 0.34), 0.45),
		("White", (0.95, 0.95, 0.93), 0.55), ("PoliceBlue", (0.08, 0.26, 0.62), 0.45), ("FireRed", (0.84, 0.10, 0.08), 0.4),
		("Yellow", (0.98, 0.78, 0.10), 0.5), ("Wood", (0.50, 0.34, 0.20), 0.8), ("Water", (0.12, 0.48, 0.62), 0.1),
		("Leaf", (0.24, 0.52, 0.16), 0.9), ("LeafDark", (0.15, 0.38, 0.13), 0.9), ("LeafLight", (0.50, 0.70, 0.20), 0.9), ("Bark", (0.36, 0.25, 0.17), 0.9),
		("Soil", (0.36, 0.25, 0.16), 1.0), ("Tire", (0.06, 0.06, 0.065), 0.85), ("Trim", (0.08, 0.08, 0.09), 0.7),
		("Rim", (0.78, 0.78, 0.80), 0.3), ("Chrome", (0.85, 0.86, 0.88), 0.2), ("Skin", (0.93, 0.74, 0.60), 0.6),
		("Shirt", (0.95, 0.95, 0.95), 0.8), ("Pants", (0.20, 0.24, 0.34), 0.8), ("Hair", (0.22, 0.14, 0.08), 0.8),
		("Shoes", (0.10, 0.09, 0.09), 0.7), ("Grass", (0.21, 0.40, 0.09), 1.0), ("Hedge", (0.17, 0.42, 0.14), 0.9),
		("Paint", (0.93, 0.33, 0.08), 0.4), ("Silver", (0.80, 0.82, 0.85), 0.35)):
	mat(n, c, r)
WALLS = [mat("Wall%d" % i, c, 0.85).name for i, c in enumerate(((0.96, 0.86, 0.66), (0.93, 0.62, 0.45), (0.70, 0.82, 0.86),
	(0.96, 0.93, 0.86), (0.80, 0.88, 0.66), (0.95, 0.75, 0.70), (0.98, 0.80, 0.42), (0.78, 0.74, 0.88)))]
FLOWERS = [mat("Flower%d" % i, c, 0.6).name for i, c in enumerate(((0.95, 0.20, 0.25), (0.98, 0.80, 0.15), (0.95, 0.45, 0.75), (0.95, 0.95, 0.95)))]
AWN = [mat("Awning%d" % i, c, 0.7).name for i, c in enumerate(((0.85, 0.18, 0.14), (0.15, 0.45, 0.70), (0.20, 0.55, 0.30), (0.95, 0.60, 0.10)))]
glow("LampGlow", (1.0, 0.86, 0.60), 6.0)
glow("SirenBlue", (0.15, 0.35, 1.0), 9.0)
glow("TailLight", (1.0, 0.08, 0.05), 3.0)
glow("HeadLight", (1.0, 0.95, 0.85), 2.5)
glow("SignGlow", (1.0, 0.95, 0.85), 1.6)


def B(x, z, y=0.0):
	return (x, -z, y)


class Local:
	"""Lokales Bauteil-System: Ursprung (x, z) Godot, Front zeigt in Richtung f (Godot xz). Lokal: u = rechts, v = vorn, h = hoch."""

	def __init__(self, acc, x, z, f, y0=0.0):
		self.a, self.x, self.z, self.y0 = acc, x, z, y0
		fx, fz = f
		self.v = (fx, -fz)           # Blender-Vektor vorn
		self.u = (fz * -1 * -1, fx)  # rechts: Godot (-fz, fx) -> Blender (-fz, -fx)
		self.u = (-fz, -fx)

	def P(self, u, v, h):
		bx, by, _ = B(self.x, self.z)
		return (bx + self.u[0] * u + self.v[0] * v, by + self.u[1] * u + self.v[1] * v, self.y0 + h)

	def box(self, u0, u1, v0, v1, h0, h1, m):
		self.a.hull([self.P(u, v, h) for u in (u0, u1) for v in (v0, v1) for h in (h0, h1)], m)

	def hull(self, pts, m):
		self.a.hull([self.P(*p) for p in pts], m)


# ---------- Straßen, Gehwege, Zebrastreifen ----------
def slab(acc, x0, z0, x1, z1, m="Sidewalk", h=CH + RY, curb=True):
	x0, x1, z0, z1 = min(x0, x1), max(x0, x1), min(z0, z1), max(z0, z1)
	if x1 - x0 < 0.2 or z1 - z0 < 0.2:
		return
	acc.box(B((x0 + x1) / 2, (z0 + z1) / 2, h / 2), (x1 - x0, z1 - z0, h), m)
	if curb:
		acc.hull([B(x, z, y) for x in (x0 - 0.02, x1 + 0.02) for z in (z0 - 0.02, z1 + 0.02) for y in (h - 0.03, h + 0.01)], "Curb")


def street(acc, a, b):
	(x0, z0), (x1, z1) = a, b
	if x0 == x1:
		acc.box(B(x0, (z0 + z1) / 2, RY / 2 + 0.005), (2 * HW, abs(z1 - z0), RY + 0.01), "Asphalt")
		for z in range(int(min(z0, z1) + HW + 4), int(max(z0, z1) - HW - 3), 6):
			acc.box(B(x0, z + 1.5, RY + 0.012), (0.14, 3.0, 0.004), "Line")
	else:
		acc.box(B((x0 + x1) / 2, z0, RY / 2 + 0.005), (abs(x1 - x0), 2 * HW, RY + 0.01), "Asphalt")
		for x in range(int(min(x0, x1) + HW + 4), int(max(x0, x1) - HW - 3), 6):
			if abs(x + 1.5 - X) > HW + 3:
				acc.box(B(x + 1.5, z0, RY + 0.012), (3.0, 0.14, 0.004), "Line")


def zebra(acc, x, z, along_x):
	for k in range(-3, 4):
		if along_x:
			acc.box(B(x + k * 1.0, z, RY + 0.014), (0.5, 3.0, 0.004), "Line")
		else:
			acc.box(B(x, z + k * 1.0, RY + 0.014), (3.0, 0.5, 0.004), "Line")


O = HW + SW  # Gehweg-Außenkante ab Straßenmitte
BLOCK_A = (WX + O, S2 + O, X - O, S1 - O)    # bebaubare Innenflächen
BLOCK_B = (X + O, S2 + O, EX - O, S1 - O)
MAIN_Z = (-250.0, -392.0)                     # Hauptstraßen-Abschnitt mit Gehwegen


def build_streets():
	acc = Acc()
	for t in W.town_streets():
		street(acc, t[0], t[1])
	for jx in (WX, X, EX):  # Kreuzungsflächen
		for jz in (S1, S2):
			acc.box(B(jx, jz, RY / 2 + 0.006), (2 * HW, 2 * HW, RY + 0.012), "Asphalt")
	walks = []
	# Ringe um beide Blöcke (Gehweg innen)
	for bx0, bz0, bx1, bz1 in (BLOCK_A, BLOCK_B):
		slab(acc, bx0 - SW, bz1, bx1 + SW, bz1 + SW)
		slab(acc, bx0 - SW, bz0 - SW, bx1 + SW, bz0)
		slab(acc, bx0 - SW, bz0, bx0, bz1)
		slab(acc, bx1, bz0, bx1 + SW, bz1)
		walks.append(rect_loop(bx0 - SW / 2, bz0 - SW / 2, bx1 + SW / 2, bz1 + SW / 2))
	# Außen-Gehwege: Süd von S1, Nord von S2, West der Weststraße, Ost der Hafenstraße, Hauptstraße Nord/Süd
	gap = HW + SW
	for zz, s in ((S1, 1), (S2, -1)):
		z0, z1 = zz + s * HW, zz + s * O
		slab(acc, WX - O, z0, X - HW, z1)
		slab(acc, X + HW, z0, EX + O, z1)
	slab(acc, WX - O, S2 - O, WX - HW, S1 + O)
	slab(acc, EX + HW, S2 - O, EX + O, S1 + O)
	gas_mouth = (-268.0, -253.0)
	for s in (-1, 1):
		x0, x1 = X + s * HW, X + s * O
		if s < 0:
			slab(acc, x0, S1 + O, x1, gas_mouth[0])
			slab(acc, x0, gas_mouth[1], x1, MAIN_Z[0])
			acc.box(B((x0 + x1) / 2, sum(gas_mouth) / 2, 0.06), (SW, gas_mouth[1] - gas_mouth[0], 0.12), "Curb")
		else:
			slab(acc, x0, S1 + O, x1, MAIN_Z[0])
		slab(acc, x0, MAIN_Z[1], x1, S2 - O)
	for jz in (S1, S2):
		zebra(acc, X, jz + HW + 2.2, False)
		zebra(acc, X, jz - HW - 2.2, False)
		zebra(acc, X - HW - 2.2, jz, True)
		zebra(acc, X + HW + 2.2, jz, True)
	return acc.finish("TownStreets", bev=0.0), walks


def rect_loop(x0, z0, x1, z1, step=2.0):
	pts = []
	for (ax, az), (bx, bz) in (((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)), ((x0, z1), (x0, z0))):
		n = max(1, int(math.hypot(bx - ax, bz - az) / step))
		pts += [(ax + (bx - ax) * k / n, az + (bz - az) * k / n) for k in range(n)]
	return pts


# ---------- Gebäude ----------
def windows(L, u0, u1, v, h0, floors, fh, flowers=True, side=1):
	n = max(1, int((u1 - u0) / 2.7))
	for fl in range(floors):
		for k in range(n):
			u = u0 + (u1 - u0) * (k + 0.5) / n
			h = h0 + fl * fh + 0.95
			L.box(u - 0.55, u + 0.55, v - 0.02 * side, v + 0.05 * side, h, h + 1.25, "Glass")
			L.box(u - 0.66, u + 0.66, v, v + 0.09 * side, h - 0.1, h, "Frame")
			L.box(u - 0.66, u + 0.66, v, v + 0.07 * side, h + 1.25, h + 1.35, "Frame")
			if side > 0 and flowers:  # Fensterläden nur straßenseitig
				for e in (-1, 1):
					L.box(u + e * 0.62, u + e * 0.98, v, v + 0.06 * side, h, h + 1.25, "Frame" if fl % 2 else "Hedge")
			if flowers and (fl == 0 or random.random() < 0.4) and random.random() < 0.6:
				L.box(u - 0.6, u + 0.6, v, v + 0.32 * side, h - 0.35, h - 0.1, "Wood")
				for i in range(4):
					L.a.blob(L.P(u - 0.42 + i * 0.28, v + 0.18 * side, h - 0.04), 0.15, random.choice(FLOWERS), (1, 1, 0.8), 5, 2)


def house(acc, x, z, f, w=9.0, d=8.0, floors=2, wall=None, roof=None, shop=None):
	"""Wohnhaus mit Satteldach, Fenstern (Läden, Blumenkästen), Tür, Kamin. Front (Tür) zeigt in Richtung f."""
	L = Local(acc, x, z, f)
	wall = wall or random.choice(WALLS)
	roof = roof or random.choice(("RoofRed", "RoofRed", "RoofSlate", "RoofOrange"))
	fh, hw, hd = 2.9, w / 2, d / 2
	top = 0.35 + floors * fh
	L.box(-hw - 0.08, hw + 0.08, -hd - 0.08, hd + 0.08, 0.0, 0.5, "Plinth")
	L.box(-hw, hw, -hd, hd, 0.3, top, wall)
	L.box(-hw - 0.1, hw + 0.1, -hd - 0.1, hd + 0.1, top - 0.18, top, "Frame")
	g0 = 0.35
	if shop:  # Ladenzeile im EG: große Scheibe + Markise
		L.box(-hw + 0.6, hw - 0.6, hd - 0.02, hd + 0.05, 0.6, 2.6, "Glass")
		L.box(-hw + 0.5, hw - 0.5, hd, hd + 0.1, 2.6, 2.8, "Frame")
		L.hull([(u, v, h) for u in (-hw + 0.3, hw - 0.3) for v, h in ((hd, 3.3), (hd + 1.6, 2.6), (hd, 3.15), (hd + 1.6, 2.45))], shop)
		windows(L, -hw + 0.4, hw - 0.4, hd, g0 + fh, floors - 1, fh)
	else:
		windows(L, -hw + 0.4, -0.9, hd, g0, 1, fh)
		windows(L, 0.9, hw - 0.4, hd, g0, 1, fh)
		windows(L, -hw + 0.4, hw - 0.4, hd, g0 + fh, floors - 1, fh)
		L.box(-0.6, 0.6, hd - 0.02, hd + 0.06, 0.5, 2.6, "Door")
		L.box(-0.75, 0.75, hd, hd + 0.1, 2.6, 2.75, "Frame")
		L.box(-0.9, 0.9, hd, hd + 0.7, 0.0, 0.5, "Plinth")
	windows(L, -hw + 0.4, hw - 0.4, -hd, g0, floors, fh, False, -1)
	for s in (-1, 1):  # Seitenfenster
		n = max(1, int(d / 3.2))
		for fl in range(floors):
			for k in range(n):
				v = -hd + d * (k + 0.5) / n
				h = g0 + fl * fh + 0.95
				L.box(s * hw - 0.02 * s, s * hw + 0.06 * s, v - 0.5, v + 0.5, h, h + 1.2, "Glass")
				L.box(s * hw, s * hw + 0.09 * s, v - 0.6, v + 0.6, h - 0.1, h, "Frame")
	o, rh = 0.45, min(w, d) * 0.42
	if w >= d:  # First entlang der Breite
		L.hull([(u, v, top) for u in (-hw - o, hw + o) for v in (-hd - o, hd + o)] + [(u, 0, top + rh) for u in (-hw - o, hw + o)]
			+ [(u, v, top - 0.22) for u in (-hw - o, hw + o) for v in (-hd - o, hd + o)], roof)
		L.hull([(s * hw, v, top) for s in (-1, 1) for v in (-hd, hd)] + [(s * hw, 0, top + rh - 0.3) for s in (-1, 1)], wall)
	else:
		L.hull([(u, v, top) for u in (-hw - o, hw + o) for v in (-hd - o, hd + o)] + [(0, v, top + rh) for v in (-hd - o, hd + o)]
			+ [(u, v, top - 0.22) for u in (-hw - o, hw + o) for v in (-hd - o, hd + o)], roof)
	cu = random.uniform(-hw * 0.5, hw * 0.5)
	L.box(cu - 0.35, cu + 0.35, -hd * 0.3 - 0.35, -hd * 0.3 + 0.35, top, top + rh + 0.6, "Brick")
	L.box(cu - 0.45, cu + 0.45, -hd * 0.3 - 0.45, -hd * 0.3 + 0.45, top + rh + 0.6, top + rh + 0.75, "Plinth")
	# Vorgarten-Hecke hinten
	L.box(-hw, hw, -hd - 2.2, -hd - 1.4, 0.0, 0.9, "Hedge")


def flat_building(acc, x, z, f, w, d, h, wall, band, sign_txt=None, sign_mat="White"):
	L = Local(acc, x, z, f)
	hw, hd = w / 2, d / 2
	L.box(-hw - 0.08, hw + 0.08, -hd - 0.08, hd + 0.08, 0.0, 0.45, "Plinth")
	L.box(-hw, hw, -hd, hd, 0.3, h, wall)
	L.box(-hw - 0.2, hw + 0.2, -hd - 0.2, hd + 0.2, h, h + 0.35, "Frame")
	L.box(-hw - 0.02, hw + 0.02, -hd - 0.02, hd + 0.02, h - 1.1, h - 0.5, band)
	if sign_txt:
		text(acc, sign_txt, L, 0.0, hd + 0.08, h - 1.0, 0.85, sign_mat)
	return L


def text(acc, s, L, u, v, h, size, m):
	"""3D-Schriftzug (Blender-Font -> Mesh) an der Fassade (lokal u/v/h, Leserichtung u)."""
	cu = bpy.data.curves.new("T", "FONT")
	cu.body, cu.size, cu.extrude, cu.align_x = s, size, 0.05, "CENTER"
	cu.bevel_depth = 0.01
	o = bpy.data.objects.new("T", cu)
	SC.collection.objects.link(o)
	me = bpy.data.meshes.new_from_object(o)
	bpy.data.objects.remove(o)
	mi = acc._mi(m)
	vmap = {}
	for vt in me.vertices:
		x, y, z = vt.co
		vmap[vt.index] = acc.bm.verts.new(L.P(u + x, v + z + 0.05, h + y))
	for p in me.polygons:
		try:
			fc = acc.bm.faces.new([vmap[i] for i in p.vertices])
			fc.material_index = mi
		except ValueError:
			pass
	bpy.data.meshes.remove(me)


def police(acc):
	x0, z0, x1, z1 = W.POLICE
	L = flat_building(acc, (x0 + x1) / 2, (z0 + z1) / 2 - 1, (0, 1), x1 - x0, z1 - z0 - 2, 6.6, "White", "PoliceBlue", "POLIZEI", "White")
	hw, hd = (x1 - x0) / 2, (z1 - z0 - 2) / 2
	windows(L, -hw + 0.6, -2.2, hd, 0.35, 2, 3.0, False)
	windows(L, 2.2, hw - 0.6, hd, 0.35, 2, 3.0, False)
	windows(L, -hw + 0.6, hw - 0.6, -hd, 0.35, 2, 3.0, False, -1)
	L.box(-1.6, 1.6, hd - 0.02, hd + 0.06, 0.45, 2.9, "Glass")
	L.box(-2.2, 2.2, hd, hd + 1.8, 3.0, 3.25, "White")
	L.box(-0.12, 0.12, hd + 0.1, hd + 0.3, 3.3, 3.75, "SirenBlue")
	L.box(-0.3, 0.3, -1, 1, 6.95, 7.1, "Steel")
	L.box(-0.05, 0.05, -0.05, 0.05, 7.1, 11.5, "Steel")
	# Stellplatz mit Linien
	acc.box(B(x1 + 3.5, (z0 + z1) / 2, 0.03), (6.0, z1 - z0, 0.06), "Asphalt")


def fire_station(acc):
	x0, z0, x1, z1 = W.FIRE
	w, d = x1 - x0, z1 - z0 - 5
	cx, cz = (x0 + x1) / 2, z0 + d / 2
	L = flat_building(acc, cx, cz, (0, 1), w, d, 7.2, "Brick", "White", "FEUERWEHR", "FireRed")
	hw, hd = w / 2, d / 2
	for k in range(3):  # Tore
		u = -hw + w * (k + 0.5) / 3
		L.box(u - 3.4, u + 3.4, hd - 0.02, hd + 0.05, 0.3, 4.6, "Trim" if k == 0 else "FireRed")
		L.box(u - 3.6, u + 3.6, hd, hd + 0.12, 4.6, 4.85, "White")
		if k:
			for r in range(5):
				L.box(u - 3.35, u + 3.35, hd + 0.05, hd + 0.08, 0.6 + r * 0.85, 0.66 + r * 0.85, "White")
	windows(L, -hw + 0.6, hw - 0.6, -hd, 0.35, 2, 3.2, False, -1)
	# Schlauchturm
	T = Local(acc, x0 + 3, cz - hd + 3, (0, 1))
	T.box(-2.5, 2.5, -2.5, 2.5, 0, 15.5, "Brick")
	T.box(-2.8, 2.8, -2.8, 2.8, 15.5, 16.0, "White")
	T.hull([(u, v, 16.0) for u in (-2.9, 2.9) for v in (-2.9, 2.9)] + [(0, 0, 18.4)], "RoofSlate")
	for h in (5, 9, 13):
		T.box(-0.5, 0.5, 2.48, 2.56, h, h + 1.4, "Glass")
	T.box(-0.14, 0.14, 2.5, 2.7, 14.5, 14.9, "SirenBlue")
	acc.box(B(cx, z1 - 2.5, 0.035), (w, 5.2, 0.07), "Concrete" if "Concrete" in MAT else "Curb")


def gas_station(acc):
	x0, z0, x1, z1 = W.GAS
	acc.box(B((x0 + x1) / 2, (z0 + z1) / 2, 0.035), (x1 - x0, z1 - z0, 0.07), "Asphalt")
	cx, cz = (x0 + x1) / 2 + 4, (z0 + z1) / 2
	for a in (-6.5, 6.5):  # Dach
		for b in (-3.5, 3.5):
			acc.box(B(cx + a, cz + b, 2.4), (0.45, 0.45, 4.8), "White")
	acc.box(B(cx, cz, 5.1), (17.0, 10.0, 0.6), "White")
	acc.box(B(cx, cz, 5.1), (17.1, 10.1, 0.32), "FireRed")
	acc.box(B(cx, cz, 4.78), (16.6, 9.6, 0.04), "LampGlow")
	for b in (-3.5, 3.5):  # Zapfsäulen-Inseln
		acc.box(B(cx, cz + b, 0.1), (11.0, 1.2, 0.2), "Curb")
		for a in (-3.2, 3.2):
			acc.box(B(cx + a, cz + b, 1.0), (0.9, 0.55, 1.6), "White")
			acc.box(B(cx + a, cz + b, 1.55), (0.92, 0.57, 0.3), "FireRed")
			acc.box(B(cx + a, cz + b + 0.29, 1.1), (0.5, 0.02, 0.35), "Glass")
	# Shop
	L = flat_building(acc, x0 + 4.8, cz, (1, 0), 14.0, 8.0, 3.8, "White", "FireRed", "SHOP", "White")
	L.box(-5.0, 3.5, 3.98, 4.06, 0.5, 2.9, "Glass")
	L.box(4.2, 5.8, 3.98, 4.06, 0.45, 2.7, "Glass")
	# Preis-Pylon
	acc.box(B(x1 - 1.2, z0 + 1.5, 3.0), (0.4, 0.4, 6.0), "Steel")
	acc.box(B(x1 - 1.2, z0 + 1.5, 5.0), (2.2, 0.35, 2.4), "FireRed")
	acc.box(B(x1 - 1.2, z0 + 1.5, 4.6), (1.9, 0.38, 1.2), "SignGlow")
	text(acc, "TANKE", Local(acc, x1 - 1.2, z0 + 1.5, (0, 1)), 0.0, 0.15, 5.6, 0.55, "White")


def market(acc, walks):
	x0, z0, x1, z1 = W.MARKET
	cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	acc.box(B(cx, cz, RY + CH / 2), (x1 - x0, z1 - z0, RY + CH), "Cobble")
	for k in range(int((x1 - x0) / 1.5)):  # Pflastermuster (Fugen-Raster 1.5 m)
		acc.box(B(x0 + 0.75 + k * 1.5, cz, RY + CH + 0.005), (0.08, z1 - z0 - 1, 0.01), "CobbleDark")
	for k in range(int((z1 - z0) / 1.5)):
		acc.box(B(cx, z0 + 0.75 + k * 1.5, RY + CH + 0.005), (x1 - x0 - 1, 0.08, 0.01), "CobbleDark")
	# Brunnen
	L = Local(acc, cx, cz, (0, 1), RY + CH)
	L.hull([(4.0 * math.cos(t), 4.0 * math.sin(t), h) for t in (k * 0.785 + 0.39 for k in range(8)) for h in (0, 0.7)], "Curb")
	L.hull([(3.5 * math.cos(t), 3.5 * math.sin(t), h) for t in (k * 0.785 + 0.39 for k in range(8)) for h in (0.5, 0.62)], "Water")
	L.hull([(0.5 * math.cos(t), 0.5 * math.sin(t), h) for t in (k * 0.785 for k in range(8)) for h in (0.6, 2.6)], "Curb")
	L.hull([(1.4 * math.cos(t), 1.4 * math.sin(t), h) for t in (k * 0.785 for k in range(8)) for h in (2.2, 2.5)], "Curb")
	L.a.blob(L.P(0, 0, 3.0), 0.45, "Silver", (1, 1, 1.3), 8, 5)
	walks.append([(cx + 6.0 * math.cos(t), cz + 6.0 * math.sin(t)) for t in (k * 0.2 for k in range(32))])
	# Marktstände
	for i, (sx, sz) in enumerate(((x0 + 4, z0 + 5), (x0 + 4, z0 + 14), (x0 + 4, z1 - 14), (x0 + 4, z1 - 5), (x1 - 6, z0 + 5), (x1 - 6, z1 - 5))):
		S = Local(acc, sx, sz, (1, 0), RY + CH)
		for u in (-1.4, 1.4):
			for v in (-1.1, 1.1):
				S.box(u - 0.05, u + 0.05, v - 0.05, v + 0.05, 0, 2.3, "Wood")
		S.box(-1.5, 1.5, -1.2, 1.2, 0.85, 0.95, "Wood")
		for k in range(4):
			S.a.blob(S.P(-1.1 + k * 0.72, 0.5, 1.05), 0.28, random.choice(FLOWERS + ["Leaf", "Yellow"]), (1.2, 1, 0.5), 6, 3)
		m = AWN[i % len(AWN)]
		S.hull([(u, v, h) for u in (-1.7, 1.7) for v, h in ((-1.4, 2.3), (1.6, 2.0), (-1.4, 2.42), (1.6, 2.12))], m)
		S.hull([(u, v, h) for u in (-1.7, 1.7) for v, h in ((-1.4, 2.4), (0.1, 2.75))] + [(u, -1.4, 2.3) for u in (-1.7, 1.7)], "White")
	# Marktschirme zwischen Ständen und Brunnen
	for k, (px, pz) in enumerate(((cx - 9, cz - 12), (cx + 9, cz - 12), (cx - 9, cz + 12), (cx + 9, cz + 12), (cx - 11, cz), (cx + 11, cz + 5))):
		parasol(acc, px, pz, AWN[k % len(AWN)])
	# Bäume + Bänke
	for tx, tz in ((x0 + 10, z0 + 3), (x1 - 3, z0 + 12), (x0 + 10, z1 - 3), (x1 - 3, z1 - 12)):
		tree(acc, tx, tz, RY + CH)
	for bx, bz, f in ((cx - 7, cz, (1, 0)), (cx + 7, cz, (-1, 0)), (cx, cz - 7, (0, 1)), (cx, cz + 7, (0, -1))):
		bench(acc, bx, bz, f, RY + CH)
	for lx, lz in ((x0 + 1, z0 + 1), (x1 - 1, z0 + 1), (x0 + 1, z1 - 1), (x1 - 1, z1 - 1)):
		lamp(acc, lx, lz, (0, 1), RY + CH)


def tree(acc, x, z, y0=0.0, s=1.0):
	bx, by, _ = B(x, z)
	acc.hull([(bx + 0.2 * s * math.cos(a), by + 0.2 * s * math.sin(a), y0 + h) for a in (k * 1.047 for k in range(6)) for h in (0, 2.5 * s)], "Bark")
	acc.hull([(bx + 0.7 * math.cos(a), by + 0.7 * math.sin(a), y0 + h) for a in (k * 0.785 for k in range(8)) for h in (0, 0.05)], "Soil")
	acc.blob((bx, by, y0 + 3.2 * s), 1.6 * s, "LeafDark", (1, 1, 1.05), 9, 5)
	acc.blob((bx + 0.6 * s, by - 0.4 * s, y0 + 3.7 * s), 1.0 * s, "Leaf", (1, 1, 1), 8, 4)
	acc.blob((bx - 0.5 * s, by + 0.3 * s, y0 + 3.6 * s), 0.95 * s, "Leaf", (1, 1, 1), 8, 4)
	acc.blob((bx + 0.1 * s, by + 0.1 * s, y0 + 4.4 * s), 0.75 * s, "LeafLight", (1, 1, 0.9), 8, 4)


def bench(acc, x, z, f, y0):
	L = Local(acc, x, z, f, y0)
	for u in (-0.75, 0.75):
		L.box(u - 0.05, u + 0.05, -0.25, 0.2, 0, 0.45, "Steel")
	L.box(-0.9, 0.9, -0.25, 0.22, 0.42, 0.48, "Wood")
	L.box(-0.9, 0.9, -0.3, -0.24, 0.5, 0.9, "Wood")


def lamp(acc, x, z, f, y0=RY + CH):
	"""Straßenlaterne: Mast, Ausleger zur Straße (Richtung f), Leuchtkopf mit Glow."""
	L = Local(acc, x, z, f, y0)
	L.hull([(0.11 * math.cos(t), 0.11 * math.sin(t), h) for t in (k * 0.785 for k in range(8)) for h in (0, 0.5)], "Trim")
	L.hull([(0.06 * math.cos(t), 0.06 * math.sin(t), h) for t in (k * 0.785 for k in range(8)) for h in (0.5, 4.6)], "Trim")
	L.box(-0.04, 0.04, 0.0, 1.1, 4.5, 4.58, "Trim")
	L.hull([(u, v, h) for u in (-0.22, 0.22) for v in (0.9, 1.5) for h in (4.42, 4.62)] + [(0, 1.2, 4.75)], "Trim")
	L.box(-0.17, 0.17, 0.95, 1.45, 4.36, 4.44, "LampGlow")


def hydrant(acc, x, z, y0=RY + CH):
	bx, by, _ = B(x, z)
	acc.cyl((bx, by, y0 + 0.35), 0.14, 0.7, "FireRed", 8)
	acc.cyl((bx, by, y0 + 0.74), 0.17, 0.08, "FireRed", 8)
	acc.blob((bx, by, y0 + 0.8), 0.12, "FireRed", (1, 1, 0.8), 8, 4)
	acc.box((bx, by, y0 + 0.5), (0.42, 0.09, 0.09), "FireRed")


def planter(acc, x, z, y0=RY + CH):
	bx, by, _ = B(x, z)
	acc.box((bx, by, y0 + 0.3), (1.4, 0.6, 0.6), "Wood")
	acc.box((bx, by, y0 + 0.6), (1.3, 0.5, 0.05), "Soil")
	for k in range(5):
		acc.blob((bx - 0.5 + k * 0.25, by + random.uniform(-0.12, 0.12), y0 + 0.72), 0.16, random.choice(FLOWERS + ["Leaf"]), (1, 1, 0.8), 6, 3)


def sign(acc, x, z, f, kind, y0=RY + CH, txt=None):
	L = Local(acc, x, z, f, y0)
	L.box(-0.04, 0.04, -0.04, 0.04, 0, 2.6, "Steel")
	if kind == "town":
		L.box(-1.5, 1.5, 0.04, 0.1, 2.0, 2.9, "Yellow")
		L.box(-1.56, 1.56, 0.02, 0.06, 1.94, 2.96, "Trim")
		text(acc, txt, L, 0.0, 0.07, 2.25, 0.42, "Trim")
	elif kind == "prio":
		L.hull([(u, v, 2.4 + w) for u, w in ((0, 0.42), (0.42, 0), (0, -0.42), (-0.42, 0)) for v in (0.04, 0.09)], "White")
		L.hull([(u, v, 2.4 + w) for u, w in ((0, 0.3), (0.3, 0), (0, -0.3), (-0.3, 0)) for v in (0.09, 0.11)], "Yellow")
	else:  # Straßenname
		L.box(-0.7, 0.7, 0.04, 0.08, 2.45, 2.75, "PoliceBlue")
		text(acc, txt, L, 0.0, 0.07, 2.52, 0.18, "White")


def bin_(acc, x, z, y0=RY + CH):
	bx, by, _ = B(x, z)
	acc.cyl((bx, by, y0 + 0.45), 0.25, 0.9, "Hedge", 10)
	acc.cyl((bx, by, y0 + 0.92), 0.28, 0.06, "Trim", 10)


def cafe_terrace(acc, x, z, f, n=3):
	L = Local(acc, x, z, f, RY + CH)
	for k in range(n):
		u = (k - (n - 1) / 2) * 2.6
		L.hull([(u + 0.4 * math.cos(t), 0.4 * math.sin(t), h) for t in (i * 0.785 for i in range(8)) for h in (0.72, 0.76)], "White")
		L.box(u - 0.03, u + 0.03, -0.03, 0.03, 0, 0.72, "Trim")
		for s in (-1, 1):
			L.box(u + s * 0.75 - 0.2, u + s * 0.75 + 0.2, -0.2, 0.2, 0.42, 0.46, "Wood")
			L.box(u + s * 0.95 - 0.03, u + s * 0.95 + 0.03, -0.2, 0.2, 0.46, 0.85, "Wood")
		L.box(u - 0.025, u + 0.025, -0.025, 0.025, 0.76, 2.3, "White")
		L.hull([(u + 1.2 * math.cos(t), 1.2 * math.sin(t), 2.1) for t in (i * 0.785 for i in range(8))] + [(u, 0, 2.55)], AWN[k % 4])


def parasol(acc, x, z, m, y0=RY + CH):
	"""Marktschirm mit Tisch + zwei Hockern (Marktplatz)."""
	L = Local(acc, x, z, (0, 1), y0)
	L.box(-0.03, 0.03, -0.03, 0.03, 0, 2.4, "White")
	L.hull([(1.6 * math.cos(t), 1.6 * math.sin(t), 2.15) for t in (i * 0.785 for i in range(8))] + [(0, 0, 2.7)], m)
	L.hull([(0.5 * math.cos(t), 0.5 * math.sin(t), h) for t in (i * 0.785 for i in range(8)) for h in (0.72, 0.77)], "Wood")
	for s in (-1, 1):
		L.hull([(s * 0.9 + 0.2 * math.cos(t), 0.2 * math.sin(t), h) for t in (i * 1.047 for i in range(6)) for h in (0.0, 0.45)], "Wood")


PARKED = [mat("Parked%d" % i, c, 0.35).name for i, c in enumerate(((0.82, 0.14, 0.12), (0.14, 0.36, 0.76), (0.95, 0.95, 0.93),
	(0.96, 0.74, 0.14), (0.20, 0.52, 0.36), (0.26, 0.27, 0.30), (0.62, 0.78, 0.86)))]


def parked_car(acc, x, z, f, paint, y0=0.0):
	"""Geparkter Kleinwagen (4.0 x 1.8 m): Karosserie, Kabine, Scheiben, Räder, Lichter."""
	L = Local(acc, x, z, f, y0)
	L.box(-0.88, 0.88, -1.95, 1.95, 0.3, 0.85, paint)
	L.hull([(u, v, h) for u in (-0.8, 0.8) for v, h in ((-1.25, 0.85), (0.75, 0.85), (-1.0, 1.42), (0.35, 1.42))], paint)
	L.hull([(u, v, h) for u in (-0.82, 0.82) for v, h in ((-1.15, 0.9), (0.68, 0.9), (-0.95, 1.36), (0.3, 1.36))], "Glass")
	for u in (-0.84, 0.84):
		for v in (-1.3, 1.25):
			L.hull([(u + du, v + 0.34 * math.cos(t), 0.34 + 0.34 * math.sin(t)) for t in (i * 0.785 for i in range(8)) for du in (-0.12, 0.12)], "Tire")
	for u in (-0.6, 0.6):
		L.box(u - 0.18, u + 0.18, 1.94, 1.97, 0.6, 0.72, "HeadLight")
		L.box(u - 0.18, u + 0.18, -1.97, -1.94, 0.6, 0.72, "TailLight")


def harbor(acc):
	z = (S1 + S2) / 2
	acc.box(B(EX + 22, z, 0.12), (30.0, S1 - S2 + 2 * O, 0.24), "Sidewalk")
	for k in range(3):  # Steg in die Bucht
		pass
	x0, x1 = EX + 36, 232.0
	acc.box(B((x0 + x1) / 2, z, 0.3), (x1 - x0, 3.6, 0.2), "Wood")
	for x in range(int(x0), int(x1), 4):
		for s in (-1.7, 1.7):
			acc.cyl(B(x, z + s, -1.2), 0.18, 3.2, "Wood", 6)
	for i, (bx, bz) in enumerate(((x0 + 18, z + 5.5), (x0 + 36, z - 5.5), (x0 + 52, z + 5.5))):
		Lb = Local(acc, bx, bz, (1, 0), -0.75)
		Lb.hull([(u * k, v, h) for u, v, h in ((1.4, -3.2, 0.0), (1.6, -2.0, 0.9), (1.6, 2.0, 0.9), (0.0, 3.6, 1.0), (1.0, 2.6, 0.2))
			for k in (-1, 1)], AWN[i])
		Lb.box(-1.4, 1.4, -2.6, 2.0, 0.85, 0.95, "Wood")
		Lb.box(-0.8, 0.8, -1.6, 0.2, 0.95, 2.0, "White")
		Lb.box(-0.82, 0.82, -1.62, 0.22, 1.4, 1.85, "Glass")
	for k in range(9):  # Parkplatz am Hafen
		for row, f in ((EX + 14, (1, 0)), (EX + 30, (-1, 0))):
			if random.random() < 0.75:
				parked_car(acc, row, z - 13 + k * 3.0, f, random.choice(PARKED), 0.24)
	for x in (EX + 9, EX + 21, EX + 33):
		lamp(acc, x, z + 18, (0, 1), 0.24)
		bench(acc, x + 5, z + 18, (1, 0), 0.24)


def build_town():
	acc = Acc()
	streets, walks = build_streets()
	police(acc)
	fire_station(acc)
	gas_station(acc)
	gx, gz = (W.GAS[0] + W.GAS[2]) / 2, (W.GAS[1] + W.GAS[3]) / 2
	parked_car(acc, gx - 2.5, gz + 1.6, (1, 0), PARKED[1], 0.07)
	parked_car(acc, gx + 3.0, gz - 1.6, (-1, 0), PARKED[3], 0.07)
	market(acc, walks)
	harbor(acc)
	ax0, az0, ax1, az1 = BLOCK_A
	bx0, bz0, bx1, bz1 = BLOCK_B
	# Block A: Häuser an der Weststraße (Front West) + Café am Markt-Nordrand + Häuser an S1/S2
	for k in range(5):
		house(acc, ax0 + 5.5, az0 + 7 + k * 11.2, (-1, 0), 9.5, 9.0, random.choice((2, 2, 3)))
	house(acc, -32, az1 - 5.5, (0, 1), 10.0, 8.5, 2, shop=AWN[1])
	house(acc, -32, az0 + 5.5, (0, -1), 10.0, 8.5, 3, shop=AWN[0])
	cafe_terrace(acc, -12, W.MARKET[1] + 3.0, (0, 1), 3)
	house(acc, -4, az0 + 4.4, (0, 1), 16.0, 7.0, 2, wall=WALLS[6], shop=AWN[3])
	# Block B: Polizei, Feuerwehr (Süd), Häuserzeile Nord (Front S2), Ost (Front Hafen)
	for k in range(8):
		house(acc, bx0 + 6 + k * 11.6, bz0 + 5.5, (0, -1), 10.0, 9.0, random.choice((2, 3)), shop=AWN[k % 4] if k in (0, 3) else None)
	for k in range(3):
		house(acc, bx1 - 5.5, bz1 - 7 - k * 11.0, (1, 0), 9.0, 9.5, 2)
	house(acc, 104, bz1 - 6, (0, 1), 10.0, 9.0, 2)
	for tx, tz in ((60, -318), (75, -322), (90, -316), (110, -324), (45, -320)):
		tree(acc, tx, tz, 0.0, random.uniform(0.9, 1.2))
	# Außen: Nordseite S2 (Front Süd) und Südseite S1 (Front Nord), Hauptstraße Nord
	for x in list(range(-50, 10, 12)) + list(range(32, 126, 12)):
		house(acc, x, S2 - O - 6.5, (0, 1), 10.0, 9.0, random.choice((2, 2, 3)), shop=AWN[(x // 12) % 4] if x in (32, -2) else None)
	for x in list(range(32, 126, 12)):
		house(acc, x, S1 + O + 6.0, (0, -1), 10.0, 8.0, 2, shop=AWN[2] if x == 32 else None)
	cafe_terrace(acc, 32, S1 + O + 0.9, (0, -1), 2)
	for z in (-372, -384):
		house(acc, X - O - 6, z, (1, 0), 9.0, 10.0, 2)
		house(acc, X + O + 6, z, (-1, 0), 9.0, 10.0, 2)
	for x in (-50, -38):
		house(acc, x, S1 + O + 6.0, (0, -1), 10.0, 8.0, 2)
	# Laternen, Hydranten, Blumenkästen, Mülleimer, Schilder
	for z in range(-254, -392, -16):
		for s in (-1, 1):
			if abs(z - S1) > 8 and abs(z - S2) > 8:
				lamp(acc, X + s * (HW + SW - 0.4), z + (8 if s > 0 else 0), (-s, 0))
				if (z // 16) % 2 == 0:
					planter(acc, X + s * (HW + SW - 0.6), z - 4)
	for zz, s in ((S1, 1), (S2, -1), (S1, -1), (S2, 1)):
		for x in list(range(int(WX) + 8, int(X) - 6, 18)) + list(range(int(X) + 10, int(EX) - 4, 18)):
			lamp(acc, x, zz + s * (HW + SW - 0.4), (0, -s))
	for jx, jz in ((X - O + 0.6, S1 + O - 0.6), (X + O - 0.6, S2 - O + 0.6), (WX - O + 0.6, S1 + O - 0.6), (EX + O - 0.6, S2 - O + 0.6),
			(X + O - 0.6, S1 + O - 0.6)):
		hydrant(acc, jx, jz)
	for x, z in ((X - O + 0.6, S1 - O - 1.5), (X + O - 0.6, S2 + O + 1.5), (-20, S1 - O + 0.6), (70, S2 + O - 0.6)):
		bin_(acc, x, z)
	for jz in (S1, S2):
		for s in (-1, 1):
			sign(acc, X + s * 12, jz + s * (HW + 0.6), (0, s), "prio")
		sign(acc, X - O + 0.5, jz - O + 0.5, (1, 0), "name", txt="Marktstr." if jz == S1 else "Bergstr.")
	sign(acc, X + O - 0.3, MAIN_Z[0] + 2, (0, 1), "town", 0.0, "Talhausen")
	sign(acc, X - O + 0.3, MAIN_Z[1] - 2, (0, -1), "town", 0.0, "Talhausen")
	return [streets, acc.finish("Town", smooth_angle=0, bev=0.035)], walks


# ---------- Fahrzeuge + Passant ----------
def vehicle(name, kind):
	root = empty(name, (0, 0, 0))
	a = Acc()
	H = a.hull
	if kind == "fire":
		H([(x, y, z) for x in (-1.2, 1.2) for y in (-4.2, 4.0) for z in (0.55, 1.0)], "Trim")
		H([(x, y, z) for x in (-1.25, 1.25) for y, z in ((2.2, 0.8), (2.2, 3.0), (4.2, 0.8), (4.15, 2.6))], "FireRed")
		H([(x, y, z) for x in (-1.26, 1.26) for y, z in ((2.6, 1.9), (2.6, 2.75), (4.05, 1.9), (4.0, 2.5))], "Glass")
		H([(x, y, z) for x in (-1.25, 1.25) for y in (-4.3, 2.1) for z in (0.8, 2.9)], "FireRed")
		H([(x, y, z) for x in (-1.27, 1.27) for y in (-4.3, 2.1) for z in (1.3, 1.5)], "White")
		for s in (-1, 1):
			for y in (-3.0, -1.6, 0.2, 1.6):
				H([(s * 1.27, y + u, z) for u in (0.0, 1.2) for z in (1.6, 2.7)] + [(s * 1.24, y + u, z) for u in (0.0, 1.2) for z in (1.6, 2.7)], "Silver")
		H([(x, y, z) for x in (-0.55, 0.55) for y in (-4.6, 1.8) for z in (3.0, 3.25)], "Silver")
		for x in (-0.5, 0.5):
			H([(x + u, y, z) for u in (-0.05, 0.05) for y in (-4.6, 1.8) for z in (3.25, 3.45)], "Silver")
		wheels = [(-2.9, 0.5), (-1.6, 0.5), (2.9, 0.5)]
		bar_y, bar_z, bw = 3.0, 3.05, 1.0
	else:
		paint = "Paint" if kind == "civil" else "Silver"
		H([(x, y, z) for x in (-0.88, 0.88) for y, z in ((-2.25, 0.35), (-2.2, 0.98), (2.25, 0.38), (2.15, 0.86))], paint)
		H([(x, y, z) for x in (-0.8, 0.8) for y, z in ((-1.75, 0.95), (-1.35, 1.52), (0.75, 1.52), (1.3, 0.95))], paint)
		H([(x, y, z) for x in (-0.82, 0.82) for y, z in ((-1.65, 1.0), (-1.3, 1.45), (0.7, 1.45), (1.2, 1.0))], "Glass")
		if kind == "police":
			H([(x, y, z) for x in (-0.89, 0.89) for y in (-2.0, 2.0) for z in (0.62, 0.86)], "PoliceBlue")
			H([(x, y, z) for x in (-0.81, 0.81) for y in (-1.2, 0.6) for z in (1.52, 1.55)], "PoliceBlue")
		H([(x, y, z) for x in (-0.89, 0.89) for y in (-2.3, -2.15) for z in (0.3, 0.5)], "Trim")
		H([(x, y, z) for x in (-0.89, 0.89) for y in (2.2, 2.3) for z in (0.3, 0.5)], "Trim")
		wheels = [(-1.4, 0.34), (1.4, 0.34)]
		bar_y, bar_z, bw = -0.3, 1.55, 0.55
	for s in (-1, 1):
		for y, r in wheels:
			w = r * (1.2 if kind == "fire" else 1.0)
			for a2, m in ((0.62 if kind != "fire" else 1.0, "Tire"),):
				H([(s * aa, y + w * math.cos(t), w + w * math.sin(t) - (0 if kind != "fire" else 0)) for aa in (a2, a2 + 0.28) for t in (k * 0.524 for k in range(12))], "Tire")
			H([(s * (a2 + 0.29), y + w * 0.55 * math.cos(t), w + w * 0.55 * math.sin(t)) for t in (k * 0.524 for k in range(12))]
				+ [(s * (a2 + 0.25), y + w * 0.55 * math.cos(t), w + w * 0.55 * math.sin(t)) for t in (k * 0.524 for k in range(12))], "Rim")
		fy = 4.22 if kind == "fire" else 2.27
		H([(s * 0.62 + u, fy + v, z) for u in (-0.2, 0.2) for v in (-0.05, 0.03) for z in ((0.95, 1.12) if kind == "fire" else (0.72, 0.84))], "HeadLight")
		ry = -4.32 if kind == "fire" else -2.27
		H([(s * 0.66 + u, ry + v, z) for u in (-0.18, 0.18) for v in (-0.03, 0.05) for z in ((1.0, 1.2) if kind == "fire" else (0.74, 0.88))], "TailLight")
	body = a.finish("Body", smooth_angle=0, bev=0.04)
	body.parent = root
	if kind != "civil":  # Lichtbalken mit zwei getrennten Blaulicht-Meshes (in Godot blinkend)
		bar = Acc()
		bar.hull([(x, bar_y + y, bar_z + z) for x in (-bw, bw) for y in (-0.18, 0.18) for z in (0.0, 0.08)], "Trim")
		bar.finish("LightBar", bev=0.01).parent = root
		for nm, s in (("SirenL", -1), ("SirenR", 1)):
			sa = Acc()
			sa.hull([(s * x, bar_y + y, bar_z + z) for x in (0.08, bw - 0.05) for y in (-0.15, 0.15) for z in (0.08, 0.22)], "SirenBlue")
			sa.finish(nm, bev=0.015).parent = root
	return root


def pedestrian():
	a = Acc()
	H = a.hull
	for s in (-1, 1):
		H(sphere_pts((s * 0.1, 0, 0.05), 0.07, 6, 3, (1, 1.6, 0.6)), "Shoes")
		H([(s * 0.1 + u, v, z) for u in (-0.075, 0.075) for v in (-0.07, 0.07) for z in (0.08, 0.86)], "Pants")
	H(sphere_pts((0, 0, 1.12), 0.2, 8, 5, (1.15, 0.8, 1.55)), "Shirt")
	for s in (-1, 1):
		H([(s * 0.25 + u, v, z) for u in (-0.05, 0.05) for v in (-0.05, 0.05) for z in (0.82, 1.38)], "Shirt")
		H(sphere_pts((s * 0.25, 0, 0.8), 0.055, 6, 3), "Skin")
	H(sphere_pts((0, 0, 1.6), 0.13, 8, 5, (1, 1, 1.1)), "Skin")
	H(sphere_pts((0, -0.02, 1.68), 0.135, 8, 4, (1.02, 1.02, 0.8)), "Hair")
	return a.finish("Pedestrian", smooth_angle=50, bev=0.0)


# ---------- Verkehrsschleifen ----------
def rounded_loop(corners, r=7.5, step=1.0):
	"""Geschlossene Mittellinie durch Rechteck-Ecken mit Radius r."""
	pts, n = [], len(corners)
	for i in range(n):
		p0, p1, p2 = corners[i - 1], corners[i], corners[(i + 1) % n]
		d0 = ((p1[0] - p0[0]) / math.dist(p0, p1), (p1[1] - p0[1]) / math.dist(p0, p1))
		d1 = ((p2[0] - p1[0]) / math.dist(p1, p2), (p2[1] - p1[1]) / math.dist(p1, p2))
		a, b = (p1[0] - d0[0] * r, p1[1] - d0[1] * r), (p1[0] + d1[0] * r, p1[1] + d1[1] * r)
		for k in range(8):
			t = k / 8
			pts.append(((1 - t) ** 2 * a[0] + 2 * (1 - t) * t * p1[0] + t * t * b[0], (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * p1[1] + t * t * b[1]))
		q = corners[(i + 1) % n]
		e = (q[0] - d1[0] * r, q[1] - d1[1] * r)
		L = math.dist(b, e)
		m = max(1, int(L / step))
		pts += [(b[0] + (e[0] - b[0]) * k / m, b[1] + (e[1] - b[1]) * k / m) for k in range(m)]
	return pts


def lane_loop(center, off=W.LANE):
	n = len(center)
	out = []
	for i, p in enumerate(center):
		a, b = center[i - 1], center[(i + 1) % n]
		dx, dz = b[0] - a[0], b[1] - a[1]
		l = math.hypot(dx, dz) or 1
		out.append((round(p[0] - dz / l * off, 2), W.ROAD_Y, round(p[1] + dx / l * off, 2)))
	return out


town_objs, walks = build_town()
export(town_objs, f"{ROOT}/world/town.glb")
bpy.ops.object.select_all(action="DESELECT")
for nm, kind in (("CivilCar", "civil"), ("PoliceCar", "police"), ("FireTruck", "fire")):
	export([vehicle(nm, kind)], f"{ROOT}/vehicles/{nm.lower()}.glb" if kind == "civil" else f"{ROOT}/vehicles/{'police_car' if kind == 'police' else 'fire_truck'}.glb")
	bpy.ops.object.select_all(action="DESELECT")
export([pedestrian()], f"{ROOT}/world/pedestrian.glb")
loops = {
	"country": [[round(x, 2), W.ROAD_Y, round(z, 2)] for x, z in W.traffic_loop()],
	"town_a": lane_loop(rounded_loop([(X, S1), (WX, S1), (WX, S2), (X, S2)])),
	"town_b": lane_loop(rounded_loop([(X, S2), (EX, S2), (EX, S1), (X, S1)])),
}
json.dump({"loops": loops, "junctions": [[x, W.ROAD_Y, z] for x, z in W.JUNCTIONS], "junction_radius": 8.0,
	"sidewalks": [[[round(x, 2), RY + CH, round(z, 2)] for x, z in w] for w in walks]}, open(f"{ROOT}/world/town_traffic.json", "w"))
print("world_town ok")
