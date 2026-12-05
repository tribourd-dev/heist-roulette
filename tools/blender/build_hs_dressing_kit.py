"""High Street's room dressing kit (#619): the Grand Bank polish kit's kinds
(desks, count tables, cash trolleys, lounge sets, cabinets, drums, ...) built in
Blender from tools/blender/hs_kit_pieces.json (dumped from GBPolishKit by
tools/blender/dump_kit_pieces.gd), one object per kind and palette key.

Headless, background mode, no scene switching and no bpy.ops selection:
  D:/blender/blender.exe -b --python tools/blender/build_hs_dressing_kit.py
Writes:
  assets/models/high_street/hs_dressing_kit.glb   (Git LFS; read by HSDressing)
  art/high_street/hs_dressing_kit.blend           (source, kept in the repo)
Set HS_KIT_PREVIEW=<png path> to also render a Workbench preview of the kit.

Coordinates: the kit's local space is GBPolishKit's (y up, +z the front, the
origin at a footprint's middle on the floor). The Blender scene is Z-up, so a
point (x, y, z) is authored as (x, -z, y); the glTF exporter (Y-up) maps it
back to (x, y, z). Geometry is flat-shaded boxes and cylinders: placeholder grade, so the
full kit stays light to draw (about 15k triangles); a modelled replacement goes behind the same kind names.
"""
import json
import math
import os
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
DUMP = HERE / "hs_kit_pieces.json"
GLB = ROOT / "assets/models/high_street/hs_dressing_kit.glb"
BLEND = ROOT / "art/high_street/hs_dressing_kit.blend"
CYL_SEGMENTS = 10

data = json.loads(DUMP.read_text(encoding="utf-8"))


def to_blender(v) -> Vector:
	"""Kit space (y up, +z front) to Blender's Z-up scene."""
	return Vector((v[0], -v[2], v[1]))


def gb_point(local: Vector, centre: list, x: list, y: list, z: list) -> list:
	"""A kit-space point: the local offset turned by the piece's basis (columns x, y, z) and moved to its centre."""
	px = local.x * x[0] + local.y * y[0] + local.z * z[0] + centre[0]
	py = local.x * x[1] + local.y * y[1] + local.z * z[1] + centre[1]
	pz = local.x * x[2] + local.y * y[2] + local.z * z[2] + centre[2]
	return [px, py, pz]


def add_box(bm: bmesh.types.BMesh, piece: dict) -> None:
	"""A box of the piece's size, centred on its centre (the basis turns it)."""
	s = piece["s"]
	corners = []
	for sx in (-0.5, 0.5):
		for sy in (-0.5, 0.5):
			for sz in (-0.5, 0.5):
				local = Vector((sx * s[0], sy * s[1], sz * s[2]))
				corners.append(bm.verts.new(to_blender(gb_point(local, piece["c"], piece["x"], piece["y"], piece["z"]))))
	# Corner order: index = 4*ix + 2*iy + iz, with 0/1 for the -/+ halves.
	quads = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
	for q in quads:
		bm.faces.new([corners[i] for i in q])


def add_cylinder(bm: bmesh.types.BMesh, piece: dict) -> None:
	"""A cylinder standing on its base point (r0 at the bottom, r1 at the top, height h), turned by the basis."""
	r0, h, r1 = piece["s"]
	bottom, top = [], []
	for i in range(CYL_SEGMENTS):
		a = 2.0 * math.pi * i / CYL_SEGMENTS
		c, s = math.cos(a), math.sin(a)
		bottom.append(bm.verts.new(to_blender(gb_point(Vector((r0 * c, 0.0, r0 * s)), piece["c"], piece["x"], piece["y"], piece["z"]))))
		top.append(bm.verts.new(to_blender(gb_point(Vector((r1 * c, h, r1 * s)), piece["c"], piece["x"], piece["y"], piece["z"]))))
	for i in range(CYL_SEGMENTS):
		j = (i + 1) % CYL_SEGMENTS
		bm.faces.new([bottom[i], bottom[j], top[j], top[i]])
	bm.faces.new(list(reversed(bottom)))
	bm.faces.new(top)


def palette_material(key: str) -> bpy.types.Material:
	mat = bpy.data.materials.new("hs_" + key)
	mat.use_nodes = True
	p = data["palette"][key]
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = (*p["rgb"], 1.0)
	bsdf.inputs["Roughness"].default_value = p["roughness"]
	bsdf.inputs["Metallic"].default_value = p["metallic"]
	return mat


# Start from the startup scene's own collection, emptied: no scene switching.
scene = bpy.context.scene
for obj in list(scene.objects):
	bpy.data.objects.remove(obj, do_unlink=True)

materials: dict[str, bpy.types.Material] = {}
for kind, spec in data["kinds"].items():
	groups: dict[str, list] = {}
	for piece in spec["pieces"]:
		groups.setdefault(piece["m"], []).append(piece)
	for key, pieces in groups.items():
		bm = bmesh.new()
		for piece in pieces:
			(add_cylinder if piece["cyl"] else add_box)(bm, piece)
		if bm.verts:
			bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
		mesh = bpy.data.meshes.new("kit__%s__%s" % (kind, key))
		bm.to_mesh(mesh)
		bm.free()
		obj = bpy.data.objects.new("kit__%s__%s" % (kind, key), mesh)
		if key not in materials:
			materials[key] = palette_material(key)
		mesh.materials.append(materials[key])
		scene.collection.objects.link(obj)

GLB.parent.mkdir(parents=True, exist_ok=True)
BLEND.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(GLB), export_format="GLB", use_selection=False, export_apply=True, export_yup=True,
	export_materials="EXPORT")
bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
print("[hs-kit] %d kinds, %d objects -> %s" % (len(data["kinds"]), len(scene.objects), GLB))

if os.environ.get("HS_KIT_PREVIEW"):
	# The kit's kinds share one origin on purpose (placement); for the preview only, lay them out on a grid.
	kinds = sorted({o.name.split("__")[1] for o in scene.objects})
	cols = 8
	for o in scene.objects:
		i = kinds.index(o.name.split("__")[1])
		o.location = Vector(((i % cols) * 4.0, (i // cols) * -4.0, 0.0))
	rows = (len(kinds) + cols - 1) // cols
	cam = bpy.data.cameras.new("PreviewCam")
	cam_obj = bpy.data.objects.new("PreviewCam", cam)
	scene.collection.objects.link(cam_obj)
	cam_obj.location = Vector(((cols - 1) * 2.0, -rows * 2.0 - 26.0, 30.0))
	cam_obj.rotation_euler = (math.radians(55), 0.0, 0.0)
	scene.camera = cam_obj
	sun = bpy.data.lights.new("PreviewSun", "SUN")
	sun_obj = bpy.data.objects.new("PreviewSun", sun)
	scene.collection.objects.link(sun_obj)
	sun_obj.rotation_euler = (math.radians(50), 0.0, math.radians(30))
	scene.render.engine = "BLENDER_WORKBENCH"
	scene.render.resolution_x = 1600
	scene.render.resolution_y = 1000
	scene.render.filepath = os.environ["HS_KIT_PREVIEW"]
	bpy.ops.render.render(write_still=True)
