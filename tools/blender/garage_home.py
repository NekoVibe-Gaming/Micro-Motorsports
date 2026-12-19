# Heim-Garage (Diorama) – headless: blender -b -P tools/blender/garage_home.py -- <out_dir>
# oder: python3 tools/blender/garage_home.py -- <out_dir>  (pip install bpy)
# Achsen: Tor zeigt nach Blender +Y -> Godot -Z. Origin = Bodenmitte. Empty "Mount_KART" = Kart-Stellplatz.
import bpy, bmesh, sys, math, os
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "assets/models/buildings"

bpy.ops.wm.read_factory_settings(use_empty=True)
SC = bpy.context.scene

PAL = {
	"Wall": ((0.96, 0.88, 0.74), 0.8), "Trim": ((0.16, 0.48, 0.62), 0.5), "Roof": ((0.80, 0.36, 0.24), 0.7),
	"Floor": ((0.78, 0.76, 0.72), 0.9), "Asphalt": ((0.30, 0.30, 0.33), 0.95), "Shutter": ((0.70, 0.72, 0.74), 0.5),
	"Wood": ((0.66, 0.45, 0.27), 0.8), "Red": ((0.86, 0.18, 0.14), 0.4), "Tire": ((0.06, 0.06, 0.065), 0.85),
	"Drum": ((0.18, 0.38, 0.80), 0.4), "Sign": ((0.97, 0.80, 0.15), 0.5), "Text": ((0.10, 0.10, 0.12), 0.6),
	"Lamp": ((1.0, 0.93, 0.75), 0.3),
}
MAT = {}
for n, (c, r) in PAL.items():
	mt = bpy.data.materials.new(n)
	mt.use_nodes = True
	b = mt.node_tree.nodes["Principled BSDF"]
	b.inputs["Base Color"].default_value = (*c, 1)
	b.inputs["Roughness"].default_value = r
	if n == "Lamp":
		b.inputs["Emission Color"].default_value = (*c, 1)
		b.inputs["Emission Strength"].default_value = 2.0
	mt.diffuse_color = (*c, 1)
	MAT[n] = mt

PARTS = []


def box(name, size, loc, mat, bev=0.03):
	bm = bmesh.new()
	bmesh.ops.create_cube(bm, size=1, matrix=Matrix.Translation(loc) @ Matrix.Diagonal((*size, 1)))
	me = bpy.data.meshes.new(name)
	bm.to_mesh(me)
	o = bpy.data.objects.new(name, me)
	o.data.materials.append(MAT[mat])
	SC.collection.objects.link(o)
	if bev > 0:
		m = o.modifiers.new("Bevel", "BEVEL")
		m.width, m.segments, m.limit_method = bev, 2, "ANGLE"
	PARTS.append(o)
	return o


def cyl(name, r, h, loc, mat, verts=18):
	bm = bmesh.new()
	bmesh.ops.create_cone(bm, cap_ends=True, segments=verts, radius1=r, radius2=r, depth=h,
		matrix=Matrix.Translation(loc))
	me = bpy.data.meshes.new(name)
	bm.to_mesh(me)
	o = bpy.data.objects.new(name, me)
	o.data.materials.append(MAT[mat])
	SC.collection.objects.link(o)
	m = o.modifiers.new("Bevel", "BEVEL")
	m.width, m.segments, m.limit_method = 0.025, 2, "ANGLE"
	PARTS.append(o)
	return o


# ---------- Maße (m): 8 x 6, Tor 5.2 x 2.7 ----------
W, D, H = 8.0, 6.0, 3.4
OW, OH, T = 5.2, 2.7, 0.25
# Boden + Vorplatz
box("Floor", (W, D, 0.1), (0, 0, 0.05), "Floor", 0.0)
box("Apron", (5.6, 7.0, 0.06), (0, D / 2 + 3.5, 0.03), "Asphalt", 0.0)
box("Curb", (6.2, 0.2, 0.12), (0, D / 2 + 7.0, 0.06), "Wall", 0.02)
# Wände
box("WallBack", (W, T, H), (0, -D / 2 + T / 2, H / 2), "Wall")
for s in (-1, 1):
	box("WallSide", (T, D, H), (s * (W / 2 - T / 2), 0, H / 2), "Wall")
	pw = (W - OW) / 2
	box("Pillar", (pw, T, H), (s * (OW / 2 + pw / 2), D / 2 - T / 2, H / 2), "Wall")
	box("PillarTrim", (0.12, 0.3, OH), (s * (OW / 2 + 0.06), D / 2 - 0.1, OH / 2), "Trim", 0.02)
box("Lintel", (OW, T, H - OH), (0, D / 2 - T / 2, OH + (H - OH) / 2), "Wall")
for s in (-1, 1):  # Sockelleiste außen
	box("Sockel", (0.08, D, 0.35), (s * (W / 2 + 0.04), 0, 0.175), "Trim", 0.01)
box("Sockel", (W + 0.16, 0.08, 0.35), (0, -D / 2 - 0.04, 0.175), "Trim", 0.01)
# Dach: flache Platte mit Überstand + Attika
box("Roof", (W + 0.6, D + 0.6, 0.22), (0, 0, H + 0.11), "Roof")
box("RoofTrim", (W + 0.7, 0.12, 0.3), (0, D / 2 + 0.33, H + 0.15), "Trim", 0.02)
# Rolltor-Kasten + Schild mit Schriftzug
box("ShutterBox", (OW + 0.1, 0.35, 0.3), (0, D / 2 - 0.4, OH - 0.12), "Shutter")
box("Sign", (3.6, 0.1, 0.55), (0, D / 2 + 0.06, OH + 0.36), "Sign", 0.02)
bpy.ops.object.text_add(location=(0, D / 2 + 0.115, OH + 0.36), rotation=(math.radians(90), 0, 0))
txt = bpy.context.object
txt.data.body, txt.data.align_x, txt.data.align_y = "GARAGE", "CENTER", "CENTER"
txt.data.size, txt.data.extrude = 0.42, 0.012
txt.data.materials.append(MAT["Text"])
PARTS.append(txt)
# Einrichtung
box("Bench", (3.2, 0.7, 0.9), (0.6, -D / 2 + T + 0.4, 0.45), "Wood")
box("Pegboard", (3.0, 0.05, 1.1), (0.6, -D / 2 + T + 0.03, 1.6), "Wood", 0.01)
for i, (x, z) in enumerate(((-0.4, 1.8), (0.1, 1.5), (0.8, 1.9), (1.4, 1.45))):
	box("Tool", (0.08, 0.06, 0.4), (x, -D / 2 + T + 0.08, z), "Red", 0.01)
box("Toolbox", (0.8, 0.55, 1.0), (W / 2 - T - 0.5, -D / 2 + T + 0.5, 0.5), "Red")
for j in range(4):
	box("Drawer", (0.7, 0.02, 0.03), (W / 2 - T - 0.5, -D / 2 + T + 0.78, 0.3 + j * 0.2), "Shutter", 0.0)
for j in range(4):
	cyl("TireStack", 0.32, 0.22, (-W / 2 + T + 0.5, -D / 2 + T + 0.5, 0.11 + j * 0.23), "Tire")
cyl("Drum", 0.3, 0.9, (-W / 2 + T + 0.5, 0.6, 0.45), "Drum")
box("Lamp", (1.4, 0.18, 0.06), (0, 0, H - 0.05), "Lamp", 0.01)
box("Mat", (2.2, 3.0, 0.02), (0, 0.2, 0.11), "Trim", 0.0)

# ---------- Zusammenfassen, Empty, Export ----------
bpy.ops.object.select_all(action="DESELECT")
for o in PARTS:
	o.select_set(True)
bpy.context.view_layer.objects.active = PARTS[0]
bpy.ops.object.convert(target="MESH")
bpy.ops.object.join()
g = bpy.context.view_layer.objects.active
g.name = g.data.name = "GarageHome"
kart = bpy.data.objects.new("Mount_KART", None)
kart.location = (0, 0.2, 0.12)
SC.collection.objects.link(kart)
kart.parent = g
os.makedirs(OUT, exist_ok=True)
bpy.ops.object.select_all(action="DESELECT")
g.select_set(True)
kart.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "garage_home.glb"), export_format="GLB", use_selection=True,
	export_apply=True, export_yup=True, export_cameras=False, export_lights=False)
print("garage_home.glb ok")
