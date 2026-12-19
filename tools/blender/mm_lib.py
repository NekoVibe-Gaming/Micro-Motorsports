# Gemeinsame Blender-Helfer (aus kart_starter.py): Materialien, Hull/Box/Zylinder, join, empty, export, Render-Setup.
# Nutzung: sys.path.insert(0, os.path.dirname(__file__)); from mm_lib import *
import bpy, bmesh, sys, math
import os
from mathutils import Vector, Matrix, Euler

bpy.ops.wm.read_factory_settings(use_empty=True)
SC = bpy.context.scene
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


def mat(n, c=None, r=0.6, m=0.0):
	"""Material-Slot holen/anlegen (Farbe c nur beim Anlegen)."""
	if n in MAT:
		return MAT[n]
	c, r, m = PAL.get(n, (c or (0.5, 0.5, 0.5), r, m)) if c is None else (c, r, m)
	mt = bpy.data.materials.new(n)
	mt.use_nodes = True
	b = mt.node_tree.nodes["Principled BSDF"]
	b.inputs["Base Color"].default_value = (*c, 1)
	b.inputs["Roughness"].default_value = r
	b.inputs["Metallic"].default_value = m
	mt.diffuse_color = (*c, 1)
	MAT[n] = mt
	return mt


for _n in PAL:
	mat(_n)


def _obj(name, bm, mname):
	me = bpy.data.meshes.new(name)
	bm.to_mesh(me)
	bm.free()
	o = bpy.data.objects.new(name, me)
	SC.collection.objects.link(o)
	me.materials.append(mat(mname))
	return o
	return o


def _bevel(o, w, seg=2, ang=40):
	if w <= 0:
		return o
	m = o.modifiers.new("Bevel", "BEVEL")
	m.width, m.segments, m.limit_method = w, seg, "ANGLE"
	m.angle_limit = math.radians(ang)
	m.harden_normals = True
	return o


def hull(name, pts, mat_, bev=0.01, seg=2):
	bm = bmesh.new()
	for p in pts:
		bm.verts.new(p)
	bmesh.ops.convex_hull(bm, input=bm.verts)
	for f in bm.faces:
		f.smooth = False
	return _bevel(_obj(name, bm, mat_), bev, seg)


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



def mesh_from(name, verts, faces, mname, smooth_angle=0):
	"""Mesh direkt aus Vertex-/Face-Listen (Terrain, Straßenband)."""
	me = bpy.data.meshes.new(name)
	me.from_pydata(verts, [], faces)
	me.materials.append(mat(mname))
	o = bpy.data.objects.new(name, me)
	SC.collection.objects.link(o)
	if smooth_angle:
		bpy.context.view_layer.objects.active = o
		o.select_set(True)
		bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth_angle))
	return o


def export(objs, path):
	os.makedirs(os.path.dirname(path), exist_ok=True)
	bpy.ops.object.select_all(action="DESELECT")
	for o in objs:
		o.select_set(True)
		for c in o.children_recursive:
			c.select_set(True)
	bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
		export_apply=True, export_yup=True, export_cameras=False, export_lights=False)


def render_setup(ground=30, samples=32, res=(1280, 720)):
	if ground:
		bpy.ops.mesh.primitive_plane_add(size=ground)
		bpy.context.active_object.data.materials.append(mat("RGround", (0.55, 0.62, 0.42), 1.0))
	w = bpy.data.worlds.new("W"); SC.world = w; w.use_nodes = True
	w.node_tree.nodes["Background"].inputs[0].default_value = (1.0, 0.82, 0.62, 1)
	w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
	sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
	sun.data.energy, sun.data.color, sun.data.angle = 3.5, (1.0, 0.85, 0.65), math.radians(8)
	sun.rotation_euler = (math.radians(55), 0, math.radians(-140))
	SC.collection.objects.link(sun)
	cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
	SC.collection.objects.link(cam); SC.camera = cam
	cam.data.lens, cam.data.clip_end = 50, 2000
	SC.render.engine = "CYCLES"
	SC.cycles.samples, SC.cycles.use_denoising = samples, True
	SC.render.resolution_x, SC.render.resolution_y = res
	SC.view_settings.view_transform = "AgX"

	def shot(path, loc, target=(0, 0, 0.5), lens=50):
		cam.location, cam.data.lens = loc, lens
		cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
		SC.render.filepath = path
		bpy.ops.render.render(write_still=True)
	return shot


# ---------- Fahrer (aus kart_starter.py, Origin = Hüfte o) ----------
def build_driver(o):
	o = Vector(o)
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
		gloves.append(blob(f"glove{s}", ha, 0.05, "Gloves", (1, 1.1, 0.9), 10, 6))
		shoes.append(capsule(f"shoe{s}", P(s * 0.09, 0.60, 0.07), P(s * 0.09, 0.70, 0.09), 0.045, 0.04, "Gloves"))
	accent.append(capsule("collar", P(-0.05, -0.14, 0.52), P(0.05, -0.14, 0.52), 0.05, 0.05, "SuitAccent", 8))
	root = empty("Driver", P(0, 0, 0))
	sm = join("DriverSuit", suit + accent + gloves + shoes, origin=o, smooth_angle=60)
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



class Acc:
	"""Viele konvexe Hüllen/Boxen in EIN bmesh (schnell bei hunderten Deko-Objekten), Material je Fläche."""

	def __init__(self):
		self.bm = bmesh.new()
		self.mats = []

	def _mi(self, m):
		if m not in self.mats:
			self.mats.append(m)
		return self.mats.index(m)

	def hull(self, pts, m):
		vs = [self.bm.verts.new(p) for p in pts]
		r = bmesh.ops.convex_hull(self.bm, input=vs)
		dead = list({v for v in r["geom_interior"] + r["geom_unused"] if isinstance(v, bmesh.types.BMVert)})
		bmesh.ops.delete(self.bm, geom=dead, context="VERTS")
		mi = self._mi(m)
		for f in r["geom"]:
			if isinstance(f, bmesh.types.BMFace):
				f.material_index = mi
				f.smooth = False

	def box(self, c, size, m, yaw=0.0):
		cs, sn = math.cos(yaw), math.sin(yaw)
		self.hull([(c[0] + x * cs - y * sn, c[1] + x * sn + y * cs, c[2] + z) for x in (-size[0] / 2, size[0] / 2)
			for y in (-size[1] / 2, size[1] / 2) for z in (-size[2] / 2, size[2] / 2)], m)

	def cyl(self, c, r, h, m, seg=10):
		self.hull([(c[0] + r * math.cos(a), c[1] + r * math.sin(a), c[2] + z) for a in (2 * math.pi * k / seg for k in range(seg))
			for z in (-h / 2, h / 2)], m)

	def blob(self, c, r, m, scale=(1, 1, 1), seg=8, rings=5):
		self.hull(sphere_pts(c, r, seg, rings, scale), m)

	def quad_strip(self, left, right, m, both=False, want=(0, 0, 1)):
		"""Band aus zwei Punktreihen (gleich lang); Normale zeigt Richtung want (Vektor oder f(Mitte))."""
		mi = self._mi(m)
		L = [self.bm.verts.new(p) for p in left]
		R = [self.bm.verts.new(p) for p in right]
		for i in range(len(L) - 1):
			for q in ([L[i], R[i], R[i + 1], L[i + 1]],) + (([L[i + 1], R[i + 1], R[i], L[i]],) if both else ()):
				try:
					f = self.bm.faces.new(q)
					f.material_index = mi
					if not both:
						f.normal_update()
						w = Vector(want(f.calc_center_median()) if callable(want) else want)
						if f.normal.dot(w) < 0:
							f.normal_flip()
				except ValueError:
					pass

	def finish(self, name, smooth_angle=0, bev=0.0):
		me = bpy.data.meshes.new(name)
		self.bm.to_mesh(me)
		self.bm.free()
		for m in self.mats:
			me.materials.append(mat(m))
		o = bpy.data.objects.new(name, me)
		SC.collection.objects.link(o)
		if smooth_angle:
			bpy.ops.object.select_all(action="DESELECT")
			bpy.context.view_layer.objects.active = o
			o.select_set(True)
			bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth_angle))
		return _bevel(o, bev, 1, 35)
