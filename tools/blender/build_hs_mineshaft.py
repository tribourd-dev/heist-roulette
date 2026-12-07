"""High Street's forgotten coal mine as a timber-framed mineshaft (#863): the kit the
galleries are built from. Faceted rock in modules (walls, thin walls, low walls for the
squeeze, tops for the tall stope, roofs, the bank's board-marked foundation, rubble
skirts), the timber that is the architecture (A-frame and flat-cap sets, the squeeze's
low sets, props, lagging, cribbing, the trestle's deck, bents and handrails, the old
winding shaft's collar), rails on sleepers (straight, a curve, a buckled length), the
incline's haulage rope, and the things left behind (lanterns, a blue safety lamp, a
canary cage, a tally slate, a tipped tub, the roof fall, the cave-in, coal). Built in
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
and a join is never a straight line; one coal seam runs through them all.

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

# This kit's swatches: name -> (cell, base, alt, roughness, metallic, style). Cool slate rock, warm
# orange timber, black glinting coal: one dominant, one accent (the art bible), a notch more saturated
# than a real pit.
SWATCH = {
	"rock": (0, "#38393E", "#48494F", 0.9, 0.0, "rock"),
	"rock_pale": (1, "#62646A", "#7A7C82", 0.88, 0.0, "rock"),
	"rock_dark": (2, "#1B1C20", "#26272C", 0.92, 0.0, "rock"),
	"rock_warm": (3, "#463F38", "#564E46", 0.9, 0.0, "rock"),
	"coal": (4, "#14151B", "#272A35", 0.3, 0.0, "coal"),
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
	"concrete": (15, "#8B8A83", "#A4A39B", 0.85, 0.0, "plain"),
	"concrete_dark": (16, "#5E5E5A", "#73736D", 0.9, 0.0, "plain"),
	"dirt": (17, "#3A342F", "#4B443D", 0.95, 0.0, "plain"),
	"chalk": (18, "#E6E1D2", "#F4F0E4", 0.9, 0.0, "plain"),
	"slate": (19, "#2B3138", "#394049", 0.6, 0.0, "plain"),
	"canary": (20, "#F0BE28", "#FFD84E", 0.6, 0.0, "plain"),
	"paint_red": (21, "#A62A1C", "#C63A26", 0.7, 0.0, "plain"),
	"paint_cream": (22, "#D6C9A2", "#E8DDBA", 0.8, 0.0, "plain"),
	"tin": (23, "#7C8488", "#9CA4A8", 0.45, 0.55, "brass"),
	"puddle": (24, "#161C26", "#27313F", 0.06, 0.0, "enamel"),
	"glass": (25, "#8FA7A0", "#BCD0C8", 0.15, 0.0, "enamel"),
	"soot": (26, "#08090B", "#101114", 1.0, 0.0, "plain"),
	"sack": (27, "#7A6648", "#917B58", 0.9, 0.0, "velvet"),
	"rock_blue": (28, "#333944", "#414854", 0.9, 0.0, "rock"),
	"rock_brown": (29, "#403835", "#4F4642", 0.9, 0.0, "rock"),
}
kit.SWATCH = SWATCH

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
ROOF_SAG = 0.6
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


def facet(k: Kit, faces, rng, base: str = "rock", seam=None, tone: float = 0.0) -> None:
	"""Paints rock faces one tone each: a ledge that looks up is pale, an undercut dark, the rest the
	base, lit from above and a little from the front; `seam` (y0, y1) is a band of coal."""
	light = B((0.25, 0.85, 0.45)).normalized()
	for f in faces:
		if not f.is_valid:
			continue
		f.smooth = False
		f.normal_update()
		n = f.normal
		up = n.z
		cy = sum(v.co.z for v in f.verts) / len(f.verts)
		sw = base
		if seam is not None and seam[0] <= cy <= seam[1]:
			sw = "coal"
		elif up > 0.45:
			sw = "rock_pale"
		elif up < -0.3:
			sw = "rock_dark"
		lit = max(0.0, min(1.0, n.dot(light) * 0.5 + 0.5))
		fv = 0.18 + 0.66 * lit + (rng.random() - 0.5) * 0.14 + tone
		fu = rng.random()
		for i, loop in enumerate(f.loops):
			loop[k.uv].uv = kit.swatch_uv(sw, fu + (i - 1) * 0.07, fv + (i % 2) * 0.05)


# The coal seam: one band at this height through every wall module, so it runs on from piece to piece.
SEAM = (0.93, 1.31)
# How far a module's masses may stand past its own ends and top: neighbours' rock runs into each other,
# so a join is never a straight line.
OVER = 0.15
BASES = ("rock", "rock", "rock", "rock", "rock_warm", "rock_warm", "rock_blue", "rock_brown")


def boulder(k: Kit, c, r, rng, lo, hi, base: str = "rock", seam=None, tone: float = 0.0, cull=None, detail: int = 2) -> None:
	"""A faceted rock mass: a jittered icosphere scaled to radii r = (along x, up y, out z) about c (game
	space), every corner held inside the box lo..hi (a held side is a flat broken face). `cull` (axis, sign,
	at): faces wholly behind that plane are dropped (they're inside the wall)."""
	made = bmesh.ops.create_icosphere(k.bm, subdivisions=detail, radius=1.0)
	verts = made["verts"]
	turn = Matrix.Rotation(rng.random() * 6.283, 4, "Z") @ Matrix.Rotation(rng.random() * 3.1, 4, "X")
	game = {}
	for v in verts:
		q = (turn @ v.co) * (0.74 + 0.36 * rng.random())
		g = [c[0] + q.x * r[0], c[1] + q.z * r[1], c[2] + q.y * r[2]]
		for a in range(3):
			g[a] = max(lo[a], min(hi[a], g[a]))
		game[v] = g
		v.co = B(g)
	faces = list({f for v in verts for f in v.link_faces})
	if cull is not None:
		axis, sign, at = cull
		dead = [f for f in faces if all((game[v][axis] - at) * sign <= 0.0 for v in f.verts)]
		faces = [f for f in faces if f not in dead]
		bmesh.ops.delete(k.bm, geom=dead, context="FACES")
	bmesh.ops.recalc_face_normals(k.bm, faces=faces)
	facet(k, faces, rng, base, seam, tone)


def seam_band(k: Kit, w: float, dmax: float, rng) -> None:
	"""The coal seam's own shelf across a module: a band of coal at SEAM's height between two thin pale
	partings, standing proud of the rock, the same at both ends (so it joins the next module's)."""
	n = max(2, int(round(w / 0.45)))
	rows = []
	for i in range(n + 1):
		x = -w / 2 + w * i / n
		inner = 0 < i < n
		d = dmax * (0.97 - (rng.random() * 0.08 if inner else 0.0))
		wob = (rng.random() - 0.5) * 0.06 if inner else 0.0
		ys = (SEAM[0] - 0.07, SEAM[0], SEAM[0] + 0.045, SEAM[1] - 0.045, SEAM[1], SEAM[1] + 0.07)
		ds = (0.0, d, d * 0.97, d * 0.95, d * 0.98, 0.0)
		rows.append([k.bm.verts.new(B((x, y + wob, dd))) for y, dd in zip(ys, ds)])
	paint = ("rock_dark", "rock_pale", "coal", "rock_pale", "rock")
	for j in range(5):
		faces = []
		for i in range(n):
			a, b, c, d = rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]
			faces.append(k.bm.faces.new([a, b, c] if (i + j) % 2 else [a, b, d]))
			faces.append(k.bm.faces.new([a, c, d] if (i + j) % 2 else [b, c, d]))
		bmesh.ops.recalc_face_normals(k.bm, faces=faces)
		if sum(f.normal.y for f in faces) > 0 or (j in (0, 4) and sum(f.normal.z for f in faces) * (1 if j == 4 else -1) < 0):
			bmesh.ops.reverse_faces(k.bm, faces=faces)
		for f in faces:
			f.smooth = False
			f.normal_update()
			lit = max(0.0, f.normal.z * 0.5 + 0.5)
			fu = rng.random()
			for n_, loop in enumerate(f.loops):
				fv = 0.3 + 0.55 * rng.random() if paint[j] == "coal" else 0.45 + 0.4 * lit + (rng.random() - 0.5) * 0.15
				loop[k.uv].uv = kit.swatch_uv(paint[j], fu + n_ * 0.05, fv)


def rock_sheet(k: Kit, w: float, h: float, dmax: float, seed: int, seam=None, foot: bool = True, cells: int = 7,
		y0: float = 0.0, top_edge: float = None, base: str = "rock") -> None:
	"""A wall module: w along x about the origin, from y0 up h, its rock standing out to +z by at most dmax
	(the lining's collider is a plane just in front). Big faceted masses in staggered courses, each its own
	depth and its own rock, with the dark of the wall showing in the gaps between them; a ledge or two; the
	coal seam through all of it. The masses run OVER past the module's ends and top, into its neighbours'."""
	rng = np.random.default_rng(seed)
	lo = (-w / 2 - OVER, y0, -0.2)
	hi = (w / 2 + OVER, y0 + h + (OVER if foot else 0.0), dmax)
	cull = (2, 1, 0.012)
	# the dark at the back of every recess
	back = [k.bm.verts.new(B(q)) for q in ((-w / 2 - OVER, y0, 0.012), (w / 2 + OVER, y0, 0.012), (w / 2 + OVER, hi[1], 0.012), (-w / 2 - OVER, hi[1], 0.012))]
	bf = k.bm.faces.new(back)
	bf.normal_update()
	if bf.normal.y > 0:
		bmesh.ops.reverse_faces(k.bm, faces=[bf])
	for loop in bf.loops:
		loop[k.uv].uv = kit.swatch_uv("soot", 0.5, 0.5)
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
			r = (w / cols * (0.8 + 0.35 * rng.random()), ch * (0.72 + 0.3 * rng.random()), dmax * (0.6 + 0.9 * big))
			boulder(k, (cx, cy, 0.0), r, rng, lo, hi, BASES[int(rng.random() * len(BASES))], seam, (rng.random() - 0.5) * 0.16, cull)
	# ledges: slabs standing right out, a pale top and a black undercut
	for _ in range(1 if h > 1.2 else 0):
		cx = (rng.random() - 0.5) * (w - 0.8)
		cy = y0 + (1.55 + rng.random() * (h - 2.0) if h > 2.2 else h * (0.3 + 0.4 * rng.random()))
		boulder(k, (cx, cy, 0.0), (0.45 + 0.25 * rng.random(), 0.13 + 0.06 * rng.random(), dmax * 1.25), rng, lo, hi, "rock", None, 0.06, cull, 1)
	if foot:
		for _ in range(3):  # fallen pieces at the foot, under the rubble skirt
			cx = (rng.random() - 0.5) * (w - 0.3)
			rr = 0.12 + 0.1 * rng.random()
			boulder(k, (cx, y0 + rr * 0.5, dmax * 0.55), (rr * 1.3, rr, min(rr, dmax * 0.42)), rng, lo, hi, "rock_dark" if rng.random() < 0.4 else "rock", None, 0.0, None, 1)
	if seam is not None:
		seam_band(k, w, dmax, rng)


def rock_roof(k: Kit, seed: int, sag: float = ROOF_SAG) -> None:
	"""A roof module: ROOF_X along x by ROOF_Z along z about the origin, rock masses hanging down from y = 0
	by at most `sag`, the dark of the roof between them; they run OVER past its edges, into its neighbours'."""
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
	for j in range(2):
		cols = 2 + (j + seed) % 2
		for i in range(cols):
			cx = -ROOF_X / 2 + ROOF_X * (i + 0.5) / cols + (rng.random() - 0.5) * 0.2
			cz = -ROOF_Z / 2 + ROOF_Z * (j + 0.5) / 2 + (rng.random() - 0.5) * 0.15
			r = (ROOF_X / cols * (0.8 + 0.35 * rng.random()), sag * (0.5 + 0.9 * rng.random()), ROOF_Z / 2 * (0.8 + 0.35 * rng.random()))
			boulder(k, (cx, 0.0, cz), r, rng, lo, hi, BASES[int(rng.random() * len(BASES))], None, -0.1 + (rng.random() - 0.5) * 0.12, (1, -1, -0.012))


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
		name = sw if (sw != "rock" or rng.random() > 0.3) else "rock_pale"
		for i, loop in enumerate(f.loops):
			loop[k.uv].uv = kit.swatch_uv(name, fu + i * 0.06, 0.15 + 0.75 * lit)


# --- The rock ----------------------------------------------------------------------------------------

def wall(kind: str, seed: int, w: float = MOD, h: float = WALL_H, dmax: float = DEEP, seam=SEAM, foot: bool = True, stones: int = 2,
		y0: float = 0.0, cells: int = 7) -> Piece:
	p = Piece(kind)
	rock_sheet(p.k(), w, h, dmax, seed, seam, foot, cells, y0)
	return p


def concrete_wall() -> Piece:
	"""The bank's foundation where it was poured across the workings: 2 m of board-marked concrete, 3.2 m
	high, standing 6 cm off the wall's face: lifts, a day joint, tie holes, a rusty bar end, a weep stain."""
	p = Piece("ms_concrete_wall")
	k = p.k()
	rng = np.random.default_rng(71)
	y = 0.0
	i = 0
	while y < 3.2 - 1e-3:
		hh = min(0.4, 3.2 - y)
		step = 0.012 * ((i * 7) % 3)
		k.rbox((0.0, y + hh / 2, 0.03 + step / 2), (MOD, hh - 0.012, 0.06 + step), 0.006, "concrete" if i % 4 else "concrete_dark", grad=(0.25 + 0.05 * (i % 3), 0.9))
		y += hh
		i += 1
	for x, yy in ((-0.6, 0.85), (0.55, 0.85), (-0.6, 2.05), (0.55, 2.05)):
		k.lathe([(0.03, 0.0), (0.022, 0.012)], "soot", 6, c=(x, yy, 0.075), xf=rot("x", 90.0), grad=(0.2, 0.5), cap_bottom=False)
	k.tube([(0.2, 1.5, 0.06), (0.21, 1.48, 0.2), (0.25, 1.4, 0.27)], 0.014, "rust", sides=5, grad=(0.3, 0.9))
	k.tube([(-0.85, 0.5, 0.06), (-0.85, 0.52, 0.17)], 0.014, "rust", sides=5, grad=(0.3, 0.9))
	# the slop at the foot, where it ran out under the shutter onto the old floor
	heap(k, (0.1, 0.0, 0.1), 0.95, 0.09, 0.2, "concrete_dark", rng, sides=8, rings=2, rough=0.3)
	return p


def skirt(kind: str, seed: int) -> Piece:
	"""Rubble at a wall's foot: 2 m along x, lying from the wall's face out to z 0.5, a hand high."""
	p = Piece(kind)
	k = p.k()
	rng = np.random.default_rng(seed)
	heap(k, (-0.45, 0.0, 0.26), 0.5, 0.2, 0.22, "rock", rng, sides=7, rings=2)
	heap(k, (0.5, 0.0, 0.24), 0.44, 0.16, 0.2, "rock_dark", rng, sides=7, rings=2)
	for _ in range(9):
		x = (rng.random() - 0.5) * 1.8
		r = 0.05 + 0.09 * rng.random()
		lump(k, (x, r * 0.5, 0.12 + rng.random() * 0.32), r, rng, "coal" if rng.random() < 0.3 else "rock", squash=(1.0, 0.7, 1.0))
	return p


# --- The timber --------------------------------------------------------------------------------------

def frame_a() -> Piece:
	"""A gallery set, the A-frame: two plumb posts 2.6 m apart in the clear, two rafters up to a ridge
	block, a collar tie the lantern hangs from. About the middle of its sill, across x."""
	p = Piece("ms_frame_a")
	k = p.k()
	for sx in (-1, 1):
		x = sx * POST_X
		log(k, (x, -0.14, 0.0), (x - sx * 0.03, 2.12, 0.0), POST_T)
		k.rbox((x + sx * 0.02, 0.05, 0.0), (0.4, 0.1, 0.38), 0.02, "timber_dark", grad=(0.1, 0.7))  # the foot block
		log(k, (x - sx * 0.02, 2.02, 0.0), (0.0 + sx * 0.02, 2.8, 0.0), 0.22, hint=(0.0, 0.0, 1.0))
		# the wedge driven between the post's head and the rock, and the dog across the joint
		k.rbox((x + sx * 0.17, 2.02, 0.0), (0.16, 0.1, 0.2), 0.012, "timber_end", xf=rot("z", sx * 12.0), grad=(0.3, 0.9))
		dog(k, (x - sx * 0.08, 1.9, 0.135), (x - sx * 0.3, 2.3, 0.115))
		strap(k, (x, 1.15, 0.0), (POST_T + 0.03, 0.06, POST_T + 0.03))
	k.rbox((0.0, 2.84, 0.0), (0.34, 0.2, 0.3), 0.03, "timber_dark", grad=(0.3, 0.9))  # the ridge block
	log(k, (-0.82, 2.4, -0.02), (0.82, 2.4, -0.02), 0.15, "timber_dark")
	for sx in (-1, 1):
		strap(k, (sx * 0.72, 2.4, -0.02), (0.05, 0.19, 0.19))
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
	"ms_wall_b": lambda: wall("ms_wall_b", 23, stones=3),
	"ms_wall_c": lambda: wall("ms_wall_c", 37),
	"ms_wall_d": lambda: wall("ms_wall_d", 49, cells=5),
	"ms_wall_half": lambda: wall("ms_wall_half", 53, w=1.0, stones=1, cells=4),
	"ms_wall_thin_a": lambda: wall("ms_wall_thin_a", 61, dmax=THIN, stones=0),
	"ms_wall_thin_b": lambda: wall("ms_wall_thin_b", 67, dmax=THIN, stones=0),
	"ms_wall_thin_half": lambda: wall("ms_wall_thin_half", 73, w=1.0, dmax=THIN, stones=0, cells=4),
	"ms_wall_low_a": lambda: wall("ms_wall_low_a", 79, h=LOW_H, stones=1, cells=5),
	"ms_wall_low_b": lambda: wall("ms_wall_low_b", 83, h=LOW_H, stones=1, cells=5),
	"ms_wall_top_a": lambda: wall("ms_wall_top_a", 89, h=TOP_H, foot=False, seam=None, stones=1, cells=4),
	"ms_wall_top_b": lambda: wall("ms_wall_top_b", 97, h=TOP_H, foot=False, seam=None, stones=0, cells=4),
	"ms_wall_top_thin": lambda: wall("ms_wall_top_thin", 101, h=TOP_H, dmax=THIN, foot=False, seam=None, stones=0, cells=4),
	"ms_roof_a": lambda: _roof("ms_roof_a", 3),
	"ms_roof_b": lambda: _roof("ms_roof_b", 8),
	"ms_roof_c": lambda: _roof("ms_roof_c", 14),
	"ms_concrete_wall": concrete_wall,
	"ms_skirt_a": lambda: skirt("ms_skirt_a", 5),
	"ms_skirt_b": lambda: skirt("ms_skirt_b", 6),
	"ms_frame_a": frame_a,
	"ms_frame_b": frame_b,
	"ms_frame_low": lambda: frame_low("ms_frame_low", False),
	"ms_frame_low_broken": lambda: frame_low("ms_frame_low_broken", True),
	"ms_post": post,
	"ms_stub_cap": stub_cap,
	"ms_lagging": lagging,
	"ms_crib_tall": lambda: crib("ms_crib_tall", 2.3),
	"ms_crib_low": lambda: crib("ms_crib_low", 1.14),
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


def _roof(kind: str, seed: int) -> Piece:
	p = Piece(kind)
	rock_roof(p.k(), seed)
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
			glint = hs_paint.vnoise(size, size, 260, 260, s._seed()) > 0.94
			s.shade(np.where(m & glint, 0.6, 0.0))
		elif style == "rock":
			# brush strokes and a little grit only: the facets carry the form, not a painted pattern
			stroke = hs_paint.fbm(size, size, 60, 9, s._seed(), 2)
			s.shade(np.where(m, (stroke - 0.5) * 0.12, 0.0))
			grit = hs_paint.vnoise(size, size, 220, 220, s._seed())
			s.shade(np.where(m, np.where(grit > 0.9, 0.08, np.where(grit < 0.08, -0.1, 0.0)), 0.0))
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
