"""High Street street lamp, the "fable" A/B candidate for #685: a twin-lantern
cast-iron standard at the art bar (docs/art/ART_BIBLE.md), built headless:

    D:/blender/blender.exe -b --python tools/blender/build_hs_lamp_fable.py
    ... -- --preview=PREFIX   also renders PREFIX_1.png .. PREFIX_3.png (EEVEE, three angles)

Writes assets/models/high_street/hs_street_lamp_fable.glb and
art/high_street/hs_street_lamp_fable.blend. Today's lamp (build_hs_street.py,
hs_street_lamp.glb) is untouched.

## The design
A bottle-green iron standard on an octagonal plinth (brass band, a jade enamel
plaque), a vase and a fluted shaft, then a brass hub that throws two swan-neck
arms along the frontage. A four-sided lantern hangs from each arm: jade roof,
brass frame, and warm glass painted in three glow bands (ember, hot, amber) so
it blooms in the game without a texture. The whole lamp tops out at 3.17 m: under
the bank's fascia (3.2 m, which today's 4.6 m lamp pokes through) and over a
player's head (the lanterns' drops end at 2.3 m).

## Coordinates
Written in the GAME's space (Godot: +Y up, +Z towards the street, the origin on
the pavement under the column) and converted at the Blender boundary by g2b().
The lanterns hang at x = +-ARM_X, their glass centred on LANTERN_Y: HSStreet's
LAMP_VARIANT_Y mirrors LANTERN_Y. Metres.

One mesh, one surface per material; flat colours from the High Street palette
(no UVs: nothing here is textured). Uses bpy.data and bmesh only: no selection,
no mode changes, never --factory-startup.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
NAME = "hs_street_lamp_fable"
OUT_GLB = os.path.join(REPO, "assets", "models", "high_street", NAME + ".glb")
OUT_BLEND = os.path.join(REPO, "art", "high_street", NAME + ".blend")

ARM_X = 0.55  # each lantern's centre, along the frontage
LANTERN_TOP = 2.96  # the lantern's top knob; its glass is 2.42..2.74
LANTERN_Y = 2.58  # the glass's middle: where the game's light sits
SHARP = math.radians(50.0)

# key -> (sRGB colour, roughness, metallic, emission strength). Roughness in steps (0.35..0.8).
PALETTE = {
	"iron": ("#16402F", 0.5, 0.35, 0.0),  # bottle-green cast iron: the bank's green, a notch deeper
	"iron_dark": ("#161D21", 0.65, 0.3, 0.0),  # the base plate
	"jade": ("#1E6E54", 0.35, 0.1, 0.0),  # enamel: the lanterns' roofs, the plaque
	"brass": ("#E0A63C", 0.35, 0.9, 0.0),
	"glass_hot": ("#FFD98A", 0.35, 0.0, 2.6),
	"glass_amber": ("#FFA63A", 0.35, 0.0, 1.9),
	"glass_ember": ("#FF6A14", 0.35, 0.0, 1.5),
}


def srgb(hex_colour):
	"""'#RRGGBB' -> linear RGBA, so the game shows the palette's own sRGB colour."""
	out = []
	for i in (1, 3, 5):
		c = int(hex_colour[i:i + 2], 16) / 255.0
		out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
	return (out[0], out[1], out[2], 1.0)


def g2b(p):
	"""Game (x, y, z) -> Blender (x, -z, y)."""
	return Vector((p[0], -p[2], p[1]))


def bezier(p0, p1, p2, p3, n):
	pts = []
	for i in range(n + 1):
		t = i / n
		a, b, c, d = (1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3
		pts.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
	return pts


class Lamp:
	"""One bmesh for the lamp; each face carries its material slot and its shading."""

	def __init__(self):
		self.bm = bmesh.new()
		self.keys = list(PALETTE)

	def _finish(self, faces, key, smooth):
		idx = self.keys.index(key)
		for f in faces:
			f.material_index = idx
			f.smooth = smooth

	def lathe(self, key, profile, n=16, centre=(0.0, 0.0), phase=0.0, smooth=True, flutes=0, depth=0.0):
		"""Turns a profile of (radius, y) about the vertical through centre (x, z). Closed at both ends.
		flutes > 0 scallops the radius that many times round (n should be flutes * 4)."""
		bm = self.bm
		cx, cz = centre
		rings = []
		for r, y in profile:
			ring = []
			for i in range(n):
				a = phase + 2.0 * math.pi * i / n
				rr = r
				if flutes:
					rr = r * (1.0 - depth * (0.5 - 0.5 * math.cos(flutes * (a - phase))))
				ring.append(bm.verts.new(g2b((cx + rr * math.cos(a), y, cz + rr * math.sin(a)))))
			rings.append(ring)
		faces = []
		for a, b in zip(rings, rings[1:]):
			for i in range(n):
				j = (i + 1) % n
				faces.append(bm.faces.new((a[i], a[j], b[j], b[i])))
		faces.append(bm.faces.new(rings[0]))
		faces.append(bm.faces.new(list(reversed(rings[-1]))))
		self._finish(faces, key, smooth)
		faces[-1].smooth = faces[-2].smooth = False

	def box(self, key, c, s, side=(1, 0, 0), up=(0, 1, 0), fwd=(0, 0, 1), bevel=0.008, segments=1):
		"""A bevelled box of size s (across, up, along) centred at c, on the given game-space axes. Flat shaded."""
		bm = self.bm
		sd, upv, fw = Vector(side).normalized(), Vector(up).normalized(), Vector(fwd).normalized()
		before = set(bm.faces)
		verts = bmesh.ops.create_cube(bm, size=1.0)["verts"]
		for v in verts:
			g = Vector(c) + sd * (v.co.x * s[0]) + upv * (v.co.y * s[1]) + fw * (v.co.z * s[2])
			v.co = g2b(g)
		edges = list({e for v in verts for e in v.link_edges})
		if bevel > 0.0:
			bmesh.ops.bevel(bm, geom=edges, offset=min(bevel, min(s) * 0.4), offset_type="OFFSET", segments=segments, affect="EDGES")
		self._finish([f for f in set(bm.faces) - before], key, False)

	def tube(self, key, path, r, sides=8, closed=False, mirror=False):
		"""A round tube along a path of (x, y) points in the lamp's own x-y plane (z = 0). mirror flips x."""
		bm = self.bm
		pts = [Vector(((-p[0] if mirror else p[0]), p[1], 0.0)) for p in path]
		n = len(pts)
		axis = Vector((0.0, 0.0, 1.0))
		rings = []
		for i, p in enumerate(pts):
			if closed:
				t = pts[(i + 1) % n] - pts[(i - 1) % n]
			else:
				t = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
			t.normalize()
			nrm = axis.cross(t)
			ring = []
			for k in range(sides):
				a = 2.0 * math.pi * k / sides
				ring.append(bm.verts.new(g2b(p + nrm * (r * math.cos(a)) + axis * (r * math.sin(a)))))
			rings.append(ring)
		faces = []
		pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
		for a, b in pairs:
			for k in range(sides):
				j = (k + 1) % sides
				faces.append(bm.faces.new((a[k], a[j], b[j], b[k])))
		if not closed:
			faces.append(bm.faces.new(rings[0]))
			faces.append(bm.faces.new(list(reversed(rings[-1]))))
		self._finish(faces, key, True)

	def ball(self, key, c, r, squash=1.0, u=10, v=6):
		bm = self.bm
		verts = bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1.0)["verts"]
		for vt in verts:
			# The sphere is made in Blender space (poles on Z = the game's Y).
			vt.co = g2b(c) + Vector((vt.co.x * r, vt.co.y * r, vt.co.z * r * squash))
		self._finish({f for vt in verts for f in vt.link_faces}, key, True)

	def to_object(self, scene):
		bm = self.bm
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
		for e in bm.edges:
			if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > SHARP:
				e.smooth = False
		bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
		mesh = bpy.data.meshes.new(NAME)
		bm.to_mesh(mesh)
		tris = sum(len(f.verts) - 2 for f in bm.faces)
		bm.free()
		for key in self.keys:
			mesh.materials.append(material(key))
		mesh.validate()
		mesh.update()
		obj = bpy.data.objects.new(NAME, mesh)
		scene.collection.objects.link(obj)
		return obj, tris


def material(key):
	colour, rough, metal, glow = PALETTE[key]
	rgba = srgb(colour)
	mat = bpy.data.materials.new("hs_lamp_" + key)
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = rgba
	bsdf.inputs["Roughness"].default_value = rough
	bsdf.inputs["Metallic"].default_value = metal
	mat.diffuse_color = rgba
	if glow > 0.0:
		bsdf.inputs["Emission Color"].default_value = rgba
		bsdf.inputs["Emission Strength"].default_value = glow
	return mat


# --- The lamp -------------------------------------------------------------------------------------

OCT = math.pi / 8.0  # an octagon's phase with a flat face to the street


def standard(lamp):
	"""The plinth, the vase, the fluted shaft and the hub, bottom to top."""
	lamp.lathe("iron_dark", [(0.245, 0.0), (0.245, 0.045), (0.225, 0.065)], n=8, phase=OCT, smooth=False)
	lamp.lathe("iron", [(0.205, 0.065), (0.205, 0.11), (0.19, 0.14), (0.18, 0.56), (0.195, 0.60)], n=8, phase=OCT, smooth=False)
	lamp.lathe("brass", [(0.21, 0.60), (0.215, 0.615), (0.215, 0.655), (0.21, 0.67)], n=8, phase=OCT, smooth=False)
	lamp.lathe("iron", [(0.195, 0.67), (0.15, 0.74), (0.12, 0.76)], n=8, phase=OCT, smooth=False)
	# Four bolts on the base plate, on the diagonals.
	for i in range(4):
		a = math.pi / 4.0 + i * math.pi / 2.0
		lamp.ball("brass", (0.212 * math.cos(a), 0.068, 0.212 * math.sin(a)), 0.02, squash=0.7, u=6, v=4)
	# The plaque on the street face: a brass rim, jade enamel, a brass lozenge.
	face = 0.185 * math.cos(OCT)
	lamp.box("brass", (0.0, 0.35, face), (0.125, 0.25, 0.02), bevel=0.006)
	lamp.box("jade", (0.0, 0.35, face + 0.008), (0.095, 0.22, 0.016), bevel=0.005)
	d = 1.0 / math.sqrt(2.0)
	lamp.box("brass", (0.0, 0.35, face + 0.015), (0.045, 0.045, 0.012), side=(d, d, 0), up=(-d, d, 0), bevel=0.004)
	# The bead, the vase and the ring under the shaft.
	lamp.lathe("brass", [(0.105, 0.76), (0.135, 0.775), (0.145, 0.795), (0.135, 0.815), (0.105, 0.83)], n=16)
	lamp.lathe("iron", [(0.10, 0.83), (0.125, 0.88), (0.135, 0.94), (0.125, 1.01), (0.105, 1.09), (0.095, 1.15)], n=16)
	lamp.lathe("brass", [(0.10, 1.15), (0.115, 1.162), (0.115, 1.19), (0.10, 1.20)], n=16)
	# The fluted shaft, tapering.
	lamp.lathe("iron", [(0.096, 1.20), (0.076, 2.46)], n=32, flutes=8, depth=0.2)
	# The knuckle, the neck and the hub the arms spring from.
	lamp.lathe("brass", [(0.08, 2.46), (0.102, 2.48), (0.108, 2.51), (0.102, 2.54), (0.08, 2.56)], n=16)
	lamp.lathe("iron", [(0.064, 2.56), (0.06, 2.76)], n=12)
	lamp.lathe("brass", [(0.062, 2.76), (0.086, 2.78), (0.094, 2.82), (0.086, 2.86), (0.062, 2.88)], n=16)
	# The crown: a jade cap, a brass ball and a spike (3.17 m, under the fascia's 3.2 m).
	lamp.lathe("jade", [(0.07, 2.88), (0.075, 2.90), (0.045, 2.97), (0.03, 2.99)], n=12)
	lamp.ball("brass", (0.0, 3.03, 0.0), 0.05)
	lamp.lathe("brass", [(0.022, 3.07), (0.006, 3.17)], n=8)


def arm(lamp, mirror):
	"""One swan-neck arm with its brace and ring, in the frontage's plane."""
	neck = bezier((0.03, 2.80), (0.24, 2.78), (0.20, 3.12), (0.42, 3.115), 14)
	hook = bezier((0.42, 3.115), (0.59, 3.11), (0.63, 3.02), (ARM_X, 3.005), 8)
	lamp.tube("brass", neck + hook[1:], 0.026, sides=8, mirror=mirror)
	brace = bezier((0.04, 2.62), (0.22, 2.62), (0.34, 2.76), (0.335, 3.02), 12)
	lamp.tube("iron", brace, 0.018, sides=6, mirror=mirror)
	ring = [(0.185 + 0.062 * math.cos(2 * math.pi * i / 14), 2.865 + 0.062 * math.sin(2 * math.pi * i / 14)) for i in range(14)]
	lamp.tube("brass", ring, 0.014, sides=6, closed=True, mirror=mirror)
	sx = -1.0 if mirror else 1.0
	lamp.ball("brass", (sx * 0.335, 3.045, 0.0), 0.034, u=8, v=5)
	lamp.ball("iron", (sx * 0.05, 2.62, 0.0), 0.03, u=8, v=5)


def lantern(lamp, cx):
	"""A four-sided hanging lantern, its top knob at LANTERN_TOP."""
	t = LANTERN_TOP
	c = (cx, 0.0)
	q = math.sqrt(2.0)  # a square's corner radius for a half-width
	sq = math.pi / 4.0
	# The hanger: a ring through the arm's hook, and the roof's knob.
	link = [(cx + 0.03 * math.cos(2 * math.pi * i / 10), t + 0.035 + 0.03 * math.sin(2 * math.pi * i / 10)) for i in range(10)]
	lamp.tube("brass", link, 0.009, sides=5, closed=True)
	lamp.ball("brass", (cx, t - 0.01, 0.0), 0.034, u=8, v=5)
	# The roof: a pagoda sweep in jade enamel over a brass eave.
	lamp.lathe("jade", [(0.035 * q, t - 0.03), (0.075 * q, t - 0.075), (0.17 * q, t - 0.135), (0.255 * q, t - 0.165), (0.255 * q, t - 0.185)], n=4, centre=c, phase=sq, smooth=False)
	lamp.lathe("brass", [(0.225 * q, t - 0.185), (0.225 * q, t - 0.22)], n=4, centre=c, phase=sq, smooth=False)
	# The glass, wide at the top: amber, a hot middle, an ember foot.
	top, bot = t - 0.22, t - 0.54
	w_top, w_bot = 0.19, 0.12

	def w_at(y):
		return w_bot + (w_top - w_bot) * (y - bot) / (top - bot)

	bands = [("glass_amber", top, top - 0.09), ("glass_hot", top - 0.09, bot + 0.08), ("glass_ember", bot + 0.08, bot)]
	for key, y1, y0 in bands:
		lamp.lathe(key, [(w_at(y0) * q, y0), (w_at(y1) * q, y1)], n=4, centre=c, phase=sq, smooth=False)
	# The frame: a brass bar down each corner, proud of the glass.
	for sx in (-1.0, 1.0):
		for sz in (-1.0, 1.0):
			a = Vector((cx + sx * (w_top + 0.004), top, sz * (w_top + 0.004)))
			b = Vector((cx + sx * (w_bot + 0.004), bot, sz * (w_bot + 0.004)))
			up = (a - b).normalized()
			side = up.cross(Vector((sx, 0.0, sz))).normalized()
			fwd = side.cross(up)
			lamp.box("brass", (a + b) / 2.0, (0.034, (a - b).length + 0.01, 0.034), side=side, up=up, fwd=fwd, bevel=0.007)
	# A glazing bar down the middle of each pane: a dark line against the glow.
	for ox, oz in ((1.0, 0.0), (-1.0, 0.0), (0.0, 1.0), (0.0, -1.0)):
		a = Vector((cx + ox * (w_top + 0.003), top, oz * (w_top + 0.003)))
		b = Vector((cx + ox * (w_bot + 0.003), bot, oz * (w_bot + 0.003)))
		up = (a - b).normalized()
		side = up.cross(Vector((ox, 0.0, oz))).normalized()
		lamp.box("brass", (a + b) / 2.0, (0.02, (a - b).length, 0.014), side=side, up=up, fwd=side.cross(up), bevel=0.004)
	# The foot: a brass band, a cup and a drop.
	lamp.lathe("brass", [(0.142 * q, bot), (0.142 * q, bot - 0.035)], n=4, centre=c, phase=sq, smooth=False)
	lamp.lathe("brass", [(0.11, bot - 0.035), (0.08, bot - 0.07), (0.03, bot - 0.09)], n=8, centre=c, phase=OCT)
	lamp.ball("brass", (cx, bot - 0.105, 0.0), 0.03, u=8, v=5)


def build(scene):
	lamp = Lamp()
	standard(lamp)
	for mirror in (False, True):
		arm(lamp, mirror)
		lantern(lamp, -ARM_X if mirror else ARM_X)
	return lamp.to_object(scene)


# --- Previews (after the export and the save: the camera, sun and backdrop never reach the GLB) ----

def render_previews(scene, prefix):
	try:
		scene.render.engine = "BLENDER_EEVEE"
	except TypeError:
		scene.render.engine = "BLENDER_EEVEE_NEXT"
	scene.render.resolution_x, scene.render.resolution_y = 720, 960
	scene.render.image_settings.file_format = "PNG"
	world = bpy.data.worlds.new("LampPreviewWorld")
	world.use_nodes = True
	bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
	bg.inputs[0].default_value = srgb("#7C5B73")  # the street's dusk plum
	bg.inputs[1].default_value = 0.55
	scene.world = world
	sun_data = bpy.data.lights.new("LampPreviewSun", "SUN")
	sun_data.energy = 2.6
	sun_data.color = srgb("#FFE6C2")[:3]
	sun = bpy.data.objects.new("LampPreviewSun", sun_data)
	sun.rotation_euler = (math.radians(52.0), 0.0, math.radians(35.0))
	scene.collection.objects.link(sun)
	# A pavement and the frontage's wall behind, so the glow and the silhouette read.
	back = bmesh.new()
	for quad in ([(-4, 0, -0.25), (4, 0, -0.25), (4, 0, 5), (-4, 0, 5)], [(-4, 0, -0.25), (4, 0, -0.25), (4, 5, -0.25), (-4, 5, -0.25)]):
		back.faces.new([back.verts.new(g2b(p)) for p in quad])
	bmesh.ops.recalc_face_normals(back, faces=back.faces[:])
	mesh = bpy.data.meshes.new("LampPreviewBackdrop")
	back.to_mesh(mesh)
	back.free()
	wall = bpy.data.materials.new("LampPreviewWall")
	wall.use_nodes = True
	next(n for n in wall.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = srgb("#B9CDB4")
	mesh.materials.append(wall)
	scene.collection.objects.link(bpy.data.objects.new("LampPreviewBackdrop", mesh))
	cam_data = bpy.data.cameras.new("LampPreviewCam")
	cam = bpy.data.objects.new("LampPreviewCam", cam_data)
	scene.collection.objects.link(cam)
	scene.camera = cam
	cam.rotation_mode = "QUATERNION"
	views = [  # (camera, target, lens) in game space
		((0.0, 1.7, 6.2), (0.0, 1.62, 0.0), 40),  # the whole lamp, from the street
		((2.3, 1.7, 2.6), (0.15, 2.55, 0.0), 42),  # the head, three-quarters, from eye height
		((1.5, 0.9, 1.9), (0.0, 0.55, 0.0), 50),  # the plinth and its plaque
	]
	for i, (at, target, lens) in enumerate(views):
		cam.location = g2b(at)
		cam.rotation_quaternion = (g2b(target) - g2b(at)).normalized().to_track_quat("-Z", "Y")
		cam_data.lens = lens
		scene.render.filepath = "%s_%d.png" % (prefix, i + 1)
		bpy.ops.render.render(write_still=True)
		print("PREVIEW", scene.render.filepath)


def main(argv):
	args = argv[argv.index("--") + 1:] if "--" in argv else []
	scene = bpy.data.scenes.new(NAME)
	if bpy.context.window is not None:
		bpy.context.window.scene = scene
	obj, tris = build(scene)
	dims = obj.dimensions
	print("TRIANGLES %d  SIZE %.2f x %.2f x %.2f (x, depth, height)  MATERIALS %s" % (tris, dims.x, dims.y, dims.z, ",".join(PALETTE)))
	os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
	with bpy.context.temp_override(scene=scene):
		bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=False, use_active_scene=True, export_apply=True, export_yup=True)
	print("EXPORTED", OUT_GLB)
	os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
	bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND, copy=True)
	print("SAVED", OUT_BLEND)
	prefix = next((a.split("=", 1)[1] for a in args if a.startswith("--preview=")), "")
	if prefix:
		render_previews(scene, prefix)


if __name__ == "__main__":
	main(sys.argv)
