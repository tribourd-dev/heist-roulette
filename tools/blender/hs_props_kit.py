"""Shared helpers for High Street's painted props (#707-#713, #717): a hand-painted
swatch atlas and a few chunky mesh primitives whose UVs land in it, so a whole
set of props draws with ONE material ("UVs move, materials stay": the art bible).

Everything is authored in the GAME's space (Godot: +Y up, +Z the prop's front,
the origin on the floor in the footprint's middle) and converted at the Blender
boundary by B() (Blender is Z-up; the glTF exporter maps it back).

The atlas (hs_props_paint.png, 1024 x 1024, 8 x 4 swatches): each swatch is one
palette material painted with hs_paint, dark and cool at the bottom, light and
warm at the top, with its own character (leather creases, wood grain, marble
veins, a brass streak). A primitive maps its faces into its swatch by HEIGHT (v)
so every part carries a painted gradient, as if lit from above and grounded in
shadow, and wanders across the swatch (u) so no two faces look stamped.
A second small picture (hs_props_paint_orm.png) carries each swatch's roughness
(G) and metallic (B) as flat steps.

Normals: flat faces stay flat; faces marked smooth get area-weighted normals, so
a bevelled box reads as a soft-edged solid, not a pillow.
"""
import math

import bmesh
import numpy as np
from mathutils import Matrix, Vector

from hs_paint import Sheet, fbm, smooth, srgb

COLS = 8
ROWS = 4
PAD_U = 0.10  # of a swatch, kept clear at each side (mipmaps bleed)
PAD_V = 0.05

# name: (index, base, alt, roughness, metallic, style)
SWATCH = {
	"leather": (0, "#9A2F25", "#B23A2C", 0.45, 0.0, "leather"),  # oxblood, a notch up
	"leather_dark": (1, "#5E1C17", "#72231C", 0.5, 0.0, "leather"),
	"velvet_plum": (2, "#7A4A78", "#8C5A8A", 0.85, 0.0, "velvet"),
	"velvet_jade": (3, "#2A8468", "#35987A", 0.85, 0.0, "velvet"),
	"walnut": (4, "#7A4826", "#8E572E", 0.5, 0.0, "wood"),
	"walnut_dark": (5, "#4A2A16", "#5A341C", 0.55, 0.0, "wood"),
	"brass": (6, "#D9A441", "#E8BA58", 0.35, 0.55, "brass"),
	"marble_cream": (7, "#EADBB4", "#F4E9CB", 0.35, 0.0, "marble"),
	"marble_green": (8, "#2F7A62", "#3C9173", 0.35, 0.0, "marble"),
	"ceramic_jade": (9, "#1F8A6E", "#2CA383", 0.3, 0.0, "enamel"),
	"soil": (10, "#3A2618", "#4A3220", 0.9, 0.0, "plain"),
	"leaf": (11, "#2E9A45", "#52B84E", 0.55, 0.0, "leaf"),
	"leaf_dark": (12, "#1C6E38", "#2A8644", 0.6, 0.0, "leaf"),
	"trunk": (13, "#6E4A2A", "#84593A", 0.8, 0.0, "bark"),
	"enamel_coral": (14, "#D2503C", "#E0654C", 0.3, 0.0, "enamel"),
	"enamel_cream": (15, "#EFE2BE", "#F7EDD2", 0.3, 0.0, "enamel"),
	"steel": (16, "#9AA4AC", "#B4BEC6", 0.35, 0.6, "brass"),
	"rubber": (17, "#1E1C1C", "#2A2726", 0.7, 0.0, "plain"),
	"glass_dark": (18, "#16302C", "#1F4039", 0.15, 0.0, "enamel"),
	"iron_green": (19, "#17483C", "#1F5A4A", 0.5, 0.2, "enamel"),
	"cloth_coral": (20, "#E0705A", "#EC866C", 0.8, 0.0, "velvet"),
	"cloth_cream": (21, "#E6D6AE", "#F0E4C4", 0.8, 0.0, "velvet"),
	# the back rooms (round 4): appended, so the cells above are painted as they were
	"cardboard": (22, "#B88A52", "#C99A60", 0.85, 0.0, "plain"),
	"cash": (23, "#4F9A60", "#69B074", 0.7, 0.0, "plain"),
	"glass_pale": (24, "#BFE3DC", "#D8F2EC", 0.12, 0.0, "enamel"),
	"amber": (25, "#C9772A", "#E0933A", 0.2, 0.0, "enamel"),
}


def B(p) -> Vector:
	"""Game space (x, y up, z front) to Blender's Z-up scene."""
	return Vector((p[0], -p[2], p[1]))


def rot(axis: str, degrees: float) -> Matrix:
	"""A rotation about a GAME axis ('x', 'y' up, 'z' front), as a Blender-space matrix."""
	v = {"x": Vector((1, 0, 0)), "y": Vector((0, 0, 1)), "z": Vector((0, -1, 0))}[axis]
	return Matrix.Rotation(math.radians(degrees), 4, v)


def move(p) -> Matrix:
	return Matrix.Translation(B(p))


def tri_wave(x: float) -> float:
	return 1.0 - abs((x % 2.0) - 1.0)


def swatch_uv(name: str, fu: float, fv: float) -> tuple:
	i = SWATCH[name][0]
	c, r = i % COLS, i // COLS
	fu = min(1.0, max(0.0, fu))
	fv = min(1.0, max(0.0, fv))
	return ((c + PAD_U + fu * (1 - 2 * PAD_U)) / COLS, (r + PAD_V + fv * (1 - 2 * PAD_V)) / ROWS)


class Kit:
	"""One prop's mesh under construction."""

	def __init__(self, name: str) -> None:
		self.name = name
		self.bm = bmesh.new()
		self.uv = self.bm.loops.layers.uv.new("UVMap")

	# --- painting ---------------------------------------------------------------------------------
	def paint(self, faces, sw: str, grad=(0.15, 1.0), smooth_faces: bool = False, y_range=None) -> None:
		"""Maps `faces` into swatch `sw`: v by height over the faces' own span (or y_range, game metres),
		between grad[0] and grad[1]; a face looking down sinks to the swatch's foot."""
		faces = [f for f in faces if f.is_valid]
		if not faces:
			return
		zs = [v.co.z for f in faces for v in f.verts]
		z0, z1 = (min(zs), max(zs)) if y_range is None else y_range
		span = max(1e-5, z1 - z0)
		for f in faces:
			f.smooth = smooth_faces
			f.normal_update()
			down = f.normal.z < -0.6
			for loop in f.loops:
				co = loop.vert.co
				t = (co.z - z0) / span
				fv = grad[0] + (grad[1] - grad[0]) * t
				if down:
					fv = min(fv, grad[0] * 0.5)
				fu = tri_wave((co.x * 0.9 + co.y * 0.7 + co.z * 0.23) / 0.45)
				loop[self.uv].uv = swatch_uv(sw, fu, fv)

	# --- primitives -------------------------------------------------------------------------------
	def rbox(self, c, s, bevel: float, sw: str, segs: int = 1, soft: bool = False, xf: Matrix = None, grad=(0.15, 1.0),
			y_range=None) -> list:
		"""A box, centre c and size s (game x, y, z), its edges bevelled; `soft` shades it as one rounded solid.
		xf: an extra Blender-space matrix applied about the box's centre before it is moved to c."""
		made = bmesh.ops.create_cube(self.bm, size=1.0)
		verts = made["verts"]
		for v in verts:
			v.co = Vector((v.co.x * s[0], v.co.y * s[2], v.co.z * s[1]))
		if bevel > 0.0:
			edges = list({e for v in verts for e in v.link_edges})
			res = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, offset_type="OFFSET", segments=segs, profile=0.5,
				affect="EDGES", clamp_overlap=True)
			verts = res["verts"]
		faces = list({f for v in verts if v.is_valid for f in v.link_faces})
		all_verts = list({v for f in faces for v in f.verts})
		m = move(c) @ (xf if xf is not None else Matrix.Identity(4))
		for v in all_verts:
			v.co = m @ v.co
		self.paint(faces, sw, grad, soft, y_range)
		return faces

	def lathe(self, prof, sw: str, sides: int = 12, c=(0.0, 0.0, 0.0), scale=(1.0, 1.0), xf: Matrix = None, grad=(0.15, 1.0),
			cap_bottom: bool = True, cap_top: bool = True, soft: bool = True, y_range=None, turn: float = 0.0) -> list:
		"""A turned solid: prof is [(radius, height)...] from the bottom up, about the vertical through c;
		scale squashes it in x and z. xf: a Blender-space matrix applied about c (a pig's barrel lies down)."""
		rings = []
		for r, y in prof:
			if r <= 1e-6:
				rings.append([self.bm.verts.new(Vector((0.0, 0.0, y)))])
			else:
				ring = []
				for i in range(sides):
					a = 2 * math.pi * (i + turn) / sides
					ring.append(self.bm.verts.new(B((r * math.cos(a) * scale[0], y, r * math.sin(a) * scale[1]))))
				rings.append(ring)
		faces = []
		for a, b in zip(rings[:-1], rings[1:]):
			for i in range(sides):
				j = (i + 1) % sides
				if len(a) == 1 and len(b) == 1:
					continue
				if len(a) == 1:
					faces.append(self.bm.faces.new([a[0], b[j], b[i]]))
				elif len(b) == 1:
					faces.append(self.bm.faces.new([a[i], a[j], b[0]]))
				else:
					faces.append(self.bm.faces.new([a[i], a[j], b[j], b[i]]))
		if cap_bottom and len(rings[0]) > 1:
			faces.append(self.bm.faces.new(rings[0]))
		if cap_top and len(rings[-1]) > 1:
			faces.append(self.bm.faces.new(list(reversed(rings[-1]))))
		bmesh.ops.recalc_face_normals(self.bm, faces=faces)
		m = move(c) @ (xf if xf is not None else Matrix.Identity(4))
		for v in {v for ring in rings for v in ring}:
			v.co = m @ v.co
		self.paint(faces, sw, grad, soft, y_range)
		return faces

	def tube(self, pts, r, sw: str, sides: int = 6, grad=(0.15, 1.0), caps: bool = True, soft: bool = True, along: bool = False,
			y_range=None) -> list:
		"""A tube through game-space points; r is one radius or one per point. along: the gradient runs along
		the tube (a handle), not up it."""
		p = [B(q) for q in pts]
		radii = r if isinstance(r, (list, tuple)) else [r] * len(p)
		tangents = []
		for i in range(len(p)):
			a = p[max(0, i - 1)]
			b = p[min(len(p) - 1, i + 1)]
			tangents.append((b - a).normalized())
		up = Vector((0, 0, 1)) if abs(tangents[0].z) < 0.9 else Vector((1, 0, 0))
		n = tangents[0].cross(up).normalized()
		rings = []
		for i, q in enumerate(p):
			t = tangents[i]
			n = (n - t * n.dot(t)).normalized()  # carry the frame along
			bnorm = t.cross(n)
			rings.append([self.bm.verts.new(q + (n * math.cos(2 * math.pi * k / sides) + bnorm * math.sin(2 * math.pi * k / sides)) * radii[i])
				for k in range(sides)])
		faces = []
		for a, b in zip(rings[:-1], rings[1:]):
			for i in range(sides):
				j = (i + 1) % sides
				faces.append(self.bm.faces.new([a[i], a[j], b[j], b[i]]))
		if caps:
			faces.append(self.bm.faces.new(rings[0]))
			faces.append(self.bm.faces.new(list(reversed(rings[-1]))))
		bmesh.ops.recalc_face_normals(self.bm, faces=faces)
		self.paint(faces, sw, grad, soft, y_range)
		if along:
			total = len(rings) - 1
			index = {v: i for i, ring in enumerate(rings) for v in ring}
			for f in faces:
				for loop in f.loops:
					t = index[loop.vert] / max(1, total)
					fu = tri_wave(loop.vert.co.x * 3.1 + loop.vert.co.y * 2.3)
					loop[self.uv].uv = swatch_uv(sw, fu, grad[0] + (grad[1] - grad[0]) * t)
		return faces

	def blade(self, spine, widths, sw: str, fold: float = 0.3, two_sided: bool = True, side=None) -> list:
		"""A leaf: a folded strip along game-space `spine` points, `widths` wide at each; u runs across the
		leaf (the midrib at 0.5), v from the stalk to the tip. side: the across direction (game space)."""
		p = [B(q) for q in spine]
		faces = []
		rows = []
		for i, q in enumerate(p):
			t = (p[min(len(p) - 1, i + 1)] - p[max(0, i - 1)]).normalized()
			across = B(side) if side is not None else t.cross(Vector((0, 0, 1)))
			across = (across - t * across.dot(t)).normalized()
			lift = t.cross(across).normalized()
			if lift.z < 0:
				lift = -lift
			w = widths[i] / 2.0
			rows.append((q + across * w + lift * w * fold, q, q - across * w + lift * w * fold))
		made = [[self.bm.verts.new(v) for v in row] for row in rows]
		for i in range(len(made) - 1):
			a, b = made[i], made[i + 1]
			t0 = i / (len(made) - 1)
			t1 = (i + 1) / (len(made) - 1)
			for k, (u0, u1) in enumerate(((0.0, 0.5), (0.5, 1.0))):
				quad = [a[k], a[k + 1], b[k + 1], b[k]]
				uvs = [(u0, t0), (u1, t0), (u1, t1), (u0, t1)]
				sides_ = [(quad, uvs)]
				if two_sided:
					back = [self.bm.verts.new(v.co) for v in reversed(quad)]
					sides_.append((back, list(reversed(uvs))))
				for vs, uv in sides_:
					f = self.bm.faces.new(vs)
					f.smooth = True
					for loop, (fu, fv) in zip(f.loops, uv):
						loop[self.uv].uv = swatch_uv(sw, fu, fv)
					faces.append(f)
		return faces

	def quad(self, a, b, c, d, uvs) -> None:
		"""A flat quad through game points a-b-c-d (counter-clockwise seen from its front) with raw UVs."""
		f = self.bm.faces.new([self.bm.verts.new(B(q)) for q in (a, b, c, d)])
		f.smooth = False
		for loop, uv in zip(f.loops, uvs):
			loop[self.uv].uv = uv

	# --- finishing --------------------------------------------------------------------------------
	def bounds(self) -> tuple:
		"""(min, max) in game space."""
		xs = [v.co.x for v in self.bm.verts]
		ys = [v.co.z for v in self.bm.verts]
		zs = [-v.co.y for v in self.bm.verts]
		return (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))

	def triangles(self) -> int:
		return sum(len(f.verts) - 2 for f in self.bm.faces)

	def to_mesh(self, bpy, mesh_name: str, material):
		"""The finished mesh with its weighted normals."""
		bmesh.ops.triangulate(self.bm, faces=self.bm.faces[:])
		self.bm.normal_update()
		self.bm.verts.index_update()
		# area-weighted vertex normals over the smooth faces; flat faces keep their own
		weighted = {}
		for v in self.bm.verts:
			n = Vector((0, 0, 0))
			for f in v.link_faces:
				if f.smooth:
					n += f.normal * f.calc_area()
			weighted[v.index] = n.normalized() if n.length > 1e-9 else None
		mesh = bpy.data.meshes.new(mesh_name)
		self.bm.to_mesh(mesh)
		normals = []
		for poly in mesh.polygons:
			for li in poly.loop_indices:
				vi = mesh.loops[li].vertex_index
				w = weighted.get(vi)
				normals.append(tuple(w) if poly.use_smooth and w is not None else tuple(poly.normal))
		for poly in mesh.polygons:
			poly.use_smooth = True  # custom normals carry the flat faces too
		mesh.normals_split_custom_set(normals)
		mesh.materials.append(material)
		self.bm.free()
		return mesh


# --- The atlas ---------------------------------------------------------------------------------------

def paint_atlas(size: int = 1024, seed: int = 211) -> tuple:
	"""Returns (albedo Sheet, orm rgb array): every swatch painted, and its roughness / metallic steps."""
	s = Sheet(1.0, seed, size, size, 1.0)
	orm = np.ones((size, size, 3), np.float32)
	s.img[:] = srgb("#3A332C")
	for name, (i, base, alt, rough, metal, style) in SWATCH.items():
		c, r = i % COLS, i // COLS
		x0, y0 = c / COLS, r / ROWS
		m = (s.X >= x0) & (s.X < x0 + 1.0 / COLS) & (s.Y >= y0) & (s.Y < y0 + 1.0 / ROWS)
		lu = np.clip((s.X - x0) * COLS, 0, 1)
		lv = np.clip((s.Y - y0) * ROWS, 0, 1)
		s.fill(m, s.painted(base, alt, blotch=0.07, amount=0.07, stroke=0.05, along="y"))
		# grounded in a cool shadow, lifted to a warm light
		s.shade(np.where(m, -0.46 * smooth(0.5, 0.0, lv) + 0.14 * smooth(0.72, 1.0, lv), 0.0))
		if style == "leather":
			sheen = np.exp(-((lv - 0.82) / 0.07) ** 2) * (0.6 + 0.4 * fbm(size, size, 3, 40, s._seed(), 2))
			s.shade(np.where(m, 0.30 * sheen, 0.0))
			crease = 1 - smooth(0.0, 0.012, np.abs(fbm(size, size, 30, 30, s._seed(), 3) - 0.5))
			s.shade(np.where(m, -0.16 * crease, 0.0))
		elif style == "velvet":
			nap = fbm(size, size, 60, 24, s._seed(), 2)
			s.shade(np.where(m, (nap - 0.5) * 0.14 + 0.10 * smooth(0.9, 1.0, lv), 0.0))
		elif style == "wood":
			grain = fbm(size, size, 6, 160, s._seed(), 3)
			s.shade(np.where(m, (grain - 0.5) * 0.36, 0.0))
			s.shade(np.where(m, 0.16 * np.exp(-((lv - 0.86) / 0.05) ** 2), 0.0))
		elif style == "bark":
			ringed = np.sin(lv * math.pi * 2 * 9 + 2.0 * fbm(size, size, 20, 20, s._seed(), 2))
			s.shade(np.where(m, 0.16 * ringed, 0.0))
		elif style == "brass":
			streak = np.exp(-((lv - 0.74) / 0.07) ** 2) * (0.7 + 0.3 * fbm(size, size, 2, 30, s._seed(), 2))
			s.shade(np.where(m, 0.62 * streak - 0.16 * smooth(0.9, 1.0, lv), 0.0))
			s.shade(np.where(m, 0.14 * np.exp(-((lv - 0.2) / 0.06) ** 2), 0.0))  # the floor's bounce
		elif style == "marble":
			vein = fbm(size, size, 14, 14, s._seed(), 4)
			line = (1 - smooth(0.004, 0.022, np.abs(vein - 0.5)))
			s.shade(np.where(m, -0.30 * line, 0.0))
			s.shade(np.where(m, 0.18 * np.exp(-((lv - 0.88) / 0.06) ** 2), 0.0))
		elif style == "enamel":
			gloss = np.exp(-(((lv - 0.84) + (lu - 0.5) * 0.12) / 0.045) ** 2)
			s.shade(np.where(m, 0.42 * gloss, 0.0))
			s.shade(np.where(m, 0.10 * np.exp(-((lv - 0.16) / 0.05) ** 2), 0.0))
		elif style == "leaf":
			rib = np.exp(-((lu - 0.5) / 0.035) ** 2)
			veins = np.exp(-((np.mod(lv * 9 + np.abs(lu - 0.5) * 5, 1.0) - 0.5) / 0.09) ** 2)
			s.shade(np.where(m, 0.34 * rib + 0.10 * veins - 0.20 * smooth(0.25, 0.5, np.abs(lu - 0.5)), 0.0))
			s.shade(np.where(m, 0.22 * smooth(0.5, 1.0, lv), 0.0))  # the tip catches the light
		orm[m] = (1.0, rough, metal)
	return s, orm
