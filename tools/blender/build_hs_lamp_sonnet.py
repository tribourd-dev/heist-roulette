"""High Street street lamp, "sonnet" variant (A/B art test for #685), built headless.

A jade-painted cast-iron lamp standard in the bank's colours: a stepped, bevelled plinth, a flared fluted
shaft with brass bands, a brass cradle, a hexagonal glowing lantern with brass ribs and a jade hood, a
finial, a scroll arm carrying a jade banner and one carrying a flower basket. Chunky, saturated, lit.

Same footprint as hs_street_lamp: origin on the ground at the lamp's axis, the glass at 3.90..4.46 m
(HSStreet.LANTERN_Y 4.13 is the lamp's light), 5.0 m to the finial.

Run (background, own preferences, never --factory-startup):
  D:/blender/blender.exe -b --python tools/blender/build_hs_lamp_sonnet.py -- [--preview-dir=DIR]

Writes assets/models/high_street/hs_street_lamp_sonnet.glb and art/high_street/hs_street_lamp_sonnet.blend.
Uses bpy.data and bmesh only: no bpy.ops selection, no mode changes, no scene switching. Built in Blender
space (z up); the glTF exporter (Y-up) writes Godot's axes. The street is Godot +z = Blender -y.
"""

import math
import os
import sys

import bmesh
import bpy
import mathutils

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
NAME = "hs_street_lamp_sonnet"

# name: (colour, roughness, metallic, emission colour, emission strength)
MATERIALS = {
	"jade": ((0.05, 0.28, 0.21, 1.0), 0.42, 0.15, None, 0.0),
	"brass": ((0.85, 0.55, 0.14, 1.0), 0.28, 0.9, None, 0.0),
	"iron": ((0.09, 0.10, 0.11, 1.0), 0.5, 0.4, None, 0.0),
	"glass": ((1.0, 0.78, 0.40, 1.0), 0.15, 0.0, (1.0, 0.60, 0.20, 1.0), 2.2),
	"leaf": ((0.10, 0.50, 0.14, 1.0), 0.7, 0.0, None, 0.0),
	"petal_red": ((0.85, 0.08, 0.12, 1.0), 0.6, 0.0, None, 0.0),
	"petal_yellow": ((1.0, 0.72, 0.08, 1.0), 0.6, 0.0, None, 0.0),
}

_mats = {}


def material(key):
	if key in _mats:
		return _mats[key]
	colour, rough, metal, emit, strength = MATERIALS[key]
	mat = bpy.data.materials.new("HS_lamp_" + key)
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = colour
	mat.diffuse_color = colour
	bsdf.inputs["Roughness"].default_value = rough
	bsdf.inputs["Metallic"].default_value = metal
	if emit is not None:
		bsdf.inputs["Emission Color"].default_value = emit
		bsdf.inputs["Emission Strength"].default_value = strength
	_mats[key] = mat
	return mat


class Kit:
	"""One bmesh per material; primitives are built in a scratch bmesh and merged in."""

	def __init__(self):
		self.bms = {}

	def _bm(self, mat):
		return self.bms.setdefault(mat, bmesh.new())

	def _merge(self, mat, scratch, smooth):
		for f in scratch.faces:
			f.smooth = smooth
		mesh = bpy.data.meshes.new("tmp")
		scratch.to_mesh(mesh)
		scratch.free()
		self._bm(mat).from_mesh(mesh)
		bpy.data.meshes.remove(mesh)

	def lathe(self, mat, profile, n=16, smooth=True, at=(0.0, 0.0), rot=0.0, caps=True):
		"""A solid of revolution about the vertical axis. profile = [(radius, z), ...] bottom to top."""
		b = bmesh.new()
		rings = []
		for r, z in profile:
			ring = []
			for i in range(n):
				a = rot + 2 * math.pi * i / n
				ring.append(b.verts.new((at[0] + r * math.cos(a), at[1] + r * math.sin(a), z)))
			rings.append(ring)
		for k in range(len(rings) - 1):
			for i in range(n):
				j = (i + 1) % n
				try:
					b.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
				except ValueError:
					pass
		if caps:
			for ring, flip in ((rings[0], True), (rings[-1], False)):
				if profile[0 if flip else -1][0] > 1e-6:
					b.faces.new(list(reversed(ring)) if flip else ring)
		bmesh.ops.recalc_face_normals(b, faces=b.faces[:])
		bmesh.ops.remove_doubles(b, verts=b.verts[:], dist=1e-5)
		self._merge(mat, b, smooth)

	def box(self, mat, centre, size, bevel=0.0, rot_z=0.0):
		b = bmesh.new()
		bmesh.ops.create_cube(b, size=1.0)
		bmesh.ops.scale(b, vec=size, verts=b.verts[:])
		if bevel > 0.0:
			bmesh.ops.bevel(b, geom=b.edges[:], offset=bevel, segments=2, affect="EDGES")
		if rot_z:
			bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=mathutils.Matrix.Rotation(rot_z, 3, "Z"), verts=b.verts[:])
		bmesh.ops.translate(b, vec=centre, verts=b.verts[:])
		self._merge(mat, b, False)

	def sphere(self, mat, centre, radius, seg=10, scale=(1, 1, 1)):
		b = bmesh.new()
		bmesh.ops.create_uvsphere(b, u_segments=seg, v_segments=max(4, seg // 2), radius=radius)
		bmesh.ops.scale(b, vec=scale, verts=b.verts[:])
		bmesh.ops.translate(b, vec=centre, verts=b.verts[:])
		self._merge(mat, b, True)

	def tube(self, mat, pts, radius, sides=8, taper=1.0):
		"""A round bar swept along a polyline (radius shrinks to radius*taper at the end)."""
		b = bmesh.new()
		rings = []
		count = len(pts)
		for k, p in enumerate(pts):
			p = mathutils.Vector(p)
			prev = mathutils.Vector(pts[max(k - 1, 0)])
			nxt = mathutils.Vector(pts[min(k + 1, count - 1)])
			d = (nxt - prev).normalized()
			ref = mathutils.Vector((0, 1, 0)) if abs(d.y) < 0.9 else mathutils.Vector((1, 0, 0))
			u = d.cross(ref).normalized()
			v = d.cross(u).normalized()
			r = radius * (1.0 + (taper - 1.0) * k / max(count - 1, 1))
			rings.append([b.verts.new(p + (u * math.cos(2 * math.pi * i / sides) + v * math.sin(2 * math.pi * i / sides)) * r) for i in range(sides)])
		for k in range(count - 1):
			for i in range(sides):
				j = (i + 1) % sides
				b.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
		b.faces.new(list(reversed(rings[0])))
		b.faces.new(rings[-1])
		bmesh.ops.recalc_face_normals(b, faces=b.faces[:])
		self._merge(mat, b, True)

	def build(self, scene):
		count = 0
		for key, b in self.bms.items():
			mesh = bpy.data.meshes.new("%s_%s" % (NAME, key))
			b.to_mesh(mesh)
			b.free()
			mesh.materials.append(material(key))
			obj = bpy.data.objects.new("%s_%s" % (NAME, key), mesh)
			scene.collection.objects.link(obj)
			count += len(mesh.polygons)
		return count


def fluted(kit, mat, z0, z1, r0, r1, flutes=12, depth=0.14):
	"""A fluted shaft: a star profile (alternating ridge and groove radius), tapering r0 -> r1. Flat-shaded."""
	b = bmesh.new()
	rings = []
	for z, r in ((z0, r0), (z1, r1)):
		ring = []
		for i in range(flutes * 2):
			a = math.pi * i / flutes
			rr = r if i % 2 == 0 else r * (1.0 - depth)
			ring.append(b.verts.new((rr * math.cos(a), rr * math.sin(a), z)))
		rings.append(ring)
	n = flutes * 2
	for i in range(n):
		j = (i + 1) % n
		b.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
	b.faces.new(list(reversed(rings[0])))
	b.faces.new(rings[1])
	bmesh.ops.recalc_face_normals(b, faces=b.faces[:])
	kit._merge(mat, b, False)


def scroll(kit, mat, side, z, length, curl):
	"""A wrought scroll arm: out from the shaft along x (side = +1 or -1), a little rise, then a curl."""
	pts = []
	for i in range(7):
		t = i / 6.0
		pts.append((side * (0.08 + length * t), 0.0, z + 0.06 * math.sin(t * math.pi * 0.5)))
	cx = side * (0.08 + length) - side * 0.0
	# the curl: a small spiral curling down and back under the arm's end
	for i in range(1, 10):
		a = i * 0.55
		rad = curl * (1.0 - i / 12.0)
		pts.append((cx + side * (math.sin(a) * rad), 0.0, z + 0.06 - curl + math.cos(a) * rad))
	kit.tube(mat, pts, 0.022, sides=8, taper=0.6)
	# a brace back down to the shaft
	kit.tube(mat, [(side * 0.08, 0.0, z - 0.22), (side * 0.2, 0.0, z - 0.14), (side * (0.08 + length * 0.55), 0.0, z + 0.02)], 0.016, sides=6)


def build_lamp(kit):
	# --- Foot: two bevelled steps, brass band and a flared jade skirt ---------------------------------
	kit.box("iron", (0, 0, 0.07), (0.50, 0.50, 0.14), bevel=0.025)
	kit.box("iron", (0, 0, 0.21), (0.40, 0.40, 0.14), bevel=0.022)
	kit.box("brass", (0, 0, 0.30), (0.34, 0.34, 0.04), bevel=0.012)
	kit.lathe("jade", [(0.19, 0.30), (0.20, 0.38), (0.185, 0.50), (0.15, 0.68), (0.125, 0.88), (0.115, 1.0)], n=16)
	kit.lathe("brass", [(0.19, 0.52), (0.205, 0.545), (0.205, 0.575), (0.19, 0.60)], n=16)  # skirt ring
	# --- Shaft: brass collars and a fluted jade column --------------------------------------------------
	kit.lathe("brass", [(0.14, 0.98), (0.155, 1.02), (0.155, 1.08), (0.14, 1.12)], n=16)
	fluted(kit, "jade", 1.10, 3.35, 0.112, 0.092, flutes=12)
	kit.lathe("brass", [(0.12, 2.00), (0.14, 2.04), (0.14, 2.12), (0.12, 2.16)], n=16)  # mid band
	kit.lathe("brass", [(0.105, 3.30), (0.15, 3.34), (0.16, 3.40), (0.15, 3.46), (0.10, 3.50)], n=16)  # top collar
	# knop: a brass bead under the lantern
	kit.lathe("brass", [(0.10, 3.50), (0.15, 3.55), (0.16, 3.62), (0.14, 3.68), (0.11, 3.72)], n=16)
	# cradle: a flared brass cup holding the lantern
	kit.lathe("brass", [(0.11, 3.72), (0.17, 3.76), (0.30, 3.84), (0.33, 3.88), (0.31, 3.90)], n=6, rot=math.pi / 6, smooth=False)
	# --- Lantern: big glowing hex glass, brass ribs and rings, jade hood ---------------------------------
	hexa = math.pi / 6
	kit.lathe("glass", [(0.27, 3.90), (0.30, 4.16), (0.33, 4.46)], n=6, rot=hexa, smooth=False, caps=False)
	for i in range(6):
		a = hexa + 2 * math.pi * i / 6
		kit.box("brass", (0.305 * math.cos(a), 0.305 * math.sin(a), 4.18), (0.055, 0.075, 0.62), bevel=0.014, rot_z=a)
	kit.lathe("brass", [(0.34, 4.44), (0.36, 4.46), (0.36, 4.51), (0.34, 4.53)], n=6, rot=hexa, smooth=False)  # upper ring
	# hood: a flared jade roof stepping to a brass crown
	kit.lathe("jade", [(0.47, 4.51), (0.45, 4.58), (0.35, 4.67), (0.20, 4.75), (0.07, 4.80)], n=6, rot=hexa, smooth=False)
	kit.lathe("brass", [(0.48, 4.50), (0.48, 4.54), (0.46, 4.56), (0.45, 4.54), (0.45, 4.50)], n=6, rot=hexa, smooth=False)  # drip rim
	kit.sphere("brass", (0, 0, 4.85), 0.07, seg=10)
	kit.lathe("brass", [(0.028, 4.90), (0.0, 5.02)], n=6, caps=False)  # spike
	# --- Arms: a banner on one side, a flower basket on the other ----------------------------------------
	scroll(kit, "iron", 1, 3.05, 0.55, 0.11)
	scroll(kit, "iron", -1, 2.75, 0.52, 0.10)
	# banner: a cross bar, a jade cloth with a brass border and a brass coin
	bx, bz = 0.52, 3.00
	kit.tube("brass", [(bx - 0.26, 0.0, bz), (bx + 0.26, 0.0, bz)], 0.018, sides=6)
	kit.sphere("brass", (bx - 0.27, 0, bz), 0.035, seg=8)
	kit.sphere("brass", (bx + 0.27, 0, bz), 0.035, seg=8)
	kit.box("jade", (bx, 0, bz - 0.36), (0.40, 0.03, 0.66), bevel=0.006)
	kit.box("brass", (bx, 0.0, bz - 0.70), (0.44, 0.045, 0.045), bevel=0.01)
	kit.box("brass", (bx, 0.0, bz - 0.04), (0.44, 0.045, 0.05), bevel=0.01)
	# basket: hanging brass cup on two chains, bursting with flowers and leaves
	kx, kz = -0.50, 2.55
	kit.lathe("brass", [(0.05, kz - 0.14), (0.15, kz - 0.06), (0.20, kz + 0.04), (0.21, kz + 0.07)], n=12, at=(kx, 0.0))
	kit.tube("brass", [(kx - 0.19, 0, kz + 0.06), (kx - 0.02, 0, kz + 0.26), (-0.28, 0, 2.77)], 0.008, sides=4)
	kit.tube("brass", [(kx + 0.19, 0, kz + 0.06), (kx + 0.02, 0, kz + 0.26), (-0.28, 0, 2.77)], 0.008, sides=4)
	kit.sphere("leaf", (kx, 0.0, kz + 0.10), 0.20, seg=10, scale=(1, 1, 0.65))
	for i, (dx, dy, dz, m) in enumerate([(0.0, 0.0, 0.26, "petal_red"), (0.12, 0.08, 0.2, "petal_yellow"), (-0.12, 0.07, 0.2, "petal_red"),
			(0.05, -0.12, 0.2, "petal_yellow"), (-0.08, -0.1, 0.22, "petal_red"), (0.17, -0.05, 0.14, "petal_red"), (-0.17, 0.0, 0.14, "petal_yellow")]):
		kit.sphere(m, (kx + dx, dy, kz + dz), 0.065, seg=8)
	# a hanging vine drooping over the front
	kit.sphere("leaf", (kx + 0.1, 0.17, kz - 0.02), 0.07, seg=6)
	kit.sphere("leaf", (kx - 0.12, -0.16, kz - 0.02), 0.07, seg=6)


def main(argv):
	args = argv[argv.index("--") + 1:] if "--" in argv else []
	scene = bpy.context.scene  # the exporter reads the context scene; clear its default objects
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	kit = Kit()
	build_lamp(kit)
	# the banner's coin (a flat brass disc on the cloth, facing the street = -y in Blender)
	b = bmesh.new()
	bmesh.ops.create_cone(b, cap_ends=True, segments=16, radius1=0.085, radius2=0.085, depth=0.02)
	bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=mathutils.Matrix.Rotation(math.pi / 2, 3, "X"), verts=b.verts[:])
	bmesh.ops.translate(b, vec=(0.52, -0.02, 2.66), verts=b.verts[:])
	kit._merge("brass", b, False)
	polys = kit.build(scene)
	tris = sum(len(p.vertices) - 2 for o in scene.objects for p in o.data.polygons)
	print("LAMP_POLYS", polys, "TRIS", tris, "MATERIALS", len(kit.bms))

	glb = os.path.join(REPO, "assets", "models", "high_street", NAME + ".glb")
	os.makedirs(os.path.dirname(glb), exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=False, export_apply=True, export_yup=True)
	print("EXPORTED", glb)
	blend = os.path.join(REPO, "art", "high_street", NAME + ".blend")
	os.makedirs(os.path.dirname(blend), exist_ok=True)
	bpy.ops.wm.save_as_mainfile(filepath=blend, copy=True)
	print("SAVED", blend)

	preview_dir = next((a.split("=", 1)[1] for a in args if a.startswith("--preview-dir=")), "")
	if preview_dir:
		os.makedirs(preview_dir, exist_ok=True)
		render_previews(scene, preview_dir)


def render_previews(scene, out_dir):
	"""Three Workbench stills (front, three-quarter, lantern close-up), lit by a studio light."""
	scene.render.engine = "BLENDER_WORKBENCH"
	scene.render.resolution_x = 720
	scene.render.resolution_y = 960
	scene.render.image_settings.file_format = "PNG"
	scene.display.shading.light = "STUDIO"
	scene.display.shading.color_type = "MATERIAL"
	scene.display.shading.show_cavity = True
	world = bpy.data.worlds.new("w")
	world.color = (0.30, 0.22, 0.34)
	scene.world = world
	cam_data = bpy.data.cameras.new("cam")
	cam = bpy.data.objects.new("cam", cam_data)
	scene.collection.objects.link(cam)
	scene.camera = cam
	views = [
		("front", (0.0, -7.0, 2.6), (0.0, 0.0, 2.45), 40),
		("three_quarter", (4.2, -4.6, 3.0), (0.0, 0.0, 2.4), 40),
		("lantern", (1.4, -1.9, 4.6), (0.0, 0.0, 4.2), 40),
	]
	for i, (nm, loc, tgt, lens) in enumerate(views, 1):
		cam.location = loc
		d = mathutils.Vector(tgt) - mathutils.Vector(loc)
		cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
		cam_data.lens = lens
		scene.render.filepath = os.path.join(out_dir, "sonnet_blender_%d.png" % i)
		bpy.ops.render.render(write_still=True, scene=scene.name)
		print("PREVIEW", scene.render.filepath)


if __name__ == "__main__":
	main(sys.argv)
