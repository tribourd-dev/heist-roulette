"""Shared builder for High Street's street assets at the art bar (docs/art/ART_BIBLE.md):
the lamp (#685), the café awning and the fascia (#686), the yard's canopy and floodlight
(#691). Not run by itself: each build_hs_*.py imports it, builds one bmesh and exports it.

## Coordinates
Everything is written in the GAME's space (Godot: +Y up, +Z towards the street, the origin
on the ground at the piece's pivot) and converted at the Blender boundary by g2b(). Metres.

## Materials
One mesh, one surface per material; flat colours from the High Street palette below, with
roughness in steps (0.35..0.8). A material listed in TEXTURES gets a small painted image
(made here, embedded in the GLB) as its colour and its glow; only those faces need UVs.

Uses bpy.data and bmesh only: no selection, no mode changes, never --factory-startup.
"""
import math
import os
import tempfile

import bmesh
import bpy
from mathutils import Vector

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SHARP = math.radians(50.0)
OCT = math.pi / 8.0  # an octagon's phase with a flat face to the street
SQ = math.pi / 4.0  # a square's

# key -> (sRGB colour, roughness, metallic, emission strength).
PALETTE = {
	"iron": ("#16402F", 0.5, 0.35, 0.0),  # bottle-green cast iron: the bank's green, a notch deeper
	"iron_dark": ("#161D21", 0.65, 0.3, 0.0),  # base plates, brackets
	"jade": ("#1E6E54", 0.35, 0.1, 0.0),  # enamel: lantern roofs, plaques, the fascia's board
	"brass": ("#E0A63C", 0.35, 0.9, 0.0),
	"glass": ("#FFFFFF", 0.35, 0.0, 2.1),  # lantern glass: its colour and glow are the painted image
}

HOT, AMBER, EMBER = "#FFE9A8", "#FFAE42", "#F2700F"


def rgb8(hex_colour):
	return [int(hex_colour[i:i + 2], 16) / 255.0 for i in (1, 3, 5)]


def srgb(hex_colour):
	"""'#RRGGBB' -> linear RGBA, so the game shows the palette's own sRGB colour."""
	out = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb8(hex_colour)]
	return (out[0], out[1], out[2], 1.0)


def g2b(p):
	"""Game (x, y, z) -> Blender (x, -z, y)."""
	return Vector((p[0], -p[2], p[1]))


def bezier(p0, p1, p2, p3, n):
	pts = []
	for i in range(n + 1):
		t = i / n
		a, b, c, d = (1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3
		pts.append(tuple(a * p0[k] + b * p1[k] + c * p2[k] + d * p3[k] for k in range(len(p0))))
	return pts


def _mix(a, b, t):
	t = max(0.0, min(1.0, t))
	return [a[k] + (b[k] - a[k]) * t for k in range(3)]


def _image(name, w, h, pixel):
	"""A small painted image: pixel(u, v) -> sRGB (r, g, b), v up. Packed, so the GLB embeds it."""
	img = bpy.data.images.new(name, w, h, alpha=False)
	px = []
	for j in range(h):
		for i in range(w):
			px.extend(pixel((i + 0.5) / w, (j + 0.5) / h))
			px.append(1.0)
	img.pixels = px
	img.file_format = "PNG"
	img.filepath_raw = os.path.join(tempfile.gettempdir(), name + ".png")
	img.save()
	img.pack()
	return img


def glass_image():
	"""Lit, frosted lantern glass: a hot core a little under the middle of the pane, falling
	through amber to an ember rim, so a pane glows from within instead of in flat bands."""
	hot, amber, ember = rgb8(HOT), rgb8(AMBER), rgb8(EMBER)

	def pixel(u, v):
		d = math.hypot((u - 0.5) * 1.75, (v - 0.44) * 1.9)
		return _mix(hot, amber, (d - 0.12) / 0.4) if d < 0.52 else _mix(amber, ember, (d - 0.52) / 0.42)

	return _image("hs_street_glass", 32, 48, pixel)


TEXTURES = {"glass": glass_image}


def material(key, palette=None):
	colour, rough, metal, glow = (palette or PALETTE)[key]
	rgba = srgb(colour)
	mat = bpy.data.materials.new("hs_street_" + key)
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = rgba
	bsdf.inputs["Roughness"].default_value = rough
	bsdf.inputs["Metallic"].default_value = metal
	mat.diffuse_color = rgba
	if glow > 0.0:
		bsdf.inputs["Emission Color"].default_value = rgba
		bsdf.inputs["Emission Strength"].default_value = glow
	if key in TEXTURES:
		tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
		tex.image = TEXTURES[key]()
		tex.interpolation = "Linear"
		tex.extension = "EXTEND"
		mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
		if glow > 0.0:
			mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
	return mat


class Kit:
	"""One bmesh for a piece; each face carries its material slot and its shading."""

	def __init__(self, name, palette=None):
		self.name = name
		self.palette = palette or PALETTE
		self.bm = bmesh.new()
		self.uv = self.bm.loops.layers.uv.new("UVMap")
		self.keys = list(self.palette)

	def _finish(self, faces, key, smooth):
		idx = self.keys.index(key)
		for f in faces:
			f.material_index = idx
			f.smooth = smooth

	def lathe(self, key, profile, n=16, centre=(0.0, 0.0), phase=0.0, smooth=True, flutes=0, depth=0.0, axis="y"):
		"""Turns a profile of (radius, h) about an axis. Closed at both ends. axis "y": the vertical
		through centre (x, z), h is the height. axis "z": the horizontal through centre (x, y) pointing
		at the street, h is z. axis "x": along the frontage through centre (y, z), h is x.
		flutes > 0 scallops the radius that many times round (n should be flutes * 4)."""
		bm = self.bm
		c0, c1 = centre
		rings = []
		for r, h in profile:
			ring = []
			for i in range(n):
				a = phase + 2.0 * math.pi * i / n
				rr = r
				if flutes:
					rr = r * (1.0 - depth * (0.5 - 0.5 * math.cos(flutes * (a - phase))))
				ca, sa = rr * math.cos(a), rr * math.sin(a)
				if axis == "y":
					p = (c0 + ca, h, c1 + sa)
				elif axis == "z":
					p = (c0 + ca, c1 + sa, h)
				else:
					p = (h, c0 + ca, c1 + sa)
				ring.append(bm.verts.new(g2b(p)))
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

	def bar(self, key, a, b, w, d=None, bevel=0.008, hint=(0.0, 0.0, 1.0)):
		"""A bevelled bar from a to b, w wide and d deep (d towards `hint`, as near as the bar allows)."""
		a, b = Vector(a), Vector(b)
		up = (b - a).normalized()
		side = up.cross(Vector(hint))
		if side.length < 1e-4:
			side = up.cross(Vector((1.0, 0.0, 0.0)))
		side.normalize()
		self.box(key, (a + b) / 2.0, (w, (b - a).length, d or w), side=side, up=up, fwd=side.cross(up), bevel=bevel)

	def tube(self, key, path, r, sides=8, closed=False, mirror=False, smooth=True):
		"""A round tube along a path of points: (x, y) in the piece's own x-y plane (z = 0), or (x, y, z).
		mirror flips x."""
		bm = self.bm
		pts = [Vector(((-p[0] if mirror else p[0]), p[1], p[2] if len(p) > 2 else 0.0)) for p in path]
		n = len(pts)
		rings = []
		prev = None
		for i, p in enumerate(pts):
			if closed:
				t = pts[(i + 1) % n] - pts[(i - 1) % n]
			else:
				t = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
			t.normalize()
			# A frame that doesn't twist: carry the last normal along, flattened against the tangent.
			ref = prev if prev is not None else (Vector((0.0, 0.0, 1.0)) if abs(t.z) < 0.9 else Vector((1.0, 0.0, 0.0)))
			axis = (ref - t * ref.dot(t)).normalized()
			prev = axis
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
		self._finish(faces, key, smooth)

	def ball(self, key, c, r, squash=1.0, u=10, v=6):
		bm = self.bm
		verts = bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1.0)["verts"]
		for vt in verts:
			# The sphere is made in Blender space (poles on Z = the game's Y).
			vt.co = g2b(c) + Vector((vt.co.x * r, vt.co.y * r, vt.co.z * r * squash))
		self._finish({f for vt in verts for f in vt.link_faces}, key, True)

	def quad(self, key, pts, uvs=None, smooth=False):
		"""One quad of four game-space points (either winding: the normals are recalculated), with UVs."""
		face = self.bm.faces.new([self.bm.verts.new(g2b(p)) for p in pts])
		if uvs:
			for loop, uv in zip(face.loops, uvs):
				loop[self.uv].uv = uv
		self._finish([face], key, smooth)
		return face

	def prism(self, key, outline, depth, origin=(0.0, 0.0, 0.0), right=(1, 0, 0), up=(0, 1, 0), bevel=0.0, face_key=None):
		"""Extrudes a 2D outline (anticlockwise (u, v) points) by `depth` along right x up, from the plane
		through origin. bevel chamfers the front edge. face_key paints the front face another material."""
		bm = self.bm
		o, r, u = Vector(origin), Vector(right).normalized(), Vector(up).normalized()
		n = r.cross(u)
		m = len(outline)

		def ring(pts, z):
			return [bm.verts.new(g2b(o + r * p[0] + u * p[1] + n * z)) for p in pts]

		back = ring(outline, 0.0)
		faces = [bm.faces.new(list(reversed(back)))]
		if bevel > 0.0:
			mid = ring(outline, depth - bevel)
			front = ring(inset(outline, bevel), depth)
			loops = [(back, mid), (mid, front)]
		else:
			front = ring(outline, depth)
			loops = [(back, front)]
		for a, b in loops:
			for i in range(m):
				j = (i + 1) % m
				faces.append(bm.faces.new((a[i], a[j], b[j], b[i])))
		cap = bm.faces.new(front)
		self._finish(faces, key, False)
		self._finish([cap], face_key or key, False)

	def sheet(self, grid, keys, thick, smooth=True):
		"""A sheet of cloth with a thickness: grid[i][j] are its top points (i across, j along), keys[i] the
		material of column i. Closed all round, so it shows from above and from below."""
		bm = self.bm
		ni, nj = len(grid), len(grid[0])
		top = [[bm.verts.new(g2b(p)) for p in col] for col in grid]
		bot = [[bm.verts.new(g2b((p[0], p[1] - thick, p[2]))) for p in col] for col in grid]
		for i in range(ni - 1):
			faces = []
			for j in range(nj - 1):
				faces.append(bm.faces.new((top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1])))
				faces.append(bm.faces.new((bot[i][j], bot[i][j + 1], bot[i + 1][j + 1], bot[i + 1][j])))
			for j in (0, nj - 1):
				faces.append(bm.faces.new((top[i][j], top[i + 1][j], bot[i + 1][j], bot[i][j])))
			self._finish(faces, keys[i], smooth)
		for i, key in ((0, keys[0]), (ni - 1, keys[-1])):
			self._finish([bm.faces.new((top[i][j], top[i][j + 1], bot[i][j + 1], bot[i][j])) for j in range(nj - 1)], key, smooth)

	def text(self, key, body, c, cap, depth, max_w=0.0, bold=0.0, right=(1, 0, 0), up=(0, 1, 0)):
		"""Raised lettering centred on c, `cap` tall capitals standing `depth` proud along right x up, in
		Blender's own font. max_w squeezes a line that would run wider. Returns the line's width."""
		curve = bpy.data.curves.new("hs_text", "FONT")
		curve.body = body
		curve.align_x = "CENTER"
		curve.size = 1.0
		curve.space_character = 1.12
		curve.resolution_u = 2
		curve.offset = bold
		curve.extrude = 0.5
		obj = bpy.data.objects.new("hs_text", curve)
		mesh = obj.to_mesh()  # a curve's own mesh: no scene, no dependency graph
		xs = [v.co.x for v in mesh.vertices]
		ys = [v.co.y for v in mesh.vertices]
		k = cap / (max(ys) - min(ys))
		kx = k
		width = (max(xs) - min(xs)) * k
		if max_w > 0.0 and width > max_w:
			kx = k * max_w / width
			width = max_w
		mx, my = (max(xs) + min(xs)) / 2.0, (max(ys) + min(ys)) / 2.0
		o, r, u = Vector(c), Vector(right).normalized(), Vector(up).normalized()
		n = r.cross(u)
		bm = self.bm
		old_v, old_f = set(bm.verts), set(bm.faces)
		bm.from_mesh(mesh)
		for v in [v for v in bm.verts if v not in old_v]:
			v.co = g2b(o + r * ((v.co.x - mx) * kx) + u * ((v.co.y - my) * k) + n * ((v.co.z + 0.5) * depth))
		self._finish([f for f in bm.faces if f not in old_f], key, False)
		obj.to_mesh_clear()
		bpy.data.objects.remove(obj)
		bpy.data.curves.remove(curve)
		return width

	def crest(self, c, w, normal=(0, 0, 1), right=(1, 0, 0), up=(0, 1, 0), field="jade", metal="brass", depth=None):
		"""The bank's crest, proud of a face at c: a brass shield with an enamel field, a coin over a
		chevron (High Street Savings: fictional, no real mark). w is the shield's width; it is 1.2 w tall."""
		d = depth or w * 0.07
		o = Vector(c)
		nv = Vector(normal).normalized()
		shield = [(x * w, y * w) for x, y in shield_outline()]
		self.prism(metal, shield, d, origin=o, right=right, up=up, bevel=d * 0.4)
		inner = inset(shield, w * 0.075)
		self.prism(field, inner, d * 0.35, origin=o + nv * d, right=right, up=up, bevel=d * 0.12)
		top = o + nv * (d * 1.35)
		# The coin: a rimmed disc in the shield's upper half.
		coin = [(0.2 * w * math.cos(2 * math.pi * i / 16), 0.2 * w + 0.2 * w * math.sin(2 * math.pi * i / 16)) for i in range(16)]
		self.prism(metal, coin, d * 0.55, origin=top, right=right, up=up, bevel=d * 0.25)
		# The chevron under it.
		t = 0.085 * w
		chev = [(-0.27 * w, -0.14 * w), (0.0, -0.36 * w), (0.27 * w, -0.14 * w), (0.27 * w, -0.14 * w + t * 1.5), (0.0, -0.36 * w + t * 1.5), (-0.27 * w, -0.14 * w + t * 1.5)]
		self.prism(metal, chev, d * 0.4, origin=top, right=right, up=up, bevel=d * 0.15)

	def scale(self, k):
		"""Scales everything built so far about the origin (a piece drawn small, then made chunky)."""
		for v in self.bm.verts:
			v.co *= k

	def to_object(self, scene):
		bm = self.bm
		bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
		for e in bm.edges:
			if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > SHARP:
				e.smooth = False
		bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
		mesh = bpy.data.meshes.new(self.name)
		bm.to_mesh(mesh)
		tris = sum(len(f.verts) - 2 for f in bm.faces)
		bm.free()
		for key in self.keys:
			mesh.materials.append(material(key, self.palette))
		mesh.validate()
		mesh.update()
		obj = bpy.data.objects.new(self.name, mesh)
		scene.collection.objects.link(obj)
		return obj, tris


def shield_outline(n=7):
	"""A heater shield in a unit width: flat top with nipped corners, sides sweeping to a point. Anticlockwise,
	centred on the origin, 1.2 tall."""
	right = [(0.5, 0.6), (0.5, 0.52)] + bezier((0.5, 0.52), (0.5, 0.05), (0.36, -0.36), (0.0, -0.6), n)[1:]
	left = [(-x, y) for x, y in reversed(right[:-1])]
	return list(reversed(right + left))  # from the point, up the right side, over the top: anticlockwise


def inset(outline, d):
	"""An anticlockwise outline moved inwards by d (mitred at each corner, capped on sharp ones)."""
	m = len(outline)
	out = []
	for i in range(m):
		p0, p1, p2 = Vector(outline[i - 1]), Vector(outline[i]), Vector(outline[(i + 1) % m])
		e0, e1 = (p1 - p0), (p2 - p1)
		if e0.length < 1e-9 or e1.length < 1e-9:
			out.append(tuple(p1))
			continue
		n0 = Vector((-e0.y, e0.x)).normalized()
		n1 = Vector((-e1.y, e1.x)).normalized()
		b = n0 + n1
		if b.length < 1e-6:
			out.append(tuple(p1 + n0 * d))
			continue
		b.normalize()
		out.append(tuple(p1 + b * min(d / max(b.dot(n0), 0.35), d * 2.5)))
	return out


# --- Export and previews ---------------------------------------------------------------------------

def new_scene(name):
	scene = bpy.data.scenes.new(name)
	if bpy.context.window is not None:
		bpy.context.window.scene = scene
	return scene


def export(scene, name, obj, tris, palette=None):
	"""Writes assets/models/high_street/<name>.glb and art/high_street/<name>.blend."""
	out_glb = os.path.join(REPO, "assets", "models", "high_street", name + ".glb")
	out_blend = os.path.join(REPO, "art", "high_street", name + ".blend")
	dims = obj.dimensions
	print("TRIANGLES %d  SIZE %.2f x %.2f x %.2f (x, depth, height)  MATERIALS %s" % (tris, dims.x, dims.y, dims.z, ",".join(palette or PALETTE)))
	os.makedirs(os.path.dirname(out_glb), exist_ok=True)
	with bpy.context.temp_override(scene=scene):
		bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB", use_selection=False, use_active_scene=True, export_apply=True, export_yup=True)
	print("EXPORTED", out_glb)
	os.makedirs(os.path.dirname(out_blend), exist_ok=True)
	bpy.ops.wm.save_as_mainfile(filepath=out_blend, copy=True)
	print("SAVED", out_blend)


def render_previews(scene, prefix, views, size=(720, 960), wall_z=-0.25, wall="#B9CDB4", sun_energy=2.6, world_energy=0.55, half=6.0, height=6.0, floor_y=0.0, wall_x=None):
	"""EEVEE stills after the export and the save (the camera, sun and backdrop never reach the GLB):
	a pavement and the frontage's wall behind, the street's dusk for a sky. views: (camera, target, lens)
	in game space."""
	try:
		scene.render.engine = "BLENDER_EEVEE"
	except TypeError:
		scene.render.engine = "BLENDER_EEVEE_NEXT"
	scene.render.resolution_x, scene.render.resolution_y = size
	scene.render.image_settings.file_format = "PNG"
	world = bpy.data.worlds.new("PreviewWorld")
	world.use_nodes = True
	bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
	bg.inputs[0].default_value = srgb("#7C5B73")  # the street's dusk plum
	bg.inputs[1].default_value = world_energy
	scene.world = world
	sun_data = bpy.data.lights.new("PreviewSun", "SUN")
	sun_data.energy = sun_energy
	sun_data.color = srgb("#FFE6C2")[:3]
	sun = bpy.data.objects.new("PreviewSun", sun_data)
	sun.rotation_euler = (math.radians(52.0), 0.0, math.radians(35.0 if wall_x is None else 125.0))
	scene.collection.objects.link(sun)
	back = bmesh.new()
	for quad in ([(-half, floor_y, wall_z), (half, floor_y, wall_z), (half, floor_y, 8), (-half, floor_y, 8)], [(-half, floor_y, wall_z), (half, floor_y, wall_z), (half, floor_y + height, wall_z), (-half, floor_y + height, wall_z)]):
		back.faces.new([back.verts.new(g2b(p)) for p in quad])
	if wall_x is not None:  # a wall across x instead (the yard's: the piece stands out along +x)
		back.clear()
		for quad in ([(wall_x, floor_y, -half), (wall_x, floor_y, half), (12, floor_y, half), (12, floor_y, -half)], [(wall_x, floor_y, -half), (wall_x, floor_y, half), (wall_x, floor_y + height, half), (wall_x, floor_y + height, -half)]):
			back.faces.new([back.verts.new(g2b(p)) for p in quad])
	bmesh.ops.recalc_face_normals(back, faces=back.faces[:])
	mesh = bpy.data.meshes.new("PreviewBackdrop")
	back.to_mesh(mesh)
	back.free()
	mat = bpy.data.materials.new("PreviewWall")
	mat.use_nodes = True
	next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = srgb(wall)
	mesh.materials.append(mat)
	scene.collection.objects.link(bpy.data.objects.new("PreviewBackdrop", mesh))
	cam_data = bpy.data.cameras.new("PreviewCam")
	cam = bpy.data.objects.new("PreviewCam", cam_data)
	scene.collection.objects.link(cam)
	scene.camera = cam
	cam.rotation_mode = "QUATERNION"
	for i, (at, target, lens) in enumerate(views):
		cam.location = g2b(at)
		cam.rotation_quaternion = (g2b(target) - g2b(at)).normalized().to_track_quat("-Z", "Y")
		cam_data.lens = lens
		scene.render.filepath = "%s_%d.png" % (prefix, i + 1)
		bpy.ops.render.render(write_still=True)
		print("PREVIEW", scene.render.filepath)


def preview_prefix(argv):
	args = argv[argv.index("--") + 1:] if "--" in argv else []
	return next((a.split("=", 1)[1] for a in args if a.startswith("--preview=")), "")
