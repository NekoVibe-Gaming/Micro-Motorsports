# Region 2 Gebirge: Spezialisten-Werkstatt "Schotter-Tuner" (Empty Mount_CAR) + Renntransporter (Deko-Verkehr).
# Headless: python3 tools/blender/hillclimb_props.py [-- out_root [render_dir]]
# Werkstatt: Tor nach Blender +Y (Godot -Z). Transporter: Fahrtrichtung +Y. Origin = Bodenmitte.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mm_lib import *

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ROOT = argv[0] if argv else "assets/models"
RENDER = argv[1] if len(argv) > 1 else ""
for n, c, r in (("Wood", (0.50, 0.30, 0.15), 0.8), ("WoodDark", (0.34, 0.22, 0.14), 0.8), ("Stone", (0.62, 0.60, 0.56), 0.9),
		("Roof", (0.30, 0.32, 0.36), 0.6), ("Floor", (0.45, 0.44, 0.42), 0.9), ("Gravel", (0.62, 0.47, 0.32), 0.95),
		("Sign", (0.97, 0.78, 0.15), 0.5), ("Text", (0.10, 0.08, 0.07), 0.5), ("Glass", (0.25, 0.35, 0.42), 0.1),
		("Lamp", (1.0, 0.93, 0.70), 0.2), ("Trim", (0.07, 0.07, 0.08), 0.75)):
	mat(n, c, r)


def text(body, loc, size, m="Text"):
	bpy.ops.object.text_add(location=loc, rotation=(math.radians(90), 0, math.pi))
	t = bpy.context.object
	t.data.body, t.data.align_x, t.data.align_y = body, "CENTER", "CENTER"
	t.data.size, t.data.extrude = size, 0.015
	t.data.materials.append(mat(m))
	return t


# ---------- Werkstatt 12 x 9 m, Satteldach, Tor 6 x 3.4 ----------
def build_workshop():
	W, D, H, OW, OH, T = 12.0, 9.0, 3.8, 6.0, 3.4, 0.3
	p = [box("floor", (W, D, 0.12), (0, 0, 0.06), "Floor", 0),
		box("apron", (8.0, 8.0, 0.06), (0, D / 2 + 4.0, 0.03), "Gravel", 0),
		box("back", (W, T, H), (0, -D / 2 + T / 2, H / 2), "Wood", 0.03),
		box("lintel", (OW, T, H - OH), (0, D / 2 - T / 2, OH + (H - OH) / 2), "Wood", 0.03)]
	for s in (-1, 1):
		pw = (W - OW) / 2
		p += [box(f"side{s}", (T, D, H), (s * (W / 2 - T / 2), 0, H / 2), "Wood", 0.03),
			box(f"plinth{s}", (T + 0.12, D + 0.12, 0.7), (s * (W / 2 - T / 2), 0, 0.35), "Stone", 0.04),
			box(f"front{s}", (pw, T, H), (s * (OW / 2 + pw / 2), D / 2 - T / 2, H / 2), "Wood", 0.03),
			box(f"beam{s}", (0.25, 0.4, OH), (s * (OW / 2 + 0.12), D / 2, OH / 2), "WoodDark", 0.03),
			box(f"win{s}", (1.6, 0.08, 1.0), (s * (OW / 2 + pw / 2), D / 2 + 0.02, 2.2), "Glass", 0.02),
			box(f"winF{s}", (1.8, 0.1, 0.12), (s * (OW / 2 + pw / 2), D / 2 + 0.03, 1.66), "WoodDark", 0.01),
			# Satteldach (Firstlinie entlang Y), Überstand
			hull(f"roof{s}", [(s * a, y, z) for y in (-D / 2 - 0.6, D / 2 + 0.8) for a, z in ((0, H + 2.2), (W / 2 + 0.7, H - 0.2), (0, H + 2.42), (W / 2 + 0.7, H + 0.02))], "Roof", 0.03),
			hull(f"gable{s}", [(x, s * (D / 2 - T / 2) + dy, z) for dy in (-T / 2, T / 2) for x, z in ((-W / 2, H), (W / 2, H), (0, H + 2.2))], "Wood", 0.02)]
		# Reifenregal mit Stollenreifen
		for j in range(3):
			for k in range(3):
				p.append(cyl(f"tire{s}{j}{k}", 0.34, 0.24, (s * (W / 2 - 0.7), -D / 2 + 1.2 + k * 0.8, 0.35 + j * 0.75), "Y", "Tire", 16, 0.05))
		p.append(box(f"rack{s}", (0.9, 2.6, 0.06), (s * (W / 2 - 0.7), -D / 2 + 2.0, 0.0 + 0.7), "WoodDark", 0.01))
	p += [box("bench", (4.0, 0.8, 0.95), (0, -D / 2 + T + 0.45, 0.47), "WoodDark", 0.02),
		box("sign", (6.4, 0.14, 1.0), (0, D / 2 + 0.1, H + 0.75), "Sign", 0.04),
		box("lampbar", (3.0, 0.2, 0.08), (0, 0, H - 0.1), "Lamp", 0.01),
		box("stripeL", (0.5, 0.16, 1.0), (-3.0, D / 2 + 0.11, H + 0.75), "Paint", 0.01),
		box("stripeR", (0.5, 0.16, 1.0), (3.0, D / 2 + 0.11, H + 0.75), "Paint", 0.01),
		text("SCHOTTER-TUNER", (0, D / 2 + 0.2, H + 0.75), 0.58)]
	for i in range(5):  # Holzfässer/Kanister am Rand
		p.append(cyl(f"can{i}", 0.25, 0.7, (W / 2 + 0.6, D / 2 - 0.6 - i * 0.6, 0.35), "Z", "Paint" if i % 2 else "Sign", 12, 0.02))
	g = join("WorkshopGravel", p, smooth_angle=30)
	m = empty("Mount_CAR", (0, 0.6, 0.12), g)
	return g


# ---------- Renntransporter: Zugmaschine + Koffer (Body = lackierbar) ----------
def build_transporter():
	body = [hull("cab", [(x, y, z) for x in (-1.2, 1.2) for y, z in ((5.6, 0.7), (3.6, 0.7), (5.6, 2.6), (3.6, 3.3), (5.3, 3.2))], "Paint", 0.12, 3),
		box("box", (2.5, 9.6, 2.9), (0, -1.6, 2.35), "Paint", 0.1)]
	trim = [box("chassis", (1.6, 12.6, 0.4), (0, -0.6, 0.65), "Trim", 0.02),
		box("bumper", (2.5, 0.3, 0.45), (0, 5.75, 0.75), "Trim", 0.05),
		hull("wind", [(x, y, z) for x in (-1.1, 1.1) for y, z in ((5.58, 2.0), (5.36, 3.0), (5.62, 2.0), (5.40, 3.0))], "Glass", 0, 0),
		box("stripe", (2.54, 9.0, 0.35), (0, -1.6, 2.2), "Accent", 0.02),
		box("visor", (2.3, 0.4, 0.15), (0, 5.3, 3.25), "Trim", 0.03)]
	for s in (-1, 1):
		trim += [box(f"head{s}", (0.4, 0.06, 0.2), (s * 0.85, 5.77, 1.05), "Lamp", 0.02),
			box(f"mirror{s}", (0.08, 0.15, 0.4), (s * 1.35, 5.2, 2.5), "Trim", 0.02)]
		for y in (4.6, 1.0, -4.6, -5.8):
			trim.append(cyl(f"wh{s}{y}", 0.52, 0.42, (s * 1.0, y, 0.52), "X", "Tire", 16, 0.08))
			trim.append(cyl(f"rim{s}{y}", 0.3, 0.44, (s * 1.0, y, 0.52), "X", "Rim", 12, 0.02))
	root = empty("Transporter", (0, 0, 0))
	for n, parts in (("Body", body), ("Trim", trim)):
		join(n, parts, smooth_angle=30).parent = root
	t = text("RACING", (1.28, -1.6, 2.9), 0.7, "Accent")
	t.rotation_euler = (math.radians(90), 0, math.radians(90))
	join("Logo", [t]).parent = root
	return root


ws = build_workshop()
export([ws], f"{ROOT}/buildings/workshop_gravel.glb")
tr = build_transporter()
export([tr], f"{ROOT}/vehicles/transporter.glb")
if RENDER:
	tr.location = (14, 6, 0)
	tr.rotation_euler = (0, 0, 0.5)
	shot = render_setup(ground=80)
	shot(f"{RENDER}/workshop_gravel.png", (18, 26, 10), (4, 2, 2.4), 30)
