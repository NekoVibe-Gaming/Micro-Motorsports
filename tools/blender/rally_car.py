# Klasse 2: kompaktes Rallye-/Bergrenn-Auto (modular) – headless: python3 tools/blender/rally_car.py [-- out_dir [render_dir]]
# Achsen wie Kart: Blender +Y = vorne (Godot -Z), -X = links (Fahrer links). 1 BU = 1 m.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mm_lib import *

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "assets/models/cars/rally"
RENDER = argv[1] if len(argv) > 1 else ""

mat("Paint", (0.12, 0.42, 0.80), 0.35)
mat("Trim", (0.07, 0.07, 0.08), 0.75)
mat("Lamp", (1.0, 0.93, 0.70), 0.15)
mat("TailLight", (0.85, 0.08, 0.05), 0.2)
g = mat("Glass", (0.10, 0.14, 0.18), 0.05, 0.2)
g.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.35
g.surface_render_method = "BLENDED"

# ---------- Maße (m) ----------
FY, RY, TX = 1.22, -1.23, 0.74     # Achsen, Spur halb
WR, WW = 0.32, 0.22                # Rad Radius/Breite
MOUNTS = {
	"Mount_ENGINE": (0.0, 1.15, 0.84),
	"Mount_AERO": (0.0, -1.02, 1.30),
	"Mount_DRIVER": (-0.36, -0.28, 0.46),
	"Mount_TIRES_FL": (-TX, FY, WR), "Mount_TIRES_FR": (TX, FY, WR),
	"Mount_TIRES_RL": (-TX, RY, WR), "Mount_TIRES_RR": (TX, RY, WR),
}


def mirror(name, pts, m, bev=0.03, seg=3):
	"""Symmetrischer Hull aus Punkten mit x >= 0."""
	return hull(name, pts + [(-x, y, z) for x, y, z in pts], m, bev, seg)


# ---------- Chassis ----------
def build_chassis():
	body = [
		# Grundkörper: kurze Front, steile Frontscheibe, Schrägheck
		mirror("core", [(0.66, 1.90, 0.34), (0.66, 1.92, 0.62), (0.68, 0.72, 0.88), (0.70, -1.86, 0.34),
			(0.68, -1.88, 0.96), (0.72, 0.0, 0.34), (0.72, 0.0, 0.88)], "Paint", 0.06, 3),
		mirror("sill", [(0.82, 0.80, 0.34), (0.82, -0.82, 0.34), (0.80, 0.80, 0.62), (0.80, -0.82, 0.64), (0.6, 0.8, 0.34), (0.6, -0.82, 0.34)], "Paint", 0.04),
		# Dach + Heckklappe
		mirror("roof", [(0.60, 0.05, 1.28), (0.60, -1.00, 1.30), (0.58, 0.05, 1.33), (0.58, -1.00, 1.34)], "Paint", 0.04),
		mirror("hatch", [(0.62, -1.00, 1.30), (0.68, -1.86, 0.94), (0.62, -1.02, 1.34), (0.68, -1.90, 0.98)], "Paint", 0.03),
	]
	for sy, y in ((1, FY), (-1, RY)):  # Kotflügel-Verbreiterungen
		for sx in (-1, 1):
			body.append(hull(f"flare{sy}{sx}", [(sx * a, y + b, c) for a in (0.60, 0.92) for b in (-0.50, 0.50) for c in (0.56, 0.72)]
				+ [(sx * 0.92, y + b, 0.46) for b in (-0.42, 0.42)], "Paint", 0.05, 3))
	trim = [mirror("bumpF", [(0.84, 1.88, 0.30), (0.84, 2.02, 0.30), (0.84, 1.88, 0.52), (0.82, 2.00, 0.50)], "Trim", 0.04),
		mirror("bumpR", [(0.84, -1.84, 0.30), (0.84, -1.98, 0.30), (0.84, -1.84, 0.54), (0.82, -1.96, 0.52)], "Trim", 0.04),
		box("skid", (1.0, 0.9, 0.03), (0, 1.55, 0.31), "Engine", 0.01),
		mirror("grille", [(0.42, 2.00, 0.50), (0.42, 1.92, 0.62)], "Trim", 0.015)]
	frame = []
	for s in (-1, 1):
		frame += [tube(f"pA{s}", (s * 0.69, 0.72, 0.86), (s * 0.59, 0.06, 1.31), 0.045, "Paint"),
			tube(f"pB{s}", (s * 0.71, -0.38, 0.86), (s * 0.60, -0.42, 1.31), 0.05, "Paint"),
			tube(f"cageA{s}", (s * 0.56, 0.55, 0.40), (s * 0.52, 0.02, 1.24), 0.025),
			tube(f"cageB{s}", (s * 0.58, -0.45, 0.40), (s * 0.54, -0.45, 1.24), 0.025),
			tube(f"cageS{s}", (s * 0.54, -0.45, 1.24), (s * 0.52, 0.02, 1.24), 0.025),
			box(f"mirror{s}", (0.14, 0.06, 0.08), (s * 0.80, 0.62, 0.94), "Paint", 0.02),
			box(f"flap{s}F", (0.30, 0.02, 0.22), (s * TX, FY - 0.52, 0.22), "Accent", 0.005),
			box(f"flap{s}R", (0.30, 0.02, 0.22), (s * TX, RY - 0.52, 0.22), "Accent", 0.005),
			hull(f"head{s}", sphere_pts((s * 0.52, 1.95, 0.62), 0.09, 10, 5, (1.3, 0.4, 0.8)), "Lamp", 0, 0),
			box(f"tail{s}", (0.20, 0.04, 0.12), (s * 0.55, -1.90, 0.80), "TailLight", 0.01),
			cyl(f"door{s}", 0.14, 0.02, (s * 0.735, -0.12, 0.72), "X", "Accent", 20, 0.004),
			box(f"stripe{s}", (0.012, 3.0, 0.07), (s * 0.76, 0.05, 0.40), "Accent", 0.003)]
	frame += [tube("cageMain", (-0.54, -0.45, 1.24), (0.54, -0.45, 1.24), 0.025),
		tube("cageX", (-0.58, -0.45, 0.40), (0.54, -0.45, 1.24), 0.022),
		tube("exhaust", (0.45, -1.70, 0.32), (0.45, -2.02, 0.34), 0.05, "Exhaust"),
		box("roofVent", (0.26, 0.24, 0.05), (0, -0.25, 1.35), "Trim", 0.015),
		# Cockpit: Sitze, Armaturenbrett, Lenkrad (links)
		hull("seatL", [(a, b, c) for a in (-0.56, -0.16) for b in (-0.52, -0.05) for c in (0.36, 0.50)] +
			[(a, -0.62, 1.05) for a in (-0.54, -0.18)], "Seat", 0.04),
		hull("seatR", [(a, b, c) for a in (0.16, 0.56) for b in (-0.52, -0.05) for c in (0.36, 0.50)] +
			[(a, -0.62, 1.05) for a in (0.18, 0.54)], "Seat", 0.04),
		box("dash", (1.32, 0.28, 0.16), (0, 0.62, 0.84), "Trim", 0.03),
		tube("column", (-0.36, 0.55, 0.78), (-0.36, 0.17, 0.70), 0.02),
		torus("steer", 0.16, 0.02, (-0.36, 0.13, 0.71), math.radians(-62), "Seat"),
		hull("glassF", [(x, y, z) for x in (-0.62, 0.62) for y, z in ((0.70, 0.88), (0.08, 1.29), (0.66, 0.88), (0.04, 1.29))], "Glass", 0, 0),
		hull("glassR", [(x, y, z) for x in (-0.58, 0.58) for y, z in ((-1.05, 1.29), (-1.62, 1.04), (-1.08, 1.27), (-1.62, 1.00))], "Glass", 0, 0)]
	root = empty("RallyChassis", (0, 0, 0))
	for n, parts in (("Body", body), ("Trim", trim), ("Frame", frame)):
		join(n, parts).parent = root
	for n, p in MOUNTS.items():
		empty(n, p, root)
	return root


# ---------- Räder (Origin = Radzentrum, Achse X) ----------
def build_wheel(name, gravel):
	parts = [cyl("tire", WR, WW, (0, 0, 0), "X", "Tire", 28, 0.06, 3),
		cyl("rim", WR * 0.62, WW + 0.012, (0, 0, 0), "X", "Accent" if gravel else "Rim", 20, 0.01),
		cyl("hub", WR * 0.16, WW + 0.03, (0, 0, 0), "X", "Frame", 10, 0.006)]
	rim = "Accent" if gravel else "Rim"
	for i in range(6):  # Speichen
		a = 2 * math.pi * i / 6
		parts.append(tube(f"sp{i}", (WW / 2 + 0.004, 0, 0), (WW / 2 + 0.004, math.sin(a) * WR * 0.58, math.cos(a) * WR * 0.58), 0.022, rim))
	if gravel:  # Stollen: oben anlegen, um die Radachse drehen
		for i in range(20):
			for sx in (-1, 1):
				k = box(f"knob{i}{sx}", (WW * 0.40, 0.085, 0.05), (sx * WW * 0.23, 0, WR), "Tire", 0.008)
				k.data.transform(Matrix.Rotation(2 * math.pi * (i + 0.5 * (sx > 0)) / 20, 4, "X"))
				parts.append(k)
	return join(name, parts, smooth_angle=45)


# ---------- Motor/Turbo (Origin = Mount_ENGINE, Haube) ----------
def build_engine(turbo):
	o = Vector(MOUNTS["Mount_ENGINE"])
	P = lambda x, y, z: (o.x + x, o.y + y, o.z + z)
	if not turbo:
		parts = [box(f"vent{i}", (0.10, 0.22, 0.03), P(s * 0.30, 0.0, -0.02), "Trim", 0.01) for i, s in enumerate((-1, 1))]
		return join("RallyEngine_Std", parts, origin=o)
	parts = [mirror("scoop", [(0.26, -0.35, -0.03), (0.26, 0.30, -0.06), (0.22, -0.35, 0.12), (0.22, 0.20, 0.03)], "Paint", 0.03),
		box("scoopMouth", (0.40, 0.03, 0.10), P(0, 0.22, 0.04), "Trim", 0.01),
		box("intercooler", (1.0, 0.06, 0.22), P(0, 0.80, -0.38), "Engine", 0.01),
		box("ic_core", (0.9, 0.02, 0.17), P(0, 0.84, -0.38), "Frame", 0.004),
		cyl("pipe", 0.045, 0.5, P(0.55, 0.55, -0.40), "Y", "Engine", 12, 0.006)]
	for s in (-1, 1):  # Zusatzscheinwerfer
		for i in (0, 1):
			parts.append(cyl(f"lamp{s}{i}", 0.085, 0.06, P(s * (0.14 + 0.22 * i), 0.78, -0.12), "Y", "Lamp", 16, 0.01))
			parts.append(cyl(f"lampR{s}{i}", 0.095, 0.05, P(s * (0.14 + 0.22 * i), 0.74, -0.12), "Y", "Frame", 16, 0.008))
	for p in parts[:1]:  # scoop (mirror) liegt noch lokal
		p.data.transform(Matrix.Translation(o))
	return join("RallyEngine_Turbo", parts, origin=o)


# ---------- Heckflügel (Origin = Mount_AERO, Dachkante) ----------
def build_wing(big):
	o = Vector(MOUNTS["Mount_AERO"])
	P = lambda x, y, z: (o.x + x, o.y + y, o.z + z)
	if not big:
		return join("RallyWing_Std", [hull("lip", [P(x, y, z) for x in (-0.6, 0.6) for y, z in ((0.02, 0.02), (-0.22, 0.04), (-0.22, 0.0), (0.02, -0.02))], "Paint", 0.01)], origin=o)
	parts = [hull("blade", [P(x, y, z) for x in (-0.86, 0.86) for y, z in ((-0.20, 0.28), (-0.62, 0.34), (-0.60, 0.40), (-0.22, 0.33))], "Paint", 0.015),
		hull("gurney", [P(x, y, z) for x in (-0.86, 0.86) for y, z in ((-0.60, 0.40), (-0.64, 0.40), (-0.60, 0.46), (-0.64, 0.46))], "Accent", 0.004)]
	for s in (-1, 1):
		parts += [box(f"plate{s}", (0.025, 0.56, 0.30), P(s * 0.87, -0.42, 0.33), "Frame", 0.01),
			hull(f"stand{s}", [P(s * a, y, z) for a in (0.40, 0.44) for y, z in ((-0.30, 0.30), (-0.44, 0.30), (-0.50, -0.30), (-0.62, -0.30))], "Frame", 0.006)]
	return join("RallyWing_Big", parts, origin=o)


chassis = build_chassis()
w_std, w_grv = build_wheel("RallyWheel_Std", False), build_wheel("RallyWheel_Gravel", True)
e_std, e_tur = build_engine(False), build_engine(True)
a_std, a_big = build_wing(False), build_wing(True)
driver = build_driver(MOUNTS["Mount_DRIVER"])
for o, f in ((w_std, "rally_wheel_std"), (w_grv, "rally_wheel_gravel"), (e_std, "rally_engine_std"), (e_tur, "rally_engine_turbo"),
		(a_std, "rally_wing_std"), (a_big, "rally_wing_big"), (driver, "rally_driver")):
	export([o], f"{OUT}/{f}.glb")

# Zusammenbau (Serienausstattung) wie beim Kart: Räder an Mounts, Teile an Mounts
mnt = {o.name: o for o in chassis.children}
for k in ("FL", "FR", "RL", "RR"):
	w = bpy.data.objects.new(f"Wheel_{k}", w_std.data)
	SC.collection.objects.link(w)
	w.parent = mnt[f"Mount_TIRES_{k}"]
	if k[1] == "L":
		w.rotation_euler = (0, 0, math.pi)
for o, m in ((e_std, "Mount_ENGINE"), (a_std, "Mount_AERO"), (driver, "Mount_DRIVER")):
	o.parent = mnt[m]
export([chassis], f"{OUT}/rally_car_assembled.glb")

if RENDER:
	for o, m in ((e_std, e_tur), (a_std, a_big)):  # Pro-Variante fürs Bild
		o.hide_render = True
		m.parent = o.parent
	for k in ("FL", "FR", "RL", "RR"):
		bpy.data.objects[f"Wheel_{k}"].data = w_grv.data
	for o in (w_std, w_grv):
		o.hide_render = True
	shot = render_setup()
	shot(f"{RENDER}/rally_front34.png", (4.2, 5.2, 2.4), (0, 0, 0.7))
	shot(f"{RENDER}/rally_rear34.png", (-4.4, -5.0, 2.8), (0, -0.2, 0.8))
	shot(f"{RENDER}/rally_wheel.png", (2.0, 2.6, 0.5), (0.74, 1.22, 0.32))
	shot(f"{RENDER}/rally_driver.png", (-2.6, 0.9, 1.6), (-0.36, -0.2, 0.95))
