"""High Street's most-seen public-room props at the art bar (#707 lounge set,
#708 tall palm, #709 café table set, #710 leather armchair, #711 display plinth,
#712 marble bust, #713 vending machine, #717 umbrella stand), built in Blender
5.x, headless:

    D:/blender/blender.exe -b --python tools/blender/build_hs_public_props.py [-- --preview=PREFIX]

Each replaces the flat-box stand-in of the same kind in hs_dressing_kit.glb
(build_hs_dressing_kit.py keeps building those; HSDressing prefers this file's).
Same kind names, footprints and origins: the origin on the floor in the
footprint's middle, +z the front, so HSDressing's placements and colliders don't
move. Every piece stays inside its footprint box (checked on exit).

One mesh per kind, kit__<kind>__paint, all on ONE painted swatch atlas
(hs_props_kit.py: bevelled, chunky solids whose UVs carry a painted gradient),
plus kit__vending__glow: the vending machine's lit front, on its own picture.

Writes:
  assets/models/high_street/hs_public_props.glb    (geometry, normals, UVs; the game gives the materials)
  assets/textures/high_street/hs_props_paint.png   (the swatch atlas, 1024 x 1024)
  assets/textures/high_street/hs_props_paint_orm.png (roughness in G, metallic in B, 256 x 256)
  assets/textures/high_street/hs_vending_panel.png (the lit panel, 256 x 512; albedo and emission)
  art/high_street/hs_public_props.blend            (source)
With --preview=PREFIX it renders PREFIX_all.png and PREFIX_<kind>.png (Workbench, textured).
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
import hs_back_room_props as back  # noqa: E402
import hs_paint  # noqa: E402
import hs_props_kit as kit  # noqa: E402
from hs_paint import Sheet, smooth, srgb  # noqa: E402
from hs_props_kit import Kit, rot  # noqa: E402

GLB = ROOT / "assets/models/high_street/hs_public_props.glb"
BLEND = ROOT / "art/high_street/hs_public_props.blend"
TEX_DIR = ROOT / "assets/textures/high_street"

# kind -> footprint (x, height, z), as GBPolishKit.KINDS (the game's colliders).
SIZES = {
	"lounge_set": (2.0, 0.9, 2.2), "plant_tall": (0.6, 1.6, 0.6), "cafe_set": (1.8, 0.78, 0.9),
	"leather_chair": (0.85, 1.0, 0.85), "display_plinth": (0.7, 1.3, 0.7), "bust": (0.5, 1.75, 0.5),
	"vending": (0.9, 1.9, 0.8), "umbrella_stand": (0.36, 0.95, 0.36),
}
SIZES.update(back.SIZES)  # the office and back-room props, and the two scripted obstacles
# What may rise above its box: the things standing on the clerk's desk (its collider is the counter).
ABOVE = {"deposit_desk": back.DESK_TOPPING}

# The lit panel's regions (u0, v0, u1, v1) on hs_vending_panel.png.
PANEL_DISPLAY = (0.0, 0.0, 1.0, 0.70)
PANEL_HEADER = (0.0, 0.74, 1.0, 0.92)
PANEL_SCREEN = (0.0, 0.94, 0.5, 1.0)


def ball_foot(k: Kit, x: float, z: float, h: float = 0.07, r: float = 0.045) -> None:
	k.lathe([(r * 0.6, 0.0), (r, h * 0.5), (r * 0.7, h)], "brass", 6, c=(x, 0.0, z), grad=(0.1, 0.85), cap_bottom=False, cap_top=False)


def stud(k: Kit, at, r: float = 0.016) -> None:
	"""A brass dome on a face looking +z."""
	k.lathe([(r, 0.0), (r * 0.75, r * 0.5), (0.0, r * 0.75)], "brass", 6, c=at, xf=rot("x", 90), grad=(0.55, 0.9), cap_bottom=False)


def leather_chair() -> Kit:
	"""A club chair in oxblood leather: rolled arms with brass studs, a fat seat cushion, a leaning back,
	brass ball feet and a jade velvet pillow (the public rooms' accent)."""
	k = Kit("leather_chair")
	for sx in (-1, 1):
		for sz in (-1, 1):
			ball_foot(k, sx * 0.33, sz * 0.31 + 0.01)
	k.rbox((0, 0.19, 0.02), (0.83, 0.26, 0.78), 0.045, "leather_dark", 2, True, grad=(0.05, 0.75))
	for sx in (-1, 1):
		k.rbox((sx * 0.34, 0.49, 0.03), (0.16, 0.44, 0.76), 0.07, "leather", 3, True, grad=(0.25, 1.0))
		for i in range(5):
			stud(k, (sx * 0.34, 0.34 + i * 0.07, 0.408))
	k.rbox((0, 0.645, -0.28), (0.56, 0.66, 0.20), 0.08, "leather", 3, True, xf=rot("x", -5), grad=(0.3, 1.0))
	k.rbox((0, 0.40, 0.08), (0.54, 0.16, 0.60), 0.06, "leather", 3, True, grad=(0.4, 1.0))
	k.rbox((0.0, 0.60, -0.12), (0.34, 0.28, 0.10), 0.045, "velvet_jade", 2, True, xf=rot("x", -18), grad=(0.3, 1.0))
	return k


def _sofa(k: Kit, sign: int, body: str, base: str, pillow: str) -> None:
	"""A two-seat sofa across x, its back on the footprint's edge at z = sign * 1.1, facing the table."""
	z0 = sign * 0.80
	for sx in (-1, 1):
		for dz in (-0.23, 0.23):
			ball_foot(k, sx * 0.86, z0 + dz, 0.06, 0.04)
	k.rbox((0, 0.17, z0), (1.92, 0.22, 0.60), 0.04, base, 1, True, grad=(0.05, 0.7))
	k.rbox((0, 0.55, sign * 1.02), (1.92, 0.62, 0.15), 0.06, body, 1, True, grad=(0.3, 1.0))
	for sx in (-1, 1):
		k.rbox((sx * 0.88, 0.42, z0), (0.16, 0.36, 0.60), 0.065, body, 1, True, grad=(0.25, 0.95))
		k.rbox((sx * 0.40, 0.35, z0 - sign * 0.03), (0.78, 0.16, 0.50), 0.055, body, 2, True, grad=(0.45, 1.0))
		k.rbox((sx * 0.40, 0.60, z0 + sign * 0.125), (0.76, 0.34, 0.12), 0.05, body, 1, True, xf=rot("x", sign * 9), grad=(0.4, 1.0))
	k.rbox((sign * 0.52, 0.55, z0 + sign * 0.02), (0.30, 0.26, 0.10), 0.045, pillow, 1, True, xf=rot("x", sign * 22) @ rot("y", 12),
		grad=(0.3, 1.0))


def lounge_set() -> Kit:
	"""Two sofas facing over a walnut coffee table: plum velvet and oxblood leather on brass feet; on the
	table a brass tray with a jade teapot and two cups, a paper, and a little plant."""
	k = Kit("lounge_set")
	_sofa(k, -1, "velvet_plum", "walnut_dark", "velvet_jade")
	_sofa(k, 1, "leather", "leather_dark", "cloth_cream")
	# the table
	k.rbox((0, 0.385, 0), (1.0, 0.05, 0.56), 0.016, "walnut", 1, False, grad=(0.5, 1.0))
	k.rbox((0, 0.352, 0), (0.94, 0.02, 0.50), 0.006, "brass", 1, False, grad=(0.3, 0.8))
	k.rbox((0, 0.14, 0), (0.84, 0.03, 0.40), 0.01, "walnut_dark", 1, False, grad=(0.2, 0.6))
	for sx in (-1, 1):
		for sz in (-1, 1):
			k.tube([(sx * 0.40, 0.004, sz * 0.19), (sx * 0.43, 0.36, sz * 0.22)], [0.018, 0.028], "walnut_dark", 6, grad=(0.05, 0.7))
	# the tray, the pot and the cups
	k.rbox((0.22, 0.418, 0.0), (0.34, 0.016, 0.24), 0.006, "brass", 1, False, grad=(0.5, 0.85))
	k.lathe([(0.035, 0.0), (0.058, 0.03), (0.052, 0.07), (0.03, 0.088), (0.014, 0.10), (0.02, 0.112), (0.0, 0.118)], "ceramic_jade", 8,
		c=(0.15, 0.426, 0.0), grad=(0.3, 1.0))
	k.tube([(0.20, 0.47, 0.0), (0.235, 0.485, 0.0), (0.25, 0.51, 0.0)], [0.012, 0.01, 0.007], "ceramic_jade", 5, grad=(0.5, 0.9))
	for dz in (-0.06, 0.06):
		k.lathe([(0.018, 0.0), (0.03, 0.012), (0.032, 0.04), (0.027, 0.04), (0.0, 0.03)], "enamel_cream", 8, c=(0.31, 0.426, dz), grad=(0.45, 1.0))
	k.rbox((-0.08, 0.414, -0.10), (0.24, 0.008, 0.17), 0.0, "cloth_cream", 1, False, xf=rot("y", 18), grad=(0.75, 0.95))
	k.rbox((-0.08, 0.42, -0.10), (0.20, 0.006, 0.03), 0.0, "enamel_coral", 1, False, xf=rot("y", 18), grad=(0.6, 0.9))
	k.lathe([(0.04, 0.0), (0.055, 0.05), (0.06, 0.06), (0.05, 0.062), (0.0, 0.055)], "enamel_coral", 8, c=(-0.33, 0.41, 0.08), grad=(0.3, 0.95))
	for i in range(5):
		a = math.radians(20 + i * 72)
		d = (math.cos(a), math.sin(a))
		k.blade([(-0.33, 0.465, 0.08), (-0.33 + d[0] * 0.035, 0.53, 0.08 + d[1] * 0.035), (-0.33 + d[0] * 0.075, 0.575, 0.08 + d[1] * 0.075),
			(-0.33 + d[0] * 0.11, 0.585, 0.08 + d[1] * 0.11)], [0.02, 0.05, 0.045, 0.005], "leaf" if i % 2 else "leaf_dark",
			side=(-d[1], 0.0, d[0]))
	return k


def _cafe_chair(k: Kit, sx: int) -> None:
	"""A bentwood chair at x = sx * 0.66, facing the table."""
	cx = sx * 0.66
	k.lathe([(0.19, 0.42), (0.205, 0.432), (0.205, 0.452), (0.19, 0.462)], "walnut", 10, c=(cx, 0.0, 0.0), grad=(0.4, 0.9), cap_top=False)
	k.lathe([(0.178, 0.458), (0.182, 0.478), (0.14, 0.498), (0.0, 0.504)], "cloth_coral", 10, c=(cx, 0.0, 0.0), grad=(0.5, 1.0), cap_bottom=False)
	for ax in (-1, 1):
		for az in (-1, 1):
			k.tube([(cx + ax * 0.19, 0.004, az * 0.19), (cx + ax * 0.15, 0.43, az * 0.15)], [0.016, 0.021], "walnut_dark", 5, grad=(0.05, 0.75))
	for reach, rise, r in ((0.165, 0.29, 0.018), (0.095, 0.19, 0.013)):
		pts = []
		for i in range(7):
			t = math.pi * i / 6.0
			pts.append((cx + sx * (0.17 + 0.02 * math.sin(t)), 0.45 + rise * math.sin(t), -reach * math.cos(t)))
		k.tube(pts, r, "walnut", 5, grad=(0.35, 1.0), caps=False)
	k.lathe([(0.115, 0.20), (0.122, 0.21), (0.115, 0.22)], "walnut_dark", 8, c=(cx, 0.0, 0.0), grad=(0.3, 0.6), cap_bottom=False, cap_top=False)


def cafe_set() -> Kit:
	"""A round marble bistro table on a bottle-green cast-iron pedestal with a brass rim and collar, two
	bentwood chairs with coral seats, a cup and saucer and a sugar pot."""
	k = Kit("cafe_set")
	k.lathe([(0.24, 0.0), (0.25, 0.02), (0.22, 0.04), (0.08, 0.075), (0.048, 0.13), (0.04, 0.34), (0.04, 0.60), (0.11, 0.655)], "iron_green", 10,
		grad=(0.05, 0.9), cap_top=False)
	k.lathe([(0.052, 0.34), (0.06, 0.36), (0.052, 0.38)], "brass", 10, grad=(0.4, 0.9), cap_bottom=False, cap_top=False)
	k.lathe([(0.39, 0.648), (0.42, 0.662), (0.42, 0.69), (0.40, 0.70)], "marble_cream", 16, grad=(0.5, 1.0))
	k.lathe([(0.418, 0.658), (0.428, 0.664), (0.428, 0.688), (0.418, 0.694)], "brass", 16, grad=(0.45, 0.9), cap_bottom=False, cap_top=False)
	_cafe_chair(k, -1)
	_cafe_chair(k, 1)
	k.lathe([(0.04, 0.0), (0.065, 0.008), (0.065, 0.012), (0.0, 0.012)], "enamel_cream", 10, c=(0.12, 0.70, 0.06), grad=(0.6, 0.95))
	k.lathe([(0.02, 0.0), (0.034, 0.012), (0.036, 0.05), (0.03, 0.05), (0.0, 0.03)], "enamel_coral", 8, c=(0.12, 0.712, 0.06), grad=(0.45, 1.0))
	k.lathe([(0.03, 0.0), (0.038, 0.03), (0.03, 0.055), (0.012, 0.062), (0.014, 0.072), (0.0, 0.076)], "brass", 8, c=(-0.14, 0.70, -0.10), grad=(0.3, 0.95))
	k.rbox((-0.05, 0.705, 0.18), (0.16, 0.008, 0.16), 0.0, "cloth_coral", 1, False, xf=rot("y", 30), grad=(0.7, 0.95))
	return k


def plant_tall() -> Kit:
	"""A parlour palm: a glazed jade pot with a brass band, a ringed trunk and a crown of broad arching leaves."""
	k = Kit("plant_tall")
	k.lathe([(0.15, 0.0), (0.172, 0.02), (0.20, 0.10), (0.236, 0.30), (0.246, 0.38), (0.262, 0.40), (0.266, 0.44), (0.246, 0.46), (0.224, 0.44)],
		"ceramic_jade", 14, grad=(0.05, 1.0), cap_top=False)
	k.lathe([(0.238, 0.265), (0.25, 0.275), (0.254, 0.32), (0.25, 0.33)], "brass", 14, grad=(0.35, 0.9), cap_bottom=False, cap_top=False)
	k.lathe([(0.226, 0.43), (0.12, 0.445), (0.0, 0.45)], "soil", 14, grad=(0.3, 0.7), cap_bottom=False)
	k.tube([(0.0, 0.43, 0.0), (0.02, 0.56, 0.01), (0.03, 0.70, 0.0), (0.012, 0.82, -0.01), (0.0, 0.92, 0.0)], [0.05, 0.044, 0.04, 0.036, 0.032], "trunk", 7,
		grad=(0.1, 0.95))
	# three tiers: upright spears, arching leaves, drooping skirts
	tiers = ((5, 8.0, 0.17, 0.66, 0.50, 0.0, "leaf", [0.03, 0.11, 0.16, 0.15, 0.10, 0.01]),
		(6, 40.0, 0.268, 0.42, 0.74, 0.16, "leaf_dark", [0.03, 0.11, 0.16, 0.15, 0.10, 0.01]),
		(6, 10.0, 0.262, 0.16, 0.90, 0.42, "leaf", [0.03, 0.10, 0.14, 0.13, 0.085, 0.01]))
	for count, turn, reach, rise, arc, droop, sw, widths in tiers:
		for i in range(count):
			a = math.radians(i * 360.0 / count + turn)
			d = (math.cos(a), math.sin(a))
			spine = []
			for j in range(6):
				t = j / 5.0
				y = 0.90 + rise * math.sin(t * math.pi * arc) - droop * t * t
				r = reach * t ** 0.85
				spine.append((d[0] * r, y, d[1] * r))
			k.blade(spine, widths, sw, side=(-d[1], 0.0, d[0]))
	return k


def display_plinth() -> Kit:
	"""A green marble plinth with brass bands and a cream panel; on a jade cushion on top, the branch's
	brass piggy bank."""
	k = Kit("display_plinth")
	k.rbox((0, 0.06, 0), (0.70, 0.12, 0.70), 0.02, "marble_green", 1, False, grad=(0.05, 0.6))
	k.rbox((0, 0.15, 0), (0.62, 0.06, 0.62), 0.016, "brass", 1, False, grad=(0.35, 0.85))
	k.rbox((0, 0.575, 0), (0.54, 0.79, 0.54), 0.03, "marble_green", 1, False, grad=(0.15, 1.0))
	k.rbox((0, 0.575, 0.262), (0.36, 0.56, 0.03), 0.012, "marble_cream", 1, False, grad=(0.35, 1.0))
	k.rbox((0, 0.575, 0.28), (0.20, 0.07, 0.012), 0.004, "brass", 1, False, grad=(0.5, 0.9))
	k.rbox((0, 0.995, 0), (0.62, 0.05, 0.62), 0.016, "brass", 1, False, grad=(0.4, 0.9))
	k.rbox((0, 1.045, 0), (0.70, 0.05, 0.70), 0.02, "marble_cream", 1, False, grad=(0.55, 1.0))
	k.rbox((0, 1.096, 0), (0.42, 0.06, 0.30), 0.028, "velvet_jade", 2, True, grad=(0.45, 1.0))
	# the pig, in profile from the front
	y = 1.208
	k.lathe([(0.0, 0.0), (0.045, 0.01), (0.072, 0.045), (0.08, 0.10), (0.072, 0.155), (0.045, 0.19), (0.0, 0.20)], "brass", 10, c=(-0.10, y, 0.0),
		xf=rot("z", -90), grad=(0.2, 1.0), y_range=(y - 0.085, y + 0.085))
	k.lathe([(0.034, 0.0), (0.036, 0.03), (0.0, 0.034)], "brass", 8, c=(0.085, y, 0.0), xf=rot("z", -90), grad=(0.45, 0.9), cap_bottom=False)
	for sx in (-0.055, 0.055):
		for sz in (-0.042, 0.042):
			k.lathe([(0.022, 0.0), (0.026, 0.05)], "brass", 6, c=(sx, 1.118, sz), grad=(0.2, 0.6))
	for sz in (-0.04, 0.04):
		k.lathe([(0.022, 0.0), (0.0, 0.034)], "brass", 4, c=(0.05, 1.262, sz), grad=(0.6, 0.95), cap_bottom=False)
	k.tube([(-0.10, y + 0.01, 0.0), (-0.118, y + 0.03, 0.01), (-0.112, y + 0.05, -0.008), (-0.10, y + 0.04, 0.0)], 0.007, "brass", 4, grad=(0.5, 0.9))
	k.rbox((-0.01, y + 0.079, 0.0), (0.05, 0.006, 0.012), 0.0, "rubber", 1, False, grad=(0.2, 0.4))
	return k


def bust() -> Kit:
	"""A founder's bust in cream marble (a moustache, a monocle in brass) on a green marble pedestal with
	brass bands and a brass plate."""
	k = Kit("bust")
	k.rbox((0, 0.05, 0), (0.50, 0.10, 0.50), 0.02, "marble_green", 1, False, grad=(0.05, 0.55))
	k.rbox((0, 0.12, 0), (0.44, 0.04, 0.44), 0.012, "brass", 1, False, grad=(0.35, 0.85))
	k.rbox((0, 0.66, 0), (0.38, 1.04, 0.38), 0.03, "marble_green", 1, False, grad=(0.15, 1.0))
	k.rbox((0, 0.92, 0.186), (0.24, 0.10, 0.02), 0.006, "brass", 1, False, grad=(0.5, 0.95))
	k.rbox((0, 1.20, 0), (0.44, 0.04, 0.44), 0.012, "brass", 1, False, grad=(0.4, 0.9))
	k.rbox((0, 1.245, 0), (0.50, 0.05, 0.50), 0.018, "marble_cream", 1, False, grad=(0.5, 1.0))
	m = "marble_cream"
	k.lathe([(0.095, 1.27), (0.07, 1.29), (0.06, 1.31), (0.08, 1.33)], m, 10, grad=(0.3, 0.8), cap_top=False)
	k.lathe([(0.09, 1.32), (0.17, 1.365), (0.205, 1.425), (0.19, 1.468), (0.10, 1.50), (0.05, 1.512)], m, 12, scale=(1.0, 0.62), grad=(0.25, 1.0))
	k.lathe([(0.052, 1.50), (0.048, 1.56)], m, 8, grad=(0.35, 0.7), cap_bottom=False, cap_top=False)
	k.lathe([(0.0, 1.535), (0.05, 1.545), (0.082, 1.575), (0.095, 1.62), (0.092, 1.665), (0.07, 1.705), (0.035, 1.728), (0.0, 1.735)], m, 12,
		scale=(0.92, 1.0), grad=(0.3, 1.0))
	k.rbox((0, 1.615, 0.098), (0.032, 0.05, 0.05), 0.01, m, 1, True, grad=(0.5, 1.0))
	for sx in (-1, 1):
		k.rbox((sx * 0.038, 1.584, 0.088), (0.075, 0.024, 0.034), 0.008, m, 1, True, xf=rot("z", sx * -16), grad=(0.3, 0.85))
		k.rbox((sx * 0.04, 1.652, 0.082), (0.05, 0.012, 0.02), 0.004, m, 1, False, xf=rot("z", sx * 10), grad=(0.3, 0.7))
		k.rbox((sx * 0.092, 1.62, 0.0), (0.02, 0.05, 0.034), 0.006, m, 1, True, grad=(0.4, 0.9))
	ring = []
	for i in range(9):
		a = 2 * math.pi * i / 8.0
		ring.append((0.04 + 0.024 * math.cos(a), 1.632 + 0.024 * math.sin(a), 0.089))
	k.tube(ring, 0.0055, "brass", 4, grad=(0.5, 0.95), caps=False)
	return k


def vending() -> tuple:
	"""A chunky coral-enamel vending machine with a cream top and header, a brass-framed lit display, a
	steel control plate with three fat buttons and a little lit screen, a hatch and a brass kick strip.
	Returns (the body, the glow panel): the panel's quads sit just proud of the frames."""
	k = Kit("vending")
	g = Kit("vending_glow")
	for sx in (-1, 1):
		for sz in (-1, 1):
			k.rbox((sx * 0.36, 0.03, sz * 0.30 - 0.02), (0.10, 0.06, 0.10), 0.01, "rubber", 1, False, grad=(0.1, 0.5))
	k.rbox((0, 0.96, -0.02), (0.88, 1.80, 0.76), 0.045, "enamel_coral", 2, True, grad=(0.1, 1.0))
	k.rbox((0, 1.865, -0.02), (0.84, 0.06, 0.70), 0.02, "enamel_cream", 1, False, grad=(0.6, 1.0))
	zf = 0.365
	k.rbox((0, 1.68, zf), (0.80, 0.22, 0.03), 0.012, "enamel_cream", 1, False, grad=(0.5, 1.0))
	k.rbox((-0.12, 1.02, zf), (0.58, 1.02, 0.03), 0.012, "brass", 1, False, grad=(0.2, 0.95))
	k.rbox((0.30, 1.12, zf), (0.20, 0.74, 0.024), 0.01, "steel", 1, False, grad=(0.25, 0.95))
	for i, sw in enumerate(("enamel_cream", "enamel_coral", "ceramic_jade")):
		k.lathe([(0.034, 0.0), (0.034, 0.012), (0.025, 0.02)], sw, 10, c=(0.30, 1.22 - i * 0.10, zf + 0.012), xf=rot("x", 90), grad=(0.5, 1.0),
			cap_bottom=False)
	k.rbox((0.30, 0.89, zf + 0.008), (0.11, 0.07, 0.012), 0.004, "brass", 1, False, grad=(0.4, 0.9))
	k.rbox((0.30, 0.89, zf + 0.015), (0.05, 0.012, 0.004), 0.0, "rubber", 1, False, grad=(0.1, 0.3))
	k.rbox((-0.12, 0.30, zf), (0.56, 0.20, 0.02), 0.01, "rubber", 1, False, grad=(0.15, 0.5))
	k.rbox((-0.12, 0.31, zf + 0.01), (0.48, 0.12, 0.012), 0.006, "steel", 1, False, grad=(0.3, 0.9))
	k.rbox((0, 0.11, zf - 0.002), (0.84, 0.05, 0.02), 0.008, "brass", 1, False, grad=(0.3, 0.85))
	for sx in (-1, 1):  # the side grilles
		for i in range(4):
			k.rbox((sx * 0.443, 0.30 + i * 0.05, -0.05), (0.010, 0.02, 0.40), 0.0, "leather_dark", 1, False, grad=(0.2, 0.5))
	zg = zf + 0.0175

	def panel(x0: float, y0: float, x1: float, y1: float, region: tuple, z: float = zg) -> None:
		u0, v0, u1, v1 = region
		g.quad((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z), [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])

	panel(-0.385, 0.535, 0.145, 1.505, PANEL_DISPLAY)
	panel(-0.36, 1.60, 0.36, 1.76, PANEL_HEADER)
	panel(0.225, 1.33, 0.375, 1.44, PANEL_SCREEN, zf + 0.0135)
	return k, g


def umbrella_stand() -> Kit:
	"""A brass umbrella stand with a jade ceramic band, three furled umbrellas (coral, plum, jade) with
	walnut crook handles."""
	k = Kit("umbrella_stand")
	k.lathe([(0.13, 0.0), (0.15, 0.015), (0.15, 0.05), (0.135, 0.07), (0.14, 0.30), (0.155, 0.50), (0.165, 0.54), (0.172, 0.56), (0.165, 0.58),
		(0.15, 0.575), (0.142, 0.42)], "brass", 12, grad=(0.05, 1.0), cap_top=False)
	k.lathe([(0.142, 0.42), (0.0, 0.42)], "rubber", 12, grad=(0.1, 0.3), cap_bottom=False, cap_top=False)
	k.lathe([(0.141, 0.215), (0.15, 0.225), (0.153, 0.345), (0.148, 0.355)], "ceramic_jade", 12, grad=(0.3, 0.95), cap_bottom=False, cap_top=False)
	for i, sw in enumerate(("cloth_coral", "velvet_plum", "velvet_jade")):
		a = math.radians(90 + i * 120)
		c, s = math.cos(a), math.sin(a)

		def at(r: float, y: float) -> tuple:
			return (r * c, y, r * s)

		k.tube([at(0.045, 0.40), at(0.055, 0.50), at(0.07, 0.62), at(0.085, 0.74), at(0.095, 0.80)], [0.02, 0.034, 0.038, 0.03, 0.016], sw, 6,
			grad=(0.2, 1.0))
		k.tube([at(0.095, 0.80), at(0.105, 0.87), at(0.118, 0.915), at(0.14, 0.928), at(0.158, 0.905), at(0.16, 0.87)], 0.011, "walnut", 5,
			grad=(0.4, 1.0), along=True)
		k.lathe([(0.02, 0.0), (0.02, 0.016)], "brass", 6, c=at(0.095, 0.795), grad=(0.5, 0.9))
	return k


# --- The lit panel's picture -------------------------------------------------------------------------

def paint_panel() -> np.ndarray:
	"""The vending machine's lit front (256 x 512; 1 x 2 m of sheet): the backlit display with four
	shelves of bottles and cans, the header (a cup between stripes, no lettering), the little screen."""
	s = Sheet(2.0, 311, 256, 512, 1.0)
	u = s.X
	v = s.Y / 2.0
	# the display: a warm backlight, brighter in the middle
	d = v < PANEL_DISPLAY[3]
	lit = s.painted("#FFE9B0", "#FFF6D8", blotch=0.4, amount=0.04, stroke=0.0)
	s.fill(d, lit)
	s.shade(np.where(d, -0.22 * smooth(0.25, 0.5, np.abs(u - 0.5)), 0.0))
	shelf_h = PANEL_DISPLAY[3] / 4.0
	colours = ["#D2503C", "#1F8A6E", "#E8A33A", "#7A4A78", "#EFE2BE", "#2E9A45"]
	rng = np.random.default_rng(7)
	for row in range(4):
		y0 = row * shelf_h
		s.blend(((v >= y0) & (v < y0 + shelf_h * 0.10)).astype(np.float32), srgb("#8A5A1E"))  # the shelf
		s.shade(np.where((v >= y0 + shelf_h * 0.085) & (v < y0 + shelf_h * 0.10), 0.5, 0.0))
		n = 5 if row % 2 == 0 else 4
		for i in range(n):
			cx = (i + 0.5) / n
			w = 0.36 / n
			can = row % 2 == 1
			h = shelf_h * (0.52 if can else 0.74)
			yb = y0 + shelf_h * 0.10
			col = srgb(colours[int(rng.integers(0, len(colours)))])
			dx = np.abs(u - cx)
			body = (dx < w) & (v >= yb) & (v < yb + h * (1.0 if can else 0.62))
			neck = (dx < w * 0.42) & (v >= yb) & (v < yb + h * 0.92)
			shoulder = (dx < w * (1.0 - 0.58 * smooth(0.62, 0.78, (v - yb) / h))) & (v >= yb + h * 0.6) & (v < yb + h * 0.8)
			shape = body | ((neck | shoulder) & (not can))
			s.blend(shape.astype(np.float32), col)
			s.shade(np.where(shape, 0.35 * np.exp(-((u - cx + w * 0.45) / (w * 0.22)) ** 2) - 0.25 * smooth(w * 0.3, w, u - cx), 0.0))
			label = (dx < w) & (v >= yb + h * 0.18) & (v < yb + h * (0.62 if can else 0.42))
			s.blend((label & shape).astype(np.float32) * 0.85, srgb("#FFF3D0"))
			if not can:
				cap = (dx < w * 0.48) & (v >= yb + h * 0.92) & (v < yb + h)
				s.blend(cap.astype(np.float32), srgb("#D9A441"))
	# the gap between the regions is dark (never sampled)
	gap = (v >= PANEL_DISPLAY[3]) & (v < PANEL_HEADER[1])
	s.fill(gap | (v >= PANEL_HEADER[3]), "#101010")
	# the header: coral, cream stripes, a cup with steam
	hd = (v >= PANEL_HEADER[1]) & (v < PANEL_HEADER[3])
	s.fill(hd, s.painted("#E0553F", "#EE6D52", blotch=0.3, amount=0.05, stroke=0.0))
	hv = (v - PANEL_HEADER[1]) / (PANEL_HEADER[3] - PANEL_HEADER[1])
	for band in (0.12, 0.88):
		s.blend((hd & (np.abs(hv - band) < 0.045) & (np.abs(u - 0.5) > 0.17)).astype(np.float32), srgb("#FFF0C8"))
	cup = hd & (np.abs(u - 0.5) < 0.075 * (0.75 + 0.25 * smooth(0.2, 0.55, hv))) & (hv > 0.2) & (hv < 0.58)
	handle = hd & (np.abs(np.hypot((u - 0.585) * 1.0, (hv - 0.42) * 0.42) - 0.035) < 0.012) & (u > 0.57)
	saucer = hd & (np.abs(u - 0.5) < 0.11) & (hv > 0.13) & (hv < 0.2)
	s.blend((cup | handle | saucer).astype(np.float32), srgb("#FFF6DC"))
	for k_, x in enumerate((0.47, 0.5, 0.53)):
		wob = x + 0.012 * np.sin(hv * 22 + k_ * 2.0)
		s.blend((hd & (np.abs(u - wob) < 0.008) & (hv > 0.64) & (hv < 0.9)).astype(np.float32) * 0.9, srgb("#FFF6DC"))
	# the screen: jade, a row of lit bars
	sc = (v >= PANEL_SCREEN[1]) & (u < PANEL_SCREEN[2])
	s.fill(sc, "#0F3A30")
	sv = (v - PANEL_SCREEN[1]) / (PANEL_SCREEN[3] - PANEL_SCREEN[1])
	bars = sc & (np.mod(u * 2 * 7, 1.0) > 0.25) & (sv > 0.25) & (sv < 0.75) & (u * 2 > 0.08) & (u * 2 < 0.92)
	s.blend(bars.astype(np.float32), srgb("#7CFFD0"))
	return s.to_bytes()


# --- Build -------------------------------------------------------------------------------------------

def image_material(name: str, image, emission: float = 0.0) -> bpy.types.Material:
	mat = bpy.data.materials.new(name)
	mat.use_nodes = True
	bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
	bsdf.inputs["Roughness"].default_value = 0.55
	tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
	tex.image = image
	mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	if emission > 0.0:
		mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
		bsdf.inputs["Emission Strength"].default_value = emission
	return mat


def check_fits(k: Kit, kind: str) -> bool:
	lo, hi = k.bounds()
	sx, sy, sz = SIZES[kind]
	sy += ABOVE.get(kind, 0.0)
	tol = 0.002
	ok = lo[0] >= -sx / 2 - tol and hi[0] <= sx / 2 + tol and lo[1] >= -tol and hi[1] <= sy + tol and lo[2] >= -sz / 2 - tol and hi[2] <= sz / 2 + tol
	print("[hs-public-props] %-15s x %.3f..%.3f  y %.3f..%.3f  z %.3f..%.3f  %s" % (k.name, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2],
		"fits" if ok else "OUTSIDE %s" % (SIZES[kind],)))
	return ok


def main() -> None:
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	preview = next((a.split("=", 1)[1] for a in argv if a.startswith("--preview=")), "")
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	TEX_DIR.mkdir(parents=True, exist_ok=True)
	atlas, orm = kit.paint_atlas()
	atlas_image = hs_paint.save_png(bpy, "hs_props_paint", atlas.to_bytes(), str(TEX_DIR / "hs_props_paint.png"))
	small = orm[::4, ::4]
	orm_rgba = np.ones((small.shape[0], small.shape[1], 4), np.float32)
	orm_rgba[..., :3] = small
	hs_paint.save_png(bpy, "hs_props_paint_orm", orm_rgba, str(TEX_DIR / "hs_props_paint_orm.png"))
	panel_image = hs_paint.save_png(bpy, "hs_vending_panel", paint_panel(), str(TEX_DIR / "hs_vending_panel.png"))
	paint = image_material("hs_props_paint", atlas_image)
	glow = image_material("hs_vending_panel", panel_image, 1.5)

	body, panel = vending()
	kinds = {"lounge_set": lounge_set(), "plant_tall": plant_tall(), "cafe_set": cafe_set(), "leather_chair": leather_chair(),
		"display_plinth": display_plinth(), "bust": bust(), "vending": body, "umbrella_stand": umbrella_stand()}
	for kind in back.ORDER:
		kinds[kind] = back.BUILDERS[kind]()
	tris = {}
	objects = {}
	outside = [kind for kind, k in list(kinds.items()) + [("vending", panel)] if not check_fits(k, kind)]
	if outside:
		raise SystemExit("outside their footprints: %s" % ", ".join(outside))
	for kind, k in list(kinds.items()) + [("vending_glow", panel)]:
		key = "paint" if kind != "vending_glow" else "glow"
		name = "kit__%s__%s" % ("vending" if kind == "vending_glow" else kind, key)
		mesh = k.to_mesh(bpy, name, glow if key == "glow" else paint)
		obj = bpy.data.objects.new(name, mesh)
		scene.collection.objects.link(obj)
		objects[kind] = obj
		tris[kind] = len(mesh.polygons)
		print("[hs-public-props] %-15s %5d triangles" % (kind, tris[kind]))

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
	print("[hs-public-props] %d kinds, %d triangles -> %s" % (len(kinds), sum(tris.values()), GLB))
	if preview:
		rows = next((a.split("=", 1)[1] for a in argv if a.startswith("--preview-rows=")), "public,back").split(",")
		if "public" in rows:
			render_previews(scene, objects, preview, PUBLIC_ORDER)
		if "back" in rows:
			for kind in PUBLIC_ORDER + ["vending_glow"]:
				objects[kind].location = Vector((0.0, 40.0, 0.0))
			render_previews(scene, objects, preview + "_back", back.ORDER)


PUBLIC_ORDER = ["leather_chair", "lounge_set", "cafe_set", "plant_tall", "display_plinth", "bust", "vending", "umbrella_stand"]


def render_previews(scene, objects: dict, prefix: str, order: list) -> None:
	"""Workbench stills (textured, studio light): the kinds of `order` in a row, then each closer."""
	x = 0.0
	spots = {}
	for kind in order:
		w = SIZES[kind][0]
		x += w / 2.0
		objects[kind].location = Vector((x, 0.0, 0.0))
		spots[kind] = x
		if kind == "vending":
			objects["vending_glow"].location = Vector((x, 0.0, 0.0))
		x += w / 2.0 + 0.5
	for old in ("PreviewFloor", "PreviewCam"):
		if old in bpy.data.objects:
			bpy.data.objects.remove(bpy.data.objects[old], do_unlink=True)
	floor_mesh = bpy.data.meshes.new("PreviewFloor")
	floor_mesh.from_pydata([(-2, -6, 0), (x + 2, -6, 0), (x + 2, 6, 0), (-2, 6, 0)], [], [(0, 1, 2, 3)])
	floor_mat = bpy.data.materials.new("PreviewFloor")
	floor_mat.diffuse_color = (0.29, 0.26, 0.22, 1.0)
	floor_mesh.materials.append(floor_mat)
	floor = bpy.data.objects.new("PreviewFloor", floor_mesh)
	scene.collection.objects.link(floor)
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
	scene.world.color = (0.18, 0.42, 0.34)
	scene.render.film_transparent = False

	def shoot(path: str, target: Vector, dist: float, res: tuple, yaw: float = 28.0, pitch: float = 18.0) -> None:
		a = math.radians(yaw)
		p = math.radians(pitch)
		cam_obj.location = target + Vector((math.sin(a) * math.cos(p), -math.cos(a) * math.cos(p), math.sin(p))) * dist
		look = (target - cam_obj.location).normalized()
		cam_obj.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
		cam.lens = 50
		scene.render.resolution_x, scene.render.resolution_y = res
		scene.render.filepath = path
		bpy.ops.render.render(write_still=True)

	shoot(prefix + "_all.png", Vector((x / 2.0, 0.0, 0.7)), max(12.5, x * 0.95), (1920, 760), 12.0, 14.0)
	for kind in order:
		h = SIZES[kind][1]
		reach = max(SIZES[kind][0], SIZES[kind][2], h)
		shoot("%s_%s.png" % (prefix, kind), Vector((spots[kind], 0.0, h * 0.5)), reach * 2.6 + 0.6, (900, 900))


main()
