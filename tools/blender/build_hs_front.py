"""High Street's shop fronts at the art bar (#686, docs/art/ART_BIBLE.md): the bank's fascia
and the café's awning, built headless, one asset a run:

    D:/blender/blender.exe -b --python tools/blender/build_hs_front.py -- --asset=hs_fascia_bay
    ... --asset=hs_fascia_bay_name | hs_cafe_awning      --preview=PREFIX renders PREFIX_1..3.png

Writes assets/models/high_street/<asset>.glb and art/high_street/<asset>.blend.

## The fascia (hs_fascia_bay, hs_fascia_bay_name)
One 4.25 m bay of the bank's entablature, 1.5 m tall and 0.74 m deep at the cornice, stacked
eight times along the hall's frontage (HSStreet.BAY_W). It is drawn at 1 : SCALE and scaled up
whole, so its mouldings, studs and letters all get chunky together. Bottom to top: a brass architrave, a jade enamel board in a brass frame,
a lit cove (a warm strip under the shelf: the glow that reads from the street), a row of
cream dentils and a deep brass cornice under a lead flashing. Half a bottle-green scroll
console stands at each end, so two bays make a whole one. The plain bay carries the bank's
crest in a brass roundel; the name bay carries HIGH STREET SAVINGS in raised cream capitals
(a fictional name; Blender's own font). Origin: the bay's centre, on the wall line, at the
fascia's foot (the level places it at HSStreet.FASCIA_Y).

## The awning (hs_cafe_awning)
A box awning over the café's door: coral and cream canvas with a sag, closed sides, a
scalloped valance all round, on a brass wall rail and a brass front rail with marquee bulbs,
iron arms and stays. Over it, a round enamel sign: a cup, in a ring of bulbs (no lettering).
Origin: the door's centre, on the ground, on the wall line.

The game's space throughout (hs_street_kit.py).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hs_street_kit as K  # noqa: E402
from hs_street_kit import bezier  # noqa: E402

PALETTE = dict(K.PALETTE)
PALETTE.update({
	"cream": ("#F4E6C6", 0.5, 0.0, 0.0),  # dentils, the sign's cup
	"lead": ("#3D4A50", 0.65, 0.4, 0.0),  # the cornice's flashing
	"cove": ("#FFC878", 0.5, 0.0, 2.4),  # the lit strip over the board
	"canvas_red": ("#D4442F", 0.8, 0.0, 0.0),
	"canvas_cream": ("#F7EBD0", 0.8, 0.0, 0.0),
	"enamel_red": ("#C2352A", 0.35, 0.1, 0.0),
	"bulb": ("#FFDFA0", 0.35, 0.0, 3.0),
})
for unused in ("glass",):
	PALETTE.pop(unused)

# --- The fascia ------------------------------------------------------------------------------------

SCALE = 1.35
BAY_W = 4.25 / SCALE  # as drawn; 4.25 m once scaled
HALF = BAY_W / 2.0
FASCIA_H = 1.12  # to the flashing's ridge, as drawn
BOARD_Y = (0.14, 0.70)
BOARD_Z = 0.24
NAME = "HIGH STREET SAVINGS"


def run(kit, key, outline, x0=-HALF, x1=HALF):
	"""A moulding: a (z, y) outline run along the frontage from x0 to x1."""
	kit.prism(key, outline, x1 - x0, origin=(x1, 0.0, 0.0), right=(0, 0, 1), up=(0, 1, 0))


def console(kit, side):
	"""Half a scroll console at one end of the bay (side -1 or +1): its other half is the next bay's."""
	x_in, x_out = side * (HALF - 0.15), side * HALF
	scroll = [(0.08, 0.02), (0.22, 0.02), (0.275, 0.07), (0.285, 0.18), (0.31, 0.32), (0.39, 0.45), (0.445, 0.58), (0.45, 0.74), (0.08, 0.74)]
	run(kit, "iron", scroll, min(x_in, x_out), max(x_in, x_out))
	# A brass rib down the scroll's face, on the bay's edge (the neighbour's rib is the same one).
	rib = [(x_out, y, z + 0.004) for z, y in scroll[1:8]]
	kit.tube("brass", rib, 0.022, sides=6)
	# The cap under the cornice, and a stud on the scroll's breast.
	kit.box("brass", (side * (HALF - 0.085), 0.785, 0.275), (0.17, 0.09, 0.39), bevel=0.012)
	kit.ball("brass", (x_out, 0.65, 0.452), 0.05, u=10, v=6)
	kit.ball("brass", (x_out, 0.10, 0.28), 0.032, u=8, v=5)


def fascia(kit, named):
	# The back board against the wall, and the architrave at the foot.
	kit.box("iron_dark", (0.0, 0.52, 0.05), (BAY_W, 1.04, 0.10), bevel=0.0)
	run(kit, "brass", [(0.10, 0.0), (0.30, 0.0), (0.325, 0.03), (0.325, 0.075), (0.29, 0.10), (0.27, 0.14), (0.10, 0.14)])
	# The board: jade enamel in a brass frame, a stud in each corner.
	y0, y1 = BOARD_Y
	kit.box("jade", (0.0, (y0 + y1) / 2.0, 0.17), (BAY_W, y1 - y0, BOARD_Z - 0.10), bevel=0.0)
	fx, fy0, fy1, bar = HALF - 0.26, y0 + 0.06, y1 - 0.06, 0.05
	for y in (fy0, fy1):
		kit.box("brass", (0.0, y, BOARD_Z + 0.012), (2.0 * fx + bar, bar, 0.036), bevel=0.012)
	for x in (-fx, fx):
		kit.box("brass", (x, (fy0 + fy1) / 2.0, BOARD_Z + 0.012), (bar, fy1 - fy0 - bar, 0.036), bevel=0.012)
		for y in (fy0, fy1):
			kit.ball("brass", (x, y, BOARD_Z + 0.03), 0.042, squash=1.0, u=8, v=5)
	# The shelf, the lit cove under it, the dentils on it.
	run(kit, "iron", [(0.10, 0.70), (0.33, 0.70), (0.35, 0.72), (0.35, 0.745), (0.10, 0.745)])
	kit.box("cove", (0.0, 0.69, 0.29), (BAY_W, 0.02, 0.07), bevel=0.0)
	run(kit, "iron", [(0.10, 0.745), (0.27, 0.745), (0.27, 0.83), (0.10, 0.83)])
	n = 15
	for i in range(n):
		x = -HALF + (i + 0.5) * BAY_W / n
		kit.box("cream", (x, 0.79, 0.32), (0.105, 0.085, 0.13), bevel=0.01)
	# The cornice: a deep brass cyma under a lead flashing that falls back to the wall.
	run(kit, "brass", [(0.10, 0.83), (0.41, 0.83), (0.43, 0.86), (0.455, 0.90), (0.51, 0.94), (0.545, 0.955), (0.545, 1.025), (0.52, 1.045), (0.10, 1.045)])
	run(kit, "lead", [(0.0, 1.045), (0.515, 1.045), (0.48, 1.07), (0.0, FASCIA_H)])
	for side in (-1.0, 1.0):
		console(kit, side)
	mid = (0.0, (fy0 + fy1) / 2.0, BOARD_Z)
	if named:
		kit.text("cream", NAME, (mid[0], mid[1], BOARD_Z - 0.004), cap=0.2, depth=0.04, max_w=2.0 * fx - bar - 0.16, bold=0.008)
	else:
		# The crest in a brass roundel, a ring of studs round it.
		r = 0.215
		kit.lathe("brass", [(r, BOARD_Z - 0.01), (r, BOARD_Z + 0.03), (r - 0.025, BOARD_Z + 0.045), (r - 0.04, BOARD_Z + 0.03)], n=28, centre=(mid[0], mid[1]), axis="z")
		kit.lathe("jade", [(r - 0.04, BOARD_Z), (r - 0.04, BOARD_Z + 0.024)], n=28, centre=(mid[0], mid[1]), axis="z")
		kit.crest((mid[0], mid[1] - 0.004, BOARD_Z + 0.022), 0.20, depth=0.016)
		# A brass rule each side of the roundel, ending in a lozenge: the board isn't bare between the consoles.
		for side in (-1.0, 1.0):
			x0, x1 = side * (r + 0.14), side * (fx - 0.3)
			kit.box("brass", ((x0 + x1) / 2.0, mid[1], BOARD_Z + 0.008), (abs(x1 - x0), 0.026, 0.024), bevel=0.008)
			d = 1.0 / math.sqrt(2.0)
			for x in (x0, x1):
				kit.box("brass", (x, mid[1], BOARD_Z + 0.01), (0.075, 0.075, 0.03), side=(d, d, 0), up=(-d, d, 0), bevel=0.01)


# --- The awning ------------------------------------------------------------------------------------

AW_HALF = 2.3  # HSStreet.AWNING_HALF_W
AW_OUT = 1.5
Y_WALL, Y_FRONT = 3.2, 2.62
STRIPES = 11
SAG = 0.075
DROP, CLOTH = 0.11, 0.016
SIGN_Y, SIGN_R, SIGN_OFF = 3.95, 0.5, 0.3


def cloth_y(u, t):
	"""The canvas's height at u across (0..1) and t down the slope (0 at the wall): a straight fall with a sag,
	deepest in the middle of the span."""
	return Y_WALL + (Y_FRONT - Y_WALL) * t - SAG * math.sin(math.pi * t) * (0.55 + 0.45 * math.sin(math.pi * u))


def scallop(w, drop, n=7):
	"""A valance tab's outline, w wide: a straight drop, then a half-round. Anticlockwise from the top left."""
	r = w / 2.0
	arc = [(r - r * math.cos(math.pi * i / n), -drop - r * math.sin(math.pi * i / n)) for i in range(n + 1)]
	return [(0.0, 0.0)] + arc + [(w, 0.0)]


def awning(kit):
	w = 2.0 * AW_HALF / STRIPES
	# The canvas: a sheet with a thickness, a stripe every two columns.
	cols, rows = STRIPES * 2, 7
	grid = [[(-AW_HALF + 2.0 * AW_HALF * i / cols, cloth_y(i / cols, j / rows), 0.03 + (AW_OUT - 0.03) * j / rows) for j in range(rows + 1)] for i in range(cols + 1)]
	keys = ["canvas_red" if (i // 2) % 2 == 0 else "canvas_cream" for i in range(cols)]
	kit.sheet(grid, keys, CLOTH)
	# The valance: a tab under each stripe on the front, and round the closed sides.
	top = Y_FRONT - 0.03
	for i in range(STRIPES):
		kit.prism(keys[i * 2], scallop(w, DROP), CLOTH, origin=(-AW_HALF + i * w, top, AW_OUT + 0.012), bevel=0.004)
	side_n = 4
	sw = (AW_OUT - 0.02) / side_n
	for side in (-1.0, 1.0):
		x = side * AW_HALF
		for i in range(side_n):
			o = (x + (CLOTH / 2.0 if side < 0 else -CLOTH / 2.0), top, 0.02 + i * sw)
			kit.prism("canvas_red" if i % 2 == 0 else "canvas_cream", scallop(sw, DROP), CLOTH, origin=o, right=(0, 0, 1), up=(0, 1, 0))
		# The closed side: a wing of canvas from the wall rail down to the arm, its top edge on the sheet's sag.
		u = 0.0 if side < 0 else 1.0
		wing = [(0.03, top)] + [(AW_OUT, top)] + [(0.03 + (AW_OUT - 0.03) * j / rows, cloth_y(u, j / rows) - 0.004) for j in range(rows, -1, -1)]
		kit.prism("canvas_red", wing, CLOTH, origin=(x + (CLOTH / 2.0 if side < 0 else -CLOTH / 2.0), 0.0, 0.0), right=(0, 0, 1), up=(0, 1, 0))
		# The iron arm under the wing, its wall plate, and a stay from the wall up to the arm.
		kit.bar("iron", (x, top - 0.01, 0.0), (x, top - 0.01, AW_OUT), 0.05, 0.05, bevel=0.01, hint=(0, 1, 0))
		kit.box("iron", (x, top - 0.25, 0.022), (0.13, 0.62, 0.044), bevel=0.012)
		for y in (top - 0.02, top - 0.5):
			kit.ball("brass", (x, y, 0.05), 0.026, u=8, v=5)
		stay = bezier((x, top - 0.5, 0.05), (x, top - 0.47, 0.5), (x, top - 0.2, 0.86), (x, top - 0.035, 0.95), 10)
		kit.tube("iron", stay, 0.02, sides=6)
		curl = [(x, top - 0.33 + 0.085 * math.sin(a), 0.3 + 0.085 * math.cos(a)) for a in [2.0 * math.pi * i / 12 for i in range(12)]]
		kit.tube("brass", curl, 0.014, sides=6, closed=True)
	# The rails: brass on the wall, and a brass front rail with a marquee bulb at every seam.
	kit.lathe("brass", [(0.034, -AW_HALF - 0.07), (0.034, AW_HALF + 0.07)], n=10, centre=(Y_WALL + 0.012, 0.045), axis="x")
	for side in (-1.0, 1.0):
		kit.ball("brass", (side * (AW_HALF + 0.08), Y_WALL + 0.012, 0.045), 0.055, u=10, v=6)
		kit.box("iron", (side * (AW_HALF - 0.4), Y_WALL + 0.012, 0.02), (0.1, 0.14, 0.04), bevel=0.01)
	kit.box("brass", (0.0, Y_FRONT, AW_OUT), (2.0 * AW_HALF + 0.07, 0.075, 0.075), bevel=0.016)
	for side in (-1.0, 1.0):
		kit.ball("brass", (side * (AW_HALF + 0.05), Y_FRONT, AW_OUT), 0.06, u=10, v=6)
	for i in range(1, STRIPES):
		x = -AW_HALF + i * w
		kit.lathe("iron_dark", [(0.03, AW_OUT + 0.034), (0.03, AW_OUT + 0.052)], n=8, centre=(x, Y_FRONT), axis="z")
		kit.ball("bulb", (x, Y_FRONT, AW_OUT + 0.066), 0.036, u=8, v=5)
	sign(kit)


def sign(kit):
	"""The café's round sign on the wall over the awning: a cup on red enamel in a ring of bulbs."""
	c = (0.0, SIGN_Y)
	off = SIGN_OFF  # the drum stands this far off the wall line, on a round iron back box
	kit.lathe("iron_dark", [(SIGN_R - 0.12, 0.0), (SIGN_R - 0.12, off)], n=16, centre=c, axis="z")
	kit.lathe("iron", [(SIGN_R + 0.03, off), (SIGN_R + 0.03, off + 0.05), (SIGN_R, off + 0.07)], n=32, centre=c, axis="z")
	kit.lathe("brass", [(SIGN_R, off + 0.05), (SIGN_R, off + 0.10), (SIGN_R - 0.03, off + 0.125), (SIGN_R - 0.075, off + 0.125), (SIGN_R - 0.095, off + 0.095)], n=32, centre=c, axis="z")
	kit.lathe("enamel_red", [(SIGN_R - 0.095, off + 0.06), (SIGN_R - 0.095, off + 0.104)], n=32, centre=c, axis="z")
	n = 12
	for i in range(n):
		a = 2.0 * math.pi * (i + 0.5) / n
		kit.ball("bulb", (c[0] + (SIGN_R - 0.052) * math.cos(a), c[1] + (SIGN_R - 0.052) * math.sin(a), off + 0.14), 0.034, u=8, v=5)
	face = (0.0, SIGN_Y - 0.02, off + 0.104)
	# The cup: a bowl, a saucer, a handle and two curls of steam, proud of the enamel.
	bowl = [(-0.17, 0.07), (-0.15, -0.06), (-0.10, -0.13), (0.10, -0.13), (0.15, -0.06), (0.17, 0.07)]
	kit.prism("cream", bowl, 0.03, origin=face, bevel=0.01)
	saucer = [(0.25 * math.cos(2 * math.pi * i / 14), -0.165 + 0.028 * math.sin(2 * math.pi * i / 14)) for i in range(14)]
	kit.prism("cream", saucer, 0.03, origin=face, bevel=0.008)
	handle = [(face[0] + 0.165 + 0.075 * math.sin(a), face[1] - 0.02 + 0.075 * math.cos(a), face[2] + 0.014) for a in [math.pi * i / 8 for i in range(9)]]
	kit.tube("cream", handle, 0.02, sides=6)
	for sx in (-0.06, 0.06):
		steam = bezier((face[0] + sx, face[1] + 0.11, face[2] + 0.012), (face[0] + sx + 0.05, face[1] + 0.16, face[2] + 0.012), (face[0] + sx - 0.05, face[1] + 0.2, face[2] + 0.012), (face[0] + sx, face[1] + 0.26, face[2] + 0.012), 8)
		kit.tube("cream", steam, 0.014, sides=5)


# --- Build -----------------------------------------------------------------------------------------

def _views(asset):
	if asset == "hs_cafe_awning":
		return [((0.6, 1.7, 7.0), (0.0, 3.0, 0.0), 35), ((3.6, 1.7, 3.6), (0.3, 2.9, 0.6), 35), ((1.2, 1.7, 2.6), (0.6, 3.1, 0.8), 30)]
	return [((0.0, 1.7 - 3.2, 7.0), (0.0, 0.5, 0.0), 50), ((2.6, 1.7 - 3.2, 3.2), (0.9, 0.5, 0.0), 40), ((-2.4, -1.2, 2.0), (-1.6, 0.5, 0.0), 45)]


ASSETS = {
	"hs_fascia_bay": lambda kit: (fascia(kit, False), kit.scale(SCALE)),
	"hs_fascia_bay_name": lambda kit: (fascia(kit, True), kit.scale(SCALE)),
	"hs_cafe_awning": awning,
}


def main(argv):
	args = argv[argv.index("--") + 1:] if "--" in argv else []
	asset = next((a.split("=", 1)[1] for a in args if a.startswith("--asset=")), "")
	if asset not in ASSETS:
		raise SystemExit("usage: build_hs_front.py -- --asset={%s} [--preview=PREFIX]" % ",".join(ASSETS))
	scene = K.new_scene(asset)
	kit = K.Kit(asset, PALETTE)
	ASSETS[asset](kit)
	obj, tris = kit.to_object(scene)
	K.export(scene, asset, obj, tris, PALETTE)
	prefix = K.preview_prefix(argv)
	if prefix:
		fascia_asset = asset != "hs_cafe_awning"
		K.render_previews(scene, prefix, _views(asset), size=(1280, 720) if fascia_asset else (960, 960), wall_z=0.0, floor_y=-3.2 if fascia_asset else 0.0)


if __name__ == "__main__":
	main(sys.argv)
