"""High Street's notice board and nine more office and back-room props at the art
bar: #790 notice board, #741 globe on a stand, #740 floor lamp, #735 photocopier,
#745 server cabinet, #738 workbench, #736 small safe, #739 coin sacks, #756 tool
chest, #757 canteen table and chairs. Built in Blender, headless:

	blender -b --python tools/blender/build_hs_public_props_3.py [-- --preview=PREFIX]

The third props file (the first two have a triangle guide, test_asset_budgets).
Same rules: game space (+y up, +z the front), one mesh a kind and key, named
kit__<kind>__<key>, read by HSArtProps:

	paint  the props' swatch sheet, hs_props_paint.png (read here, never repainted)
	art    the pictures' sheet, hs_wall_art.png (read here: build_hs_public_props_2.py paints it)
	lamp   a lit shade or pilot lamp (the game's lamp glow; no picture)

A floor kind keeps GBPolishKit's footprint (the collider HSDressing plans). The
notice board is a wall piece: its origin is on the floor at the wall's FACE (z = 0
the plaster, +z the room) and it hangs at eye height; its three looks are
kit__notice_board__..., _v1, _v2 (HSArtProps picks one by where it hangs).

Writes:
  assets/models/high_street/hs_public_props_3.glb
  art/high_street/hs_public_props_3.blend
"""
import math
import os
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import hs_wall_art  # noqa: E402
from hs_props_kit import B, Kit, move, rot  # noqa: E402

GLB = ROOT / "assets/models/high_street/hs_public_props_3.glb"
BLEND = ROOT / "art/high_street/hs_public_props_3.blend"
TEX_DIR = ROOT / "assets/textures/high_street"

# kind -> the box it stays in, game space (x0, y0, z0, x1, y1, z1). Floor kinds: GBPolishKit's footprint (the
# collider). The board: the old stand-in's width and depth, hung at eye height.
BOXES = {
	"notice_board": (-0.60, 1.16, 0.0, 0.60, 2.16, 0.06),
	"globe_stand": (-0.325, 0.0, -0.325, 0.325, 1.15, 0.325),
	"floor_lamp": (-0.225, 0.0, -0.225, 0.225, 1.70, 0.225),
	"photocopier": (-0.50, 0.0, -0.35, 0.50, 1.05, 0.35),
	"server_cab": (-0.35, 0.0, -0.50, 0.35, 2.00, 0.50),
	"workbench": (-1.00, 0.0, -0.40, 1.00, 1.10, 0.40),
	"safe_box": (-0.35, 0.0, -0.30, 0.35, 0.90, 0.30),
	"coin_sacks": (-0.55, 0.0, -0.45, 0.55, 0.75, 0.45),
	"tool_chest": (-0.50, 0.0, -0.25, 0.50, 1.00, 0.25),
	"canteen_set": (-0.90, 0.0, -0.95, 0.90, 0.95, 0.95),
}
VARIANTS = {"notice_board": 3}
ORDER = ["notice_board", "globe_stand", "floor_lamp", "photocopier", "server_cab", "workbench", "safe_box", "coin_sacks", "tool_chest", "canteen_set"]


def turned(degrees: float, dx: float, dy: float) -> tuple:
	"""The offset (dx, dy) on a face looking +z, turned as rot("z", degrees) turns a box."""
	v = rot("z", degrees) @ B((dx, dy, 0.0))
	return (v.x, v.z)


class Piece:
	"""One kind (or variant): a Kit per key."""

	def __init__(self, name: str) -> None:
		self.name = name
		self.paint = Kit(name)
		self.art = Kit(name + "_art")
		self.lamp = Kit(name + "_lamp")

	def kits(self) -> dict:
		return {key: k for key, k in (("paint", self.paint), ("art", self.art), ("lamp", self.lamp)) if len(k.bm.faces) > 0}

	def picture(self, region: str, cx: float, cy: float, w: float, h: float, z: float, degrees: float = 0.0) -> None:
		"""A flat picture from the art sheet, facing +z, w x h about (cx, cy), turned in its plane."""
		u0, v0, u1, v1 = hs_wall_art.REGIONS[region]
		pts = []
		for dx, dy in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)):
			ox, oy = turned(degrees, dx, dy)
			pts.append((cx + ox, cy + oy, z))
		self.art.quad(pts[0], pts[1], pts[2], pts[3], [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])


def frame(k: Kit, cx: float, cy: float, w: float, h: float, prof, sw: str, grad=(0.2, 1.0)) -> None:
	"""A mitred frame facing +z round a w x h rectangle: prof is [(inset from the outer edge, z)...]."""
	rings = []
	for inset, z in prof:
		hw, hh = w / 2 - inset, h / 2 - inset
		rings.append([k.bm.verts.new(B(p)) for p in ((cx - hw, cy - hh, z), (cx + hw, cy - hh, z), (cx + hw, cy + hh, z), (cx - hw, cy + hh, z))])
	faces = []
	for o, i in zip(rings[:-1], rings[1:]):
		for j in range(4):
			j2 = (j + 1) % 4
			faces.append(k.bm.faces.new([o[j], o[j2], i[j2], i[j]]))
	k.paint(faces, sw, grad)


def dome(k: Kit, at, r: float, sw: str, sides: int = 6, grad=(0.5, 0.95), tall: float = 0.75) -> None:
	"""A dome on a face looking +z."""
	k.lathe([(r, 0.0), (r * 0.78, r * tall * 0.6), (0.0, r * tall)], sw, sides, c=at, xf=rot("x", 90), grad=grad, cap_bottom=False)


def disc(k: Kit, at, r: float, depth: float, sw: str, sides: int = 8, grad=(0.3, 0.95)) -> None:
	"""A short cylinder standing off a face looking +z."""
	k.lathe([(r, 0.0), (r, depth * 0.8), (r * 0.85, depth)], sw, sides, c=at, xf=rot("x", 90), grad=grad, cap_bottom=False)


def can(k: Kit, at, r: float, h: float, sw: str, sides: int = 8, lid: str = "steel") -> None:
	"""A tin standing on `at`: a body and a lipped lid."""
	k.lathe([(r * 0.96, 0.0), (r, 0.01), (r, h * 0.9)], sw, sides, c=at, grad=(0.2, 1.0), cap_top=False)
	k.lathe([(r * 1.04, h * 0.9), (r * 1.04, h), (0.0, h)], lid, sides, c=at, grad=(0.5, 0.95), cap_bottom=False)


def mug(k: Kit, at, sw: str = "enamel_cream", r: float = 0.036, h: float = 0.08) -> None:
	k.lathe([(r * 0.8, 0.0), (r, 0.01), (r, h), (r * 0.82, h), (r * 0.8, h * 0.45), (0.0, h * 0.45)], sw, 8, c=at, grad=(0.3, 1.0))
	k.tube([(at[0] + r, at[1] + h * 0.8, at[2]), (at[0] + r * 1.7, at[1] + h * 0.6, at[2]), (at[0] + r, at[1] + h * 0.25, at[2])], r * 0.2, sw, 4, grad=(0.3, 1.0))


def sheet(k: Kit, cx: float, cy: float, w: float, h: float, degrees: float, z: float, sw: str = "enamel_cream", lines: int = 3) -> None:
	"""A pinned sheet facing +z with a few lines of ink."""
	k.rbox((cx, cy, z), (w, h, 0.003), 0.0, sw, xf=rot("z", degrees), grad=(0.62, 0.95))
	for i in range(lines):
		ox, oy = turned(degrees, -w * (0.04 if i % 2 else 0.0), h * 0.26 - i * h * 0.17)
		k.rbox((cx + ox, cy + oy, z + 0.002), (w * (0.6 if i % 2 else 0.7), h * 0.045, 0.001), 0.0, "rubber", xf=rot("z", degrees), grad=(0.6, 0.9))


# --- The notice board ------------------------------------------------------------------------------

# Each look has thirteen ink lines in all: a kind's looks have the same triangles (test_high_street_art_props counts by kind).
# Per look: the pictures [(region, x, y, w, h, turn)], the sheets [(x, y, w, h, turn, swatch, lines)] and the pins [(x, y, swatch)].
BOARDS = (
	{"wood": "walnut",
		"art": [("poster_3", -0.36, 1.63, 0.24, 0.32, -4.0), ("chart_0", 0.29, 1.78, 0.36, 0.24, 3.0), ("sign_fire", 0.4, 1.3, 0.17, 0.17, -6.0)],
		"sheets": [(-0.03, 1.72, 0.2, 0.27, 5.0, "enamel_cream", 4), (-0.32, 1.27, 0.22, 0.2, 3.0, "cloth_cream", 3), (0.05, 1.33, 0.2, 0.27, -3.0, "enamel_cream", 4),
			(0.34, 1.52, 0.12, 0.12, 8.0, "cloth_coral", 2)]},
	{"wood": "walnut_dark",
		"art": [("poster_0", 0.35, 1.68, 0.24, 0.32, 3.0), ("chart_1", -0.3, 1.33, 0.36, 0.24, -2.0), ("poster_2", -0.38, 1.75, 0.2, 0.27, 5.0)],
		"sheets": [(-0.08, 1.74, 0.2, 0.27, -4.0, "enamel_cream", 4), (0.1, 1.36, 0.22, 0.28, 4.0, "enamel_cream", 4), (0.38, 1.3, 0.14, 0.14, -7.0, "glass_pale", 3),
			(0.12, 1.86, 0.12, 0.12, 6.0, "cloth_coral", 2)]},
	{"wood": "walnut",
		"art": [("poster_1", -0.05, 1.66, 0.24, 0.32, 2.0), ("sign_volt", -0.4, 1.82, 0.16, 0.16, -5.0), ("chart_0", 0.3, 1.32, 0.36, 0.24, -3.0)],
		"sheets": [(-0.36, 1.52, 0.2, 0.27, 6.0, "enamel_cream", 4), (0.33, 1.72, 0.22, 0.3, -5.0, "enamel_cream", 4), (-0.1, 1.28, 0.26, 0.18, 3.0, "cloth_cream", 3),
			(-0.4, 1.24, 0.12, 0.12, -8.0, "glass_pale", 2)]},
)
PINS = ("enamel_coral", "ceramic_jade", "amber", "brass")
# The layouts above are written for a board whose foot is 1.05 m up; it hangs this much higher, clear of the dado rail.
BOARD_LIFT = 0.11


def notice_board(v: int) -> Piece:
	"""A cork board in a moulded walnut frame under a brass title plate: pinned posters, a chart, typed
	sheets and coloured notes, each on its own pin."""
	p = Piece("notice_board")
	k = p.paint
	look = BOARDS[v]
	cy = 1.55 + BOARD_LIFT
	frame(k, 0.0, cy, 1.2, 1.0, [(0.0, 0.0), (0.0, 0.03), (0.012, 0.044), (0.044, 0.044), (0.056, 0.027)], look["wood"])
	k.rbox((0.0, cy, 0.0135), (1.1, 0.9, 0.027), 0.0, "cardboard", grad=(0.3, 0.85))
	k.rbox((0.0, 2.024 + BOARD_LIFT, 0.047), (0.3, 0.03, 0.006), 0.002, "brass", 1, False, grad=(0.45, 0.9))
	for sx in (-1, 1):
		for sy in (-1, 1):
			dome(k, (sx * 0.572, cy + sy * 0.472, 0.044), 0.014, "brass", 6)
	n = 0
	for x, y, w, h, deg, sw, lines in look["sheets"]:
		y += BOARD_LIFT
		sheet(k, x, y, w, h, deg, 0.0286, sw, lines)
		ox, oy = turned(deg, 0.0, h / 2 - 0.022)
		dome(k, (x + ox, y + oy, 0.03), 0.013, PINS[n % len(PINS)], 6, grad=(0.55, 1.0), tall=0.9)
		n += 1
	for region, x, y, w, h, deg in look["art"]:
		y += BOARD_LIFT
		k.rbox((x, y, 0.0281), (w + 0.016, h + 0.016, 0.002), 0.0, "enamel_cream", xf=rot("z", deg), grad=(0.6, 0.9))  # the print's paper edge
		p.picture(region, x, y, w, h, 0.0298, deg)
		for sx in (-1, 1):
			ox, oy = turned(deg, sx * (w / 2 - 0.018), h / 2 - 0.018)
			dome(k, (x + ox, y + oy, 0.03), 0.012, PINS[n % len(PINS)], 6, grad=(0.55, 1.0), tall=0.9)
			n += 1
	return p


# --- The offices ------------------------------------------------------------------------------------

def patch(k: Kit, c, r: float, lat0: float, lat1: float, lon0: float, lon1: float, sw: str, xf, nu: int = 3, nv: int = 2) -> None:
	"""A piece of a sphere's skin about c (degrees of latitude and longitude), turned by xf: a continent."""
	m = move(c) @ xf
	grid = []
	for j in range(nv + 1):
		lat = math.radians(lat0 + (lat1 - lat0) * j / nv)
		row = []
		for i in range(nu + 1):
			lon = math.radians(lon0 + (lon1 - lon0) * i / nu)
			row.append(k.bm.verts.new(m @ B((r * math.cos(lat) * math.cos(lon), r * math.sin(lat), r * math.cos(lat) * math.sin(lon)))))
		grid.append(row)
	faces = []
	centre = m.translation
	for j in range(nv):
		for i in range(nu):
			f = k.bm.faces.new([grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]])
			f.normal_update()
			if f.normal.dot(f.calc_center_median() - centre) < 0.0:
				f.normal_flip()
			faces.append(f)
	k.paint(faces, sw, (0.45, 1.0), True)


def globe_stand() -> Piece:
	"""A jade globe with cream and amber lands, tilted in a brass meridian on a turned walnut column with
	three sprung legs on brass ball feet."""
	p = Piece("globe_stand")
	k = p.paint
	for a in (90, 210, 330):
		ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
		k.tube([(ca * 0.03, 0.36, sa * 0.03), (ca * 0.12, 0.27, sa * 0.12), (ca * 0.215, 0.12, sa * 0.215), (ca * 0.275, 0.04, sa * 0.275)],
			[0.03, 0.028, 0.024, 0.02], "walnut", 6, grad=(0.1, 1.0), caps=False)
		k.lathe([(0.0, 0.0), (0.03, 0.01), (0.034, 0.032), (0.022, 0.058), (0.0, 0.062)], "brass", 6, c=(ca * 0.28, 0.0, sa * 0.28), grad=(0.2, 0.9))
	k.lathe([(0.0, 0.17), (0.028, 0.2), (0.05, 0.24), (0.058, 0.33), (0.04, 0.4), (0.03, 0.455), (0.046, 0.49), (0.03, 0.53), (0.026, 0.566)], "walnut", 8,
		grad=(0.1, 1.0), cap_top=False)
	k.lathe([(0.048, 0.478), (0.054, 0.49), (0.048, 0.502)], "brass", 8, grad=(0.4, 0.9), cap_bottom=False, cap_top=False)
	c = (0.0, 0.8, 0.0)
	r, big = 0.2, 0.236
	tilt = rot("z", -23.0)
	k.lathe([(r * math.sin(math.radians(a)), -r * math.cos(math.radians(a))) for a in (0, 22.5, 45, 67.5, 90, 112.5, 135, 157.5, 180)], "ceramic_jade", 12,
		c=c, xf=tilt, grad=(0.1, 1.0))
	lands = (("enamel_cream", 18, 50, -28, 30), ("enamel_cream", 34, 60, 10, 52), ("enamel_cream", -32, 20, 4, 34), ("enamel_cream", -12, 8, 30, 46),
		("amber", 24, 58, 72, 140), ("amber", 8, 30, 96, 122), ("amber", 40, 64, 130, 168), ("amber", -40, -16, 112, 156),
		("enamel_cream", 20, 56, 202, 258), ("enamel_cream", 44, 68, 190, 224), ("amber", -8, 22, 248, 276), ("amber", -46, -4, 262, 298),
		("enamel_cream", 68, 86, 0, 360), ("enamel_cream", -88, -72, 0, 360))
	for sw, lat0, lat1, lon0, lon1 in lands:
		patch(k, c, r + 0.004, lat0, lat1, lon0, lon1, sw, tilt, 6 if lon1 - lon0 > 300 else 3, 1 if lat1 - lat0 < 20 else 2)
	arc = [(c[0] + big * math.cos(math.radians(a)), c[1] + big * math.sin(math.radians(a)), 0.0) for a in range(-113, 68, 18)]
	k.tube(arc, 0.013, "brass", 6, grad=(0.15, 1.0))
	for a in (-113, 67):
		ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
		k.tube([(c[0] + ca * (r - 0.01), c[1] + sa * (r - 0.01), 0.0), (c[0] + ca * (big + 0.02), c[1] + sa * (big + 0.02), 0.0)], 0.009, "brass", 5, grad=(0.3, 0.9))
	ca, sa = math.cos(math.radians(67)), math.sin(math.radians(67))
	k.lathe([(0.0, -0.02), (0.02, -0.008), (0.02, 0.008), (0.0, 0.022)], "brass", 6, c=(c[0] + ca * (big + 0.032), c[1] + sa * (big + 0.032), 0.0), grad=(0.3, 0.95))
	return p


def floor_lamp() -> Piece:
	"""A brass standard lamp: a stepped foot, a stem with a walnut grip and beads, a lit drum shade in brass
	rims under a finial, and a pull chain with a coral bead."""
	p = Piece("floor_lamp")
	k = p.paint
	k.lathe([(0.17, 0.0), (0.19, 0.012), (0.19, 0.03), (0.15, 0.046), (0.07, 0.066), (0.034, 0.1), (0.02, 0.13), (0.02, 0.6), (0.036, 0.625), (0.036, 0.655),
		(0.02, 0.68)], "brass", 10, grad=(0.05, 1.0), cap_top=False)
	k.lathe([(0.02, 0.68), (0.03, 0.7), (0.034, 0.86), (0.03, 1.02), (0.02, 1.04)], "walnut", 8, grad=(0.2, 1.0), cap_bottom=False, cap_top=False)
	k.lathe([(0.02, 1.04), (0.034, 1.06), (0.034, 1.085), (0.018, 1.11), (0.018, 1.26), (0.05, 1.285), (0.05, 1.31), (0.02, 1.33), (0.012, 1.62)], "brass", 8,
		grad=(0.2, 1.0), cap_bottom=False, cap_top=False)
	p.lamp.lathe([(0.2, 1.3), (0.13, 1.62)], "enamel_cream", 12, cap_bottom=True, cap_top=True)
	for r, y in ((0.2, 1.3), (0.13, 1.62)):
		k.lathe([(r + 0.002, y - 0.012), (r + 0.01, y), (r + 0.002, y + 0.012)], "brass", 12, grad=(0.3, 0.95), cap_bottom=False, cap_top=False)
	for a in (30, 150, 270):  # the shade's spider
		ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
		k.tube([(ca * 0.03, 1.3, sa * 0.03), (ca * 0.2, 1.3, sa * 0.2)], 0.006, "brass", 4, grad=(0.3, 0.9), caps=False)
	k.lathe([(0.0, 1.62), (0.028, 1.63), (0.014, 1.65), (0.022, 1.67), (0.0, 1.698)], "brass", 6, grad=(0.3, 1.0))
	k.tube([(0.07, 1.3, 0.07), (0.07, 1.15, 0.07)], 0.004, "brass", 4, grad=(0.3, 0.9), caps=False)
	k.lathe([(0.0, 1.11), (0.016, 1.125), (0.016, 1.14), (0.0, 1.155)], "enamel_coral", 6, c=(0.07, 0.0, 0.07), grad=(0.3, 1.0))
	return p


def photocopier() -> Piece:
	"""A cream office copier on a rubber plinth: two paper drawers, a dark platen under a lid, a sloped panel
	with a screen and three buttons, an out tray with copies, side vents, and a typed note taped to its front."""
	p = Piece("photocopier")
	k = p.paint
	front = 0.31
	k.rbox((0.05, 0.04, 0.0), (0.84, 0.08, 0.56), 0.008, "rubber", 1, False, grad=(0.3, 0.9))
	k.rbox((0.05, 0.5, 0.0), (0.88, 0.84, 0.62), 0.03, "enamel_cream", 2, True, grad=(0.1, 1.0))
	for y in (0.22, 0.4):
		k.rbox((0.05, y, front + 0.006), (0.74, 0.15, 0.012), 0.004, "enamel_cream", 1, False, grad=(0.3, 0.8))
		k.rbox((0.05, y + 0.03, front + 0.022), (0.3, 0.022, 0.02), 0.006, "steel", 1, False, grad=(0.3, 0.95))
	k.rbox((0.05, 0.54, front + 0.003), (0.74, 0.012, 0.006), 0.0, "rubber", grad=(0.4, 0.8))
	# the deck: platen, lid, panel
	k.rbox((0.0, 0.924, -0.03), (0.62, 0.012, 0.46), 0.0, "glass_dark", grad=(0.5, 1.0))
	k.rbox((0.0, 0.955, -0.04), (0.66, 0.05, 0.5), 0.016, "enamel_cream", 1, True, grad=(0.45, 1.0))
	k.rbox((0.0, 0.95, -0.3), (0.5, 0.05, 0.04), 0.008, "rubber", 1, False, grad=(0.4, 0.9))  # the hinge
	k.rbox((0.0, 0.94, 0.215), (0.2, 0.016, 0.03), 0.005, "steel", 1, False, grad=(0.4, 0.95))  # the lid's grip
	k.rbox((0.39, 0.94, 0.03), (0.17, 0.06, 0.42), 0.012, "iron_green", 1, False, xf=rot("x", 8), grad=(0.3, 1.0))
	k.rbox((0.39, 0.975, -0.06), (0.12, 0.012, 0.14), 0.003, "glass_pale", 1, False, xf=rot("x", 8), grad=(0.5, 1.0))
	for i, sw in enumerate(("ceramic_jade", "amber", "enamel_coral")):
		k.lathe([(0.02, 0.0), (0.02, 0.012), (0.0, 0.018)], sw, 6, c=(0.36 + (i % 2) * 0.06, 0.972 - i * 0.004, 0.07 + i * 0.05), grad=(0.5, 1.0), cap_bottom=False)
	# copies: one coming out from under the lid, a ream on top
	k.rbox((-0.12, 0.932, 0.24), (0.21, 0.004, 0.1), 0.0, "enamel_cream", xf=rot("y", 4), grad=(0.8, 1.0))
	k.rbox((-0.1, 0.996, -0.08), (0.22, 0.032, 0.3), 0.004, "enamel_cream", 1, False, xf=rot("y", 9), grad=(0.5, 1.0))
	k.rbox((-0.1, 0.996, -0.08), (0.226, 0.012, 0.09), 0.0, "cloth_coral", xf=rot("y", 9), grad=(0.6, 0.9))
	# the out tray on its side
	k.rbox((-0.43, 0.6, 0.0), (0.14, 0.02, 0.4), 0.006, "steel", 1, False, xf=rot("z", -12), grad=(0.3, 0.95))
	k.rbox((-0.43, 0.618, 0.0), (0.11, 0.012, 0.32), 0.0, "enamel_cream", xf=rot("z", -12), grad=(0.7, 1.0))
	k.rbox((-0.385, 0.66, 0.0), (0.012, 0.1, 0.34), 0.0, "rubber", grad=(0.4, 0.8))  # the slot it comes from
	for i in range(5):
		k.rbox((0.4915, 0.22 + i * 0.05, 0.0), (0.006, 0.02, 0.32), 0.0, "rubber", grad=(0.4, 0.9))
	sheet(k, -0.14, 0.72, 0.2, 0.26, -5.0, front + 0.002, "enamel_cream", 3)
	for sx, sy in ((-1, 1), (1, 1)):
		ox, oy = turned(-5.0, sx * 0.085, sy * 0.118)
		k.rbox((-0.14 + ox, 0.72 + oy, front + 0.0042), (0.05, 0.026, 0.001), 0.0, "cloth_coral", xf=rot("z", -5.0 + sx * 40), grad=(0.6, 0.9))
	return p


def server_cab() -> Piece:
	"""The branch's computer: a green steel cabinet on rubber feet, its door framed in steel over a dark
	rack of tape reels, a bank of pilot lamps (some lit), a row of switches and three vented drawers;
	louvres down its sides and a bundle of cables over its top."""
	p = Piece("server_cab")
	k = p.paint
	for sx in (-1, 1):
		for sz in (-1, 1):
			k.rbox((sx * 0.26, 0.03, sz * 0.36 - 0.03), (0.09, 0.06, 0.09), 0.0, "rubber", grad=(0.2, 0.8))
	k.rbox((0.0, 1.0, -0.03), (0.68, 1.88, 0.9), 0.025, "iron_green", 1, False, grad=(0.08, 1.0))
	fz = 0.42
	frame(k, 0.0, 1.0, 0.62, 1.78, [(0.0, fz), (0.0, fz + 0.026), (0.01, fz + 0.034), (0.036, fz + 0.034), (0.046, fz + 0.012)], "steel")
	k.rbox((0.0, 1.0, fz + 0.004), (0.535, 1.69, 0.012), 0.0, "glass_dark", grad=(0.2, 1.0))
	face = fz + 0.01
	# the tape deck
	k.rbox((0.0, 1.6, face + 0.004), (0.5, 0.42, 0.008), 0.0, "steel", grad=(0.35, 0.95))
	for sx in (-1, 1):
		disc(k, (sx * 0.12, 1.66, face + 0.008), 0.098, 0.012, "rubber", 8, grad=(0.4, 0.9))
		disc(k, (sx * 0.12, 1.66, face + 0.02), 0.082, 0.004, "amber", 8, grad=(0.3, 0.9))
		disc(k, (sx * 0.12, 1.66, face + 0.024), 0.034, 0.008, "brass", 6, grad=(0.4, 0.95))
	k.tube([(-0.214, 1.63, face + 0.014), (-0.07, 1.475, face + 0.014), (0.07, 1.475, face + 0.014), (0.214, 1.63, face + 0.014)], 0.005, "rubber", 4,
		grad=(0.5, 0.9), caps=False)
	k.rbox((0.0, 1.47, face + 0.014), (0.11, 0.055, 0.02), 0.005, "brass", 1, False, grad=(0.3, 0.95))
	# the pilot lamps: two rows of six, every third one lit
	k.rbox((0.0, 1.26, face + 0.004), (0.5, 0.19, 0.008), 0.0, "rubber", grad=(0.5, 0.9))
	lamps = ("enamel_coral", "ceramic_jade", "amber")
	for row in range(2):
		for i in range(6):
			at = (-0.2 + i * 0.08, 1.3 - row * 0.08, face + 0.008)
			if (i + row * 2) % 3 == 0:
				dome(p.lamp, at, 0.018, "enamel_cream", 5, tall=0.9)
			else:
				dome(k, at, 0.018, lamps[(i + row) % 3], 5, grad=(0.55, 1.0), tall=0.9)
	# the switches and a dial
	k.rbox((0.0, 1.06, face + 0.004), (0.5, 0.15, 0.008), 0.0, "steel", grad=(0.35, 0.95))
	for i in range(5):
		x = -0.2 + i * 0.065
		disc(k, (x, 1.06, face + 0.008), 0.014, 0.006, "rubber", 5)
		k.tube([(x, 1.06, face + 0.012), (x, 1.06 + (0.022 if i % 2 else -0.022), face + 0.04)], 0.006, "brass", 4, grad=(0.4, 0.95))
	disc(k, (0.17, 1.06, face + 0.008), 0.04, 0.012, "enamel_cream", 10, grad=(0.5, 0.95))
	disc(k, (0.17, 1.06, face + 0.02), 0.018, 0.016, "rubber", 6, grad=(0.5, 0.9))
	# three drawers
	for i, y in enumerate((0.82, 0.57, 0.32)):
		k.rbox((0.0, y, face + 0.006), (0.5, 0.21, 0.012), 0.004, "iron_green", 1, False, grad=(0.3, 0.95))
		for j in range(3):
			k.rbox((-0.06, y - 0.045 + j * 0.035, face + 0.0125), (0.3, 0.014, 0.002), 0.0, "rubber", grad=(0.4, 0.8))
		k.rbox((-0.06, y + 0.07, face + 0.018), (0.2, 0.02, 0.016), 0.005, "steel", 1, False, grad=(0.4, 0.95))
		dome(k, (0.19, y + 0.05, face + 0.012), 0.014, lamps[i], 6, grad=(0.55, 1.0), tall=0.9)
		disc(k, (0.19, y - 0.04, face + 0.012), 0.016, 0.008, "brass", 6)
	k.tube([(0.288, 0.9, fz + 0.034), (0.288, 0.9, fz + 0.038), (0.288, 1.1, fz + 0.038), (0.288, 1.1, fz + 0.034)], 0.007, "brass", 4, grad=(0.3, 0.95))
	for sx in (-1, 1):
		for i in range(4):
			k.rbox((sx * 0.342, 1.25 + i * 0.12, -0.04), (0.006, 0.04, 0.6), 0.0, "rubber", grad=(0.4, 0.9))
	for x, sw in ((-0.14, "enamel_coral"), (-0.07, "enamel_cream"), (0.0, "ceramic_jade")):
		k.tube([(x, 1.93, 0.18), (x, 1.972, 0.06), (x + 0.03, 1.972, -0.24), (x + 0.03, 1.93, -0.4)], 0.014, sw, 5, grad=(0.3, 1.0), caps=False)
	k.rbox((-0.055, 1.955, -0.09), (0.2, 0.05, 0.04), 0.0, "steel", grad=(0.4, 0.95))
	return p


def workbench() -> Piece:
	"""A walnut-topped bench on a steel frame: a green vice, a tool rail with a saw, a spanner and three
	screwdrivers, a coral tool box, an oil can and a drawing on top; a drawer unit and paint tins under it."""
	p = Piece("workbench")
	k = p.paint
	for sx in (-1, 1):
		for sz in (-1, 1):
			k.rbox((sx * 0.92, 0.42, sz * 0.32), (0.07, 0.84, 0.07), 0.0, "steel", grad=(0.05, 0.9))
		k.rbox((sx * 0.92, 0.2, 0.0), (0.05, 0.05, 0.6), 0.0, "steel", grad=(0.3, 0.8))
	k.rbox((0.0, 0.2, 0.0), (1.8, 0.035, 0.64), 0.0, "walnut_dark", grad=(0.3, 0.8))
	k.rbox((0.0, 0.875, 0.0), (1.98, 0.07, 0.78), 0.016, "walnut", 1, False, grad=(0.45, 1.0))
	k.rbox((0.0, 0.805, 0.365), (1.8, 0.07, 0.03), 0.0, "steel", grad=(0.3, 0.9))  # the apron
	# the tool rail
	rz = -0.365
	k.rbox((0.0, 0.995, rz), (1.9, 0.17, 0.035), 0.008, "walnut_dark", 1, False, grad=(0.3, 1.0))
	tz = rz + 0.03
	k.rbox((-0.62, 1.0, tz), (0.12, 0.1, 0.022), 0.01, "walnut", 1, True, grad=(0.3, 1.0))  # the saw
	k.rbox((-0.36, 0.995, tz - 0.004), (0.42, 0.085, 0.006), 0.0, "steel", xf=rot("z", -3), grad=(0.3, 1.0))
	k.rbox((0.05, 1.0, tz), (0.26, 0.026, 0.012), 0.004, "steel", 1, False, xf=rot("z", 8), grad=(0.3, 1.0))  # the spanner
	for sx in (-1, 1):
		ox, oy = turned(8, sx * 0.14, 0.0)
		disc(k, (0.05 + ox, 1.0 + oy, tz - 0.006), 0.03, 0.012, "steel", 6)
	for i, sw in enumerate(("enamel_coral", "ceramic_jade", "amber")):
		x = 0.4 + i * 0.1
		k.tube([(x, 1.065, tz), (x, 0.995, tz)], 0.016, sw, 6, grad=(0.3, 1.0))
		k.tube([(x, 0.995, tz), (x, 0.925, tz)], 0.005, "steel", 4, grad=(0.3, 0.9))
	k.rbox((0.55, 0.972, tz + 0.012), (0.34, 0.02, 0.03), 0.0, "steel", grad=(0.4, 0.95))  # their rack
	# the vice
	k.rbox((-0.72, 0.935, 0.24), (0.15, 0.05, 0.22), 0.008, "iron_green", 1, False, grad=(0.3, 1.0))
	for z in (0.2, 0.33):
		k.rbox((-0.72, 1.0, z), (0.17, 0.1, 0.04), 0.008, "iron_green", 1, False, grad=(0.3, 1.0))
		k.rbox((-0.72, 1.04, z + (0.022 if z < 0.3 else -0.022)), (0.16, 0.022, 0.006), 0.0, "steel", grad=(0.5, 0.95))
	k.tube([(-0.72, 0.985, 0.18), (-0.72, 0.985, 0.385)], 0.012, "steel", 6, grad=(0.3, 0.95))
	k.tube([(-0.8, 0.985, 0.378), (-0.64, 0.985, 0.378)], 0.007, "brass", 5, grad=(0.3, 0.95))
	# the tool box
	k.rbox((0.6, 0.975, 0.02), (0.38, 0.13, 0.2), 0.016, "enamel_coral", 1, True, grad=(0.2, 1.0))
	k.rbox((0.6, 1.045, 0.02), (0.36, 0.02, 0.18), 0.008, "enamel_coral", 1, False, grad=(0.6, 1.0))
	k.tube([(0.5, 1.05, 0.02), (0.5, 1.085, 0.02), (0.7, 1.085, 0.02), (0.7, 1.05, 0.02)], 0.008, "steel", 4, grad=(0.3, 0.95))
	for x in (0.48, 0.72):
		k.rbox((x, 1.0, 0.122), (0.04, 0.05, 0.008), 0.0, "brass", grad=(0.4, 0.95))
	# the oil can, a mug, a drawing held down by a brass weight
	k.lathe([(0.05, 0.0), (0.056, 0.012), (0.05, 0.05), (0.014, 0.085), (0.01, 0.1)], "ceramic_jade", 8, c=(0.18, 0.91, 0.2), grad=(0.2, 1.0))
	k.tube([(0.18, 1.005, 0.2), (0.25, 1.06, 0.24)], [0.008, 0.004], "brass", 4, grad=(0.3, 0.95))
	mug(k, (-0.38, 0.91, 0.26))
	k.rbox((-0.15, 0.913, 0.02), (0.5, 0.004, 0.36), 0.0, "glass_pale", xf=rot("y", 7), grad=(0.6, 0.95))
	for i in range(3):
		k.rbox((-0.15 + i * 0.03, 0.9156, -0.06 + i * 0.07), (0.3 - i * 0.07, 0.001, 0.008), 0.0, "iron_green", xf=rot("y", 7), grad=(0.5, 0.8))
	k.lathe([(0.034, 0.0), (0.034, 0.02), (0.014, 0.03), (0.016, 0.05), (0.0, 0.056)], "brass", 6, c=(-0.33, 0.915, -0.1), grad=(0.3, 0.95))
	# under the top: drawers, tins and a crate on the shelf
	k.rbox((0.5, 0.6, 0.02), (0.62, 0.44, 0.66), 0.014, "iron_green", 1, False, grad=(0.15, 1.0))
	for y in (0.7, 0.5):
		k.rbox((0.5, y, 0.354), (0.56, 0.17, 0.012), 0.004, "iron_green", 1, False, grad=(0.4, 1.0))
		k.rbox((0.5, y + 0.03, 0.37), (0.22, 0.02, 0.018), 0.005, "brass", 1, False, grad=(0.4, 0.95))
	can(k, (-0.6, 0.2175, 0.05), 0.1, 0.2, "ceramic_jade", 7)
	can(k, (-0.36, 0.2175, -0.08), 0.085, 0.17, "amber", 6)
	can(k, (-0.4, 0.2175, 0.17), 0.07, 0.13, "enamel_cream", 6)
	k.rbox((-0.02, 0.33, 0.0), (0.34, 0.225, 0.4), 0.0, "cardboard", grad=(0.25, 1.0))
	for y in (0.27, 0.39):
		k.rbox((-0.02, y, 0.202), (0.345, 0.03, 0.006), 0.0, "walnut", grad=(0.4, 0.8))
	return p


def safe_box() -> Piece:
	"""A squat green safe on brass ball feet: a brass-trimmed door with a cream dial, a three-spoke handle,
	hinges, rivets and a maker's plate."""
	p = Piece("safe_box")
	k = p.paint
	for sx in (-1, 1):
		for sz in (-1, 1):
			k.lathe([(0.03, 0.0), (0.048, 0.02), (0.04, 0.05), (0.03, 0.06)], "brass", 6, c=(sx * 0.26, 0.0, sz * 0.2 - 0.035), grad=(0.1, 0.9), cap_top=False)
	k.rbox((0.0, 0.47, -0.035), (0.68, 0.84, 0.52), 0.035, "iron_green", 2, True, grad=(0.08, 1.0))
	f = 0.225
	frame(k, 0.0, 0.47, 0.6, 0.74, [(0.0, f - 0.004), (0.0, f + 0.012), (0.012, f + 0.018), (0.03, f + 0.018), (0.04, f + 0.006)], "brass", grad=(0.25, 0.95))
	k.rbox((0.0, 0.47, f + 0.006), (0.51, 0.65, 0.018), 0.006, "iron_green", 1, False, grad=(0.35, 1.0))
	face = f + 0.015
	disc(k, (-0.09, 0.57, face), 0.075, 0.012, "brass", 12)
	disc(k, (-0.09, 0.57, face + 0.012), 0.06, 0.004, "enamel_cream", 12, grad=(0.55, 0.95))
	for a in range(0, 360, 45):
		ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
		k.rbox((-0.09 + ca * 0.048, 0.57 + sa * 0.048, face + 0.0168), (0.006, 0.016, 0.001), 0.0, "rubber", xf=rot("z", a - 90), grad=(0.5, 0.8))
	disc(k, (-0.09, 0.57, face + 0.016), 0.024, 0.016, "brass", 8, grad=(0.4, 0.95))
	hub = (0.13, 0.4, face)
	disc(k, hub, 0.034, 0.03, "brass", 8)
	for a in (90, 210, 330):
		ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
		k.tube([(hub[0], hub[1], face + 0.022), (hub[0] + ca * 0.085, hub[1] + sa * 0.085, face + 0.022)], 0.009, "steel", 5, grad=(0.3, 0.95))
		k.lathe([(0.0, -0.016), (0.016, -0.006), (0.016, 0.006), (0.0, 0.016)], "enamel_coral", 6, c=(hub[0] + ca * 0.095, hub[1] + sa * 0.095, face + 0.022),
			grad=(0.4, 1.0))
	for y in (0.25, 0.69):
		k.tube([(-0.275, y - 0.05, f + 0.022), (-0.275, y + 0.05, f + 0.022)], 0.014, "brass", 6, grad=(0.3, 0.95))
	k.rbox((0.0, 0.745, face + 0.002), (0.2, 0.04, 0.006), 0.002, "brass", 1, False, grad=(0.45, 0.9))
	for sx in (-1, 1):
		for sy in (-1, 1):
			dome(k, (sx * 0.225, 0.47 + sy * 0.295, face), 0.011, "brass", 5)
	return p


def big_sack(k: Kit, at, r: float, h: float, xf=None, sw: str = "cloth_cream", tie: str = "enamel_coral", spilt: bool = False) -> None:
	"""A fat tied sack standing on `at` (or lying: xf turns it about its foot). spilt: untied, its mouth open
	on the coins inside."""
	if spilt:
		k.lathe([(r * 0.62, 0.0), (r, h * 0.15), (r * 1.02, h * 0.4), (r * 0.9, h * 0.66), (r * 0.66, h * 0.88), (r * 0.7, h), (r * 0.58, h * 0.99), (r * 0.54, h * 0.9)],
			sw, 9, c=at, xf=xf, grad=(0.12, 1.0), cap_top=False)
		k.lathe([(r * 0.56, h * 0.9), (r * 0.3, h * 0.95), (0.0, h * 0.97)], "brass", 9, c=at, xf=xf, grad=(0.35, 0.95), cap_bottom=False, soft=False)
		return
	k.lathe([(r * 0.62, 0.0), (r, h * 0.15), (r * 1.02, h * 0.4), (r * 0.84, h * 0.62), (r * 0.34, h * 0.8), (r * 0.3, h * 0.845), (r * 0.52, h * 0.97), (r * 0.44, h),
		(r * 0.2, h * 0.94)], sw, 9, c=at, xf=xf, grad=(0.12, 1.0))
	k.lathe([(r * 0.36, h * 0.79), (r * 0.42, h * 0.822), (r * 0.36, h * 0.855)], tie, 9, c=at, xf=xf, grad=(0.5, 0.9), cap_bottom=False, cap_top=False)


def coin(k: Kit, at, r: float = 0.036, h: float = 0.012, sw: str = "brass", xf=None) -> None:
	k.lathe([(r, 0.0), (r, h)], sw, 6, c=at, xf=xf, grad=(0.45, 0.95), soft=False)


def coin_sacks() -> Piece:
	"""A heap of cream coin sacks tied in coral, one thrown across the top, one tipped over and spilling
	brass and silver coins across the floor."""
	p = Piece("coin_sacks")
	k = p.paint
	for (x, z, r, h) in ((-0.32, -0.2, 0.2, 0.46), (0.1, -0.24, 0.2, 0.5), (-0.25, 0.2, 0.17, 0.4)):
		big_sack(k, (x, 0.0, z), r, h)
		disc(k, (x, h * 0.36, z + r * 0.975), 0.05, 0.006, "brass", 8, grad=(0.4, 0.95))  # the mint's seal
	big_sack(k, (0.16, 0.55, -0.2), 0.15, 0.36, rot("z", 80), tie="ceramic_jade")
	big_sack(k, (0.3, 0.155, -0.12), 0.15, 0.36, rot("x", 84), spilt=True)
	spill = ((0.3, 0.3, 0), (0.22, 0.34, 1), (0.37, 0.36, 0), (0.29, 0.4, 0), (0.14, 0.4, 0), (0.44, 0.3, 1), (0.05, 0.33, 0), (0.42, 0.41, 0), (-0.03, 0.41, 1),
		(0.2, 0.25, 0))
	for i, (x, z, silver) in enumerate(spill):
		coin(k, (x, 0.0, z), 0.036, 0.012, "steel" if silver else "brass")
	for i in range(4):  # a little stack, and two on their edges
		coin(k, (0.31 + (i % 2) * 0.006, 0.012 + i * 0.012, 0.31), 0.036, 0.012, "brass")
	coin(k, (0.12, 0.036, 0.3), 0.036, 0.012, "brass", rot("x", 70))
	coin(k, (0.46, 0.036, 0.2), 0.036, 0.012, "steel", rot("z", 62))
	return p


def tool_chest() -> Piece:
	"""A coral roller cabinet on four castors: five drawers with steel pulls and a brass lock, a push bar on
	its side, a rubber mat on top with a hammer, a tin, a roll of tape and a mug."""
	p = Piece("tool_chest")
	k = p.paint
	for sx in (-1, 1):
		for sz in (-1, 1):
			at = (-0.02 + sx * 0.36, 0.042, -0.01 + sz * 0.15)
			k.lathe([(0.03, -0.018), (0.042, -0.012), (0.042, 0.012), (0.03, 0.018)], "rubber", 8, c=at, xf=rot("z", 90), grad=(0.3, 0.9))
			k.rbox((at[0], 0.09, at[2]), (0.06, 0.04, 0.07), 0.006, "steel", 1, False, grad=(0.3, 0.9))
	k.rbox((-0.02, 0.5, -0.01), (0.9, 0.78, 0.44), 0.02, "enamel_coral", 1, False, grad=(0.08, 1.0))
	fz = 0.21
	y = 0.862
	for h in (0.1, 0.1, 0.13, 0.17, 0.2):
		cy = y - h / 2.0
		k.rbox((-0.02, cy, fz + 0.006), (0.84, h - 0.018, 0.012), 0.004, "enamel_coral", 1, False, grad=(0.3, 1.0))
		k.rbox((-0.02, cy + h * 0.2, fz + 0.022), (0.5, 0.018, 0.02), 0.006, "steel", 1, False, grad=(0.35, 0.95))
		y -= h + 0.004
	disc(k, (0.36, 0.84, fz + 0.012), 0.016, 0.008, "brass", 6)
	k.tube([(0.43, 0.7, -0.15), (0.484, 0.7, -0.15), (0.484, 0.7, 0.13), (0.43, 0.7, 0.13)], 0.012, "steel", 5, grad=(0.3, 0.95))
	k.rbox((-0.02, 0.9, -0.01), (0.92, 0.03, 0.46), 0.008, "steel", 1, False, grad=(0.35, 0.95))
	k.rbox((-0.02, 0.918, -0.01), (0.84, 0.008, 0.38), 0.0, "rubber", grad=(0.5, 0.9))
	top = 0.922
	k.tube([(-0.36, top + 0.018, 0.08), (-0.1, top + 0.018, -0.02)], 0.016, "walnut", 6, grad=(0.3, 1.0))
	k.rbox((-0.08, top + 0.024, -0.028), (0.05, 0.048, 0.13), 0.01, "steel", 1, False, xf=rot("y", 21), grad=(0.3, 0.95))
	can(k, (0.12, top, -0.06), 0.05, 0.068, "ceramic_jade")
	k.lathe([(0.03, 0.0), (0.052, 0.0), (0.052, 0.028), (0.03, 0.028)], "amber", 8, c=(0.27, top, 0.06), grad=(0.4, 1.0), cap_bottom=False, cap_top=False, soft=False)
	k.lathe([(0.03, 0.028), (0.03, 0.0)], "rubber", 8, c=(0.27, top, 0.06), grad=(0.4, 0.8), cap_bottom=False, cap_top=False)
	mug(k, (-0.3, top, -0.1), "enamel_cream", 0.032, 0.07)
	k.rbox((0.03, top + 0.004, 0.11), (0.2, 0.008, 0.03), 0.003, "steel", 1, False, xf=rot("y", -14), grad=(0.4, 0.95))  # a spanner
	return p


def _canteen_chair(k: Kit, x: float, sz: int, pad: str, back: str) -> None:
	"""A tube-framed chair at x, on the table's sz side, its back away from the table."""
	z = sz * 0.68
	k.rbox((x, 0.45, z), (0.4, 0.05, 0.38), 0.018, pad, 1, True, grad=(0.3, 1.0))
	for sx in (-1, 1):
		k.tube([(x + sx * 0.17, 0.43, z - sz * 0.15), (x + sx * 0.19, 0.0, z - sz * 0.18)], 0.014, "steel", 4, grad=(0.05, 0.9), caps=False)
		k.tube([(x + sx * 0.19, 0.0, z + sz * 0.23), (x + sx * 0.17, 0.44, z + sz * 0.17), (x + sx * 0.17, 0.74, z + sz * 0.2), (x + sx * 0.17, 0.9, z + sz * 0.215)],
			0.014, "steel", 4, grad=(0.05, 1.0), caps=False)
	k.rbox((x, 0.79, z + sz * 0.2), (0.4, 0.17, 0.035), 0.014, back, 1, True, xf=rot("x", -sz * 6), grad=(0.3, 1.0))


def canteen_set() -> Piece:
	"""A cream-topped canteen table with a steel edge on two trestle legs, four tube chairs in coral and
	jade, and somebody's lunch: a tray with a plate and a mug, sauce bottles, a napkin box, salt and pepper."""
	p = Piece("canteen_set")
	k = p.paint
	k.rbox((0.0, 0.727, 0.0), (1.615, 0.024, 0.835), 0.006, "steel", 1, False, grad=(0.3, 0.95))
	k.rbox((0.0, 0.732, 0.0), (1.6, 0.046, 0.82), 0.016, "enamel_cream", 1, False, grad=(0.5, 1.0))
	for sx in (-1, 1):
		k.rbox((sx * 0.55, 0.37, 0.0), (0.07, 0.68, 0.07), 0.012, "steel", 1, False, grad=(0.05, 0.9))
		k.rbox((sx * 0.55, 0.03, 0.0), (0.08, 0.05, 0.62), 0.012, "steel", 1, False, grad=(0.2, 0.8))
		k.rbox((sx * 0.55, 0.695, 0.0), (0.1, 0.03, 0.5), 0.0, "steel", grad=(0.3, 0.8))
		for sz in (-1, 1):
			k.rbox((sx * 0.55, 0.022, sz * 0.31), (0.09, 0.044, 0.05), 0.0, "rubber", grad=(0.2, 0.7))
	k.tube([(-0.55, 0.24, 0.0), (0.55, 0.24, 0.0)], 0.018, "steel", 5, grad=(0.2, 0.9), caps=False)
	_canteen_chair(k, -0.42, -1, "cloth_coral", "enamel_coral")
	_canteen_chair(k, 0.42, -1, "velvet_jade", "ceramic_jade")
	_canteen_chair(k, -0.42, 1, "velvet_jade", "ceramic_jade")
	_canteen_chair(k, 0.42, 1, "cloth_coral", "enamel_coral")
	top = 0.755
	k.rbox((-0.36, top + 0.008, 0.1), (0.4, 0.016, 0.28), 0.006, "iron_green", 1, False, xf=rot("y", 6), grad=(0.4, 1.0))
	k.lathe([(0.05, 0.0), (0.09, 0.008), (0.094, 0.014), (0.0, 0.012)], "enamel_cream", 10, c=(-0.42, top + 0.016, 0.1), grad=(0.6, 0.95))
	k.rbox((-0.42, top + 0.04, 0.1), (0.09, 0.03, 0.09), 0.008, "amber", 1, True, xf=rot("y", 30), grad=(0.3, 1.0))  # a sandwich
	k.rbox((-0.42, top + 0.04, 0.1), (0.094, 0.008, 0.094), 0.0, "leaf", xf=rot("y", 30), grad=(0.5, 0.9))
	mug(k, (-0.24, top + 0.016, 0.16), "enamel_coral", 0.034, 0.075)
	for x, sw in ((0.02, "enamel_coral"), (0.09, "amber")):
		k.lathe([(0.026, 0.0), (0.03, 0.015), (0.03, 0.09), (0.012, 0.125), (0.012, 0.15), (0.0, 0.165)], sw, 6, c=(x, top, -0.02), grad=(0.2, 1.0))
	k.rbox((0.06, top + 0.035, 0.12), (0.12, 0.07, 0.05), 0.006, "steel", 1, False, grad=(0.3, 0.95))
	k.rbox((0.06, top + 0.075, 0.12), (0.1, 0.03, 0.012), 0.0, "enamel_cream", grad=(0.6, 0.95))
	for x, sw in ((0.2, "enamel_cream"), (0.25, "rubber")):
		k.lathe([(0.018, 0.0), (0.02, 0.04), (0.012, 0.055), (0.0, 0.06)], sw, 6, c=(x, top, 0.02), grad=(0.3, 1.0))
		k.lathe([(0.013, 0.055), (0.013, 0.066), (0.0, 0.07)], "steel", 6, c=(x, top, 0.02), grad=(0.5, 0.95), cap_bottom=False)
	k.lathe([(0.05, 0.0), (0.09, 0.008), (0.094, 0.014), (0.0, 0.012)], "enamel_cream", 10, c=(0.45, top, -0.12), grad=(0.6, 0.95))
	k.lathe([(0.03, 0.0), (0.06, 0.03), (0.062, 0.04), (0.0, 0.03)], "ceramic_jade", 8, c=(0.45, top + 0.012, -0.12), grad=(0.4, 1.0))
	return p


BUILDERS = {"notice_board": notice_board, "globe_stand": globe_stand, "floor_lamp": floor_lamp, "photocopier": photocopier, "server_cab": server_cab,
	"workbench": workbench, "safe_box": safe_box, "coin_sacks": coin_sacks, "tool_chest": tool_chest, "canteen_set": canteen_set}


# --- Build -------------------------------------------------------------------------------------------

def image_material(name: str, image) -> bpy.types.Material:
	mat = bpy.data.materials.new(name)
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Roughness"].default_value = 0.55
	tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
	tex.image = image
	mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	return mat


def lamp_material() -> bpy.types.Material:
	mat = bpy.data.materials.new("hs_lamp_glow")
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Base Color"].default_value = (1.0, 0.9, 0.7, 1.0)
	bsdf.inputs["Emission Color"].default_value = (1.0, 0.8, 0.5, 1.0)
	bsdf.inputs["Emission Strength"].default_value = 3.0
	mat.diffuse_color = (1.0, 0.93, 0.75, 1.0)
	return mat


def check_fits(piece: Piece, kind: str) -> bool:
	x0, y0, z0, x1, y1, z1 = BOXES[kind]
	tol = 0.002
	ok = True
	for key, k in piece.kits().items():
		lo, hi = k.bounds()
		inside = lo[0] >= x0 - tol and hi[0] <= x1 + tol and lo[1] >= y0 - tol and hi[1] <= y1 + tol and lo[2] >= z0 - tol and hi[2] <= z1 + tol
		print("[hs-props-3] %-14s %-5s x %.3f..%.3f  y %.3f..%.3f  z %.3f..%.3f  %s" % (kind, key, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2],
			"fits" if inside else "OUTSIDE %s" % (BOXES[kind],)))
		ok = ok and inside
	return ok


def main() -> None:
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	preview = next((a.split("=", 1)[1] for a in argv if a.startswith("--preview=")), "")
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	images = {}
	for key, file in (("paint", "hs_props_paint.png"), ("art", "hs_wall_art.png")):
		path = TEX_DIR / file
		if not path.exists():
			raise SystemExit("missing %s: build_hs_public_props.py and build_hs_public_props_2.py paint them" % path)
		images[key] = bpy.data.images.load(str(path))
	materials = {"paint": image_material("hs_props_paint", images["paint"]), "art": image_material("hs_wall_art", images["art"]), "lamp": lamp_material()}

	objects = {}
	tris = {}
	outside = []
	for kind in ORDER:
		for v in range(VARIANTS.get(kind, 1)):
			piece = BUILDERS[kind](v) if kind in VARIANTS else BUILDERS[kind]()
			name = kind if v == 0 else "%s_v%d" % (kind, v)
			if not check_fits(piece, kind):
				outside.append(name)
			objects[name] = []
			tris[name] = 0
			for key, k in piece.kits().items():
				mesh_name = "kit__%s__%s" % (name, key)
				mesh = k.to_mesh(bpy, mesh_name, materials[key])
				obj = bpy.data.objects.new(mesh_name, mesh)
				scene.collection.objects.link(obj)
				objects[name].append(obj)
				tris[name] += len(mesh.polygons)
			print("[hs-props-3] %-16s %5d triangles" % (name, tris[name]))
	if outside:
		raise SystemExit("outside their boxes: %s" % ", ".join(outside))

	GLB.parent.mkdir(parents=True, exist_ok=True)
	BLEND.parent.mkdir(parents=True, exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=str(GLB), export_format="GLB", use_selection=False, export_apply=True, export_yup=True,
		export_materials="EXPORT", export_image_format="NONE", export_normals=True, export_texcoords=True)
	for image in bpy.data.images:
		if image.filepath_raw:
			image.filepath = bpy.path.relpath(image.filepath_raw, start=str(BLEND.parent))
	bpy.ops.wm.save_as_mainfile(filepath=str(BLEND), relative_remap=False)
	if os.path.exists(str(BLEND) + "1"):
		os.remove(str(BLEND) + "1")  # Blender's backup of the last save: not a source
	print("[hs-props-3] %d kinds (%d meshes with their variants), %d triangles -> %s" % (len(ORDER), len(objects), sum(tris.values()), GLB))
	if preview:
		render_previews(scene, objects, preview)


def render_previews(scene, objects: dict, prefix: str) -> None:
	"""Workbench stills (textured, studio light): everything in a row against a wall, then each kind closer."""
	x = 0.0
	spots = {}
	for name, objs in objects.items():
		kind = name.split("_v")[0]
		b = BOXES[kind]
		w = b[3] - b[0]
		x += w / 2.0
		for obj in objs:
			obj.location = Vector((x, -b[5], 0.0))  # its back to the wall
		spots[name] = (x, (b[1] + b[4]) / 2.0, max(w, b[4] - b[1]), b[5])
		x += w / 2.0 + 0.3
	back_mesh = bpy.data.meshes.new("PreviewWall")
	back_mesh.from_pydata([(-1, 0.0, 0), (x + 1, 0.0, 0), (x + 1, 0.0, 3.6), (-1, 0.0, 3.6), (-1, -5, 0), (x + 1, -5, 0)], [], [(0, 1, 2, 3), (4, 5, 1, 0)])
	back_mat = bpy.data.materials.new("PreviewWall")
	back_mat.diffuse_color = (0.33, 0.36, 0.52, 1.0)
	back_mesh.materials.append(back_mat)
	scene.collection.objects.link(bpy.data.objects.new("PreviewWall", back_mesh))
	cam = bpy.data.cameras.new("PreviewCam")
	cam_obj = bpy.data.objects.new("PreviewCam", cam)
	scene.collection.objects.link(cam_obj)
	scene.camera = cam_obj
	scene.render.engine = "BLENDER_WORKBENCH"
	shading = scene.display.shading
	shading.light = "STUDIO"
	shading.color_type = "TEXTURE"
	shading.show_shadows = True
	shading.show_cavity = True
	scene.render.film_transparent = False

	def shoot(path: str, target: Vector, dist: float, res: tuple, yaw: float = 24.0, pitch: float = 8.0) -> None:
		a = math.radians(yaw)
		pt = math.radians(pitch)
		cam_obj.location = target + Vector((math.sin(a) * math.cos(pt), -math.cos(a) * math.cos(pt), math.sin(pt))) * dist
		look = (target - cam_obj.location).normalized()
		cam_obj.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
		cam.lens = 50
		scene.render.resolution_x, scene.render.resolution_y = res
		scene.render.filepath = path
		bpy.ops.render.render(write_still=True)

	half = x / 2.0
	shoot(prefix + "_all_a.png", Vector((half * 0.5, 0.0, 1.1)), half * 1.0, (1920, 900), 6.0, 10.0)
	shoot(prefix + "_all_b.png", Vector((half * 1.5, 0.0, 1.1)), half * 1.0, (1920, 900), 6.0, 10.0)
	for name, (sx, sy, reach, depth) in spots.items():
		shoot("%s_%s.png" % (prefix, name), Vector((sx, -depth, sy)), min(reach, 1.9) * 2.3 + 0.5, (800, 800), 28.0, 16.0)


main()
