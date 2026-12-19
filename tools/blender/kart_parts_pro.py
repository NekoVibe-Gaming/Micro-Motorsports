# Pro-Stufe der Kart-Teile (Twin-Turbo-Motor, breite Slicks mit bunten Felgen, Carbon-Heckflügel).
# Headless: blender -b -P tools/blender/kart_parts_pro.py -- <out_dir> [render_dir]   (oder python3 mit pip-bpy)
# Nutzt Helfer/Maße/Mounts aus kart_starter.py (nur dessen Teil vor "# ---------- Export").
import os, sys, math
_here = os.path.dirname(os.path.abspath(__file__))
_argv = sys.argv
exec(open(os.path.join(_here, "kart_starter.py")).read().split("# ---------- Export")[0])
argv = _argv[_argv.index("--") + 1:] if "--" in _argv else []
OUT = argv[0] if argv else "assets/models/karts/starter"
RENDER = argv[1] if len(argv) > 1 else ""

for n, (c, r, m) in {"RimSport": ((0.05, 0.72, 0.85), 0.3, 0.6), "RimAccent": ((0.98, 0.78, 0.10), 0.35, 0.3),
		"Carbon": ((0.035, 0.035, 0.04), 0.25, 0.4), "Turbo": ((0.85, 0.20, 0.12), 0.35, 0.7)}.items():
	mt = bpy.data.materials.new(n)
	mt.use_nodes = True
	b = mt.node_tree.nodes["Principled BSDF"]
	b.inputs["Base Color"].default_value = (*c, 1)
	b.inputs["Roughness"].default_value = r
	b.inputs["Metallic"].default_value = m
	mt.diffuse_color = (*c, 1)
	MAT[n] = mt


# ---------- Twin-Turbo (Origin = Mount_ENGINE) ----------
def build_engine_pro():
	o = Vector(MOUNTS["Mount_ENGINE"])
	P = lambda x, y, z: (o.x + x, o.y + y, o.z + z)
	parts = [box("crank", (0.20, 0.24, 0.13), P(0, 0, 0.075), "Engine", 0.02)]
	for s in (-1, 1):  # V2: zwei schräge Zylinder mit Kühlrippen
		parts.append(hull(f"cyl{s}", [P(s * 0.02, -0.07, 0.13), P(s * 0.09, -0.07, 0.13), P(s * 0.02, 0.07, 0.13), P(s * 0.09, 0.07, 0.13),
			P(s * 0.08, -0.06, 0.30), P(s * 0.15, -0.06, 0.28), P(s * 0.08, 0.06, 0.30), P(s * 0.15, 0.06, 0.28)], "Engine", 0.012))
		for i in range(4):
			parts.append(box(f"fin{s}{i}", (0.09, 0.15, 0.01), P(s * 0.085 + s * i * 0.012, 0, 0.17 + i * 0.03), "Engine", 0.003))
		parts += [box(f"head{s}", (0.10, 0.14, 0.03), P(s * 0.12, 0, 0.31), "Turbo", 0.01),
			blob(f"turbo{s}", P(s * 0.17, -0.10, 0.20), 0.055, "Turbo", (0.7, 1, 1), 14, 8),
			cyl(f"turbo_in{s}", 0.03, 0.05, P(s * 0.17, -0.04, 0.20), "Y", "Rim", 12, 0.004),
			capsule(f"pipe{s}", P(s * 0.17, -0.14, 0.21), P(s * 0.15, -0.36, 0.30), 0.024, 0.024, "Exhaust", 10),
			cyl(f"tip{s}", 0.034, 0.08, P(s * 0.15, -0.40, 0.31), "Y", "Rim", 14, 0.004),
			cyl(f"tipin{s}", 0.022, 0.082, P(s * 0.15, -0.40, 0.31), "Y", "Seat", 12, 0.0)]
	parts += [box("intercooler", (0.26, 0.04, 0.10), P(0, 0.11, 0.30), "Frame", 0.01),
		box("ic_cap", (0.27, 0.05, 0.02), P(0, 0.11, 0.36), "Turbo", 0.006),
		cyl("cover", 0.075, 0.04, P(0.11, 0.04, 0.07), "X", "Accent", 16, 0.01)]
	return join("KartEngine_Pro", parts, origin=o)


# ---------- Slicks breit, bunte Felgen (Origin = Radzentrum) ----------
def build_wheel_pro(name, r, w):
	parts = [cyl("tire", r, w, (0, 0, 0), "X", "Tire", 28, r * 0.16, 3),
		cyl("rim", r * 0.68, w + 0.014, (0, 0, 0), "X", "RimSport", 20, 0.008),
		cyl("lip", r * 0.70, 0.012, (w / 2 + 0.004, 0, 0), "X", "RimAccent", 20, 0.003),
		cyl("hub", r * 0.20, w + 0.05, (0, 0, 0), "X", "RimAccent", 12, 0.006)]
	for i in range(6):
		a = 2 * math.pi * i / 6
		parts.append(box(f"spoke{i}", (0.014, r * 0.95, 0.03), (w / 2 + 0.006, 0, 0), "RimAccent", 0.004))
		parts[-1].rotation_euler = (a, 0, 0)
	return join(name, parts, smooth_angle=50)


# ---------- Carbon-Heckflügel (Origin = Mount_AERO) ----------
def build_spoiler_pro():
	o = Vector(MOUNTS["Mount_AERO"])
	P = lambda x, y, z: (o.x + x, o.y + y, o.z + z)
	W = 0.60
	def foil(n, y0, y1, z0, t, mat):
		return hull(n, [P(-W, y0, z0), P(W, y0, z0), P(-W, y1, z0 - 0.03), P(W, y1, z0 - 0.03),
			P(-W, y0, z0 + t), P(W, y0, z0 + t), P(-W, y1, z0 + t * 0.6), P(W, y1, z0 + t * 0.6)], mat, 0.012)
	parts = [foil("main", -0.14, 0.14, 0.55, 0.045, "Carbon"), foil("flap", -0.22, -0.10, 0.62, 0.03, "Carbon"),
		box("gurney", (W * 2, 0.012, 0.03), P(0, -0.225, 0.655), "Paint", 0.003),
		box("stripe", (0.12, 0.25, 0.006), P(0, 0.0, 0.598), "Accent", 0.002)]
	for s in (-1, 1):
		parts += [hull(f"end{s}", [P(s * W, -0.28, 0.46), P(s * (W + 0.025), -0.28, 0.46), P(s * W, 0.18, 0.48), P(s * (W + 0.025), 0.18, 0.48),
				P(s * W, -0.28, 0.72), P(s * (W + 0.025), -0.28, 0.72), P(s * W, 0.16, 0.64), P(s * (W + 0.025), 0.16, 0.64)], "Paint", 0.006),
			tube(f"neck{s}", P(s * 0.20, 0.06, 0.0), P(s * 0.20, 0.02, 0.34), 0.016, "Frame"),
			tube(f"neck2{s}", P(s * 0.20, 0.02, 0.34), P(s * 0.20, -0.06, 0.60), 0.014, "Frame"),
			box(f"foot{s}", (0.07, 0.06, 0.03), P(s * 0.20, 0.06, 0.01), "Frame", 0.006)]
	return join("KartSpoiler_Pro", parts, origin=o)


os.makedirs(OUT, exist_ok=True)


def export(objs, fname):
	bpy.ops.object.select_all(action="DESELECT")
	for ob in objs:
		ob.select_set(True)
	bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, fname), export_format="GLB", use_selection=True,
		export_apply=True, export_yup=True, export_cameras=False, export_lights=False)


engine, spoiler = build_engine_pro(), build_spoiler_pro()
wf, wr = build_wheel_pro("KartWheel_Front_Pro", FR * 1.04, FW * 1.45), build_wheel_pro("KartWheel_Rear_Pro", RR * 1.04, RW * 1.45)
export([engine], "kart_engine_pro.glb")
export([spoiler], "kart_spoiler_pro.glb")
export([wf], "kart_wheel_front_pro.glb")
export([wr], "kart_wheel_rear_pro.glb")

if RENDER:  # Vorschau: Starter-Chassis + Pro-Teile
	os.makedirs(RENDER, exist_ok=True)
	chassis = build_chassis()
	build_driver().location = MOUNTS["Mount_DRIVER"]
	engine.location, spoiler.location = MOUNTS["Mount_ENGINE"], MOUNTS["Mount_AERO"]
	for ob, loc in ((wf, (FX, FY, FR)), (wr, (RX, RY, RR))):
		ob.location = loc
		m = bpy.data.objects.new(ob.name + "_L", ob.data)
		SC.collection.objects.link(m)
		m.location, m.rotation_euler = (-loc[0], loc[1], loc[2]), (0, 0, math.pi)
	sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
	sun.data.energy, sun.rotation_euler = 3.5, (math.radians(55), 0, math.radians(-140))
	SC.collection.objects.link(sun)
	wo = bpy.data.worlds.new("W"); SC.world = wo; wo.use_nodes = True
	wo.node_tree.nodes["Background"].inputs[0].default_value = (1.0, 0.82, 0.62, 1)
	cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
	SC.collection.objects.link(cam); SC.camera = cam
	SC.render.engine = "CYCLES"
	SC.render.resolution_x, SC.render.resolution_y = 1280, 720
	SC.cycles.samples, SC.cycles.use_denoising = 24, True
	cam.location = (2.0, -2.4, 1.5)
	cam.rotation_euler = (Vector((0, -0.3, 0.3)) - cam.location).to_track_quat("-Z", "Y").to_euler()
	SC.render.filepath = os.path.join(RENDER, "kart_pro.png")
	bpy.ops.render.render(write_still=True)
