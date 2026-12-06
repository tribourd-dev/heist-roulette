"""High Street's railings (#727) and plain stair flights (#751) at the art bar,
built in Blender 5.x, headless:

    D:/blender/blender.exe -b --python tools/blender/build_hs_railings.py [-- --preview=PREFIX]

Pieces, not whole props: HSRailings (scripts/levels/high_street/hs_railings.gd)
lays them along every railing run and every plain flight, so one small file
dresses the atrium, the light-well, every stair opening and nine flights.
All of them sit on the props' painted swatch atlas (hs_props_kit.py,
hs_props_paint.png: NOT repainted here), so a storey's railings and stairs are
one material. Game space: +y up; a railing runs along x, centred on z = 0, its
foot on the floor; a flight climbs toward -z from the origin (the low end's
centre, on the floor), 8 m of run and 3.7 m of rise as every plain flight on
High Street, 1 m wide (the game scales x to the flight's width).

The railing matches the grand stair's balustrade (hs_grand_stair.glb): a brass
handrail, cast-iron balusters with a brass knop, newel posts with a brass cap
and ball, on a green marble kerb.
  kit__rail_span__paint      1 m of kerb, bottom rail and handrail (scaled along x to a bay; no end caps)
  kit__rail_baluster__paint  one baluster
  kit__rail_post__paint      a newel post
The flights, in two finishes:
  kit__stair_grand__paint     cream marble treads with a brass nosing strip, a plaster soffit (public and vault stairs)
  kit__stair_service__paint   steel treads with a rubber nosing, green iron risers (staff and café back stairs)
  kit__stair_runner__paint    a jade runner with cream borders and brass rods (the grand finish; scaled to the flight)
  kit__stringer_grand__paint  a green marble stringer with a brass cap (one side)
  kit__stringer_service__paint  a green iron plate with a steel flange and rivets (one side)

Writes:
  assets/models/high_street/hs_railings.glb  (geometry, normals, UVs; the game gives the material)
  art/high_street/hs_railings.blend          (source)
With --preview=PREFIX it renders PREFIX_rail.png, PREFIX_stair_grand.png and PREFIX_stair_service.png.
Triangles are printed on exit and recorded in docs/ASSET_MANIFEST.md.
"""
import math
import os
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
from hs_props_kit import B, Kit  # noqa: E402

GLB = ROOT / "assets/models/high_street/hs_railings.glb"
BLEND = ROOT / "art/high_street/hs_railings.blend"
ATLAS = ROOT / "assets/textures/high_street/hs_props_paint.png"

# The railing: Level.EDGE_H tall to the handrail's top, Level._add_railing's 0.12 m across.
RAIL_H = 1.25
RAIL_T = 0.12
# Every plain flight (HSLinks.STAIRS): 8 m of run, one storey (3.7 m) of rise.
RUN = 8.0
RISE = 3.7
STEPS = 20
GOING = RUN / STEPS
RISER = RISE / STEPS
TAN = RISE / RUN
# The stringer's top over the flight's line (the ramp's top) and the soffit under it, measured straight up.
STRINGER_UP = 0.18
STRINGER_DOWN = 0.33


def strip(k: Kit, pts: list, x0: float, x1: float, sw: str, grad=(0.15, 1.0), soft: bool = False, y_range=None, ref=None) -> list:
	"""Quads across x0..x1 between consecutive (z, y) points. Without `ref` the points climb the stair and the
	faces look up and forward; with `ref` (a (z, y) point inside a convex outline) they look away from it."""
	faces = []
	for (za, ya), (zb, yb) in zip(pts[:-1], pts[1:]):
		if abs(za - zb) < 1e-7 and abs(ya - yb) < 1e-7:
			continue
		quad = [k.bm.verts.new(B(p)) for p in ((x0, ya, za), (x1, ya, za), (x1, yb, zb), (x0, yb, zb))]
		f = k.bm.faces.new(quad)
		f.normal_update()
		dz, dy = zb - za, yb - ya
		if ref is None:
			want = B((0.0, -dz, dy))
		else:
			mid = ((za + zb) / 2.0 - ref[0], (ya + yb) / 2.0 - ref[1])
			want = B((0.0, mid[1], mid[0]))
			side = B((0.0, -dz, dy))
			want = side if side.dot(want) > 0 else -side
		if f.normal.dot(want) < 0:
			f.normal_flip()
		faces.append(f)
	k.paint(faces, sw, grad, soft, y_range)
	return faces


def cap(k: Kit, pts: list, x: float, sign: int, sw: str, grad=(0.15, 1.0), y_range=None) -> None:
	"""A flat outline of (z, y) points at x, looking along sign * x."""
	f = k.bm.faces.new([k.bm.verts.new(B((x, y, z))) for z, y in pts])
	f.normal_update()
	if f.normal.dot(B((float(sign), 0.0, 0.0))) < 0:
		f.normal_flip()
	k.paint([f], sw, grad, False, y_range)


def centre_of(pts: list) -> tuple:
	return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))


def loop(k: Kit, pts: list, x0: float, x1: float, sw: str, grad=(0.15, 1.0), soft: bool = False, y_range=None, ends: bool = False) -> None:
	"""A convex outline of (z, y) points drawn out along x; `ends` closes both ends."""
	strip(k, pts + [pts[0]], x0, x1, sw, grad, soft, y_range, ref=centre_of(pts))
	if ends:
		cap(k, pts, x0, -1, sw, grad, y_range)
		cap(k, pts, x1, 1, sw, grad, y_range)


# --- The railing ---------------------------------------------------------------------------------------

def rail_span() -> Kit:
	"""1 m of the run between two posts: the marble kerb with a brass fillet, the iron bottom rail, the brass
	handrail on its iron core. Open ended (the posts close it); the game scales it along x to its bay."""
	k = Kit("rail_span")
	h = RAIL_T / 2.0
	loop(k, [(h, 0.0), (h, 0.07), (h - 0.016, 0.09), (-h + 0.016, 0.09), (-h, 0.07), (-h, 0.0)], -0.5, 0.5, "marble_green", grad=(0.2, 0.95),
		y_range=(0.0, 0.09))
	loop(k, [(0.034, 0.09), (0.034, 0.102), (-0.034, 0.102), (-0.034, 0.09)], -0.5, 0.5, "brass", grad=(0.55, 0.85))
	loop(k, [(0.028, 0.15), (0.028, 0.19), (-0.028, 0.19), (-0.028, 0.15)], -0.5, 0.5, "iron_green", grad=(0.35, 0.9))
	loop(k, [(0.026, RAIL_H - 0.095), (0.026, RAIL_H - 0.06), (-0.026, RAIL_H - 0.06), (-0.026, RAIL_H - 0.095)], -0.5, 0.5, "iron_green",
		grad=(0.3, 0.8))
	t = RAIL_H
	loop(k, [(0.03, t - 0.066), (0.052, t - 0.05), (0.052, t - 0.018), (0.034, t), (-0.034, t), (-0.052, t - 0.018), (-0.052, t - 0.05),
		(-0.03, t - 0.066)], -0.5, 0.5, "brass", grad=(0.3, 0.95), soft=True)
	return k


def rail_baluster() -> Kit:
	"""A cast-iron baluster between the bottom rail and the handrail: a turned foot, a brass knop at the waist."""
	k = Kit("rail_baluster")
	top = RAIL_H - 0.095
	k.lathe([(0.034, 0.19), (0.038, 0.215), (0.022, 0.30), (0.018, 0.585)], "iron_green", 6, grad=(0.2, 0.9), cap_bottom=False, cap_top=False)
	k.lathe([(0.018, 0.585), (0.038, 0.62), (0.043, 0.65), (0.038, 0.68), (0.018, 0.715)], "brass", 6, grad=(0.3, 0.95), cap_bottom=False,
		cap_top=False)
	k.lathe([(0.018, 0.715), (0.018, top - 0.07), (0.03, top)], "iron_green", 6, grad=(0.3, 1.0), cap_bottom=False, cap_top=False)
	return k


def rail_post() -> Kit:
	"""A newel post: a green marble plinth, a square cast-iron shaft with a brass band, a brass cap and ball."""
	k = Kit("rail_post")
	k.rbox((0, 0.07, 0), (0.17, 0.14, 0.17), 0.018, "marble_green", 1, False, grad=(0.15, 0.9))
	k.rbox((0, 0.155, 0), (0.15, 0.03, 0.15), 0.008, "brass", 1, False, grad=(0.5, 0.9))
	k.rbox((0, 0.66, 0), (0.115, 1.0, 0.115), 0.014, "iron_green", 1, False, grad=(0.15, 1.0))
	k.rbox((0, 0.98, 0), (0.135, 0.035, 0.135), 0.008, "brass", 1, False, grad=(0.45, 0.9))
	k.rbox((0, 1.185, 0), (0.165, 0.05, 0.165), 0.016, "brass", 1, False, grad=(0.35, 0.95))
	k.lathe([(0.03, 1.21), (0.022, 1.228), (0.04, 1.25), (0.05, 1.28), (0.04, 1.31), (0.018, 1.326), (0.0, 1.33)], "brass", 8, grad=(0.3, 1.0),
		cap_bottom=False)
	return k


# --- The flights ---------------------------------------------------------------------------------------

def tread_top(i: int) -> float:
	"""Step i's top: the steps straddle the flight's line (the ramp the player walks), the last one flush with the floor above."""
	return RISE if i == STEPS - 1 else (i + 0.5) * RISER


def _steps(k: Kit, tread: str, riser: str, nosing: str, strip_w: float, riser_grad: tuple, tread_grad: tuple, line: str = "") -> None:
	for i in range(STEPS):
		top = tread_top(i)
		lo = 0.0 if i == 0 else tread_top(i - 1)
		z0 = -i * GOING
		yr = (top - RISER, top)
		strip(k, [(z0, lo), (z0, top - 0.045)], -0.5, 0.5, riser, grad=riser_grad, y_range=yr)
		strip(k, [(z0, top - 0.045), (z0 + 0.03, top - 0.045), (z0 + 0.03, top - 0.012), (z0 + 0.018, top), (z0 - strip_w, top)], -0.5, 0.5, nosing,
			grad=(0.35, 0.95), soft=False, y_range=(top - 0.045, top))
		back = z0 - strip_w
		if line:  # a painted line behind the nosing
			strip(k, [(back, top), (back - 0.03, top)], -0.5, 0.5, line, grad=(0.6, 0.95), y_range=yr)
			back -= 0.03
		strip(k, [(back, top), (z0 - GOING, top)], -0.5, 0.5, tread, grad=tread_grad, y_range=yr)


def _soffit(k: Kit, sw: str, grad=(0.9, 1.0)) -> None:
	"""The flight's underside, where the ramp's box showed: from the floor up to the slab above."""
	foot = -STRINGER_DOWN / TAN
	strip(k, [(-RUN, RISE - STRINGER_DOWN), (foot, 0.0)], -0.5, 0.5, sw, grad=grad, ref=(-RUN / 2.0, RISE))


def stair_grand() -> Kit:
	"""Cream marble treads, their rounded nosings carrying a brass strip, cream risers in the treads' shade."""
	k = Kit("stair_grand")
	_steps(k, "marble_cream", "marble_cream", "brass", 0.035, (0.12, 0.62), (0.7, 1.0))
	_soffit(k, "enamel_cream")
	return k


def stair_service() -> Kit:
	"""A back stair: steel treads with a black rubber nosing and an amber safety line, green iron risers."""
	k = Kit("stair_service")
	_steps(k, "steel", "iron_green", "rubber", 0.05, (0.3, 0.95), (0.5, 0.85), "amber")
	_soffit(k, "steel")
	return k


def stair_runner() -> Kit:
	"""A jade runner down the middle, cream borders, a brass rod at the back of every tread. 1 m wide; the game
	scales it to the flight."""
	k = Kit("stair_runner")
	lift = 0.008
	for i in range(STEPS):
		top = tread_top(i)
		lo = 0.0 if i == 0 else tread_top(i - 1) + lift
		z0 = -i * GOING
		yr = (top - RISER, top + lift)
		pts = [(z0 + lift, lo), (z0 + lift, top - 0.049), (z0 + 0.03 + lift, top - 0.049), (z0 + 0.03 + lift, top - 0.008), (z0 + 0.02, top + lift),
			(z0 - GOING + lift, top + lift)]
		for x0, x1, sw, grad in ((-0.5, -0.43, "velvet_jade", (0.15, 0.6)), (-0.43, -0.37, "cloth_cream", (0.4, 1.0)), (-0.37, 0.37, "velvet_jade", (0.2, 0.78)),
				(0.37, 0.43, "cloth_cream", (0.4, 1.0)), (0.43, 0.5, "velvet_jade", (0.15, 0.6))):
			strip(k, pts, x0, x1, sw, grad=grad, y_range=yr)
		if i < STEPS - 1:
			k.tube([(-0.56, top + 0.02, z0 - GOING + 0.022), (0.56, top + 0.02, z0 - GOING + 0.022)], 0.011, "brass", 5, grad=(0.45, 0.95), caps=True)
	return k


def _stringer_outline() -> list:
	"""The stringer's side, (z, y): from the floor under the first step, along the soffit to the slab above, up to
	the floor there, and back down a little above the nosings."""
	return [(STRINGER_UP / TAN, 0.0), (-RUN + STRINGER_UP / TAN, RISE), (-RUN, RISE), (-RUN, RISE - STRINGER_DOWN), (-STRINGER_DOWN / TAN, 0.0)]


def _flange(k: Kit, half: float, thick: float, sw: str, grad: tuple) -> None:
	"""A strip along the stringer's top edge, `half` either side of its middle."""
	a = (STRINGER_UP / TAN, 0.0)
	b = (-RUN + STRINGER_UP / TAN, RISE)
	loop(k, [a, b, (b[0], b[1] + thick), (a[0] - thick / TAN, thick)], -half, half, sw, grad=grad, soft=False, ends=True)


def stringer_grand() -> Kit:
	"""A green marble stringer under a brass cap (as the grand stair's), 0.09 m thick."""
	k = Kit("stringer_grand")
	loop(k, _stringer_outline(), -0.045, 0.045, "marble_green", grad=(0.12, 1.0), ends=True)
	_flange(k, 0.05, 0.024, "brass", (0.4, 0.95))
	return k


def stringer_service() -> Kit:
	"""A green iron plate with a steel flange and a line of rivets, 0.05 m thick."""
	k = Kit("stringer_service")
	loop(k, _stringer_outline(), -0.025, 0.025, "iron_green", grad=(0.45, 1.0), ends=True)
	_flange(k, 0.04, 0.02, "steel", (0.4, 0.9))
	for i in range(1, STEPS, 2):
		z = -i * GOING
		y = i * RISER + 0.143  # between the nosings and the flange, so both faces show them
		for sx in (-1, 1):
			xf = Matrix.Rotation(math.radians(-90.0 * sx), 4, Vector((0, 1, 0)))  # the dome's axis out along sx * x
			k.lathe([(0.017, 0.0), (0.013, 0.008), (0.0, 0.012)], "steel", 6, c=(sx * 0.025, y, z), xf=xf, grad=(0.5, 0.9), cap_bottom=False)
	return k


BUILDERS = {"rail_span": rail_span, "rail_baluster": rail_baluster, "rail_post": rail_post, "stair_grand": stair_grand,
	"stair_service": stair_service, "stair_runner": stair_runner, "stringer_grand": stringer_grand, "stringer_service": stringer_service}


def paint_material():
	mat = bpy.data.materials.new("hs_props_paint")
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Roughness"].default_value = 0.55
	if ATLAS.exists() and ATLAS.stat().st_size > 2048:  # not an LFS pointer
		tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
		tex.image = bpy.data.images.load(str(ATLAS))
		mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	return mat


def main() -> None:
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	preview = next((a.split("=", 1)[1] for a in argv if a.startswith("--preview=")), "")
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	paint = paint_material()
	meshes = {}
	total = 0
	for kind, build in BUILDERS.items():
		k = build()
		lo, hi = k.bounds()
		name = "kit__%s__paint" % kind
		mesh = k.to_mesh(bpy, name, paint)
		scene.collection.objects.link(bpy.data.objects.new(name, mesh))
		meshes[kind] = mesh
		total += len(mesh.polygons)
		print("[hs-railings] %-17s %5d triangles  x %.3f..%.3f  y %.3f..%.3f  z %.3f..%.3f" % (kind, len(mesh.polygons), lo[0], hi[0], lo[1], hi[1],
			lo[2], hi[2]))
	GLB.parent.mkdir(parents=True, exist_ok=True)
	BLEND.parent.mkdir(parents=True, exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=str(GLB), export_format="GLB", use_selection=False, export_apply=True, export_yup=True,
		export_materials="EXPORT", export_image_format="NONE", export_normals=True, export_texcoords=True)
	for image in bpy.data.images:
		if image.filepath_raw:
			image.filepath = bpy.path.relpath(image.filepath_raw, start=str(BLEND.parent))
	bpy.ops.wm.save_as_mainfile(filepath=str(BLEND), relative_remap=False)
	if os.path.exists(str(BLEND) + "1"):
		os.remove(str(BLEND) + "1")  # Blender's backup of the last save: not a source
	print("[hs-railings] %d pieces, %d triangles -> %s" % (len(meshes), total, GLB))
	if preview:
		render_previews(scene, meshes, preview)


def _put(scene, mesh, at, scale_x: float = 1.0, turn: float = 0.0, tag: str = "Preview"):
	"""An instance of a piece for the preview, at a game-space point."""
	obj = bpy.data.objects.new(tag, mesh)
	obj.matrix_world = Matrix.Translation(B(at)) @ Matrix.Rotation(math.radians(turn), 4, Vector((0, 0, 1))) @ Matrix.Diagonal((scale_x, 1.0, 1.0, 1.0))
	scene.collection.objects.link(obj)
	return obj


def render_previews(scene, meshes: dict, prefix: str) -> None:
	"""Workbench stills (textured, studio light): 4 m of railing as the game lays it, and a 2 m flight in each finish."""
	for obj in list(scene.objects):
		obj.location = Vector((0.0, 200.0, 0.0))  # the pieces themselves: out of shot
	made = []
	# the railing: two 2 m bays, three posts, balusters at 0.22 m
	for x in (-2.0, 0.0, 2.0):
		made.append(_put(scene, meshes["rail_post"], (x, 0, 0)))
	for x in (-1.0, 1.0):
		made.append(_put(scene, meshes["rail_span"], (x, 0, 0), 2.0))
		for i in range(1, 9):
			made.append(_put(scene, meshes["rail_baluster"], (x - 1.0 + i * 2.0 / 9.0, 0, 0)))
	floor_mesh = bpy.data.meshes.new("PreviewFloor")
	floor_mesh.from_pydata([(-30, -30, 0), (30, -30, 0), (30, 30, 0), (-30, 30, 0)], [], [(0, 1, 2, 3)])
	floor_mat = bpy.data.materials.new("PreviewFloor")
	floor_mat.diffuse_color = (0.29, 0.26, 0.22, 1.0)
	floor_mesh.materials.append(floor_mat)
	floor = bpy.data.objects.new("PreviewFloor", floor_mesh)
	scene.collection.objects.link(floor)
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
	scene.world = scene.world or bpy.data.worlds.new("PreviewWorld")
	scene.world.color = (0.18, 0.42, 0.34)

	def shoot(path: str, target, dist: float, res: tuple, yaw: float, pitch: float) -> None:
		t = B(target)
		a = math.radians(yaw)
		p = math.radians(pitch)
		cam_obj.location = t + Vector((math.sin(a) * math.cos(p), -math.cos(a) * math.cos(p), math.sin(p))) * dist
		cam_obj.rotation_euler = (t - cam_obj.location).normalized().to_track_quat("-Z", "Y").to_euler()
		cam.lens = 50
		scene.render.resolution_x, scene.render.resolution_y = res
		scene.render.filepath = path
		bpy.ops.render.render(write_still=True)

	shoot(prefix + "_rail.png", (0.0, 0.65, 0.0), 5.2, (1500, 700), 22.0, 12.0)
	shoot(prefix + "_rail_close.png", (1.7, 0.75, 0.0), 2.0, (1000, 900), 30.0, 14.0)
	for obj in made:
		bpy.data.objects.remove(obj, do_unlink=True)
	w = 2.0
	for finish, half in (("grand", 0.045), ("service", 0.03)):
		made = [_put(scene, meshes["stair_" + finish], (0, 0, 0), w)]
		for sx in (-1, 1):
			made.append(_put(scene, meshes["stringer_" + finish], (sx * (w / 2.0 + half), 0, 0)))
		if finish == "grand":
			made.append(_put(scene, meshes["stair_runner"], (0, 0, 0), w * 0.62))
		shoot("%s_stair_%s.png" % (prefix, finish), (0.0, 1.6, -3.6), 11.5, (1200, 900), 38.0, 16.0)
		shoot("%s_stair_%s_close.png" % (prefix, finish), (0.4, 0.5, -0.9), 3.2, (1200, 900), 35.0, 22.0)
		shoot("%s_stair_%s_under.png" % (prefix, finish), (0.0, 1.9, -5.0), 7.0, (1000, 800), 160.0, -8.0)
		for obj in made:
			bpy.data.objects.remove(obj, do_unlink=True)


main()
