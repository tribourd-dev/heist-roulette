"""Shared by High Street's later props files (build_hs_public_props_4.py on): a piece's
kits by key, the small parts every prop is dressed with (a moulded frame, a dome, a
disc, a tin, a mug, a typed sheet), and the build itself: fit check, export, source
file and Workbench stills. On hs_props_kit.py; game space (+y up, +z the front).

A builder script gives build() its tag, its files, the kinds in order, each kind's
box (game space, x0 y0 z0 x1 y1 z1) and its builder; meshes are named
kit__<kind>__<key>, read by HSArtProps:

	paint  the props' swatch sheet, hs_props_paint.png (read here, never repainted)
	art    the pictures' sheet, hs_wall_art.png (read here: build_hs_public_props_2.py paints it)
	lamp   a lit shade, globe or pilot lamp (the game's lamp glow; no picture)
	cellar the old cellar and coal mine's swatch sheet, hs_cellar_paint.png (read here:
	       build_hs_cellar_mine.py paints it); build its parts inside `with cellar_swatches():`
"""
import ast
import contextlib
import math
import os
import re
import sys
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import hs_props_kit  # noqa: E402
import hs_wall_art  # noqa: E402
from hs_props_kit import B, Kit, rot  # noqa: E402

TEX_DIR = ROOT / "assets/textures/high_street"
MODELS = ROOT / "assets/models/high_street"
SOURCES = ROOT / "art/high_street"


def cellar_swatch_table() -> dict:
	"""The cellar and mine kit's swatch table, read from build_hs_cellar_mine.py's source (that script builds
	when imported): name -> (cell, base, alt, roughness, metallic, style)."""
	tree = ast.parse((HERE / "build_hs_cellar_mine.py").read_text(encoding="utf-8"))
	for node in tree.body:
		if isinstance(node, ast.Assign) and any(isinstance(t, ast.Name) and t.id == "SWATCH" for t in node.targets):
			return ast.literal_eval(node.value)
	raise SystemExit("build_hs_cellar_mine.py has no SWATCH table")


@contextlib.contextmanager
def cellar_swatches():
	"""Inside, a Kit's swatch names are the cellar and mine sheet's (for a Piece's `cellar` kit)."""
	props = hs_props_kit.SWATCH
	hs_props_kit.SWATCH = cellar_swatch_table()
	try:
		yield
	finally:
		hs_props_kit.SWATCH = props


def turned(degrees: float, dx: float, dy: float) -> tuple:
	"""The offset (dx, dy) on a face looking +z, turned as rot("z", degrees) turns a box."""
	v = rot("z", degrees) @ B((dx, dy, 0.0))
	return (v.x, v.z)


class Piece:
	"""One kind (or variant): a Kit per key."""

	def __init__(self, name: str) -> None:
		self.name = name
		self.paint = Kit(name)
		self.art = Kit(name + "_art")
		self.lamp = Kit(name + "_lamp")
		self.cellar = Kit(name + "_cellar")

	def kits(self) -> dict:
		return {key: k for key, k in (("paint", self.paint), ("art", self.art), ("lamp", self.lamp), ("cellar", self.cellar)) if len(k.bm.faces) > 0}

	def picture(self, region: str, cx: float, cy: float, w: float, h: float, z: float, degrees: float = 0.0) -> None:
		"""A flat picture from the art sheet, facing +z, w x h about (cx, cy), turned in its plane."""
		u0, v0, u1, v1 = hs_wall_art.REGIONS[region]
		pts = []
		for dx, dy in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)):
			ox, oy = turned(degrees, dx, dy)
			pts.append((cx + ox, cy + oy, z))
		self.art.quad(pts[0], pts[1], pts[2], pts[3], [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])


def frame(k: Kit, cx: float, cy: float, w: float, h: float, prof, sw: str, grad=(0.2, 1.0)) -> None:
	"""A mitred frame facing +z round a w x h rectangle: prof is [(inset from the outer edge, z)...]."""
	rings = []
	for inset, z in prof:
		hw, hh = w / 2 - inset, h / 2 - inset
		rings.append([k.bm.verts.new(B(p)) for p in ((cx - hw, cy - hh, z), (cx + hw, cy - hh, z), (cx + hw, cy + hh, z), (cx - hw, cy + hh, z))])
	faces = []
	for o, i in zip(rings[:-1], rings[1:]):
		for j in range(4):
			j2 = (j + 1) % 4
			faces.append(k.bm.faces.new([o[j], o[j2], i[j2], i[j]]))
	k.paint(faces, sw, grad)


def dome(k: Kit, at, r: float, sw: str, sides: int = 6, grad=(0.5, 0.95), tall: float = 0.75, face=None) -> None:
	"""A dome on a face looking +z (or turned by `face`, a Blender-space matrix)."""
	k.lathe([(r, 0.0), (r * 0.78, r * tall * 0.6), (0.0, r * tall)], sw, sides, c=at, xf=face if face is not None else rot("x", 90), grad=grad,
		cap_bottom=False)


def disc(k: Kit, at, r: float, depth: float, sw: str, sides: int = 8, grad=(0.3, 0.95), face=None) -> None:
	"""A short cylinder standing off a face looking +z (or turned by `face`)."""
	k.lathe([(r, 0.0), (r, depth * 0.8), (r * 0.85, depth)], sw, sides, c=at, xf=face if face is not None else rot("x", 90), grad=grad,
		cap_bottom=False)


def can(k: Kit, at, r: float, h: float, sw: str, sides: int = 8, lid: str = "steel") -> None:
	"""A tin standing on `at`: a body and a lipped lid."""
	k.lathe([(r * 0.96, 0.0), (r, 0.01), (r, h * 0.9)], sw, sides, c=at, grad=(0.2, 1.0), cap_top=False)
	k.lathe([(r * 1.04, h * 0.9), (r * 1.04, h), (0.0, h)], lid, sides, c=at, grad=(0.5, 0.95), cap_bottom=False)


def mug(k: Kit, at, sw: str = "enamel_cream", r: float = 0.036, h: float = 0.08) -> None:
	k.lathe([(r * 0.8, 0.0), (r, 0.01), (r, h), (r * 0.82, h), (r * 0.8, h * 0.45), (0.0, h * 0.45)], sw, 8, c=at, grad=(0.3, 1.0))
	k.tube([(at[0] + r, at[1] + h * 0.8, at[2]), (at[0] + r * 1.7, at[1] + h * 0.6, at[2]), (at[0] + r, at[1] + h * 0.25, at[2])], r * 0.2, sw, 4, grad=(0.3, 1.0))


def sheet(k: Kit, cx: float, cy: float, w: float, h: float, degrees: float, z: float, sw: str = "enamel_cream", lines: int = 3) -> None:
	"""A sheet facing +z with a few lines of ink."""
	k.rbox((cx, cy, z), (w, h, 0.003), 0.0, sw, xf=rot("z", degrees), grad=(0.62, 0.95))
	for i in range(lines):
		ox, oy = turned(degrees, -w * (0.04 if i % 2 else 0.0), h * 0.26 - i * h * 0.17)
		k.rbox((cx + ox, cy + oy, z + 0.002), (w * (0.6 if i % 2 else 0.7), h * 0.045, 0.001), 0.0, "rubber", xf=rot("z", degrees), grad=(0.6, 0.9))


def flat_sheet(k: Kit, cx: float, y: float, cz: float, w: float, d: float, degrees: float = 0.0, sw: str = "enamel_cream", lines: int = 3) -> None:
	"""A sheet lying on a top at height y (its upper face), w x d about (cx, cz), with lines of ink across it."""
	k.rbox((cx, y - 0.002, cz), (w, 0.004, d), 0.0, sw, xf=rot("y", degrees), grad=(0.7, 0.95))
	a = math.radians(degrees)
	for i in range(lines):
		oz = -d * 0.3 + i * d * 0.2
		k.rbox((cx + math.sin(a) * oz, y + 0.0006, cz + math.cos(a) * oz), (w * (0.6 if i % 2 else 0.72), 0.001, d * 0.05), 0.0, "rubber", xf=rot("y", degrees),
			grad=(0.6, 0.9))


# --- Build -------------------------------------------------------------------------------------------

def image_material(name: str, image) -> bpy.types.Material:
	mat = bpy.data.materials.new(name)
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Roughness"].default_value = 0.55
	tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
	tex.image = image
	mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	return mat


def lamp_material() -> bpy.types.Material:
	mat = bpy.data.materials.new("hs_lamp_glow")
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = (1.0, 0.9, 0.7, 1.0)
	bsdf.inputs["Emission Color"].default_value = (1.0, 0.8, 0.5, 1.0)
	bsdf.inputs["Emission Strength"].default_value = 3.0
	mat.diffuse_color = (1.0, 0.93, 0.75, 1.0)
	return mat


def check_fits(tag: str, piece: Piece, kind: str, box: tuple) -> bool:
	x0, y0, z0, x1, y1, z1 = box
	tol = 0.002
	ok = True
	for key, k in piece.kits().items():
		lo, hi = k.bounds()
		inside = lo[0] >= x0 - tol and hi[0] <= x1 + tol and lo[1] >= y0 - tol and hi[1] <= y1 + tol and lo[2] >= z0 - tol and hi[2] <= z1 + tol
		print("[%s] %-16s %-5s x %.3f..%.3f  y %.3f..%.3f  z %.3f..%.3f  %s" % (tag, kind, key, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2],
			"fits" if inside else "OUTSIDE %s" % (box,)))
		ok = ok and inside
	return ok


def build(tag: str, stem: str, order: list, boxes: dict, builders: dict, variants: dict = None, hung: tuple = ()) -> None:
	"""Builds every kind into assets/models/high_street/<stem>.glb and art/high_street/<stem>.blend.
	`-- --preview=PREFIX` renders Workbench stills: PREFIX_all.png and PREFIX_<kind>.png (a kind in `hung`
	hangs from a ceiling and is seen from below)."""
	variants = variants or {}
	glb = MODELS / (stem + ".glb")
	blend = SOURCES / (stem + ".blend")
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	preview = next((a.split("=", 1)[1] for a in argv if a.startswith("--preview=")), "")
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	images = {}
	for key, file in (("paint", "hs_props_paint.png"), ("art", "hs_wall_art.png")):
		path = TEX_DIR / file
		if not path.exists():
			raise SystemExit("missing %s: build_hs_public_props.py and build_hs_public_props_2.py paint them" % path)
		images[key] = bpy.data.images.load(str(path))
	materials = {"paint": image_material("hs_props_paint", images["paint"]), "art": image_material("hs_wall_art", images["art"]), "lamp": lamp_material()}
	cellar_sheet = TEX_DIR / "hs_cellar_paint.png"
	if cellar_sheet.exists():  # only the files with mine pieces use it
		materials["cellar"] = image_material("hs_cellar_paint", bpy.data.images.load(str(cellar_sheet)))

	objects = {}
	tris = {}
	outside = []
	for kind in order:
		for v in range(variants.get(kind, 1)):
			piece = builders[kind](v) if kind in variants else builders[kind]()
			name = kind if v == 0 else "%s_v%d" % (kind, v)
			if not check_fits(tag, piece, kind, boxes[kind]):
				outside.append(name)
			objects[name] = []
			tris[name] = 0
			for key, k in piece.kits().items():
				mesh_name = "kit__%s__%s" % (name, key)
				mesh = k.to_mesh(bpy, mesh_name, materials[key])
				obj = bpy.data.objects.new(mesh_name, mesh)
				scene.collection.objects.link(obj)
				objects[name].append(obj)
				tris[name] += len(mesh.polygons)
			print("[%s] %-18s %5d triangles" % (tag, name, tris[name]))
	if outside:
		raise SystemExit("outside their boxes: %s" % ", ".join(outside))

	glb.parent.mkdir(parents=True, exist_ok=True)
	blend.parent.mkdir(parents=True, exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=False, export_apply=True, export_yup=True,
		export_materials="EXPORT", export_image_format="NONE", export_normals=True, export_texcoords=True)
	for image in bpy.data.images:
		if image.filepath_raw:
			image.filepath = bpy.path.relpath(image.filepath_raw, start=str(blend.parent))
	bpy.ops.wm.save_as_mainfile(filepath=str(blend), relative_remap=False)
	if os.path.exists(str(blend) + "1"):
		os.remove(str(blend) + "1")  # Blender's backup of the last save: not a source
	print("[%s] %d kinds (%d meshes with their variants), %d triangles -> %s" % (tag, len(order), len(objects), sum(tris.values()), glb))
	if preview:
		render_previews(scene, objects, boxes, preview, hung)


def render_previews(scene, objects: dict, boxes: dict, prefix: str, hung: tuple = ()) -> None:
	"""Workbench stills (textured, studio light): everything in a row against a wall, then each kind alone,
	filling its picture. A hung kind is lifted under a ceiling and seen from below."""
	x = 0.0
	spots = {}
	ceiling = max(2.6, max(b[4] for b in boxes.values()) + 0.2)  # over the tallest piece
	for name, objs in objects.items():
		kind = re.sub(r"_v\d+$", "", name)
		b = boxes[kind]
		w = b[3] - b[0]
		up = ceiling if kind in hung else 0.0
		for obj in objs:
			obj.location = Vector((x - b[0], -b[5] - (0.5 if kind in hung else 0.0), up))  # its back to the wall
		spots[name] = (x + w / 2.0, (b[1] + b[4]) / 2.0 + up, max(w, b[4] - b[1], b[5] - b[2]), b[5] + (0.5 if kind in hung else 0.0), kind in hung)
		x += w + 0.3
	back_mesh = bpy.data.meshes.new("PreviewWall")
	back_mesh.from_pydata([(-1, 0.0, 0), (x + 1, 0.0, 0), (x + 1, 0.0, ceiling), (-1, 0.0, ceiling), (-1, -30, 0), (x + 1, -30, 0), (-1, -5, ceiling), (x + 1, -5, ceiling)], [],
		[(0, 1, 2, 3), (4, 5, 1, 0), (6, 7, 2, 3)])
	back_mat = bpy.data.materials.new("PreviewWall")
	back_mat.diffuse_color = (0.33, 0.36, 0.52, 1.0)
	back_mesh.materials.append(back_mat)
	scene.collection.objects.link(bpy.data.objects.new("PreviewWall", back_mesh))
	cam = bpy.data.cameras.new("PreviewCam")
	cam_obj = bpy.data.objects.new("PreviewCam", cam)
	scene.collection.objects.link(cam_obj)
	scene.camera = cam_obj
	scene.render.engine = "BLENDER_WORKBENCH"
	shading = scene.display.shading
	shading.light = "STUDIO"
	shading.color_type = "TEXTURE"
	shading.show_shadows = True
	shading.show_cavity = True
	scene.render.film_transparent = False

	def shoot(path: str, target: Vector, dist: float, res: tuple, yaw: float = 24.0, pitch: float = 8.0) -> None:
		a = math.radians(yaw)
		pt = math.radians(pitch)
		cam_obj.location = target + Vector((math.sin(a) * math.cos(pt), -math.cos(a) * math.cos(pt), math.sin(pt))) * dist
		look = (target - cam_obj.location).normalized()
		cam_obj.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
		cam.lens = 50
		cam.clip_start = 0.02
		scene.render.resolution_x, scene.render.resolution_y = res
		scene.render.filepath = path
		bpy.ops.render.render(write_still=True)

	half = x / 2.0
	shoot(prefix + "_all.png", Vector((half, 0.0, 1.2)), half * 1.9 + 1.0, (1920, 700), 4.0, 6.0)
	for name, (sx, sy, reach, depth, is_hung) in spots.items():
		for other, objs in objects.items():  # each kind alone in its own picture
			for obj in objs:
				obj.hide_render = other != name
		if is_hung:
			shoot("%s_%s.png" % (prefix, name), Vector((sx, -depth, sy)), reach * 1.3 + 0.2, (800, 800), 22.0, -26.0)
		else:
			shoot("%s_%s.png" % (prefix, name), Vector((sx, -depth * 0.5, sy)), reach * (1.75 if reach <= 2.4 else 1.3) + 0.35, (800, 800), 28.0, 16.0)
