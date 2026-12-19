# Starter-Go-Kart (modular) – headless: blender -b -P tools/blender/kart_starter.py -- <out_dir> [render_dir]
# Achsen: Blender +Y = Fahrtrichtung -> glTF/Godot -Z. 1 BU = 1 m. Z up -> Godot +Y.
import bpy, bmesh, sys, math
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "assets/models/karts/starter"
RENDER = argv[1] if len(argv) > 1 else ""

bpy.ops.wm.read_factory_settings(use_empty=True)
SC = bpy.context.scene

# ---------- Materialien (klare Slots) ----------
PAL = {
	"Paint": ((0.93, 0.33, 0.08), 0.45, 0.0),
	"Accent": ((0.95, 0.90, 0.78), 0.5, 0.0),
	"Frame": ((0.12, 0.12, 0.14), 0.35, 0.8),
	"Seat": ((0.05, 0.05, 0.06), 0.7, 0.0),
	"Tire": ((0.06, 0.06, 0.065), 0.85, 0.0),
	"Rim": ((0.78, 0.78, 0.80), 0.3, 0.9),
	"Engine": ((0.62, 0.64, 0.68), 0.35, 0.85),
	"Exhaust": ((0.20, 0.18, 0.17), 0.4, 0.9),
	"Suit": ((0.10, 0.32, 0.75), 0.6, 0.0),
	"SuitAccent": ((0.97, 0.80, 0.15), 0.6, 0.0),
	"Helmet": ((0.97, 0.97, 0.95), 0.25, 0.0),
	"Visor": ((0.03, 0.04, 0.06), 0.08, 0.3),
	"Gloves": ((0.08, 0.08, 0.09), 0.7, 0.0),
}
MAT = {}
for n, (c, r, m) in PAL.items():
	mt = bpy.data.materials.new(n)
	mt.use_nodes = True
	b = mt.node_tree.nodes["Principled BSDF"]
	b.inputs["Base Color"].default_value = (*c, 1)
	b.inputs["Roughness"].default_value = r
	b.inputs["Metallic"].default_value = m
	mt.diffuse_color = (*c, 1)
	MAT[n] = mt


def _obj(name, bm, mat):
	me = bpy.data.meshes.new(name)
	bm.to_mesh(me)
	bm.free()
	o = bpy.data.objects.new(name, me)
	SC.collection.objects.link(o)
	me.materials.append(MAT[mat])
	return o


def _bevel(o, w, seg=2, ang=40):
	if w <= 0:
		return o
	m = o.modifiers.new("Bevel", "BEVEL")
	m.width, m.segments, m.limit_method = w, seg, "ANGLE"
	m.angle_limit = math.radians(ang)
	m.harden_normals = True
	return o


def hull(name, pts, mat, bev=0.01, seg=2):
	bm = bmesh.new()
	for p in pts:
		bm.verts.new(p)
	bmesh.ops.convex_hull(bm, input=bm.verts)
	for f in bm.faces:
		f.smooth = False
	return _bevel(_obj(name, bm, mat), bev, seg)


def box(name, size, loc, mat, bev=0.01):
	sx, sy, sz = (s / 2 for s in size)
	return hull(name, [(loc[0] + x * sx, loc[1] + y * sy, loc[2] + z * sz)
		for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], mat, bev)


def sphere_pts(c, r, seg=10, rings=6, scale=(1, 1, 1)):
	pts = []
	for i in range(rings + 1):
		t = math.pi * i / rings
		for j in range(seg):
			p = 2 * math.pi * j / seg
			pts.append((c[0] + r * scale[0] * math.sin(t) * math.cos(p),
				c[1] + r * scale[1] * math.sin(t) * math.sin(p),
				c[2] + r * scale[2] * math.cos(t)))
	return pts


def capsule(name, a, b, ra, rb, mat, seg=10):
	return hull(name, sphere_pts(a, ra, seg) + sphere_pts(b, rb, seg), mat, 0, 0)


def blob(name, c, r, mat, scale=(1, 1, 1), seg=14, rings=8):
	return hull(name, sphere_pts(c, r, seg, rings, scale), mat, 0, 0)


def cyl(name, r, depth, loc, axis="X", mat="Frame", verts=16, bev=0.008, seg=2):
	bm = bmesh.new()
	bmesh.ops.create_cone(bm, cap_ends=True, segments=verts, radius1=r, radius2=r, depth=depth)
	rot = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}[axis]
	from mathutils import Euler
	bmesh.ops.rotate(bm, verts=bm.verts, matrix=Euler(rot).to_matrix())
	bmesh.ops.translate(bm, verts=bm.verts, vec=Vector(loc))
	return _bevel(_obj(name, bm, mat), bev, seg, 30)


def tube(name, a, b, r=0.018, mat="Frame"):
	a, b = Vector(a), Vector(b)
	d = b - a
	bm = bmesh.new()
	bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=r, radius2=r, depth=d.length)
	q = Vector((0, 0, 1)).rotation_difference(d.normalized())
	bmesh.ops.rotate(bm, verts=bm.verts, matrix=q.to_matrix())
	bmesh.ops.translate(bm, verts=bm.verts, vec=(a + b) / 2)
	return _obj(name, bm, mat)


def torus(name, R, r, loc, tilt_x, mat, maj=20, mnr=6):
	bm = bmesh.new()
	vs = []
	for i in range(maj):
		u = 2 * math.pi * i / maj
		row = []
		for j in range(mnr):
			v = 2 * math.pi * j / mnr
			row.append(bm.verts.new(((R + r * math.cos(v)) * math.cos(u), (R + r * math.cos(v)) * math.sin(u), r * math.sin(v))))
		vs.append(row)
	for i in range(maj):
		for j in range(mnr):
			bm.faces.new((vs[i][j], vs[(i + 1) % maj][j], vs[(i + 1) % maj][(j + 1) % mnr], vs[i][(j + 1) % mnr]))
	from mathutils import Matrix
	bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(tilt_x, 3, "X"))
	bmesh.ops.translate(bm, verts=bm.verts, vec=Vector(loc))
	return _obj(name, bm, mat)


def join(name, objs, origin=(0, 0, 0), smooth_angle=35):
	"""Modifier anwenden, zu einem Mesh vereinen (Materialslots bleiben), Origin setzen."""
	bpy.ops.object.select_all(action="DESELECT")
	for o in objs:
		o.select_set(True)
	bpy.context.view_layer.objects.active = objs[0]
	bpy.ops.object.convert(target="MESH")
	if len(objs) > 1:
		bpy.ops.object.join()
	o = bpy.context.view_layer.objects.active
	o.name = o.data.name = name
	bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth_angle))
	o.data.transform(__import__("mathutils").Matrix.Translation(-Vector(origin)))
	o.location = (0, 0, 0)
	return o


def empty(name, loc, parent=None):
	e = bpy.data.objects.new(name, None)
	e.empty_display_type, e.empty_display_size = "PLAIN_AXES", 0.08
	e.location = loc
	SC.collection.objects.link(e)
	e.parent = parent
	return e


# ---------- Maße (m) ----------
FY, RY = 0.52, -0.53          # Achsen
FX, RX = 0.55, 0.60           # Spur halb
FR, FW = 0.15, 0.14           # Vorderrad Radius/Breite
RR, RW = 0.17, 0.22
MOUNTS = {
	"Mount_ENGINE": (0.17, -0.40, 0.10),
	"Mount_AERO": (0.0, -0.80, 0.14),
	"Mount_DRIVER": (0.0, -0.14, 0.12),
	"Mount_TIRES_FL": (-FX, FY, FR), "Mount_TIRES_FR": (FX, FY, FR),
	"Mount_TIRES_RL": (-RX, RY, RR), "Mount_TIRES_RR": (RX, RY, RR),
}

# ---------- Chassis ----------
def build_chassis():
	body = [
		# Nase mit Frontspoiler-Wanne
		hull("nose", [(-0.46, 0.66, 0.05), (0.46, 0.66, 0.05), (-0.46, 0.86, 0.05), (0.46, 0.86, 0.05),
			(-0.40, 0.66, 0.20), (0.40, 0.66, 0.20), (-0.42, 0.84, 0.12), (0.42, 0.84, 0.12)], "Paint", 0.025, 3),
		# Frontverkleidung vor den Beinen
		hull("cowl", [(-0.20, 0.30, 0.07), (0.20, 0.30, 0.07), (-0.24, 0.62, 0.07), (0.24, 0.62, 0.07),
			(-0.14, 0.34, 0.30), (0.14, 0.34, 0.30), (-0.20, 0.60, 0.18), (0.20, 0.60, 0.18)], "Paint", 0.03, 3),
	]
	for s in (-1, 1):
		body.append(hull(f"pod{s}", [(s * 0.30, -0.32, 0.06), (s * 0.30, 0.30, 0.06), (s * 0.50, -0.28, 0.06), (s * 0.50, 0.24, 0.06),
			(s * 0.31, -0.26, 0.19), (s * 0.31, 0.22, 0.17), (s * 0.47, -0.22, 0.15), (s * 0.47, 0.18, 0.13)], "Paint", 0.03, 3))
	frame = [box("floor", (0.56, 1.30, 0.016), (0, 0.0, 0.065), "Frame", 0.006)]
	# Rohrrahmen
	for s in (-1, 1):
		frame += [tube(f"rail{s}", (s * 0.26, -0.70, 0.08), (s * 0.24, 0.62, 0.08)),
			tube(f"stubF{s}", (s * 0.24, FY, 0.09), (s * (FX - FW / 2 - 0.02), FY, FR), 0.016),
			tube(f"bumpF{s}", (s * 0.24, 0.62, 0.08), (s * 0.38, 0.78, 0.10)),
			tube(f"bumpR{s}", (s * 0.26, -0.70, 0.08), (s * 0.45, -0.80, 0.14), 0.02)]
		frame.append(cyl(f"kingpin{s}", 0.025, 0.08, (s * (FX - FW / 2 - 0.03), FY, FR), "Z", "Accent", 10))
	frame += [tube("crossF", (-0.24, 0.62, 0.08), (0.24, 0.62, 0.08)),
		tube("crossR", (-0.45, -0.80, 0.14), (0.45, -0.80, 0.14), 0.022),
		tube("axleR", (-RX + RW / 2, RY, RR), (RX - RW / 2, RY, RR), 0.022),
		cyl("sprocket", 0.07, 0.015, (0.36, RY, RR), "X", "Engine", 18),
		cyl("brakeDisc", 0.075, 0.012, (-0.30, RY, RR), "X", "Accent", 18),
		tube("column", (0, 0.50, 0.10), (0, 0.24, 0.36), 0.016),
		# Sitzschale
		hull("seatBase", [(-0.18, -0.30, 0.07), (0.18, -0.30, 0.07), (-0.17, 0.02, 0.07), (0.17, 0.02, 0.07),
			(-0.20, -0.32, 0.16), (0.20, -0.32, 0.16), (-0.19, 0.04, 0.17), (0.19, 0.04, 0.17)], "Seat", 0.03, 3),
		hull("seatBack", [(-0.20, -0.34, 0.12), (0.20, -0.34, 0.12), (-0.20, -0.26, 0.12), (0.20, -0.26, 0.12),
			(-0.18, -0.46, 0.52), (0.18, -0.46, 0.52), (-0.18, -0.39, 0.52), (0.18, -0.39, 0.52)], "Seat", 0.03, 3),
		# Startnummern-Tafel
		hull("plate", [(-0.17, 0.80, 0.13), (0.17, 0.80, 0.13), (-0.15, 0.73, 0.27), (0.15, 0.73, 0.27),
			(-0.17, 0.81, 0.14), (0.17, 0.81, 0.14), (-0.15, 0.74, 0.28), (0.15, 0.74, 0.28)], "Accent", 0.01),
		# Pedale
		box("pedalL", (0.05, 0.02, 0.09), (-0.08, 0.56, 0.13), "Engine", 0.006),
		box("pedalR", (0.05, 0.02, 0.09), (0.08, 0.56, 0.13), "Engine", 0.006),
	]
	root = empty("KartChassis", (0, 0, 0))
	b = join("Body", body); b.parent = root
	f = join("Frame", frame); f.parent = root
	# Lenkrad + Handschuhe als eigenes Objekt (Godot dreht es um die lokale Säulenachse = Godot +Y)
	from mathutils import Matrix
	c, tilt = Vector((0, 0.21, 0.38)), math.radians(-55)
	d = Vector(MOUNTS["Mount_DRIVER"])
	sw = join("SteeringWheel", [
		torus("steerWheel", 0.13, 0.017, c, tilt, "Seat"),
		box("steerHub", (0.10, 0.03, 0.06), (0, 0.22, 0.375), "Accent", 0.008),
		tube("spokeL", (-0.05, 0.22, 0.375), (-0.13, 0.21, 0.38), 0.012, "Seat"),
		tube("spokeR", (0.05, 0.22, 0.375), (0.13, 0.21, 0.38), 0.012, "Seat")] +
		[blob(f"glove{s}", d + Vector((s * 0.13, 0.33, 0.27)), 0.05, "Gloves", (1, 1.1, 0.9), 10, 6) for s in (-1, 1)],
		origin=c, smooth_angle=60)
	sw.data.transform(Matrix.Rotation(-tilt, 4, "X"))
	sw.location, sw.rotation_euler, sw.parent = c, (tilt, 0, 0), root
	for n, p in MOUNTS.items():
		empty(n, p, root)
	return root


# ---------- Räder (Origin = Radzentrum, Achse X) ----------
def build_wheel(name, r, w):
	parts = [cyl("tire", r, w, (0, 0, 0), "X", "Tire", 24, r * 0.28, 3),
		cyl("rim", r * 0.62, w + 0.012, (0, 0, 0), "X", "Rim", 16, 0.008),
		cyl("hub", r * 0.22, w + 0.04, (0, 0, 0), "X", "Accent", 10, 0.006)]
	for i in range(5):
		a = 2 * math.pi * i / 5
		parts.append(box(f"nut{i}", (w + 0.03, 0.018, 0.018), (0, math.cos(a) * r * 0.36, math.sin(a) * r * 0.36), "Frame", 0.003))
	return join(name, parts, smooth_angle=50)


# ---------- Motor (Origin = Mount_ENGINE) ----------
def build_engine():
	o = Vector(MOUNTS["Mount_ENGINE"])
	P = lambda x, y, z: (o.x + x, o.y + y, o.z + z)
	parts = [box("crank", (0.16, 0.20, 0.12), P(0, 0, 0.07), "Engine", 0.02),
		hull("cyl", [P(-0.06, -0.06, 0.12), P(0.06, -0.06, 0.12), P(-0.06, 0.06, 0.12), P(0.06, 0.06, 0.12),
			P(-0.05, -0.02, 0.30), P(0.05, -0.02, 0.30), P(-0.05, 0.08, 0.28), P(0.05, 0.08, 0.28)], "Engine", 0.012)]
	for i in range(5):
		parts.append(box(f"fin{i}", (0.15, 0.15, 0.012), P(0, 0.015 + i * 0.006, 0.15 + i * 0.03), "Engine", 0.004))
	parts += [cyl("cover", 0.07, 0.04, P(0.09, 0, 0.07), "X", "Accent", 16, 0.01),
		box("airbox", (0.10, 0.12, 0.09), P(0.13, 0.06, 0.13), "Paint", 0.025),
		blob("filter", P(0.20, 0.06, 0.13), 0.045, "Frame", (0.8, 1, 1), 10, 6),
		capsule("header", P(0.04, -0.06, 0.24), P(0.13, -0.16, 0.20), 0.025, 0.025, "Exhaust", 8),
		capsule("muffler", P(0.13, -0.18, 0.20), P(0.13, -0.38, 0.17), 0.055, 0.045, "Exhaust", 12),
		cyl("tip", 0.03, 0.05, P(0.13, -0.42, 0.17), "Y", "Rim", 12, 0.004)]
	return join("KartEngine_Starter", parts, origin=o)


# ---------- Heckspoiler (Origin = Mount_AERO) ----------
def build_spoiler():
	o = Vector(MOUNTS["Mount_AERO"])
	P = lambda x, y, z: (o.x + x, o.y + y, o.z + z)
	parts = [hull("wing", [P(-0.48, -0.08, 0.40), P(0.48, -0.08, 0.40), P(-0.48, 0.10, 0.37), P(0.48, 0.10, 0.37),
			P(-0.48, -0.06, 0.43), P(0.48, -0.06, 0.43), P(-0.48, 0.08, 0.47), P(0.48, 0.08, 0.47)], "Paint", 0.015),
		hull("flap", [P(-0.48, -0.12, 0.47), P(0.48, -0.12, 0.47), P(-0.48, -0.06, 0.45), P(0.48, -0.06, 0.45),
			P(-0.48, -0.12, 0.51), P(0.48, -0.12, 0.51), P(-0.48, -0.07, 0.49), P(0.48, -0.07, 0.49)], "Accent", 0.008)]
	for s in (-1, 1):
		parts += [box(f"end{s}", (0.02, 0.26, 0.15), P(s * 0.49, -0.01, 0.44), "Frame", 0.008),
			tube(f"strut{s}", P(s * 0.22, 0.0, 0.0), P(s * 0.22, 0.0, 0.40), 0.015, "Frame"),
			box(f"foot{s}", (0.06, 0.05, 0.03), P(s * 0.22, 0, 0.01), "Frame", 0.006)]
	return join("KartSpoiler_Starter", parts, origin=o)


# ---------- Fahrer (Origin = Mount_DRIVER / Hüfte) ----------
def build_driver():
	o = Vector(MOUNTS["Mount_DRIVER"])
	P = lambda x, y, z: (o.x + x, o.y + y, o.z + z)
	suit = [hull("torso", sphere_pts(P(0, -0.08, 0.15), 0.12, 10, 5, (1.25, 0.9, 1)) +
			sphere_pts(P(0, -0.15, 0.40), 0.13, 10, 5, (1.35, 0.85, 0.9)), "Suit", 0, 0),
		blob("pelvis", P(0, 0, 0.05), 0.12, "Suit", (1.3, 1.1, 0.7))]
	accent, gloves, shoes = [], [], []
	for s in (-1, 1):
		sh, el, ha = P(s * 0.17, -0.14, 0.44), P(s * 0.22, 0.06, 0.30), P(s * 0.13, 0.33, 0.27)
		hip, kn, ft = P(s * 0.09, 0.04, 0.04), P(s * 0.12, 0.34, 0.20), P(s * 0.09, 0.62, 0.06)
		suit += [capsule(f"uarm{s}", sh, el, 0.055, 0.045, "Suit"), capsule(f"farm{s}", el, ha, 0.045, 0.04, "Suit"),
			capsule(f"thigh{s}", hip, kn, 0.07, 0.06, "Suit"), capsule(f"shin{s}", kn, ft, 0.058, 0.05, "Suit")]
		accent.append(capsule(f"stripe{s}", P(s * 0.155, -0.12, 0.30), P(s * 0.14, -0.02, 0.06), 0.018, 0.018, "SuitAccent", 6))
		shoes.append(capsule(f"shoe{s}", P(s * 0.09, 0.60, 0.07), P(s * 0.09, 0.70, 0.09), 0.045, 0.04, "Gloves"))
	accent.append(capsule("collar", P(-0.05, -0.14, 0.52), P(0.05, -0.14, 0.52), 0.05, 0.05, "SuitAccent", 8))
	root = empty("Driver", P(0, 0, 0))
	sm = join("DriverSuit", suit + accent + shoes, origin=o, smooth_angle=60)  # Handschuhe am SteeringWheel
	hc = Vector(P(0, -0.11, 0.66))
	helmet = join("DriverHelmet", [
		blob("shell", hc, 0.15, "Helmet", (0.95, 1.05, 1), 16, 10),
		blob("chin", hc + Vector((0, 0.06, -0.08)), 0.09, "Helmet", (1.15, 0.9, 0.6), 12, 6),
		blob("stripeH", hc, 0.153, "SuitAccent", (0.35, 1.06, 1.0), 16, 10)], origin=o, smooth_angle=60)
	visor = join("DriverVisor", [blob("visor", hc + Vector((0, 0.10, 0.005)), 0.125, "Visor", (1.05, 0.55, 0.5), 16, 8)], origin=o, smooth_angle=60)
	for m in (sm, helmet, visor):
		m.parent = root
	root.location = (0, 0, 0)
	return root


# ---------- Export ----------
import os
os.makedirs(OUT, exist_ok=True)


def export(objs, fname):
	bpy.ops.object.select_all(action="DESELECT")
	for o in objs:
		o.select_set(True)
		for c in o.children_recursive:
			c.select_set(True)
	bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, fname), export_format="GLB", use_selection=True,
		export_apply=True, export_yup=True, export_cameras=False, export_lights=False)


chassis = build_chassis()
wf, wr = build_wheel("KartWheel_Front", FR, FW), build_wheel("KartWheel_Rear", RR, RW)
engine, spoiler, driver = build_engine(), build_spoiler(), build_driver()
export([chassis], "kart_chassis.glb")
export([wf], "kart_wheel_front.glb")
export([wr], "kart_wheel_rear.glb")
export([engine], "kart_engine_starter.glb")
export([spoiler], "kart_spoiler_starter.glb")
export([driver], "kart_driver.glb")

# Zusammenbau: 4 separate Rad-Instanzen + Teile an Mounts
mnt = {o.name: o for o in chassis.children}
for k, src in (("FL", wf), ("FR", wf), ("RL", wr), ("RR", wr)):
	w = src if k in ("FL", "RL") else bpy.data.objects.new(f"Wheel_{k}", src.data)
	if w is src:
		w.name = f"Wheel_{k}"
	else:
		SC.collection.objects.link(w)
	w.parent = mnt[f"Mount_TIRES_{k}"]
	w.location = (0, 0, 0)
	if k in ("FL", "RL"):
		w.rotation_euler = (0, 0, math.pi)
for o, m in ((engine, "Mount_ENGINE"), (spoiler, "Mount_AERO"), (driver, "Mount_DRIVER")):
	o.parent = mnt[m]
	o.location = (0, 0, 0)
export([chassis], "kart_starter_assembled.glb")

if RENDER:
	os.makedirs(RENDER, exist_ok=True)
	bpy.ops.mesh.primitive_plane_add(size=30)
	g = bpy.context.active_object
	gm = bpy.data.materials.new("Ground"); gm.use_nodes = True
	gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.55, 0.62, 0.42, 1)
	g.data.materials.append(gm)
	w = bpy.data.worlds.new("W"); SC.world = w; w.use_nodes = True
	w.node_tree.nodes["Background"].inputs[0].default_value = (1.0, 0.82, 0.62, 1)
	w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
	sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
	sun.data.energy, sun.data.color, sun.data.angle = 3.5, (1.0, 0.85, 0.65), math.radians(8)
	sun.rotation_euler = (math.radians(55), 0, math.radians(-140))
	SC.collection.objects.link(sun)
	cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
	SC.collection.objects.link(cam); SC.camera = cam
	cam.data.lens = 50
	SC.render.engine = "CYCLES"
	SC.cycles.samples, SC.cycles.use_denoising = 48, True
	SC.render.resolution_x, SC.render.resolution_y = 1280, 720
	SC.view_settings.view_transform = "AgX"

	def shot(name, loc, target=(0, 0, 0.25)):
		cam.location = loc
		cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
		SC.render.filepath = os.path.join(RENDER, name)
		bpy.ops.render.render(write_still=True)

	shot("kart_front34.png", (2.2, 2.6, 1.5))
	shot("kart_game45.png", (-2.4, -2.6, 3.4))
	shot("kart_side.png", (3.6, 0.0, 0.6), (0, 0, 0.3))
	shot("kart_helmet.png", (0.9, 1.0, 0.9), (0, -0.25, 0.75))
	#, (3.6, 0.0, 0.6), (0, 0, 0.3))
