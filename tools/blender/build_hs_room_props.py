"""High Street's room props (#619 density pass): the bigger, detailed pieces the
rooms are dressed with, built in Blender 5.x (bpy), headless:

    blender -b --python tools/blender/build_hs_room_props.py

Repeatable and non-destructive: it empties its own scene of objects, rebuilds
every prop from nothing, saves a copy to art/high_street/hs_room_props.blend and
exports assets/models/high_street/hs_room_props.glb (one mesh per prop and
palette key, named prop__<kind>__<key>). The current file is never saved over.

Coordinates are written in the GAME's space (Godot: +Y up, -Z forward; a prop's
front is +Z, its origin the middle of its footprint on the floor) and converted
at the Blender boundary by to_blender(). Sizes below are the placement footprints
HSDressing uses (PROPS): keep them in step with scripts/levels/high_street/hs_dressing.gd.

| Prop | What | Footprint (x, height, depth) |
|---|---|---|
| records_shelf | a tall open shelving bay with box files on four shelves | 1.2 x 2.3 x 0.4 |
| desk_drawers | a desk with two drawer pedestals, a monitor and a keyboard | 1.6 x 0.78 x 0.8 |
| filing_cabinet | four-drawer steel cabinet with pulls | 0.5 x 1.3 x 0.6 |
| plant_fern | a glazed pot with a fan of fronds | 0.6 x 1.4 x 0.6 |
| notice_board | a cork board in a frame on the wall (pinned sheets) | 1.2 x 1.0 x 0.06 (wall) |
"""
import math
import os

import bmesh
import bpy
from mathutils import Vector

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_GLB = os.path.join(REPO, "assets", "models", "high_street", "hs_room_props.glb")
OUT_BLEND = os.path.join(REPO, "art", "high_street", "hs_room_props.blend")
SEG = 10

# name -> (sRGB colour, roughness, metallic)
PALETTE = {
	"carcass": ((0.19, 0.27, 0.23), 0.6, 0.0),  # the Branch Office's dark green
	"brass": ((0.62, 0.45, 0.16), 0.35, 0.8),
	"box": ((0.78, 0.70, 0.52), 0.8, 0.0),  # buff box files
	"box_red": ((0.55, 0.16, 0.12), 0.7, 0.0),
	"steel": ((0.55, 0.57, 0.58), 0.4, 0.7),
	"screen": ((0.05, 0.07, 0.08), 0.2, 0.0),
	"desk": ((0.52, 0.38, 0.24), 0.55, 0.0),
	"pot": ((0.66, 0.36, 0.24), 0.6, 0.0),
	"leaf": ((0.14, 0.42, 0.20), 0.7, 0.0),
	"cork": ((0.62, 0.48, 0.32), 0.9, 0.0),
	"paper": ((0.92, 0.91, 0.84), 0.9, 0.0),
	"pin": ((0.80, 0.12, 0.10), 0.5, 0.0),
}


def to_blender(v) -> Vector:
	"""Game space (y up, -z forward) to Blender's Z-up scene: (x, y, z) -> (x, -z, y)."""
	return Vector((v[0], -v[2], v[1]))


def material(key: str) -> bpy.types.Material:
	mat = bpy.data.materials.new("hs_prop_" + key)
	mat.use_nodes = True
	colour, rough, metal = PALETTE[key]
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = (*colour, 1.0)
	bsdf.inputs["Roughness"].default_value = rough
	bsdf.inputs["Metallic"].default_value = metal
	return mat


class Part:
	"""Geometry for one prop, split by palette key; pieces are placed in game space."""

	def __init__(self) -> None:
		self.bms: dict[str, bmesh.types.BMesh] = {}

	def _bm(self, key: str) -> bmesh.types.BMesh:
		if key not in self.bms:
			self.bms[key] = bmesh.new()
		return self.bms[key]

	def box(self, key: str, c, s, yaw: float = 0.0) -> None:
		"""A box of size s centred at c (game space), turned by yaw (radians) about y."""
		bm = self._bm(key)
		cy, sy = math.cos(yaw), math.sin(yaw)
		verts = []
		for ix in (-0.5, 0.5):
			for iy in (-0.5, 0.5):
				for iz in (-0.5, 0.5):
					x, y, z = ix * s[0], iy * s[1], iz * s[2]
					gx = c[0] + x * cy + z * sy
					gz = c[2] - x * sy + z * cy
					verts.append(bm.verts.new(to_blender((gx, c[1] + y, gz))))
		for q in [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]:
			bm.faces.new([verts[i] for i in q])

	def cylinder(self, key: str, base, r0: float, r1: float, h: float) -> None:
		"""A (tapered) upright cylinder standing on base (game space)."""
		bm = self._bm(key)
		bottom, top = [], []
		for i in range(SEG):
			a = 2.0 * math.pi * i / SEG
			x, z = math.cos(a), math.sin(a)
			bottom.append(bm.verts.new(to_blender((base[0] + r0 * x, base[1], base[2] + r0 * z))))
			top.append(bm.verts.new(to_blender((base[0] + r1 * x, base[1] + h, base[2] + r1 * z))))
		for i in range(SEG):
			j = (i + 1) % SEG
			bm.faces.new([bottom[i], bottom[j], top[j], top[i]])
		bm.faces.new(list(reversed(bottom)))
		bm.faces.new(top)


def build_records_shelf(p: Part) -> None:
	w, h, d = 1.2, 2.3, 0.4
	p.box("carcass", (0, h / 2, 0), (w, h, 0.03))  # back
	for x in (-w / 2 + 0.015, w / 2 - 0.015):
		p.box("carcass", (x, h / 2, 0), (0.03, h, d))  # sides
	for i in range(5):
		y = 0.02 + i * (h - 0.04) / 4
		p.box("carcass", (0, y, 0.01), (w, 0.03, d))  # shelves
	for row in range(4):
		y0 = 0.05 + row * (h - 0.04) / 4
		for col, x in enumerate((-0.4, -0.13, 0.14, 0.38)):
			key = "box_red" if (row + col) % 5 == 0 else "box"
			p.box(key, (x, y0 + 0.15, 0.02), (0.22, 0.28, 0.32))  # box files


def build_desk_drawers(p: Part) -> None:
	w, h, d = 1.6, 0.78, 0.8
	p.box("desk", (0, h - 0.02, 0), (w, 0.04, d))  # top
	for x in (-w / 2 + 0.2, w / 2 - 0.2):
		p.box("desk", (x, 0.35, -0.02), (0.36, 0.7, d - 0.1))  # drawer pedestals
		for y in (0.22, 0.45, 0.62):
			p.box("brass", (x, y, d / 2 - 0.05), (0.2, 0.02, 0.02))  # drawer pulls
	p.box("screen", (0.0, h + 0.2, -0.25), (0.52, 0.34, 0.04))  # monitor
	p.box("steel", (0.0, h + 0.05, -0.25), (0.08, 0.1, 0.12))  # monitor stand
	p.box("steel", (0.0, h + 0.005, 0.12), (0.42, 0.01, 0.15))  # keyboard


def build_filing_cabinet(p: Part) -> None:
	w, h, d = 0.5, 1.3, 0.6
	p.box("steel", (0, h / 2, 0), (w, h, d))
	for i in range(4):
		y = 0.14 + i * 0.3
		p.box("carcass", (0, y, d / 2 + 0.005), (w - 0.04, 0.27, 0.01))  # drawer fronts
		p.box("brass", (0, y + 0.1, d / 2 + 0.02), (0.14, 0.025, 0.025))  # pulls


def build_plant_fern(p: Part) -> None:
	p.cylinder("pot", (0, 0, 0), 0.2, 0.25, 0.45)
	p.box("carcass", (0, 0.44, 0), (0.42, 0.03, 0.42))  # soil
	for i in range(9):
		yaw = 2.0 * math.pi * i / 9
		c = (0.2 * math.cos(yaw), 0.95 + 0.05 * (i % 3), 0.2 * math.sin(yaw))
		p.box("leaf", c, (0.08, 0.04, 0.5), yaw=yaw)  # fronds spread outwards


def build_notice_board(p: Part) -> None:
	w, h = 1.2, 1.0
	p.box("carcass", (0, 1.1 + h / 2, 0.02), (w, h, 0.03))  # frame
	p.box("cork", (0, 1.1 + h / 2, 0.04), (w - 0.06, h - 0.06, 0.01))  # cork
	for (x, y) in [(-0.4, 1.45), (-0.1, 1.7), (0.25, 1.35), (0.38, 1.8)]:
		p.box("paper", (x, y, 0.06), (0.22, 0.28, 0.005))  # sheets
		p.box("pin", (x, y + 0.13, 0.065), (0.02, 0.02, 0.02))  # pins


PROPS = {
	"records_shelf": build_records_shelf, "desk_drawers": build_desk_drawers, "filing_cabinet": build_filing_cabinet,
	"plant_fern": build_plant_fern, "notice_board": build_notice_board,
}


def main() -> None:
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	for name, build in PROPS.items():
		p = Part()
		build(p)
		for key, bm in p.bms.items():
			bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
			mesh = bpy.data.meshes.new("prop__%s__%s" % (name, key))
			bm.to_mesh(mesh)
			bm.free()
			mesh.materials.append(material(key))
			obj = bpy.data.objects.new(mesh.name, mesh)
			scene.collection.objects.link(obj)
	os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
	os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=False, export_apply=True, export_yup=True,
		export_materials="EXPORT")
	bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
	print("[hs-props] %d props -> %s" % (len(PROPS), OUT_GLB))


main()
