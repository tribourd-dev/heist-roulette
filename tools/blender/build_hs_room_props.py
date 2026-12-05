"""High Street's room props (#619 density pass, finish: the modelled props): the
pieces the rooms are dressed with, built in Blender 5.x (bpy), headless:

    D:/blender/blender.exe -b --python tools/blender/build_hs_room_props.py

Repeatable and non-destructive: it empties its own scene of objects, rebuilds
every prop from nothing, saves a copy to art/high_street/hs_room_props.blend and
exports assets/models/high_street/hs_room_props.glb (one mesh per prop and
palette key, named prop__<kind>__<key>). With --preview=PREFIX it also renders
three Workbench stills (PREFIX_front.png, PREFIX_side.png, PREFIX_low.png) after
the save.

Coordinates are written in the GAME's space (Godot: +Y up, -Z forward; a prop's
front is +Z, its origin the middle of its footprint on the floor) and converted
at the Blender boundary by to_blender(). Every box is bevelled (BEVEL), every
prop has a saturated accent a notch above its walls, and the screens and lamps
carry an emissive key (glow, glow_warm) that HSDressing lights up in the game.

| Prop | What | Footprint (x, height, depth) |
|---|---|---|
| records_shelf | an open shelving bay, box files with labels in four colours, a wood plinth and cornice | 1.2 x 2.3 x 0.4 |
| desk_drawers | a walnut desk with two drawer pedestals (labelled, brass pulls), a lit monitor, keyboard, paper, a pen pot and a desk lamp | 1.6 x 0.78 x 0.8 (the monitor and lamp stand above it) |
| filing_cabinet | four-drawer steel cabinet, teal drawer fronts, label holders, brass pulls | 0.5 x 1.3 x 0.6 |
| plant_fern | a terracotta pot, soil, and curved fronds (tapered segments) | 0.6 x 1.4 x 0.6 (fronds reach about 0.35 m out) |
| notice_board | a wood-framed cork board with pinned sheets, ink lines and coloured pins (on the wall) | 1.2 x 1.0 x 0.06 (wall) |

Triangles: about 9 k faces in all, the GLB's measure is recorded in docs/ASSET_MANIFEST.md.
Flat palette colours, bevelled edges, no UVs: the game's loader keeps only positions
(HSDressing reads vertices and indices), so a texture would never reach the game.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_GLB = os.path.join(REPO, "assets", "models", "high_street", "hs_room_props.glb")
OUT_BLEND = os.path.join(REPO, "art", "high_street", "hs_room_props.blend")
SEG = 10
BEVEL = 0.012  # the chunky bevel on every box (m); smaller pieces take less

# name -> (sRGB colour, roughness, metallic, emission strength). The same keys, numbers and
# colours as HSDressing.PROPS_PALETTE: change both together.
PALETTE = {
	"wood": ((0.66, 0.34, 0.14), 0.45, 0.0, 0.0),
	"wood_dark": ((0.36, 0.16, 0.07), 0.5, 0.0, 0.0),
	"steel": ((0.62, 0.66, 0.70), 0.35, 0.8, 0.0),
	"brass": ((0.92, 0.62, 0.14), 0.25, 0.9, 0.0),
	"teal": ((0.04, 0.58, 0.55), 0.45, 0.0, 0.0),
	"box_buff": ((0.93, 0.76, 0.42), 0.8, 0.0, 0.0),
	"box_red": ((0.86, 0.14, 0.09), 0.7, 0.0, 0.0),
	"box_blue": ((0.08, 0.30, 0.88), 0.7, 0.0, 0.0),
	"box_green": ((0.12, 0.70, 0.24), 0.7, 0.0, 0.0),
	"paper": ((0.98, 0.97, 0.90), 0.9, 0.0, 0.0),
	"ink": ((0.10, 0.14, 0.46), 0.9, 0.0, 0.0),
	"screen_frame": ((0.05, 0.05, 0.06), 0.3, 0.0, 0.0),
	"glow": ((0.35, 0.95, 1.0), 0.2, 0.0, 6.0),
	"lamp_shade": ((1.0, 0.50, 0.12), 0.6, 0.0, 0.0),
	"glow_warm": ((1.0, 0.85, 0.45), 0.2, 0.0, 8.0),
	"key": ((0.92, 0.92, 0.94), 0.4, 0.0, 0.0),
	"pot": ((0.90, 0.38, 0.18), 0.5, 0.0, 0.0),
	"soil": ((0.20, 0.12, 0.06), 0.95, 0.0, 0.0),
	"leaf": ((0.05, 0.64, 0.22), 0.5, 0.0, 0.0),
	"leaf_dark": ((0.02, 0.40, 0.14), 0.5, 0.0, 0.0),
	"cork": ((0.78, 0.56, 0.30), 0.9, 0.0, 0.0),
	"pin_red": ((0.95, 0.10, 0.10), 0.4, 0.0, 0.0),
	"pin_blue": ((0.10, 0.40, 1.00), 0.4, 0.0, 0.0),
}

UP = Vector((0.0, 1.0, 0.0))


def to_blender(v) -> Vector:
	"""Game space (y up, -z forward) to Blender's Z-up scene: (x, y, z) -> (x, -z, y)."""
	return Vector((v[0], -v[2], v[1]))


def material(key: str) -> bpy.types.Material:
	mat = bpy.data.materials.new("hs_prop_" + key)
	mat.use_nodes = True
	colour, rough, metal, glow = PALETTE[key]
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = (*colour, 1.0)
	bsdf.inputs["Roughness"].default_value = rough
	bsdf.inputs["Metallic"].default_value = metal
	mat.diffuse_color = (*colour, 1.0)  # the viewport and the Workbench previews only
	if glow > 0.0:
		bsdf.inputs["Emission Color"].default_value = (*colour, 1.0)
		bsdf.inputs["Emission Strength"].default_value = glow
	return mat


def frame(fwd: Vector, side: Vector = None):
	"""An orthonormal game-space frame (side, up, fwd) with the given forward; side is horizontal if not given."""
	fwd = Vector(fwd).normalized()
	side = (UP.cross(fwd)).normalized() if side is None else Vector(side).normalized()
	up = fwd.cross(side).normalized()
	return side, up, fwd


class Part:
	"""Geometry for one prop, split by palette key; pieces are placed in game space."""

	def __init__(self) -> None:
		self.bms: dict[str, bmesh.types.BMesh] = {}

	def _bm(self, key: str) -> bmesh.types.BMesh:
		if key not in self.bms:
			self.bms[key] = bmesh.new()
		return self.bms[key]

	def oriented(self, key: str, c, s, side=(1.0, 0.0, 0.0), up=(0.0, 1.0, 0.0), fwd=(0.0, 0.0, 1.0), bevel: float = BEVEL) -> None:
		"""A bevelled box of size s (across, up, along) centred at c, its axes the given game-space vectors."""
		bm = self._bm(key)
		sd, up_v, fw = Vector(side), Vector(up), Vector(fwd)
		verts = bmesh.ops.create_cube(bm, size=1.0)["verts"]
		for v in verts:
			lx, ly, lz = v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]
			g = Vector(c) + sd * lx + up_v * ly + fw * lz
			v.co = to_blender(g)
		edges = list({e for v in verts for e in v.link_edges})
		off = min(bevel, min(s) * 0.4)
		bmesh.ops.bevel(bm, geom=edges, offset=off, offset_type="OFFSET", segments=2, affect="EDGES")

	def box(self, key: str, c, s, yaw: float = 0.0, bevel: float = BEVEL) -> None:
		"""A bevelled box of size s centred at c (game space), turned by yaw (radians) about y."""
		cy, sy = math.cos(yaw), math.sin(yaw)
		self.oriented(key, c, s, side=(cy, 0.0, -sy), up=(0.0, 1.0, 0.0), fwd=(sy, 0.0, cy), bevel=bevel)

	def tube(self, key: str, base, axis, h: float, r0: float, r1: float) -> None:
		"""A closed (tapered) round tube from base (game space) along the axis for h; r0 at base, r1 at the top."""
		bm = self._bm(key)
		a = Vector(axis).normalized()
		ref = Vector((1.0, 0.0, 0.0)) if abs(a.x) < 0.9 else Vector((0.0, 0.0, 1.0))
		u = a.cross(ref).normalized()
		w = a.cross(u)
		bottom, top = [], []
		for i in range(SEG):
			t = 2.0 * math.pi * i / SEG
			ring = u * math.cos(t) + w * math.sin(t)
			bottom.append(bm.verts.new(to_blender(Vector(base) + ring * r0)))
			top.append(bm.verts.new(to_blender(Vector(base) + a * h + ring * r1)))
		for i in range(SEG):
			j = (i + 1) % SEG
			bm.faces.new([bottom[i], bottom[j], top[j], top[i]])
		bm.faces.new(list(reversed(bottom)))
		bm.faces.new(top)


def build_records_shelf(p: Part) -> None:
	w, h, d = 1.2, 2.3, 0.4
	back_z = -0.17
	p.box("wood_dark", (0, h / 2, back_z), (w, h, 0.03))  # back panel
	for x in (-w / 2 + 0.02, w / 2 - 0.02):
		p.box("wood", (x, h / 2, 0.0), (0.05, h, d))  # sides, a warm wood
	p.box("wood", (0, h - 0.02, 0.0), (w + 0.04, 0.05, d + 0.02))  # cornice
	p.box("wood_dark", (0, 0.05, 0.0), (w, 0.1, d))  # plinth
	shelf_ys = [0.12 + i * (h - 0.2) / 4 for i in range(5)]
	for y in shelf_ys:
		p.box("wood", (0, y, 0.0), (w - 0.1, 0.03, d - 0.02))  # shelves
	colours = ["box_buff", "box_red", "box_buff", "box_blue", "box_buff"]
	for row, sy in enumerate(shelf_ys[:4]):
		for col, x in enumerate((-0.44, -0.22, 0.0, 0.22, 0.44)):
			key = colours[(row * 2 + col) % len(colours)]
			if (row + col) % 3 == 1:
				key = "box_green"
			bw = 0.19
			y = sy + 0.015 + 0.14
			p.box(key, (x, y, 0.0), (bw, 0.28, 0.3))  # box file
			p.box("paper", (x, y + 0.05, 0.152), (0.12, 0.07, 0.004))  # its label
			p.box("ink", (x, y + 0.05, 0.155), (0.06, 0.008, 0.001))  # a line of writing


def build_desk_drawers(p: Part) -> None:
	w, h, d = 1.6, 0.78, 0.8
	p.box("wood", (0, h - 0.02, 0), (w, 0.05, d))  # top
	p.box("teal", (0, h - 0.06, d / 2 - 0.02), (w - 0.02, 0.02, 0.02))  # teal edge trim
	for x in (-w / 2 + 0.2, w / 2 - 0.2):
		p.box("wood_dark", (x, 0.36, -0.02), (0.36, 0.7, d - 0.1))  # pedestal
		for i, y in enumerate((0.16, 0.38, 0.6)):
			p.box("wood", (x, y, d / 2 - 0.035), (0.33, 0.19, 0.02))  # drawer front
			p.box("brass", (x, y + 0.04, d / 2 + 0.005), (0.14, 0.022, 0.03))  # pull
			p.box("paper", (x, y - 0.045, d / 2 + 0.003), (0.1, 0.035, 0.004))  # label holder
	# the monitor: a dark frame, a lit screen, a stand
	p.box("screen_frame", (0.0, 1.0, -0.26), (0.54, 0.36, 0.04))
	p.box("glow", (0.0, 1.0, -0.238), (0.48, 0.3, 0.006))  # the lit screen
	p.box("steel", (0.0, 0.86, -0.26), (0.07, 0.2, 0.07))  # stand
	p.box("steel", (0.0, 0.775, -0.26), (0.24, 0.02, 0.18))  # foot
	# keyboard: a tray and two rows of keys
	p.box("steel", (0.0, 0.775, 0.14), (0.44, 0.016, 0.16))
	for row, z in enumerate((0.1, 0.16)):
		for i in range(8):
			x = -0.165 + i * 0.047
			p.box("key", (x, 0.79, z), (0.035, 0.012, 0.035), bevel=0.003)
	p.box("paper", (-0.45, 0.79, 0.1), (0.22, 0.02, 0.3))  # a sheaf of paper
	p.tube("teal", (0.5, 0.79, 0.14), (0, 1, 0), 0.14, 0.04, 0.045)  # a pen pot
	# desk lamp: a brass foot, arm, shade and a warm bulb
	p.tube("brass", (0.6, 0.79, -0.22), (0, 1, 0), 0.02, 0.07, 0.07)
	p.box("brass", (0.6, 0.9, -0.22), (0.035, 0.22, 0.035), yaw=0.0)
	p.box("brass", (0.6, 1.0, -0.12), (0.035, 0.035, 0.22), yaw=0.0)  # the arm bends forward
	p.tube("lamp_shade", (0.6, 1.02, -0.12), (0, -1, 0), 0.13, 0.05, 0.12)
	p.tube("glow_warm", (0.6, 0.96, -0.12), (0, -1, 0), 0.01, 0.045, 0.045)


def build_filing_cabinet(p: Part) -> None:
	w, h, d = 0.5, 1.3, 0.6
	p.box("steel", (0, h / 2, 0), (w, h, d))  # body
	p.box("steel", (0, 0.03, 0), (w - 0.02, 0.06, d - 0.02))  # plinth
	p.box("teal", (0, h - 0.015, 0), (w - 0.04, 0.03, d - 0.06))  # top plate
	for i in range(4):
		y = 0.16 + i * 0.31
		p.box("teal", (0, y, d / 2 + 0.01), (w - 0.06, 0.27, 0.02))  # drawer front
		p.box("paper", (0, y + 0.1, d / 2 + 0.024), (0.12, 0.04, 0.004))  # label holder
		p.box("brass", (0, y + 0.02, d / 2 + 0.03), (0.16, 0.024, 0.026))  # pull


def build_plant_fern(p: Part) -> None:
	p.tube("pot", (0, 0, 0), (0, 1, 0), 0.45, 0.19, 0.25)  # the terracotta pot
	p.tube("pot", (0, 0.43, 0), (0, 1, 0), 0.04, 0.27, 0.27)  # the rim
	p.tube("soil", (0, 0.42, 0), (0, 1, 0), 0.03, 0.23, 0.23)  # soil
	n = 11
	for i in range(n):
		yaw = 2.0 * math.pi * i / n
		key = "leaf_dark" if i % 3 == 0 else "leaf"
		pos = Vector((0.04 * math.cos(yaw), 0.46, 0.04 * math.sin(yaw)))
		for seg, pitch_deg in enumerate((70, 52, 34, 12)):
			pitch = math.radians(pitch_deg)
			fwd = Vector((math.cos(yaw) * math.cos(pitch), math.sin(pitch), math.sin(yaw) * math.cos(pitch)))
			side, up, fw = frame(fwd)
			length = 0.18
			width = (0.075, 0.07, 0.055, 0.035)[seg]
			p.oriented(key, pos + fwd * length / 2, (width, 0.012, length), side=side, up=up, fwd=fw, bevel=0.004)
			pos = pos + fwd * length


def build_notice_board(p: Part) -> None:
	w, h = 1.2, 1.0
	yc = h / 2
	p.box("wood", (0, yc, 0.0), (w, h, 0.04))  # the frame's back
	for x in (-w / 2 + 0.03, w / 2 - 0.03):
		p.box("wood", (x, yc, 0.015), (0.06, h, 0.06))  # frame sides
	for y in (0.03, h - 0.03):
		p.box("wood", (0, y + 0.0, 0.015), (w, 0.06, 0.06))  # frame top and bottom
	p.box("cork", (0, yc, 0.024), (w - 0.1, h - 0.1, 0.012))  # the cork
	sheets = [(-0.38, 0.72, 0.0), (-0.12, 0.7, 0.05), (0.14, 0.32, -0.04), (0.38, 0.68, 0.0), (0.22, 0.2, 0.06)]
	for x, y, yaw in sheets:
		p.box("paper", (x, y, 0.034), (0.22, 0.28, 0.003), yaw=yaw, bevel=0.002)
		for k in range(3):
			p.box("ink", (x, y + 0.08 - k * 0.05, 0.037), (0.15, 0.008, 0.001), yaw=yaw, bevel=0.0005)
	for x, y, key in [(-0.38, 0.86, "pin_red"), (-0.12, 0.84, "pin_blue"), (0.14, 0.46, "pin_red"), (0.38, 0.82, "pin_blue")]:
		p.tube(key, (x, y, 0.036), (0, 0, 1), 0.012, 0.012, 0.01)  # a pin


PROPS = {
	"records_shelf": build_records_shelf, "desk_drawers": build_desk_drawers, "filing_cabinet": build_filing_cabinet,
	"plant_fern": build_plant_fern, "notice_board": build_notice_board,
}


def build_scene() -> list:
	"""Builds every prop into the (emptied) startup scene. Returns the objects made."""
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	made = []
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
			made.append(obj)
	return made


def preview(prefix: str, made: list) -> None:
	"""Three Workbench stills of the props on a grid (the scene is saved before this runs)."""
	scene = bpy.context.scene
	names = list(PROPS)
	for obj in made:
		i = names.index(obj.name.split("__")[1])
		obj.location = Vector((i * 2.2, 0.0, 0.0))
	cam = bpy.data.objects.new("PreviewCam", bpy.data.cameras.new("PreviewCam"))
	scene.collection.objects.link(cam)
	sun = bpy.data.objects.new("PreviewSun", bpy.data.lights.new("PreviewSun", "SUN"))
	scene.collection.objects.link(sun)
	sun.rotation_euler = (math.radians(50), 0.0, math.radians(30))
	scene.camera = cam
	scene.render.engine = "BLENDER_WORKBENCH"
	scene.display.shading.color_type = "MATERIAL"  # the palette's colours in the stills
	scene.render.resolution_x = 1400
	scene.render.resolution_y = 900
	centre = Vector((4.4, 0.0, 1.1))
	views = {"front": ((4.4, -22.0, 1.1), "ortho"), "side": ((-22.0, 0.0, 1.1), "ortho"), "low": ((4.4, -9.0, 3.0), "persp")}
	for view, (at, kind) in views.items():
		cam.data.type = "ORTHO" if kind == "ortho" else "PERSP"
		cam.data.ortho_scale = 9.0
		cam.location = Vector(at)
		cam.rotation_euler = (centre - Vector(at)).to_track_quat("-Z", "Y").to_euler()
		scene.render.filepath = "%s_%s.png" % (prefix, view)
		bpy.ops.render.render(write_still=True)
		print("[hs-props] preview %s" % scene.render.filepath)


def main() -> None:
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	made = build_scene()
	os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
	os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=False, export_apply=True,
		export_yup=True, export_materials="EXPORT")
	bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
	faces = sum(len(o.data.polygons) for o in made)
	print("[hs-props] %d props, %d meshes, %d faces -> %s" % (len(PROPS), len(made), faces, OUT_GLB))
	for a in argv:
		if a.startswith("--preview="):
			preview(a.split("=", 1)[1], made)


main()
