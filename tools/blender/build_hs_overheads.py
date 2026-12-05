"""High Street's ceiling pieces (#619 overheads): the light fittings, vents,
sprinkler heads, cable trays, pipe runs and hanging boards the rooms hang from
their ceilings, built in Blender (bpy), headless:

    D:/blender/blender.exe -b --python tools/blender/build_hs_overheads.py
    D:/blender/blender.exe -b --python tools/blender/build_hs_overheads.py -- --preview=PREFIX

Repeatable: it empties its own scene, rebuilds every piece from nothing, saves
art/high_street/hs_overheads.blend and exports assets/models/high_street/hs_overheads.glb
(one mesh per kind and palette key, named ovh__<kind>__<key>). With --preview=PREFIX
it also renders three Workbench stills of the kit (PREFIX_front.png, PREFIX_side.png,
PREFIX_low.png) after the save, so the saved file never holds the preview camera.

Coordinates are GAME space (Godot: +Y up, -Z forward). Each piece's origin is the
point on the ceiling's underside it hangs from (y = 0); everything hangs DOWN (y <= 0).
The ceiling is at Level.WALL_H (3.5 m), so a piece's lowest point is 3.5 m + its
bottom y, and HSOverheads keeps every bottom at 3.0 m or higher (the head-height rule).
to_blender() converts at the Blender boundary: (x, y, z) -> (x, -z, y).

| Kind | What | Hangs (m) | Footprint (x, drop, z) |
|---|---|---|---|
| pendant | a cream shade on a brass-capped stem (public rooms) | 0.41 | 0.44 x 0.41 x 0.44 |
| lantern | a brass cage lamp (the executive floors) | 0.45 | 0.30 x 0.45 x 0.30 |
| vent | a flush grille | 0.08 | 0.60 x 0.08 x 0.60 |
| bulkhead | a surface box light with a diffuser (archive, works) | 0.18 | 0.84 x 0.18 x 0.46 |
| sprinkler | a flush head on a short drop | 0.12 | 0.10 x 0.12 x 0.10 |
| cable_tray | a wire tray on two rods, 1.8 m along x (back rooms) | 0.21 | 1.80 x 0.21 x 0.32 |
| pipe_run | a horizontal pipe, 2.6 m along x, on two brackets (plant room) | 0.19 | 2.60 x 0.19 x 0.13 |
| hanging_board | a green board with a brass frame on two rods, no text | 0.47 | 0.90 x 0.47 x 0.06 |

Triangles: about 4k in all (see docs/ASSET_MANIFEST.md). Flat palette colours,
bevelled box edges (2 segments, 6 mm), no UVs: the game's loader keeps only positions
(HSOverheads reads vertices and indices), so a texture would never reach the game.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_GLB = os.path.join(REPO, "assets", "models", "high_street", "hs_overheads.glb")
OUT_BLEND = os.path.join(REPO, "art", "high_street", "hs_overheads.blend")
SEG = 10
BEVEL = 0.006

# name -> (sRGB colour, roughness, metallic). The same keys as HSOverheads.PALETTE.
PALETTE = {
	"steel": ((0.55, 0.57, 0.58), 0.4, 0.7),
	"brass": ((0.62, 0.45, 0.16), 0.35, 0.8),
	"shade": ((0.94, 0.90, 0.78), 0.6, 0.0),
	"lamp": ((1.0, 0.97, 0.88), 0.5, 0.0),
	"vent": ((0.70, 0.71, 0.68), 0.6, 0.3),
	"red": ((0.80, 0.12, 0.10), 0.5, 0.0),
	"green": ((0.12, 0.42, 0.22), 0.6, 0.0),
	"pipe": ((0.45, 0.42, 0.38), 0.5, 0.5),
	"tray": ((0.24, 0.25, 0.27), 0.6, 0.4),
}


def to_blender(v) -> Vector:
	"""Game space (y up, -z forward) to Blender's Z-up scene: (x, y, z) -> (x, -z, y)."""
	return Vector((v[0], -v[2], v[1]))


def material(key: str) -> bpy.types.Material:
	mat = bpy.data.materials.new("hs_ovh_" + key)
	mat.use_nodes = True
	colour, rough, metal = PALETTE[key]
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = (*colour, 1.0)
	bsdf.inputs["Roughness"].default_value = rough
	bsdf.inputs["Metallic"].default_value = metal
	return mat


class Part:
	"""Geometry for one piece, split by palette key; pieces are placed in game space."""

	def __init__(self) -> None:
		self.bms: dict[str, bmesh.types.BMesh] = {}

	def _bm(self, key: str) -> bmesh.types.BMesh:
		if key not in self.bms:
			self.bms[key] = bmesh.new()
		return self.bms[key]

	def box(self, key: str, c, s, yaw: float = 0.0) -> None:
		"""A bevelled box of size s centred at c (game space), turned by yaw (radians) about y."""
		bm = self._bm(key)
		cy, sy = math.cos(yaw), math.sin(yaw)
		verts = bmesh.ops.create_cube(bm, size=1.0)["verts"]
		for v in verts:
			lx, ly, lz = v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]
			gx = c[0] + lx * cy + lz * sy
			gz = c[2] - lx * sy + lz * cy
			v.co = to_blender((gx, c[1] + ly, gz))
		edges = list({e for v in verts for e in v.link_edges})
		bmesh.ops.bevel(bm, geom=edges, offset=BEVEL, offset_type="OFFSET", segments=2, affect="EDGES")

	def tube(self, key: str, base, axis, h: float, r0: float, r1: float) -> None:
		"""A (tapered) round tube from base (game space) along the unit axis for h; r0 at base, r1 at the top."""
		bm = self._bm(key)
		a = Vector(axis).normalized()
		ref = Vector((1.0, 0.0, 0.0)) if abs(a.x) < 0.9 else Vector((0.0, 0.0, 1.0))
		u = a.cross(ref).normalized()
		w = a.cross(u)
		bottom, top = [], []
		for i in range(SEG):
			t = 2.0 * math.pi * i / SEG
			ring = u * math.cos(t) + w * math.sin(t)
			p0 = Vector(base) + ring * r0
			p1 = Vector(base) + a * h + ring * r1
			bottom.append(bm.verts.new(to_blender(p0)))
			top.append(bm.verts.new(to_blender(p1)))
		for i in range(SEG):
			j = (i + 1) % SEG
			bm.faces.new([bottom[i], bottom[j], top[j], top[i]])
		bm.faces.new(list(reversed(bottom)))
		bm.faces.new(top)


def build_pendant(p: Part) -> None:
	p.tube("steel", (0, 0, 0), (0, -1, 0), 0.12, 0.012, 0.012)  # stem
	p.box("brass", (0, -0.13, 0), (0.07, 0.03, 0.07))  # cap
	p.tube("shade", (0, -0.145, 0), (0, -1, 0), 0.255, 0.09, 0.22)  # a closed shade, wide at the bottom
	p.tube("lamp", (0, -0.40, 0), (0, -1, 0), 0.01, 0.14, 0.14)  # the lit face under it


def build_lantern(p: Part) -> None:
	p.tube("steel", (0, 0, 0), (0, -1, 0), 0.10, 0.01, 0.01)  # stem
	p.box("brass", (0, -0.12, 0), (0.22, 0.04, 0.22))  # top cap
	for x in (-0.13, 0.13):
		for z in (-0.13, 0.13):
			p.box("brass", (x, -0.27, z), (0.025, 0.30, 0.025))  # cage posts
	p.box("lamp", (0, -0.27, 0), (0.18, 0.26, 0.18))  # the lamp inside
	p.box("brass", (0, -0.43, 0), (0.30, 0.04, 0.30))  # bottom plate, 0.45 m down


def build_vent(p: Part) -> None:
	p.box("vent", (0, -0.035, 0), (0.60, 0.07, 0.60))  # the frame
	for i in range(5):
		z = -0.2 + i * 0.1
		p.box("steel", (0, -0.075, z), (0.50, 0.012, 0.03))  # slats under the frame


def build_bulkhead(p: Part) -> None:
	p.box("steel", (0, -0.085, 0), (0.80, 0.14, 0.42))  # body
	p.box("lamp", (0, -0.165, 0), (0.70, 0.02, 0.32))  # diffuser
	p.box("steel", (0, -0.005, 0), (0.84, 0.01, 0.46))  # back plate


def build_sprinkler(p: Part) -> None:
	p.tube("steel", (0, 0, 0), (0, -1, 0), 0.08, 0.012, 0.012)  # drop
	p.tube("red", (0, -0.08, 0), (0, -1, 0), 0.04, 0.035, 0.035)  # head
	p.box("steel", (0, -0.005, 0), (0.09, 0.01, 0.09))  # the escutcheon plate


def build_cable_tray(p: Part) -> None:
	for x in (-0.7, 0.7):
		p.tube("steel", (x, 0, 0), (0, -1, 0), 0.16, 0.01, 0.01)  # rods
	p.box("tray", (0, -0.20, 0), (1.80, 0.02, 0.30))  # the tray's floor
	for z in (-0.15, 0.15):
		p.box("tray", (0, -0.15, z), (1.80, 0.10, 0.02))  # side rails
	for i in range(6):
		x = -0.8 + i * 0.32
		p.box("tray", (x, -0.205, 0), (0.02, 0.012, 0.28))  # cross wires


def build_pipe_run(p: Part) -> None:
	for x in (-1.0, 1.0):
		p.box("steel", (x, -0.06, 0), (0.05, 0.12, 0.05))  # brackets
	p.tube("pipe", (-1.3, -0.12, 0), (1, 0, 0), 2.6, 0.05, 0.05)  # the pipe, along x
	p.tube("pipe", (-1.1, -0.12, 0), (1, 0, 0), 0.03, 0.065, 0.065)  # a collar on it


def build_hanging_board(p: Part) -> None:
	for x in (-0.35, 0.35):
		p.tube("steel", (x, 0, 0), (0, -1, 0), 0.10, 0.008, 0.008)  # rods
	p.box("green", (0, -0.28, 0), (0.90, 0.36, 0.03))  # the board
	p.box("brass", (0, -0.10, 0), (0.90, 0.02, 0.05))  # top rim
	p.box("brass", (0, -0.455, 0), (0.90, 0.02, 0.05))  # bottom rim
	for x in (-0.44, 0.44):
		p.box("brass", (x, -0.28, 0), (0.02, 0.36, 0.05))  # side rims, inside the board's 0.9 m


KINDS = {
	"pendant": build_pendant, "lantern": build_lantern, "vent": build_vent, "bulkhead": build_bulkhead,
	"sprinkler": build_sprinkler, "cable_tray": build_cable_tray, "pipe_run": build_pipe_run,
	"hanging_board": build_hanging_board,
}


def build_scene() -> list:
	"""Builds every kind into the (emptied) startup scene. Returns the object names by kind."""
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	made = []
	for name, build in KINDS.items():
		p = Part()
		build(p)
		for key, bm in p.bms.items():
			bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
			mesh = bpy.data.meshes.new("ovh__%s__%s" % (name, key))
			bm.to_mesh(mesh)
			bm.free()
			mesh.materials.append(material(key))
			obj = bpy.data.objects.new(mesh.name, mesh)
			scene.collection.objects.link(obj)
			made.append(obj)
	return made


def preview(prefix: str, made: list) -> None:
	"""Three Workbench stills of the kit laid out on a grid (the scene is saved before this runs)."""
	scene = bpy.context.scene
	names = list(KINDS)
	cols = 4
	for obj in made:
		kind = obj.name.split("__")[1]
		i = names.index(kind)
		obj.location = Vector(((i % cols) * 2.6, -(i // cols) * 2.2, 0.0))
	cam = bpy.data.objects.new("PreviewCam", bpy.data.cameras.new("PreviewCam"))
	scene.collection.objects.link(cam)
	sun = bpy.data.objects.new("PreviewSun", bpy.data.lights.new("PreviewSun", "SUN"))
	scene.collection.objects.link(sun)
	sun.rotation_euler = (math.radians(50), 0.0, math.radians(30))
	scene.camera = cam
	scene.render.engine = "BLENDER_WORKBENCH"
	scene.render.resolution_x = 1400
	scene.render.resolution_y = 1000
	# The grid's centre, in Blender space (the pieces hang at z <= 0 from the ceiling line at z = 0).
	centre = Vector((4.5, -2.2, -0.4))
	views = {
		"front": ((4.5, -22.0, -0.4), "ortho"),
		"side": ((-22.0, -2.2, -0.4), "ortho"),
		"low": ((4.5, -9.0, 2.5), "persp"),
	}
	for view, (at, kind) in views.items():
		cam.data.type = "ORTHO" if kind == "ortho" else "PERSP"
		cam.data.ortho_scale = 12.0
		cam.location = Vector(at)
		cam.rotation_euler = (centre - Vector(at)).to_track_quat("-Z", "Y").to_euler()
		scene.render.filepath = "%s_%s.png" % (prefix, view)
		bpy.ops.render.render(write_still=True)
		print("[hs-overheads] preview %s" % scene.render.filepath)


def main() -> None:
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	made = build_scene()
	os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
	os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=False, export_apply=True,
		export_yup=True, export_materials="EXPORT")
	bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
	tris = sum(len(o.data.polygons) for o in made)
	print("[hs-overheads] %d kinds, %d meshes, %d faces -> %s" % (len(KINDS), len(made), tris, OUT_GLB))
	for a in argv:
		if a.startswith("--preview="):
			preview(a.split("=", 1)[1], made)


main()
