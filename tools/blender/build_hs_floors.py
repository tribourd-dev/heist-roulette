"""High Street's painted floors (#815): three tiling sheets and their faint normal
maps, painted in Blender's Python with hs_paint (hs_floor_sheets.py has the
designs). HSSurfaces lays the sheets on the level's own floor batches; the one
mesh is the hall's inlay, a thin disc for the painted medallion (HSFloorInlay).

Headless, background mode, own preferences (never --factory-startup):
  D:/blender/blender.exe -b --python tools/blender/build_hs_floors.py
Writes (Git LFS):
  assets/textures/high_street/hs_floor_terrazzo.png        (+ _normal.png)
  assets/textures/high_street/hs_floor_concrete.png        (+ _normal.png)
  assets/textures/high_street/hs_floor_terrazzo_vault.png  (+ _normal.png)
  assets/textures/high_street/hs_floor_medallion.png
  assets/models/high_street/hs_floor_medallion.glb   (geometry and UVs; the game gives it the picture)
  art/high_street/hs_floors.blend                    (source)
Set HS_FLOOR_PREVIEW=<folder> to also write each sheet tiled 2 x 2 at half size
(a seam check) and print each sheet's mean colour.
"""
import math
import os
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import hs_floor_sheets as floors  # noqa: E402
import hs_paint  # noqa: E402

TEX_DIR = ROOT / "assets/textures/high_street"
GLB = ROOT / "assets/models/high_street/hs_floor_medallion.glb"
BLEND = ROOT / "art/high_street/hs_floors.blend"
NORMAL_SIZE = 512
SEGMENTS = 48  # the medallion's rim
THICK = 0.006  # it stands this proud of the terrazzo (no collider: feet don't notice)
LIP = 0.012

TEX_DIR.mkdir(parents=True, exist_ok=True)
preview = os.environ.get("HS_FLOOR_PREVIEW", "")
for name, paint in floors.SHEETS.items():
	sheet, height = paint()
	hs_paint.save_png(bpy, name, sheet.to_bytes(), str(TEX_DIR / (name + ".png")))
	step = height.shape[0] // NORMAL_SIZE
	small = height.reshape(NORMAL_SIZE, step, NORMAL_SIZE, step).mean(axis=(1, 3))
	hs_paint.save_png(bpy, name + "_normal", floors.normal_from_height(small, floors.TILE_M), str(TEX_DIR / (name + "_normal.png")))
	mean = sheet.img.reshape(-1, 3).mean(axis=0)
	print("[hs-floors] %s mean #%02X%02X%02X (%.3f %.3f %.3f)" % (name, *(int(round(c * 255)) for c in mean), *mean))
	if preview:
		half = sheet.img[::2, ::2]
		tiled = np.ones((half.shape[0] * 2, half.shape[1] * 2, 4), np.float32)
		tiled[..., :3] = np.tile(half, (2, 2, 1))
		hs_paint.save_png(bpy, name + "_tiled", tiled, os.path.join(preview, "r3_" + name + "_tiled.png"))
print("[hs-floors] %d sheets -> %s" % (len(floors.SHEETS), TEX_DIR))

# --- The hall's inlay: a painted roundel on a thin brass-rimmed disc ---------------------------------
# Game space (+Y up): the disc lies on the floor, its origin at its centre on the floor; Blender is Z-up.
medal = floors.medallion()
medal_image = hs_paint.save_png(bpy, "hs_floor_medallion", medal.to_bytes(), str(TEX_DIR / "hs_floor_medallion.png"))
if preview:
	hs_paint.save_png(bpy, "hs_floor_medallion_preview", medal.to_bytes(), os.path.join(preview, "r3_hs_floor_medallion.png"))

scene = bpy.context.scene
for obj in list(scene.objects):
	bpy.data.objects.remove(obj, do_unlink=True)
R = floors.MEDALLION_R
bm = bmesh.new()
uv_layer = bm.loops.layers.uv.new("UVMap")
top = [bm.verts.new((R * math.cos(2 * math.pi * i / SEGMENTS), R * math.sin(2 * math.pi * i / SEGMENTS), THICK)) for i in range(SEGMENTS)]
foot = [bm.verts.new(((R + LIP) * math.cos(2 * math.pi * i / SEGMENTS), (R + LIP) * math.sin(2 * math.pi * i / SEGMENTS), 0.0)) for i in range(SEGMENTS)]
centre = bm.verts.new((0.0, 0.0, THICK))
for i in range(SEGMENTS):
	j = (i + 1) % SEGMENTS
	bm.faces.new([centre, top[i], top[j]])
	bm.faces.new([top[i], foot[i], foot[j], top[j]])  # the chamfered brass lip down to the floor
for face in bm.faces:
	face.smooth = False
	for loop in face.loops:
		co = loop.vert.co
		# game x = Blender x, game z = -Blender y: u runs with x, v down the picture with game z
		k = min(1.0, R * 0.995 / max(1e-6, math.hypot(co.x, co.y)))  # the lip takes the rim's brass
		loop[uv_layer].uv = (0.5 + co.x * k / (2 * R), 0.5 + co.y * k / (2 * R))
mesh = bpy.data.meshes.new("floor__hall_medallion")
bm.to_mesh(mesh)
bm.free()
mat = bpy.data.materials.new("hs_floor_medallion")
mat.use_nodes = True
bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Roughness"].default_value = 0.42
tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
tex.image = medal_image
mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
mesh.materials.append(mat)
obj = bpy.data.objects.new("floor__hall_medallion", mesh)
scene.collection.objects.link(obj)

GLB.parent.mkdir(parents=True, exist_ok=True)
BLEND.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(GLB), export_format="GLB", use_selection=False, export_apply=True, export_yup=True,
	export_materials="EXPORT", export_image_format="NONE")
for image in list(bpy.data.images):
	if image.name.endswith(("_tiled", "_preview")):
		bpy.data.images.remove(image)  # the seam checks aren't part of the source
	elif image.filepath_raw:
		image.filepath = bpy.path.relpath(image.filepath_raw, start=str(BLEND.parent))
bpy.ops.wm.save_as_mainfile(filepath=str(BLEND), relative_remap=False)
if os.path.exists(str(BLEND) + "1"):
	os.remove(str(BLEND) + "1")  # Blender's backup of the last save: not a source
print("[hs-floors] medallion: %d triangles -> %s" % (sum(len(f.vertices) - 2 for f in mesh.polygons), GLB))
