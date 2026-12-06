"""High Street's vault door set at the art bar (#763 the vault door, #764 its wheel
handles, #765 the combination dial, #766 the thermal lock), built in Blender 5.x,
headless:

    D:/blender/blender.exe -b --python tools/blender/build_hs_vault_door.py [-- --preview=PREFIX]

A High Street-only file: the other maps keep big_vault_door.glb. Everything is
authored in the GAME's space (+Y up, +Z the front: the gate hall's side), painted
from the public props' swatch atlas (hs_props_kit.py / hs_props_paint.png, which
this script only reads) plus one small picture of its own for what a swatch
can't say: the dial's numbered face, the VAULT plate, the hazard stripes, the
heat gauge and two labels.

Pieces (objects vault__<piece>__<key>; key "paint" = the atlas, "detail" = the
picture, "lamp" = a lens the game tints):
  leaf      the swinging door: a steel slab recessed in its surround, a jade plate,
            a round steel boss, a brass ring of bolts, strap hinges; on its back
            the inside release. Origin: the doorway's middle on the floor; it fills
            the collider (2.0 x 2.6 x 0.4, the hinge at +x) and no more.
  wheel     the door's five-spoke wheel, about its own hub (the game turns it).
  bolt_p/n  a locking bar for the +x / -x side, drawn shot home; its origin is
            1.28 m outside its middle line, where GBVaultDoor.face_bolts slide.
  surround  the fixed frame: cream marble jambs, a head with a brass arch and three lamp
            housings, a cornice, plinths, the hinge barrels, the handles' roses,
            and the wall plates and conduits of the dial and the thermal lock.
  handle    one of the two wheel handles (#764), about its axle, in a 0.3 m cube.
  dial      the combination dial (#765) in its 0.4 x 0.4 x 0.2 box.
  thermal   the thermal lock (#766), the drill's target, in its 0.5 x 0.6 x 0.25 box.
  lamp      a warning lamp's lens.

Writes:
  assets/models/high_street/hs_vault_door.glb     (geometry, normals, UVs; the game gives the materials)
  assets/textures/high_street/hs_vault_details.png (1024 x 512: the pictures on the left half; on the right each
                                                    one mirrored in place, for mirrored layouts)
  art/high_street/hs_vault_door.blend             (source)
With --preview=PREFIX it renders PREFIX_front.png, _angle.png, _back.png, _locks.png (Workbench, textured).
Triangles are printed on exit and recorded in docs/ASSET_MANIFEST.md.
"""
import math
import os
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import hs_paint  # noqa: E402
from hs_paint import Sheet, smooth, srgb  # noqa: E402
from hs_props_kit import B, Kit, rot  # noqa: E402

GLB = ROOT / "assets/models/high_street/hs_vault_door.glb"
BLEND = ROOT / "art/high_street/hs_vault_door.blend"
TEX_DIR = ROOT / "assets/textures/high_street"
TAG = "[hs-vault-door]"

# The colliders the pieces dress (game metres): the doorway, and each control's box about its centre.
GAP_W = 2.0
GAP_H = 2.6
DOOR_T = 0.4
WALL_T = 0.3
HUB_Y = 1.3  # the wheel's hub, and the boss's middle
BOLT_Y = 0.5  # the locking bars' lines, above and below the hub
BOLT_ORIGIN = 1.28  # GBVaultDoor slides face_bolts between x 1.28 (home) and 1.035 (drawn)
HANDLE_X = 1.2  # the wheel handles stand this far either side of the door's middle ...
HANDLE_Z = 0.4  # ... and this far in front of its plane (HSLayers.WHEELS)
LOCK_X = 2.2  # the dial (+x, the hinge's side) and the thermal lock (-x)
LOCK_Y = 1.2
BOXES = {"handle": (0.3, 0.3, 0.3), "dial": (0.4, 0.4, 0.2), "thermal": (0.5, 0.6, 0.25)}
# Where the surround's lamp lenses go (the game places `lamp` there), and on the two locks (about their centres).
LAMPS = [(-0.46, 2.985, 0.325), (0.0, 2.985, 0.325), (0.46, 2.985, 0.325)]
# ... and on the dial and the thermal lock, about their boxes' middles: (x, y, z, scale).
DIAL_LAMP = (0.0, 0.16, 0.0075, 0.7)
THERMAL_LAMP = (0.15, 0.17, 0.01, 0.9)

# The detail picture's regions (u0, v0, u1, v1) on its LEFT half, as fractions of that half.
R_DIAL = (0.0, 0.5, 0.5, 1.0)
R_PLATE = (0.5, 0.875, 1.0, 1.0)
R_HAZARD = (0.5, 0.75, 1.0, 0.85)
R_GAUGE = (0.5, 0.5, 0.75, 0.75)
R_HEAT = (0.75, 0.625, 1.0, 0.75)
R_PULL = (0.75, 0.5, 1.0, 0.625)

FONT = {
	"0": ("01110", "10001", "10011", "10101", "11001", "10001", "01110"),
	"1": ("00100", "01100", "00100", "00100", "00100", "00100", "01110"),
	"2": ("01110", "10001", "00001", "00110", "01000", "10000", "11111"),
	"3": ("11110", "00001", "00001", "01110", "00001", "00001", "11110"),
	"4": ("00010", "00110", "01010", "10010", "11111", "00010", "00010"),
	"5": ("11111", "10000", "11110", "00001", "00001", "10001", "01110"),
	"6": ("00110", "01000", "10000", "11110", "10001", "10001", "01110"),
	"7": ("11111", "00001", "00010", "00100", "01000", "01000", "01000"),
	"8": ("01110", "10001", "10001", "01110", "10001", "10001", "01110"),
	"9": ("01110", "10001", "10001", "01111", "00001", "00010", "01100"),
	"V": ("10001", "10001", "10001", "10001", "01010", "01010", "00100"),
	"A": ("00100", "01010", "10001", "10001", "11111", "10001", "10001"),
	"U": ("10001", "10001", "10001", "10001", "10001", "10001", "01110"),
	"L": ("10000", "10000", "10000", "10000", "10000", "10000", "11111"),
	"T": ("11111", "00100", "00100", "00100", "00100", "00100", "00100"),
	"H": ("10001", "10001", "10001", "11111", "10001", "10001", "10001"),
	"E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
	"P": ("11110", "10001", "10001", "11110", "10000", "10000", "10000"),
}


# --- The detail picture --------------------------------------------------------------------------------

def stamp(mask: np.ndarray, text: str, cx: float, cy: float, scale: int) -> None:
	"""Sets `text` (FONT) into a boolean mask (row 0 at the bottom), centred on pixel (cx, cy)."""
	w = len(text) * 6 * scale - scale
	x0 = int(round(cx - w / 2.0))
	y0 = int(round(cy - 3.5 * scale))
	for i, ch in enumerate(text):
		for r, row in enumerate(FONT[ch]):
			for c, bit in enumerate(row):
				if bit == "1":
					px = x0 + (i * 6 + c) * scale
					py = y0 + (6 - r) * scale
					mask[py:py + scale, px:px + scale] = True


def paint_details() -> np.ndarray:
	"""The left half's pictures (512 x 512), then the whole sheet: left | the same with each picture mirrored in place."""
	n = 512
	s = Sheet(1.0, 409, n, n, 1.0)
	u, v = s.X, s.Y
	px = lambda f: f * n  # noqa: E731
	s.img[:] = srgb("#3A332C")

	def region(r):
		return (u >= r[0]) & (u < r[2]) & (v >= r[1]) & (v < r[3])

	# the dial: a cream enamel face, a hundred ticks, a number every ten, a jade heart under the knob
	m = region(R_DIAL)
	cu, cv = (R_DIAL[0] + R_DIAL[2]) / 2, (R_DIAL[1] + R_DIAL[3]) / 2
	rad = np.hypot(u - cu, v - cv) / ((R_DIAL[2] - R_DIAL[0]) / 2)  # 0 at the middle, 1 at the region's edge
	ang = np.arctan2(u - cu, v - cv)  # 0 at twelve o'clock, clockwise
	s.fill(m, "#1B1A1A")
	face = m & (rad < 0.94)
	s.fill(face, s.painted("#EFE2BE", "#F7EDD2", blotch=0.2, amount=0.04, stroke=0.0))
	s.shade(np.where(face, 0.10 * smooth(0.2, 0.9, (v - R_DIAL[1]) / 0.5) - 0.16 * smooth(0.8, 0.94, rad), 0.0))
	turn = np.mod(ang / (2 * math.pi), 1.0)
	for count, r0, width in ((100, 0.84, 0.10), (20, 0.78, 0.16), (10, 0.74, 0.22)):
		near = np.abs(np.mod(turn * count + 0.5, 1.0) - 0.5) / count * 2 * math.pi * rad  # arc distance to the nearest tick
		s.fill(face & (rad > r0) & (rad < 0.93) & (near < 0.011 * (1.0 + width * 3)), "#1B1A1A")
	digits = np.zeros((n, n), bool)
	for k in range(10):
		a = 2 * math.pi * k / 10
		stamp(digits, str(k * 10), px(cu) + math.sin(a) * 0.585 * px(0.25), px(cv) + math.cos(a) * 0.585 * px(0.25), 2)
	s.fill(digits & face, "#12362C")
	s.fill(m & (rad < 0.36), s.painted("#1F8A6E", "#2CA383", blotch=0.1, amount=0.05, stroke=0.0))
	s.fill(m & (np.abs(rad - 0.38) < 0.025), "#D9A441")

	# the VAULT plate: jade enamel, raised brass letters, a brass rule round it
	m = region(R_PLATE)
	lu = (u - R_PLATE[0]) / (R_PLATE[2] - R_PLATE[0])
	lv = (v - R_PLATE[1]) / (R_PLATE[3] - R_PLATE[1])
	s.fill(m, s.painted("#17483C", "#1F5A4A", blotch=0.15, amount=0.05, stroke=0.03))
	edge = np.minimum(np.minimum(lu, 1 - lu) * 4.0, np.minimum(lv, 1 - lv))
	s.fill(m & (edge > 0.09) & (edge < 0.17), "#D9A441")
	text = np.zeros((n, n), bool)
	stamp(text, "VAULT", px((R_PLATE[0] + R_PLATE[2]) / 2), px((R_PLATE[1] + R_PLATE[3]) / 2), 5)
	shadow = np.roll(np.roll(text, -2, axis=0), 2, axis=1)
	s.fill(shadow & m, "#0C2A22")
	s.fill(text & m, "#F0C866")
	s.shade(np.where(text & m, 0.45 * smooth(0.45, 0.75, lv) - 0.2 * smooth(0.5, 0.2, lv), 0.0))

	# the hazard stripes: amber and black, leaning
	m = region(R_HAZARD)
	lean = np.mod((u + (v - R_HAZARD[1]) * 1.0) * 16.0, 1.0)
	s.fill(m, s.painted("#F2B233", "#F8C650", blotch=0.1, amount=0.05, stroke=0.0))
	s.fill(m & (lean < 0.5), "#1E1C1C")
	s.shade(np.where(m, 0.16 * smooth(0.6, 1.0, (v - R_HAZARD[1]) / (R_HAZARD[3] - R_HAZARD[1])), 0.0))

	# the heat gauge: a cream arc, green to amber to red, its needle well into the red
	m = region(R_GAUGE)
	gu, gv = (R_GAUGE[0] + R_GAUGE[2]) / 2, R_GAUGE[1] + (R_GAUGE[3] - R_GAUGE[1]) * 0.36
	gr = np.hypot(u - gu, v - gv) / ((R_GAUGE[2] - R_GAUGE[0]) / 2)
	ga = np.degrees(np.arctan2(u - gu, v - gv))  # 0 up, positive to the right
	s.fill(m, "#1B1A1A")
	s.fill(m & (np.hypot(u - gu, v - (R_GAUGE[1] + R_GAUGE[3]) / 2) / ((R_GAUGE[2] - R_GAUGE[0]) / 2) < 0.93), "#EFE2BE")
	arc = m & (gr > 0.62) & (gr < 0.86) & (np.abs(ga) < 112)
	s.fill(arc & (ga < -30), "#2CA383")
	s.fill(arc & (ga >= -30) & (ga < 40), "#F2B233")
	s.fill(arc & (ga >= 40), "#D2402C")
	for k in range(9):
		t = -112 + 28 * k
		s.fill(m & (gr > 0.5) & (gr < 0.62) & (np.abs(ga - t) < 2.6), "#1B1A1A")
	needle = m & (gr < 0.8) & (np.abs(np.radians(ga - 72) * gr) < 0.035) & (np.abs(ga - 72) < 60)
	s.fill(needle, "#1B1A1A")
	s.fill(m & (gr < 0.13), "#D9A441")

	# the labels: HEAT on coral (the drill's target), PULL on cream (the inside release)
	for r, word, ground, alt, ink in ((R_HEAT, "HEAT", "#D2503C", "#E0654C", "#FFF0C8"), (R_PULL, "PULL", "#EFE2BE", "#F7EDD2", "#B23A2C")):
		m = region(r)
		s.fill(m, s.painted(ground, alt, blotch=0.1, amount=0.05, stroke=0.0))
		text = np.zeros((n, n), bool)
		stamp(text, word, px((r[0] + r[2]) / 2), px((r[1] + r[3]) / 2), 4)
		s.fill(text & m, ink)

	left = s.to_bytes()
	right = left.copy()
	for r in (R_DIAL, R_PLATE, R_HAZARD, R_GAUGE, R_HEAT, R_PULL):  # each picture mirrored where it lies
		x0, x1, y0, y1 = int(round(px(r[0]))), int(round(px(r[2]))), int(round(px(r[1]))), int(round(px(r[3])))
		right[y0:y1, x0:x1] = left[y0:y1, x0:x1][:, ::-1]
	return np.concatenate([left, right], axis=1)


def duv(r, fu: float, fv: float) -> tuple:
	"""A point of a detail region as the whole sheet's UV (the left half; a mirrored layout reads u + 0.5)."""
	return ((r[0] + (r[2] - r[0]) * fu) * 0.5, r[1] + (r[3] - r[1]) * fv)


# --- Mesh helpers (on hs_props_kit.Kit) --------------------------------------------------------------------

FRONT = rot("x", 90)  # a lathe's up turned to the piece's front (+z)
BACK = rot("x", -90)


def disc(k: Kit, c, r: float, depth: float, sw: str, sides: int = 20, bevel: float = 0.012, back: bool = False, grad=(0.2, 1.0)) -> None:
	"""A coin on a face looking +z (or -z): radius r, `depth` proud of c, its rim chamfered."""
	k.lathe([(r, 0.0), (r, depth - bevel), (r - bevel, depth), (0.0, depth)], sw, sides, c=c, xf=BACK if back else FRONT, grad=grad,
		cap_bottom=False, soft=False)


def ring(k: Kit, c, r0: float, r1: float, depth: float, sw: str, sides: int = 20, back: bool = False, grad=(0.25, 0.95)) -> None:
	"""A half-round ring on a face looking +z: from radius r0 to r1, `depth` proud at its crown."""
	mid = (r0 + r1) / 2
	q = (r1 - r0) / 4
	k.lathe([(r0, 0.0), (r0 + q * 0.5, depth * 0.75), (mid, depth), (r1 - q * 0.5, depth * 0.75), (r1, 0.0)], sw, sides, c=c,
		xf=BACK if back else FRONT, grad=grad, cap_bottom=False, cap_top=False)


def dome(k: Kit, c, r: float, sw: str = "brass", sides: int = 5, back: bool = False, h: float = 0.6) -> None:
	"""A rivet or a bolt head on a face looking +z."""
	k.lathe([(r, 0.0), (r * 0.8, r * h * 0.7), (0.0, r * h)], sw, sides, c=c, xf=BACK if back else FRONT, grad=(0.5, 0.92), cap_bottom=False)


def torus(k: Kit, c, big: float, small: float, sw: str, sides: int = 18, around: int = 6, grad=(0.2, 0.95)) -> None:
	"""A wheel's rim about the z axis through c."""
	prof = [(big + small * math.cos(2 * math.pi * i / around + math.pi), small * math.sin(2 * math.pi * i / around + math.pi))
		for i in range(around + 1)]
	k.lathe(prof, sw, sides, c=c, xf=FRONT, grad=grad, cap_bottom=False, cap_top=False)


def fan(k: Kit, c, r: float, region, sides: int = 20) -> None:
	"""A flat disc facing +z that shows a round picture (a detail region's inscribed circle)."""
	for i in range(sides):
		a0 = 2 * math.pi * i / sides
		a1 = 2 * math.pi * (i + 1) / sides
		pts = [c, (c[0] + r * math.cos(a0), c[1] + r * math.sin(a0), c[2]), (c[0] + r * math.cos(a1), c[1] + r * math.sin(a1), c[2])]
		uvs = [duv(region, 0.5, 0.5), duv(region, 0.5 + 0.5 * math.cos(a0), 0.5 + 0.5 * math.sin(a0)),
			duv(region, 0.5 + 0.5 * math.cos(a1), 0.5 + 0.5 * math.sin(a1))]
		f = k.bm.faces.new([k.bm.verts.new(B(p)) for p in pts])
		f.smooth = False
		for loop, uv in zip(f.loops, uvs):
			loop[k.uv].uv = uv


def card(k: Kit, x0: float, x1: float, y0: float, y1: float, z: float, region, back: bool = False, tile: float = 1.0) -> None:
	"""A flat picture facing +z (or -z, read from behind the door) between x0..x1 and y0..y1."""
	uvs = [duv(region, 0.0, 0.0), duv(region, tile, 0.0), duv(region, tile, 1.0), duv(region, 0.0, 1.0)]
	if back:
		k.quad((x1, y0, z), (x0, y0, z), (x0, y1, z), (x1, y1, z), uvs)
	else:
		k.quad((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z), uvs)


# --- The pieces --------------------------------------------------------------------------------------------

def leaf() -> tuple:
	"""The door: its slab is the back half of the collider (it sits deep in the surround and swings clear of
	the hinge's jamb); the boss and what stands on it reach the collider's front."""
	k = Kit("leaf")
	d = Kit("leaf_detail")
	half = GAP_W / 2 - 0.03
	k.rbox((0, GAP_H / 2, -0.1), (half * 2, GAP_H - 0.04, 0.2), 0.025, "steel", 1, False, grad=(0.25, 0.9))
	# the jade plate, in a brass rule
	k.rbox((0, 1.3, 0.008), (1.74, 2.34, 0.03), 0.012, "brass", 1, False, grad=(0.25, 0.95))
	k.rbox((0, 1.3, 0.018), (1.62, 2.22, 0.03), 0.012, "iron_green", 1, False, grad=(0.2, 1.0))
	# rivets down both stiles and along the rails
	for sx in (-1, 1):
		for i in range(8):
			dome(k, (sx * 0.915, 0.2 + i * 0.314, 0.0), 0.026)
	for y in (0.075, 2.525):
		for i in range(7):
			dome(k, (-0.72 + i * 0.24, y, 0.0), 0.026)
	# the round boss: steel, a brass ring of twelve bolts, a jade dish under the wheel
	disc(k, (0, HUB_Y, 0.03), 0.86, 0.045, "steel", 24, 0.02, grad=(0.3, 1.0))
	ring(k, (0, HUB_Y, 0.075), 0.60, 0.70, 0.03, "brass", 24)
	for i in range(12):
		a = 2 * math.pi * (i + 0.5) / 12
		dome(k, (0.775 * math.cos(a), HUB_Y + 0.775 * math.sin(a), 0.075), 0.036, "brass", 6)
	disc(k, (0, HUB_Y, 0.075), 0.585, 0.008, "ceramic_jade", 20, 0.004, grad=(0.15, 0.95))
	disc(k, (0, HUB_Y, 0.083), 0.15, 0.03, "steel", 14, 0.01)
	# the bars' keeps: two a bar, clear of the hinge's jamb when the door stands open
	for sx in (-1, 1):
		for sy in (-1, 1):
			for x in (0.36, 0.69):
				k.rbox((sx * x, HUB_Y + sy * BOLT_Y, 0.118), (0.085, 0.16, 0.09), 0.014, "brass", 1, False, grad=(0.3, 0.95))
	# the strap hinges (the barrels are the surround's)
	for y in (0.48, 1.3, 2.12):
		k.rbox((0.80, y, 0.03), (0.34, 0.09, 0.03), 0.008, "steel", 1, False, grad=(0.3, 0.9))
		dome(k, (0.70, y, 0.045), 0.02)
		dome(k, (0.88, y, 0.045), 0.02)
	card(d, -0.72, 0.72, 0.22, 0.34, 0.0345, R_HAZARD, tile=1.0)
	# the back: a rule, a cross brace, the inside release (a coral lever: it's used)
	k.rbox((0, 1.3, -0.207), (1.7, 2.3, 0.02), 0.008, "iron_green", 1, False, grad=(0.2, 0.95))
	for y in (0.55, 2.05):
		k.rbox((0, y, -0.216), (1.56, 0.12, 0.022), 0.008, "steel", 1, False, grad=(0.3, 0.9))
	disc(k, (0, HUB_Y, -0.215), 0.34, 0.02, "steel", 16, 0.008, back=True)
	ring(k, (0, HUB_Y, -0.235), 0.22, 0.29, 0.02, "brass", 16, back=True)
	k.rbox((0, HUB_Y - 0.02, -0.25), (0.075, 0.42, 0.036), 0.014, "enamel_coral", 1, True, grad=(0.3, 1.0))
	k.lathe([(0.0, -0.045), (0.04, -0.03), (0.045, 0.0), (0.04, 0.03), (0.0, 0.045)], "enamel_coral", 8, c=(0, HUB_Y - 0.24, -0.253), grad=(0.3, 1.0))
	for sx in (-1, 1):
		for sy in (-1, 1):
			dome(k, (sx * 0.78, 1.3 + sy * 1.08, -0.217), 0.026, back=True)
	card(d, -0.21, 0.21, 1.72, 1.93, -0.2185, R_PULL, back=True)
	return k, d


def wheel() -> Kit:
	"""The five-spoke wheel, about its hub (origin), its face looking +z; it stands 0.03 to 0.115 proud of the boss."""
	k = Kit("wheel")
	k.lathe([(0.07, 0.0), (0.07, 0.035), (0.12, 0.05), (0.12, 0.085), (0.085, 0.108), (0.0, 0.115)], "brass", 12, xf=FRONT, grad=(0.3, 0.95),
		cap_bottom=False)
	torus(k, (0, 0, 0.068), 0.33, 0.036, "brass", 16, 6)
	for i in range(5):
		a = 2 * math.pi * i / 5 + math.pi / 2
		dx, dy = math.cos(a), math.sin(a)
		k.tube([(dx * 0.10, dy * 0.10, 0.068), (dx * 0.32, dy * 0.32, 0.068)], 0.026, "steel", 6, grad=(0.3, 0.95), caps=False)
		k.lathe([(0.0, -0.045), (0.034, -0.032), (0.045, 0.0), (0.034, 0.032), (0.0, 0.045)], "brass", 6, c=(dx * 0.40, dy * 0.40, 0.068),
			xf=FRONT, grad=(0.35, 0.95))
	return k


def bolt(sign: int) -> Kit:
	"""A locking bar for the side `sign`, shot home into the jamb; drawn, it slides 0.245 m toward the hub."""
	k = Kit("bolt_p" if sign > 0 else "bolt_n")
	off = -sign * BOLT_ORIGIN
	k.rbox((sign * 0.69 + off, 0.0, 0.128), (0.58, 0.075, 0.042), 0.012, "steel", 1, False, grad=(0.3, 0.95), y_range=(-0.06, 0.06))
	k.rbox((sign * 0.43 + off, 0.0, 0.133), (0.07, 0.105, 0.05), 0.012, "brass", 1, False, grad=(0.3, 0.95), y_range=(-0.06, 0.06))
	return k


def surround() -> tuple:
	"""The fixed frame, both faces of the wall: the gate hall's is the show, the vault's a plain band."""
	k = Kit("surround")
	d = Kit("surround_detail")
	inner = GAP_W / 2 - 0.012
	outer = 1.52
	front = WALL_T / 2 + 0.15  # the jambs' face on the gate hall's side
	rear = -WALL_T / 2 - 0.06
	depth = front - rear
	zc = (front + rear) / 2
	head_y0 = GAP_H - 0.012
	head_y1 = 3.3
	for sx in (-1, 1):
		k.rbox((sx * (inner + outer) / 2, head_y0 / 2, zc), (outer - inner, head_y0, depth), 0.03, "marble_cream", 1, False, grad=(0.12, 0.95))
		# a plinth, a jade panel in a brass rule, and the handle's rose
		k.rbox((sx * 1.265, 0.17, zc), (0.58, 0.34, depth + 0.07), 0.03, "iron_green", 1, False, grad=(0.1, 0.8))
		k.rbox((sx * 1.265, 1.50, front + 0.004), (0.34, 2.0, 0.024), 0.01, "brass", 1, False, grad=(0.2, 0.95))
		k.rbox((sx * 1.265, 1.50, front + 0.012), (0.26, 1.92, 0.024), 0.01, "iron_green", 1, False, grad=(0.2, 1.0))
		disc(k, (sx * HANDLE_X, HUB_Y, front + 0.024), 0.17, 0.028, "brass", 16, 0.012)
		for y in (0.62, 2.38):
			dome(k, (sx * 1.265, y, front + 0.036), 0.03)
		# the vault's side: a brass rule down the band
		k.rbox((sx * 1.265, 1.42, rear - 0.004), (0.2, 2.2, 0.02), 0.008, "brass", 1, False, grad=(0.2, 0.95))
	# the head: a beam, a brass arch over the plate, three lamp housings, a keystone, a cornice
	k.rbox((0, (head_y0 + head_y1) / 2, zc), (outer * 2, head_y1 - head_y0, depth), 0.03, "marble_cream", 1, False, grad=(0.3, 1.0))
	k.rbox((0, head_y1 + 0.06, zc + 0.02), (outer * 2 + 0.16, 0.12, depth + 0.12), 0.03, "brass", 1, False, grad=(0.3, 0.95))
	k.rbox((0, head_y0 + 0.035, front + 0.01), (GAP_W + 0.5, 0.07, 0.04), 0.014, "brass", 1, False, grad=(0.3, 0.95))
	arch = []
	for i in range(11):
		a = math.pi * i / 10
		arch.append((-1.12 * math.cos(a), 2.70 + 0.50 * math.sin(a), front + 0.012))
	k.tube(arch, 0.034, "brass", 6, grad=(0.3, 0.95), along=False)
	k.rbox((0, 2.80, front + 0.01), (0.98, 0.25, 0.03), 0.012, "brass", 1, False, grad=(0.3, 0.95))
	card(d, -0.45, 0.45, 2.70, 2.90, front + 0.0265, R_PLATE)
	for at in LAMPS:
		ring(k, (at[0], at[1], front), 0.045, 0.085, at[2] - front + 0.012, "brass", 10)
	k.rbox((0, 3.2, front + 0.015), (0.2, 0.22, 0.06), 0.02, "brass", 1, False, grad=(0.3, 0.95))
	for sx in (-1, 1):
		for x in (0.9, 1.3):
			dome(k, (sx * x, 3.12, front), 0.03)
	k.rbox((0, 2.95, rear - 0.004), (2.4, 0.2, 0.02), 0.008, "brass", 1, False, grad=(0.2, 0.95))
	# the hinge barrels, on the swing's axis
	for y in (0.48, 1.3, 2.12):
		k.lathe([(0.0, -0.17), (0.04, -0.155), (0.048, -0.1), (0.048, 0.1), (0.04, 0.155), (0.0, 0.17)], "brass", 6, c=(GAP_W / 2 - 0.03, y, 0.0),
			grad=(0.25, 0.95))
	# the locks' wall plates and their conduits to the frame
	wall = WALL_T / 2
	for sx, w, h in ((1, 0.56, 0.60), (-1, 0.66, 0.80)):
		k.rbox((sx * LOCK_X, LOCK_Y, wall + 0.012), (w, h, 0.03), 0.012, "steel", 1, False, grad=(0.2, 0.95))
		for cx in (-1, 1):
			for cy in (-1, 1):
				dome(k, (sx * LOCK_X + cx * (w / 2 - 0.045), LOCK_Y + cy * (h / 2 - 0.045), wall + 0.027), 0.02)
		y = LOCK_Y + 0.14
		k.tube([(sx * outer, y, wall + 0.05), (sx * (LOCK_X - w / 2 + 0.02), y, wall + 0.05)], 0.032, "brass", 6, grad=(0.25, 0.95), caps=False)
		for x in (outer + 0.03, LOCK_X - w / 2):
			k.tube([(sx * (x - 0.03), y, wall + 0.05), (sx * (x + 0.03), y, wall + 0.05)], 0.046, "steel", 6, grad=(0.25, 0.95))
	return k, d


def handle() -> Kit:
	"""A wheel handle about its axle (origin: the cube's middle): a rose-mounted four-spoke handwheel and a coral crank knob."""
	k = Kit("handle")
	k.lathe([(0.045, -0.10), (0.045, 0.03), (0.06, 0.04), (0.06, 0.075), (0.04, 0.09), (0.0, 0.092)], "steel", 10, xf=FRONT, grad=(0.3, 0.95),
		cap_bottom=False)
	torus(k, (0, 0, 0.055), 0.118, 0.026, "brass", 14, 6)
	for i in range(4):
		a = math.pi / 2 * i + math.pi / 4
		dx, dy = math.cos(a), math.sin(a)
		k.tube([(dx * 0.05, dy * 0.05, 0.055), (dx * 0.115, dy * 0.115, 0.055)], 0.02, "steel", 6, grad=(0.3, 0.95), caps=False)
	k.tube([(0.118, 0.0, 0.06), (0.118, 0.0, 0.105)], 0.016, "steel", 6, grad=(0.3, 0.9), caps=False)
	k.lathe([(0.0, 0.0), (0.03, 0.008), (0.032, 0.03), (0.022, 0.044), (0.0, 0.046)], "enamel_coral", 8, c=(0.118, 0.0, 0.102), xf=FRONT,
		grad=(0.35, 1.0))
	return k


def dial() -> tuple:
	"""The combination dial about its box's middle: a brass case, a black bezel, the numbered face, a knurled jade-capped knob,
	a pointer at twelve."""
	k = Kit("dial")
	d = Kit("dial_detail")
	k.rbox((0, 0, -0.045), (0.39, 0.39, 0.105), 0.03, "brass", 1, False, grad=(0.25, 0.95))
	disc(k, (0, -0.035, 0.0075), 0.16, 0.03, "rubber", 20, 0.012, grad=(0.3, 1.0))
	fan(d, (0, -0.035, 0.039), 0.147, R_DIAL, 20)
	k.lathe([(0.062, 0.0), (0.062, 0.03), (0.05, 0.036), (0.05, 0.056), (0.0, 0.06)], "brass", 12, c=(0, -0.035, 0.039), xf=FRONT, grad=(0.3, 0.95),
		cap_bottom=False)
	disc(k, (0, -0.035, 0.097), 0.034, 0.003, "ceramic_jade", 10, 0.001)
	k.rbox((0, 0.108, 0.042), (0.03, 0.04, 0.02), 0.006, "enamel_coral", 1, False, grad=(0.4, 1.0))
	for sx in (-1, 1):
		for sy in (-1, 1):
			dome(k, (sx * 0.16, sy * 0.16, 0.0075), 0.016, "steel")
	return k, d


def thermal() -> tuple:
	"""The thermal lock about its box's middle: a steel case, cooling fins, the drill's target (a coral plug in a brass
	collar), the heat gauge, a HEAT label over hazard stripes."""
	k = Kit("thermal")
	d = Kit("thermal_detail")
	k.rbox((0, 0, -0.06), (0.49, 0.59, 0.125), 0.03, "steel", 1, False, grad=(0.2, 0.95))
	k.rbox((0, 0, 0.004), (0.43, 0.53, 0.012), 0.004, "rubber", 1, False, grad=(0.3, 1.0))
	for i in range(4):
		k.rbox((-0.07, 0.225 - i * 0.042, 0.03), (0.27, 0.024, 0.06), 0.008, "steel", 1, False, grad=(0.3, 0.95), y_range=(0.05, 0.25))
	ring(k, (-0.085, -0.045, 0.01), 0.075, 0.118, 0.05, "brass", 16)
	k.lathe([(0.075, 0.0), (0.075, 0.03), (0.05, 0.05), (0.0, 0.056)], "enamel_coral", 12, c=(-0.085, -0.045, 0.01), xf=FRONT, grad=(0.3, 1.0),
		cap_bottom=False)
	disc(k, (0.135, -0.045, 0.01), 0.08, 0.02, "brass", 14, 0.008)
	fan(d, (0.135, -0.045, 0.031), 0.066, R_GAUGE, 14)
	card(d, -0.2, 0.0, -0.245, -0.165, 0.0105, R_HEAT)
	card(d, 0.01, 0.2, -0.245, -0.165, 0.0105, R_HAZARD, tile=0.22)
	for sx in (-1, 1):
		for sy in (-1, 1):
			dome(k, (sx * 0.215, sy * 0.265, 0.0025), 0.018, "brass")
	return k, d


def lamp() -> Kit:
	"""A warning lamp's lens, a low dome looking +z (the game gives it its light)."""
	k = Kit("lamp")
	k.lathe([(0.05, 0.0), (0.046, 0.022), (0.03, 0.04), (0.0, 0.048)], "enamel_cream", 8, xf=FRONT, grad=(0.5, 1.0), cap_bottom=False)
	return k


# --- Build ---------------------------------------------------------------------------------------------------

def image_material(name: str, image) -> bpy.types.Material:
	mat = bpy.data.materials.new(name)
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Roughness"].default_value = 0.5
	tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
	tex.image = image
	mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	return mat


def check(k: Kit, lo_ok, hi_ok) -> None:
	lo, hi = k.bounds()
	tol = 0.002
	ok = all(lo[i] >= lo_ok[i] - tol and hi[i] <= hi_ok[i] + tol for i in range(3))
	print("%s %-16s x %.3f..%.3f  y %.3f..%.3f  z %.3f..%.3f  %s" % (TAG, k.name, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2],
		"fits" if ok else "OUTSIDE %s..%s" % (lo_ok, hi_ok)))
	if not ok:
		raise SystemExit("%s leaves its box" % k.name)


def main() -> None:
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	preview = next((a.split("=", 1)[1] for a in argv if a.startswith("--preview=")), "")
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	TEX_DIR.mkdir(parents=True, exist_ok=True)
	atlas_image = bpy.data.images.load(str(TEX_DIR / "hs_props_paint.png"))  # build_hs_public_props.py paints it
	detail_image = hs_paint.save_png(bpy, "hs_vault_details", paint_details(), str(TEX_DIR / "hs_vault_details.png"))
	mats = {"paint": image_material("hs_props_paint", atlas_image), "detail": image_material("hs_vault_details", detail_image),
		"lamp": bpy.data.materials.new("hs_vault_lamp")}
	mats["lamp"].diffuse_color = (1.0, 0.62, 0.25, 1.0)

	leaf_k, leaf_d = leaf()
	surround_k, surround_d = surround()
	dial_k, dial_d = dial()
	thermal_k, thermal_d = thermal()
	pieces = [("leaf", "paint", leaf_k), ("leaf", "detail", leaf_d), ("wheel", "paint", wheel()), ("bolt_p", "paint", bolt(1)),
		("bolt_n", "paint", bolt(-1)), ("surround", "paint", surround_k), ("surround", "detail", surround_d), ("handle", "paint", handle()),
		("dial", "paint", dial_k), ("dial", "detail", dial_d), ("thermal", "paint", thermal_k), ("thermal", "detail", thermal_d),
		("lamp", "lamp", lamp())]
	hw, hd = GAP_W / 2, DOOR_T / 2
	for piece, _key, k in pieces:
		if piece == "leaf":
			check(k, (-hw, 0.0, -hd - 0.1), (hw, GAP_H, hd))  # the release lever stands up to 10 cm off the back, into the vault
		elif piece == "wheel":
			check(k, (-0.46, -0.46, 0.0), (0.46, 0.46, hd - 0.083))  # on the boss's dish, 0.083 proud of the door's plane
		elif piece in ("bolt_p", "bolt_n"):
			sign = 1 if piece == "bolt_p" else -1
			lo, hi = k.bounds()
			reach = max(abs(lo[0] + sign * BOLT_ORIGIN), abs(hi[0] + sign * BOLT_ORIGIN))
			print("%s %-16s reaches x %.3f shot home" % (TAG, k.name, reach))
			if reach > hw - 0.012 or hi[2] > hd:
				raise SystemExit("%s leaves the doorway" % k.name)
		elif piece == "surround":
			# nothing of it in the doorway (the hinge barrels' half apart), or the route check's capsule would see a liar
			clear = min((abs(v.co.x) for v in k.bm.verts if v.co.z < GAP_H - 0.02 and abs(v.co.y) < WALL_T / 2 + 0.2), default=hw)
			print("%s %-16s leaves %.3f m of the %.1f m doorway clear" % (TAG, k.name, clear * 2, GAP_W))
			if clear < hw - 0.085:
				raise SystemExit("the surround stands in the doorway")
		elif piece in BOXES:
			b = BOXES[piece]
			check(k, (-b[0] / 2, -b[1] / 2, -b[2] / 2), (b[0] / 2, b[1] / 2, b[2] / 2))
	tris = {}
	objects = {}
	for piece, key, k in pieces:
		name = "vault__%s__%s" % (piece, key)
		mesh = k.to_mesh(bpy, name, mats[key])
		obj = bpy.data.objects.new(name, mesh)
		scene.collection.objects.link(obj)
		objects[name] = obj
		tris[piece] = tris.get(piece, 0) + len(mesh.polygons)
	for piece, n in tris.items():
		print("%s %-10s %5d triangles" % (TAG, piece, n))
	door = tris["leaf"] + tris["wheel"] + 2 * (tris["bolt_p"] + tris["bolt_n"]) + tris["surround"] + 3 * tris["lamp"]
	print("%s the door as placed (leaf, wheel, four bars, surround, three lamps): %d triangles" % (TAG, door))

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
	print("%s %d objects, %d triangles -> %s" % (TAG, len(objects), sum(tris.values()), GLB))
	if preview:
		render_previews(scene, objects, preview)


def render_previews(scene, objects: dict, prefix: str) -> None:
	"""Workbench stills (textured, studio light) of the set assembled as the game places it, against a blue wall."""
	def put(name: str, at, copy: bool = False):
		obj = objects[name]
		if copy:
			obj = bpy.data.objects.new(name + "_copy", obj.data)
			scene.collection.objects.link(obj)
		obj.location = B(at)
		return obj

	put("vault__wheel__paint", (0, HUB_Y, 0.083))
	for sign, name in ((1, "vault__bolt_p__paint"), (-1, "vault__bolt_n__paint")):
		put(name, (sign * BOLT_ORIGIN, HUB_Y + BOLT_Y, 0))
		put(name, (sign * BOLT_ORIGIN, HUB_Y - BOLT_Y, 0), True)
	put("vault__handle__paint", (HANDLE_X, HUB_Y, HANDLE_Z))
	put("vault__handle__paint", (-HANDLE_X, HUB_Y, HANDLE_Z), True)
	for key in ("paint", "detail"):
		put("vault__dial__" + key, (LOCK_X, LOCK_Y, 0.25))
		put("vault__thermal__" + key, (-LOCK_X, LOCK_Y, 0.25))
	lamps = [(at[0], at[1], at[2], 1.0) for at in LAMPS]
	lamps.append((LOCK_X + DIAL_LAMP[0], LOCK_Y + DIAL_LAMP[1], 0.25 + DIAL_LAMP[2], DIAL_LAMP[3]))
	lamps.append((-LOCK_X + THERMAL_LAMP[0], LOCK_Y + THERMAL_LAMP[1], 0.25 + THERMAL_LAMP[2], THERMAL_LAMP[3]))
	for i, at in enumerate(lamps):
		lens = put("vault__lamp__lamp", at[:3], i > 0)
		lens.scale = (at[3], at[3], at[3])
	wall_mesh = bpy.data.meshes.new("PreviewWall")
	pts = []
	faces = []
	for x0, x1, y0, y1 in ((-5, -1, 0, 3.5), (1, 5, 0, 3.5), (-1, 1, 2.6, 3.5)):
		for z in (0.15, -0.15):
			i = len(pts)
			pts += [B((x0, y0, z)), B((x1, y0, z)), B((x1, y1, z)), B((x0, y1, z))]
			faces.append((i, i + 1, i + 2, i + 3) if z > 0 else (i + 3, i + 2, i + 1, i))
	i = len(pts)
	pts += [B((-5, 0, 4)), B((5, 0, 4)), B((5, 0, -4)), B((-5, 0, -4))]
	faces.append((i, i + 1, i + 2, i + 3))
	wall_mesh.from_pydata(pts, [], faces)
	wall_mat = bpy.data.materials.new("PreviewWall")
	wall_mat.diffuse_color = (0.05, 0.16, 0.36, 1.0)
	wall_mesh.materials.append(wall_mat)
	scene.collection.objects.link(bpy.data.objects.new("PreviewWall", wall_mesh))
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
	scene.world = scene.world or bpy.data.worlds.new("PreviewWorld")
	scene.world.color = (0.1, 0.12, 0.16)

	def shoot(name: str, eye, target, res=(1280, 800), lens: float = 35.0) -> None:
		cam_obj.location = B(eye)
		look = (B(target) - cam_obj.location).normalized()
		cam_obj.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
		cam.lens = lens
		scene.render.resolution_x, scene.render.resolution_y = res
		scene.render.filepath = "%s_%s.png" % (prefix, name)
		bpy.ops.render.render(write_still=True)

	shoot("front", (0, 1.6, 5.2), (0, 1.55, 0))
	shoot("angle", (2.6, 1.7, 3.2), (-0.2, 1.4, 0))
	shoot("back", (0.6, 1.6, -4.0), (0, 1.4, 0))
	shoot("locks", (1.75, 1.35, 1.5), (1.75, 1.25, 0), (1280, 640), 40.0)
	shoot("thermal", (-2.0, 1.3, 1.0), (-2.15, 1.2, 0), (900, 900), 40.0)
	shoot("dial", (2.0, 1.3, 1.0), (2.15, 1.2, 0), (900, 900), 40.0)


main()
