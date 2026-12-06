"""High Street's old wine cellar and forgotten coal mine at the art bar (#823's art
pass, part B): the cellar's racks, barrels, crate, bulbs, cobwebs and joists, the
boarded-up brick arch, the hatch's ladder and trimmers from below; the workings'
timber sets, rail and coal tub, the caved-in gallery, coal heaps, lamps, the pick
and helmet, the notice's board, the tunnel's mouth and rock bulges. Built in
Blender, headless:

	blender -b --python tools/blender/build_hs_cellar_mine.py [-- --preview=PREFIX] [--sheets=DIR]

One file. Every prop is kit__<kind>__<key>, read by HSArtProps and laid by
HSCellarArt; the keys are "cellar" (this kit's own swatch sheet,
hs_cellar_paint.png, painted here with hs_props_kit's method), "decal" (cobwebs,
dust, stains: hs_cellar_decals.png, alpha) and "flame" (a lit lamp's glass). The
walls' own pieces are wall__seg_<style>, read by HSWalls: the room side's profile,
1 m, stretched along a run, u = x / 4 on the style's sheet (hs_cellar_sheets.py).
Game space (+y up); a kind's origin is the middle of its box's foot unless said.

Writes:
  assets/models/high_street/hs_cellar_mine.glb
  assets/textures/high_street/hs_cellar_paint.png, hs_cellar_paint_orm.png, hs_cellar_decals.png
  assets/textures/high_street/hs_wall_cellar.png, hs_wall_mine.png
  assets/textures/high_street/hs_floor_flagstone.png, hs_floor_coal.png, hs_ceiling_cellar.png, hs_ceiling_mine.png (+ _normal)
  art/high_street/hs_cellar_mine.blend
"""
import math
import os
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import hs_cellar_sheets as sheets  # noqa: E402
import hs_floor_sheets  # noqa: E402
import hs_paint  # noqa: E402
import hs_props_kit as kit  # noqa: E402
from hs_props_kit import B, Kit, move, rot  # noqa: E402

GLB = ROOT / "assets/models/high_street/hs_cellar_mine.glb"
BLEND = ROOT / "art/high_street/hs_cellar_mine.blend"
TEX_DIR = ROOT / "assets/textures/high_street"

# This kit's own swatches (hs_props_kit's table swapped for the build): name -> (cell, base, alt, roughness, metallic, style).
SWATCH = {
	"oak": (0, "#7A5433", "#946A42", 0.7, 0.0, "wood"),  # staves, rack timber
	"oak_dark": (1, "#46301F", "#58402A", 0.75, 0.0, "wood"),  # old boards, rack backs
	"timber": (2, "#6A5D4E", "#83745F", 0.85, 0.0, "wood"),  # weathered pit props, grey
	"timber_split": (3, "#A5855C", "#C2A174", 0.8, 0.0, "wood"),  # a fresh break, end grain
	"rust": (4, "#7A3F22", "#9C5429", 0.85, 0.25, "rust"),
	"iron": (5, "#2E2D30", "#434145", 0.55, 0.6, "brass"),  # hoops, straps: dark, a dull streak
	"rust_pale": (6, "#A8632F", "#C47B3A", 0.9, 0.1, "rust"),
	"coal": (7, "#121214", "#232328", 0.32, 0.0, "coal"),
	"rock": (8, "#403B36", "#524B43", 0.9, 0.0, "rock"),
	"rock_pale": (9, "#5F584F", "#766D60", 0.9, 0.0, "rock"),
	"brick": (10, "#74402C", "#935536", 0.85, 0.0, "rock"),
	"brick_dark": (11, "#4E2C21", "#62392A", 0.85, 0.0, "rock"),
	"stone": (12, "#5A534B", "#70675C", 0.85, 0.0, "rock"),
	"glass_green": (13, "#1F5230", "#317A44", 0.15, 0.0, "enamel"),
	"glass_dusty": (14, "#4F5F4C", "#66775F", 0.6, 0.0, "plain"),
	"glass_clear": (15, "#93A69C", "#BACBC1", 0.2, 0.0, "enamel"),
	"straw": (16, "#B79C62", "#CDB47A", 0.9, 0.0, "plain"),  # corks, straw, rope
	"label": (17, "#CFC2A0", "#E3D9BC", 0.8, 0.0, "plain"),  # paper, frost
	"brass": (18, "#96702E", "#BC943F", 0.42, 0.6, "brass"),  # an old lamp's body
	"tin": (19, "#6C7173", "#8B9092", 0.5, 0.5, "brass"),
	"helmet": (20, "#806E2B", "#9D893B", 0.55, 0.0, "enamel"),
	"wine": (21, "#4C1322", "#681B2C", 0.4, 0.0, "plain"),
	"sack": (22, "#5E4D3B", "#74604A", 0.9, 0.0, "velvet"),
	"soot": (23, "#070708", "#0E0E10", 1.0, 0.0, "plain"),  # the dark beyond
	"paint_red": (24, "#7C2017", "#992A1D", 0.75, 0.0, "plain"),
	"paint_cream": (25, "#B9AD8E", "#CDC2A4", 0.8, 0.0, "plain"),
	"leather": (26, "#4C2F1D", "#603C25", 0.55, 0.0, "leather"),
	"lime": (27, "#A9A294", "#C0B9AA", 0.9, 0.0, "plain"),
}
kit.SWATCH = SWATCH

CELLAR, DECAL, FLAME = "cellar", "decal", "flame"


class Piece:
	"""One kind under construction: a Kit per material key."""

	def __init__(self, kind: str) -> None:
		self.kind = kind
		self.kits = {}

	def k(self, key: str = CELLAR) -> Kit:
		if key not in self.kits:
			self.kits[key] = Kit("%s_%s" % (self.kind, key))
		return self.kits[key]


# --- Helpers -----------------------------------------------------------------------------------------

def beam(k: Kit, a, b, w: float, d: float, sw: str, bevel: float = 0.012, grad=(0.15, 1.0), hint=(0.0, 1.0, 0.0), y_range=None) -> list:
	"""A squared timber (or bar) from game point a to b: d thick towards game direction `hint` (as near as
	the beam allows; up by default), w across."""
	va, vb = Vector(a), Vector(b)
	along = (B(b) - B(a)).normalized()
	h = B(hint)
	deep = h - along * h.dot(along)
	if deep.length < 1e-4:
		h = B((0.0, 0.0, 1.0))
		deep = h - along * h.dot(along)
	deep.normalize()
	side = deep.cross(along)
	xf = Matrix((side, deep, along)).transposed().to_4x4()
	return k.rbox(tuple((va + vb) / 2.0), (w, (vb - va).length, d), min(bevel, w * 0.3, d * 0.3), sw, xf=xf, grad=grad, y_range=y_range)


def rock(k: Kit, c, r, sw: str, rng, squash=(1.0, 0.75, 1.0), grad=(0.2, 1.0), detail: int = 1) -> None:
	"""An angular lump: a jittered icosphere, flat shaded."""
	made = bmesh.ops.create_icosphere(k.bm, subdivisions=detail, radius=1.0)
	verts = made["verts"]
	turn = Matrix.Rotation(rng.random() * 6.283, 4, "Z") @ Matrix.Rotation(rng.random() * 0.8, 4, "X")
	for v in verts:
		p = v.co * (0.72 + 0.42 * rng.random())
		p = Vector((p.x * r * squash[0], p.y * r * squash[2], p.z * r * squash[1]))
		v.co = B(c) + turn @ p
	faces = list({f for v in verts for f in v.link_faces})
	k.paint(faces, sw, grad)


def heap(k: Kit, c, rx: float, h: float, rz_front: float, rz_back: float, sw: str, rng, sides: int = 12, rings: int = 4,
		grad=(0.2, 1.0), rough: float = 0.16) -> None:
	"""A mound on the floor at c: rx across, rz_front towards +z and rz_back towards -z, h high, lumpy."""
	rows = []
	for i in range(rings):
		t = i / rings
		f = 1.0 - t ** 1.7
		y = h * (t ** 0.8)
		row = []
		for j in range(sides):
			a = 2 * math.pi * j / sides
			jit = 1.0 + (rng.random() - 0.5) * 2 * rough
			sz = rz_front if math.sin(a) >= 0 else rz_back
			row.append(k.bm.verts.new(B((c[0] + rx * f * math.cos(a) * jit, c[1] + y * (1.0 + (rng.random() - 0.5) * rough * (1 if i else 0)),
				c[2] + sz * f * math.sin(a) * jit))))
		rows.append(row)
	top = k.bm.verts.new(B((c[0], c[1] + h, c[2] + (rz_front - rz_back) * 0.2)))
	faces = []
	for a, b in zip(rows[:-1], rows[1:]):
		for j in range(sides):
			n = (j + 1) % sides
			faces.append(k.bm.faces.new([a[j], a[n], b[n], b[j]]))
	for j in range(sides):
		faces.append(k.bm.faces.new([rows[-1][j], rows[-1][(j + 1) % sides], top]))
	bmesh.ops.recalc_face_normals(k.bm, faces=faces)
	k.paint(faces, sw, grad)


def decal_floor(d: Kit, name: str, cx: float, cz: float, sx: float, sz: float, y: float = 0.012, yaw: float = 0.0) -> None:
	"""A decal lying on the floor, sx along u and sz along v (v = 0 on its +z edge before the turn)."""
	ca, sa = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
	pts = []
	for lx, lz in ((-sx / 2, sz / 2), (sx / 2, sz / 2), (sx / 2, -sz / 2), (-sx / 2, -sz / 2)):
		pts.append((cx + lx * ca + lz * sa, y, cz - lx * sa + lz * ca))
	d.quad(pts[0], pts[1], pts[2], pts[3], [sheets.decal_uv(name, u, v) for u, v in ((0, 0), (1, 0), (1, 1), (0, 1))])


def decal_card(d: Kit, name: str, bl, br, tr, tl) -> None:
	"""A decal standing in the air through four game points."""
	d.quad(bl, br, tr, tl, [sheets.decal_uv(name, u, v) for u, v in ((0, 0), (1, 0), (1, 1), (0, 1))])


def bottle(k: Kit, c, sw: str = "glass_green", xf: Matrix = None, r: float = 0.04, cork: bool = True) -> None:
	"""A wine bottle standing at c (or laid by xf), 0.31 tall."""
	k.lathe([(r * 0.8, 0.0), (r, 0.012), (r, 0.18), (r * 0.42, 0.235), (r * 0.36, 0.29), (r * 0.44, 0.295), (r * 0.44, 0.31)],
		sw, 7, c=c, xf=xf, grad=(0.2, 1.0))
	if cork:
		k.lathe([(r * 0.3, 0.31), (r * 0.3, 0.325)], "straw", 5, c=c, xf=xf, grad=(0.5, 0.9), cap_bottom=False)


def punt(k: Kit, x: float, y: float, z: float, sw: str, r: float = 0.04) -> None:
	"""A racked bottle seen end on: its foot at z, the body running back."""
	k.lathe([(r * 0.55, 0.0), (r, 0.012), (r, 0.22)], sw, 6, c=(x, y, z), xf=rot("x", -90.0), grad=(0.25, 1.0), cap_top=False)


def nail(k: Kit, x: float, y: float, z: float, r: float = 0.011) -> None:
	"""A nail head on a face looking +z."""
	k.lathe([(r, 0.0), (r * 0.7, 0.006), (0.0, 0.007)], "iron", 5, c=(x, y, z), xf=rot("x", 90.0), grad=(0.4, 0.9), cap_bottom=False)


# --- The cellar --------------------------------------------------------------------------------------

def rack(kind: str, w: float, h: float, d: float, seed: int, fill: float, webs: int = 0) -> Piece:
	"""A timber wine rack, its face to +z: a carcase, diamond bins of crossed boards, dusty bottles foot out."""
	p = Piece(kind)
	k = p.k()
	rng = np.random.default_rng(seed)
	t = 0.045
	for sx in (-1, 1):
		k.rbox((sx * (w / 2 - t / 2), h / 2, 0), (t, h, d), 0.008, "oak", grad=(0.12, 0.95))
	k.rbox((0, h - t / 2, 0), (w, t + 0.01, d), 0.008, "oak", grad=(0.7, 1.0))
	k.rbox((0, 0.05, 0), (w - 0.01, 0.1, d - 0.03), 0.008, "oak_dark", grad=(0.1, 0.4))
	k.rbox((0, h / 2, -d / 2 + 0.012), (w - 0.02, h - 0.02, 0.02), 0.0, "oak_dark", grad=(0.05, 0.5))
	# the bins: boards on the two diagonals, clipped to the carcase
	x0, x1, y0, y1 = -w / 2 + t, w / 2 - t, 0.1, h - t
	pitch = (x1 - x0) / max(2, round((x1 - x0) / 0.5))
	crossings = []
	for sgn in (1, -1):
		n = int((x1 - x0 + y1 - y0) / pitch) + 2
		for i in range(-n, n + 1):
			# the line x * sgn - y = c through (x0 or x1) + i * pitch on the bin floor
			bx = (x0 if sgn > 0 else x1) + sgn * i * pitch
			ax, ay = bx, y0
			ex, ey = bx + sgn * (y1 - y0), y1
			# clip to x0..x1
			if sgn > 0:
				if ax < x0:
					ay += x0 - ax
					ax = x0
				if ex > x1:
					ey -= ex - x1
					ex = x1
			else:
				if ax > x1:
					ay += ax - x1
					ax = x1
				if ex < x0:
					ey -= x0 - ex
					ex = x0
			if ey - ay < 0.08 or ay > y1 or ey < y0:
				continue
			beam(k, (ax, ay, 0.0), (ex, ey, 0.0), 0.022, d - 0.06, "oak" if sgn > 0 else "oak_dark", bevel=0.004, hint=(0.0, 0.0, 1.0),
				grad=(0.2, 0.95), y_range=(0.0, h))
	# where two boards cross low, bottles lie in the V
	cols = round((x1 - x0) / pitch)
	for i in range(cols + 1):
		for j in range(int((y1 - y0) / (pitch / 2)) + 1):
			if (i + j) % 2:
				continue
			crossings.append((x0 + i * pitch, y0 + j * pitch / 2))
	for cx, cy in crossings:
		if cx < x0 + 0.06 or cx > x1 - 0.06 or cy > y1 - 0.2:
			continue
		if rng.random() > fill:
			continue
		stack = [(0.0, 0.058)]
		if rng.random() < 0.7:
			stack += [(-0.085, 0.142), (0.085, 0.142)][:1 + int(rng.random() < 0.7)]
		if len(stack) == 3 and rng.random() < 0.45:
			stack.append((0.0, 0.228))
		for dx, dy in stack:
			punt(k, cx + dx, cy + dy, d / 2 - 0.05 - 0.05 * rng.random(), "glass_dusty" if rng.random() < 0.6 else "glass_green")
	if webs:
		dk = p.k(DECAL)
		decal_card(dk, "web_corner", (-w / 2 + 0.02, h - 0.62, d / 2 + 0.01), (-w / 2 + 0.72, h - 0.62, d / 2 + 0.01),
			(-w / 2 + 0.72, h - 0.02, d / 2 + 0.01), (-w / 2 + 0.02, h - 0.02, d / 2 + 0.01))
		if webs > 1:
			decal_card(dk, "web_sheet", (w / 2 - 0.9, h - 1.1, d / 2 + 0.012), (w / 2 - 0.1, h - 1.1, d / 2 + 0.012),
				(w / 2 - 0.1, h - 0.5, d / 2 + 0.012), (w / 2 - 0.9, h - 0.5, d / 2 + 0.012))
	return p


def barrel_into(k: Kit, c, xf: Matrix = None, seed: int = 1, stove: bool = False) -> None:
	"""A hooped oak barrel, 0.9 tall and 0.6 across, standing at c or laid by xf."""
	prof = [(0.238, 0.0), (0.264, 0.12), (0.286, 0.3), (0.294, 0.45), (0.286, 0.6), (0.264, 0.78), (0.238, 0.9)]
	k.lathe(prof + [(0.214, 0.9), (0.214, 0.868)], "oak", 14, c=c, xf=xf, grad=(0.12, 1.0), soft=False, cap_top=False, cap_bottom=False)
	k.lathe([(0.214, 0.868), (0.0, 0.868 if not stove else 0.80)], "oak_dark", 14, c=c, xf=xf, grad=(0.45, 0.8), soft=False, cap_bottom=False)
	k.lathe([(0.0, 0.03), (0.22, 0.03), (0.238, 0.0)], "oak_dark", 14, c=c, xf=xf, grad=(0.1, 0.3), soft=False, cap_bottom=False)
	for y, r in ((0.05, 0.25), (0.2, 0.277), (0.7, 0.277), (0.85, 0.25)):
		k.lathe([(r - 0.002, y - 0.022), (r + 0.007, y - 0.02), (r + 0.007, y + 0.02), (r - 0.002, y + 0.022)], "iron" if y in (0.2, 0.7) else "rust",
			14, c=c, xf=xf, grad=(0.3, 0.95), cap_bottom=False, cap_top=False, soft=False)
	# the bung, on the belly
	k.lathe([(0.03, 0.288), (0.026, 0.31), (0.0, 0.312)], "straw", 6, c=c, xf=(xf if xf is not None else Matrix.Identity(4)) @ move((0, 0.45, 0)) @ rot("x", 90.0),
		grad=(0.4, 0.9), cap_bottom=False)


def barrel() -> Piece:
	p = Piece("barrel")
	barrel_into(p.k(), (0, 0, 0))
	return p


def barrel_toppled() -> Piece:
	"""A barrel on its side along x (0.9 x 0.6 x 0.6), its head stove in, chocked, a dried spill before it."""
	p = Piece("barrel_toppled")
	k = p.k()
	barrel_into(k, (-0.45, 0.296, 0.0), xf=rot("z", -90.0), stove=True)
	for sz in (-1, 1):
		k.rbox((0.05, 0.035, sz * 0.2), (0.3, 0.07, 0.08), 0.01, "oak_dark", xf=rot("x", sz * 18.0), grad=(0.1, 0.5))
	decal_floor(p.k(DECAL), "stain", 0.62, 0.12, 0.8, 0.7, yaw=20.0)
	return p


def wine_crate() -> Piece:
	"""A slatted wine crate, 0.6 cube: corner posts, three slats a side, straw and two necks showing, a
	painted bottle for a stencil."""
	p = Piece("wine_crate")
	k = p.k()
	s = 0.6
	for sx in (-1, 1):
		for sz in (-1, 1):
			k.rbox((sx * 0.27, 0.3, sz * 0.27), (0.05, 0.6, 0.05), 0.006, "oak_dark", grad=(0.1, 0.95))
	for i, y in enumerate((0.1, 0.3, 0.5)):
		for sgn in (-1, 1):
			k.rbox((0, y, sgn * 0.288), (s - 0.02, 0.16, 0.018), 0.004, "oak" if (i + sgn) % 2 else "timber", grad=(0.15, 0.95), y_range=(0.0, 0.6))
			k.rbox((sgn * 0.288, y, 0), (0.018, 0.16, s - 0.06), 0.004, "timber" if (i + sgn) % 2 else "oak", grad=(0.15, 0.95), y_range=(0.0, 0.6))
	k.rbox((0, 0.3, 0), (0.53, 0.5, 0.53), 0.0, "soot", grad=(0.1, 0.3))
	k.rbox((0, 0.52, 0), (0.52, 0.12, 0.52), 0.03, "straw", segs=1, soft=True, grad=(0.3, 1.0))
	bottle(k, (-0.1, 0.36, 0.08), "glass_dusty", xf=rot("z", 8.0))
	bottle(k, (0.13, 0.33, -0.1), "glass_green", xf=rot("x", -10.0))
	# the stencil: a bottle in worn red, on the +z face's middle slat
	k.rbox((0.0, 0.29, 0.2985), (0.06, 0.1, 0.002), 0.0, "paint_red", grad=(0.4, 0.9))
	k.rbox((0.0, 0.355, 0.2985), (0.022, 0.035, 0.002), 0.0, "paint_red", grad=(0.4, 0.9))
	return p


def broken_bottles() -> Piece:
	"""Broken bottles on the floor (0.6 x 0.4): a dried puddle, shards, two jagged feet, a neck."""
	p = Piece("broken_bottles")
	k = p.k()
	d = p.k(DECAL)
	decal_floor(d, "stain", 0.02, 0.0, 0.62, 0.42, y=0.010)
	decal_floor(d, "glass_shards", 0.0, 0.0, 0.6, 0.4, y=0.014, yaw=12.0)
	for x, z, sw in ((-0.14, 0.05, "glass_green"), (0.12, -0.08, "glass_dusty")):
		k.lathe([(0.032, 0.0), (0.04, 0.012), (0.04, 0.05), (0.036, 0.075)], sw, 7, c=(x, 0, z), grad=(0.2, 0.9), cap_top=False)
		for i in range(3):
			a = i * 2.1 + x * 9
			k.lathe([(0.012, 0.05), (0.0, 0.1 + 0.02 * i)], sw, 3, c=(x + 0.03 * math.cos(a), 0, z + 0.03 * math.sin(a)), grad=(0.5, 1.0), cap_bottom=False)
	k.lathe([(0.018, 0.0), (0.015, 0.07), (0.018, 0.075), (0.018, 0.09)], "glass_green", 6, c=(0.05, 0.02, 0.12), xf=rot("z", 82.0), grad=(0.3, 1.0), cap_bottom=False)
	return p


def bulb(kind: str, lit: bool) -> Piece:
	"""A bare bulb on a cord, the origin where the cord leaves the ceiling: a rose, 0.38 m of flex, a brass
	holder, the bulb. The dead one wears a cobweb; the dim one's glass is lit."""
	p = Piece(kind)
	k = p.k()
	k.lathe([(0.045, -0.03), (0.04, -0.012), (0.03, 0.0)], "paint_cream", 8, c=(0, 0, 0), grad=(0.3, 0.8), cap_top=False)
	k.tube([(0, -0.02, 0), (0.008, -0.14, 0.004), (-0.006, -0.26, -0.003), (0.0, -0.36, 0)], 0.006, "soot", sides=4, grad=(0.3, 0.9))
	k.lathe([(0.016, -0.42), (0.02, -0.41), (0.02, -0.365), (0.012, -0.355)], "brass", 7, c=(0, 0, 0), grad=(0.3, 1.0), cap_bottom=False)
	glass = p.k(FLAME) if lit else k
	glass.lathe([(0.014, -0.42), (0.03, -0.445), (0.046, -0.475), (0.046, -0.5), (0.03, -0.53), (0.0, -0.54)][::-1], "glass_clear", 8, c=(0, 0, 0),
		grad=(0.3, 1.0), cap_top=False, cap_bottom=False)
	if not lit:
		d = p.k(DECAL)
		decal_card(d, "web_sheet", (-0.2, -0.56, 0.0), (0.2, -0.56, 0.0), (0.2, -0.16, 0.0), (-0.2, -0.16, 0.0))
		decal_card(d, "web_sheet", (0.0, -0.56, -0.2), (0.0, -0.56, 0.2), (0.0, -0.16, 0.2), (0.0, -0.16, -0.2))
	return p


def cobweb_corner() -> Piece:
	"""A corner's cobweb: the origin in the corner under the ceiling, the walls running out along +x and +z.
	Two sheets: one slung across the corner, one flat under the ceiling."""
	p = Piece("cobweb_corner")
	d = p.k(DECAL)
	decal_card(d, "web_corner", (0.02, -0.62, 0.72), (0.72, -0.62, 0.02), (0.72, -0.02, 0.02), (0.02, -0.02, 0.72))
	d.quad((0.02, -0.03, 0.02), (0.78, -0.03, 0.02), (0.78, -0.03, 0.78), (0.02, -0.03, 0.78),
		[sheets.decal_uv("web_corner", u, v) for u, v in ((0, 1), (1, 1), (1, 0), (0, 0))])
	return p


def cobweb_sheet() -> Piece:
	"""The draught's cobweb: hung from the origin (its top edge), 0.8 wide and 0.5 down, bowed."""
	p = Piece("cobweb_sheet")
	d = p.k(DECAL)
	uv = sheets.decal_uv
	d.quad((-0.4, -0.5, 0.0), (0.0, -0.5, 0.05), (0.0, 0.0, 0.0), (-0.4, 0.0, 0.0), [uv("web_sheet", 0, 0), uv("web_sheet", 0.5, 0), uv("web_sheet", 0.5, 1), uv("web_sheet", 0, 1)])
	d.quad((0.0, -0.5, 0.05), (0.4, -0.5, 0.0), (0.4, 0.0, 0.0), (0.0, 0.0, 0.0), [uv("web_sheet", 0.5, 0), uv("web_sheet", 1, 0), uv("web_sheet", 1, 1), uv("web_sheet", 0.5, 1)])
	return p


def cellar_joist() -> Piece:
	"""A ceiling joist along z, 6.7 m, hung from the origin (the ceiling over its middle): 0.14 x 0.22, in
	three lengths that don't quite line up, a dark shake along one."""
	p = Piece("cellar_joist")
	k = p.k()
	cuts = [-3.35, -1.2, 1.3, 3.35]
	for i, (a, b) in enumerate(zip(cuts[:-1], cuts[1:])):
		dy = (-0.012, 0.0, -0.02)[i]
		beam(k, (0.004 * (i - 1), -0.11 + dy, a), (0.006 * (1 - i), -0.11 + dy * 0.4, b), 0.14, 0.22, "oak_dark" if i != 1 else "oak", bevel=0.014,
			grad=(0.1, 0.8))
	k.rbox((0.0, -0.215, 0.4), (0.012, 0.012, 1.4), 0.0, "soot", grad=(0.1, 0.3))
	return p


ARCH_HALF = 0.86  # the arch's clear half width (the doorway's gap is 2 m: 1 m each side)
ARCH_SPRING = 2.25
ARCH_RISE = 0.45
ARCH_D = 0.19  # half its depth: it stands a little proud of both wall faces


def _arch_geometry() -> tuple:
	r = ARCH_HALF ** 2 / (2 * ARCH_RISE) + ARCH_RISE / 2
	cy = ARCH_SPRING + ARCH_RISE - r
	return r, cy, math.asin(ARCH_HALF / r)


def cellar_arch() -> Piece:
	"""The bricked arch the cellar's doorway was cut as: the origin on the wall's line at the doorway's
	foot. Two brick jambs, a ring of voussoirs on edge with a stone key, brick to the ceiling over it."""
	p = Piece("cellar_arch")
	k = p.k()
	r, cy, half = _arch_geometry()
	d = ARCH_D
	for sx in (-1, 1):
		x = sx * (ARCH_HALF + 0.1)
		for i in range(9):  # the jamb in courses of three bricks, toothed
			y0 = i * 0.25
			k.rbox((x + sx * 0.004 * (i % 2), y0 + 0.125, 0), (0.2, 0.25, d * 2), 0.007, "brick" if i % 2 else "brick_dark", grad=(0.15, 1.0), y_range=(0.0, 3.5))
	n = 11
	ring = 0.25
	pts = []
	for i in range(n + 1):
		a = -half + 2 * half * i / n
		pts.append((math.sin(a), math.cos(a)))
	for i in range(n):
		(s0, c0), (s1, c1) = pts[i], pts[i + 1]
		key = i == n // 2
		ro = r + ring + (0.05 if key else 0.0)
		dd = d + (0.02 if key else 0.0)
		quad = [(s0 * r, cy + c0 * r), (s1 * r, cy + c1 * r), (s1 * ro, cy + c1 * ro), (s0 * ro, cy + c0 * ro)]
		front = [k.bm.verts.new(B((x, y, dd))) for x, y in quad]
		back = [k.bm.verts.new(B((x, y, -dd))) for x, y in quad]
		faces = [k.bm.faces.new(front), k.bm.faces.new(list(reversed(back)))]
		for a in range(4):
			b = (a + 1) % 4
			faces.append(k.bm.faces.new([front[b], front[a], back[a], back[b]]))
		bmesh.ops.recalc_face_normals(k.bm, faces=faces)
		k.paint(faces, "stone" if key else ("brick" if i % 2 else "brick_dark"), (0.35, 1.0), y_range=(1.8, 3.5))
		# the wall over the ring, up to the ceiling
		top = 3.5
		x0, x1 = max(-1.0, s0 * ro), min(1.0, s1 * ro)
		if x1 - x0 > 0.01:
			for sgn in (1, -1):
				zz = sgn * (d - 0.01)
				q = [(x0, cy + c0 * ro, zz), (x1, cy + c1 * ro, zz), (x1, top, zz), (x0, top, zz)]
				f = k.bm.faces.new([k.bm.verts.new(B(v)) for v in (q if sgn > 0 else reversed(q))])
				k.paint([f], "brick_dark" if i % 3 else "brick", (0.5, 0.95), y_range=(1.8, 3.6))
	# a soldier course over the ring's shoulders, either side, so the spandrel reads as coursed brick
	for y in (3.0, 3.25):
		k.rbox((0, y, 0), (2.0, 0.02, d * 2 - 0.01), 0.0, "stone", grad=(0.2, 0.5))
	return p


# The planks nailed across the arch: (y, half length, width, tilt in degrees, x shift, swatch).
PLANKS = [
	(0.2, 0.98, 0.2, 1.5, 0.0, "oak_dark"), (0.47, 0.95, 0.22, -2.0, -0.03, "timber"), (0.76, 0.99, 0.19, 0.8, 0.02, "oak"),
	(1.04, 0.93, 0.23, 3.0, 0.04, "oak_dark"), (1.33, 0.98, 0.2, -1.2, -0.02, "timber"), (1.6, 0.96, 0.21, 2.2, 0.0, "oak_dark"),
	(1.88, 0.99, 0.2, -2.6, 0.03, "oak"), (2.15, 0.94, 0.22, 1.0, -0.04, "timber"), (2.42, 0.97, 0.19, -1.5, 0.02, "oak_dark"),
	(2.66, 0.9, 0.18, 2.5, 0.0, "timber"),
]
PLANK_Z = ARCH_D + 0.02


def cellar_boards() -> Piece:
	"""The boards across the doorway, about the foot of their box (2.0 x 3.5 x 0.24), the cellar at +z:
	ten rough planks nailed over the arch with gaps between, two braces, nail heads; the dark behind them."""
	p = Piece("cellar_boards")
	k = p.k()
	for y, half, w, tilt, dx, sw in PLANKS:
		dy = math.tan(math.radians(tilt)) * half
		beam(k, (dx - half, y - dy, PLANK_Z), (dx + half, y + dy, PLANK_Z), w, 0.032, sw, bevel=0.006, grad=(0.15, 0.95), hint=(0.0, 0.0, 1.0), y_range=(0.0, 2.9))
		for sx in (-1, 1):
			for off in (-0.05, 0.05):
				nail(k, dx + sx * (half - 0.07), y + sx * dy * 0.9 + off, PLANK_Z + 0.017)
	beam(k, (-0.7, 0.25, PLANK_Z + 0.034), (0.62, 2.5, PLANK_Z + 0.034), 0.15, 0.03, "oak", bevel=0.006, grad=(0.2, 0.95), hint=(0.0, 0.0, 1.0))
	beam(k, (0.74, 0.5, PLANK_Z + 0.034), (0.3, 1.5, PLANK_Z + 0.034), 0.13, 0.03, "timber", bevel=0.006, grad=(0.2, 0.95), hint=(0.0, 0.0, 1.0))
	# the dark beyond: a sooty sheet behind the planks, and upright boards on the workings' side
	q = [(-0.9, 0.0, PLANK_Z - 0.02), (0.9, 0.0, PLANK_Z - 0.02), (0.9, 2.74, PLANK_Z - 0.02), (-0.9, 2.74, PLANK_Z - 0.02)]
	f = k.bm.faces.new([k.bm.verts.new(B(v)) for v in q])
	k.paint([f], "soot", (0.1, 0.3))
	for i in range(8):
		x = -0.77 + i * 0.22
		k.rbox((x, 1.37, ARCH_D - 0.03), (0.2, 2.74, 0.03), 0.005, "oak_dark" if i % 2 else "timber", grad=(0.05, 0.6))
	for y in (0.6, 1.9):
		k.rbox((0, y, ARCH_D - 0.06), (1.74, 0.12, 0.03), 0.005, "timber", grad=(0.2, 0.7), y_range=(0.0, 2.74))
	return p


def board_stubs() -> Piece:
	"""What the pulled-off boards leave on the arch, same origin: splintered ends still nailed to the brick."""
	p = Piece("board_stubs")
	k = p.k()
	rng = np.random.default_rng(5)
	for y, half, w, tilt, dx, sw in PLANKS:
		for sx in (-1, 1):
			if rng.random() < 0.25:
				continue
			x_out = dx + sx * half
			ln = 0.1 + 0.1 * rng.random()
			x_in = x_out - sx * ln
			dy = math.tan(math.radians(tilt)) * half * sx
			beam(k, (x_out, y + dy, PLANK_Z), (x_in, y + dy * 0.8, PLANK_Z), w, 0.032, sw, bevel=0.005, grad=(0.2, 0.95), hint=(0.0, 0.0, 1.0), y_range=(0.0, 2.9))
			# the break: two or three pale splinters past the stub's end
			for j in range(3):
				oy = (j - 1) * w * 0.3
				tip = x_in - sx * (0.05 + 0.09 * rng.random())
				k.lathe([(w * 0.14, 0.0), (0.0, abs(tip - x_in))], "timber_split", 3, c=(x_in, y + dy * 0.8 + oy, PLANK_Z), xf=rot("z", 90.0 * sx),
					grad=(0.4, 1.0), cap_bottom=False, soft=False)
			nail(k, x_out - sx * 0.06, y + dy, PLANK_Z + 0.017)
	return p


def loose_boards() -> Piece:
	"""The planks on the cellar's floor once pulled, same origin (the doorway's foot, the cellar at +z)."""
	p = Piece("loose_boards")
	k = p.k()
	rng = np.random.default_rng(9)
	lay = [(-0.25, 0.75, 20.0, "oak_dark"), (0.2, 0.95, -12.0, "timber"), (-0.1, 1.2, 4.0, "oak"), (0.35, 1.45, 33.0, "oak_dark"),
		(-0.4, 1.55, -25.0, "timber"), (0.05, 1.8, 8.0, "oak_dark"), (0.5, 0.7, 75.0, "oak")]
	for i, (x, z, yaw, sw) in enumerate(lay):
		ln = 0.75 + 0.2 * rng.random()
		ca, sa = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
		y = 0.02 + 0.035 * (i % 3)
		a = (x - ca * ln, y, z + sa * ln)
		b = (x + ca * ln, y + 0.03 * (i % 2), z - sa * ln)
		beam(k, a, b, 0.2, 0.032, sw, bevel=0.006, grad=(0.25, 0.95), y_range=(0.0, 0.2))
		k.lathe([(0.03, 0.0), (0.0, 0.1)], "timber_split", 3, c=b, xf=rot("y", yaw) @ rot("z", -90.0), grad=(0.4, 1.0), cap_bottom=False, soft=False)
		k.tube([(x, y + 0.016, z), (x + 0.01, y + 0.05, z), (x + 0.03, y + 0.065, z + 0.01)], 0.004, "rust", sides=3, grad=(0.3, 0.9))
	# two that stayed leaning on the jamb
	beam(k, (-0.82, 0.0, 0.5), (-0.9, 1.7, 0.24), 0.2, 0.032, "oak_dark", bevel=0.006, grad=(0.15, 0.95))
	beam(k, (0.7, 0.0, 0.62), (0.88, 1.35, 0.25), 0.19, 0.032, "timber", bevel=0.006, grad=(0.15, 0.95))
	return p


def hatch_ladder() -> Piece:
	"""The hatch's ladder from below: the origin at its foot on the ladder's line (the wall 0.06 m behind,
	at -z), 3.7 m up to the freezer's floor. Flat iron stiles 0.6 m apart, round rungs, stand-off brackets."""
	p = Piece("hatch_ladder")
	k = p.k()
	h = 3.7
	for sx in (-1, 1):
		k.rbox((sx * 0.3, h / 2, 0.0), (0.016, h, 0.055), 0.004, "rust", grad=(0.1, 1.0))
		for y in (0.5, 1.7, 2.9):
			k.rbox((sx * 0.3, y, -0.04), (0.05, 0.05, 0.07), 0.006, "iron", grad=(0.3, 0.9), y_range=(0.0, h))
			k.rbox((sx * 0.3, y, -0.068), (0.1, 0.12, 0.012), 0.004, "rust_pale", grad=(0.3, 0.9), y_range=(0.0, h))
	y = 0.3
	i = 0
	while y < h - 0.05:
		k.tube([(-0.3, y, 0.0), (0.0, y - 0.006 * (i % 3 == 1), 0.0), (0.3, y, 0.0)], 0.013, "rust" if i % 4 else "rust_pale", sides=5, grad=(0.3, 1.0), caps=False,
			y_range=(0.0, h))
		y += 0.3
		i += 1
	return p


def hatch_collar() -> Piece:
	"""The hatch's opening from below: the origin under the opening's middle at the cellar's ceiling. A
	header across its south side between the two trimmer joists, board linings up the hole, a rime of frost."""
	p = Piece("hatch_collar")
	k = p.k()
	beam(k, (-0.76, -0.11, 0.77), (0.76, -0.11, 0.77), 0.14, 0.22, "oak", bevel=0.014, grad=(0.1, 0.8))
	for sx in (-1, 1):
		k.rbox((sx * 0.715, 0.04, 0.0), (0.03, 0.3, 1.4), 0.004, "oak_dark", grad=(0.2, 0.8))
		k.rbox((sx * 0.74, -0.05, 0.74), (0.06, 0.08, 0.012), 0.003, "rust", grad=(0.3, 0.9))  # a joist hanger's strap
	k.rbox((0.0, 0.04, 0.715), (1.4, 0.3, 0.03), 0.004, "oak_dark", grad=(0.2, 0.8))
	# frost creeping down from the freezer: a pale lip and a few icicles
	k.rbox((0.0, -0.005, 0.69), (1.3, 0.03, 0.03), 0.01, "label", soft=True, grad=(0.6, 1.0))
	rng = np.random.default_rng(3)
	for i in range(9):
		x = -0.6 + 1.2 * i / 8 + 0.04 * (rng.random() - 0.5)
		ln = 0.05 + 0.13 * rng.random()
		k.lathe([(0.014, 0.0), (0.0, ln)], "label", 4, c=(x, -0.01, 0.69), xf=rot("x", 180.0), grad=(0.7, 1.0), cap_bottom=False)
	return p


def bottle_cluster() -> Piece:
	"""A few forgotten bottles on the floor: three standing, one on its side."""
	p = Piece("bottle_cluster")
	k = p.k()
	bottle(k, (-0.08, 0, 0.02), "glass_dusty")
	bottle(k, (0.03, 0, -0.07), "glass_green")
	bottle(k, (0.09, 0, 0.06), "glass_dusty", cork=False)
	bottle(k, (-0.16, 0.04, 0.16), "glass_green", xf=rot("y", 35.0) @ rot("z", 90.0))
	return p


# --- The workings ------------------------------------------------------------------------------------

def prop_into(k: Kit, x: float, z: float, h: float, r: float, lean=(0.0, 0.0), seed: int = 0) -> None:
	"""A pit prop: a barked-off round timber standing at (x, z), h tall, a split down it, a foot block and
	a pair of wedges under the cap."""
	xf = rot("z", lean[0]) @ rot("x", lean[1])
	k.lathe([(r * 1.08, 0.0), (r, h * 0.3), (r * 0.94, h * 0.7), (r * 0.9, h)], "timber", 8, c=(x, 0, z), xf=xf, grad=(0.08, 1.0), turn=0.5 * seed)
	k.rbox((x + r * 0.93, h * 0.55, z), (0.012, h * 0.5, 0.014), 0.0, "soot", xf=xf, grad=(0.1, 0.3))
	k.rbox((x, 0.03, z), (r * 3.0, 0.06, r * 2.8), 0.01, "oak_dark", grad=(0.1, 0.5))


def mine_post() -> Piece:
	"""A chamber prop: 3.2 m, 0.22 across (its cap beam rests on it)."""
	p = Piece("mine_post")
	k = p.k()
	prop_into(k, 0, 0, 3.08, 0.1)
	for sz in (-1, 1):
		k.rbox((0, 3.105, sz * 0.05), (0.2, 0.05, 0.09), 0.008, "timber_split" if sz > 0 else "oak_dark", xf=rot("z", sz * 6.0), grad=(0.3, 0.9))
	return p


def cap_into(k: Kit, half: float, w: float, d: float, sag: float, axis: str, cracked: bool) -> None:
	"""A cap beam hung from y = 0 (its foot) to y = d, `half` each way along `axis`, sagging in the middle."""
	n = 4
	pts = []
	for i in range(n + 1):
		t = -1.0 + 2.0 * i / n
		y = d / 2 - sag * (1 - t * t)
		pts.append((t * half, y, 0.0) if axis == "x" else (0.0, y, t * half))
	for i, (a, b) in enumerate(zip(pts[:-1], pts[1:])):
		beam(k, a, b, w, d, "timber" if i % 2 else "oak_dark", bevel=0.02, grad=(0.1, 0.9))
	if cracked:
		m = pts[n // 2]
		k.rbox((m[0], m[1], m[2]), ((0.07, d + 0.03, w + 0.03) if axis == "x" else (w + 0.03, d + 0.03, 0.07)), 0.006, "rust", grad=(0.3, 0.9))
		k.lathe([(0.03, 0.0), (0.0, 0.16)], "timber_split", 3, c=(m[0] + (0.1 if axis == "x" else 0.0), m[1] - d / 2, m[2] + (0.1 if axis == "z" else 0.0)),
			xf=rot("x", 150.0), grad=(0.4, 1.0), cap_bottom=False, soft=False)


def mine_cap() -> Piece:
	"""A chamber cap beam: 6.8 m along x, 0.24 deep, about the middle of its foot; sagging and strapped."""
	p = Piece("mine_cap")
	cap_into(p.k(), 3.4, 0.26, 0.24, 0.07, "x", True)
	return p


def tunnel_post() -> Piece:
	p = Piece("tunnel_post")
	prop_into(p.k(), 0, 0, 1.12, 0.085, seed=1)
	return p


def tunnel_cap() -> Piece:
	"""A crawl's cap beam: 3.7 m along z, 0.16 deep."""
	p = Piece("tunnel_cap")
	cap_into(p.k(), 1.85, 0.2, 0.16, 0.025, "z", False)
	return p


def mine_track() -> Piece:
	"""The rail: 6.6 m along z about the origin (the middle of the run on the floor), 0.7 m gauge, twelve
	rotten sleepers 0.55 m apart, dog spikes. One rail has parted and kicked up."""
	p = Piece("mine_track")
	k = p.k()
	rng = np.random.default_rng(21)
	for i in range(12):
		z = 3.1 - i * 0.55
		broken = i in (4, 9)
		ln = 1.0 if not broken else 0.62
		yaw = (rng.random() - 0.5) * 9.0
		k.rbox(((0.0 if not broken else -0.19), 0.03, z), (ln, 0.07, 0.17), 0.012, "oak_dark" if i % 3 else "timber", xf=rot("y", yaw), grad=(0.1, 0.9))
		if broken:
			k.lathe([(0.05, 0.0), (0.0, 0.14)], "timber_split", 3, c=(0.12, 0.03, z), xf=rot("z", -90.0), grad=(0.4, 1.0), cap_bottom=False, soft=False)
		for sx in (-1, 1):
			if broken and sx > 0:
				continue
			k.rbox((sx * 0.35 + 0.045, 0.085, z + 0.03), (0.03, 0.03, 0.03), 0.005, "iron", grad=(0.3, 0.9))
	for sx in (-1, 1):
		x = sx * 0.35
		if sx < 0:
			for a, b in (((x, 0.1, -3.3), (x, 0.1, 3.3)),):
				beam(k, a, b, 0.035, 0.07, "rust", bevel=0.006, grad=(0.2, 1.0))
			beam(k, (x, 0.136, -3.3), (x, 0.136, 3.3), 0.05, 0.012, "rust_pale", bevel=0.003, grad=(0.5, 1.0))
		else:
			beam(k, (x, 0.1, -3.3), (x, 0.1, 0.9), 0.035, 0.07, "rust", bevel=0.006, grad=(0.2, 1.0))
			beam(k, (x, 0.136, -3.3), (x, 0.136, 0.9), 0.05, 0.012, "rust_pale", bevel=0.003, grad=(0.5, 1.0))
			beam(k, (x + 0.02, 0.1, 1.05), (x + 0.16, 0.2, 3.25), 0.035, 0.07, "rust", bevel=0.006, grad=(0.2, 1.0))
			k.rbox((x, 0.1, 0.92), (0.012, 0.09, 0.2), 0.003, "iron", grad=(0.3, 0.9))  # a fishplate hanging on one bolt
	return p


def coal_cart() -> Piece:
	"""The coal tub: about the foot of its box (0.9 x 0.8 x 1.3, the box's foot 0.15 m over the floor, so
	its wheels reach down to the rail at y = -0.02). A tapered plank body in iron straps, flanged wheels,
	a coupling hook each end, half a load of coal."""
	p = Piece("coal_cart")
	k = p.k()
	rng = np.random.default_rng(13)
	y0, y1 = 0.14, 0.78
	bx, bz, tx, tz = 0.31, 0.5, 0.43, 0.63
	bot = [(-bx, y0, bz), (bx, y0, bz), (bx, y0, -bz), (-bx, y0, -bz)]
	top = [(-tx, y1, tz), (tx, y1, tz), (tx, y1, -tz), (-tx, y1, -tz)]
	vb = [k.bm.verts.new(B(v)) for v in bot]
	vt = [k.bm.verts.new(B(v)) for v in top]
	faces = [k.bm.faces.new(list(reversed(vb)))]
	for i in range(4):
		j = (i + 1) % 4
		faces.append(k.bm.faces.new([vb[i], vb[j], vt[j], vt[i]]))
	bmesh.ops.recalc_face_normals(k.bm, faces=faces)
	k.paint(faces, "rust", (0.12, 0.95))
	# the rim, the corner irons and two straps
	for a, b in zip(top, top[1:] + top[:1]):
		beam(k, a, b, 0.05, 0.05, "iron", bevel=0.008, grad=(0.5, 1.0))
	for (b0, t0) in zip(bot, top):
		beam(k, (b0[0] * 1.02, b0[1], b0[2] * 1.02), (t0[0] * 1.02, t0[1], t0[2] * 1.02), 0.05, 0.05, "rust_pale", bevel=0.006, grad=(0.15, 0.95))
	for f in (-0.33, 0.33):
		for sx in (-1, 1):
			beam(k, (sx * (bx + 0.012), y0, f * bz * 2 * 0.5), (sx * (tx + 0.012), y1, f * tz * 2 * 0.5), 0.06, 0.012, "iron", bevel=0.003, grad=(0.2, 0.95), hint=(1.0, 0.0, 0.0))
			for t in (0.2, 0.5, 0.8):
				k.rbox((sx * (bx + (tx - bx) * t + 0.022), y0 + (y1 - y0) * t, f * (bz + (tz - bz) * t)), (0.016, 0.022, 0.022), 0.004, "rust_pale", grad=(0.4, 0.9))
	# the frame and axles, the wheels on the rail
	for sx in (-1, 1):
		k.rbox((sx * 0.2, 0.1, 0.0), (0.07, 0.08, 1.16), 0.01, "oak_dark", grad=(0.1, 0.6))
	for z in (-0.36, 0.36):
		k.tube([(-0.39, 0.12, z), (0.39, 0.12, z)], 0.022, "iron", sides=6, grad=(0.3, 0.9))
		for sx in (-1, 1):
			turn = rot("z", 90.0 * sx)
			k.lathe([(0.05, -0.03), (0.14, -0.025), (0.14, 0.02), (0.165, 0.024), (0.165, 0.036), (0.05, 0.04)], "rust", 10, c=(sx * 0.35, 0.12, z), xf=turn,
				grad=(0.2, 0.95), soft=False)
			k.lathe([(0.05, 0.04), (0.035, 0.06), (0.0, 0.062)], "iron", 6, c=(sx * 0.35, 0.12, z), xf=turn, grad=(0.3, 0.9), cap_bottom=False)
	for sz in (-1, 1):
		k.rbox((0.0, 0.2, sz * (bz + 0.06)), (0.16, 0.07, 0.1), 0.012, "iron", grad=(0.2, 0.8))
		k.tube([(0.0, 0.2, sz * (bz + 0.1)), (0.0, 0.2, sz * (bz + 0.2)), (0.0, 0.25, sz * (bz + 0.24)), (0.0, 0.3, sz * (bz + 0.2))], 0.016, "rust_pale", sides=5,
			grad=(0.3, 0.9))
	# the load: a bed of slack and lumps on it
	heap(k, (0.0, y1 - 0.1, 0.0), tx - 0.04, 0.2, tz - 0.05, tz - 0.05, "coal", rng, sides=10, rings=3, grad=(0.3, 1.0), rough=0.2)
	for _ in range(12):
		a, rr = rng.random() * 6.283, rng.random() * 0.3
		rock(k, (math.cos(a) * rr * 0.9, y1 + 0.0 + 0.1 * (1 - rr / 0.3), math.sin(a) * rr * 1.5), 0.05 + 0.05 * rng.random(), "coal", rng, grad=(0.3, 1.0))
	return p


def gallery_set() -> Piece:
	"""The caved-in gallery's mouth: about the middle of its sill, the gallery running off to -x. Two
	props leaning in, 1.7 m apart along z, a lintel snapped in the middle, a plank hanging by one nail."""
	p = Piece("gallery_set")
	k = p.k()
	prop_into(k, 0.0, -0.85, 3.12, 0.095, lean=(0.0, 2.0), seed=2)
	prop_into(k, 0.0, 0.85, 3.02, 0.095, lean=(0.0, -3.0), seed=3)
	beam(k, (0.0, 3.25, -1.02), (0.0, 3.04, -0.06), 0.24, 0.2, "timber", bevel=0.02, grad=(0.2, 0.9))
	beam(k, (0.0, 3.17, 1.02), (0.0, 2.9, 0.1), 0.24, 0.2, "oak_dark", bevel=0.02, grad=(0.2, 0.9))
	for z, sgn in ((-0.06, 1), (0.1, -1)):
		for j in range(3):
			k.lathe([(0.04, 0.0), (0.0, 0.14 + 0.05 * j)], "timber_split", 3, c=(0.03 * (j - 1), 3.0 - 0.06 * (sgn < 0), z), xf=rot("x", 80.0 * sgn), grad=(0.4, 1.0),
				cap_bottom=False, soft=False)
	beam(k, (0.13, 3.0, -0.6), (0.14, 1.75, -0.48), 0.16, 0.025, "oak_dark", bevel=0.005, grad=(0.15, 0.9), hint=(1.0, 0.0, 0.0))
	return p


def gallery_rubble() -> Piece:
	"""The fall that chokes the gallery: about the gallery's middle on the floor (it is 3 m along x, 2 m
	along z; the far end at -x). A scree rising to the back wall, fallen roof slabs, a prop snapped under it."""
	p = Piece("gallery_rubble")
	k = p.k()
	rng = np.random.default_rng(31)
	heap(k, (-0.95, 0.0, 0.0), 0.75, 1.5, 1.0, 1.0, "rock", rng, sides=12, rings=4, grad=(0.1, 0.95), rough=0.22)
	heap(k, (-0.05, 0.0, 0.05), 0.6, 0.72, 0.92, 0.92, "rock_pale", rng, sides=10, rings=3, grad=(0.1, 0.9), rough=0.25)
	heap(k, (0.62, 0.0, 0.15), 0.34, 0.3, 0.55, 0.5, "rock", rng, sides=9, rings=2, grad=(0.1, 0.8), rough=0.25)
	for _ in range(26):
		x = -1.45 + 2.5 * rng.random() ** 1.3
		z = (rng.random() - 0.5) * 1.8
		top = max(0.05, 1.5 * max(0.0, 1 - (x + 1.45) / 2.3) ** 1.2 * (1 - (abs(z) / 1.05) ** 2))
		r = 0.1 + 0.2 * rng.random() * (0.5 + 0.5 * (1 - (x + 1.45) / 2.5))
		rock(k, (x, top * (0.75 + 0.3 * rng.random()), z), r, "coal" if rng.random() < 0.22 else ("rock_pale" if rng.random() < 0.5 else "rock"), rng,
			grad=(0.15, 1.0))
	# roof slabs come down edge-on against the back
	for x, z, yaw, tilt in ((-1.3, -0.5, 10.0, 62.0), (-1.2, 0.45, -20.0, 70.0), (-0.7, 0.0, 40.0, 38.0)):
		k.rbox((x, 1.35 + 0.3 * rng.random(), z), (0.9, 0.12, 0.7), 0.03, "rock_pale", xf=rot("y", yaw) @ rot("z", tilt), grad=(0.2, 1.0))
	# the broken prop askew across it
	beam(k, (0.2, 0.75, -1.0), (0.05, 1.5, 0.15), 0.17, 0.17, "timber", bevel=0.03, grad=(0.15, 0.95))
	beam(k, (0.3, 0.28, 0.95), (0.12, 0.95, 0.3), 0.17, 0.17, "oak_dark", bevel=0.03, grad=(0.15, 0.95))
	for c, turn in (((0.05, 1.5, 0.15), -35.0), ((0.12, 0.95, 0.3), 150.0)):
		for j in range(3):
			k.lathe([(0.035, 0.0), (0.0, 0.16 + 0.05 * j)], "timber_split", 3, c=(c[0] + 0.03 * (j - 1), c[1], c[2]), xf=rot("x", turn + 14.0 * j), grad=(0.4, 1.0),
				cap_bottom=False, soft=False)
	decal_floor(p.k(DECAL), "coal_scatter", 1.0, 0.0, 1.1, 1.7, yaw=90.0)
	return p


def coal_heap() -> Piece:
	"""A coal heap, 1.2 x 0.5 x 1.2: a mound of slack, lumps on and round it, a skirt of dust."""
	p = Piece("coal_heap")
	k = p.k()
	rng = np.random.default_rng(41)
	heap(k, (0, 0, 0), 0.56, 0.44, 0.56, 0.56, "coal", rng, sides=12, rings=4, grad=(0.2, 1.0), rough=0.2)
	for _ in range(16):
		a, rr = rng.random() * 6.283, 0.1 + 0.5 * rng.random()
		y = max(0.03, 0.42 * (1 - (rr / 0.58) ** 1.5))
		rock(k, (math.cos(a) * rr, y, math.sin(a) * rr), 0.045 + 0.07 * rng.random(), "coal", rng, grad=(0.3, 1.0))
	decal_floor(p.k(DECAL), "coal_scatter", 0.0, 0.0, 1.5, 1.5)
	return p


def pickaxe() -> Piece:
	"""A pick left leaning on a sawn-off prop: 1 m tall, inside 0.5 x 0.45."""
	p = Piece("pickaxe")
	k = p.k()
	k.lathe([(0.1, 0.0), (0.095, 0.36), (0.085, 0.38)], "timber", 8, c=(0.0, 0, -0.08), grad=(0.1, 0.9))
	k.lathe([(0.085, 0.38), (0.0, 0.385)], "timber_split", 8, c=(0.0, 0, -0.08), grad=(0.5, 0.9), cap_bottom=False)
	a, b = (0.02, 0.0, 0.17), (-0.01, 0.94, -0.06)
	beam(k, a, b, 0.045, 0.034, "oak", bevel=0.012, grad=(0.15, 1.0))
	# the head: a curved bar across the top, pointed both ends
	pts = []
	for i in range(9):
		t = -1.0 + 2.0 * i / 8
		pts.append((b[0] + t * 0.24, b[1] - 0.02 - 0.09 * t * t, b[2] + 0.004))
	k.tube(pts, [0.005, 0.014, 0.019, 0.022, 0.026, 0.022, 0.019, 0.014, 0.005], "rust", sides=5, grad=(0.3, 1.0), y_range=(0.75, 0.95))
	k.rbox((b[0], b[1] - 0.02, b[2] + 0.004), (0.07, 0.065, 0.06), 0.012, "iron", grad=(0.4, 0.9))
	return p


def miner_helmet() -> Piece:
	"""An old pit helmet on the floor (0.3 x 0.16 x 0.34), tipped on its brim, its lamp on the front."""
	p = Piece("miner_helmet")
	k = p.k()
	tip = rot("x", -14.0) @ rot("z", 8.0)
	k.lathe([(0.15, 0.0), (0.152, 0.012), (0.118, 0.022), (0.115, 0.07), (0.095, 0.115), (0.05, 0.142), (0.0, 0.15)], "helmet", 10, c=(0, 0.012, 0.0), scale=(0.95, 1.1),
		xf=tip, grad=(0.15, 1.0))
	k.rbox((0.0, 0.085, 0.0), (0.03, 0.15, 0.3), 0.012, "helmet", xf=tip @ move((0, 0.0, 0)), grad=(0.5, 1.0), soft=True)  # the crown's ridge
	k.rbox((0.0, 0.07, 0.132), (0.07, 0.06, 0.02), 0.006, "leather", xf=tip, grad=(0.3, 0.9))
	k.lathe([(0.03, 0.0), (0.034, 0.03), (0.02, 0.05), (0.014, 0.075)], "brass", 7, c=(0.0, 0.075, 0.15), xf=tip, grad=(0.3, 1.0))
	k.lathe([(0.012, 0.0), (0.04, 0.02), (0.042, 0.026)], "tin", 8, c=(0.0, 0.1, 0.165), xf=tip @ rot("x", 90.0), grad=(0.4, 1.0), cap_bottom=False)
	return p


def tunnel_lump() -> Piece:
	"""A rock bulge on the tunnel's wall: 2.0 x 1.2 x 0.65, the wall at -z. A slumped mass with a coal
	band, fallen pieces at its foot."""
	p = Piece("tunnel_lump")
	k = p.k()
	rng = np.random.default_rng(51)
	heap(k, (0.0, 0.0, -0.2), 0.98, 1.16, 0.5, 0.12, "rock", rng, sides=12, rings=4, grad=(0.1, 1.0), rough=0.2)
	heap(k, (-0.45, 0.0, -0.22), 0.5, 0.7, 0.52, 0.1, "rock_pale", rng, sides=9, rings=3, grad=(0.1, 0.9), rough=0.22)
	for _ in range(9):
		x = (rng.random() - 0.5) * 1.8
		rock(k, (x, 0.07 + 0.3 * rng.random() * (1 - abs(x)), 0.1 + 0.18 * rng.random()), 0.07 + 0.08 * rng.random(), "coal" if rng.random() < 0.4 else "rock", rng,
			grad=(0.2, 1.0))
	return p


def coal_spill() -> Piece:
	"""Spilt coal on the tunnel's floor, 2.0 x 0.9: dust, a low drift, lumps."""
	p = Piece("coal_spill")
	k = p.k()
	rng = np.random.default_rng(61)
	decal_floor(p.k(DECAL), "coal_scatter", 0.0, 0.0, 2.1, 1.0)
	heap(k, (-0.3, 0.0, 0.05), 0.5, 0.09, 0.3, 0.3, "coal", rng, sides=9, rings=2, grad=(0.3, 1.0), rough=0.25)
	for _ in range(15):
		rock(k, ((rng.random() - 0.5) * 1.8, 0.03, (rng.random() - 0.5) * 0.75), 0.03 + 0.045 * rng.random(), "coal", rng, grad=(0.3, 1.0))
	return p


def mine_lamp() -> Piece:
	"""An old safety lamp hung on an iron bracket: the origin at the lamp's middle, the wall about 0.3 m
	behind at -z. A brass font, a lit glass, a gauze chimney in a guard of rods, a hook."""
	p = Piece("mine_lamp")
	k = p.k()
	k.lathe([(0.05, -0.13), (0.058, -0.12), (0.058, -0.075), (0.045, -0.06)], "brass", 8, c=(0, 0, 0), grad=(0.2, 1.0))
	p.k(FLAME).lathe([(0.038, -0.06), (0.04, -0.03), (0.04, 0.01), (0.038, 0.03)], "label", 8, c=(0, 0, 0), grad=(0.3, 1.0), cap_bottom=False, cap_top=False)
	k.lathe([(0.046, 0.03), (0.046, 0.04), (0.034, 0.045), (0.03, 0.1), (0.034, 0.105), (0.02, 0.125), (0.0, 0.13)], "tin", 8, c=(0, 0, 0), grad=(0.3, 1.0), cap_bottom=False)
	for i in range(4):
		a = math.pi / 4 + i * math.pi / 2
		x, z = 0.05 * math.cos(a), 0.05 * math.sin(a)
		k.tube([(x, -0.06, z), (x, 0.035, z)], 0.004, "brass", sides=3, grad=(0.3, 0.9))
	k.tube([(0.0, 0.13, 0.0), (0.0, 0.16, 0.0), (0.0, 0.185, -0.02), (0.0, 0.2, -0.045)], 0.006, "iron", sides=4, grad=(0.3, 0.9))
	# the bracket: a plate on the wall, an arm out to a hook, a stay under it
	k.rbox((0.0, 0.16, -0.31), (0.09, 0.2, 0.015), 0.004, "rust", grad=(0.2, 0.9))
	beam(k, (0.0, 0.21, -0.31), (0.0, 0.21, -0.02), 0.02, 0.02, "iron", bevel=0.004, grad=(0.4, 0.9))
	beam(k, (0.0, 0.08, -0.31), (0.0, 0.2, -0.13), 0.016, 0.016, "rust", bevel=0.003, grad=(0.3, 0.9))
	return p


def mine_notice() -> Piece:
	"""The notice's board: 1.3 x 0.75, about its middle, its face to +z (the lettering is the game's own
	sign, a hair in front). Three weathered boards on two battens, a corner gone, hung on two iron straps."""
	p = Piece("mine_notice")
	k = p.k()
	for i, (y, w, sw) in enumerate(((-0.25, 0.245, "oak_dark"), (0.0, 0.245, "timber"), (0.25, 0.245, "oak_dark"))):
		half = 0.65 if i != 0 else 0.56
		beam(k, (-0.65, y - 0.004 * i, -0.012), (half, y + 0.006 * i, -0.012), w, 0.022, sw, bevel=0.006, grad=(0.2, 0.95), hint=(0.0, 0.0, 1.0), y_range=(-0.4, 0.4))
	for sx in (-1, 1):
		k.rbox((sx * 0.5, 0.0, -0.032), (0.08, 0.7, 0.02), 0.005, "oak_dark", grad=(0.2, 0.8))
		k.rbox((sx * 0.45, 0.43, -0.012), (0.04, 0.16, 0.008), 0.002, "rust", grad=(0.3, 0.9))
		for y in (-0.25, 0.0, 0.25):
			nail(k, sx * 0.5, y, 0.0)
	k.lathe([(0.03, 0.0), (0.0, 0.12)], "timber_split", 3, c=(0.56, -0.27, -0.012), xf=rot("z", -100.0), grad=(0.4, 1.0), cap_bottom=False, soft=False)
	return p


def tunnel_mouth() -> Piece:
	"""The tunnel's mouth: the origin on the wall's line at the middle of its 2 m gap. A heavy lintel at
	the crawl's height on two stub props, and dry-stone packing from it to the roof."""
	p = Piece("tunnel_mouth")
	k = p.k()
	rng = np.random.default_rng(71)
	d = ARCH_D
	for sx in (-1, 1):
		k.lathe([(0.1, 0.0), (0.09, 1.3)], "timber", 8, c=(sx * 0.9, 0, 0.0), grad=(0.1, 0.9))
	beam(k, (-1.04, 1.42, 0.0), (1.04, 1.4, 0.0), 0.4, 0.24, "oak_dark", bevel=0.03, grad=(0.3, 1.0), y_range=(1.0, 1.6))
	y = 1.53
	row = 0
	while y < 3.5:
		h = min(0.2 + 0.1 * rng.random(), 3.52 - y)
		x = -1.0
		while x < 1.0:
			w = min(0.3 + 0.3 * rng.random(), 1.0 - x)
			if 1.0 - (x + w) < 0.12:
				w = 1.0 - x
			k.rbox((x + w / 2, y + h / 2, 0.0), (w - 0.012, h - 0.012, d * 2 + 0.03 * rng.random()), 0.02, "rock_pale" if rng.random() < 0.4 else ("coal" if rng.random() < 0.12 else "rock"),
				grad=(0.25, 1.0), y_range=(1.3, 3.7))
			x += w
		k.rbox((0.0, y + h / 2, 0.0), (2.0, h, d * 2 - 0.06), 0.0, "soot", grad=(0.1, 0.3))
		y += h
		row += 1
	return p


def timber_stack() -> Piece:
	"""Spare pit props stacked by the wall: 1.7 m long along z, 0.6 across, three high."""
	p = Piece("timber_stack")
	k = p.k()
	rows = [(0.1, (-0.2, 0.0, 0.2)), (0.27, (-0.1, 0.1)), (0.44, (0.0,))]
	i = 0
	for y, xs in rows:
		for x in xs:
			k.lathe([(0.095, -0.85 + 0.05 * (i % 3)), (0.088, 0.8 - 0.06 * (i % 2))], "timber" if i % 2 else "oak_dark", 7, c=(x, y, 0.0), xf=rot("x", 90.0) @ rot("y", 5.0 * (i % 3 - 1)),
				grad=(0.2, 1.0), turn=0.3 * i)
			i += 1
	for z in (-0.5, 0.5):
		k.rbox((0.0, 0.02, z), (0.7, 0.04, 0.08), 0.008, "oak_dark", grad=(0.1, 0.5))
	return p


def mine_bucket() -> Piece:
	"""A dented tin bucket of coal and a shovel leaning in it."""
	p = Piece("mine_bucket")
	k = p.k()
	rng = np.random.default_rng(81)
	k.lathe([(0.1, 0.0), (0.105, 0.01), (0.14, 0.27), (0.146, 0.275), (0.146, 0.285), (0.132, 0.285)], "tin", 9, c=(0, 0, 0), grad=(0.1, 1.0), cap_top=False)
	heap(k, (0.0, 0.2, 0.0), 0.13, 0.1, 0.13, 0.13, "coal", rng, sides=8, rings=2, grad=(0.3, 1.0), rough=0.25)
	k.tube([(-0.146, 0.27, 0.0), (-0.11, 0.38, 0.03), (0.0, 0.42, 0.045), (0.11, 0.38, 0.03), (0.146, 0.27, 0.0)], 0.006, "iron", sides=4, grad=(0.3, 0.9), caps=False)
	a, b = (0.06, 0.16, 0.02), (0.36, 1.02, -0.1)
	beam(k, a, b, 0.036, 0.036, "oak", bevel=0.012, grad=(0.2, 1.0))
	k.rbox((0.03, 0.12, 0.03), (0.2, 0.26, 0.02), 0.006, "rust", xf=rot("z", -19.0), grad=(0.2, 0.9))
	k.rbox(b, (0.12, 0.035, 0.035), 0.012, "oak_dark", xf=rot("z", -19.0), grad=(0.4, 0.9))
	return p


# --- Under the vault (models only: nothing places them yet; the tunnel is to end under the vault's floor) ---

def vault_underside() -> Piece:
	"""The vault's floor seen from the workings under it: a 2 x 2 m bay hung from the origin (the middle of
	its underside; the slab rises 0.25 m over it). Board-marked concrete between two steel joists, a spalled
	patch with the reinforcing bars showing."""
	p = Piece("vault_underside")
	k = p.k()
	k.rbox((0.0, 0.125, 0.0), (2.0, 0.25, 2.0), 0.004, "stone", grad=(0.35, 0.8))
	for i in range(5):  # the shuttering boards' ridges
		k.rbox((-0.8 + 0.4 * i, -0.004, 0.0), (0.012, 0.012, 1.96), 0.003, "lime", grad=(0.3, 0.7))
	for sx in (-1, 1):  # steel joists: a flange and a web
		k.rbox((sx * 0.93, -0.11, 0.0), (0.14, 0.02, 2.0), 0.004, "iron", grad=(0.2, 0.8))
		k.rbox((sx * 0.93, -0.05, 0.0), (0.02, 0.11, 2.0), 0.003, "rust", grad=(0.2, 0.9))
		for z in (-0.8, -0.3, 0.3, 0.8):
			k.lathe([(0.016, 0.0), (0.012, 0.012), (0.0, 0.014)], "rust_pale", 6, c=(sx * (0.93 - 0.045), -0.12, z), xf=rot("x", 180.0), grad=(0.4, 0.9), cap_bottom=False)
	# the spall: a shallow dark scar, bars across it both ways, crumbs hanging at its lip
	k.rbox((0.25, -0.002, -0.2), (0.7, 0.01, 0.55), 0.004, "soot", grad=(0.5, 1.0))
	for i in range(4):
		z = -0.4 + 0.13 * i
		k.tube([(-0.12, -0.012, z), (0.25, -0.02 - 0.006 * (i % 2), z + 0.01), (0.62, -0.012, z)], 0.011, "rust", sides=5, grad=(0.3, 1.0), caps=False)
	for i in range(4):
		x = 0.0 + 0.17 * i
		k.tube([(x, -0.03, -0.48), (x + 0.01, -0.036, -0.2), (x, -0.03, 0.08)], 0.009, "rust_pale", sides=5, grad=(0.3, 1.0), caps=False)
	rng = np.random.default_rng(91)
	for _ in range(9):
		a = rng.random() * math.tau
		rock(k, (0.25 + 0.38 * math.cos(a), -0.012, -0.2 + 0.3 * math.sin(a)), 0.025 + 0.03 * rng.random(), "stone", rng, squash=(1.0, 0.4, 1.0), grad=(0.3, 0.9))
	return p


def drill_target() -> Piece:
	"""The mark where to drill: chalked on the ceiling, the origin at its middle on the ceiling's face. A
	rough ring 0.6 m across, a cross through it, an arrow's tick beside it."""
	p = Piece("drill_target")
	k = p.k()
	ring = []
	for i in range(19):
		a = math.tau * i / 18 * 0.97 + 0.2
		r = 0.3 + 0.012 * math.sin(i * 2.3)
		ring.append((r * math.cos(a), -0.004, r * math.sin(a)))
	k.tube(ring, 0.011, "paint_cream", sides=4, grad=(0.6, 1.0), caps=False, soft=False)
	for yaw, ln in ((45.0, 0.5), (-45.0, 0.46)):
		k.rbox((0.0, -0.004, 0.0), (ln, 0.006, 0.026), 0.002, "paint_cream", xf=rot("y", yaw), grad=(0.6, 1.0))
	k.rbox((0.47, -0.004, 0.0), (0.2, 0.006, 0.022), 0.002, "paint_cream", grad=(0.6, 1.0))
	for yaw in (35.0, -35.0):
		k.rbox((0.4, -0.004, 0.035 * (1 if yaw > 0 else -1)), (0.1, 0.006, 0.02), 0.002, "paint_cream", xf=rot("y", yaw), grad=(0.6, 1.0))
	return p


def crate_platform() -> Piece:
	"""Something to stand on under the mark: two old crates side by side with a deck of planks over them
	and a third as a step. 1.6 x 0.95 x 1.0 about the middle of its foot, the deck at 0.74 m, the step at +z."""
	p = Piece("crate_platform")
	k = p.k()

	def crate(cx: float, cz: float, w: float, h: float, d: float, sw: str, yaw: float) -> None:
		turn = rot("y", yaw)
		k.rbox((cx, h / 2, cz), (w - 0.03, h - 0.02, d - 0.03), 0.006, "oak_dark", xf=turn, grad=(0.1, 0.7))
		n = 3
		for i in range(n):
			y = h * (i + 0.5) / n
			k.rbox((cx, y, cz), (w, h / n - 0.03, d), 0.008, sw if i % 2 else "timber", xf=turn, grad=(0.2, 1.0))
		for sx in (-1, 1):
			for sz in (-1, 1):
				ca, sa = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
				lx, lz = sx * (w / 2 - 0.02), sz * (d / 2 - 0.02)
				k.rbox((cx + lx * ca + lz * sa, h / 2, cz - lx * sa + lz * ca), (0.06, h + 0.01, 0.06), 0.008, "oak", xf=turn, grad=(0.1, 1.0))

	crate(-0.4, -0.12, 0.74, 0.7, 0.62, "oak", 3.0)
	crate(0.4, -0.1, 0.74, 0.7, 0.62, "timber_split", -4.0)
	crate(0.1, 0.52, 0.56, 0.36, 0.4, "oak", 9.0)
	for i in range(4):  # the deck
		z = -0.4 + 0.2 * i
		k.rbox((0.0 + 0.03 * (i % 2), 0.72, z), (1.6 - 0.06 * (i % 3), 0.04, 0.18), 0.006, "timber" if i % 2 else "oak", xf=rot("y", 1.5 * (i - 1.5)), grad=(0.3, 1.0))
	for x in (-0.7, 0.72):
		nail(k, x, 0.73, -0.3)
	return p


def breach_rim() -> Piece:
	"""The hole drilled and broken up through the vault's floor, seen from below: the origin at its middle
	on the ceiling's face, 0.9 m across. A ragged lip of broken concrete, the cut bars bent down round it."""
	p = Piece("breach_rim")
	k = p.k()
	rng = np.random.default_rng(97)
	k.lathe([(0.47, 0.0), (0.43, 0.12), (0.45, 0.25)], "soot", 12, c=(0, 0, 0), grad=(0.3, 1.0), cap_bottom=False, cap_top=True, soft=False)
	for i in range(16):
		a = math.tau * i / 16 + 0.1 * rng.random()
		r = 0.5 + 0.07 * rng.random()
		rock(k, (r * math.cos(a), -0.01 - 0.03 * rng.random(), r * math.sin(a)), 0.07 + 0.06 * rng.random(), "stone", rng, squash=(1.0, 0.55, 1.0), grad=(0.3, 1.0))
	for i in range(7):
		a = math.tau * i / 7 + 0.4
		c, sn = math.cos(a), math.sin(a)
		drop = 0.16 + 0.14 * rng.random()
		k.tube([(0.5 * c, 0.03, 0.5 * sn), (0.4 * c, -0.03, 0.4 * sn), (0.36 * c, -drop * 0.6, 0.36 * sn), (0.39 * c, -drop, 0.39 * sn)], 0.011, "rust" if i % 2 else "rust_pale",
			sides=5, grad=(0.3, 1.0), caps=True)
	return p


def breach_rubble() -> Piece:
	"""What came down: broken concrete and dust on the floor under the hole, 1.3 m across, a bar or two in it."""
	p = Piece("breach_rubble")
	k = p.k()
	rng = np.random.default_rng(101)
	decal_floor(p.k(DECAL), "coal_dust", 0.0, 0.0, 1.6, 1.6)
	heap(k, (0.0, 0.0, 0.0), 0.5, 0.2, 0.45, 0.45, "stone", rng, sides=9, rings=3, grad=(0.3, 1.0), rough=0.3)
	for _ in range(14):
		a = rng.random() * math.tau
		r = 0.15 + 0.5 * rng.random()
		rock(k, (r * math.cos(a), 0.05 + 0.1 * rng.random() * (r < 0.4), r * math.sin(a)), 0.05 + 0.07 * rng.random(), "stone", rng, squash=(1.0, 0.6, 1.0), grad=(0.3, 1.0))
	k.tube([(-0.3, 0.05, 0.1), (0.0, 0.22, 0.0), (0.35, 0.3, -0.12)], 0.011, "rust", sides=5, grad=(0.3, 1.0))
	return p


def rope_ladder() -> Piece:
	"""A rope ladder hung from the origin (the hole's lip): 2.7 m down, 0.36 m wide, nine rungs, its foot coiled."""
	p = Piece("rope_ladder")
	k = p.k()
	h = 2.7
	for sx in (-1, 1):
		pts = [(sx * 0.18 + 0.012 * math.sin(i * 1.3 + sx), -h * i / 9, 0.02 * math.sin(i * 0.9)) for i in range(10)]
		pts.append((sx * 0.2, -h - 0.02, 0.08))
		k.tube(pts, 0.014, "straw", sides=5, grad=(0.3, 1.0), caps=True)
	for i in range(9):
		y = -0.25 - (h - 0.4) * i / 8
		k.tube([(-0.22, y, 0.02 * math.sin(i * 0.9 + 0.5)), (0.22, y + 0.01 * (i % 2), 0.02 * math.sin(i * 0.9 + 0.5))], 0.017, "oak" if i % 3 else "oak_dark", sides=6, grad=(0.3, 1.0))
	k.lathe([(0.02, 0.0), (0.03, 0.03), (0.02, 0.06)], "iron", 6, c=(-0.18, -0.03, 0.0), grad=(0.3, 0.9))
	k.lathe([(0.02, 0.0), (0.03, 0.03), (0.02, 0.06)], "iron", 6, c=(0.18, -0.03, 0.0), grad=(0.3, 0.9))
	return p


# --- Where the bank meets the workings: the bank was built on top, and nobody knew the mine was there ---

def bank_footing() -> Piece:
	"""The bank's foundation wall cutting across a gallery: 2.0 m wide, 3.2 m tall, about the middle of its
	foot, its face to +z and the wall 0.3 m thick behind it. Board-marked concrete poured straight onto the
	old floor, a spread footing at its foot, a cold joint, tie bars left sticking out, the rock packed round it."""
	p = Piece("bank_footing")
	k = p.k()
	rng = np.random.default_rng(113)
	k.rbox((0.0, 1.6, -0.15), (2.0, 3.2, 0.3), 0.006, "stone", grad=(0.3, 0.95))
	k.rbox((0.0, 0.17, 0.06), (2.0, 0.34, 0.5), 0.02, "lime", grad=(0.2, 0.7))  # the spread footing
	for i in range(1, 7):  # the shuttering's board marks
		k.rbox((0.0, 0.34 + 0.44 * i, 0.003), (1.98, 0.012, 0.01), 0.003, "lime", grad=(0.3, 0.8))
	k.rbox((0.0, 1.9, 0.004), (1.98, 0.03, 0.012), 0.004, "soot", grad=(0.6, 1.0))  # a cold joint between pours
	for x, y in ((-0.7, 2.5), (-0.1, 2.52), (0.55, 2.48), (-0.45, 1.2), (0.3, 1.22)):
		k.tube([(x, y, 0.0), (x + 0.01, y - 0.02, 0.1), (x + 0.03, y - 0.1, 0.16)], 0.009, "rust", sides=5, grad=(0.3, 1.0))
	for sx in (-1, 1):  # the old rock broken back to let it through
		for i in range(5):
			rock(k, (sx * (0.98 + 0.06 * rng.random()), 0.3 + 0.62 * i + 0.2 * rng.random(), 0.02), 0.12 + 0.08 * rng.random(), "rock" if i % 2 else "coal", rng,
				squash=(0.7, 1.0, 0.8), grad=(0.3, 1.0))
	for _ in range(6):
		rock(k, ((rng.random() - 0.5) * 1.8, 0.03, 0.36 + 0.2 * rng.random()), 0.04 + 0.05 * rng.random(), "stone", rng, grad=(0.3, 1.0))
	return p


def bank_pier() -> Piece:
	"""A brick pier of the bank's set down on the old rail: 0.7 x 0.7, 3.2 m tall, about the middle of its
	foot (the rail runs along z under it). A concrete pad poured over the sleepers, the rail bent up either
	side of it, engineering brick in courses, a stone cap under the bank's floor."""
	p = Piece("bank_pier")
	k = p.k()
	k.rbox((0.0, 0.1, 0.0), (1.0, 0.2, 1.0), 0.02, "lime", grad=(0.2, 0.8))
	n = 20
	ch = (3.2 - 0.2 - 0.16) / n
	for i in range(n):
		y = 0.2 + ch * (i + 0.5)
		off = 0.006 * (i % 2)
		k.rbox((off, y, -off), (0.7, ch - 0.012, 0.7), 0.006, "brick" if (i * 7) % 3 else "brick_dark", grad=(0.15, 1.0), y_range=(0.2, 3.04))
	k.rbox((0.0, 3.12, 0.0), (0.82, 0.16, 0.82), 0.012, "stone", grad=(0.3, 0.9))
	for sx in (-0.35, 0.35):  # the rail, kicked up where the pad was poured over it
		for sz in (-1, 1):
			k.tube([(sx, 0.2, sz * 0.5), (sx, 0.13, sz * 0.62), (sx + 0.03 * sz, 0.07, sz * 0.9), (sx, 0.05, sz * 1.2)], 0.028, "rust", sides=5, grad=(0.3, 1.0))
	k.rbox((0.05, 0.03, 0.78), (1.0, 0.06, 0.16), 0.01, "timber_split", xf=rot("y", 6.0), grad=(0.2, 0.9))
	k.rbox((-0.04, 0.03, -0.8), (1.0, 0.06, 0.16), 0.01, "timber", xf=rot("y", -4.0), grad=(0.2, 0.9))
	return p


def floor_mark(kind: str, cell: str, sx: float, sz: float, y: float) -> Piece:
	"""A mark on the floor about its middle: one decal, sx across and sz along z."""
	p = Piece(kind)
	decal_floor(p.k(DECAL), cell, 0.0, 0.0, sx, sz, y=y)
	return p


BUILDERS = {
	"coal_trail": lambda: floor_mark("coal_trail", "coal_dust", 1.3, 2.1, 0.012),
	"rack_scrapes": lambda: floor_mark("rack_scrapes", "scrapes", 1.7, 0.6, 0.016),
	"damp_patch": lambda: floor_mark("damp_patch", "damp", 1.8, 1.8, 0.01),
	"vault_underside": vault_underside,
	"drill_target": drill_target,
	"crate_platform": crate_platform,
	"breach_rim": breach_rim,
	"breach_rubble": breach_rubble,
	"rope_ladder": rope_ladder,
	"bank_footing": bank_footing,
	"bank_pier": bank_pier,
	"wine_rack": lambda: rack("wine_rack", 1.5, 1.6, 0.45, 7, 0.86),
	"wine_rack_wall": lambda: rack("wine_rack_wall", 2.0, 2.0, 0.4, 11, 0.62, webs=1),
	"wine_rack_long": lambda: rack("wine_rack_long", 2.6, 2.0, 0.4, 17, 0.5, webs=2),
	"barrel": barrel,
	"barrel_toppled": barrel_toppled,
	"wine_crate": wine_crate,
	"broken_bottles": broken_bottles,
	"bottle_cluster": bottle_cluster,
	"dead_bulb": lambda: bulb("dead_bulb", False),
	"dim_bulb": lambda: bulb("dim_bulb", True),
	"cobweb_corner": cobweb_corner,
	"cobweb_sheet": cobweb_sheet,
	"cellar_joist": cellar_joist,
	"cellar_arch": cellar_arch,
	"cellar_boards": cellar_boards,
	"board_stubs": board_stubs,
	"loose_boards": loose_boards,
	"hatch_ladder": hatch_ladder,
	"hatch_collar": hatch_collar,
	"mine_post": mine_post,
	"mine_cap": mine_cap,
	"tunnel_post": tunnel_post,
	"tunnel_cap": tunnel_cap,
	"mine_track": mine_track,
	"coal_cart": coal_cart,
	"gallery_set": gallery_set,
	"gallery_rubble": gallery_rubble,
	"coal_heap": coal_heap,
	"pickaxe": pickaxe,
	"miner_helmet": miner_helmet,
	"tunnel_lump": tunnel_lump,
	"coal_spill": coal_spill,
	"mine_lamp": mine_lamp,
	"mine_notice": mine_notice,
	"tunnel_mouth": tunnel_mouth,
	"timber_stack": timber_stack,
	"mine_bucket": mine_bucket,
}

# The walls' own profiles: (height, how far the surface stands off the wall's face), floor to top (as build_hs_walls.py).
WALL_PROFILES = {
	# the cellar: a stone plinth, then plain brick to the joists
	"seg_cellar": (3.5, [(0.0, 0.06), (0.3, 0.06), (0.33, 0.025), (3.5, 0.025), (3.5, 0.0)]),
	# the workings: scree at the foot, the thick seam cut back under a rock lip, the roof leaning in
	"seg_mine": (3.5, [(0.0, 0.12), (0.26, 0.07), (0.34, 0.03), (1.06, 0.035), (1.1, 0.08), (2.3, 0.065), (2.36, 0.035), (2.58, 0.04), (2.62, 0.085),
		(3.3, 0.1), (3.5, 0.14), (3.5, 0.0)]),
	# the crawl: the foot of the same sheet, up to its 1.3 m roof
	"seg_tunnel": (1.3, [(0.0, 0.12), (0.26, 0.07), (0.34, 0.03), (1.06, 0.035), (1.1, 0.08), (1.3, 0.1), (1.3, 0.0)]),
}


def wall_piece(name: str, profile) -> bpy.types.Object:
	"""A wall__<piece> mesh: the profile drawn out 1 m along x, z out of the wall; u = x / 4, v = y / 3.5."""
	bm = bmesh.new()
	uv = bm.loops.layers.uv.new("UVMap")
	for (ya, za), (yb, zb) in zip(profile[:-1], profile[1:]):
		pts = [(0.0, ya, za), (1.0, ya, za), (1.0, yb, zb), (0.0, yb, zb)]
		face = bm.faces.new([bm.verts.new(B(q)) for q in pts])
		for loop, (x, y) in zip(face.loops, ((0.0, ya), (1.0, ya), (1.0, yb), (0.0, yb))):
			loop[uv].uv = (x * 0.25, min(0.999, max(0.001, y / sheets.H_IN)))
	bmesh.ops.triangulate(bm, faces=bm.faces[:])
	mesh = bpy.data.meshes.new("wall__" + name)
	bm.to_mesh(mesh)
	bm.free()
	return bpy.data.objects.new("wall__" + name, mesh)


# --- The sheets --------------------------------------------------------------------------------------

def paint_atlas() -> tuple:
	"""hs_props_kit's atlas for this kit's swatches, with the styles it lacks: rust, coal, rock."""
	s, orm = kit.paint_atlas(1024, 223)
	size = 1024
	for name, (i, _base, _alt, _rough, _metal, style) in SWATCH.items():
		c, r = i % kit.COLS, i // kit.COLS
		x0, y0 = c / kit.COLS, r / kit.ROWS
		m = (s.X >= x0) & (s.X < x0 + 1.0 / kit.COLS) & (s.Y >= y0) & (s.Y < y0 + 1.0 / kit.ROWS)
		lv = np.clip((s.Y - y0) * kit.ROWS, 0, 1)
		if style == "rust":
			n = hs_paint.fbm(size, size, 44, 44, s._seed(), 3)
			s.shade(np.where(m, 0.20 * hs_paint.smooth(0.55, 0.78, n) - 0.36 * hs_paint.smooth(0.46, 0.22, n), 0.0))
			run = hs_paint.fbm(size, size, 6, 90, s._seed(), 2)
			s.shade(np.where(m, -0.16 * hs_paint.smooth(0.55, 0.8, run), 0.0))
			scale = hs_paint.vnoise(size, size, 150, 150, s._seed())
			s.shade(np.where(m & (scale > 0.86), 0.16, 0.0))
		elif style == "coal":
			facet = np.round(hs_paint.fbm(size, size, 34, 34, s._seed(), 2) * 5.0) / 5.0
			s.shade(np.where(m, (facet - 0.5) * 0.5, 0.0))
			sheen = np.exp(-((lv - 0.8) / 0.08) ** 2) * (0.4 + 0.6 * facet)
			s.shade(np.where(m, 0.34 * sheen, 0.0))
			glint = hs_paint.vnoise(size, size, 260, 260, s._seed()) > 0.95
			s.shade(np.where(m & glint, 0.5, 0.0))
		elif style == "rock":
			vein = hs_paint.fbm(size, size, 22, 22, s._seed(), 3)
			s.shade(np.where(m, -0.34 * (1 - hs_paint.smooth(0.004, 0.02, np.abs(vein - 0.5))), 0.0))
			grit = hs_paint.vnoise(size, size, 200, 200, s._seed())
			s.shade(np.where(m, np.where(grit > 0.88, 0.14, np.where(grit < 0.12, -0.18, 0.0)), 0.0))
			s.shade(np.where(m, 0.12 * np.exp(-((lv - 0.9) / 0.06) ** 2), 0.0))
	return s, orm


def save_rgba(name: str, rgba: np.ndarray, path: str):
	"""An RGBA float array (row 0 at the bottom, sRGB values, straight alpha) as an 8-bit PNG with its alpha."""
	h, w = rgba.shape[:2]
	img = bpy.data.images.new(name, w, h, alpha=True)
	img.colorspace_settings.name = "sRGB"
	img.alpha_mode = "STRAIGHT"
	img.pixels.foreach_set(rgba.reshape(-1).astype(np.float32))
	img.filepath_raw = path
	img.file_format = "PNG"
	img.save()
	return img


def paint_sheets(preview_dir: str) -> dict:
	"""Paints and saves every sheet. Returns the images the previews use."""
	images = {}
	TEX_DIR.mkdir(parents=True, exist_ok=True)
	atlas, orm = paint_atlas()
	images["cellar"] = hs_paint.save_png(bpy, "hs_cellar_paint", atlas.to_bytes(), str(TEX_DIR / "hs_cellar_paint.png"))
	small = orm[::4, ::4]
	orm_rgba = np.ones((small.shape[0], small.shape[1], 4), np.float32)
	orm_rgba[..., :3] = small
	hs_paint.save_png(bpy, "hs_cellar_paint_orm", orm_rgba, str(TEX_DIR / "hs_cellar_paint_orm.png"))
	images["decal"] = save_rgba("hs_cellar_decals", sheets.decals(), str(TEX_DIR / "hs_cellar_decals.png"))
	for name, paint in sheets.WALLS.items():
		sheet = paint()
		images[name] = hs_paint.save_png(bpy, name, sheet.to_bytes(), str(TEX_DIR / (name + ".png")))
		mean = sheet.img.reshape(-1, 3).mean(axis=0)
		print("[hs-cellar-mine] %s mean %.3f %.3f %.3f" % (name, *mean))
		if preview_dir:
			hs_paint.save_png(bpy, name + "_preview", sheet.to_bytes(), os.path.join(preview_dir, "r7b_sheet_%s.png" % name))
	for name, paint in sheets.PLANS.items():
		sheet, height = paint()
		images[name] = hs_paint.save_png(bpy, name, sheet.to_bytes(), str(TEX_DIR / (name + ".png")))
		step = height.shape[0] // 512
		low = height.reshape(512, step, 512, step).mean(axis=(1, 3))
		hs_paint.save_png(bpy, name + "_normal", hs_floor_sheets.normal_from_height(low, sheets.TILE_M, 0.012), str(TEX_DIR / (name + "_normal.png")))
		mean = sheet.img.reshape(-1, 3).mean(axis=0)
		print("[hs-cellar-mine] %s mean %.3f %.3f %.3f" % (name, *mean))
		if preview_dir:
			half = sheet.img[::2, ::2]
			tiled = np.ones((half.shape[0] * 2, half.shape[1] * 2, 4), np.float32)
			tiled[..., :3] = np.tile(half, (2, 2, 1))
			hs_paint.save_png(bpy, name + "_preview", tiled, os.path.join(preview_dir, "r7b_sheet_%s_tiled.png" % name))
	if preview_dir:
		hs_paint.save_png(bpy, "hs_cellar_paint_preview", atlas.to_bytes(), os.path.join(preview_dir, "r7b_sheet_hs_cellar_paint.png"))
		dec = sheets.decals()
		flat = np.ones_like(dec)
		flat[..., :3] = dec[..., :3] * dec[..., 3:4] + np.array([0.35, 0.3, 0.3], np.float32) * (1 - dec[..., 3:4])
		hs_paint.save_png(bpy, "hs_cellar_decals_preview", flat, os.path.join(preview_dir, "r7b_sheet_hs_cellar_decals.png"))
	return images


def materials(images: dict) -> dict:
	out = {}
	m = bpy.data.materials.new("hs_cellar_paint")
	m.use_nodes = True
	bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Roughness"].default_value = 0.7
	tex = m.node_tree.nodes.new("ShaderNodeTexImage")
	tex.image = images["cellar"]
	m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	out[CELLAR] = m
	m = bpy.data.materials.new("hs_cellar_decals")
	m.use_nodes = True
	bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Roughness"].default_value = 0.9
	tex = m.node_tree.nodes.new("ShaderNodeTexImage")
	tex.image = images["decal"]
	m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	m.node_tree.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
	m.use_backface_culling = False
	for attr, value in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
		try:
			setattr(m, attr, value)
		except (AttributeError, TypeError):
			pass
	out[DECAL] = m
	m = bpy.data.materials.new("hs_cellar_flame")
	m.use_nodes = True
	bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = (1.0, 0.72, 0.36, 1.0)
	bsdf.inputs["Emission Color"].default_value = (1.0, 0.62, 0.25, 1.0)
	bsdf.inputs["Emission Strength"].default_value = 4.0
	out[FLAME] = m
	return out


# --- Main --------------------------------------------------------------------------------------------

def main() -> None:
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	preview = next((a.split("=", 1)[1] for a in argv if a.startswith("--preview=")), "")
	sheet_dir = next((a.split("=", 1)[1] for a in argv if a.startswith("--sheets=")), "")
	only = next((a.split("=", 1)[1].split(",") for a in argv if a.startswith("--only=")), [])
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	mats = materials(paint_sheets(sheet_dir))

	objects = {}
	tris = {}
	total = 0
	for kind, build in BUILDERS.items():
		piece = build()
		objects[kind] = []
		n = 0
		lo = [1e9] * 3
		hi = [-1e9] * 3
		for key, k in piece.kits.items():
			if not k.bm.faces:
				continue
			a, b = k.bounds()
			lo = [min(lo[i], a[i]) for i in range(3)]
			hi = [max(hi[i], b[i]) for i in range(3)]
			mesh_name = "kit__%s__%s" % (kind, key)
			mesh = k.to_mesh(bpy, mesh_name, mats[key])
			obj = bpy.data.objects.new(mesh_name, mesh)
			scene.collection.objects.link(obj)
			objects[kind].append(obj)
			n += len(mesh.polygons)
		tris[kind] = n
		total += n
		print("[hs-cellar-mine] %-16s %5d triangles  x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f" % (kind, n, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
	for name, (_height, profile) in WALL_PROFILES.items():
		obj = wall_piece(name, profile)
		scene.collection.objects.link(obj)
		print("[hs-cellar-mine] wall__%-10s %5d triangles" % (name, len(obj.data.polygons)))
		total += len(obj.data.polygons)

	GLB.parent.mkdir(parents=True, exist_ok=True)
	BLEND.parent.mkdir(parents=True, exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=str(GLB), export_format="GLB", use_selection=False, export_apply=True, export_yup=True,
		export_materials="EXPORT", export_image_format="NONE", export_normals=True, export_texcoords=True)
	for image in list(bpy.data.images):
		if image.name.endswith("_preview"):
			bpy.data.images.remove(image)
		elif image.filepath_raw:
			image.filepath = bpy.path.relpath(image.filepath_raw, start=str(BLEND.parent))
	bpy.ops.wm.save_as_mainfile(filepath=str(BLEND), relative_remap=False)
	if os.path.exists(str(BLEND) + "1"):
		os.remove(str(BLEND) + "1")  # Blender's backup of the last save: not a source
	print("[hs-cellar-mine] %d kinds, %d triangles -> %s" % (len(BUILDERS), total, GLB))
	if preview:
		render_previews(scene, objects, preview, only)


def render_previews(scene, objects: dict, prefix: str, only: list) -> None:
	"""EEVEE stills, one kind at a time on a dark floor: PREFIX<kind>.png."""
	try:
		scene.render.engine = "BLENDER_EEVEE"
	except TypeError:
		scene.render.engine = "BLENDER_EEVEE_NEXT"
	scene.render.resolution_x, scene.render.resolution_y = (900, 800)
	scene.render.image_settings.file_format = "PNG"
	scene.view_settings.view_transform = "Standard"
	world = bpy.data.worlds.new("PreviewWorld")
	world.use_nodes = True
	bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
	bg.inputs[0].default_value = (0.36, 0.33, 0.32, 1.0)
	bg.inputs[1].default_value = 0.9
	scene.world = world
	for name, energy, euler, colour in (("PreviewSun", 3.2, (50.0, 0.0, 35.0), (1.0, 0.92, 0.8)), ("PreviewFill", 1.1, (62.0, 0.0, -140.0), (0.7, 0.8, 1.0))):
		data = bpy.data.lights.new(name, "SUN")
		data.energy = energy
		data.color = colour
		sun = bpy.data.objects.new(name, data)
		sun.rotation_euler = tuple(math.radians(v) for v in euler)
		scene.collection.objects.link(sun)
	floor_mesh = bpy.data.meshes.new("PreviewFloor")
	floor_mesh.from_pydata([(-30, 30, 0), (30, 30, 0), (30, -30, 0), (-30, -30, 0)], [], [(0, 3, 2, 1)])
	floor_mat = bpy.data.materials.new("PreviewFloor")
	floor_mat.use_nodes = True
	next(n for n in floor_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.2, 0.19, 0.19, 1.0)
	floor_mesh.materials.append(floor_mat)
	floor = bpy.data.objects.new("PreviewFloor", floor_mesh)
	scene.collection.objects.link(floor)
	cam = bpy.data.cameras.new("PreviewCam")
	cam_obj = bpy.data.objects.new("PreviewCam", cam)
	scene.collection.objects.link(cam_obj)
	scene.camera = cam_obj
	cam.lens = 50
	for obj in scene.objects:
		if obj.name.startswith("wall__"):
			obj.hide_render = True
	for kind, objs in objects.items():
		if only and kind not in only:
			continue
		for other, others in objects.items():
			for o in others:
				o.hide_render = other != kind
		lo = Vector((1e9, 1e9, 1e9))
		hi = Vector((-1e9, -1e9, -1e9))
		for o in objs:
			for v in o.data.vertices:
				lo = Vector((min(lo.x, v.co.x), min(lo.y, v.co.y), min(lo.z, v.co.z)))
				hi = Vector((max(hi.x, v.co.x), max(hi.y, v.co.y), max(hi.z, v.co.z)))
		floor.location = (0.0, 0.0, lo.z - 0.002)
		target = (lo + hi) / 2.0
		size = hi - lo
		reach = max(size.x * 0.62, size.z * 0.72, size.y * 0.5, 0.12)
		yaw = math.radians(28.0 if size.x >= size.y * 0.8 else 62.0)
		pitch = math.radians(16.0)
		cam_obj.location = target + Vector((math.sin(yaw) * math.cos(pitch), -math.cos(yaw) * math.cos(pitch), math.sin(pitch))) * (reach * 2.5 + 0.25)
		cam_obj.rotation_euler = (target - cam_obj.location).normalized().to_track_quat("-Z", "Y").to_euler()
		scene.render.filepath = "%s%s.png" % (prefix, kind)
		bpy.ops.render.render(write_still=True)
		print("[hs-cellar-mine] preview", scene.render.filepath)


main()
