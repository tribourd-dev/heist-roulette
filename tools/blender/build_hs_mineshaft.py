"""High Street's forgotten coal mine as a timber-framed mineshaft (#863, second pass #870, third #872): the
kit the galleries are built from. Faceted rock in modules (deep walls of boulders, walls worked
back along the seam, the bulging walls of the chamber under the vault, coursed thin walls, low
walls for the squeeze, tops for the tall stope, hanging roofs, a sagging bay on lagging, loose
slabs, rubble skirts), the bank's foundation where it meets the workings (shuttered concrete in
lifts, a brick and timber length, the footing with its form marks, bar ends and stencilled grid
mark, a set crushed against it), the timber that is the architecture (A-frame and flat-cap sets,
the squeeze's low sets, props, lagging, cribbing, the trestle's deck, bents and handrails, the old
winding shaft's collar), rails on sleepers (straight, a curve, a buckled length), the incline's
haulage rope, and the things left behind (lanterns, a blue safety lamp, a canary cage, a tally
slate, a tipped tub, the roof fall, the cave-in, coal). Built in
Blender, headless:

	blender -b --python tools/blender/build_hs_mineshaft.py [-- --preview=PREFIX] [--only=a,b] [--assembly=PNG]

One file. Every piece is kit__<kind>__<key>, read by HSArtProps and laid by HSMineshaft;
the keys are "shaft" (this kit's own swatch sheet, hs_mineshaft_paint.png), "flame" (a
lit lantern's glass, HSCellarArt's) and "cold" (the safety lamp's blue flame, the air
shaft's patch of sky). Game space (+y up); a wall piece's origin is the foot of the
wall's face, the rock standing out towards +z; a frame's is the middle of its sill.

The rock is flat shaded on purpose: big facets, each one tone from the sheet, lit ledges
pale and undercuts dark, so a wall reads as chunky stone, not a striped sheet. Modules
run a little past their own ends into their neighbours, so any two stand side by side or stacked
and a join is never a straight line. A boulder is one swatch, its tone from each face's tilt alone, and sliver faces are dropped (#872).
The coal seam is its own piece (seam_strip: a clean prism of blue-black, shiny coal between two thin
pale partings) that stands proud of every wall module at SEAM's height; HSMineshaft lays it along
every gallery and shears it down the inclines, so it can be followed from end to end.
The timber carries the roof (#872): a set's cap is wedged under the rock at CAP_TOP, its posts stand
on foot blocks, roofs over a set are flat-bedded seats.

Writes:
  assets/models/high_street/hs_mineshaft.glb
  assets/textures/high_street/hs_mineshaft_paint.png, hs_mineshaft_paint_orm.png
  art/high_street/hs_mineshaft.blend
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
import hs_paint  # noqa: E402
import hs_props_kit as kit  # noqa: E402
from hs_props_kit import B, Kit, rot  # noqa: E402

GLB = ROOT / "assets/models/high_street/hs_mineshaft.glb"
BLEND = ROOT / "art/high_street/hs_mineshaft.blend"
TEX_DIR = ROOT / "assets/textures/high_street"

# This kit's swatches: name -> (cell, base, alt, roughness, metallic, style). Warm brown-grey rock, warm
# orange timber, black glinting coal: one dominant, one accent (the art bible), a notch more saturated
# than a real pit. The rock, the coal, the concrete and the dark keep their own hue down into the
# shadow (WARM_SHADOW: the shared atlas sinks every swatch's foot to blue, which turned unlit rock blue).
SWATCH = {
	"rock": (0, "#3E3A36", "#4D4843", 0.9, 0.0, "rock"),
	"rock_pale": (1, "#5C564E", "#6C655B", 0.88, 0.0, "rock"),
	"rock_dark": (2, "#1D1B19", "#292624", 0.92, 0.0, "rock"),
	"rock_warm": (3, "#473E36", "#574C42", 0.9, 0.0, "rock"),
	"coal": (4, "#30343F", "#484E60", 0.4, 0.7, "coal"),
	"timber": (5, "#B8702E", "#D58C3C", 0.7, 0.0, "wood"),
	"timber_dark": (6, "#7A4521", "#96582A", 0.75, 0.0, "wood"),
	"timber_end": (7, "#DDA45C", "#F0C07C", 0.75, 0.0, "wood"),
	"plank": (8, "#9C6A38", "#B78348", 0.78, 0.0, "wood"),
	"plank_grey": (9, "#6F6253", "#877968", 0.85, 0.0, "wood"),
	"rust": (10, "#8C4322", "#B25B2A", 0.85, 0.25, "rust"),
	"iron": (11, "#30323A", "#474A54", 0.5, 0.65, "brass"),
	"rail": (12, "#6A625E", "#9A928C", 0.45, 0.6, "brass"),
	"brass": (13, "#C48E2C", "#EAB84C", 0.4, 0.6, "brass"),
	"rope": (14, "#C0A062", "#D8BC80", 0.9, 0.0, "plain"),
	"concrete": (15, "#5C574D", "#6C665B", 0.9, 0.0, "plain"),
	"concrete_dark": (16, "#403C35", "#4D4841", 0.93, 0.0, "plain"),
	"dirt": (17, "#3A342F", "#4B443D", 0.95, 0.0, "plain"),
	"chalk": (18, "#E6E1D2", "#F4F0E4", 0.9, 0.0, "plain"),
	"slate": (19, "#2B3138", "#394049", 0.6, 0.0, "plain"),
	"canary": (20, "#F0BE28", "#FFD84E", 0.6, 0.0, "plain"),
	"paint_red": (21, "#A62A1C", "#C63A26", 0.7, 0.0, "plain"),
	"paint_cream": (22, "#D6C9A2", "#E8DDBA", 0.8, 0.0, "plain"),
	"tin": (23, "#7C8488", "#9CA4A8", 0.45, 0.55, "brass"),
	"puddle": (24, "#161C26", "#27313F", 0.06, 0.0, "enamel"),
	"glass": (25, "#8FA7A0", "#BCD0C8", 0.15, 0.0, "enamel"),
	"soot": (26, "#0B0908", "#141110", 1.0, 0.0, "plain"),
	"sack": (27, "#7A6648", "#917B58", 0.9, 0.0, "velvet"),
	"rock_grey": (28, "#3A3938", "#484746", 0.9, 0.0, "rock"),
	"rock_brown": (29, "#443A32", "#53483E", 0.9, 0.0, "rock"),
	"parting": (30, "#8F836B", "#A89C80", 0.85, 0.0, "plain"),
	"damp": (31, "#262820", "#33362B", 0.3, 0.0, "plain"),
}
kit.SWATCH = SWATCH
# The swatches that keep their own hue in the shadow, and how much of the shared atlas's cool shadow is left.
WARM_SHADOW = ("rock", "rock_pale", "rock_dark", "rock_warm", "rock_grey", "rock_brown", "coal", "parting", "concrete",
	"concrete_dark", "dirt", "soot", "damp", "plank_grey")
COOL_LEFT = 0.1

SHAFT, FLAME, COLD = "shaft", "flame", "cold"

# The galleries' own measures (HSMineshaft's): a deep wall's rock stands out at most DEEP from the wall's
# face, a thin wall's THIN; a module is MOD long and WALL_H high; a top stacks TOP_H on it.
DEEP = 0.5
THIN = 0.13
MOD = 2.0
WALL_H = 2.7
TOP_H = 1.0
LOW_H = 1.4
ROOF_X = 2.0
ROOF_Z = 1.3
ROOF_SAG = 0.85
# A bulge: rock a deep lining's depth out of a thin wall between two props, this high (it stops under the
# vault's footing where that steps out of the chamber's wall).
BULGE_H = 2.05
# A set: its posts' middles this far either side of the gallery's middle (2.6 m clear between them).
POST_X = 1.43
POST_T = 0.26
CAP_Y = 2.35
# The trestle's incline (HSMineBreach.INCLINES' lower one): its fall per metre of run.
SLOPE = 3.7 / 8.0


class Piece:
	"""One kind under construction: a Kit per material key."""

	def __init__(self, kind: str) -> None:
		self.kind = kind
		self.kits = {}

	def k(self, key: str = SHAFT) -> Kit:
		if key not in self.kits:
			self.kits[key] = Kit("%s_%s" % (self.kind, key))
		return self.kits[key]


# --- Helpers -----------------------------------------------------------------------------------------

def beam(k: Kit, a, b, w: float, d: float, sw: str, bevel: float = 0.02, grad=(0.15, 1.0), hint=(0.0, 1.0, 0.0), y_range=None) -> list:
	"""A squared timber (or bar) from game point a to b: d thick towards game direction `hint`, w across."""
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


def facet(k: Kit, faces, rng, base: str = "rock", seam=None, tone: float = 0.0, roof: bool = False) -> None:
	"""Paints rock faces: every face of a mass the same rock, its tone from its own tilt (a ledge that looks
	up a little paler, an undercut darker), lit from above and a little from the front. No face is picked
	out pale or dark on its own (third pass, #872: single pale facets read as shards scattered over the
	rock). `roof`: the faces hang overhead and the lanterns are under them, so the ones that look down
	are the lit ones. `seam` is not used any more (the seam is its own piece, seam_strip)."""
	light = B((0.25, -0.8, 0.3) if roof else (0.25, 0.85, 0.45)).normalized()
	for f in faces:
		if not f.is_valid:
			continue
		f.smooth = False
		f.normal_update()
		lit = max(0.0, min(1.0, f.normal.dot(light) * 0.5 + 0.5))
		fv = 0.2 + 0.56 * lit + (rng.random() - 0.5) * 0.06 + tone
		if base == "coal":
			fv = 0.2 + 0.7 * rng.random()
		fu = rng.random()
		for i, loop in enumerate(f.loops):
			loop[k.uv].uv = kit.swatch_uv(base, fu + (i - 1) * 0.04, fv + (i % 2) * 0.03)


# The coal seam: one band at this height through every wall module, so it runs on from piece to piece.
SEAM = (0.76, 1.36)
# How far a module's masses may stand past its own ends and top: neighbours' rock runs into each other,
# so a join is never a straight line.
OVER = 0.15
BASES = ("rock", "rock", "rock", "rock", "rock_warm", "rock_warm", "rock_grey", "rock_brown")


# Where the seam's strip runs across a wall module being built: (y0, y1, the furthest out its rock may stand
# there). The rock is held back behind the strip, so nothing breaks the band.
HOLD = None


def boulder(k: Kit, c, r, rng, lo, hi, base: str = "rock", seam=None, tone: float = 0.0, cull=None, detail: int = 1,
		roof: bool = False, rough: float = 0.3) -> None:
	"""A faceted rock mass: a jittered icosphere scaled to radii r = (along x, up y, out z) about c (game
	space), every corner held inside the box lo..hi (a held side is a flat broken face). `cull` (axis, sign,
	at): faces wholly behind that plane are dropped (they're inside the wall)."""
	made = bmesh.ops.create_icosphere(k.bm, subdivisions=detail, radius=1.0)
	verts = made["verts"]
	turn = Matrix.Rotation(rng.random() * 6.283, 4, "Z") @ Matrix.Rotation(rng.random() * 3.1, 4, "X")
	game = {}
	for v in verts:
		q = (turn @ v.co) * (1.1 - rough + rough * rng.random())
		g = [c[0] + q.x * r[0], c[1] + q.z * r[1], c[2] + q.y * r[2]]
		for a in range(3):
			g[a] = max(lo[a], min(hi[a], g[a]))
		if HOLD is not None and HOLD[0] < g[1] < HOLD[1]:
			g[2] = min(g[2], HOLD[2])
		game[v] = g
		v.co = B(g)
	faces = list({f for v in verts for f in v.link_faces})
	if cull is not None:
		axis, sign, at = cull
		dead = [f for f in faces if all((game[v][axis] - at) * sign <= 0.0 for v in f.verts)]
		faces = [f for f in faces if f not in dead]
		bmesh.ops.delete(k.bm, geom=dead, context="FACES")
	flat = [f for f in faces if f.calc_area() < 1e-5 or _sliver(f)]  # squashed against a held side: nothing to draw, or a splinter
	if flat:
		faces = [f for f in faces if f not in flat]
		bmesh.ops.delete(k.bm, geom=flat, context="FACES")
	bmesh.ops.recalc_face_normals(k.bm, faces=faces)
	facet(k, faces, rng, base, seam, tone, roof)


def _sliver(f) -> bool:
	"""Whether a face is a splinter: far longer than it is wide (it catches the light as a bright shard)."""
	longest = max(e.calc_length() for e in f.edges)
	return f.calc_area() * 2.0 / max(1e-6, longest) < 0.012


def block(k: Kit, lo, hi, rng, base: str = "rock", seam=None, tone: float = 0.0, cull=None, roof: bool = False) -> None:
	"""A squared, broken block filling the box lo..hi: a rough stone held to the box's faces, so it has flat
	sides and chipped corners. The chunky unit of a thin wall and of a heavy roof."""
	c = tuple((lo[a] + hi[a]) / 2.0 for a in range(3))
	r = tuple((hi[a] - lo[a]) * (0.78 + 0.2 * rng.random()) for a in range(3))
	boulder(k, c, r, rng, lo, hi, base, seam, tone, cull, 1, roof, 0.3)


# How far out a seam's strip stands off a wall's face: just inside the lining (HSMineshaft.DEPTH) and proud of
# all the rock, so nothing ever stands in front of it.
SEAM_OUT = 0.52
SEAM_OUT_THIN = 0.14
PARTING = 0.055


def seam_strip(k: Kit, x0: float, x1: float, out: float, rng, caps: bool = True) -> None:
	"""The coal seam from x0 to x1 along a wall: one clean-edged band at SEAM's height standing `out` off the
	wall's face. From the foot up: the dark underside back to the wall, the lower parting (a pale clay band,
	one straight flat face), the coal (set back a finger, its cleat in facets each tilted its own way, so some
	always catch a lantern), the upper parting, the rock's ledge back to the wall. The edges are straight and
	the same at both ends: strips join end to end, level or laid down an incline."""
	back = max(0.0, out - 0.3)
	s0, s1 = SEAM
	prof = [(s0 - PARTING - 0.12, back), (s0 - PARTING, out), (s0, out), (s0 + 0.012, out - 0.04),
		(s1 - 0.012, out - 0.04), (s1, out), (s1 + PARTING, out), (s1 + PARTING + 0.14, max(0.0, out - 0.12))]
	paint = [("rock_dark", 0.25), ("parting", 0.62), ("parting", 0.85), None, ("parting", 0.3), ("parting", 0.62), ("rock", 0.3)]

	def face(pts, sw, fv, want, fu=None):
		f = k.bm.faces.new([k.bm.verts.new(B(q)) for q in pts])
		f.smooth = False
		f.normal_update()
		if f.normal.dot(B(want)) < 0:
			bmesh.ops.reverse_faces(k.bm, faces=[f])
		u = rng.random() if fu is None else fu
		for loop in f.loops:
			loop[k.uv].uv = kit.swatch_uv(sw, u, fv)

	for j, row in enumerate(paint):
		(ya, za), (yb, zb) = prof[j], prof[j + 1]
		want = (0.0, -(zb - za), yb - ya)
		if row is not None:
			parts = max(1, int(round((x1 - x0) / 0.5))) if row[0] == "parting" else 1
			for i in range(parts):
				xa, xb = x0 + (x1 - x0) * i / parts, x0 + (x1 - x0) * (i + 1) / parts
				face([(xa, ya, za), (xb, ya, za), (xb, yb, zb), (xa, yb, zb)], row[0], row[1] + (rng.random() - 0.5) * (0.3 if parts > 1 else 0.0), want)
			continue
		# the coal: a grid of facets, the inner corners pushed in and out
		cols = max(2, int(round((x1 - x0) / 0.24)))
		rows = 3
		grid = []
		for r in range(rows + 1):
			line = []
			for c in range(cols + 1):
				edge = r in (0, rows) or c in (0, cols)
				x = x0 + (x1 - x0) * c / cols + (0.0 if c in (0, cols) else (rng.random() - 0.5) * 0.09)
				y = ya + (yb - ya) * r / rows + (0.0 if r in (0, rows) else (rng.random() - 0.5) * 0.08)
				z = za + (0.0 if edge else (rng.random() - 0.5) * 0.07)
				line.append((x, y, z))
			grid.append(line)
		for r in range(rows):
			for c in range(cols):
				a, b, c2, d = grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]
				tris = ((a, b, c2), (a, c2, d)) if (r + c) % 2 else ((a, b, d), (b, c2, d))
				for t in tris:
					face(list(t), "coal", 0.2 + 0.7 * rng.random(), (0.0, 0.0, 1.0))
	if caps:
		for x, sx in ((x0, -1.0), (x1, 1.0)):
			# the band's own end: the partings and the coal in section
			for (ya, yb, sw, fv) in ((s0 - PARTING, s0, "parting", 0.55), (s0, s1, "coal", 0.4), (s1, s1 + PARTING, "parting", 0.55)):
				face([(x, ya, 0.0), (x, ya, out - 0.001), (x, yb, out - 0.001), (x, yb, 0.0)], sw, fv, (sx, 0.0, 0.0))
			face([(x, prof[0][0], back), (x, prof[1][0], out), (x, prof[1][0], 0.0), (x, prof[0][0], 0.0)], "rock_dark", 0.25, (sx, 0.0, 0.0))
			face([(x, prof[6][0], out), (x, prof[7][0], prof[7][1]), (x, prof[7][0], 0.0), (x, prof[6][0], 0.0)], "rock", 0.4, (sx, 0.0, 0.0))


def seam_band(k: Kit, w: float, dmax: float, rng, skip=None) -> None:
	"""The seam's strip inside a wall module that was worked back between x skip[0] and skip[1]: the two
	lengths of it left standing either side of the cut."""
	out = SEAM_OUT if dmax > 0.2 else SEAM_OUT_THIN
	if skip is None:
		seam_strip(k, -w / 2, w / 2, out, rng)
		return
	if skip[0] - 0.02 > -w / 2:
		seam_strip(k, -w / 2, skip[0], out, rng)
	if skip[1] + 0.02 < w / 2:
		seam_strip(k, skip[1], w / 2, out, rng)


def seam(kind: str, out: float) -> Piece:
	"""A length of the seam, 2 m along x about the origin, at SEAM's height over the piece's origin (a wall's
	foot, or the road's surface on an incline)."""
	p = Piece(kind)
	seam_strip(p.k(), -MOD / 2, MOD / 2, out, np.random.default_rng(int(out * 1000)))
	return p


def _back(k: Kit, lo, hi, z: float) -> None:
	"""The dark at the back of every recess of a wall module."""
	back = [k.bm.verts.new(B(q)) for q in ((lo[0], lo[1], z), (hi[0], lo[1], z), (hi[0], hi[1], z), (lo[0], hi[1], z))]
	bf = k.bm.faces.new(back)
	bf.normal_update()
	if bf.normal.y > 0:
		bmesh.ops.reverse_faces(k.bm, faces=[bf])
	for loop in bf.loops:
		loop[k.uv].uv = kit.swatch_uv("soot", 0.5, 0.5)


def rock_sheet(k: Kit, w: float, h: float, dmax: float, seed: int, seam=None, foot: bool = True, cells: int = 7,
		y0: float = 0.0, top_edge: float = None, base: str = "rock", cut=None) -> None:
	"""A wall module: w along x about the origin, from y0 up h, its rock standing out to +z by at most dmax
	(the lining's collider is a plane just in front). Big faceted masses in staggered courses, each its own
	depth and its own rock, with the dark of the wall showing in the gaps between them; one mass or two right
	out to the lining; a ledge or two; the coal seam through all of it. The masses run OVER past the module's
	ends and top, into its neighbours'. `cut` (x0, x1): the seam has been worked back there (cut_seam)."""
	global HOLD
	rng = np.random.default_rng(seed)
	lo = (-w / 2 - OVER, y0, -0.2)
	hi = (w / 2 + OVER, y0 + h + (OVER if foot else 0.0), dmax)
	cull = (2, 1, 0.012)
	_back(k, lo, hi, 0.012)
	if seam is not None:
		HOLD = (y0 + SEAM[0] - PARTING - 0.1, y0 + SEAM[1] + PARTING + 0.1, SEAM_OUT - 0.12)
	courses = max(1, int(round(h / 0.9)))
	ch = h / courses
	for j in range(courses):
		stag = (j + seed) % 2  # every other course breaks joint: its end masses sit on the module's ends
		cols = max(1, int(round(w / 0.85))) + stag
		for i in range(cols):
			cx = (-w / 2 + w * i / (cols - 1)) if stag else (-w / 2 + w * (i + 0.5) / cols)
			cx += (rng.random() - 0.5) * 0.18
			cy = y0 + ch * (j + 0.5) + (rng.random() - 0.5) * ch * 0.3
			big = rng.random()
			r = (w / cols * (0.8 + 0.35 * rng.random()), ch * (0.72 + 0.3 * rng.random()), dmax * (0.7 + 0.9 * big))
			blo, bhi = lo, hi
			if cut is not None and cut[0] - 0.25 < cx < cut[1] + 0.25:
				# round the cut: the bench under it stops at the seam's floor, the roof over it starts at its top
				if cy < SEAM[1]:
					bhi = (hi[0], y0 + SEAM[0] - 0.14, hi[2])
					cy = min(cy, y0 + SEAM[0] - 0.3)
				else:
					blo = (lo[0], y0 + SEAM[1] + 0.1, lo[2])
					cy = max(cy, y0 + SEAM[1] + 0.35)
			boulder(k, (cx, cy, 0.0), r, rng, blo, bhi, BASES[int(rng.random() * len(BASES))], None, (rng.random() - 0.5) * 0.16, cull)
	# the masses that stand right out: a boulder the full depth, through a course and a half
	tall = h > 1.9
	for _ in range(1 if h > 1.2 else 0):
		cx = (rng.random() - 0.5) * (w - 0.9)
		if cut is not None:
			cx = cut[1] + 0.3 if cx > (cut[0] + cut[1]) / 2 else cut[0] - 0.3
		cy = y0 + h - 0.6 - rng.random() * 0.2 if tall else y0 + h * 0.5
		boulder(k, (cx, cy, dmax * 0.2), (0.5 + 0.2 * rng.random(), 0.5 + 0.2 * rng.random(), dmax * 1.4), rng,
			(lo[0], y0 + SEAM[1] + 0.12 if tall else lo[1], lo[2]), hi, BASES[int(rng.random() * len(BASES))], None, 0.05, cull)
	# ledges: slabs standing right out, a pale top and a black undercut
	for _ in range(1 if h > 1.2 else 0):
		cx = (rng.random() - 0.5) * (w - 0.8)
		cy = y0 + (1.6 + rng.random() * max(0.05, h - 2.0) if tall else h * (0.3 + 0.4 * rng.random()))
		boulder(k, (cx, cy, 0.0), (0.45 + 0.25 * rng.random(), 0.13 + 0.06 * rng.random(), dmax * 1.25), rng, lo, hi, "rock", None, 0.06, cull, 1)
	if foot:
		for _ in range(3):  # fallen pieces at the foot, under the rubble skirt
			cx = (rng.random() - 0.5) * (w - 0.3)
			rr = 0.12 + 0.1 * rng.random()
			boulder(k, (cx, y0 + rr * 0.5, dmax * 0.55), (rr * 1.3, rr, min(rr, dmax * 0.42)), rng, lo, hi, "rock_dark" if rng.random() < 0.4 else "rock", None, 0.0, None, 1)
	HOLD = None
	if cut is not None:
		seam_band(k, w, dmax, rng, cut)
		cut_seam(k, cut, dmax, rng)


def cut_seam(k: Kit, cut, dmax: float, rng) -> None:
	"""Where the seam was worked back: an undercut the seam's height into the wall between x cut[0] and
	cut[1], the coal's black face at the back of it, the roof rock over it held on a sprag and a lid, and
	the last of the cut coal heaped below."""
	x0, x1 = cut
	y0, y1 = SEAM[0] - 0.14, SEAM[1] + 0.1
	back = 0.05
	# the coal still standing at the back, hewn rough
	x = x0 - 0.2
	while x < x1 + 0.2:
		bw = 0.22 + 0.2 * rng.random()
		block(k, (x, y0, 0.0), (x + bw, y1, back + 0.05 + 0.1 * rng.random()), rng, "coal", (-9.0, 9.0), 0.0, (2, 1, 0.012))
		x += bw
	for yy in (y0 + 0.035, y1 - 0.035):
		k.rbox(((x0 + x1) / 2, yy, 0.13), (x1 - x0 + 0.5, PARTING, 0.26), 0.004, "parting", grad=(0.45, 0.75))
	# the sprag: a short prop under a lid, a wedge driven in over it
	sx = x0 + (x1 - x0) * 0.62
	sz = dmax * 0.62
	log(k, (sx, y0 - 0.02, sz), (sx + 0.03, y1 - 0.09, sz), 0.13, "timber")
	k.rbox((sx + 0.02, y1 - 0.055, sz), (0.4, 0.06, 0.2), 0.008, "timber_dark", grad=(0.4, 0.95))
	k.rbox((sx + 0.12, y1 - 0.012, sz), (0.14, 0.035, 0.12), 0.006, "timber_end", xf=rot("z", -9.0), grad=(0.3, 0.9))
	# cut coal: a heap on the bench in the cut, and the heap it was shovelled into at the wall's foot
	heap(k, ((x0 + x1) / 2 - 0.2, y0 - 0.02, dmax * 0.4), 0.3, 0.16, dmax * 0.34, "coal", rng, sides=7, rings=2)
	heap(k, ((x0 + x1) / 2 + 0.05, 0.0, dmax * 0.62), 0.55, 0.3, dmax * 0.36, "coal", rng, sides=8, rings=3)
	for _ in range(5):
		lump(k, (x0 + (x1 - x0) * rng.random(), 0.05, dmax * (0.5 + 0.4 * rng.random())), 0.05 + 0.05 * rng.random(), rng, "coal")


def strata_sheet(k: Kit, w: float, h: float, dmax: float, seed: int, seam=None, foot: bool = True, y0: float = 0.0) -> None:
	"""A thin wall module (the lining there is a hand deep): the rock as coursed, squared blocks, each
	broken at its corners and standing its own depth, black joints between them: bedded stone that reads
	as chunky in a hand's depth, where round masses squashed that thin read as flat shelves. A few
	blocks stand right out; the seam runs through as in every module."""
	global HOLD
	rng = np.random.default_rng(seed)
	lo = (-w / 2 - OVER, y0, 0.0)
	hi = (w / 2 + OVER, y0 + h + (OVER if foot else 0.0), dmax)
	cull = (2, 1, 0.012)
	_back(k, lo, hi, 0.012)
	if seam is not None:
		HOLD = (y0 + SEAM[0] - PARTING - 0.1, y0 + SEAM[1] + PARTING + 0.1, SEAM_OUT_THIN - 0.05)
	y = y0
	j = 0
	top = y0 + h + (OVER if foot else 0.0)
	while y < top - 0.12:
		ch = min(0.34 + 0.42 * rng.random(), top - y)
		if top - (y + ch) < 0.2:
			ch = top - y
		in_seam = seam is not None and y + ch > y0 + seam[0] - 0.09 and y < y0 + seam[1] + 0.09
		x = lo[0] + (0.0 if j % 2 else -0.3 * rng.random())
		while x < hi[0] - 0.1:
			bw = min(0.45 + 0.6 * rng.random(), hi[0] - x)
			if hi[0] - (x + bw) < 0.25:
				bw = hi[0] - x
			proud = rng.random()
			d = dmax * (0.45 + 0.55 * proud)
			if in_seam:
				d = dmax * 0.7  # behind the seam's own band
			gap = 0.022 + 0.02 * rng.random()
			block(k, (max(lo[0], x + gap), y + gap, 0.0), (min(hi[0], x + bw - gap), min(top, y + ch - gap), d), rng,
				BASES[int(rng.random() * len(BASES))], None, (rng.random() - 0.5) * 0.2 + (0.06 if proud > 0.7 else 0.0), cull)
			x += bw
		y += ch
		j += 1
	if foot:
		for _ in range(4):  # fallen pieces at the foot
			cx = (rng.random() - 0.5) * (w - 0.3)
			rr = 0.09 + 0.07 * rng.random()
			boulder(k, (cx, y0 + rr * 0.5, dmax * 0.6), (rr * 1.4, rr, dmax * 0.4), rng, lo, hi, "rock_dark" if rng.random() < 0.4 else "rock", None, 0.0, None, 1)
	HOLD = None


def rock_roof(k: Kit, seed: int, sag: float = ROOF_SAG, heavy: int = 1, boards: bool = False, seat: bool = False) -> None:
	"""A roof module: ROOF_X along x by ROOF_Z along z about the origin, rock hanging down from y = 0 by at
	most `sag`, the dark of the roof between the blocks; they run OVER past its edges, into its neighbours'.
	Squared blocks of varied depth, flat underneath (bedded rock that has parted along its beds), `heavy`
	of them hanging nearly the full sag. `boards`: a bay that has come down onto its lagging: the rock
	bellies to the full sag in the middle, on boards bowed under it."""
	rng = np.random.default_rng(seed)
	lo = (-ROOF_X / 2 - OVER, -sag, -ROOF_Z / 2 - OVER)
	hi = (ROOF_X / 2 + OVER, 0.05, ROOF_Z / 2 + OVER)
	back = [k.bm.verts.new(B(q)) for q in ((lo[0], -0.012, lo[2]), (hi[0], -0.012, lo[2]), (hi[0], -0.012, hi[2]), (lo[0], -0.012, hi[2]))]
	bf = k.bm.faces.new(back)
	bf.normal_update()
	if bf.normal.z > 0:
		bmesh.ops.reverse_faces(k.bm, faces=[bf])
	for loop in bf.loops:
		loop[k.uv].uv = kit.swatch_uv("soot", 0.5, 0.5)
	cull = (1, -1, -0.012)
	rows = 3
	cells = []
	for j in range(rows):
		cols = 2 + (j + seed) % 2
		x = lo[0]
		for i in range(cols):
			x1 = hi[0] if i == cols - 1 else lo[0] + (hi[0] - lo[0]) * (i + 1) / cols + (rng.random() - 0.5) * 0.3
			z0 = lo[2] + (hi[2] - lo[2]) * j / rows + ((rng.random() - 0.5) * 0.16 if j else 0.0)
			z1 = lo[2] + (hi[2] - lo[2]) * (j + 1) / rows + ((rng.random() - 0.5) * 0.16 if j < rows - 1 else 0.0)
			cells.append((x, x1, z0, z1))
			x = x1
	order = list(rng.permutation(len(cells)))
	deep = set(order[:heavy])
	for n, (x0, x1, z0, z1) in enumerate(cells):
		if boards:
			mid = 1.0 - min(1.0, abs((x0 + x1) / 2) / (ROOF_X / 2))
			depth = sag * (0.4 + 0.42 * mid)
		else:
			depth = sag * ((0.82 + 0.18 * rng.random()) if n in deep else (0.22 + 0.4 * rng.random()))
		if seat:
			depth = sag * (0.985 + 0.015 * rng.random())  # one bed, flat: the rock that sits on a cap
		g = 0.02 + 0.025 * rng.random()
		block(k, (x0 + g, -depth, z0 + g), (x1 - g, 0.05, z1 - g), rng, BASES[int(rng.random() * len(BASES))], None,
			-0.04 + (rng.random() - 0.5) * 0.16, cull, True)
	if boards:
		# the lagging it came down onto: boards along x, bowed under the belly, one cracked through
		for i in range(5):
			z = -ROOF_Z / 2 + 0.16 + i * (ROOF_Z - 0.32) / 4 + (rng.random() - 0.5) * 0.04
			pts = [(-ROOF_X / 2 - 0.1, -sag * 0.5 - 0.02), (-0.35, -sag * 0.86), (0.3, -sag * 0.9), (ROOF_X / 2 + 0.1, -sag * 0.52 - 0.02)]
			for (xa, ya), (xb, yb) in zip(pts[:-1], pts[1:]):
				if i == 3 and xa > 0.0:
					ya, yb = ya - 0.02, yb - 0.13  # the cracked one hangs
				beam(k, (xa, ya - 0.025, z), (xb, yb - 0.025, z), 0.19, 0.04, "plank_grey" if i % 2 else "plank", bevel=0.006, grad=(0.2, 0.95), hint=(0.0, 1.0, 0.0))


def roof_slab(kind: str, seed: int) -> Piece:
	"""A loose slab that has dropped onto a cap and lies on it: about the middle of its underside, long
	along x (the cap's own line), with the bits that came with it."""
	p = Piece(kind)
	k = p.k()
	rng = np.random.default_rng(seed)
	lo = (-0.62, 0.0, -0.3)
	hi = (0.62, 0.2, 0.3)
	boulder(k, (0.0, 0.1, 0.0), (0.7, 0.16, 0.34), rng, lo, hi, "rock", None, 0.06, None, 1, False, 0.3)
	boulder(k, (0.25, 0.26, 0.04), (0.3, 0.1, 0.2), rng, (-0.1, 0.19, -0.22), (0.6, 0.36, 0.26), "rock_warm", None, 0.0, None, 1, False, 0.3)
	for _ in range(4):
		lump(k, ((rng.random() - 0.5) * 1.1, 0.23, (rng.random() - 0.5) * 0.3), 0.04 + 0.04 * rng.random(), rng, "rock")
	return p


def lump(k: Kit, c, r, rng, sw: str = "rock", squash=(1.0, 0.75, 1.0), detail: int = 1, tone: float = 0.0) -> None:
	"""An angular stone: a jittered icosphere, one tone a facet."""
	made = bmesh.ops.create_icosphere(k.bm, subdivisions=detail, radius=1.0)
	verts = made["verts"]
	turn = Matrix.Rotation(rng.random() * 6.283, 4, "Z") @ Matrix.Rotation(rng.random() * 0.8, 4, "X")
	for v in verts:
		p = v.co * (0.7 + 0.45 * rng.random())
		p = Vector((p.x * r * squash[0], p.y * r * squash[2], p.z * r * squash[1]))
		v.co = B(c) + turn @ p
	faces = list({f for v in verts for f in v.link_faces})
	bmesh.ops.recalc_face_normals(k.bm, faces=faces)
	if sw == "coal":
		for f in faces:
			f.smooth = False
			f.normal_update()
			lit = max(0.0, f.normal.z * 0.5 + 0.5)
			fu = rng.random()
			for i, loop in enumerate(f.loops):
				loop[k.uv].uv = kit.swatch_uv("coal", fu + i * 0.05, 0.2 + 0.7 * lit + (rng.random() - 0.5) * 0.2)
	else:
		facet(k, faces, rng, sw, None, tone)


def log(k: Kit, a, b, t: float, sw: str = "timber", hint=(0.0, 0.0, 1.0), ends: bool = True, grad=(0.12, 1.0)) -> None:
	"""A chunky squared pit timber from a to b, t thick, its corners well broken, pale end grain."""
	beam(k, a, b, t, t, sw, bevel=t * 0.16, grad=grad, hint=hint)
	if ends:
		va, vb = Vector(a), Vector(b)
		d = (vb - va).normalized()
		for p, s in ((va, -1.0), (vb, 1.0)):
			q = p + d * s * 0.004
			beam(k, tuple(q - d * 0.004), tuple(q + d * 0.004), t * 0.66, t * 0.66, "timber_end", bevel=0.0, grad=(0.45, 0.95), hint=hint)


def dog(k: Kit, a, b, r: float = 0.014) -> None:
	"""An iron dog (a big staple) from a to b, standing proud."""
	va, vb = Vector(a), Vector(b)
	k.tube([tuple(va), tuple((va + vb) / 2.0 + Vector((0.0, 0.0, 0.02))), tuple(vb)], r, "iron", sides=4, grad=(0.3, 0.9))


def strap(k: Kit, c, s, sw: str = "iron") -> None:
	k.rbox(c, s, 0.004, sw, grad=(0.3, 0.95))


def heap(k: Kit, c, rx: float, h: float, rz: float, sw: str, rng, sides: int = 9, rings: int = 3, rough: float = 0.22) -> None:
	"""A faceted mound on the floor at c."""
	rows = []
	for i in range(rings):
		t = i / rings
		f = 1.0 - t ** 1.6
		y = h * (t ** 0.8)
		row = []
		for j in range(sides):
			a = 2 * math.pi * (j + 0.5 * (i % 2)) / sides
			jit = 1.0 + (rng.random() - 0.5) * 2 * rough
			row.append(k.bm.verts.new(B((c[0] + rx * f * math.cos(a) * jit, c[1] + y * (1.0 + (rng.random() - 0.5) * rough * (1 if i else 0)),
				c[2] + rz * f * math.sin(a) * jit))))
		rows.append(row)
	top = k.bm.verts.new(B((c[0] + (rng.random() - 0.5) * rx * 0.2, c[1] + h, c[2] + (rng.random() - 0.5) * rz * 0.2)))
	faces = []
	for a, b in zip(rows[:-1], rows[1:]):
		for j in range(sides):
			n = (j + 1) % sides
			faces.append(k.bm.faces.new([a[j], a[n], b[n]]))
			faces.append(k.bm.faces.new([a[j], b[n], b[j]]))
	for j in range(sides):
		faces.append(k.bm.faces.new([rows[-1][j], rows[-1][(j + 1) % sides], top]))
	bmesh.ops.recalc_face_normals(k.bm, faces=faces)
	for f in faces:
		f.smooth = False
		f.normal_update()
		lit = max(0.0, min(1.0, f.normal.z * 0.6 + 0.4 + (rng.random() - 0.5) * 0.3))
		fu = rng.random()
		name = sw
		for i, loop in enumerate(f.loops):
			loop[k.uv].uv = kit.swatch_uv(name, fu + i * 0.06, 0.15 + 0.75 * lit)


# --- The rock ----------------------------------------------------------------------------------------

def wall(kind: str, seed: int, w: float = MOD, h: float = WALL_H, dmax: float = DEEP, seam=SEAM, foot: bool = True,
		y0: float = 0.0, cut=None, **_old) -> Piece:
	"""A wall module: faceted masses where the lining is deep, coursed blocks where it is a hand deep."""
	p = Piece(kind)
	if dmax <= 0.2:
		strata_sheet(p.k(), w, h, dmax, seed, seam, foot, y0)
	else:
		rock_sheet(p.k(), w, h, dmax, seed, seam, foot, 7, y0, cut=cut)
	return p


def patch(k: Kit, x0: float, x1: float, y0: float, y1: float, z: float, sw: str, fv=(0.3, 0.7), taper: float = 1.0, face: str = "z") -> None:
	"""A flat mark on a face that looks to +z (or, face "x-", to -x at x = z; "z-", to -z at z): from y0 up
	to y1 between x0 and x1; `taper` narrows its foot (a stain that has run)."""
	m = (x0 + x1) / 2.0
	hw = (x1 - x0) / 2.0
	pts = [(m - hw * taper, y0), (m + hw * taper, y0), (m + hw, y1), (m - hw, y1)]
	uvs = [kit.swatch_uv(sw, 0.3, fv[0]), kit.swatch_uv(sw, 0.7, fv[0]), kit.swatch_uv(sw, 0.7, fv[1]), kit.swatch_uv(sw, 0.3, fv[1])]
	if face == "z":
		k.quad(*[(a, b, z) for a, b in pts], uvs)
	elif face == "z-":
		k.quad(*[(a, b, z) for a, b in reversed(pts)], list(reversed(uvs)))
	else:  # looks to -x: the run is along z
		k.quad(*[(z, b, a) for a, b in pts], uvs)


def tie_hole(k: Kit, x: float, y: float, z: float, rng, run: float = 0.5) -> None:
	"""A shutter tie's hole in a concrete face at z (looking +z), and the rust that has wept out of it."""
	k.lathe([(0.032, 0.0), (0.022, 0.012)], "soot", 6, c=(x, y, z + 0.004), xf=rot("x", 90.0), grad=(0.2, 0.5), cap_bottom=False)
	patch(k, x - 0.03, x + 0.03, y - run * (0.6 + 0.4 * rng.random()), y - 0.02, z + 0.003, "rust", (0.2, 0.55), 0.2)


def concrete_wall(kind: str, seed: int, brick: bool) -> Piece:
	"""The bank's foundation where it was poured across the workings: 2 m of it, 3.2 m high, standing at
	most 10 cm off the wall's face. Old, dark, stained shuttered concrete: three lifts, each cast against
	narrow upright boards (no two boards quite flush), the grout that ran out under each shutter set as a
	lip, tie holes weeping rust, a tide of damp up from the floor, bar ends, a kicker along its foot with
	the slop and the rock it was poured onto. `brick`: its bottom lift is the old pit's own brick lining,
	left in as the shutter, with a timber waling still bolted across its head."""
	p = Piece(kind)
	k = p.k()
	rng = np.random.default_rng(seed)
	lifts = [(0.0, 1.12), (1.12, 2.2), (2.2, 3.2)]
	fronts = {}
	for li, (ya, yb) in enumerate(lifts):
		if brick and li == 0:
			continue
		x = -MOD / 2
		row = []
		while x < MOD / 2 - 1e-3:
			bw = min(0.15 + 0.11 * rng.random(), MOD / 2 - x)
			if MOD / 2 - (x + bw) < 0.09:
				bw = MOD / 2 - x
			step = 0.008 * int(rng.random() * 3)
			front = 0.04 + step + 0.004 * li
			dark = rng.random() < 0.25
			lo_v = (0.14, 0.3, 0.38)[li] + 0.08 * rng.random()
			k.rbox((x + bw / 2, (ya + yb) / 2, front / 2), (bw + 0.002, yb - ya, front), 0.0, "concrete_dark" if dark else "concrete",
				grad=(lo_v, lo_v + 0.2 + 0.2 * rng.random()))
			row.append((x, x + bw, front))
			x += bw
		fronts[li] = row
		if li > 0:
			# the day joint: the grout that ran out under the shutter, and where it dribbled
			k.rbox((0.0, ya + 0.005, 0.045), (MOD, 0.06, 0.09), 0.012, "concrete", grad=(0.45, 0.8))
			for _ in range(3):
				dx = (rng.random() - 0.5) * (MOD - 0.3)
				ln = 0.1 + 0.22 * rng.random()
				k.rbox((dx, ya - ln / 2, 0.04), (0.05 + 0.04 * rng.random(), ln, 0.085), 0.012, "concrete", grad=(0.3, 0.75))

	def front_at(li: int, x: float) -> float:
		for a, b, f in fronts.get(li, []):
			if a <= x <= b:
				return f
		return 0.06

	for li, (ya, yb) in enumerate(lifts):
		if li not in fronts:
			continue
		for x in (-0.58 + (rng.random() - 0.5) * 0.06, 0.52 + (rng.random() - 0.5) * 0.06):
			y = ya + (yb - ya) * 0.62
			tie_hole(k, x, y, front_at(li, x), rng, 0.55)
	if brick:
		# the old lining: sooty brick, a few gone, one course crushed out of true under the pour
		k.rbox((0.0, 0.56, 0.015), (MOD, 1.12, 0.03), 0.0, "soot", grad=(0.3, 0.6))
		ch = 0.16
		for j in range(7):
			x = -MOD / 2 - (0.2 if j % 2 else 0.0)
			while x < MOD / 2 - 1e-3:
				bl = 0.4
				a, b = max(x, -MOD / 2), min(x + bl, MOD / 2)
				x += bl
				if b - a < 0.06 or rng.random() < 0.07:
					continue
				sw = ("rock_brown", "rock_brown", "rock_warm", "rock_warm", "rock_dark", "dirt")[int(rng.random() * 6)]
				d = 0.055 + 0.02 * rng.random()
				k.rbox(((a + b) / 2, j * ch + ch / 2, d / 2 + 0.012), (b - a - 0.02, ch - 0.022, d), 0.0, sw, grad=(0.18 + 0.1 * rng.random(), 0.5 + 0.3 * rng.random()))
		# the waling the builders bolted across its head to hold it while they poured
		k.rbox((0.0, 1.2, 0.055), (MOD, 0.17, 0.085), 0.014, "timber_dark", grad=(0.15, 0.8))
		for x in (-0.7, 0.0, 0.7):
			k.rbox((x, 1.2, 0.1), (0.1, 0.1, 0.008), 0.002, "iron", grad=(0.3, 0.9))
			k.lathe([(0.022, 0.0), (0.016, 0.014)], "iron", 6, c=(x, 1.2, 0.103), xf=rot("x", 90.0), grad=(0.4, 0.95))
		for x in (-0.35, 0.4):
			patch(k, x - 0.05, x + 0.05, 0.62 + 0.2 * rng.random(), 1.11, 0.092, "damp", (0.3, 0.6), 0.3)
	else:
		# the damp: a tide up from the floor, higher on some boards than others
		top = 0.42
		for a, b, f in fronts[0]:
			top = min(0.62, max(0.26, top + (rng.random() - 0.5) * 0.16))
			patch(k, a + 0.004, b - 0.004, 0.2, top + 0.2, f + 0.002, "damp", (0.3, 0.6))
	# seepage down from a joint, and a couple of bar ends left sticking out
	for li in (1, 2):
		if li in fronts:
			x = (rng.random() - 0.5) * 1.4
			patch(k, x - 0.07, x + 0.07, lifts[li][0] + 0.1, lifts[li][1] - 0.03, front_at(li, x) + 0.0025, "damp", (0.3, 0.6), 0.35)
	bx = 0.2 + (rng.random() - 0.5) * 0.5
	k.tube([(bx, 1.62, 0.04), (bx + 0.01, 1.6, 0.085), (bx + 0.04, 1.54, 0.098)], 0.014, "rust", sides=5, grad=(0.3, 0.9))
	patch(k, bx - 0.035, bx + 0.035, 1.25, 1.6, front_at(1, bx) + 0.003, "rust", (0.2, 0.55), 0.2)
	# the kicker along its foot, the slop that ran out under it, and the old floor's rock it was poured onto
	k.rbox((0.0, 0.1, 0.05), (MOD, 0.2, 0.1), 0.02, "concrete_dark", grad=(0.12, 0.5))
	heap(k, (0.15, 0.0, 0.12), 0.9, 0.08, 0.16, "concrete_dark", rng, sides=8, rings=2, rough=0.3)
	for _ in range(5):
		r = 0.05 + 0.06 * rng.random()
		lump(k, ((rng.random() - 0.5) * 1.8, r * 0.5, 0.13 + 0.12 * rng.random()), r, rng, "rock_dark" if rng.random() < 0.5 else "rock", squash=(1.0, 0.7, 1.0))
	return p


# A stencil's letters, 3 cells by 5 (rows from the top): only ones that read the same in a mirror, since a
# mirrored layout mirrors the piece; and a mark is a palindrome ("A8A"), since a mirror turns their order too
# (#872: "A8" read "8A" on odd seeds).
GLYPHS = {
	"A": ("010", "101", "111", "101", "101"),
	"8": ("111", "101", "111", "101", "111"),
}


def stencil(k: Kit, text: str, x: float, y: float, at: float, hgt: float, face: str, sw: str = "paint_cream") -> None:
	"""`text` stencilled on a face (face "z-": the face at z = at looking to -z; "x-": at x = at looking to
	-x), its middle at x (the run along the face) and y: every cell its own dab, the stencil's bridges between."""
	cw = hgt / 5.0
	n = len(text)
	for g, ch in enumerate(text):
		for r, row in enumerate(GLYPHS[ch]):
			for c, bit in enumerate(row):
				if bit != "1":
					continue
				u = ((g - (n - 1) / 2.0) * cw * 4.0 + (c - 1) * cw) * (-1.0 if face == "z-" else 1.0)  # read from the side it faces
				v = y + (2 - r) * cw
				patch(k, x + u - cw * 0.44, x + u + cw * 0.44, v - cw * 0.44, v + cw * 0.44, at, sw, (0.22, 0.42), 1.0, face)


def footing() -> Piece:
	"""The bank's footing where it comes down through the drift: 2.05 by 2.0 m, 3.4 m high, about the
	middle of its foot. Cast in lifts against rough boards (every board's mark a ledge all the way round),
	fins of grout where the shutters met, tie holes weeping rust, damp up from the floor, bar ends left
	out of its head, the builders' grid mark stencilled on the two faces the drift passes (-z, then -x)
	and their level line in red."""
	p = Piece("ms_footing")
	k = p.k()
	rng = np.random.default_rng(41)
	sx, sy, sz = 2.05, 3.4, 2.0
	n = 12
	ch = sy / n
	steps = []
	for i in range(n):
		s = 0.0 if i < 2 else (0.016 if i in (7, 11) else 0.006)
		steps.append(s)
		dark = i < 2 or rng.random() < 0.2
		lo_v = 0.2 + 0.26 * min(1.0, i / 6.0) + 0.1 * rng.random()
		k.rbox((0.0, ch * (i + 0.5), 0.0), (sx - 2 * s, ch - 0.004, sz - 2 * s), 0.003, "concrete_dark" if dark else "concrete", grad=(lo_v, lo_v + 0.07))
	fz = -sz / 2 + 0.006  # the face the drift comes up to (its boards' own face)
	fx = -sx / 2 + 0.006  # the face the way round passes
	# fins: grout squeezed out where two shutters met
	for x in (-0.35, 0.62):
		k.rbox((x, 1.9, fz - 0.002), (0.022, 2.9, 0.02), 0.004, "concrete", grad=(0.5, 0.9))
	k.rbox((fx - 0.002, 1.9, 0.3), (0.02, 2.9, 0.022), 0.004, "concrete", grad=(0.5, 0.9))
	# tie holes and their rust, on both faces (built facing +z, then turned onto the face)
	for face, turn, half in (("z-", 180.0, sz / 2 - 0.006), ("x-", -90.0, sx / 2 - 0.006)):
		sub = Kit("tmp")
		for hx, hy in ((-0.62, 0.95), (0.55, 0.95), (-0.62, 2.35), (0.55, 2.35)):
			tie_hole(sub, hx, hy, half + 0.001, rng, 0.6)
		for hx in (-0.2, 0.75):
			patch(sub, hx - 0.09, hx + 0.09, 0.02, 0.3 + 0.3 * rng.random(), half + 0.002, "damp", (0.25, 0.6))
		_merge(k, sub, rot("y", turn))
	# the grid mark and the level line
	stencil(k, "A8A", -0.42, 1.6, fz - 0.003, 0.22, "z-")
	patch(k, -0.95, 0.1, 1.2, 1.22, fz - 0.003, "paint_red", (0.15, 0.4), 1.0, "z-")
	patch(k, -0.5, -0.36, 1.11, 1.2, fz - 0.0035, "paint_red", (0.15, 0.4), 0.05, "z-")
	stencil(k, "A8A", 0.1, 1.6, fx - 0.003, 0.2, "x-")
	patch(k, -0.6, 0.75, 1.2, 1.22, fx - 0.003, "paint_red", (0.15, 0.4), 1.0, "x-")
	# bar ends out of its head, bent over, and what has run down from them
	for x, bend in ((0.3, -0.07), (0.52, 0.05), (-0.75, 0.04)):
		k.tube([(x, 2.95, fz + 0.03), (x, 2.95, fz - 0.14), (x + bend, 2.86, fz - 0.2)], 0.016, "rust", sides=5, grad=(0.3, 0.9))
		patch(k, x - 0.04, x + 0.04, 2.3 + 0.2 * rng.random(), 2.93, fz - 0.0045, "rust", (0.2, 0.55), 0.2, "z-")
	k.tube([(fx + 0.03, 2.8, -0.5), (fx - 0.12, 2.8, -0.5), (fx - 0.17, 2.72, -0.46)], 0.016, "rust", sides=5, grad=(0.3, 0.9))
	return p


def _merge(k: Kit, sub: Kit, xf: Matrix) -> None:
	"""Moves `sub`'s faces into k, turned by xf (a Blender-space matrix about the origin)."""
	uv_s = sub.uv
	made = {}
	for v in sub.bm.verts:
		made[v] = k.bm.verts.new(xf @ v.co)
	for f in sub.bm.faces:
		nf = k.bm.faces.new([made[v] for v in f.verts])
		nf.smooth = f.smooth
		for a, b in zip(nf.loops, f.loops):
			a[k.uv].uv = b[uv_s].uv
	sub.bm.free()


def spikes(k: Kit, c, n: int, rng, up=(0.0, 1.0, 0.0), r: float = 0.07, ln: float = 0.2, sw: str = "timber_end") -> None:
	"""A snapped timber's splinters: n long thin spikes standing off c towards game direction `up`, fanned."""
	u = Vector(up).normalized()
	side = u.cross(Vector((0.0, 0.0, 1.0)))
	if side.length < 0.1:
		side = u.cross(Vector((1.0, 0.0, 0.0)))
	side.normalize()
	fore = u.cross(side)
	for i in range(n):
		a = 6.283 * i / n + rng.random()
		off = (side * math.cos(a) + fore * math.sin(a)) * r * (0.35 + 0.65 * rng.random())
		tip = u * ln * (0.5 + 0.7 * rng.random()) + off * 0.9
		a0 = Vector(c) + off
		beam(k, tuple(a0), tuple(a0 + tip), 0.035, 0.02, sw, bevel=0.0, grad=(0.45, 1.0), hint=tuple(side))


def crushed_set() -> Piece:
	"""An old set the footing was poured straight onto (third pass, #872: built to its real size, a hand
	deep, since the cutters lie on the floor in front of it). A broken timber set, flat against the
	concrete: one post snapped at chest height, its top half folded over and still dogged to the cap; the
	cap's split end sticking down out of the concrete over it; the other post driven down and burst, its lid
	tipped; a lagging board cracked across them; roof rock jammed between, the concrete that ran out round the
	lot set in a tongue. About the foot of the concrete's face, which is behind it at -z; 0.8 m along x,
	0.25 out, 2.05 high."""
	p = Piece("ms_crushed_set")
	k = p.k()
	rng = np.random.default_rng(57)
	# the post that snapped: its stump, long splinters up out of it
	log(k, (-0.25, 0.0, 0.125), (-0.23, 1.2, 0.12), 0.22, ends=False)
	k.rbox((-0.25, 0.04, 0.125), (0.3, 0.08, 0.24), 0.014, "timber_dark", grad=(0.1, 0.7))
	spikes(k, (-0.23, 1.19, 0.12), 7, rng, (0.12, 1.0, 0.0), 0.08, 0.3)
	strap(k, (-0.24, 0.62, 0.122), (0.25, 0.05, 0.245))
	# its top half, folded over towards the cap it is still dogged to, splinters down out of its break
	log(k, (-0.12, 1.3, 0.13), (0.2, 1.76, 0.12), 0.2, "timber_dark", ends=False)
	spikes(k, (-0.12, 1.31, 0.13), 6, rng, (-0.55, -0.8, 0.0), 0.07, 0.26)
	# the cap: sheared, its end out of the concrete and down, split along its grain
	log(k, (0.2, 1.93, 0.0), (0.27, 1.82, 0.215), 0.22, hint=(1.0, 0.0, 0.0))
	beam(k, (0.12, 1.9, 0.03), (0.02, 1.62, 0.2), 0.05, 0.12, "timber_end", bevel=0.004, grad=(0.4, 1.0), hint=(1.0, 0.0, 0.0))  # the split half, peeled
	spikes(k, (0.265, 1.82, 0.2), 5, rng, (0.2, -0.9, 0.15), 0.07, 0.12)
	dog(k, (0.2, 1.74, 0.2), (0.24, 1.9, 0.215))
	# the other post: driven down and burst at its head, its lid tipped off
	log(k, (0.25, 0.0, 0.12), (0.29, 0.66, 0.125), 0.22, ends=False)
	k.rbox((0.26, 0.04, 0.125), (0.3, 0.08, 0.24), 0.014, "timber_dark", grad=(0.1, 0.7))
	spikes(k, (0.29, 0.65, 0.125), 8, rng, (0.0, 1.0, 0.0), 0.1, 0.16)
	k.rbox((0.2, 0.8, 0.125), (0.36, 0.045, 0.22), 0.008, "timber_end", xf=rot("z", 24.0), grad=(0.3, 0.9))
	# a lagging board cracked across the two of them
	beam(k, (-0.4, 0.86, 0.225), (-0.02, 0.98, 0.232), 0.15, 0.03, "plank_grey", bevel=0.005, grad=(0.2, 0.95), hint=(0.0, 0.0, 1.0))
	beam(k, (-0.03, 0.99, 0.232), (0.1, 0.9, 0.225), 0.15, 0.03, "plank", bevel=0.005, grad=(0.2, 0.95), hint=(0.0, 0.0, 1.0))
	# the rock that came down with it, jammed between the timber and the concrete
	lo, hi = (-0.4, 0.0, 0.0), (0.4, 1.5, 0.24)
	boulder(k, (0.0, 0.26, 0.1), (0.2, 0.28, 0.12), rng, lo, hi, "rock", None, 0.04, None, 1)
	boulder(k, (0.02, 1.2, 0.08), (0.16, 0.16, 0.09), rng, lo, hi, "rock_brown", None, 0.0, None, 1)
	boulder(k, (-0.05, 0.62, 0.07), (0.12, 0.12, 0.07), rng, lo, hi, "rock_warm", None, 0.0, None, 1)
	for _ in range(4):
		r = 0.035 + 0.03 * rng.random()
		lump(k, ((rng.random() - 0.5) * 0.7, r * 0.85, 0.06 + 0.14 * rng.random()), r, rng, "rock")
	# the concrete that ran out round it and set
	heap(k, (0.2, 1.98, 0.0), 0.26, 0.1, 0.1, "concrete", rng, sides=7, rings=2, rough=0.3)
	heap(k, (0.0, 0.0, 0.03), 0.4, 0.1, 0.1, "concrete_dark", rng, sides=8, rings=2, rough=0.3)
	return p


def skirt(kind: str, seed: int, out: float = 0.5, high: float = 0.2) -> Piece:
	"""Rubble at a wall's foot: 2 m along x, lying from the wall's face out to z `out`, `high` at most."""
	p = Piece(kind)
	k = p.k()
	rng = np.random.default_rng(seed)
	heap(k, (-0.45, 0.0, out * 0.52), 0.5, high, out * 0.44, "rock", rng, sides=7, rings=2)
	heap(k, (0.5, 0.0, out * 0.48), 0.44, high * 0.8, out * 0.4, "rock_dark", rng, sides=7, rings=2)
	for _ in range(9):
		x = (rng.random() - 0.5) * 1.8
		r = (0.05 + 0.09 * rng.random()) * min(1.0, out / 0.5 + 0.2)
		lump(k, (x, r * 0.5, out * (0.24 + rng.random() * 0.64)), r, rng, "coal" if rng.random() < 0.3 else "rock", squash=(1.0, 0.7, 1.0))
	return p


# --- The timber --------------------------------------------------------------------------------------

# A set's cap: its top this far over the sill (HSMineshaft.SET_RISE: the roof's rock sits on it).
CAP_TOP = 2.94


def wedges(k: Kit, xs, y: float, z: float = 0.0, along: str = "x") -> None:
	"""Folding wedges driven between a cap's top (at y) and the rock: one at each x (or z), biting 5 cm up."""
	for i, x in enumerate(xs):
		c = (x, y + 0.025, z + (0.03 if i % 2 else -0.03)) if along == "x" else (z + (0.03 if i % 2 else -0.03), y + 0.025, x)
		size = (0.24, 0.06, 0.18) if along == "x" else (0.18, 0.06, 0.24)
		k.rbox(c, size, 0.01, "timber_end", xf=rot("z" if along == "x" else "x", 7.0 if i % 2 else -7.0), grad=(0.3, 0.9))


def frame_a() -> Piece:
	"""A gallery set (third pass, #872: built to carry the roof): two plumb posts 2.6 m apart in the clear,
	each on a foot block and under a lid; a heavy cap bar across their heads, tight under the rock, wedges
	driven over it; two long braces from the posts' shoulders up to a bolster under the cap's middle (the A
	a gallery's sets make down its length); a collar tie between the braces the lantern hangs from. About
	the middle of its sill, across x; CAP_TOP high."""
	p = Piece("ms_frame_a")
	k = p.k()
	cap = CAP_TOP - 0.14
	for sx in (-1, 1):
		x = sx * POST_X
		log(k, (x, -0.14, 0.0), (x - sx * 0.02, cap - 0.17, 0.0), POST_T)
		k.rbox((x + sx * 0.02, 0.05, 0.0), (0.4, 0.1, 0.38), 0.02, "timber_dark", grad=(0.1, 0.7))  # the foot block
		k.rbox((x - sx * 0.02, cap - 0.155, 0.0), (0.38, 0.04, 0.32), 0.008, "timber_end", grad=(0.3, 0.9))  # the lid
		# the brace, its foot on a cleat spiked to the post, its head against the bolster
		log(k, (x - sx * 0.1, 1.98, 0.0), (sx * 0.14, cap - 0.2, 0.0), 0.2, hint=(0.0, 0.0, 1.0))
		k.rbox((x - sx * 0.19, 1.84, 0.0), (0.14, 0.24, 0.24), 0.014, "timber_dark", xf=rot("z", sx * -8.0), grad=(0.2, 0.85))
		dog(k, (x - sx * 0.08, 1.9, 0.135), (x - sx * 0.3, 2.2, 0.115))
		dog(k, (x - sx * 0.03, cap - 0.36, 0.135), (x - sx * 0.03, cap + 0.02, 0.145))  # across the post and the cap
		strap(k, (x, 1.15, 0.0), (POST_T + 0.03, 0.06, POST_T + 0.03))
	log(k, (-POST_X - 0.26, cap, 0.0), (POST_X + 0.26, cap, 0.0), 0.28)
	k.rbox((0.0, cap - 0.2, 0.0), (0.56, 0.12, 0.28), 0.02, "timber_dark", grad=(0.3, 0.9))  # the bolster
	wedges(k, (-1.3, -0.5, 0.45, 1.25), CAP_TOP)
	log(k, (-0.64, 2.4, -0.02), (0.64, 2.4, -0.02), 0.15, "timber_dark")
	for sx in (-1, 1):
		strap(k, (sx * 0.5, 2.4, -0.02), (0.05, 0.19, 0.19))
	k.tube([(0.0, 2.33, -0.02), (0.0, 2.3, -0.02), (0.02, 2.275, -0.02)], 0.012, "iron", sides=4, grad=(0.3, 0.9))  # the lantern's hook
	return p


def frame_b() -> Piece:
	"""A gallery set, the flat cap: two posts leaning in a little under a heavy cap bar, knee braces making
	the trapezoid, lids and wedges at the heads. About the middle of its sill, across x."""
	p = Piece("ms_frame_b")
	k = p.k()
	for sx in (-1, 1):
		x = sx * POST_X
		log(k, (x, -0.14, 0.0), (x - sx * 0.05, CAP_Y, 0.0), POST_T)
		k.rbox((x + sx * 0.02, 0.05, 0.0), (0.4, 0.1, 0.38), 0.02, "timber_dark", grad=(0.1, 0.7))
		log(k, (x - sx * 0.1, 1.86, 0.0), (sx * 0.86, CAP_Y + 0.02, 0.0), 0.15, "timber_dark", hint=(0.0, 0.0, 1.0))
		dog(k, (x - sx * 0.06, CAP_Y - 0.2, 0.135), (x - sx * 0.12, CAP_Y + 0.14, 0.15))
		strap(k, (x, 1.0, 0.0), (POST_T + 0.03, 0.06, POST_T + 0.03))
	log(k, (-POST_X - 0.26, CAP_Y + 0.14, 0.0), (POST_X + 0.26, CAP_Y + 0.14, 0.0), 0.28)
	for sx in (-1, 1):
		k.rbox((sx * (POST_X + 0.16), CAP_Y + 0.32, 0.0), (0.2, 0.08, 0.24), 0.012, "timber_end", xf=rot("z", sx * 8.0), grad=(0.3, 0.9))
	wedges(k, (-0.55, 0.5), CAP_Y + 0.28)
	k.tube([(0.0, CAP_Y, 0.0), (0.0, CAP_Y - 0.03, 0.0), (0.02, CAP_Y - 0.055, 0.0)], 0.012, "iron", sides=4, grad=(0.3, 0.9))
	return p


def frame_low(kind: str, broken: bool) -> Piece:
	"""The squeeze's set: two short props 1.3 m apart in the clear under a cap whose underside is 1.08 m
	off the floor (a crouch). `broken`: the cap has cracked and one prop has kicked out under the fall."""
	p = Piece(kind)
	k = p.k()
	px = 0.77
	for sx in (-1, 1):
		x = sx * px
		if broken and sx > 0:
			log(k, (x + 0.1, -0.1, 0.05), (x - 0.02, 0.62, 0.0), 0.22)
			log(k, (x - 0.02, 0.6, 0.0), (x - 0.2, 1.06, -0.04), 0.2, "timber_dark")
			k.lathe([(0.11, 0.0), (0.0, 0.22)], "timber_end", 4, c=(x - 0.02, 0.6, 0.02), xf=rot("z", 50.0), grad=(0.4, 1.0), cap_bottom=False, soft=False)
		else:
			log(k, (x, -0.1, 0.0), (x - sx * 0.02, 1.08, 0.0), 0.22)
		k.rbox((x, 0.04, 0.0), (0.34, 0.08, 0.32), 0.016, "timber_dark", grad=(0.1, 0.7))
	if broken:
		log(k, (-px - 0.2, 1.19, 0.0), (0.06, 1.17, 0.0), 0.22)
		log(k, (0.04, 1.17, 0.0), (px + 0.2, 1.19, 0.0), 0.22, "timber_dark")
		for i in range(3):
			k.lathe([(0.03, 0.0), (0.0, 0.18)], "timber_end", 3, c=(0.03, 1.1 + i * 0.05, -0.06 + i * 0.06), xf=rot("z", 70.0 - i * 60.0), grad=(0.4, 1.0), cap_bottom=False, soft=False)
		dog(k, (-0.2, 1.24, 0.115), (0.24, 1.24, 0.115))
	else:
		log(k, (-px - 0.2, 1.19, 0.0), (px + 0.2, 1.19, 0.0), 0.22)
	for sx in (-1, 1):
		k.rbox((sx * (px + 0.02), 1.085, 0.0), (0.3, 0.04, 0.26), 0.008, "timber_end", grad=(0.3, 0.9))  # the lid
	wedges(k, (-0.6, 0.55), 1.3)
	return p


def post() -> Piece:
	"""A single pit prop, 2.6 m: a lid and a wedge at its head, a foot block. About its foot."""
	p = Piece("ms_post")
	k = p.k()
	log(k, (0.0, -0.1, 0.0), (0.02, 2.5, 0.0), 0.24)
	k.rbox((0.0, 0.05, 0.0), (0.38, 0.1, 0.36), 0.02, "timber_dark", grad=(0.1, 0.7))
	k.rbox((0.01, 2.55, 0.0), (0.46, 0.09, 0.3), 0.016, "timber_dark", grad=(0.4, 0.95))
	k.rbox((0.13, 2.47, 0.0), (0.16, 0.08, 0.18), 0.01, "timber_end", xf=rot("z", -14.0), grad=(0.3, 0.9))
	strap(k, (0.01, 1.3, 0.0), (0.27, 0.06, 0.27))
	return p


def stub_cap() -> Piece:
	"""A cap bar the bank's builders sawed off short when they shuttered the vault's floor: 0.9 m of it
	out from the wall (-z) on a prop's head, its end pale. About the prop's foot, the wall behind at -z."""
	p = Piece("ms_stub_cap")
	k = p.k()
	log(k, (0.0, -0.1, 0.0), (0.0, 2.3, 0.0), 0.24)
	k.rbox((0.0, 0.05, 0.0), (0.38, 0.1, 0.36), 0.02, "timber_dark", grad=(0.1, 0.7))
	log(k, (0.0, 2.43, -0.3), (0.0, 2.43, 0.62), 0.26)
	k.rbox((0.0, 2.43, 0.625), (0.2, 0.2, 0.012), 0.0, "timber_end", grad=(0.5, 1.0))
	dog(k, (0.135, 2.2, 0.02), (0.14, 2.5, 0.1))
	strap(k, (0.0, 1.2, 0.0), (0.27, 0.06, 0.27))
	return p


def lagging() -> Piece:
	"""Lagging boards between two sets: 2 m along x, from 1.05 to 2.25 m up, a hair in front of the rock
	(z 0.44 to 0.5 off the wall's face): six rough boards, one gone, one slipped."""
	p = Piece("ms_lagging")
	k = p.k()
	rng = np.random.default_rng(9)
	y = 1.05
	for i in range(6):
		hh = 0.17 + 0.03 * rng.random()
		if i == 3:
			y += hh + 0.03
			continue
		tilt = -7.0 if i == 1 else (rng.random() - 0.5) * 2.0
		ln = MOD - 0.3 if i != 4 else MOD - 0.9
		x = 0.0 if i != 4 else -0.3
		k.rbox((x, y + hh / 2 - (0.07 if i == 1 else 0.0), 0.47), (ln, hh, 0.045), 0.008, "plank" if i % 2 else "plank_grey", xf=rot("z", tilt), grad=(0.15, 0.95))
		y += hh + 0.03
	return p


def crib(kind: str, h: float) -> Piece:
	"""A cribbing pack: crossed timbers stacked to hold the roof, 0.9 m square, h high. About its foot."""
	p = Piece(kind)
	k = p.k()
	rng = np.random.default_rng(int(h * 100))
	t = 0.19
	n = int(round(h / t))
	for i in range(n):
		y = (i + 0.5) * h / n
		for s in (-1, 1):
			o = s * (0.33 + (rng.random() - 0.5) * 0.03)
			ln = 0.9 + (rng.random() - 0.5) * 0.08
			sw = "timber" if (i + (s > 0)) % 3 else "timber_dark"
			if i % 2:
				log(k, (-ln / 2, y, o), (ln / 2, y, o), t - 0.01, sw, hint=(0.0, 1.0, 0.0))
			else:
				log(k, (o, y, -ln / 2), (o, y, ln / 2), t - 0.01, sw, hint=(0.0, 1.0, 0.0))
	if h > 2.0:  # a pack to the roof: wedges driven over its top course
		wedges(k, (-0.3, 0.3), h - 0.02, 0.33)
		wedges(k, (-0.28, 0.28), h - 0.02, -0.33)
	return p


def chock_pile() -> Piece:
	"""A store of chocks left by the road: short squared timbers laid side by side in courses, a couple
	tumbled off; 0.9 m square, 1.14 high. Not a pack: it holds nothing up. About its foot."""
	p = Piece("ms_chock_pile")
	k = p.k()
	rng = np.random.default_rng(77)
	t = 0.2
	for i in range(5):
		y = (i + 0.5) * t + 0.005
		n = 4 if i < 4 else 2
		for j in range(n):
			o = -0.33 + j * 0.22 + (rng.random() - 0.5) * 0.02 + (0.1 if i == 4 else 0.0)
			ln = 0.84 + (rng.random() - 0.5) * 0.08
			sw = "timber" if (i + j) % 3 else "timber_dark"
			if i % 2:
				log(k, (-ln / 2, y, o), (ln / 2, y, o), t - 0.015, sw, hint=(0.0, 1.0, 0.0))
			else:
				log(k, (o, y, -ln / 2), (o, y, ln / 2), t - 0.015, sw, hint=(0.0, 1.0, 0.0))
	log(k, (-0.38, 1.03, -0.2), (0.3, 1.06, -0.36), 0.17, "timber_dark", hint=(0.0, 1.0, 0.0))  # one left skew on top
	return p


def pole() -> Piece:
	"""A plain lamp standard: a squared timber 2.6 m up from a foot block, its head sawn square (it carries a
	lamp arm, not the roof). About its foot."""
	p = Piece("ms_pole")
	k = p.k()
	log(k, (0.0, -0.1, 0.0), (0.0, 2.6, 0.0), 0.22)
	k.rbox((0.0, 0.05, 0.0), (0.36, 0.1, 0.34), 0.02, "timber_dark", grad=(0.1, 0.7))
	strap(k, (0.0, 1.3, 0.0), (0.25, 0.06, 0.25))
	return p


def lamp_arm() -> Piece:
	"""A lamp standard's arm: 0.45 m out towards +z from the standard's head on a knee brace, a hook under
	its end (0.24 out, 0.15 under the head). About the standard's head."""
	p = Piece("ms_lamp_arm")
	k = p.k()
	log(k, (0.0, -0.08, -0.14), (0.0, -0.08, 0.42), 0.14, "timber_dark", hint=(0.0, 1.0, 0.0))
	beam(k, (0.0, -0.52, 0.1), (0.0, -0.14, 0.36), 0.1, 0.07, "timber", bevel=0.01, hint=(1.0, 0.0, 0.0))
	strap(k, (0.0, -0.08, 0.0), (0.26, 0.05, 0.16))
	dog(k, (0.115, -0.3, 0.05), (0.08, -0.05, 0.08))
	k.tube([(0.0, -0.15, 0.24), (0.0, -0.18, 0.24), (0.02, -0.2, 0.24)], 0.012, "iron", sides=4, grad=(0.3, 0.9))
	return p


def roof_lagging() -> Piece:
	"""The lagging over a gallery's caps: boards from one set's cap to the next (2 m along x, scaled to the
	sets' spacing; 2.9 m across z), lying on the caps' tops (y 0) with the roof's rock on them: seven rough
	boards, one gone, one cracked and hanging. What carries the rock between two sets."""
	p = Piece("ms_roof_lagging")
	k = p.k()
	rng = np.random.default_rng(19)
	for i in range(7):
		z = -1.32 + i * 0.44 + (rng.random() - 0.5) * 0.06
		if i == 4:
			continue
		sw = "plank_grey" if i % 2 else "plank"
		if i == 2:  # cracked: two halves, the long one hanging
			beam(k, (-1.14, 0.02, z), (-0.2, 0.02, z), 0.2, 0.04, sw, bevel=0.006, grad=(0.2, 0.95), hint=(0.0, 1.0, 0.0))
			beam(k, (-0.22, 0.01, z), (1.14, -0.09, z + 0.03), 0.2, 0.04, sw, bevel=0.006, grad=(0.2, 0.95), hint=(0.0, 1.0, 0.0))
			continue
		beam(k, (-1.14, 0.02, z), (1.14, 0.02, z + (rng.random() - 0.5) * 0.05), 0.2 + 0.04 * rng.random(), 0.04, sw, bevel=0.006,
			grad=(0.2, 0.95), hint=(0.0, 1.0, 0.0))
	return p


def roof_lip() -> Piece:
	"""What is left of an old roof along a wall where the rest was taken down (the chamber under the vault):
	2 m along x, a ledge of bedded rock standing 0.7 m out of the wall's face (+z) and hanging 0.45 from y 0,
	flat underneath: what a stub cap still holds."""
	p = Piece("ms_roof_lip")
	k = p.k()
	rng = np.random.default_rng(91)
	x = -MOD / 2 - OVER
	while x < MOD / 2 + OVER - 0.1:
		bw = min(0.5 + 0.5 * rng.random(), MOD / 2 + OVER - x)
		out = 0.5 + 0.2 * rng.random()
		block(k, (x + 0.02, -0.45, 0.0), (x + bw - 0.02, 0.0, out), rng, BASES[int(rng.random() * len(BASES))], None, (rng.random() - 0.5) * 0.12,
			(2, 1, 0.012), True)
		x += bw
	return p


def trestle_deck() -> Piece:
	"""The trestle's deck: 2 m along x by 1.8 m, planks across two stringers, its top at y 0 (laid along
	the incline, tilted by HSMineshaft). About the middle of its top."""
	p = Piece("ms_trestle_deck")
	k = p.k()
	rng = np.random.default_rng(31)
	n = 9
	for i in range(n):
		x = -1.0 + (i + 0.5) * 2.0 / n
		ln = 1.8 - (0.0 if i != 5 else 0.16)
		k.rbox((x, -0.03, 0.0 if i != 5 else 0.06), (2.0 / n - 0.025, 0.06, ln), 0.008, "plank" if i % 3 else "plank_grey",
			xf=rot("y", (rng.random() - 0.5) * 2.4), grad=(0.3, 0.95))
	for sz in (-1, 1):
		log(k, (-1.0, -0.17, sz * 0.66), (1.0, -0.17, sz * 0.66), 0.2, "timber_dark", hint=(0.0, 1.0, 0.0), ends=False)
	return p


def trestle_bent(kind: str, h: float) -> Piece:
	"""A trestle bent: two legs splayed under a cap, a cross brace, a sill; h high to the cap's top
	(scaled a little in y where the deck is higher or lower), 1.8 m across z. About the sill's middle."""
	p = Piece(kind)
	k = p.k()
	for sz in (-1, 1):
		log(k, (0.0, 0.0, sz * 0.86), (0.0, h - 0.2, sz * 0.7), 0.2, hint=(1.0, 0.0, 0.0))
	log(k, (0.0, h - 0.1, -0.95), (0.0, h - 0.1, 0.95), 0.22, "timber", hint=(0.0, 1.0, 0.0))
	log(k, (0.0, 0.08, -1.0), (0.0, 0.08, 1.0), 0.18, "timber_dark", hint=(0.0, 1.0, 0.0))
	beam(k, (0.12, 0.3, -0.8), (0.12, h - 0.45, 0.68), 0.13, 0.05, "plank", bevel=0.01, hint=(1.0, 0.0, 0.0))
	if h > 2.0:
		beam(k, (-0.12, 0.3, 0.8), (-0.12, h - 0.45, -0.68), 0.13, 0.05, "plank_grey", bevel=0.01, hint=(1.0, 0.0, 0.0))
	return p


def handrail(kind: str, slope: float) -> Piece:
	"""A rough timber guard, 2 m of run along x: three posts, a top rail and a mid rail, 1.1 m high. With
	`slope` it falls that much per metre towards +x (the trestle's side), its posts plumb. About the
	middle of its run, at the deck."""
	p = Piece(kind)
	k = p.k()
	def y(x: float) -> float:
		return -slope * x
	for x in (-0.9, 0.0, 0.9):
		log(k, (x, y(x) - 0.25, 0.0), (x, y(x) + 1.12, 0.0), 0.13, "timber", hint=(0.0, 0.0, 1.0))
	beam(k, (-1.0, y(-1.0) + 1.04, 0.07), (1.0, y(1.0) + 1.04, 0.07), 0.05, 0.14, "plank", bevel=0.012)
	beam(k, (-1.0, y(-1.0) + 0.56, 0.07), (1.0, y(1.0) + 0.56, 0.07), 0.045, 0.12, "plank_grey", bevel=0.012)
	return p


def incline_floor() -> Piece:
	"""The incline's road: 2 m along x by 3.7 m, a thin bed of trodden dirt and slack, its top at y 0 (laid
	along the slope), with foot battens across the travelling way (z > 0.3). About its middle."""
	p = Piece("ms_incline_floor")
	k = p.k()
	rng = np.random.default_rng(57)
	k.rbox((0.0, -0.03, 0.0), (2.0, 0.06, 3.7), 0.0, "dirt", grad=(0.3, 0.8))
	for i in range(4):
		x = -0.75 + i * 0.5
		k.rbox((x, 0.02, 1.02 + (rng.random() - 0.5) * 0.06), (0.12, 0.05, 1.42), 0.012, "plank_grey" if i % 2 else "plank",
			xf=rot("y", (rng.random() - 0.5) * 3.0), grad=(0.3, 0.9))
	for _ in range(5):
		lump(k, ((rng.random() - 0.5) * 1.8, 0.02, 0.4 + rng.random() * 1.2), 0.03 + 0.03 * rng.random(), rng, "coal")
	return p


def shaft_collar() -> Piece:
	"""The old winding shaft's foot at the pit bottom: four timbers up into the roof round a 0.7 m shaft,
	two rings of bearers, the landing's sill, a kibble's chain hanging down the middle. About the shaft's
	middle on the floor; 3.15 m high, open towards -z (the loading side)."""
	p = Piece("ms_shaft_collar")
	k = p.k()
	r = 0.5
	for sx in (-1, 1):
		for sz in (-1, 1):
			log(k, (sx * r, -0.1, sz * r), (sx * r, 3.15, sz * r), 0.18)
	for y in (2.05, 2.85):
		for s in (-1, 1):
			log(k, (-r - 0.2, y, s * r), (r + 0.2, y, s * r), 0.15, "timber_dark", hint=(0.0, 1.0, 0.0))
			log(k, (s * r, y + 0.15, -r - 0.2), (s * r, y + 0.15, r + 0.2), 0.15, "timber_dark", hint=(0.0, 1.0, 0.0))
	# boards up three sides (not the loading side)
	for (ax, o) in (("x", 1), ("x", -1), ("z", 1)):
		for i in range(4):
			y = 0.2 + i * 0.42
			if (i + o) % 4 == 3:
				continue
			if ax == "x":
				k.rbox((o * (r + 0.06), y + 0.17, 0.0), (0.035, 0.34, 2 * r - 0.2), 0.008, "plank" if i % 2 else "plank_grey", grad=(0.2, 0.95))
			else:
				k.rbox((0.0, y + 0.17, o * (r + 0.06)), (2 * r - 0.2, 0.34, 0.035), 0.008, "plank_grey" if i % 2 else "plank", grad=(0.2, 0.95))
	# the sill and the chain
	k.rbox((0.0, 0.04, 0.0), (2 * r + 0.3, 0.08, 2 * r + 0.3), 0.012, "plank_grey", grad=(0.2, 0.7))
	k.rbox((0.0, 0.085, 0.0), (0.6, 0.012, 0.6), 0.0, "soot", grad=(0.1, 0.3))
	for i in range(9):
		y = 2.78 - i * 0.07
		k.lathe([(0.012, -0.03), (0.022, 0.0), (0.012, 0.03)], "iron", 4, c=(0.0, y, 0.0), xf=rot("y", 90.0 * (i % 2)), grad=(0.3, 0.9), soft=False)
	k.tube([(0.0, 2.2, 0.0), (0.0, 2.12, 0.0), (0.03, 2.07, 0.0), (0.0, 2.03, 0.0)], 0.014, "iron", sides=4, grad=(0.3, 0.9))
	# the sky up the shaft: a small cold patch at the top
	p.k(COLD).quad((-0.42, 2.8, -0.42), (0.42, 2.8, -0.42), (0.42, 2.8, 0.42), (-0.42, 2.8, 0.42), [(0.0, 0.0)] * 4)
	return p


# --- The rails ---------------------------------------------------------------------------------------

GAUGE = 0.35  # a rail's middle off the track's


def sleeper(k: Kit, x: float, z: float, yaw: float, rng, ln: float = 1.0) -> None:
	k.rbox((x, 0.012, z), (ln, 0.07, 0.17), 0.014, "timber_dark" if rng.random() < 0.6 else "plank_grey", xf=rot("y", yaw), grad=(0.15, 0.9))


def rail_run(k: Kit, pts, lift: float = 0.0) -> None:
	"""A rail through game points (its foot on the sleepers): a web, and a bright worn head."""
	for a, b in zip(pts[:-1], pts[1:]):
		beam(k, (a[0], a[1] + 0.075 + lift, a[2]), (b[0], b[1] + 0.075 + lift, b[2]), 0.04, 0.06, "rust", bevel=0.006, grad=(0.2, 0.9))
		beam(k, (a[0], a[1] + 0.112 + lift, a[2]), (b[0], b[1] + 0.112 + lift, b[2]), 0.06, 0.02, "rail", bevel=0.004, grad=(0.55, 1.0))


def track(kind: str, ln: float) -> Piece:
	"""Rail on sleepers: `ln` along z about the origin, 0.7 m gauge, a sleeper every half metre, dog spikes."""
	p = Piece(kind)
	k = p.k()
	rng = np.random.default_rng(int(ln * 10))
	n = int(round(ln / 0.5))
	for i in range(n):
		z = -ln / 2 + (i + 0.5) * ln / n
		sleeper(k, (rng.random() - 0.5) * 0.06, z, (rng.random() - 0.5) * 7.0, rng)
		for sx in (-1, 1):
			k.rbox((sx * GAUGE + 0.045, 0.06, z + 0.03), (0.03, 0.03, 0.03), 0.005, "iron", grad=(0.3, 0.9))
	for sx in (-1, 1):
		rail_run(k, [(sx * GAUGE, 0.0, -ln / 2), (sx * GAUGE, 0.0, ln / 2)])
	return p


CURVE_R = 1.5


def track_curve() -> Piece:
	"""A quarter turn to the right, 1.5 m radius: in at the origin heading -z (north), out at (1.5, 0, -1.5)
	heading +x. Sleepers fanned, the outer rail a little proud."""
	p = Piece("ms_track_curve")
	k = p.k()
	rng = np.random.default_rng(77)
	cx, cz = CURVE_R, 0.0
	steps = 8
	def at(r: float, t: float) -> tuple:
		a = math.pi - t * math.pi / 2  # from (-r, 0) round to (0, -r), seen from above
		return (cx + r * math.cos(a), 0.0, cz - r * math.sin(a))
	for i in range(5):
		t = (i + 0.5) / 5
		a = math.pi - t * math.pi / 2
		x, _y, z = at(CURVE_R, t)
		sleeper(k, x, z, math.degrees(a) + 180.0 + (rng.random() - 0.5) * 6.0, rng)
	for off in (-GAUGE, GAUGE):
		rail_run(k, [at(CURVE_R + off, i / steps) for i in range(steps + 1)])
	return p


def track_buckled() -> Piece:
	"""A buckled length under the roof fall: 2 m along z; one rail has sprung and kicked up, a sleeper is
	broken, a fishplate hangs on one bolt."""
	p = Piece("ms_track_buckled")
	k = p.k()
	rng = np.random.default_rng(83)
	for i in range(4):
		z = -1.0 + (i + 0.5) * 0.5
		if i == 2:
			sleeper(k, -0.22, z, 11.0, rng, 0.56)
			k.lathe([(0.05, 0.0), (0.0, 0.15)], "timber_end", 3, c=(0.08, 0.02, z + 0.02), xf=rot("z", -80.0), grad=(0.4, 1.0), cap_bottom=False, soft=False)
		else:
			sleeper(k, 0.0, z, (rng.random() - 0.5) * 12.0, rng)
	rail_run(k, [(-GAUGE, 0.0, -1.0), (-GAUGE, 0.0, 1.0)])
	rail_run(k, [(GAUGE, 0.0, -1.0), (GAUGE, 0.0, -0.25)])
	rail_run(k, [(GAUGE + 0.02, 0.0, -0.1), (GAUGE + 0.1, 0.1, 0.45), (GAUGE + 0.2, 0.2, 1.0)])
	k.rbox((GAUGE, 0.08, -0.22), (0.014, 0.09, 0.22), 0.003, "iron", xf=rot("x", 18.0), grad=(0.3, 0.9))
	return p


def buffer_stop() -> Piece:
	"""The rail's end: two baulks crossed over the rails, a third behind. About the track's end, the
	track running off to -z."""
	p = Piece("ms_buffer")
	k = p.k()
	log(k, (-0.62, 0.2, 0.05), (0.62, 0.2, 0.05), 0.22, "timber_dark", hint=(0.0, 1.0, 0.0))
	log(k, (-0.5, 0.42, 0.1), (0.5, 0.42, 0.1), 0.2, "timber", hint=(0.0, 1.0, 0.0))
	for sx in (-1, 1):
		log(k, (sx * 0.45, 0.0, 0.3), (sx * 0.45, 0.5, 0.12), 0.14, "timber_dark", hint=(1.0, 0.0, 0.0))
	k.rbox((0.0, 0.42, -0.012), (0.3, 0.12, 0.02), 0.004, "paint_red", grad=(0.3, 0.9))
	return p


def rope() -> Piece:
	"""The incline's haulage rope: 2 m along x at the rail's height (laid along the slope), slack, over a
	wooden roller on an iron stand in the middle. About the middle, on the road."""
	p = Piece("ms_rope")
	k = p.k()
	k.tube([(-1.0, 0.14, 0.0), (-0.5, 0.11, 0.015), (0.0, 0.17, 0.0), (0.5, 0.1, -0.015), (1.0, 0.14, 0.0)], 0.022, "rope", sides=5, grad=(0.3, 0.95))
	k.lathe([(0.055, -0.16), (0.045, -0.1), (0.045, 0.1), (0.055, 0.16)], "timber_dark", 8, c=(0.0, 0.1, 0.0), xf=rot("x", 90.0), grad=(0.3, 0.9))
	for sz in (-1, 1):
		k.rbox((0.0, 0.07, sz * 0.19), (0.07, 0.14, 0.02), 0.004, "iron", grad=(0.2, 0.9))
	return p


# --- Things left behind ------------------------------------------------------------------------------

def lantern() -> Piece:
	"""A hanging lantern, chunky: hung from the origin (the hook's eye), 0.44 m down: a wire bail, a tin
	cap with a chimney, a lit glass in four brass bars, a brass font."""
	p = Piece("ms_lantern")
	k = p.k()
	k.tube([(0.0, 0.0, 0.0), (0.0, -0.05, 0.0)], 0.01, "iron", sides=4, grad=(0.3, 0.9))
	k.tube([(-0.085, -0.17, 0.0), (-0.09, -0.1, 0.0), (0.0, -0.05, 0.0), (0.09, -0.1, 0.0), (0.085, -0.17, 0.0)], 0.008, "iron", sides=4, grad=(0.3, 0.9))
	k.lathe([(0.03, -0.11), (0.045, -0.12), (0.04, -0.15), (0.1, -0.17), (0.105, -0.19), (0.08, -0.2)], "tin", 8, grad=(0.3, 1.0))
	p.k(FLAME).lathe([(0.07, -0.37), (0.082, -0.33), (0.082, -0.24), (0.07, -0.2)], "chalk", 8, grad=(0.3, 1.0), cap_bottom=False, cap_top=False)
	for i in range(4):
		a = math.pi / 4 + i * math.pi / 2
		x, z = 0.09 * math.cos(a), 0.09 * math.sin(a)
		k.tube([(x, -0.2, z), (x, -0.375, z)], 0.008, "brass", sides=4, grad=(0.3, 0.95))
	k.lathe([(0.075, -0.44), (0.105, -0.43), (0.105, -0.385), (0.085, -0.37)], "brass", 8, grad=(0.2, 1.0))
	return p


def safety_lamp() -> Piece:
	"""A miner's safety lamp stood on the floor, its flame gone blue (firedamp about, or just a goofy old
	lamp): a brass font, a short glass, a tall gauze in rods, a ring. 0.3 m high. About its foot."""
	p = Piece("ms_safety_lamp")
	k = p.k()
	k.lathe([(0.06, 0.0), (0.07, 0.012), (0.07, 0.07), (0.055, 0.085)], "brass", 8, grad=(0.2, 1.0))
	p.k(COLD).lathe([(0.046, 0.085), (0.05, 0.1), (0.05, 0.14), (0.046, 0.15)], "chalk", 8, grad=(0.3, 1.0), cap_bottom=False, cap_top=False)
	k.lathe([(0.055, 0.15), (0.055, 0.162), (0.04, 0.166), (0.036, 0.25), (0.045, 0.255), (0.045, 0.268), (0.0, 0.275)], "tin", 8, grad=(0.3, 1.0), cap_bottom=False)
	for i in range(4):
		a = i * math.pi / 2
		x, z = 0.058 * math.cos(a), 0.058 * math.sin(a)
		k.tube([(x, 0.085, z), (x, 0.16, z)], 0.005, "brass", sides=3, grad=(0.3, 0.9))
	k.tube([(-0.03, 0.275, 0.0), (-0.035, 0.31, 0.0), (0.0, 0.33, 0.0), (0.035, 0.31, 0.0), (0.03, 0.275, 0.0)], 0.006, "iron", sides=4, grad=(0.3, 0.9))
	return p


def canary_cage() -> Piece:
	"""The canary's cage, hung from the origin: a brass dome of wires over a tin tray, a perch, and the
	canary still on it (stuffed, we hope), yellow. 0.5 m down."""
	p = Piece("ms_canary_cage")
	k = p.k()
	k.tube([(0.0, 0.0, 0.0), (0.0, -0.07, 0.0)], 0.009, "iron", sides=4, grad=(0.3, 0.9))
	k.lathe([(0.02, -0.07), (0.03, -0.085), (0.0, -0.1)], "brass", 6, grad=(0.3, 1.0))
	r, top, bot = 0.13, -0.1, -0.44
	for i in range(10):
		a = 2 * math.pi * i / 10
		x, z = math.cos(a), math.sin(a)
		k.tube([(0.0, top, 0.0), (x * r * 0.6, top - 0.04, z * r * 0.6), (x * r, top - 0.12, z * r), (x * r, bot, z * r)], 0.0045, "brass", sides=3, grad=(0.3, 1.0))
	for y in (top - 0.12, -0.3):
		k.lathe([(r + 0.004, y - 0.006), (r + 0.004, y + 0.006)], "brass", 10, grad=(0.5, 1.0), cap_bottom=False, cap_top=False)
	k.lathe([(r + 0.012, bot - 0.03), (r + 0.016, bot), (r + 0.004, bot + 0.006), (0.0, bot + 0.006)], "tin", 10, grad=(0.3, 0.9))
	k.tube([(-r, -0.34, 0.0), (r, -0.34, 0.0)], 0.007, "timber_dark", sides=4, grad=(0.3, 0.9))
	# the canary: a body, a head, a beak, a tail
	k.lathe([(0.0, 0.0), (0.026, 0.012), (0.032, 0.04), (0.02, 0.066), (0.0, 0.072)], "canary", 7, c=(0.0, -0.335, 0.0), grad=(0.3, 1.0))
	k.lathe([(0.0, 0.0), (0.02, 0.012), (0.02, 0.03), (0.0, 0.04)], "canary", 6, c=(0.012, -0.275, 0.0), grad=(0.6, 1.0))
	k.lathe([(0.007, 0.0), (0.0, 0.02)], "rust", 4, c=(0.03, -0.258, 0.0), xf=rot("z", -90.0), grad=(0.5, 1.0), cap_bottom=False)
	k.rbox((-0.04, -0.31, 0.0), (0.05, 0.008, 0.022), 0.002, "canary", xf=rot("z", 28.0), grad=(0.2, 0.7))
	return p


def tally_board() -> Piece:
	"""The hewers' tally: a slate on a board nailed to a prop, chalk strokes in fives, a number, a string
	with a stub of chalk. 0.5 x 0.62, about its middle, its face to +z."""
	p = Piece("ms_tally_board")
	k = p.k()
	k.rbox((0.0, 0.0, 0.012), (0.5, 0.62, 0.024), 0.008, "plank", grad=(0.2, 0.95))
	k.rbox((0.0, 0.01, 0.03), (0.42, 0.5, 0.014), 0.004, "slate", grad=(0.3, 0.9))
	for row in range(3):
		y = 0.17 - row * 0.15
		for g in range(3 if row < 2 else 2):
			x0 = -0.17 + g * 0.125
			for s in range(4):
				k.rbox((x0 + s * 0.02, y, 0.038), (0.007, 0.085, 0.003), 0.0, "chalk", xf=rot("z", (s - 1.5) * 3.0), grad=(0.5, 1.0))
			k.rbox((x0 + 0.03, y, 0.039), (0.1, 0.007, 0.003), 0.0, "chalk", xf=rot("z", 30.0), grad=(0.5, 1.0))
	for sx in (-1, 1):
		k.lathe([(0.012, 0.0), (0.008, 0.006), (0.0, 0.007)], "iron", 5, c=(sx * 0.2, 0.27, 0.024), xf=rot("x", 90.0), grad=(0.4, 0.9), cap_bottom=False)
	k.tube([(0.2, -0.2, 0.03), (0.23, -0.3, 0.035), (0.21, -0.38, 0.03)], 0.004, "rope", sides=3, grad=(0.3, 0.9))
	k.rbox((0.21, -0.4, 0.03), (0.016, 0.05, 0.016), 0.003, "chalk", grad=(0.5, 1.0))
	return p


def tub_body(k: Kit, rng, load: bool) -> None:
	"""A coal tub about the origin on the rails (its wheels' treads at y 0.115, the rail's head): a tapered
	plank body in iron straps on a timber frame, four flanged wheels, a coupling each end."""
	y0, y1 = 0.3, 0.98
	bx, bz, tx, tz = 0.3, 0.5, 0.44, 0.64
	bot = [(-bx, y0, bz), (bx, y0, bz), (bx, y0, -bz), (-bx, y0, -bz)]
	top = [(-tx, y1, tz), (tx, y1, tz), (tx, y1, -tz), (-tx, y1, -tz)]
	vb = [k.bm.verts.new(B(v)) for v in bot]
	vt = [k.bm.verts.new(B(v)) for v in top]
	faces = [k.bm.faces.new(list(reversed(vb)))]
	for i in range(4):
		j = (i + 1) % 4
		faces.append(k.bm.faces.new([vb[i], vb[j], vt[j], vt[i]]))
	bmesh.ops.recalc_face_normals(k.bm, faces=faces)
	k.paint(faces, "timber", (0.1, 0.95))
	inner = [k.bm.verts.new(B((v[0] * 0.9, y1 - 0.02, v[2] * 0.93))) for v in top]
	lid = [k.bm.faces.new(inner)]
	bmesh.ops.recalc_face_normals(k.bm, faces=lid)
	k.paint(lid, "soot", (0.1, 0.3))
	for a, b in zip(top, top[1:] + top[:1]):
		beam(k, a, b, 0.06, 0.06, "iron", bevel=0.01, grad=(0.5, 1.0))
	for (b0, t0) in zip(bot, top):
		beam(k, (b0[0] * 1.03, b0[1], b0[2] * 1.03), (t0[0] * 1.03, t0[1], t0[2] * 1.03), 0.07, 0.07, "rust", bevel=0.01, grad=(0.15, 0.95))
	for f in (-0.33, 0.33):
		for sx in (-1, 1):
			beam(k, (sx * (bx + 0.014), y0, f * bz), (sx * (tx + 0.014), y1, f * tz), 0.07, 0.016, "iron", bevel=0.004, grad=(0.2, 0.95), hint=(1.0, 0.0, 0.0))
	for sx in (-1, 1):
		k.rbox((sx * 0.21, 0.25, 0.0), (0.09, 0.1, 1.2), 0.014, "timber_dark", grad=(0.1, 0.6))
	for z in (-0.36, 0.36):
		k.tube([(-0.4, 0.27, z), (0.4, 0.27, z)], 0.026, "iron", sides=6, grad=(0.3, 0.9))
		for sx in (-1, 1):
			turn = rot("z", 90.0 * sx)
			k.lathe([(0.05, -0.035), (0.155, -0.03), (0.155, 0.022), (0.185, 0.027), (0.185, 0.042), (0.05, 0.046)], "rust", 10, c=(sx * GAUGE, 0.27, z), xf=turn,
				grad=(0.2, 0.95), soft=False)
			k.lathe([(0.05, 0.046), (0.035, 0.068), (0.0, 0.07)], "iron", 6, c=(sx * GAUGE, 0.27, z), xf=turn, grad=(0.3, 0.9), cap_bottom=False)
	for sz in (-1, 1):
		k.rbox((0.0, 0.36, sz * (bz + 0.07)), (0.18, 0.08, 0.12), 0.014, "iron", grad=(0.2, 0.8))
		k.tube([(0.0, 0.36, sz * (bz + 0.12)), (0.0, 0.36, sz * (bz + 0.22)), (0.0, 0.42, sz * (bz + 0.26)), (0.0, 0.47, sz * (bz + 0.22))], 0.018, "rust", sides=5,
			grad=(0.3, 0.9))
	# a number, painted on the side
	k.rbox((tx * 0.86 + 0.012, 0.72, 0.0), (0.012, 0.2, 0.2), 0.0, "paint_cream", xf=rot("z", -12.0), grad=(0.3, 0.9))
	k.rbox((tx * 0.86 + 0.02, 0.72, 0.0), (0.012, 0.13, 0.04), 0.0, "paint_red", xf=rot("z", -12.0), grad=(0.3, 0.9))
	if load:
		heap(k, (0.0, y1 - 0.12, 0.0), tx - 0.05, 0.26, tz - 0.06, "coal", rng, sides=9, rings=3, rough=0.2)
		for _ in range(9):
			a, rr = rng.random() * 6.283, rng.random() * 0.3
			lump(k, (math.cos(a) * rr * 0.9, y1 + 0.02 + 0.1 * (1 - rr / 0.3), math.sin(a) * rr * 1.5), 0.06 + 0.05 * rng.random(), rng, "coal")


def tub() -> Piece:
	p = Piece("ms_tub")
	tub_body(p.k(), np.random.default_rng(13), True)
	return p


def tub_tipped() -> Piece:
	"""A tub off the road and on its side, its load shot across the floor. About the middle of the
	wreck's foot; it lies along z, its mouth to +x."""
	p = Piece("ms_tub_tipped")
	k = p.k()
	rng = np.random.default_rng(17)
	body = Kit("tub_tmp")
	tub_body(body, rng, False)
	turn = Matrix.Translation(B((0.02, 0.5, 0.0))) @ rot("z", -97.0) @ Matrix.Translation(B((0.0, -0.1, 0.0)))
	for v in body.bm.verts:
		v.co = turn @ v.co
	# into this piece's own mesh, UVs and all
	tmp = bpy.data.meshes.new("tub_tmp")
	body.bm.to_mesh(tmp)
	body.bm.free()
	k.bm.from_mesh(tmp)
	bpy.data.meshes.remove(tmp)
	k.uv = k.bm.loops.layers.uv.verify()
	heap(k, (1.05, 0.0, 0.05), 0.62, 0.3, 0.6, "coal", rng, sides=9, rings=3, rough=0.25)
	for _ in range(10):
		a, rr = rng.random() * 6.283, 0.3 + rng.random() * 0.6
		lump(k, (1.05 + math.cos(a) * rr, 0.05, 0.05 + math.sin(a) * rr), 0.05 + 0.06 * rng.random(), rng, "coal")
	return p


def coal_pile() -> Piece:
	"""A heap of coal against a wall or loose on the floor: 1.6 x 1.3, 0.55 high, big glinting lumps."""
	p = Piece("ms_coal_pile")
	k = p.k()
	rng = np.random.default_rng(41)
	heap(k, (0.0, 0.0, 0.0), 0.8, 0.5, 0.64, "coal", rng, sides=10, rings=3, rough=0.2)
	for _ in range(14):
		a, rr = rng.random() * 6.283, rng.random() * 0.62
		r = 0.07 + 0.08 * rng.random()
		lump(k, (math.cos(a) * rr, 0.48 * (1 - rr / 0.75) ** 1.2 + r * 0.2, math.sin(a) * rr * 0.8), r, rng, "coal")
	return p


def roof_fall() -> Piece:
	"""The roof fall that makes the squeeze: 2.8 m along x by 1.7 m, 1.3 m high, lying from the wall at
	-z out to z 0.85: slabs come down off the roof onto a broken cap and a pack. About its foot's middle."""
	p = Piece("ms_roof_fall")
	k = p.k()
	rng = np.random.default_rng(91)
	heap(k, (-0.5, 0.0, -0.1), 0.95, 0.9, 0.7, "rock", rng, sides=9, rings=3, rough=0.28)
	heap(k, (0.75, 0.0, -0.2), 0.7, 0.7, 0.6, "rock_dark", rng, sides=8, rings=3, rough=0.28)
	for (x, y, z, r, sq) in ((-0.9, 0.95, -0.25, 0.5, (1.5, 0.45, 1.0)), (0.2, 1.05, -0.1, 0.55, (1.4, 0.4, 1.1)), (0.95, 0.9, -0.3, 0.42, (1.3, 0.5, 1.0)),
			(-0.2, 0.45, 0.52, 0.34, (1.3, 0.7, 0.6)), (0.9, 0.3, 0.5, 0.28, (1.1, 0.8, 0.6)), (-1.05, 0.3, 0.5, 0.3, (0.9, 0.9, 0.6))):
		lump(k, (x, y, z), r, rng, "rock", squash=sq)
	log(k, (-1.3, 0.5, 0.62), (0.3, 0.95, 0.5), 0.2, "timber_dark")
	log(k, (0.5, 0.2, 0.7), (1.25, 0.75, 0.45), 0.18)
	k.lathe([(0.09, 0.0), (0.0, 0.2)], "timber_end", 4, c=(0.3, 0.95, 0.5), xf=rot("z", -70.0), grad=(0.4, 1.0), cap_bottom=False, soft=False)
	for _ in range(8):
		lump(k, ((rng.random() - 0.5) * 2.6, 0.05, 0.6 + rng.random() * 0.22), 0.05 + 0.06 * rng.random(), rng, "rock")
	return p


def cavein() -> Piece:
	"""The dead-end working's fall: fills a 1.7 m wide gallery to its roof (2.7 m), the heap running out
	1.9 m towards +x from its back at x -0.8. A snapped cap, a prop kicked out, a tub's corner showing."""
	p = Piece("ms_cavein")
	k = p.k()
	rng = np.random.default_rng(97)
	heap(k, (-0.3, 0.0, 0.0), 1.05, 1.9, 0.84, "rock", rng, sides=10, rings=4, rough=0.25)
	for (x, y, z, r, sq) in ((-0.55, 2.2, 0.1, 0.6, (1.0, 0.8, 1.2)), (-0.5, 1.5, -0.45, 0.5, (1.0, 0.9, 0.9)), (-0.45, 1.3, 0.5, 0.45, (1.0, 0.9, 0.8)),
			(0.1, 0.8, 0.3, 0.42, (1.1, 0.8, 0.9)), (0.2, 0.6, -0.4, 0.4, (1.0, 0.8, 0.9)), (0.7, 0.25, 0.1, 0.3, (1.2, 0.7, 1.0)), (-0.6, 2.5, -0.5, 0.4, (1.0, 0.7, 1.0))):
		lump(k, (x, y, z), r, rng, "rock", squash=sq)
	log(k, (0.2, 1.75, -0.82), (0.55, 1.2, 0.2), 0.22)
	log(k, (0.5, 1.15, 0.25), (0.62, 0.2, 0.72), 0.2, "timber_dark")
	k.lathe([(0.1, 0.0), (0.0, 0.22)], "timber_end", 4, c=(0.55, 1.2, 0.2), xf=rot("x", 60.0), grad=(0.4, 1.0), cap_bottom=False, soft=False)
	for _ in range(10):
		lump(k, (0.6 + rng.random() * 0.5, 0.05, (rng.random() - 0.5) * 1.4), 0.05 + 0.07 * rng.random(), rng, "coal" if rng.random() < 0.3 else "rock")
	return p


def puddle() -> Piece:
	"""Standing water in a hollow of the floor: an uneven dark mirror, 1.1 x 0.8, a hair over the floor."""
	p = Piece("ms_puddle")
	k = p.k()
	rng = np.random.default_rng(5)
	pts = []
	for i in range(9):
		a = 2 * math.pi * i / 9
		r = 0.8 + 0.3 * rng.random()
		pts.append(k.bm.verts.new(B((0.55 * r * math.cos(a), 0.012, 0.4 * r * math.sin(a)))))
	f = k.bm.faces.new(pts)
	f.normal_update()
	if f.normal.z < 0:
		f.normal_flip()
	for loop in f.loops:
		loop[k.uv].uv = kit.swatch_uv("puddle", 0.5 + loop.vert.co.x * 0.5, 0.6 + loop.vert.co.y * 0.4)
	return p


def tools() -> Piece:
	"""What a hewer left at the face: a pick and a square shovel leant on the wall (at -z), a tin bottle
	and a snap tin on the floor. 0.9 wide. About the foot's middle."""
	p = Piece("ms_tools")
	k = p.k()
	# the pick
	log(k, (-0.3, 0.0, 0.2), (-0.26, 0.95, -0.04), 0.045, "timber", ends=False)
	k.tube([(-0.52, 0.86, -0.02), (-0.38, 0.95, -0.04), (-0.26, 0.97, -0.04), (-0.14, 0.95, -0.04), (0.0, 0.86, -0.02)], [0.008, 0.024, 0.03, 0.024, 0.008], "iron", sides=5, grad=(0.3, 0.95))
	# the shovel
	log(k, (0.12, 0.3, 0.16), (0.2, 1.1, -0.04), 0.04, "timber_dark", ends=False)
	k.rbox((0.1, 0.16, 0.2), (0.24, 0.32, 0.02), 0.006, "tin", xf=rot("x", 14.0), grad=(0.2, 0.95))
	k.rbox((0.21, 1.14, -0.05), (0.13, 0.035, 0.035), 0.008, "timber_dark", grad=(0.4, 0.9))
	# the bottle and the tin
	k.lathe([(0.045, 0.0), (0.05, 0.01), (0.05, 0.16), (0.025, 0.19), (0.02, 0.22), (0.0, 0.225)], "tin", 8, c=(0.38, 0.0, 0.26), grad=(0.2, 1.0))
	k.rbox((0.34, 0.035, 0.42), (0.16, 0.07, 0.11), 0.012, "rust", xf=rot("y", 24.0), grad=(0.2, 0.9))
	return p


# --- The kit -----------------------------------------------------------------------------------------

BUILDERS = {
	"ms_wall_a": lambda: wall("ms_wall_a", 11),
	"ms_wall_b": lambda: wall("ms_wall_b", 23),
	"ms_wall_c": lambda: wall("ms_wall_c", 37),
	"ms_wall_d": lambda: wall("ms_wall_d", 49),
	"ms_wall_e": lambda: wall("ms_wall_e", 131),
	"ms_wall_f": lambda: wall("ms_wall_f", 149),
	"ms_wall_cut_a": lambda: wall("ms_wall_cut_a", 157, cut=(-0.6, 0.55)),
	"ms_wall_cut_b": lambda: wall("ms_wall_cut_b", 163, cut=(-0.35, 0.75)),
	"ms_wall_bulge_a": lambda: wall("ms_wall_bulge_a", 211, h=BULGE_H),
	"ms_wall_bulge_b": lambda: wall("ms_wall_bulge_b", 223, h=BULGE_H),
	"ms_wall_bulge_c": lambda: wall("ms_wall_bulge_c", 227, h=BULGE_H),
	"ms_wall_bulge_cut": lambda: wall("ms_wall_bulge_cut", 229, h=BULGE_H, cut=(-0.5, 0.6)),
	"ms_wall_thin_a": lambda: wall("ms_wall_thin_a", 61, dmax=THIN),
	"ms_wall_thin_b": lambda: wall("ms_wall_thin_b", 67, dmax=THIN),
	"ms_wall_thin_c": lambda: wall("ms_wall_thin_c", 173, dmax=THIN),
	"ms_wall_thin_d": lambda: wall("ms_wall_thin_d", 179, dmax=THIN),
	"ms_wall_low_a": lambda: wall("ms_wall_low_a", 79, h=LOW_H),
	"ms_wall_low_b": lambda: wall("ms_wall_low_b", 83, h=LOW_H),
	"ms_wall_low_c": lambda: wall("ms_wall_low_c", 191, h=LOW_H),
	"ms_wall_top_a": lambda: wall("ms_wall_top_a", 89, h=TOP_H, foot=False, seam=None),
	"ms_wall_top_b": lambda: wall("ms_wall_top_b", 97, h=TOP_H, foot=False, seam=None),
	"ms_wall_top_c": lambda: wall("ms_wall_top_c", 193, h=TOP_H, foot=False, seam=None),
	"ms_wall_top_thin": lambda: wall("ms_wall_top_thin", 101, h=TOP_H, dmax=THIN, foot=False, seam=None),
	"ms_wall_top_thin_b": lambda: wall("ms_wall_top_thin_b", 197, h=TOP_H, dmax=THIN, foot=False, seam=None),
	"ms_roof_a": lambda: _roof("ms_roof_a", 3, 1),
	"ms_roof_b": lambda: _roof("ms_roof_b", 8, 1),
	"ms_roof_c": lambda: _roof("ms_roof_c", 14, 2),
	"ms_roof_d": lambda: _roof("ms_roof_d", 21, 1),
	"ms_roof_e": lambda: _roof("ms_roof_e", 27, 2),
	"ms_roof_sag": lambda: _roof("ms_roof_sag", 33, 0, True),
	"ms_roof_seat": lambda: _roof("ms_roof_seat", 39, 0, False, True),
	"ms_roof_seat_b": lambda: _roof("ms_roof_seat_b", 43, 0, False, True),
	"ms_seam": lambda: seam("ms_seam", SEAM_OUT),
	"ms_seam_thin": lambda: seam("ms_seam_thin", SEAM_OUT_THIN),
	"ms_roof_slab_a": lambda: roof_slab("ms_roof_slab_a", 5),
	"ms_roof_slab_b": lambda: roof_slab("ms_roof_slab_b", 9),
	"ms_concrete_wall": lambda: concrete_wall("ms_concrete_wall", 71, False),
	"ms_concrete_wall_b": lambda: concrete_wall("ms_concrete_wall_b", 77, False),
	"ms_concrete_wall_brick": lambda: concrete_wall("ms_concrete_wall_brick", 73, True),
	"ms_footing": footing,
	"ms_crushed_set": crushed_set,
	"ms_skirt_a": lambda: skirt("ms_skirt_a", 5),
	"ms_skirt_b": lambda: skirt("ms_skirt_b", 6),
	"ms_skirt_thin_a": lambda: skirt("ms_skirt_thin_a", 15, 0.3, 0.11),
	"ms_skirt_thin_b": lambda: skirt("ms_skirt_thin_b", 16, 0.3, 0.11),
	"ms_frame_a": frame_a,
	"ms_frame_b": frame_b,
	"ms_frame_low": lambda: frame_low("ms_frame_low", False),
	"ms_frame_low_broken": lambda: frame_low("ms_frame_low_broken", True),
	"ms_post": post,
	"ms_stub_cap": stub_cap,
	"ms_lagging": lagging,
	"ms_crib_tall": lambda: crib("ms_crib_tall", 2.3),
	"ms_crib_low": lambda: crib("ms_crib_low", 1.14),
	"ms_chock_pile": chock_pile,
	"ms_pole": pole,
	"ms_lamp_arm": lamp_arm,
	"ms_roof_lagging": roof_lagging,
	"ms_roof_lip": roof_lip,
	"ms_trestle_deck": trestle_deck,
	"ms_trestle_bent": lambda: trestle_bent("ms_trestle_bent", 3.0),
	"ms_trestle_bent_short": lambda: trestle_bent("ms_trestle_bent_short", 1.5),
	"ms_handrail": lambda: handrail("ms_handrail", 0.0),
	"ms_handrail_slope": lambda: handrail("ms_handrail_slope", SLOPE),
	"ms_incline_floor": incline_floor,
	"ms_shaft_collar": shaft_collar,
	"ms_track": lambda: track("ms_track", 2.0),
	"ms_track_1m": lambda: track("ms_track_1m", 1.0),
	"ms_track_curve": track_curve,
	"ms_track_buckled": track_buckled,
	"ms_buffer": buffer_stop,
	"ms_rope": rope,
	"ms_lantern": lantern,
	"ms_safety_lamp": safety_lamp,
	"ms_canary_cage": canary_cage,
	"ms_tally_board": tally_board,
	"ms_tub": tub,
	"ms_tub_tipped": tub_tipped,
	"ms_coal_pile": coal_pile,
	"ms_roof_fall": roof_fall,
	"ms_cavein": cavein,
	"ms_puddle": puddle,
	"ms_tools": tools,
}


def _roof(kind: str, seed: int, heavy: int = 1, boards: bool = False, seat: bool = False) -> Piece:
	p = Piece(kind)
	rock_roof(p.k(), seed, ROOF_SAG, heavy, boards, seat)
	return p


# --- The sheet ---------------------------------------------------------------------------------------

def paint_atlas() -> tuple:
	"""hs_props_kit's atlas for this kit's swatches, with the styles it lacks: rust, coal, rock."""
	s, orm = kit.paint_atlas(1024, 863)
	size = 1024
	for name, (i, _base, _alt, _rough, _metal, style) in SWATCH.items():
		c, r = i % kit.COLS, i // kit.COLS
		x0, y0 = c / kit.COLS, r / kit.ROWS
		m = (s.X >= x0) & (s.X < x0 + 1.0 / kit.COLS) & (s.Y >= y0) & (s.Y < y0 + 1.0 / kit.ROWS)
		lv = np.clip((s.Y - y0) * kit.ROWS, 0, 1)
		if style == "rust":
			n = hs_paint.fbm(size, size, 44, 44, s._seed(), 3)
			s.shade(np.where(m, 0.20 * hs_paint.smooth(0.55, 0.78, n) - 0.36 * hs_paint.smooth(0.46, 0.22, n), 0.0))
			scale = hs_paint.vnoise(size, size, 150, 150, s._seed())
			s.shade(np.where(m & (scale > 0.86), 0.16, 0.0))
		elif style == "coal":
			facets = np.round(hs_paint.fbm(size, size, 34, 34, s._seed(), 2) * 5.0) / 5.0
			s.shade(np.where(m, (facets - 0.5) * 0.5, 0.0))
			sheen = np.exp(-((lv - 0.9) / 0.06) ** 2) * (0.4 + 0.6 * facets)
			s.shade(np.where(m, 0.22 * sheen, 0.0))
		elif style == "rock":
			# brush strokes and a little grit only: the facets carry the form, not a painted pattern
			stroke = hs_paint.fbm(size, size, 60, 9, s._seed(), 2)
			s.shade(np.where(m, (stroke - 0.5) * 0.12, 0.0))
			grit = hs_paint.vnoise(size, size, 220, 220, s._seed())
			s.shade(np.where(m, np.where(grit > 0.9, 0.08, np.where(grit < 0.08, -0.1, 0.0)), 0.0))
	# The shared atlas sinks every swatch's shadow to blue (hs_paint.COOL), which is right for a painted
	# prop in a lit room and wrong for rock in the dark: unlit rock went blue. The rock, coal, concrete and
	# the dark keep their own (warm) hue at every value: the paint's light and dark, the base colour's hue.
	weights = np.array([0.3, 0.59, 0.11], np.float32)
	for name in WARM_SHADOW:
		i, base = SWATCH[name][0], hs_paint.srgb(SWATCH[name][1])
		c, r = i % kit.COLS, i // kit.COLS
		x0, y0 = c / kit.COLS, r / kit.ROWS
		m = (s.X >= x0) & (s.X < x0 + 1.0 / kit.COLS) & (s.Y >= y0) & (s.Y < y0 + 1.0 / kit.ROWS)
		lum = (s.img * weights).sum(axis=-1, keepdims=True)
		own = lum * (base / max(1e-4, float((base * weights).sum())))
		s.img = np.where(m[..., None], own * (1.0 - COOL_LEFT) + s.img * COOL_LEFT, s.img)
	return s, orm


def paint_sheets(preview_dir: str) -> dict:
	TEX_DIR.mkdir(parents=True, exist_ok=True)
	atlas, orm = paint_atlas()
	images = {"shaft": hs_paint.save_png(bpy, "hs_mineshaft_paint", atlas.to_bytes(), str(TEX_DIR / "hs_mineshaft_paint.png"))}
	small = orm[::4, ::4]
	orm_rgba = np.ones((small.shape[0], small.shape[1], 4), np.float32)
	orm_rgba[..., :3] = small
	hs_paint.save_png(bpy, "hs_mineshaft_paint_orm", orm_rgba, str(TEX_DIR / "hs_mineshaft_paint_orm.png"))
	if preview_dir:
		hs_paint.save_png(bpy, "hs_mineshaft_paint_preview", atlas.to_bytes(), os.path.join(preview_dir, "ms_sheet_hs_mineshaft_paint.png"))
	return images


def materials(images: dict) -> dict:
	out = {}
	m = bpy.data.materials.new("hs_mineshaft_paint")
	m.use_nodes = True
	bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Roughness"].default_value = 0.8
	tex = m.node_tree.nodes.new("ShaderNodeTexImage")
	tex.image = images["shaft"]
	m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	out[SHAFT] = m
	for key, name, base, glow in ((FLAME, "hs_mineshaft_flame", (1.0, 0.72, 0.36, 1.0), (1.0, 0.62, 0.25, 1.0)),
			(COLD, "hs_mineshaft_cold", (0.55, 0.8, 1.0, 1.0), (0.35, 0.7, 1.0, 1.0))):
		m = bpy.data.materials.new(name)
		m.use_nodes = True
		bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
		bsdf.inputs["Base Color"].default_value = base
		bsdf.inputs["Emission Color"].default_value = glow
		bsdf.inputs["Emission Strength"].default_value = 4.0
		out[key] = m
	return out


# --- Main --------------------------------------------------------------------------------------------

def main() -> None:
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	preview = next((a.split("=", 1)[1] for a in argv if a.startswith("--preview=")), "")
	only = next((a.split("=", 1)[1].split(",") for a in argv if a.startswith("--only=")), [])
	assembly = next((a.split("=", 1)[1] for a in argv if a.startswith("--assembly=")), "")
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	mats = materials(paint_sheets(os.path.dirname(preview) if preview else ""))

	objects = {}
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
		total += n
		print("[hs-mineshaft] %-22s %5d triangles  x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f" % (kind, n, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))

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
	print("[hs-mineshaft] %d kinds, %d triangles -> %s" % (len(BUILDERS), total, GLB))
	if preview or assembly:
		render_previews(scene, objects, preview, only, assembly)


def _stage(scene) -> tuple:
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
	lights = []
	for name, energy, euler, colour in (("PreviewSun", 3.2, (50.0, 0.0, 35.0), (1.0, 0.92, 0.8)), ("PreviewFill", 1.1, (62.0, 0.0, -140.0), (0.7, 0.8, 1.0))):
		data = bpy.data.lights.new(name, "SUN")
		data.energy = energy
		data.color = colour
		sun = bpy.data.objects.new(name, data)
		sun.rotation_euler = tuple(math.radians(v) for v in euler)
		scene.collection.objects.link(sun)
		lights.append(sun)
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
	return floor, cam_obj, world, lights


def render_previews(scene, objects: dict, prefix: str, only: list, assembly: str) -> None:
	"""EEVEE stills, one kind at a time on a dark floor: PREFIX<kind>.png; and (assembly) a length of
	gallery put together from the kit under its own lanterns, to judge the whole before the game does."""
	floor, cam_obj, world, lights = _stage(scene)
	if prefix:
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
			floor.location = (0.0, 0.0, min(0.0, lo.z) - 0.002)
			target = (lo + hi) / 2.0
			size = hi - lo
			reach = max(size.x * 0.62, size.z * 0.72, size.y * 0.5, 0.12)
			yaw = math.radians(28.0 if size.x >= size.y * 0.8 else 62.0)
			pitch = math.radians(16.0)
			cam_obj.location = target + Vector((math.sin(yaw) * math.cos(pitch), -math.cos(yaw) * math.cos(pitch), math.sin(pitch))) * (reach * 2.5 + 0.25)
			cam_obj.rotation_euler = (target - cam_obj.location).normalized().to_track_quat("-Z", "Y").to_euler()
			scene.render.filepath = "%s%s.png" % (prefix, kind)
			bpy.ops.render.render(write_still=True)
			print("[hs-mineshaft] preview", scene.render.filepath)
	if not assembly:
		return
	for others in objects.values():
		for o in others:
			o.hide_render = True
	for sun in lights:
		sun.data.energy = 0.0
	bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
	bg.inputs[0].default_value = (0.02, 0.025, 0.04, 1.0)
	bg.inputs[1].default_value = 1.0
	floor.location = (0.0, 0.0, 0.0)

	def put(kind: str, x: float, y: float, z: float, yaw: float = 0.0) -> None:
		"""An instance of `kind` at game (x, y, z), turned yaw degrees about up."""
		for o in objects[kind]:
			c = bpy.data.objects.new("asm_" + o.name, o.data)
			c.matrix_world = Matrix.Translation(B((x, y, z))) @ rot("y", yaw)
			scene.collection.objects.link(c)

	# a gallery along game -z: walls at x -1.85 and 1.85 (their rock standing in), sets every 2 m
	walls = ["ms_wall_a", "ms_wall_b", "ms_wall_c", "ms_wall_d"]
	roofs = ["ms_roof_a", "ms_roof_b", "ms_roof_c"]
	for i in range(7):
		z = -1.0 - i * 2.0
		put(walls[i % 4], -1.85, 0.0, z, 90.0)
		put(walls[(i + 2) % 4], 1.85, 0.0, z, -90.0)
		put("ms_skirt_a" if i % 2 else "ms_skirt_b", -1.85, 0.0, z, 90.0)
		put("ms_skirt_b" if i % 2 else "ms_skirt_a", 1.85, 0.0, z, -90.0)
		for j in range(3):
			put(roofs[(i + j) % 3], (j - 1) * ROOF_Z, 3.0, z, 90.0)
		put("ms_frame_a", 0.0, 0.0, z - 1.0)
		put("ms_track", -0.55, 0.0, z)
		if i % 2 == 0:
			put("ms_lantern", 0.0, 2.3, z - 1.02)
			data = bpy.data.lights.new("asm_lamp", "POINT")
			data.energy = 260.0
			data.color = (1.0, 0.68, 0.36)
			data.shadow_soft_size = 0.1
			lamp = bpy.data.objects.new("asm_lamp", data)
			lamp.location = B((0.0, 1.95, z - 1.02))
			scene.collection.objects.link(lamp)
	put("ms_tub", -0.55, 0.0, -6.2)
	put("ms_lagging", -1.85, 0.0, -5.0, 90.0)
	put("ms_coal_pile", 0.85, 0.0, -8.6)
	put("ms_tools", 1.1, 0.0, -3.4, -90.0)
	scene.render.resolution_x, scene.render.resolution_y = (1280, 720)
	cam_obj.data.lens = 22
	cam_obj.location = B((0.35, 1.55, 0.6))
	cam_obj.rotation_euler = (B((-0.1, 1.35, -8.0)) - cam_obj.location).normalized().to_track_quat("-Z", "Y").to_euler()
	scene.render.filepath = assembly
	bpy.ops.render.render(write_still=True)
	print("[hs-mineshaft] assembly", assembly)


main()
