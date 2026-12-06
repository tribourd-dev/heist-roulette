"""High Street's wall kit (#684): the pieces every wall face is dressed with and
the painted sheets they wear, built in Blender 5.x (bpy), headless:

    D:/blender/blender.exe -b --python tools/blender/build_hs_walls.py [-- --preview=PREFIX]

Repeatable: it empties its own scene, paints every sheet (hs_wall_sheets.py, with
hs_paint.py) into assets/textures/high_street/, models every piece, saves
art/high_street/hs_walls.blend and exports assets/models/high_street/hs_walls.glb
(geometry and UVs only: the game's HSWalls gives each piece its sheet, so one
picture serves every wall of a style). With --preview=PREFIX it then lays the kit
out as short runs of wall and renders PREFIX_interior.png, PREFIX_facade.png and
PREFIX_close.png.

A piece is written in the GAME's space (Godot: +Y up): x runs along the wall, y
up it, z out of its face into the room (z = 0 is the wall's face), and converted
at the Blender boundary by to_blender(). One mesh per piece, named wall__<piece>:

| Piece | What | Stretch |
|---|---|---|
| seg_interior | the room side's profile, 1 m: skirting, wainscot, dado rail, wall, picture rail, frieze, stepped cornice | x to the run; u x the panels in it |
| bay_panel | a raised wainscot panel (public and vault walls), 1 m | one per panel |
| corner_interior | the profile mitred round an outside corner | none |
| seg_facade_ground / corner_ | the street face's ground storey, 3.7 m: plinth, face, band, frieze, belt course | as seg_interior |
| seg_facade_upper / corner_ | the upper storey: face and crown cornice | u x the windows (2 m each) |
| bay_window | a window's stone surround, keystone and sill, 2 m | one per window |
| seg_parapet / corner_ | the parapet's street face and its coping, 1.25 m | as seg_interior |
| pilaster | the hall's fluted pilaster, base and capital, 0.56 x 3.5 x 0.15 | none |
| pier | the façade's faience pier, 0.56 x 3.42 x 0.13 | none |
| jamb | a door casing's upright with a plinth block, 0.16 x 3.5 x 0.15 (x from the opening's edge) | none (mirrored for the other side) |
| head | the beam over a doorway, 2.75..3.5 m, through the wall (z -0.28..0.28 about its centre line) | x to the opening |
| key | the keystone on the head | none |
| sconce_body, sconce_glow | a brass wall lamp and its globe (the globe takes an emissive material) | none |

UVs: v = y / the sheet's height; u = x / 4 for the pieces on a wall sheet (the
game multiplies u by the panels in the run), and the uprights map into the trim
sheet's strips (hs_wall_sheets.trim). Triangles are reported on exit and recorded
in docs/ASSET_MANIFEST.md.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hs_paint  # noqa: E402
import hs_wall_sheets as sheets  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_GLB = os.path.join(REPO, "assets", "models", "high_street", "hs_walls.glb")
OUT_BLEND = os.path.join(REPO, "art", "high_street", "hs_walls.blend")
TEX_DIR = os.path.join(REPO, "assets", "textures", "high_street")

H_IN = sheets.H_IN
H_OUT = sheets.H_OUT
H_PARAPET = sheets.H_PARAPET
TRIM_M = 2.0  # the trim sheet's length (m)

# The profiles: (height, how far the surface stands off the wall's face), floor to top.
INTERIOR = [(0.0, 0.055), (0.165, 0.055), (0.19, 0.03), (0.98, 0.03), (0.985, 0.055), (1.005, 0.07), (1.055, 0.07),
	(1.075, 0.055), (1.08, 0.012), (2.92, 0.012), (2.925, 0.04), (2.965, 0.04), (2.97, 0.012), (3.22, 0.012),
	(3.24, 0.05), (3.30, 0.05), (3.32, 0.085), (3.40, 0.085), (3.44, 0.125), (3.50, 0.125), (3.50, 0.0)]
FACADE_GROUND = [(0.0, 0.09), (0.555, 0.09), (0.60, 0.03), (3.05, 0.03), (3.06, 0.06), (3.14, 0.06), (3.15, 0.03),
	(3.42, 0.03), (3.45, 0.10), (3.52, 0.10), (3.55, 0.15), (3.70, 0.15), (3.70, 0.0)]
FACADE_UPPER = [(0.0, 0.03), (3.30, 0.03), (3.34, 0.08), (3.43, 0.08), (3.46, 0.12), (3.56, 0.12), (3.60, 0.20),
	(3.70, 0.20), (3.70, 0.0)]
# The parapet stands 0.05 m back from the wall's face; its coping laps over its top and down the back.
PARAPET = [(0.0, 0.03), (1.07, 0.03), (1.08, 0.06), (1.11, 0.06), (1.12, 0.09), (1.27, 0.09), (1.27, -0.27), (1.19, -0.27)]

# The wainscot's raised panel: its outer rectangle on the wainscot's face, the bevel, how far it stands proud.
PANEL = (0.10, 0.90, 0.27, 0.90)
PANEL_BEVEL = 0.022
PANEL_PROUD = 0.02
# The upper façade's window (centred on its 2 m bay): half width, sill height, height (hs_wall_sheets._windows).
WIN_HALF = 0.5
WIN_SILL = 0.85
WIN_H = 1.8

# Where each upright's strip starts on the trim sheet (m along it).
STRIP_PILASTER = 0.0
STRIP_PIER = 0.5
STRIP_CASING = 1.0  # the public casing; the staff, street and vault casings follow at +0.25 m each (the game shifts u)


def to_blender(v) -> Vector:
	"""Game space (y up, -z forward) to Blender's Z-up scene: (x, y, z) -> (x, -z, y)."""
	return Vector((v[0], -v[2], v[1]))


class Piece:
	"""One kit piece: quads in game space with their UVs."""

	def __init__(self, name: str, height: float) -> None:
		self.name = name
		self.h = height
		self.bm = bmesh.new()
		self.uv = self.bm.loops.layers.uv.new("UVMap")
		self.flat_uv = None  # set: every face takes this one UV (a flat colour off the sheet)

	def quad(self, pts, uvs) -> None:
		"""A face through pts (game space, counter-clockwise seen from outside) with one UV per corner."""
		verts = [self.bm.verts.new(to_blender(p)) for p in pts]
		face = self.bm.faces.new(verts)
		for loop, uv in zip(face.loops, uvs):
			loop[self.uv].uv = uv if self.flat_uv is None else self.flat_uv

	def v(self, y: float) -> float:
		return min(0.999, max(0.001, y / self.h))

	def extrude(self, profile, x0: float = 0.0, x1: float = 1.0) -> None:
		"""The profile drawn out along x; u = x / 4 (a quarter of the sheet per metre)."""
		for (ya, za), (yb, zb) in zip(profile[:-1], profile[1:]):
			self.quad([(x0, ya, za), (x1, ya, za), (x1, yb, zb), (x0, yb, zb)],
				[(x0 * 0.25, self.v(ya)), (x1 * 0.25, self.v(ya)), (x1 * 0.25, self.v(yb)), (x0 * 0.25, self.v(yb))])

	def corner(self, profile) -> None:
		"""The profile mitred round an outside corner at the origin: the two walls' faces run back along -x
		(facing +z) and along -z (facing +x), and the corner fills the square between their ends."""
		for (ya, da), (yb, db) in zip(profile[:-1], profile[1:]):
			da = max(da, 0.0)
			db = max(db, 0.0)
			ua0, ua1, ua2 = 0.0, da * 0.25, da * 0.5
			ub0, ub1, ub2 = 0.0, db * 0.25, db * 0.5
			self.quad([(0, ya, da), (da, ya, da), (db, yb, db), (0, yb, db)],
				[(ua0, self.v(ya)), (ua1, self.v(ya)), (ub1, self.v(yb)), (ub0, self.v(yb))])
			self.quad([(da, ya, da), (da, ya, 0), (db, yb, 0), (db, yb, db)],
				[(ua1, self.v(ya)), (ua2, self.v(ya)), (ub2, self.v(yb)), (ub1, self.v(yb))])

	def block(self, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, u_of, bevel: float = 0.0,
			back: bool = False, bottom: bool = True, top: bool = True) -> None:
		"""A box standing off the wall from z0 to z1 (no back unless asked), its vertical front edges chamfered by
		`bevel`. u_of(x, z) gives u for a point; v is its height."""
		b = bevel
		def q(pts):
			self.quad(pts, [(u_of(p[0], p[2]), self.v(p[1])) for p in pts])
		q([(x0 + b, y0, z1), (x1 - b, y0, z1), (x1 - b, y1, z1), (x0 + b, y1, z1)])  # front
		if b > 0:
			q([(x0, y0, z1 - b), (x0 + b, y0, z1), (x0 + b, y1, z1), (x0, y1, z1 - b)])
			q([(x1 - b, y0, z1), (x1, y0, z1 - b), (x1, y1, z1 - b), (x1 - b, y1, z1)])
		q([(x0, y0, z0), (x0, y0, z1 - b), (x0, y1, z1 - b), (x0, y1, z0)])  # left
		q([(x1, y0, z1 - b), (x1, y0, z0), (x1, y1, z0), (x1, y1, z1 - b)])  # right
		ring_top = [(x0, y1, z0), (x0, y1, z1 - b), (x0 + b, y1, z1), (x1 - b, y1, z1), (x1, y1, z1 - b), (x1, y1, z0)]
		if b <= 0:
			ring_top = [(x0, y1, z0), (x0, y1, z1), (x1, y1, z1), (x1, y1, z0)]
		if top:
			pts = [ring_top[i] for i in ([1, 2, 3, 4, 5, 0] if b > 0 else [1, 2, 3, 0])]
			self.quad(pts, [(u_of(p[0], p[2]), self.v(p[1])) for p in pts])
		if bottom:
			pts = [(p[0], y0, p[2]) for p in reversed(ring_top)]
			self.quad(pts, [(u_of(p[0], p[2]), self.v(p[1])) for p in pts])
		if back:
			q([(x1, y0, z0), (x0, y0, z0), (x0, y1, z0), (x1, y1, z0)])

	def frustum(self, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, inset: float, u_of) -> None:
		"""A raised panel: its foot the rectangle on z0, its face `inset` smaller on z1, four bevels between."""
		def q(pts):
			self.quad(pts, [(u_of(p[0], p[2]), self.v(p[1])) for p in pts])
		i = inset
		q([(x0 + i, y0 + i, z1), (x1 - i, y0 + i, z1), (x1 - i, y1 - i, z1), (x0 + i, y1 - i, z1)])
		q([(x0, y0, z0), (x1, y0, z0), (x1 - i, y0 + i, z1), (x0 + i, y0 + i, z1)])
		q([(x1, y0, z0), (x1, y1, z0), (x1 - i, y1 - i, z1), (x1 - i, y0 + i, z1)])
		q([(x1, y1, z0), (x0, y1, z0), (x0 + i, y1 - i, z1), (x1 - i, y1 - i, z1)])
		q([(x0, y1, z0), (x0, y0, z0), (x0 + i, y0 + i, z1), (x0 + i, y1 - i, z1)])

	def finish(self, material) -> bpy.types.Object:
		# every face keeps its own corners: flat, chunky shading
		mesh = bpy.data.meshes.new("wall__" + self.name)
		self.bm.to_mesh(mesh)
		self.bm.free()
		mesh.materials.append(material)
		obj = bpy.data.objects.new(mesh.name, mesh)
		return obj


def wall_u(x: float, _z: float) -> float:
	return x * 0.25


def strip_u(strip: float, width: float, x0: float, x1: float, depth: float):
	"""u for an upright x0..x1 wide: its front across the strip's middle, its sides folding into the strip's edges."""
	pad = min(0.03, width * 0.12)
	def u(x: float, z: float) -> float:
		t = (x - x0) / (x1 - x0)
		if z >= depth - 1e-4:
			return (strip + pad + t * (width - 2 * pad)) / TRIM_M
		return (strip + (pad * 0.5 if t < 0.5 else width - pad * 0.5)) / TRIM_M
	return u


# --- The pieces --------------------------------------------------------------------------------

def seg(name: str, profile, height: float) -> Piece:
	p = Piece(name, height)
	p.extrude(profile)
	return p


def corner(name: str, profile, height: float) -> Piece:
	p = Piece(name, height)
	p.corner(profile)
	return p


def bay_panel() -> Piece:
	p = Piece("bay_panel", H_IN)
	x0, x1, y0, y1 = PANEL
	p.frustum(x0, x1, y0, y1, 0.03, 0.03 + PANEL_PROUD, PANEL_BEVEL, wall_u)
	return p


def bay_window() -> Piece:
	"""A window's dressing on the 2 m bay (x 0..2, the window at x = 1): surround, keystone, sill."""
	p = Piece("bay_window", H_OUT)
	z = 0.03
	a = 1.0 - WIN_HALF
	b = 1.0 + WIN_HALF
	top = WIN_SILL + WIN_H
	p.block(a - 0.12, a, WIN_SILL, top + 0.14, z, z + 0.05, wall_u, 0.012)  # the left stone
	p.block(b, b + 0.12, WIN_SILL, top + 0.14, z, z + 0.05, wall_u, 0.012)
	p.block(a, b, top, top + 0.14, z, z + 0.05, wall_u, 0.0)  # the lintel
	p.block(0.91, 1.09, top - 0.01, top + 0.20, z + 0.05, z + 0.08, wall_u, 0.012)  # the keystone
	p.block(a - 0.18, b + 0.18, WIN_SILL - 0.10, WIN_SILL, z, z + 0.12, wall_u, 0.015)  # the sill
	# the frame, a little proud of the glass
	p.block(a, a + 0.06, WIN_SILL, top, z, z + 0.025, wall_u)
	p.block(b - 0.06, b, WIN_SILL, top, z, z + 0.025, wall_u)
	p.block(a + 0.06, b - 0.06, top - 0.06, top, z, z + 0.025, wall_u)
	p.block(a + 0.06, b - 0.06, WIN_SILL, WIN_SILL + 0.06, z, z + 0.025, wall_u)
	return p


def pilaster() -> Piece:
	"""The hall's pilaster, centred on x = 0: a marble plinth, a brass band, a fluted shaft, a necking, a capital."""
	p = Piece("pilaster", H_IN)
	def u(x0, x1, depth):
		return strip_u(STRIP_PILASTER, 0.5, x0, x1, depth)
	p.block(-0.28, 0.28, 0.0, 0.34, 0.0, 0.15, u(-0.28, 0.28, 0.15), 0.025, bottom=False)
	p.block(-0.25, 0.25, 0.34, 0.42, 0.0, 0.13, u(-0.25, 0.25, 0.13), 0.02)
	p.block(-0.22, 0.22, 0.42, 3.06, 0.0, 0.10, u(-0.25, 0.25, 0.10), 0.03, bottom=False, top=False)
	p.block(-0.25, 0.25, 3.06, 3.14, 0.0, 0.13, u(-0.25, 0.25, 0.13), 0.02)
	p.block(-0.26, 0.26, 3.14, 3.32, 0.0, 0.14, u(-0.26, 0.26, 0.14), 0.02, top=False)
	p.block(-0.29, 0.29, 3.32, 3.50, 0.0, 0.17, u(-0.26, 0.26, 0.17), 0.02)
	return p


def pier() -> Piece:
	"""The façade's pier, centred on x = 0: granite plinth, brass, faience shaft, brass, a cream cap under the belt."""
	p = Piece("pier", H_IN)
	def u(x0, x1, depth):
		return strip_u(STRIP_PIER, 0.5, x0, x1, depth)
	p.block(-0.29, 0.29, 0.0, 0.60, 0.0, 0.15, u(-0.25, 0.25, 0.15), 0.03, bottom=False)
	p.block(-0.26, 0.26, 0.60, 0.68, 0.0, 0.13, u(-0.25, 0.25, 0.13), 0.02)
	p.block(-0.23, 0.23, 0.68, 2.97, 0.0, 0.11, u(-0.25, 0.25, 0.11), 0.03, bottom=False, top=False)
	p.block(-0.26, 0.26, 2.97, 3.05, 0.0, 0.13, u(-0.25, 0.25, 0.13), 0.02)
	p.block(-0.27, 0.27, 3.05, 3.42, 0.0, 0.13, u(-0.25, 0.25, 0.13), 0.02, top=False)
	return p


def jamb() -> Piece:
	"""A door casing's upright: x from the opening's edge (0) onto the wall, a plinth block at its foot."""
	p = Piece("jamb", H_IN)
	def u(x0, x1, depth):
		return strip_u(STRIP_CASING, 0.25, x0, x1, depth)
	p.block(-0.005, 0.17, 0.0, 0.30, 0.0, 0.155, u(-0.005, 0.17, 0.155), 0.02, bottom=False)
	p.block(0.0, 0.15, 0.30, 3.50, 0.0, 0.135, u(0.0, 0.15, 0.135), 0.025, bottom=False, top=False)
	return p


def head() -> Piece:
	"""The beam over a doorway, 1 m (stretched to the opening), through the wall: z is about the wall's centre
	line. Its faces take the casing strip turned on its side (v runs along the beam)."""
	p = Piece("head", H_IN)
	y0, y1, d = 2.75, 3.50, 0.285
	def uv(y: float, x: float):
		t = (y - y0) / (y1 - y0)
		return ((STRIP_CASING + 0.03 + t * 0.19) / TRIM_M, 0.35 + x * 0.12)
	p.quad([(0, y0, d), (1, y0, d), (1, y1, d), (0, y1, d)], [uv(y0, 0), uv(y0, 1), uv(y1, 1), uv(y1, 0)])
	p.quad([(1, y0, -d), (0, y0, -d), (0, y1, -d), (1, y1, -d)], [uv(y0, 1), uv(y0, 0), uv(y1, 0), uv(y1, 1)])
	edge = (STRIP_CASING + 0.012) / TRIM_M
	edge2 = (STRIP_CASING + 0.06) / TRIM_M
	p.quad([(0, y0, -d), (1, y0, -d), (1, y0, d), (0, y0, d)], [(edge, 0.35), (edge, 0.47), (edge2, 0.47), (edge2, 0.35)])
	return p


def key() -> Piece:
	"""The keystone on a head's face (z from the wall's face): a wedge wider at the top, in the casing's foot colour."""
	p = Piece("key", H_IN)
	y0, y1, z0, z1 = 2.68, 3.12, 0.135, 0.185
	w0, w1 = 0.09, 0.14
	def uv(x: float, y: float):
		return ((STRIP_CASING + 0.125 + x * 0.5) / TRIM_M, 0.01 + (y - y0) / (y1 - y0) * 0.065)
	def q(pts):
		p.quad(pts, [uv(pt[0], pt[1]) for pt in pts])
	q([(-w0, y0, z1), (w0, y0, z1), (w1, y1, z1), (-w1, y1, z1)])
	q([(-w0, y0, z0), (-w0, y0, z1), (-w1, y1, z1), (-w1, y1, z0)])
	q([(w0, y0, z1), (w0, y0, z0), (w1, y1, z0), (w1, y1, z1)])
	q([(-w0, y0, z0), (w0, y0, z0), (w0, y0, z1), (-w0, y0, z1)])
	q([(-w1, y1, z1), (w1, y1, z1), (w1, y1, z0), (-w1, y1, z0)])
	return p


def _ring(p: Piece, c, r0: float, r1: float, y0: float, y1: float, n: int, uv, cap_top: bool = False, cap_bottom: bool = False) -> None:
	"""A tapered tube about a vertical axis through c (x, z): radius r0 at y0, r1 at y1."""
	pts0 = [(c[0] + r0 * math.cos(2 * math.pi * i / n), y0, c[1] + r0 * math.sin(2 * math.pi * i / n)) for i in range(n)]
	pts1 = [(c[0] + r1 * math.cos(2 * math.pi * i / n), y1, c[1] + r1 * math.sin(2 * math.pi * i / n)) for i in range(n)]
	for i in range(n):
		j = (i + 1) % n
		p.quad([pts0[j], pts0[i], pts1[i], pts1[j]], [uv] * 4)
	if cap_top:
		p.quad(list(pts1), [uv] * n)
	if cap_bottom:
		p.quad(list(reversed(pts0)), [uv] * n)


def sconce() -> tuple:
	"""A brass wall lamp, its origin on the wall at the backplate's middle: a stepped backplate, an arm, a cup
	and (sconce_glow) an opal globe."""
	body = Piece("sconce_body", H_IN)
	# the casing strip's brass foot: light at the top of it, dark at the bottom
	lit = ((STRIP_CASING + 0.07) / TRIM_M, 0.055)
	mid = ((STRIP_CASING + 0.13) / TRIM_M, 0.04)
	dark = ((STRIP_CASING + 0.21) / TRIM_M, 0.03)
	def blk(x0, x1, y0, y1, z0, z1, uv, bevel=0.0):
		body.flat_uv = uv
		body.block(x0, x1, y0, y1, z0, z1, wall_u, bevel)
	blk(-0.07, 0.07, -0.17, 0.17, 0.0, 0.02, mid, 0.012)  # the backplate
	blk(-0.045, 0.045, -0.12, 0.12, 0.02, 0.035, lit, 0.01)
	blk(-0.018, 0.018, -0.03, 0.005, 0.035, 0.17, mid)  # the arm
	body.flat_uv = None
	c = (0.0, 0.17)
	_ring(body, c, 0.03, 0.03, -0.05, 0.03, 8, dark, cap_bottom=True)  # the stem
	_ring(body, c, 0.035, 0.085, 0.03, 0.075, 10, lit)  # the cup, flaring
	_ring(body, c, 0.085, 0.085, 0.075, 0.095, 10, mid)
	glow = Piece("sconce_glow", H_IN)
	n = 10
	rings = [(0.07, 0.085), (0.105, 0.14), (0.115, 0.205), (0.095, 0.265), (0.05, 0.305)]
	prev = (0.07, 0.085)
	for r, y in rings[1:]:
		_ring(glow, c, prev[0], r, prev[1], y, n, (0.5, 0.5))
		prev = (r, y)
	_ring(glow, c, 0.05, 0.02, 0.305, 0.315, n, (0.5, 0.5), cap_top=True)
	_ring(body, c, 0.022, 0.012, 0.315, 0.35, 8, lit, cap_top=True)  # the finial
	return body, glow


PIECE_SHEET = {
	"seg_interior": "hs_wall_public", "bay_panel": "hs_wall_public", "corner_interior": "hs_wall_public",
	"seg_facade_ground": "hs_wall_bank_ground", "corner_facade_ground": "hs_wall_bank_ground",
	"seg_facade_upper": "hs_wall_bank_upper", "corner_facade_upper": "hs_wall_bank_upper", "bay_window": "hs_wall_bank_upper",
	"seg_parapet": "hs_wall_bank_parapet", "corner_parapet": "hs_wall_bank_parapet",
	"pilaster": "hs_wall_trim", "pier": "hs_wall_trim", "jamb": "hs_wall_trim", "head": "hs_wall_trim", "key": "hs_wall_trim",
	"sconce_body": "hs_wall_trim", "sconce_glow": "",
}


def pieces() -> list:
	body, glow = sconce()
	return [
		seg("seg_interior", INTERIOR, H_IN), bay_panel(), corner("corner_interior", INTERIOR, H_IN),
		seg("seg_facade_ground", FACADE_GROUND, H_OUT), corner("corner_facade_ground", FACADE_GROUND, H_OUT),
		seg("seg_facade_upper", FACADE_UPPER, H_OUT), corner("corner_facade_upper", FACADE_UPPER, H_OUT), bay_window(),
		seg("seg_parapet", PARAPET, H_PARAPET), corner("corner_parapet", PARAPET[:6], H_PARAPET),
		pilaster(), pier(), jamb(), head(), key(), body, glow,
	]


# --- Textures and materials ------------------------------------------------------------------------

def paint_sheets() -> dict:
	"""Paints and saves every sheet; returns name -> bpy image."""
	os.makedirs(TEX_DIR, exist_ok=True)
	out = {}
	for name, fn in sheets.SHEETS.items():
		s = fn()
		out[name] = hs_paint.save_png(bpy, name, s.to_bytes(), os.path.join(TEX_DIR, name + ".png"))
		if name in sheets.GLOWS:
			out[name + "_glow"] = hs_paint.save_png(bpy, name + "_glow", s.to_bytes(s.glow), os.path.join(TEX_DIR, name + "_glow.png"))
		print("[hs-walls] sheet %s" % name)
	return out


def material(name: str, image, glow_image=None, emission: float = 0.0) -> bpy.types.Material:
	mat = bpy.data.materials.new(name)
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Roughness"].default_value = 0.62
	if image is not None:
		tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
		tex.image = image
		mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	if glow_image is not None:
		tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
		tex.image = glow_image
		mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
		bsdf.inputs["Emission Strength"].default_value = 2.0
	if emission > 0.0:
		bsdf.inputs["Base Color"].default_value = (1.0, 0.86, 0.6, 1.0)
		bsdf.inputs["Emission Color"].default_value = (1.0, 0.82, 0.5, 1.0)
		bsdf.inputs["Emission Strength"].default_value = emission
	return mat


def build_scene() -> tuple:
	"""Paints the sheets and builds every piece into the (emptied) startup scene. Returns (scene, objects by piece, materials by sheet)."""
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	images = paint_sheets()
	mats = {"": material("hs_wall_glow", None, None, 4.0)}
	for name in sheets.SHEETS:
		mats[name] = material(name, images[name], images.get(name + "_glow"))
	made = {}
	for p in pieces():
		obj = p.finish(mats[PIECE_SHEET[p.name]])
		scene.collection.objects.link(obj)
		made[p.name] = obj
	return scene, made, mats


# --- The preview -----------------------------------------------------------------------------------

def _copy(scene, made, mats, piece: str, sheet: str, at, scale_x: float = 1.0, u_scale: float = 1.0, u_shift: float = 0.0,
		yaw: float = 0.0, flip: bool = False) -> None:
	"""A placed copy of a piece for the stills, as HSWalls places it: stretched along x, its u scaled and shifted."""
	src = made[piece]
	mesh = src.data.copy()
	uvl = mesh.uv_layers[0].data
	for d in uvl:
		d.uv = (d.uv[0] * u_scale + u_shift, d.uv[1])
	mesh.materials.clear()
	mesh.materials.append(mats[sheet])
	obj = bpy.data.objects.new("pv_" + piece, mesh)
	obj.location = to_blender(at)
	obj.scale = (scale_x * (-1.0 if flip else 1.0), 1.0, 1.0)
	obj.rotation_euler = (0.0, 0.0, yaw)
	scene.collection.objects.link(obj)


def _run(scene, made, mats, sheet: str, x0: float, length: float, panels: bool, z: float = 0.0) -> None:
	n = max(1, round(length))
	_copy(scene, made, mats, "seg_interior", sheet, (x0, 0, z), length, n)
	if panels:
		for i in range(n):
			_copy(scene, made, mats, "bay_panel", sheet, (x0 + i * length / n, 0, z), length / n, 1.0, i * 0.25)


def preview(prefix: str, scene, made, mats) -> None:
	for obj in made.values():
		obj.hide_render = True
	# interior: public (with a pilaster, sconces and a doorway), staff, works, vault, 5 m each
	x = 0.0
	for sheet, panels in (("hs_wall_public", True), ("hs_wall_staff", False), ("hs_wall_works", False), ("hs_wall_vault", True)):
		_run(scene, made, mats, sheet, x, 5.0, panels)
		x += 5.0
	_copy(scene, made, mats, "pilaster", "hs_wall_trim", (2.5, 0, 0))
	_copy(scene, made, mats, "sconce_body", "hs_wall_trim", (1.25, 2.05, 0.012))
	_copy(scene, made, mats, "sconce_glow", "", (1.25, 2.05, 0.012))
	_copy(scene, made, mats, "sconce_body", "hs_wall_trim", (3.75, 2.05, 0.012))
	_copy(scene, made, mats, "sconce_glow", "", (3.75, 2.05, 0.012))
	for i, xj in enumerate((5.0, 10.0, 15.0)):
		_copy(scene, made, mats, "jamb", "hs_wall_trim", (xj, 0, 0), u_shift=0.125 * (i + 1))
		_copy(scene, made, mats, "jamb", "hs_wall_trim", (xj, 0, 0), flip=True, u_shift=0.125 * i)
	# the street face: 8 m of the bank, 8 m of the café, a pier between bays
	fz = -6.0
	for k, (g, u) in enumerate((("hs_wall_bank_ground", "hs_wall_bank_upper"), ("hs_wall_cafe_ground", "hs_wall_cafe_upper"))):
		fx = k * 8.0
		_copy(scene, made, mats, "seg_facade_ground", g, (fx, 0, fz), 8.0, 8)
		_copy(scene, made, mats, "seg_facade_upper", u, (fx, 3.7, fz), 8.0, 8)
		for i in range(4):
			_copy(scene, made, mats, "bay_window", u, (fx + i * 2.0, 3.7, fz), 1.0, 1.0, i * 0.5)
	_copy(scene, made, mats, "seg_parapet", "hs_wall_bank_parapet", (0.0, 7.4, fz), 8.0, 8)
	for px in (4.0,):
		_copy(scene, made, mats, "pier", "hs_wall_trim", (px, 0, fz))
	# backing walls and a floor so the stills read as a room
	for (c, s, col) in (((10.0, 1.75, -0.16), (20.0, 3.5, 0.3), (0.88, 0.82, 0.66)), ((8.0, 4.3, fz - 0.16), (16.0, 8.65, 0.3), (0.88, 0.82, 0.66)),
			((8.0, -0.05, 2.0), (40.0, 0.1, 30.0), (0.30, 0.27, 0.23))):
		mesh = bpy.data.meshes.new("pv_box")
		bm = bmesh.new()
		bmesh.ops.create_cube(bm, size=1.0)
		for v in bm.verts:
			v.co = to_blender((c[0] + v.co.x * s[0], c[1] + v.co.z * s[1], c[2] - v.co.y * s[2]))
		bm.to_mesh(mesh)
		bm.free()
		m = bpy.data.materials.new("pv_flat")
		m.use_nodes = True
		next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (*col, 1.0)
		mesh.materials.append(m)
		scene.collection.objects.link(bpy.data.objects.new("pv_box", mesh))
	cam = bpy.data.objects.new("PreviewCam", bpy.data.cameras.new("PreviewCam"))
	scene.collection.objects.link(cam)
	sun = bpy.data.objects.new("PreviewSun", bpy.data.lights.new("PreviewSun", "SUN"))
	sun.data.energy = 3.0
	sun.data.color = (1.0, 0.9, 0.76)
	sun.rotation_euler = (math.radians(52), 0.0, math.radians(-28))
	scene.collection.objects.link(sun)
	world = bpy.data.worlds.new("pv_world")
	world.use_nodes = True
	bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
	bg.inputs["Color"].default_value = (0.66, 0.72, 0.85, 1.0)
	bg.inputs["Strength"].default_value = 0.7
	scene.world = world
	scene.camera = cam
	try:
		scene.render.engine = "BLENDER_EEVEE"
	except TypeError:
		scene.render.engine = "BLENDER_EEVEE_NEXT"
	scene.view_settings.view_transform = "Standard"
	scene.render.resolution_x = 1600
	scene.render.resolution_y = 900
	cam.data.lens = 28
	views = {
		"interior": ((6.5, 1.7, 7.5), (8.5, 1.6, 0.0)),
		"close": ((1.2, 1.5, 2.6), (3.2, 1.7, 0.0)),
		"facade": ((8.0, 2.2, 7.0), (8.0, 4.2, -6.0)),
	}
	for view, (at, look) in views.items():
		cam.location = to_blender(at)
		cam.rotation_euler = (to_blender(look) - to_blender(at)).to_track_quat("-Z", "Y").to_euler()
		scene.render.filepath = "%s_%s.png" % (prefix, view)
		bpy.ops.render.render(write_still=True)
		print("[hs-walls] preview %s" % scene.render.filepath)


def main() -> None:
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	scene, made, mats = build_scene()
	os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
	os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=False, export_apply=True,
		export_yup=True, export_materials="EXPORT", export_image_format="NONE")
	for image in bpy.data.images:
		if image.filepath_raw:
			image.filepath = bpy.path.relpath(image.filepath_raw, start=os.path.dirname(OUT_BLEND))
	bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND, relative_remap=False)
	if os.path.exists(OUT_BLEND + "1"):
		os.remove(OUT_BLEND + "1")  # Blender's backup of the last save: not a source
	tris = {name: sum(len(f.vertices) - 2 for f in obj.data.polygons) for name, obj in made.items()}
	print("[hs-walls] %d pieces, %d triangles -> %s" % (len(made), sum(tris.values()), OUT_GLB))
	print("[hs-walls] " + ", ".join("%s %d" % kv for kv in tris.items()))
	for a in argv:
		if a.startswith("--preview="):
			preview(a.split("=", 1)[1], scene, made, mats)


main()
