"""High Street street-front kit (#620): the four visual assets of the bank's street front, built headless.

## What it builds (one asset per run; the Godot level places them)
- hs_fascia_bay: one 4 m bay of the bank's brass fascia on green-marble pilasters (stacked along the hall's front).
- hs_cafe_awning: the café's red-and-cream canvas awning over its front door, with a scalloped valance.
- hs_loading_canopy: the yard's corrugated loading canopy over the staff stair's door, cantilevered from the wall.
- hs_street_lamp: a fluted iron lamp standard, 4.6 m to the lantern cap, with a warm glass lantern.

## Coordinates
Every point is given in **Godot** space (x right, y up, z towards the street, origin on the ground at the wall line)
and converted here to Blender (x, -z, y). The glTF exporter (Y-up) then writes Godot's coordinates back, so the
GLB drops into the level with no transform. Size in metres.

## Run (background, the user's own preferences; never --factory-startup with a preferences save)
  D:/blender/blender.exe -b --python tools/blender/build_hs_street.py -- hs_cafe_awning
  add `--preview --preview-dir=DIR` to render a Workbench PNG of the kit into DIR (not the repo)

Writes `assets/models/high_street/<asset>.glb` and `art/high_street/<asset>.blend`. Uses bpy.data only (no
bpy.ops selection, no mode changes, no scene switching): the scene's default objects are removed first so the
export holds the kit alone.
"""

import math
import os
import sys

import bpy

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

# --- Materials: (Godot-space colour, roughness, metallic, emission colour, emission strength) ---------------------
MATERIALS = {
	"brass": ((0.74, 0.58, 0.24, 1.0), 0.35, 0.85, None, 0.0),
	"marble": ((0.30, 0.44, 0.37, 1.0), 0.28, 0.0, None, 0.0),
	"red": ((0.62, 0.12, 0.14, 1.0), 0.8, 0.0, None, 0.0),
	"cream": ((0.92, 0.89, 0.80, 1.0), 0.8, 0.0, None, 0.0),
	"iron": ((0.12, 0.13, 0.13, 1.0), 0.55, 0.3, None, 0.0),
	"steel": ((0.42, 0.45, 0.48, 1.0), 0.45, 0.6, None, 0.0),
	"glass": ((1.0, 0.85, 0.55, 1.0), 0.2, 0.0, (1.0, 0.82, 0.5, 1.0), 3.0),
}


def godot_to_blender(p):
	"""Godot (x, y, z) -> Blender (x, -z, y)."""
	return (p[0], -p[2], p[1])


class Kit:
	"""Accumulates polygons per material, then writes one mesh object per material."""

	def __init__(self):
		self.parts = {}  # material name -> (verts, faces)

	def _bucket(self, mat):
		return self.parts.setdefault(mat, ([], []))

	def poly(self, mat, pts, hint=None):
		"""A planar polygon of Godot-space points. `hint` is a Godot-space direction the face should point to
		(outward); the winding is flipped to match."""
		verts, faces = self._bucket(mat)
		base = len(verts)
		bpts = [godot_to_blender(p) for p in pts]
		verts.extend(bpts)
		if hint is not None:
			n = _normal(bpts)
			h = godot_to_blender(hint)
			if n[0] * h[0] + n[1] * h[1] + n[2] * h[2] < 0.0:
				faces.append(tuple(base + i for i in reversed(range(len(bpts)))))
				return
		faces.append(tuple(base + i for i in range(len(bpts))))

	def box(self, mat, a, b):
		"""An axis-aligned box from corner a to corner b (Godot space)."""
		x0, y0, z0 = min(a[0], b[0]), min(a[1], b[1]), min(a[2], b[2])
		x1, y1, z1 = max(a[0], b[0]), max(a[1], b[1]), max(a[2], b[2])
		c = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
		quads = [
			((0, 3, 2, 1), (0, 0, -1)), ((4, 5, 6, 7), (0, 0, 1)),
			((0, 1, 5, 4), (0, -1, 0)), ((3, 7, 6, 2), (0, 1, 0)),
			((0, 4, 7, 3), (-1, 0, 0)), ((1, 2, 6, 5), (1, 0, 0)),
		]
		for idx, hint in quads:
			self.poly(mat, [c[i] for i in idx], hint)

	def cylinder(self, mat, centre, r0, r1, y0, y1, n=12):
		"""A (possibly tapered) vertical cylinder, Godot space; r0 at y0, r1 at y1. Caps included."""
		cx, cz = centre
		ring0 = [(cx + r0 * math.cos(2 * math.pi * i / n), y0, cz + r0 * math.sin(2 * math.pi * i / n)) for i in range(n)]
		ring1 = [(cx + r1 * math.cos(2 * math.pi * i / n), y1, cz + r1 * math.sin(2 * math.pi * i / n)) for i in range(n)]
		for i in range(n):
			j = (i + 1) % n
			mid = ((math.cos(2 * math.pi * (i + 0.5) / n)), 0.0, (math.sin(2 * math.pi * (i + 0.5) / n)))
			self.poly(mat, [ring0[i], ring0[j], ring1[j], ring1[i]], hint=mid)
		self.poly(mat, ring0, hint=(0, -1, 0))
		self.poly(mat, ring1, hint=(0, 1, 0))

	def build(self, name):
		"""One object per material, linked to the scene. Returns the object names."""
		scene = bpy.context.scene
		names = []
		for mat_name, (verts, faces) in self.parts.items():
			mesh = bpy.data.meshes.new("%s_%s" % (name, mat_name))
			mesh.from_pydata(verts, [], faces)
			mesh.validate()
			mesh.update()
			mat = material(mat_name)
			mesh.materials.append(mat)
			obj = bpy.data.objects.new("%s_%s" % (name, mat_name), mesh)
			scene.collection.objects.link(obj)
			names.append(obj.name)
		return names


def _normal(pts):
	"""Newell normal of a polygon (Blender space)."""
	nx = ny = nz = 0.0
	for i in range(len(pts)):
		x1, y1, z1 = pts[i]
		x2, y2, z2 = pts[(i + 1) % len(pts)]
		nx += (y1 - y2) * (z1 + z2)
		ny += (z1 - z2) * (x1 + x2)
		nz += (x1 - x2) * (y1 + y2)
	return (nx, ny, nz)


_mat_cache = {}


def material(key):
	if key in _mat_cache:
		return _mat_cache[key]
	color, rough, metal, emit, strength = MATERIALS[key]
	mat = bpy.data.materials.new("HS_" + key)
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = color
	mat.diffuse_color = color  # the viewport and the Workbench preview read this one
	bsdf.inputs["Roughness"].default_value = rough
	bsdf.inputs["Metallic"].default_value = metal
	if emit is not None:
		bsdf.inputs["Emission Color"].default_value = emit
		bsdf.inputs["Emission Strength"].default_value = strength
	_mat_cache[key] = mat
	return mat


# --- The four assets (Godot space) ------------------------------------------------------------

BAY_W = 4.0  # the fascia's bay, along x (the level places them end to end)
LAMP_H = 4.6  # the lantern cap's top; the Grand Bank's standard, as HSStreet places it


def fascia_bay(kit):
	# Brass board proud of the wall (z 0..0.35) between two marble pilasters, a plain cornice above.
	kit.box("brass", (-2.0, 0.1, 0.0), (2.0, 0.7, 0.3))
	kit.box("marble", (-2.0, 0.0, 0.0), (-1.8, 0.8, 0.4))
	kit.box("marble", (1.8, 0.0, 0.0), (2.0, 0.8, 0.4))
	kit.box("brass", (-2.04, 0.7, 0.0), (2.04, 0.8, 0.42))  # cornice
	kit.box("brass", (-2.04, 0.0, 0.0), (2.04, 0.1, 0.36))  # plinth moulding
	# Two fluting grooves on the board: thin inset strips, so the bay reads as carved rather than flat.
	for x in (-0.9, 0.9):
		kit.box("marble", (x - 0.02, 0.18, 0.3), (x + 0.02, 0.62, 0.34))


AWNING_X = 2.1  # half the awning's width: 4.2 m, the café door's 2 m and a metre each side
AWNING_OUT = 1.3  # how far it projects towards the street
STRIPE = 0.42


def cafe_awning(kit):
	# The sloping canopy, striped red and cream across x, from the wall (y 3.0) to the front edge (y 2.5).
	n = int(round(2 * AWNING_X / STRIPE))
	w = 2 * AWNING_X / n
	for i in range(n):
		x0 = -AWNING_X + i * w
		x1 = x0 + w
		mat = "red" if i % 2 == 0 else "cream"
		kit.poly(mat, [(x0, 3.0, 0.0), (x1, 3.0, 0.0), (x1, 2.5, AWNING_OUT), (x0, 2.5, AWNING_OUT)], hint=(0, 1, 0.6))
		# Scalloped valance hanging from the front edge: a band, with a point under each stripe.
		kit.poly(mat, [(x0, 2.5, AWNING_OUT), (x1, 2.5, AWNING_OUT), (x1, 2.22, AWNING_OUT), (x0, 2.22, AWNING_OUT)], hint=(0, 0, 1))
		kit.poly(mat, [(x0, 2.22, AWNING_OUT), (x1, 2.22, AWNING_OUT), ((x0 + x1) / 2.0, 2.05, AWNING_OUT)], hint=(0, 0, 1))
	# The brass rail along the wall that the canopy hangs from.
	kit.box("brass", (-AWNING_X - 0.02, 2.95, 0.0), (AWNING_X + 0.02, 3.04, 0.05))


CANOPY_W = 3.2  # across z: a bay's width beside the door
CANOPY_OUT = 2.3  # out from the yard wall, along x (the level's yard is east of the wall)


def loading_canopy(kit):
	# A corrugated roof plate sloping out from the wall (y 3.0 -> 2.7), with ribs across its fall.
	hw = CANOPY_W / 2.0
	kit.poly("steel", [(0.0, 3.0, -hw), (0.0, 3.0, hw), (CANOPY_OUT, 2.7, hw), (CANOPY_OUT, 2.7, -hw)], hint=(0.4, 1, 0))
	for i in range(9):
		z = -hw + 0.08 + i * (CANOPY_W - 0.16) / 8.0
		kit.box("steel", (0.0, 3.0, z - 0.035), (CANOPY_OUT, 3.08, z + 0.035))
	# Two wall brackets, flush to the wall, from the canopy's underside down to a shelf.
	for z in (-hw + 0.1, hw - 0.1):
		kit.box("iron", (0.0, 2.35, z - 0.06), (0.1, 3.0, z + 0.06))
		kit.box("iron", (0.0, 2.35, z - 0.06), (0.9, 2.42, z + 0.06))


def street_lamp(kit):
	# Fluted iron column on a plinth, a collar, a lantern with a warm glass globe and a cap.
	kit.cylinder("iron", (0.0, 0.0), 0.22, 0.2, 0.0, 0.5, n=10)  # plinth
	kit.cylinder("iron", (0.0, 0.0), 0.12, 0.07, 0.5, 4.1, n=10)  # column
	kit.cylinder("iron", (0.0, 0.0), 0.11, 0.14, 4.1, 4.22, n=10)  # collar
	kit.cylinder("glass", (0.0, 0.0), 0.2, 0.2, 3.92, 4.34, n=10)  # the glass
	kit.cylinder("iron", (0.0, 0.0), 0.17, 0.17, 3.9, 3.92, n=10)  # lower rim
	kit.cylinder("iron", (0.0, 0.0), 0.17, 0.17, 4.34, 4.36, n=10)  # upper rim
	kit.cylinder("iron", (0.0, 0.0), 0.3, 0.05, 4.36, LAMP_H, n=10)  # cap


# The pole's top (m): above the hall's roof parapet (7.4 m), seen from the kerb.
FLAG_TOP = 9.0


def flagpole(kit):
	# A steel pole on the pavement, a brass collar and finial, a bracket near the top and a green flag.
	kit.cylinder("steel", (0.0, 0.0), 0.12, 0.07, 0.0, FLAG_TOP - 0.2, n=10)
	kit.cylinder("brass", (0.0, 0.0), 0.09, 0.09, FLAG_TOP - 0.2, FLAG_TOP, n=10)  # the collar
	kit.cylinder("brass", (0.0, 0.0), 0.04, 0.0, FLAG_TOP, FLAG_TOP + 0.25, n=8)  # the finial
	kit.box("brass", (0.0, 7.95, -0.03), (0.45, 8.05, 0.03))  # the bracket's bar
	# The flag: a cloth panel hanging from the bracket (both faces), a brass band along its top edge.
	kit.poly("marble", [(0.05, 8.85, 0.0), (1.45, 8.85, 0.0), (1.45, 7.95, 0.0), (0.05, 7.95, 0.0)], hint=(0, 0, 1))
	kit.poly("marble", [(0.05, 8.85, 0.0), (1.45, 8.85, 0.0), (1.45, 7.95, 0.0), (0.05, 7.95, 0.0)], hint=(0, 0, -1))
	kit.box("brass", (0.05, 8.82, -0.01), (1.45, 8.9, 0.01))


ASSETS = {
	"hs_fascia_bay": fascia_bay,
	"hs_cafe_awning": cafe_awning,
	"hs_loading_canopy": loading_canopy,
	"hs_street_lamp": street_lamp,
	"hs_flagpole": flagpole,
}


def clear_scene(scene):
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)


def render_preview(out_png):
	"""A headless Workbench still of the kit's objects from the front (towards the street, +z)."""
	scene = bpy.context.scene
	scene.render.engine = "BLENDER_WORKBENCH"
	scene.render.resolution_x = 640
	scene.render.resolution_y = 640
	scene.render.image_settings.file_format = "PNG"
	scene.render.filepath = out_png
	scene.display.shading.light = "STUDIO"
	scene.display.shading.color_type = "MATERIAL"
	cam_data = bpy.data.cameras.new("PreviewCam")
	cam = bpy.data.objects.new("PreviewCam", cam_data)
	scene.collection.objects.link(cam)
	# Godot (x, y, z) -> Blender: the camera sits on the street side (+z), a little above and to the side.
	cam.location = godot_to_blender((2.5, 2.6, 9.0))
	target = godot_to_blender((0.0, 1.8, 0.0))
	direction = (target[0] - cam.location[0], target[1] - cam.location[1], target[2] - cam.location[2])
	cam.rotation_mode = "QUATERNION"
	cam.rotation_quaternion = _look_quat(direction)
	cam_data.lens = 35
	scene.camera = cam
	world = bpy.data.worlds.new("PreviewWorld")
	world.color = (0.5, 0.5, 0.52)
	scene.world = world
	bpy.ops.render.render(write_still=True)


def _look_quat(d):
	"""Quaternion (w, x, y, z) that points a camera's -Z along d, with +Y up."""
	import mathutils

	return mathutils.Vector(d).normalized().to_track_quat("-Z", "Y")


def main(argv):
	args = argv[argv.index("--") + 1:] if "--" in argv else []
	if not args or args[0] not in ASSETS:
		raise SystemExit("usage: build_hs_street.py -- {%s} [--preview] [--preview-dir=DIR]" % ",".join(ASSETS))
	name = args[0]
	scene = bpy.context.scene
	clear_scene(scene)
	kit = Kit()
	ASSETS[name](kit)
	kit.build(name)

	glb = os.path.join(REPO, "assets", "models", "high_street", name + ".glb")
	os.makedirs(os.path.dirname(glb), exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=False, export_apply=True, export_yup=True)
	print("EXPORTED", glb)

	blend = os.path.join(REPO, "art", "high_street", name + ".blend")
	os.makedirs(os.path.dirname(blend), exist_ok=True)
	bpy.ops.wm.save_as_mainfile(filepath=blend, copy=True)
	print("SAVED", blend)

	if "--preview" in args or "--preview" in argv:
		preview_dir = next((a.split("=", 1)[1] for a in argv if a.startswith("--preview-dir=")), os.path.join(os.environ.get("TEMP", "."), "hs_previews"))
		os.makedirs(preview_dir, exist_ok=True)
		png = os.path.join(preview_dir, name + "_preview.png")
		render_preview(png)
		print("PREVIEW", png)


if __name__ == "__main__":
	main(sys.argv)
