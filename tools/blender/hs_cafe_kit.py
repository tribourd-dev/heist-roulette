"""Shared by High Street's café-back builders (build_hs_cafe_back.py: the kitchen,
the walk-in freezer and the bin yard): the café back's own swatch sheet and the
small parts its props are made of (pots, pans, crates, cartons, wire shelving,
icicles). Not run by itself.

The sheet (hs_cafe_back_paint.png, 1024 x 1024) is laid out as the props' sheet is
(hs_props_kit: 8 x 4 cells, a painted swatch a cell, mapped by height), with its
own colours: brushed steel, cast iron, cold-room enamel, the café's red and cream,
copper, frost, bin plastic. Its top row is pictures instead of swatches (REGIONS):
the pea carton's sides and top (a fictional brand: a smiling pea, no lettering),
the hatch's chequer plate with its worn chevrons, and four small labels.

Importing this module points hs_props_kit's swatch table at SWATCH: a process
builds either the props' sheet or this one, never both.
"""
import math
import random

import bmesh
import numpy as np

import hs_props_kit as kit
from hs_paint import fbm, smooth, srgb
from hs_props_kit import B, Kit, rot

SHEET = "hs_cafe_back_paint"

# name: (index, base, alt, roughness, metallic, style). Rows 0 to 2; row 3 is the pictures.
SWATCH = {
	"steel": (0, "#B2B8BB", "#CFD4D6", 0.34, 0.4, "brass"),
	"steel_dark": (1, "#70787E", "#868E94", 0.42, 0.35, "brass"),
	"iron": (2, "#26282B", "#34373B", 0.6, 0.3, "plain"),
	"enamel_white": (3, "#DCE6EA", "#F2F8FA", 0.3, 0.0, "enamel"),
	"enamel_cream": (4, "#EFE2BE", "#F7EDD2", 0.3, 0.0, "enamel"),
	"enamel_red": (5, "#C8372D", "#DC4A3C", 0.3, 0.0, "enamel"),
	"copper": (6, "#C7733B", "#DE8E52", 0.3, 0.6, "brass"),
	"rubber": (7, "#1E1C1C", "#2A2726", 0.7, 0.0, "plain"),
	"wood_board": (8, "#C99A5B", "#DDB273", 0.55, 0.0, "wood"),
	"crate_wood": (9, "#8A6238", "#A07644", 0.7, 0.0, "wood"),
	"cardboard": (10, "#B88A52", "#C99A60", 0.85, 0.0, "plain"),
	"frost": (11, "#D6EAF8", "#F6FCFF", 0.6, 0.0, "plain"),
	"ice_blue": (12, "#7FBCE4", "#A9D8F4", 0.3, 0.0, "enamel"),
	"bin_green": (13, "#2C7A4B", "#39925B", 0.5, 0.0, "enamel"),
	"bin_grey": (14, "#4A5058", "#5B626B", 0.5, 0.0, "enamel"),
	"sack": (15, "#D8C7A0", "#E6D8B6", 0.9, 0.0, "velvet"),
	"glass_pale": (16, "#BFE3DC", "#D8F2EC", 0.12, 0.0, "enamel"),
	"leaf": (17, "#4FA83F", "#72C456", 0.6, 0.0, "plain"),
	"brass": (18, "#D9A441", "#E8BA58", 0.35, 0.55, "brass"),
	"rust": (19, "#A4512A", "#BF6A35", 0.8, 0.1, "plain"),
	"orange": (20, "#E88A2B", "#F4A444", 0.5, 0.0, "enamel"),
	"concrete": (21, "#5A5E63", "#6C7075", 0.85, 0.0, "plain"),
	"blue_plastic": (22, "#2E6FB8", "#4186CE", 0.45, 0.0, "enamel"),
	"yellow": (23, "#F0C330", "#F8D65A", 0.45, 0.0, "enamel"),
}
kit.SWATCH = SWATCH

# The pictures (u0, v0, u1, v1), in the sheet's top row.
REGIONS = {
	"pea_side": (0.0, 0.75, 0.25, 1.0),
	"pea_end": (0.25, 0.75, 0.375, 1.0),
	"pea_top": (0.375, 0.75, 0.5, 1.0),
	"hatch": (0.5, 0.75, 0.75, 1.0),
	"snow": (0.75, 0.75, 0.875, 0.875),
	"tomato": (0.875, 0.75, 1.0, 0.875),
	"wheat": (0.75, 0.875, 0.875, 1.0),
	"jar": (0.875, 0.875, 1.0, 1.0),
}
INSET = 0.004  # of the sheet, kept clear inside a picture's edge


def region_uv(name: str) -> tuple:
	u0, v0, u1, v1 = REGIONS[name]
	return (u0 + INSET, v0 + INSET, u1 - INSET, v1 - INSET)


# --- The sheet's pictures ----------------------------------------------------------------------------

class Pic:
	"""One picture's pixels: x and y in metres over a w x h face, painted onto the sheet."""

	def __init__(self, s, name: str, w: float, h: float) -> None:
		self.s = s
		u0, v0, u1, v1 = REGIONS[name]
		self.m = (s.X >= u0) & (s.X < u1) & (s.Y >= v0) & (s.Y < v1)
		self.x = (s.X - u0) / (u1 - u0) * w
		self.y = (s.Y - v0) / (v1 - v0) * h
		self.w = w
		self.h = h

	def lay(self, mask, colour, alpha: float = 1.0) -> None:
		a = (np.clip(np.asarray(mask, np.float32), 0, 1) * alpha * self.m)[..., None]
		self.s.img = self.s.img * (1 - a) + srgb(colour)[None, None, :] * a

	def disc(self, cx: float, cy: float, r: float, soft: float = 0.003) -> np.ndarray:
		return 1 - smooth(r - soft, r + soft, np.hypot(self.x - cx, self.y - cy))

	def ellipse(self, cx: float, cy: float, rx: float, ry: float) -> np.ndarray:
		return 1 - smooth(0.94, 1.06, np.hypot((self.x - cx) / rx, (self.y - cy) / ry))

	def rect(self, x0: float, y0: float, x1: float, y1: float, soft: float = 0.003) -> np.ndarray:
		d = np.minimum(np.minimum(self.x - x0, x1 - self.x), np.minimum(self.y - y0, y1 - self.y))
		return smooth(-soft, soft, d)

	def noise(self, cells: int, seed: int) -> np.ndarray:
		return fbm(self.s.h, self.s.w, cells * 4, cells * 4, seed, 3)


def pea(p: Pic, cx: float, cy: float, r: float, face: bool) -> None:
	"""A cartoon pea: a dark rim, a bright body, a highlight; the middle one smiles."""
	p.lay(p.disc(cx, cy, r + 0.006), "#1F6B2C")
	p.lay(p.disc(cx, cy, r), "#63C243")
	p.lay(p.disc(cx - r * 0.1, cy + r * 0.12, r * 0.8), "#7AD455", 0.7)
	p.lay(p.disc(cx - r * 0.38, cy + r * 0.42, r * 0.2), "#E9FFD8", 0.85)
	if face:
		for sx in (-1, 1):
			p.lay(p.disc(cx + sx * r * 0.34, cy + r * 0.2, r * 0.2), "#FFFFFF")
			p.lay(p.disc(cx + sx * r * 0.3, cy + r * 0.16, r * 0.1), "#17301A")
		d = np.hypot(p.x - cx, p.y - (cy + r * 0.05))
		p.lay((np.abs(d - r * 0.5) < r * 0.07) & (p.y < cy - r * 0.18), "#17301A")


def snowflake(p: Pic, cx: float, cy: float, r: float, colour="#5FAEDD") -> None:
	for a in (0.0, 60.0, 120.0):
		ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
		along = (p.x - cx) * ca + (p.y - cy) * sa
		across = -(p.x - cx) * sa + (p.y - cy) * ca
		p.lay((np.abs(along) < r) & (np.abs(across) < r * 0.11), colour)
	p.lay(p.disc(cx, cy, r * 0.24), colour)


def carton_print(p: Pic, seed: int) -> None:
	"""The pea carton's printed panel on kraft board: a cream field over a wavy green band."""
	p.lay(p.m, "#B88A52")
	p.lay(p.noise(6, seed) > 0.55, "#C59A62", 0.5)
	b = 0.022
	inside = p.rect(b, b, p.w - b, p.h - b)
	p.lay(inside, "#EEF4E6")
	wave = 0.33 * p.h + 0.012 * np.sin(p.x / p.w * math.pi * 4)
	p.lay(inside * (p.y < wave), "#2F8F46")
	p.lay(inside * (np.abs(p.y - wave - 0.008) < 0.004), "#F0C330")


def frost_over(p: Pic, seed: int, from_y: float) -> None:
	n = p.noise(5, seed)
	p.lay(smooth(from_y, p.h, p.y + (n - 0.5) * 0.12 * p.h) * (0.55 + 0.45 * n), "#F2FAFF", 0.85)


def paint_pictures(s, orm: np.ndarray) -> None:
	"""Paints the top row's pictures onto sheet `s` and their roughness / metallic onto `orm`."""
	orm[s.Y >= 0.75] = (1.0, 0.82, 0.0)
	# the carton's long side: a pod of three peas, the brand's red lozenge (no lettering), snowflakes
	p = Pic(s, "pea_side", 0.6, 0.4)
	carton_print(p, 41)
	p.lay(p.ellipse(0.31, 0.172, 0.2, 0.052), "#1F6B2C")
	p.lay(p.ellipse(0.31, 0.18, 0.185, 0.04), "#3FA046")
	for cx, cy, face in ((0.195, 0.212, False), (0.425, 0.212, False), (0.31, 0.225, True)):
		pea(p, cx, cy, 0.056, face)
	p.lay(p.rect(0.045, 0.3, 0.235, 0.36, 0.006), "#C8372D")
	p.lay(p.rect(0.065, 0.322, 0.2, 0.338, 0.002), "#F7EDD2")
	snowflake(p, 0.5, 0.325, 0.032)
	snowflake(p, 0.555, 0.285, 0.016)
	frost_over(p, 43, 0.3)
	# its end: one big pea
	p = Pic(s, "pea_end", 0.5, 0.4)
	carton_print(p, 47)
	pea(p, 0.25, 0.225, 0.085, True)
	snowflake(p, 0.41, 0.33, 0.026)
	p.lay(p.rect(0.045, 0.31, 0.2, 0.355, 0.005), "#C8372D")
	frost_over(p, 49, 0.3)
	# its top: kraft flaps, a taped seam, rime
	p = Pic(s, "pea_top", 0.6, 0.5)
	p.lay(p.m, "#B88A52")
	p.lay(p.noise(6, 53) > 0.55, "#C59A62", 0.5)
	p.lay(np.abs(p.y - 0.25) < 0.004, "#6E4F2A")
	p.lay(np.abs(p.y - 0.25) < 0.045, "#E9DDB8", 0.72)
	n = p.noise(7, 59)
	p.lay(smooth(0.5, 0.62, n), "#F2FAFF", 0.9)
	p.lay(smooth(0.1, 0.0, np.minimum(np.minimum(p.x, p.w - p.x), np.minimum(p.y, p.h - p.y)) + (n - 0.5) * 0.08), "#F2FAFF", 0.9)
	# the hatch: chequer plate, worn hazard chevrons round its edge, the ring pull's pocket
	p = Pic(s, "hatch", 1.4, 1.4)
	orm[p.m] = (1.0, 0.45, 0.55)
	p.lay(p.m, "#88929A")
	n = p.noise(4, 61)
	p.lay(n > 0.5, "#939DA5", 0.6)
	cell = 0.07
	ix = np.floor(p.x / cell)
	iy = np.floor(p.y / cell)
	dx = np.abs(np.mod(p.x, cell) - cell / 2)
	dy = np.abs(np.mod(p.y, cell) - cell / 2)
	odd = np.mod(ix + iy, 2) > 0.5
	lozenge = np.where(odd, dx / 0.027 + dy / 0.008, dx / 0.008 + dy / 0.027)
	p.lay(lozenge < 1.0, "#B9C3CA")
	p.lay((lozenge >= 1.0) & (lozenge < 1.5) & (np.mod(p.y, cell) < cell / 2), "#5F6970", 0.7)
	edge = np.minimum(np.minimum(p.x, p.w - p.x), np.minimum(p.y, p.h - p.y))
	band = (edge > 0.03) & (edge < 0.15)
	worn = smooth(0.36, 0.6, p.noise(9, 67)) * (0.55 + 0.45 * smooth(0.3, 0.7, p.noise(3, 71)))
	stripe = np.mod((p.x + p.y) / 0.17, 1.0) < 0.5
	p.lay(band & stripe, "#E8B92E")
	p.lay(band & ~stripe, "#26282B")
	p.lay(band * (1 - worn) * (lozenge < 1.0), "#B9C3CA", 0.9)
	p.lay(band * (1 - worn) * (lozenge >= 1.0), "#88929A", 0.8)
	p.lay(p.rect(0.56, 0.2, 0.84, 0.32, 0.006), "#30353A")
	p.lay(p.rect(0.56, 0.3, 0.84, 0.32, 0.004), "#1B1E21", 0.8)
	scuff = np.abs(np.hypot(p.x - 0.2, p.y + 0.5) - 1.25 - 0.02 * n) < 0.006
	p.lay(scuff & (edge > 0.16), "#C9D2D8", 0.7)
	p.lay(smooth(0.045, 0.0, edge + (n - 0.5) * 0.03), "#6B4A33", 0.55)
	# labels: a snowflake (frozen stock), a tomato (tins), an ear of wheat (flour), a banded jar label
	p = Pic(s, "snow", 0.2, 0.2)
	p.lay(p.m, "#3D8FC6")
	p.lay(p.rect(0.014, 0.014, 0.186, 0.186), "#EAF4FA")
	snowflake(p, 0.1, 0.1, 0.062, "#3D8FC6")
	p = Pic(s, "tomato", 0.2, 0.2)
	p.lay(p.m, "#F7EDD2")
	p.lay(p.y < 0.035, "#2F8F46")
	p.lay(p.y > 0.165, "#2F8F46")
	p.lay(p.ellipse(0.1, 0.095, 0.058, 0.05), "#D6362B")
	p.lay(p.disc(0.082, 0.112, 0.012), "#F08A7C", 0.8)
	for a in range(5):
		ang = math.radians(90 + a * 72)
		p.lay(p.ellipse(0.1 + 0.02 * math.cos(ang), 0.14 + 0.012 * math.sin(ang), 0.016, 0.008), "#2F8F46")
	p = Pic(s, "wheat", 0.2, 0.2)
	p.lay(p.m, "#E3D5AE")
	p.lay(np.abs(p.x - 0.1) < 0.004, "#B9862C")
	for i in range(5):
		for sx in (-1, 1):
			p.lay(p.ellipse(0.1 + sx * 0.022, 0.07 + i * 0.022, 0.018, 0.011), "#D9A441")
	p.lay(p.ellipse(0.1, 0.175, 0.012, 0.016), "#D9A441")
	p.lay((p.y < 0.03) | (p.y > 0.19), "#C8372D")
	p = Pic(s, "jar", 0.2, 0.2)
	p.lay(p.m, "#F7EDD2")
	p.lay(np.abs(p.y - 0.1) < 0.04, "#C8372D")
	p.lay(p.rect(0.04, 0.09, 0.16, 0.11, 0.002), "#F7EDD2")


def paint_sheet(size: int = 1024, seed: int = 733) -> tuple:
	"""(albedo Sheet, orm rgb array): the swatches (hs_props_kit's painter over SWATCH), then the pictures."""
	sheet, orm = kit.paint_atlas(size, seed)
	paint_pictures(sheet, orm)
	return sheet, orm


# --- Pieces ------------------------------------------------------------------------------------------

class Piece:
	"""One kind: a Kit per key (cafe: the sheet; lamp: a lit lamp; clear: see-through PVC)."""

	def __init__(self, name: str) -> None:
		self.name = name
		self.paint = Kit(name)
		self.lamp = Kit(name + "_lamp")
		self.clear = Kit(name + "_clear")

	def kits(self) -> dict:
		return {key: k for key, k in (("cafe", self.paint), ("lamp", self.lamp), ("clear", self.clear)) if len(k.bm.faces) > 0}

	def spin(self, degrees: float) -> None:
		"""Turns the whole piece about the vertical through its origin (as a yaw in the game)."""
		if degrees == 0.0:
			return
		m = rot("y", degrees)
		for k in self.kits().values():
			for v in k.bm.verts:
				v.co = m @ v.co

	def bounds(self) -> tuple:
		los, his = [], []
		for k in self.kits().values():
			lo, hi = k.bounds()
			los.append(lo)
			his.append(hi)
		return tuple(min(p[i] for p in los) for i in range(3)), tuple(max(p[i] for p in his) for i in range(3))

	def triangles(self) -> int:
		return sum(k.triangles() for k in self.kits().values())


def picture(k: Kit, region: str, a, b, c, d) -> None:
	"""A picture on the flat quad a-b-c-d (counter-clockwise from its front; a is its bottom left)."""
	u0, v0, u1, v1 = region_uv(region)
	k.quad(a, b, c, d, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])


def label(k: Kit, region: str, cx: float, cy: float, w: float, h: float, z: float) -> None:
	"""A picture facing +z, w x h about (cx, cy)."""
	picture(k, region, (cx - w / 2, cy - h / 2, z), (cx + w / 2, cy - h / 2, z), (cx + w / 2, cy + h / 2, z), (cx - w / 2, cy + h / 2, z))


def disc(k: Kit, at, r: float, depth: float, sw: str, sides: int = 8, grad=(0.3, 0.95), face: str = "+z") -> None:
	"""A short cylinder standing off a face."""
	xf = {"+z": rot("x", 90), "-z": rot("x", -90), "+x": rot("z", -90), "-x": rot("z", 90), "-y": rot("x", 180)}[face]
	k.lathe([(r, 0.0), (r, depth * 0.8), (r * 0.82, depth)], sw, sides, c=at, xf=xf, grad=grad, cap_bottom=False)


def ball(k: Kit, at, r: float, sw: str, sides: int = 6, squash: float = 1.0, grad=(0.2, 1.0), scale=(1.0, 1.0)) -> None:
	"""A ball resting on `at`."""
	h = r * squash
	k.lathe([(0.0, 0.0), (r * 0.66, h * 0.24), (r, h), (r * 0.66, h * 1.76), (0.0, h * 2)], sw, sides, c=at, grad=grad, scale=scale)


def prism(k: Kit, outline, x0: float, x1: float, sw: str, grad=(0.15, 1.0), soft: bool = False, y_range=None) -> list:
	"""`outline` [(z, y)...] pushed along x from x0 to x1: a closed solid."""
	a = [k.bm.verts.new(B((x0, y, z))) for z, y in outline]
	b = [k.bm.verts.new(B((x1, y, z))) for z, y in outline]
	n = len(outline)
	faces = [k.bm.faces.new([a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]]) for i in range(n)]
	faces.append(k.bm.faces.new(a))
	faces.append(k.bm.faces.new(list(reversed(b))))
	bmesh.ops.recalc_face_normals(k.bm, faces=faces)
	k.paint(faces, sw, grad, soft, y_range)
	return faces


def facing(k: Kit, pts, want, sw: str, grad=(0.15, 1.0), y_range=None) -> None:
	"""A flat face through game points, turned to look along `want`."""
	f = k.bm.faces.new([k.bm.verts.new(B(q)) for q in pts])
	f.normal_update()
	if f.normal.dot(B(want)) < 0:
		f.normal_flip()
	k.paint([f], sw, grad, False, y_range)


def well(k: Kit, cx: float, top: float, cz: float, w: float, d: float, depth: float, sw: str = "steel_dark") -> None:
	"""A basin sunk in a top: four walls and a floor, seen from above."""
	x0, x1, z0, z1, y0 = cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2, top - depth
	rng = (y0, top)
	facing(k, [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], (0, 1, 0), sw, (0.3, 0.5))
	facing(k, [(x0, y0, z0), (x1, y0, z0), (x1, top, z0), (x0, top, z0)], (0, 0, 1), sw, (0.2, 0.8), rng)
	facing(k, [(x0, y0, z1), (x1, y0, z1), (x1, top, z1), (x0, top, z1)], (0, 0, -1), sw, (0.15, 0.6), rng)
	facing(k, [(x0, y0, z0), (x0, y0, z1), (x0, top, z1), (x0, top, z0)], (1, 0, 0), sw, (0.2, 0.75), rng)
	facing(k, [(x1, y0, z0), (x1, y0, z1), (x1, top, z1), (x1, top, z0)], (-1, 0, 0), sw, (0.2, 0.75), rng)


def rim(k: Kit, cx: float, y: float, cz: float, w: float, d: float, t: float, h: float, sw: str, grad=(0.5, 1.0)) -> None:
	"""Four strips round a w x d opening, t wide and h thick, their tops at y."""
	for sz in (-1, 1):
		k.rbox((cx, y - h / 2, cz + sz * (d / 2 + t / 2)), (w + 2 * t, h, t), 0.0, sw, grad=grad)
	for sx in (-1, 1):
		k.rbox((cx + sx * (w / 2 + t / 2), y - h / 2, cz), (t, h, d), 0.0, sw, grad=grad)


def legs(k: Kit, w: float, d: float, h: float, inset: float = 0.05, r: float = 0.022, sw: str = "steel", cz: float = 0.0) -> None:
	for sx in (-1, 1):
		for sz in (-1, 1):
			x, z = sx * (w / 2 - inset), cz + sz * (d / 2 - inset)
			k.tube([(x, 0.03, z), (x, h, z)], r, sw, 6, grad=(0.1, 0.9))
			k.lathe([(r * 1.5, 0.0), (r * 1.5, 0.03)], "rubber", 6, c=(x, 0.0, z), grad=(0.3, 0.7))


def pot(k: Kit, at, r: float, h: float, sw: str = "steel", lid: bool = True, sides: int = 10) -> None:
	"""A stockpot standing on `at`: two ear handles, a lid with a knob (or its dark inside)."""
	k.lathe([(r * 0.94, 0.0), (r, 0.012), (r, h), (r * 1.04, h + 0.006)], sw, sides, c=at, grad=(0.2, 1.0), cap_top=False)
	if lid:
		k.lathe([(r * 1.04, h + 0.006), (r * 0.6, h + 0.03), (0.0, h + 0.034)], sw, sides, c=at, grad=(0.55, 1.0), cap_bottom=False)
		k.lathe([(0.016, h + 0.03), (0.024, h + 0.055), (0.0, h + 0.06)], "iron", 6, c=at, grad=(0.4, 0.9), cap_bottom=False)
	else:
		k.lathe([(r * 0.96, h - 0.02), (0.0, h - 0.02)], "iron", sides, c=at, grad=(0.3, 0.5), cap_bottom=False)
	for sx in (-1, 1):
		k.rbox((at[0] + sx * (r + 0.02), at[1] + h * 0.78, at[2]), (0.04, 0.014, 0.07), 0.004, sw, grad=(0.4, 0.95))


def pan(k: Kit, at, r: float, sw: str = "copper", toward=(1.0, 0.0), sides: int = 10, length: float = 0.2) -> None:
	"""A frying pan lying on `at`, its handle toward (x, z)."""
	k.lathe([(r * 0.78, 0.0), (r, 0.045), (r * 0.94, 0.045), (r * 0.74, 0.01), (0.0, 0.01)], sw, sides, c=at, grad=(0.25, 1.0))
	n = math.hypot(toward[0], toward[1])
	tx, tz = toward[0] / n, toward[1] / n
	k.tube([(at[0] + tx * r * 0.95, at[1] + 0.04, at[2] + tz * r * 0.95), (at[0] + tx * (r + length), at[1] + 0.065, at[2] + tz * (r + length))], [0.012, 0.014],
		"iron", 5, grad=(0.35, 0.95))


def hung_pan(k: Kit, x: float, hook_y: float, z: float, r: float, sw: str, handle: float = 0.2) -> None:
	"""A pan hanging from a hook at hook_y, its inside to -z."""
	k.tube([(x, hook_y, z), (x, hook_y - handle, z)], 0.011, "iron", 5, grad=(0.3, 0.95))
	k.lathe([(r * 0.8, 0.0), (r, 0.045), (r * 0.94, 0.045), (r * 0.76, 0.01), (0.0, 0.01)], sw, 10, c=(x, hook_y - handle - r, z + 0.022), xf=rot("x", -90),
		grad=(0.25, 1.0))


def plate(k: Kit, at, r: float = 0.12, food: str = "") -> None:
	k.lathe([(r * 0.55, 0.0), (r, 0.018), (r * 0.96, 0.022), (r * 0.5, 0.008), (0.0, 0.008)], "enamel_cream", 10, c=at, grad=(0.5, 1.0))
	if food:
		ball(k, (at[0] - r * 0.15, at[1] + 0.006, at[2]), r * 0.38, food, 6, 0.6)
		ball(k, (at[0] + r * 0.36, at[1] + 0.006, at[2] + r * 0.2), r * 0.2, "leaf", 5, 0.7)
		ball(k, (at[0] + r * 0.3, at[1] + 0.006, at[2] - r * 0.3), r * 0.18, "enamel_red", 5, 0.8)


def shelving(k: Kit, w: float, d: float, h: float, tiers, post: float = 0.018, cz: float = 0.0) -> None:
	"""Wire shelving: four posts and a railed shelf at each height in `tiers`."""
	for sx in (-1, 1):
		for sz in (-1, 1):
			x, z = sx * (w / 2 - post), cz + sz * (d / 2 - post)
			k.tube([(x, 0.0, z), (x, h, z)], post, "steel", 5, grad=(0.1, 0.95))
			k.lathe([(post * 1.5, 0.0), (post * 1.5, 0.02)], "rubber", 5, c=(x, 0.0, z), grad=(0.3, 0.7))
	for y in tiers:
		k.rbox((0.0, y - 0.008, cz), (w - post * 2, 0.012, d - post * 2), 0.0, "steel_dark", grad=(0.35, 0.85))
		for sz in (-1, 1):
			k.tube([(-w / 2 + post, y, cz + sz * (d / 2 - post)), (w / 2 - post, y, cz + sz * (d / 2 - post))], 0.009, "steel", 4, grad=(0.5, 1.0))


def box_carton(k: Kit, c, s, turn: float = 0.0, frost: bool = False, mark: str = "") -> None:
	"""A cardboard box, centre c: a taped seam, rime on its lid, a label on its front."""
	xf = rot("y", turn)
	k.rbox(c, s, 0.0 if frost else 0.008, "cardboard", 1, False, xf=xf, grad=(0.2, 1.0))
	if frost:
		k.rbox((c[0], c[1] + s[1] / 2 + 0.006, c[2]), (s[0] * 0.94, 0.012, s[2] * 0.9), 0.0, "frost", xf=xf, grad=(0.6, 1.0))
	else:
		k.rbox((c[0], c[1] + s[1] / 2 + 0.001, c[2]), (s[0] * 0.98, 0.002, s[2] * 0.18), 0.0, "sack", xf=xf, grad=(0.6, 0.95))
	if mark and turn == 0.0:
		size = min(s[0], s[1]) * 0.56
		label(k, mark, c[0], c[1], size, size, c[2] + s[2] / 2 + 0.002)


def crate(k: Kit, c, s, sw: str = "crate_wood", turn: float = 0.0, slats: int = 2) -> None:
	"""An open slatted crate, centre c: corner posts, a floor, slats round it."""
	xf = rot("y", turn)
	x, y, z = c
	w, h, d = s

	def at(dx: float, dy: float, dz: float) -> tuple:
		v = xf @ B((dx, 0.0, dz))
		return (x + v.x, y + dy, z - v.y)

	k.rbox(at(0, -h / 2 + 0.01, 0), (w * 0.96, 0.02, d * 0.96), 0.0, sw, xf=xf, grad=(0.3, 0.7))
	for sx in (-1, 1):
		for sz in (-1, 1):
			k.rbox(at(sx * (w / 2 - 0.015), 0, sz * (d / 2 - 0.015)), (0.03, h, 0.03), 0.0, sw, xf=xf, grad=(0.15, 0.9))
	sh = h / (slats * 2 + 1) * 1.5
	for i in range(slats):
		yy = -h / 2 + sh / 2 + 0.02 + i * (h - sh - 0.03) / max(1, slats - 1)
		for sz in (-1, 1):
			k.rbox(at(0, yy, sz * (d / 2 - 0.006)), (w, sh, 0.012), 0.0, sw, xf=xf, grad=(0.3, 1.0))
		for sx in (-1, 1):
			k.rbox(at(sx * (w / 2 - 0.006), yy, 0), (0.012, sh, d - 0.03), 0.0, sw, xf=xf, grad=(0.25, 0.9))


def tin(k: Kit, at, r: float, h: float, sw: str, sides: int = 8) -> None:
	k.lathe([(r * 0.96, 0.0), (r, 0.008), (r, h * 0.94)], sw, sides, c=at, grad=(0.2, 1.0), cap_top=False)
	k.lathe([(r * 1.03, h * 0.94), (r * 1.03, h), (0.0, h)], "steel", sides, c=at, grad=(0.5, 0.95), cap_bottom=False)


def bottle(k: Kit, at, r: float, h: float, sw: str, cap: str = "enamel_red") -> None:
	k.lathe([(r * 0.9, 0.0), (r, 0.01), (r, h * 0.62), (r * 0.36, h * 0.8), (r * 0.36, h * 0.93)], sw, 7, c=at, grad=(0.2, 1.0), cap_top=False)
	k.lathe([(r * 0.44, h * 0.93), (r * 0.44, h), (0.0, h)], cap, 6, c=at, grad=(0.5, 0.95), cap_bottom=False)


def sack(k: Kit, at, w: float, h: float, d: float, turn: float = 0.0) -> None:
	"""A full flour sack lying on `at`: a soft pillow, a stitched ear at each end."""
	xf = rot("y", turn)
	k.rbox((at[0], at[1] + h / 2, at[2]), (w, h, d), min(h, d) * 0.36, "sack", 2, True, xf=xf, grad=(0.2, 1.0))
	for sx in (-1, 1):
		v = xf @ B((sx * (w / 2 + 0.008), 0.0, 0.0))
		k.rbox((at[0] + v.x, at[1] + h * 0.62, at[2] - v.y), (0.03, h * 0.3, d * 0.7), 0.006, "sack", 1, False, xf=xf, grad=(0.5, 0.95))


def icicles(k: Kit, x0: float, x1: float, y: float, z: float, count: int, seed: int, longest: float = 0.3) -> None:
	"""A row of icicles hanging from height y."""
	rng = random.Random(seed)
	for i in range(count):
		x = x0 + (x1 - x0) * (i + 0.5 + rng.uniform(-0.3, 0.3)) / count
		ln = longest * rng.uniform(0.35, 1.0)
		r = 0.012 + ln * 0.07
		k.lathe([(0.0, -ln), (r * 0.6, -ln * 0.5), (r, 0.0)], "frost", 5, c=(x, y, z), grad=(0.3, 0.8), cap_top=False)


def rime(k: Kit, pts, y: float, sw: str = "frost", lift: float = 0.014, seed: int = 1) -> None:
	"""A flat patch of rime on a floor through plan points [(x, z)...]: a ragged fan, a little thicker in the middle."""
	rng = random.Random(seed)
	cx = sum(p[0] for p in pts) / len(pts)
	cz = sum(p[1] for p in pts) / len(pts)
	mid = k.bm.verts.new(B((cx, y + lift, cz)))
	ring = [k.bm.verts.new(B((px + rng.uniform(-0.03, 0.03), y + 0.002, pz + rng.uniform(-0.03, 0.03)))) for px, pz in pts]
	faces = []
	for i in range(len(ring)):
		f = k.bm.faces.new([mid, ring[i], ring[(i + 1) % len(ring)]])
		f.normal_update()
		if f.normal.z < 0:
			f.normal_flip()
		faces.append(f)
	k.paint(faces, sw, (0.55, 1.0), True, (y, y + lift))
