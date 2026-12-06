"""High Street's signage (#690): the branch's name board, the blade sign by the
front door and the lit Open sign, built in Blender 5.x (bpy), headless:

    D:/blender/blender.exe -b --python tools/blender/build_hs_signage.py [-- --preview=PREFIX]

Repeatable: it empties its own scene, paints the enamel face (hs_paint.py) into
assets/textures/high_street/hs_sign_enamel.png, builds the three signs, saves
art/high_street/hs_signage.blend and exports one GLB each into
assets/models/high_street/ (flat materials inside; the enamel faces, the meshes
named <sign>__enamel, carry UVs and take the picture from HSSignage). The wording
is NOT modelled: HSSignage prints it on the faces with translatable labels.

Game space (Godot: +Y up); a wall sign's back is z = 0 and it faces +z.

| Sign | What | Size (x, y, z) | Where the wording goes |
|---|---|---|---|
| hs_name_board | a jade enamel board in a chunky brass frame with corner bosses, three brass picture lamps over it (lit hoods), two wall brackets | 4.4 x 1.5 x 0.42 | the face, 4.0 x 0.84 at z = 0.085, centred on y = 0 |
| hs_blade_sign | a brass wall plate, an iron arm with a scroll and a tie rod, a two-sided enamel board on two hangers, a lantern on the arm's end | 0.3 x 1.5 x 1.5 (it projects along +z) | both faces of the board (x = +-0.045), 0.86 x 0.56, centred at (0, -0.62, 0.86) |
| hs_open_sign | an iron lightbox on a wall plate with a lit opal face and a glowing tube round it | 1.0 x 0.5 x 0.14 | the face, 0.78 x 0.3 at z = 0.125 |
"""
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hs_paint  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(REPO, "assets", "models", "high_street")
OUT_BLEND = os.path.join(REPO, "art", "high_street", "hs_signage.blend")
TEX = os.path.join(REPO, "assets", "textures", "high_street", "hs_sign_enamel.png")
SEG = 12
BEVEL = 0.012

# key -> (sRGB colour, roughness, metallic, emission strength). The art bible's brass and jade.
PALETTE = {
	"brass": ((0.95, 0.68, 0.20), 0.3, 0.45, 0.0),
	"brass_dark": ((0.70, 0.46, 0.12), 0.38, 0.45, 0.0),
	"iron": ((0.07, 0.08, 0.09), 0.5, 0.6, 0.0),
	"enamel": ((1.0, 1.0, 1.0), 0.28, 0.0, 0.0),  # the painted face
	"glow_warm": ((1.0, 0.84, 0.50), 0.3, 0.0, 6.0),
	"opal": ((1.0, 0.86, 0.56), 0.35, 0.0, 0.3),
	"tube": ((1.0, 0.52, 0.16), 0.3, 0.0, 2.2),
}


def to_blender(v) -> Vector:
	return Vector((v[0], -v[2], v[1]))


def paint_enamel():
	"""The board's face, 4 x 1 m of jade enamel: deeper toward the edges, a brass double line, a sheen."""
	s = hs_paint.Sheet(1.0, 131, 1024, 256, 4.0)
	s.img[:] = s.painted("#1F5A4A", "#2F7A62", blotch=0.6, amount=0.06, stroke=0.04)
	ex = np.minimum(s.X, 4.0 - s.X)
	ey = np.minimum(s.Y, 1.0 - s.Y)
	e = np.minimum(ex, ey)
	s.shade(-0.35 * hs_paint.smooth(0.22, 0.0, e))
	for d, w in ((0.07, 0.014), (0.105, 0.006)):
		line = np.abs(e - d) < w / 2
		keep = s.img.copy()
		s.img[line] = hs_paint.srgb("#D9A441")
		s.shade(np.where(line & (ey < ex) & (s.Y > 0.5), 0.35, 0.0))
		s.shade(np.where(line & (ey < ex) & (s.Y < 0.5), -0.25, 0.0))
		del keep
	sheen = np.exp(-(((s.X * 0.25 + (1 - s.Y) * 0.6) - 0.55) / 0.07) ** 2)
	s.shade(0.10 * sheen * (e > 0.12))
	return hs_paint.save_png(bpy, "hs_sign_enamel", s.to_bytes(), TEX)


def material(key: str, image=None) -> bpy.types.Material:
	mat = bpy.data.materials.new("hs_sign_" + key)
	mat.use_nodes = True
	colour, rough, metal, glow = PALETTE[key]
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = (*colour, 1.0)
	bsdf.inputs["Roughness"].default_value = rough
	bsdf.inputs["Metallic"].default_value = metal
	mat.diffuse_color = (*colour, 1.0)
	if glow > 0.0:
		bsdf.inputs["Emission Color"].default_value = (*colour, 1.0)
		bsdf.inputs["Emission Strength"].default_value = glow
	if image is not None:
		tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
		tex.image = image
		mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	return mat


class Part:
	"""One sign's geometry, split by palette key; pieces are placed in game space."""

	def __init__(self) -> None:
		self.bms = {}

	def _bm(self, key: str):
		if key not in self.bms:
			self.bms[key] = bmesh.new()
			self.bms[key].loops.layers.uv.new("UVMap")
		return self.bms[key]

	def oriented(self, key: str, c, s, side=(1.0, 0.0, 0.0), up=(0.0, 1.0, 0.0), fwd=(0.0, 0.0, 1.0), bevel: float = BEVEL) -> None:
		bm = self._bm(key)
		sd, up_v, fw = Vector(side).normalized(), Vector(up).normalized(), Vector(fwd).normalized()
		verts = bmesh.ops.create_cube(bm, size=1.0)["verts"]
		for v in verts:
			g = Vector(c) + sd * (v.co.x * s[0]) + up_v * (v.co.y * s[1]) + fw * (v.co.z * s[2])
			v.co = to_blender(g)
		edges = list({e for v in verts for e in v.link_edges})
		off = min(bevel, min(s) * 0.4)
		if off > 0:
			bmesh.ops.bevel(bm, geom=edges, offset=off, offset_type="OFFSET", segments=2, affect="EDGES")

	def box(self, key: str, c, s, bevel: float = BEVEL) -> None:
		self.oriented(key, c, s, bevel=bevel)

	def tube(self, key: str, base, axis, h: float, r0: float, r1: float, seg: int = SEG) -> None:
		bm = self._bm(key)
		a = Vector(axis).normalized()
		ref = Vector((1.0, 0.0, 0.0)) if abs(a.x) < 0.9 else Vector((0.0, 0.0, 1.0))
		u = a.cross(ref).normalized()
		w = a.cross(u)
		bottom, top = [], []
		for i in range(seg):
			t = 2.0 * math.pi * i / seg
			ring = u * math.cos(t) + w * math.sin(t)
			bottom.append(bm.verts.new(to_blender(Vector(base) + ring * r0)))
			top.append(bm.verts.new(to_blender(Vector(base) + a * h + ring * r1)))
		for i in range(seg):
			j = (i + 1) % seg
			bm.faces.new([bottom[i], bottom[j], top[j], top[i]])
		bm.faces.new(list(reversed(bottom)))
		bm.faces.new(top)

	def rod(self, key: str, a, b, r: float, seg: int = 8) -> None:
		a, b = Vector(a), Vector(b)
		self.tube(key, a, b - a, (b - a).length, r, r, seg)

	def path(self, key: str, pts, r: float, seg: int = 8) -> None:
		"""A bent rod through the points, a ball at each joint so the bends read round."""
		for p0, p1 in zip(pts[:-1], pts[1:]):
			self.rod(key, p0, p1, r, seg)
		for p in pts[1:-1]:
			self.ball(key, p, r * 1.02, 6)

	def ball(self, key: str, c, r: float, seg: int = 10, squash: float = 1.0) -> None:
		bm = self._bm(key)
		made = bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(4, seg // 2 + 1), radius=1.0)["verts"]
		for v in made:
			g = Vector(c) + Vector((v.co.x * r, v.co.z * r * squash, v.co.y * r))
			v.co = to_blender(g)

	def face(self, key: str, c, w: float, h: float, normal, u0: float = 0.0, u1: float = 1.0) -> None:
		"""A flat picture: w x h centred at c facing `normal` (+-z or +-x), the sheet's u0..u1 across it."""
		bm = self._bm(key)
		uv = bm.loops.layers.uv[0]
		n = Vector(normal)
		side = Vector((0.0, 1.0, 0.0)).cross(n).normalized()
		c = Vector(c)
		pts = [c - side * w / 2 - Vector((0, h / 2, 0)), c + side * w / 2 - Vector((0, h / 2, 0)),
			c + side * w / 2 + Vector((0, h / 2, 0)), c - side * w / 2 + Vector((0, h / 2, 0))]
		f = bm.faces.new([bm.verts.new(to_blender(p)) for p in pts])
		for loop, t in zip(f.loops, ((u0, 0.0), (u1, 0.0), (u1, 1.0), (u0, 1.0))):
			loop[uv].uv = t


def _frame(p: Part, c, w: float, h: float, bar: float, depth: float, axis: str = "z") -> None:
	"""A chunky brass frame round a w x h face centred at c, with a boss on each corner."""
	cx, cy, cz = c
	def at(a: float, y: float):
		return (cx + a, cy + y, cz) if axis == "z" else (cx, cy + y, cz + a)
	def size(a: float, y: float):
		return (a, y, depth) if axis == "z" else (depth, y, a)
	for y in (-h / 2 - bar / 2, h / 2 + bar / 2):
		p.box("brass", at(0.0, y), size(w + bar * 2, bar), 0.018)
	for a in (-w / 2 - bar / 2, w / 2 + bar / 2):
		p.box("brass", at(a, 0.0), size(bar, h), 0.018)
	for a in (-w / 2 - bar / 2, w / 2 + bar / 2):
		for y in (-h / 2 - bar / 2, h / 2 + bar / 2):
			p.box("brass_dark", at(a, y), size(bar * 1.35, bar * 1.35) if axis == "z" else (depth * 1.25, bar * 1.35, bar * 1.35), 0.02)
			if axis == "z":
				p.ball("brass", (cx + a, cy + y, cz + depth / 2 + 0.008), bar * 0.36, 8, 1.0)


def build_name_board(p: Part) -> None:
	w, h = 4.0, 0.84
	p.box("iron", (0, 0, 0.035), (w + 0.16, h + 0.16, 0.07), 0.01)  # the back
	p.face("enamel", (0, 0, 0.0855), w, h, (0, 0, 1))
	p.box("brass_dark", (0, 0, 0.074), (w + 0.02, h + 0.02, 0.02), 0.0)  # under the face's edge
	_frame(p, (0, 0, 0.07), w, h, 0.11, 0.11)
	# two brackets under it, as if it sat on the wall on scrolled corbels
	for x in (-1.45, 1.45):
		p.box("brass_dark", (x, -h / 2 - 0.19, 0.05), (0.09, 0.16, 0.10), 0.02)
		p.ball("brass", (x, -h / 2 - 0.29, 0.06), 0.045, 8)
	# three picture lamps: a bent arm from the frame's top, a hood, its lit underside
	for x in (-1.35, 0.0, 1.35):
		top = h / 2 + 0.11
		p.box("brass_dark", (x, top + 0.03, 0.05), (0.12, 0.07, 0.07), 0.015)
		p.path("brass", [(x, top + 0.04, 0.06), (x, top + 0.2, 0.10), (x, top + 0.29, 0.22), (x, top + 0.26, 0.33)], 0.016)
		fwd = Vector((0.0, -0.5, 0.86)).normalized()
		p.oriented("brass", (x, top + 0.215, 0.335), (0.62, 0.075, 0.13), up=(0, 0.86, 0.5), fwd=fwd, bevel=0.03)
		p.oriented("glow_warm", (x, top + 0.178, 0.318), (0.54, 0.014, 0.085), up=(0, 0.86, 0.5), fwd=fwd, bevel=0.004)
		for sx in (-0.31, 0.31):
			p.ball("brass_dark", (x + sx, top + 0.215, 0.335), 0.04, 8)


def build_blade_sign(p: Part) -> None:
	# the wall plate and the arm
	p.box("brass_dark", (0, -0.05, 0.02), (0.2, 0.62, 0.04), 0.015)
	p.box("brass", (0, -0.05, 0.045), (0.12, 0.5, 0.03), 0.012)
	for y in (0.17, -0.27):
		p.ball("brass", (0, y, 0.065), 0.022, 8)
	p.box("iron", (0, 0.0, 0.72), (0.055, 0.055, 1.36), 0.012)  # the arm
	p.path("iron", [(0, -0.30, 0.05), (0, -0.2, 0.3), (0, -0.04, 0.55)], 0.02)  # the stay under it
	# a scroll in the angle: a ring of short rods
	c = Vector((0.0, 0.2, 0.26))
	pts = []
	for i in range(15):
		t = i / 14.0
		ang = -math.pi / 2 + t * math.pi * 1.75
		r = 0.17 * (1 - 0.55 * t)
		pts.append((0.0, c.y + r * math.sin(ang), c.z + r * math.cos(ang)))
	p.path("iron", pts, 0.016, 6)
	p.rod("iron", (0, 0.03, 0.26), (0, 0.03, 0.05), 0.016)
	# the tie rod over the arm, up to the wall
	p.rod("iron", (0, 0.56, 0.04), (0, 0.03, 1.25), 0.012)
	p.ball("brass", (0, 0.56, 0.04), 0.03, 8)
	# the lantern on the arm's end
	p.box("iron", (0, 0.0, 1.42), (0.09, 0.09, 0.06), 0.012)
	p.tube("brass", (0, -0.03, 1.42), (0, -1, 0), 0.05, 0.03, 0.075, 10)
	p.ball("glow_warm", (0, -0.15, 1.42), 0.085, 10, 1.1)
	p.tube("brass", (0, -0.235, 1.42), (0, -1, 0), 0.03, 0.03, 0.01, 8)
	# the board, on two hangers
	bw, bh = 0.86, 0.56
	bc = (0.0, -0.62, 0.86)
	for z in (bc[2] - 0.3, bc[2] + 0.3):
		p.rod("iron", (0, -0.03, z), (0, bc[1] + bh / 2 + 0.07, z), 0.011)
		p.ball("brass", (0, -0.03, z), 0.024, 8)
		p.ball("brass", (0, bc[1] + bh / 2 + 0.085, z), 0.024, 8)
	p.box("iron", bc, (0.07, bh + 0.1, bw + 0.1), 0.01)
	for sx in (-1.0, 1.0):
		p.face("enamel", (sx * 0.0455, bc[1], bc[2]), bw, bh, (sx, 0, 0), 0.0, 0.6)
	_frame(p, bc, bw, bh, 0.075, 0.12, "x")
	# a pediment on the board's top and a drop finial under it
	p.oriented("brass", (0, bc[1] + bh / 2 + 0.115, bc[2]), (0.09, 0.05, 0.5), bevel=0.02)
	p.ball("brass", (0, bc[1] - bh / 2 - 0.12, bc[2]), 0.04, 8, 1.3)


def build_open_sign(p: Part) -> None:
	w, h = 0.78, 0.30
	p.box("brass_dark", (0, 0.0, 0.012), (1.0, 0.5, 0.024), 0.01)  # the wall plate
	p.box("iron", (0, 0, 0.07), (w + 0.14, h + 0.14, 0.10), 0.025)  # the case
	p.box("opal", (0, 0, 0.118), (w, h, 0.012), 0.004)  # the lit face
	# the tube round the face: four rods and round corners
	x, y, z, r = w / 2 + 0.035, h / 2 + 0.035, 0.132, 0.014
	cr = 0.05
	pts = []
	for cx, cy, a0 in ((x - cr, y - cr, 0.0), (-x + cr, y - cr, math.pi / 2), (-x + cr, -y + cr, math.pi), (x - cr, -y + cr, 1.5 * math.pi)):
		for i in range(5):
			a = a0 + i / 4.0 * math.pi / 2
			pts.append((cx + cr * math.cos(a), cy + cr * math.sin(a), z))
	pts.append(pts[0])
	p.path("tube", pts, r, 8)
	for sx in (-1.0, 1.0):
		for sy in (-1.0, 1.0):
			p.ball("brass", (sx * 0.46, sy * 0.21, 0.03), 0.02, 8)


SIGNS = {"hs_name_board": build_name_board, "hs_blade_sign": build_blade_sign, "hs_open_sign": build_open_sign}


def build_scene() -> dict:
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	image = paint_enamel()
	mats = {key: material(key, image if key == "enamel" else None) for key in PALETTE}
	made = {}
	for name, build in SIGNS.items():
		p = Part()
		build(p)
		made[name] = []
		for key, bm in p.bms.items():
			bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces]) if key != "enamel" else None
			mesh = bpy.data.meshes.new("%s__%s" % (name, key))
			bm.to_mesh(mesh)
			bm.free()
			mesh.materials.append(mats[key])
			obj = bpy.data.objects.new(mesh.name, mesh)
			scene.collection.objects.link(obj)
			made[name].append(obj)
	return made


def export(made: dict) -> None:
	"""One GLB per sign: only that sign's objects are in the view layer while it exports."""
	os.makedirs(OUT_DIR, exist_ok=True)
	for name, objs in made.items():
		for other, others in made.items():
			for o in others:
				o.hide_viewport = other != name
				o.hide_render = other != name
		bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, name + ".glb"), export_format="GLB", use_selection=False,
			use_visible=True, export_apply=True, export_yup=True, export_materials="EXPORT", export_image_format="NONE")
		print("[hs-signage] %s: %d triangles" % (name, sum(sum(len(f.vertices) - 2 for f in o.data.polygons) for o in objs)))
	for objs in made.values():
		for o in objs:
			o.hide_viewport = False
			o.hide_render = False


def preview(prefix: str, made: dict) -> None:
	scene = bpy.context.scene
	spots = {"hs_name_board": (0.0, 2.2, 0.0), "hs_blade_sign": (3.6, 2.6, 0.0), "hs_open_sign": (-3.4, 2.0, 0.0)}
	for name, objs in made.items():
		for o in objs:
			o.location = to_blender(spots[name])
	mesh = bpy.data.meshes.new("pv_wall")
	bm = bmesh.new()
	bmesh.ops.create_cube(bm, size=1.0)
	for v in bm.verts:
		v.co = to_blender((v.co.x * 12.0, 2.0 + v.co.z * 4.0, -0.1 - v.co.y * 0.2))
	bm.to_mesh(mesh)
	bm.free()
	m = bpy.data.materials.new("pv_wall")
	m.use_nodes = True
	next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.03, 0.19, 0.12, 1.0)
	mesh.materials.append(m)
	scene.collection.objects.link(bpy.data.objects.new("pv_wall", mesh))
	cam = bpy.data.objects.new("PreviewCam", bpy.data.cameras.new("PreviewCam"))
	scene.collection.objects.link(cam)
	sun = bpy.data.objects.new("PreviewSun", bpy.data.lights.new("PreviewSun", "SUN"))
	sun.data.energy = 2.5
	sun.data.color = (1.0, 0.9, 0.76)
	sun.rotation_euler = (math.radians(50), 0.0, math.radians(-30))
	scene.collection.objects.link(sun)
	world = bpy.data.worlds.new("pv_world")
	world.use_nodes = True
	bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
	bg.inputs["Color"].default_value = (0.5, 0.56, 0.75, 1.0)
	bg.inputs["Strength"].default_value = 0.6
	scene.world = world
	scene.camera = cam
	scene.render.engine = "BLENDER_EEVEE"
	scene.view_settings.view_transform = "Standard"
	scene.render.resolution_x = 1600
	scene.render.resolution_y = 900
	cam.data.lens = 30
	views = {"front": ((0.3, 2.0, 7.5), (0.3, 2.3, 0.0)), "left": ((-5.5, 1.7, 3.6), (0.5, 2.3, 0.0)), "right": ((6.4, 1.6, 3.2), (1.5, 2.3, 0.3)),
		"blade": ((5.6, 2.0, 2.4), (3.6, 2.2, 0.8)), "open": ((-2.6, 1.8, 1.6), (-3.4, 2.0, 0.0))}
	for view, (at, look) in views.items():
		cam.location = to_blender(at)
		cam.rotation_euler = (to_blender(look) - to_blender(at)).to_track_quat("-Z", "Y").to_euler()
		scene.render.filepath = "%s_%s.png" % (prefix, view)
		bpy.ops.render.render(write_still=True)
		print("[hs-signage] preview %s" % scene.render.filepath)


def main() -> None:
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	made = build_scene()
	export(made)
	os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
	for image in bpy.data.images:
		if image.filepath_raw:
			image.filepath = bpy.path.relpath(image.filepath_raw, start=os.path.dirname(OUT_BLEND))
	bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND, relative_remap=False)
	if os.path.exists(OUT_BLEND + "1"):
		os.remove(OUT_BLEND + "1")  # Blender's backup of the last save: not a source
	for a in argv:
		if a.startswith("--preview="):
			preview(a.split("=", 1)[1], made)


main()
