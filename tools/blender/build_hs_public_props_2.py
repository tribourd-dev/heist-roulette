"""High Street's wall pieces and three more floor props at the art bar: #789 poster,
#788 fire extinguisher, #791 switch box, #787 wall sconce, #785 picture, #786
portrait, #792 conduit run, #794 chart, #755 drum, #737 water cooler. Built in
Blender, headless:

	blender -b --python tools/blender/build_hs_public_props_2.py [-- --preview=PREFIX]

The second props file (hs_public_props.glb has a triangle guide of its own,
test_asset_budgets). Same rules as the first: game space (+y up, +z the front), one
mesh a kind and key, named kit__<kind>__<key>, read by HSArtProps:

	paint  the props' swatch sheet, hs_props_paint.png (read here, never repainted)
	art    the pictures' sheet, hs_wall_art.png (painted here: hs_wall_art.py)
	lamp   the sconce's lit globe (the game's lamp glow; no picture)

A wall piece's origin is on the floor at the wall's FACE: z = 0 is the plaster, +z
the room, and it hangs at its own height. A kind with more than one look has
variants, kit__<kind>_v1__..., _v2: HSArtProps picks one by where the piece hangs.

Writes:
  assets/models/high_street/hs_public_props_2.glb
  assets/textures/high_street/hs_wall_art.png
  art/high_street/hs_public_props_2.blend
"""
import math
import os
import sys
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import hs_paint  # noqa: E402
import hs_wall_art  # noqa: E402
from hs_props_kit import B, Kit, rot  # noqa: E402

GLB = ROOT / "assets/models/high_street/hs_public_props_2.glb"
BLEND = ROOT / "art/high_street/hs_public_props_2.blend"
TEX_DIR = ROOT / "assets/textures/high_street"

# kind -> the box it stays in, game space (x0, y0, z0, x1, y1, z1). Floor kinds: GBPolishKit's footprint (the
# collider). Wall kinds: the old stand-in's width and heights, z from the wall's face.
BOXES = {
	"poster": (-0.30, 1.10, 0.0, 0.30, 1.90, 0.04),
	"extinguisher": (-0.12, 0.45, 0.0, 0.12, 1.40, 0.20),
	"switch_box": (-0.25, 1.10, 0.0, 0.25, 3.20, 0.14),
	"sconce": (-0.15, 2.04, 0.0, 0.15, 2.40, 0.24),
	"picture": (-0.45, 1.25, 0.0, 0.45, 1.95, 0.07),
	"picture_tall": (-0.35, 1.25, 0.0, 0.35, 2.25, 0.07),
	"conduit": (-2.0, 3.07, 0.0, 2.0, 3.37, 0.14),
	"chart": (-0.60, 1.15, 0.0, 0.60, 1.95, 0.08),
	"drum": (-0.30, 0.0, -0.30, 0.30, 0.90, 0.30),
	"water_cooler": (-0.20, 0.0, -0.20, 0.20, 1.35, 0.20),
}
VARIANTS = {"poster": 4, "picture": 3, "picture_tall": 3, "chart": 2, "drum": 2}
ORDER = ["poster", "extinguisher", "switch_box", "sconce", "picture", "picture_tall", "conduit", "chart", "drum", "water_cooler"]


class Piece:
	"""One kind (or variant): a Kit per key."""

	def __init__(self, name: str) -> None:
		self.name = name
		self.paint = Kit(name)
		self.art = Kit(name + "_art")
		self.lamp = Kit(name + "_lamp")

	def kits(self) -> dict:
		return {key: k for key, k in (("paint", self.paint), ("art", self.art), ("lamp", self.lamp)) if len(k.bm.faces) > 0}

	def picture(self, region: str, x0: float, y0: float, x1: float, y1: float, z: float) -> None:
		"""A flat picture from the art sheet, facing +z."""
		u0, v0, u1, v1 = hs_wall_art.REGIONS[region]
		self.art.quad((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z), [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])


def frame(k: Kit, cx: float, cy: float, w: float, h: float, prof, sw: str, grad=(0.2, 1.0)) -> None:
	"""A mitred frame facing +z round a w x h rectangle: prof is [(inset from the outer edge, z)...] from
	the wall outward and inward."""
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


# --- The wall pieces ------------------------------------------------------------------------------

def poster(v: int) -> Piece:
	"""A printed poster in a hanger: a wooden (or steel) rail top and bottom, brass clips, the print between."""
	p = Piece("poster")
	k = p.paint
	rail = ("walnut", "steel", "walnut_dark", "steel")[v]
	for y in (1.878, 1.122):
		k.rbox((0.0, y, 0.014), (0.60, 0.04, 0.026), 0.006, rail, 1, True, grad=(0.3, 1.0))
	for x in (-0.2, 0.2):
		k.rbox((x, 1.878, 0.03), (0.035, 0.03, 0.008), 0.003, "brass", 1, False, grad=(0.5, 0.9))
	k.rbox((0.0, 1.5, 0.003), (0.566, 0.74, 0.004), 0.0, "cardboard", grad=(0.3, 0.7))  # the print's backing, a hair wider
	p.picture("poster_%d" % v, -0.275, 1.14, 0.275, 1.86, 0.0065)
	return p


def gilt_frame(p: Piece, cy: float, w: float, h: float, wood: str, region: str) -> None:
	"""An oil painting: a deep moulding, a gilt slip, corner bosses and a little brass plate."""
	k = p.paint
	frame(k, 0.0, cy, w, h, [(0.0, 0.0), (0.0, 0.028), (0.012, 0.044), (0.034, 0.044), (0.046, 0.030)], wood)
	frame(k, 0.0, cy, w - 0.092, h - 0.092, [(0.0, 0.030), (0.008, 0.036), (0.02, 0.036), (0.03, 0.018)], "brass", grad=(0.3, 0.95))
	for sx in (-1, 1):
		for sy in (-1, 1):
			dome(k, (sx * (w / 2 - 0.023), cy + sy * (h / 2 - 0.023), 0.044), 0.02, "brass", 6)
	k.rbox((0.0, cy - h / 2 + 0.023, 0.049), (0.13, 0.026, 0.008), 0.003, "brass", 1, False, grad=(0.45, 0.9))
	p.picture(region, -(w / 2 - 0.076), cy - (h / 2 - 0.076), w / 2 - 0.076, cy + (h / 2 - 0.076), 0.018)


def picture(v: int) -> Piece:
	p = Piece("picture")
	gilt_frame(p, 1.6, 0.9, 0.7, ("brass", "walnut", "walnut_dark")[v], "landscape_%d" % v)
	return p


def picture_tall(v: int) -> Piece:
	p = Piece("picture_tall")
	gilt_frame(p, 1.75, 0.7, 1.0, ("walnut_dark", "brass", "walnut")[v], "portrait_%d" % v)
	return p


def chart(v: int) -> Piece:
	"""A wall board in a steel frame, a pen tray under it with two pens and a rubber."""
	p = Piece("chart")
	k = p.paint
	frame(k, 0.0, 1.565, 1.2, 0.77, [(0.0, 0.0), (0.0, 0.024), (0.008, 0.03), (0.026, 0.03), (0.032, 0.02)], "steel", grad=(0.25, 0.95))
	p.picture("chart_%d" % v, -0.568, 1.212, 0.568, 1.918, 0.02)
	k.rbox((0.0, 1.165, 0.04), (0.72, 0.018, 0.075), 0.004, "steel", 1, False, grad=(0.3, 0.9))
	k.rbox((0.0, 1.178, 0.074), (0.72, 0.02, 0.006), 0.002, "steel", 1, False, grad=(0.4, 0.95))
	for x, sw in ((-0.22, "enamel_coral"), (-0.05, "ceramic_jade")):
		k.tube([(x - 0.06, 1.186, 0.045), (x + 0.06, 1.186, 0.045)], 0.011, sw, 6, grad=(0.3, 0.95))
		k.tube([(x + 0.06, 1.186, 0.045), (x + 0.08, 1.186, 0.045)], 0.008, "enamel_cream", 6, grad=(0.4, 0.95))
	k.rbox((0.2, 1.19, 0.045), (0.11, 0.03, 0.045), 0.006, "cloth_coral" if v == 0 else "velvet_jade", 1, True, grad=(0.3, 1.0))
	return p


def extinguisher() -> Piece:
	"""A coral fire extinguisher on a steel bracket: a brass head with a lever and a gauge, a rubber hose
	clipped down its side, a cream band, and its sign on the wall above."""
	p = Piece("extinguisher")
	k = p.paint
	zc = 0.107
	k.rbox((0.0, 0.72, 0.006), (0.07, 0.50, 0.012), 0.003, "steel", 1, False, grad=(0.2, 0.9))
	k.rbox((0.0, 0.47, 0.06), (0.12, 0.014, 0.12), 0.004, "steel", 1, False, grad=(0.3, 0.9))  # the shelf it stands on
	k.lathe([(0.072, 0.478), (0.085, 0.495), (0.085, 0.80), (0.076, 0.855), (0.046, 0.895), (0.03, 0.91)], "enamel_coral", 12,
		c=(0.0, 0.0, zc), grad=(0.12, 1.0))
	k.lathe([(0.0868, 0.57), (0.0868, 0.70)], "enamel_cream", 12, c=(0.0, 0.0, zc), grad=(0.35, 0.95), cap_bottom=False, cap_top=False)
	k.lathe([(0.0885, 0.76), (0.0885, 0.79)], "steel", 12, c=(0.0, 0.0, zc), grad=(0.3, 0.9), cap_bottom=False, cap_top=False)
	k.rbox((0.0, 0.775, 0.02), (0.05, 0.03, 0.03), 0.003, "steel", 1, False, grad=(0.3, 0.9))
	k.lathe([(0.03, 0.91), (0.036, 0.918), (0.036, 0.942), (0.022, 0.952)], "brass", 8, c=(0.0, 0.0, zc), grad=(0.3, 0.95))
	k.rbox((0.0, 0.962, zc + 0.03), (0.024, 0.01, 0.11), 0.003, "steel", 1, False, xf=rot("x", -8), grad=(0.4, 0.95))
	k.rbox((0.0, 0.936, zc + 0.045), (0.024, 0.01, 0.085), 0.003, "rubber", 1, False, xf=rot("x", 6), grad=(0.4, 0.9))
	disc(k, (0.03, 0.932, zc + 0.03), 0.02, 0.012, "brass", 8)
	disc(k, (0.03, 0.932, zc + 0.042), 0.015, 0.003, "enamel_cream", 8, grad=(0.6, 0.95))
	k.tube([(-0.03, 0.93, zc), (-0.075, 0.94, zc + 0.01), (-0.104, 0.90, zc + 0.012), (-0.106, 0.76, zc + 0.008), (-0.1, 0.63, zc)], 0.012, "rubber", 6,
		grad=(0.3, 1.0))
	k.tube([(-0.1, 0.63, zc), (-0.1, 0.565, zc)], [0.014, 0.019], "rubber", 6, grad=(0.5, 1.0))
	k.rbox((-0.097, 0.70, zc), (0.034, 0.02, 0.034), 0.003, "steel", 1, False, grad=(0.4, 0.9))
	# the sign
	k.rbox((0.0, 1.30, 0.005), (0.23, 0.2, 0.01), 0.003, "enamel_cream", 1, False, grad=(0.5, 0.95))
	p.picture("sign_fire", -0.094, 1.206, 0.094, 1.394, 0.0105)
	return p


def switch_box() -> Piece:
	"""A green iron switch cabinet: a raised door on brass hinges with a warning plate and three lamps, a big
	lever with a coral knob down its side, and a steel conduit running up the wall from its top."""
	p = Piece("switch_box")
	k = p.paint
	k.rbox((0.0, 1.45, 0.045), (0.46, 0.66, 0.09), 0.012, "iron_green", 1, False)
	k.rbox((-0.045, 1.45, 0.094), (0.30, 0.56, 0.012), 0.004, "iron_green", 1, False, grad=(0.45, 1.0))
	for y in (1.28, 1.62):
		k.tube([(-0.203, y - 0.045, 0.098), (-0.203, y + 0.045, 0.098)], 0.009, "brass", 6, grad=(0.3, 0.95))
	k.rbox((0.093, 1.45, 0.101), (0.016, 0.07, 0.008), 0.003, "brass", 1, False, grad=(0.4, 0.9))  # the latch
	k.rbox((-0.045, 1.58, 0.1005), (0.15, 0.15, 0.004), 0.002, "rubber", 1, False, grad=(0.5, 0.9))
	p.picture("sign_volt", -0.045 - 0.068, 1.512, -0.045 + 0.068, 1.648, 0.1032)
	for x, sw in ((-0.115, "amber"), (-0.045, "enamel_coral"), (0.025, "ceramic_jade")):
		disc(k, (x, 1.33, 0.1), 0.02, 0.006, "brass", 8)
		dome(k, (x, 1.33, 0.106), 0.015, sw, 6, grad=(0.6, 1.0), tall=0.9)
	k.rbox((-0.045, 1.225, 0.1005), (0.16, 0.035, 0.004), 0.002, "brass", 1, False, grad=(0.45, 0.9))
	for sx in (-1, 1):
		for sy in (-1, 1):
			dome(k, (sx * 0.205, 1.45 + sy * 0.305, 0.09), 0.009, "brass", 5)
	# the lever
	disc(k, (0.17, 1.42, 0.09), 0.034, 0.018, "brass", 8)
	k.tube([(0.17, 1.42, 0.112), (0.17, 1.52, 0.118), (0.17, 1.64, 0.112)], 0.011, "steel", 6, grad=(0.3, 0.95))
	k.lathe([(0.0, 1.64), (0.02, 1.647), (0.026, 1.668), (0.02, 1.689), (0.0, 1.696)], "enamel_coral", 8, c=(0.17, 0.0, 0.112), grad=(0.3, 1.0))
	# the conduit up the wall
	k.lathe([(0.036, 1.78), (0.036, 1.806), (0.026, 1.812)], "brass", 8, c=(0.1, 0.0, 0.045), grad=(0.3, 0.9), cap_bottom=False, cap_top=False)
	k.tube([(0.1, 1.80, 0.045), (0.1, 3.20, 0.045)], 0.022, "steel", 8, grad=(0.15, 1.0), caps=False)
	for y in (2.25, 2.95):
		k.rbox((0.1, y, 0.035), (0.10, 0.035, 0.07), 0.005, "steel", 1, False, grad=(0.4, 0.95))
		for sx in (-1, 1):
			dome(k, (0.1 + sx * 0.038, y, 0.07), 0.007, "brass", 5)
	k.lathe([(0.027, 2.58), (0.027, 2.64)], "steel", 8, c=(0.1, 0.0, 0.045), grad=(0.5, 1.0), cap_bottom=False, cap_top=False)
	return p


def sconce() -> Piece:
	"""A brass wall light: an oval back plate with a boss, a swan-neck arm, a cup and a lit globe."""
	p = Piece("sconce")
	k = p.paint
	k.lathe([(0.075, 0.0), (0.075, 0.008), (0.062, 0.016), (0.03, 0.02), (0.022, 0.034), (0.0, 0.038)], "brass", 10, c=(0.0, 2.17, 0.0),
		scale=(0.78, 1.25), xf=rot("x", 90), grad=(0.2, 0.95), cap_bottom=False)
	k.tube([(0.0, 2.165, 0.025), (0.0, 2.12, 0.07), (0.0, 2.095, 0.115), (0.0, 2.11, 0.15), (0.0, 2.16, 0.158), (0.0, 2.205, 0.158)], 0.012, "brass", 6,
		grad=(0.2, 0.95))
	k.lathe([(0.0, 2.085), (0.016, 2.092), (0.016, 2.108), (0.0, 2.115)], "brass", 6, c=(0.0, 0.0, 0.118), grad=(0.3, 0.9))  # a bead on the arm
	k.lathe([(0.018, 2.20), (0.05, 2.212), (0.062, 2.238), (0.055, 2.25)], "brass", 10, c=(0.0, 0.0, 0.158), grad=(0.2, 0.95), cap_top=False)
	cy, r = 2.31, 0.078
	prof = [(r * math.sin(math.radians(a)), cy - r * math.cos(math.radians(a))) for a in (38, 62, 90, 118, 146, 168)] + [(0.0, cy + r)]
	p.lamp.lathe(prof, "enamel_cream", 10, c=(0.0, 0.0, 0.158), cap_bottom=True)
	return p


def conduit() -> Piece:
	"""A run of three pipes high on the wall: steel and green, on strapped brackets, with couplings, a junction
	box and a coral hand wheel."""
	p = Piece("conduit")
	k = p.paint
	z = 0.062
	pipes = ((3.128, 0.028, "steel"), (3.22, 0.021, "iron_green"), (3.312, 0.028, "steel"))
	for y, r, sw in pipes:
		k.tube([(-2.0, y, z), (2.0, y, z)], r, sw, 8, grad=(0.1, 1.0), caps=False)
		for x in (-1.25, 0.35, 1.3) if sw == "steel" else (-0.9, 1.0):
			k.tube([(x - 0.035, y, z), (x + 0.035, y, z)], r + 0.008, "brass" if sw != "steel" else "steel", 8, grad=(0.25, 1.0))
	for x in (-1.6, -0.55, 0.65, 1.7):
		k.rbox((x, 3.22, 0.016), (0.06, 0.30, 0.032), 0.005, "steel", 1, False, grad=(0.3, 0.95))
		k.rbox((x, 3.22, 0.096), (0.045, 0.28, 0.008), 0.003, "steel", 1, False, grad=(0.4, 0.95))
		for y in (3.085, 3.355):
			dome(k, (x, y, 0.1), 0.008, "brass", 5)
	# the junction box on the middle pipe
	k.rbox((0.0, 3.22, 0.062), (0.24, 0.12, 0.11), 0.01, "iron_green", 1, False, grad=(0.3, 1.0))
	k.rbox((0.0, 3.22, 0.12), (0.19, 0.085, 0.008), 0.003, "iron_green", 1, False, grad=(0.5, 1.0))
	for sx in (-1, 1):
		dome(k, (sx * 0.08, 3.22, 0.124), 0.007, "brass", 5)
	# a hand wheel on the lower pipe
	k.tube([(-1.0, 3.128, z), (-1.0, 3.128, 0.118)], 0.01, "brass", 6, grad=(0.3, 0.9))
	k.rbox((-1.0, 3.128, z), (0.07, 0.075, 0.07), 0.01, "brass", 1, False, grad=(0.25, 0.95))
	ring = [(-1.0 + 0.046 * math.cos(2 * math.pi * i / 10), 3.128 + 0.046 * math.sin(2 * math.pi * i / 10), 0.122) for i in range(11)]
	k.tube(ring, 0.008, "enamel_coral", 5, grad=(0.3, 1.0), caps=False)
	for a in (0, 60, 120):
		dx, dy = 0.046 * math.cos(math.radians(a)), 0.046 * math.sin(math.radians(a))
		k.tube([(-1.0 - dx, 3.128 - dy, 0.122), (-1.0 + dx, 3.128 + dy, 0.122)], 0.005, "enamel_coral", 4, grad=(0.3, 1.0), caps=False)
	return p


# --- The floor props ------------------------------------------------------------------------------

def drum(v: int) -> Piece:
	"""A steel drum with rolling hoops and a sunk lid with two bungs; a cream band and a label on its front."""
	p = Piece("drum")
	k = p.paint
	body = ("iron_green", "enamel_coral")[v]
	sides = 14
	prof = [(0.268, 0.0), (0.284, 0.012), (0.284, 0.034), (0.272, 0.046), (0.272, 0.285), (0.287, 0.298), (0.287, 0.318), (0.272, 0.331),
		(0.272, 0.569), (0.287, 0.582), (0.287, 0.602), (0.272, 0.615), (0.272, 0.854), (0.284, 0.866), (0.284, 0.9), (0.264, 0.9)]
	k.lathe(prof, body, sides, grad=(0.1, 1.0), cap_top=False)
	k.lathe([(0.264, 0.9), (0.258, 0.872), (0.0, 0.872)], body, sides, grad=(0.55, 0.8), cap_bottom=False, cap_top=False, soft=False)
	k.lathe([(0.2735, 0.365), (0.2735, 0.535)], "enamel_cream" if v == 0 else "amber", sides, grad=(0.3, 0.95), cap_bottom=False, cap_top=False)
	k.lathe([(0.045, 0.872), (0.045, 0.888), (0.03, 0.896), (0.0, 0.896)], "brass", 8, c=(0.13, 0.0, 0.1), grad=(0.4, 0.95), cap_bottom=False)
	k.lathe([(0.024, 0.872), (0.024, 0.886), (0.0, 0.89)], "brass", 6, c=(-0.15, 0.0, -0.08), grad=(0.4, 0.95), cap_bottom=False)
	face = 0.2735 * math.cos(math.pi / sides) + 0.0015
	p.picture("label_drum", -0.058, 0.385, 0.058, 0.515, face)
	return p


def water_cooler() -> Piece:
	"""A cream water cooler: a bottle upside down in a steel collar, two taps (coral hot, jade cold) over a
	drip tray, a slatted vent, a tube of paper cups on its side."""
	p = Piece("water_cooler")
	k = p.paint
	k.rbox((0.0, 0.03, 0.0), (0.30, 0.06, 0.30), 0.006, "rubber", 1, False, grad=(0.3, 0.9))
	k.rbox((0.0, 0.48, -0.01), (0.34, 0.86, 0.34), 0.03, "enamel_cream", 2, True, grad=(0.12, 1.0))
	k.rbox((0.0, 0.69, 0.158), (0.25, 0.24, 0.012), 0.004, "glass_dark", 1, False, grad=(0.3, 0.9))
	for x, sw in ((-0.055, "enamel_coral"), (0.055, "ceramic_jade")):
		k.tube([(x, 0.73, 0.16), (x, 0.73, 0.186)], 0.015, "steel", 6, grad=(0.3, 0.95))
		k.tube([(x, 0.73, 0.18), (x, 0.69, 0.18)], 0.009, "steel", 5, grad=(0.3, 0.95))
		k.rbox((x, 0.756, 0.18), (0.034, 0.03, 0.022), 0.006, sw, 1, True, grad=(0.4, 1.0))
	k.rbox((0.0, 0.565, 0.172), (0.23, 0.018, 0.054), 0.004, "steel", 1, False, grad=(0.3, 0.95))
	k.rbox((0.0, 0.575, 0.172), (0.19, 0.004, 0.036), 0.0, "rubber", grad=(0.4, 0.8))
	for i in range(4):
		k.rbox((0.0, 0.16 + i * 0.045, 0.1615), (0.2, 0.014, 0.006), 0.002, "rubber", 1, False, grad=(0.4, 0.9))
	k.lathe([(0.15, 0.905), (0.155, 0.92), (0.15, 0.94), (0.10, 0.955), (0.06, 0.955)], "steel", 12, c=(0.0, 0.0, -0.01), grad=(0.3, 0.95), cap_bottom=False,
		cap_top=False)
	k.lathe([(0.05, 0.94), (0.05, 0.975), (0.135, 1.03), (0.146, 1.06), (0.138, 1.085), (0.146, 1.11), (0.146, 1.27), (0.12, 1.335), (0.05, 1.35), (0.0, 1.35)],
		"glass_pale", 12, c=(0.0, 0.0, -0.01), grad=(0.1, 1.0), cap_bottom=False)
	# the paper cups
	k.tube([(0.176, 0.52, -0.02), (0.176, 0.84, -0.02)], 0.022, "glass_pale", 6, grad=(0.2, 1.0))
	k.lathe([(0.016, 0.47), (0.021, 0.52)], "enamel_cream", 6, c=(0.176, 0.0, -0.02), grad=(0.5, 1.0), cap_top=False)
	k.lathe([(0.0235, 0.84), (0.0235, 0.86), (0.0, 0.865)], "steel", 6, c=(0.176, 0.0, -0.02), grad=(0.4, 0.95), cap_bottom=False)
	return p


BUILDERS = {"poster": poster, "extinguisher": extinguisher, "switch_box": switch_box, "sconce": sconce, "picture": picture,
	"picture_tall": picture_tall, "conduit": conduit, "chart": chart, "drum": drum, "water_cooler": water_cooler}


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
		print("[hs-props-2] %-14s %-5s x %.3f..%.3f  y %.3f..%.3f  z %.3f..%.3f  %s" % (kind, key, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2],
			"fits" if inside else "OUTSIDE %s" % (BOXES[kind],)))
		ok = ok and inside
	return ok


def main() -> None:
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	preview = next((a.split("=", 1)[1] for a in argv if a.startswith("--preview=")), "")
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	atlas_path = TEX_DIR / "hs_props_paint.png"
	if not atlas_path.exists():
		raise SystemExit("missing %s: build_hs_public_props.py paints it" % atlas_path)
	atlas_image = bpy.data.images.load(str(atlas_path))
	art_image = hs_paint.save_png(bpy, "hs_wall_art", hs_wall_art.paint_sheet(), str(TEX_DIR / "hs_wall_art.png"))
	materials = {"paint": image_material("hs_props_paint", atlas_image), "art": image_material("hs_wall_art", art_image), "lamp": lamp_material()}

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
			print("[hs-props-2] %-16s %5d triangles" % (name, tris[name]))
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
	print("[hs-props-2] %d kinds (%d meshes with their variants), %d triangles -> %s" % (len(ORDER), len(objects), sum(tris.values()), GLB))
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
			obj.location = Vector((x, 0.0, 0.0))
		spots[name] = (x, (b[1] + b[4]) / 2.0, max(w, b[4] - b[1]))
		x += w / 2.0 + 0.25
	back_mesh = bpy.data.meshes.new("PreviewWall")
	back_mesh.from_pydata([(-1, 0.3, 0), (x + 1, 0.3, 0), (x + 1, 0.3, 3.6), (-1, 0.3, 3.6), (-1, -5, 0), (x + 1, -5, 0)], [], [(0, 1, 2, 3), (4, 5, 1, 0)])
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
	shoot(prefix + "_all_a.png", Vector((half * 0.5, 0.0, 1.7)), half * 1.15, (1920, 900), 6.0, 4.0)
	shoot(prefix + "_all_b.png", Vector((half * 1.5, 0.0, 1.7)), half * 1.15, (1920, 900), 6.0, 4.0)
	for name, (sx, sy, reach) in spots.items():
		if "_v" in name and not name.startswith(("picture", "poster", "chart")):
			continue
		shoot("%s_%s.png" % (prefix, name), Vector((sx, 0.0, sy)), min(reach, 1.6) * 2.4 + 0.5, (800, 800))


main()
