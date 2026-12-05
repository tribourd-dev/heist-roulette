"""High Street's street lamp (#685): a twin-lantern cast-iron standard at the art bar
(docs/art/ART_BIBLE.md), built headless:

    D:/blender/blender.exe -b --python tools/blender/build_hs_lamp.py
    ... -- --preview=PREFIX   also renders PREFIX_1.png .. PREFIX_3.png (EEVEE, three angles)

Writes assets/models/high_street/hs_street_lamp.glb and art/high_street/hs_street_lamp.blend.

## The design
A bottle-green iron standard on an octagonal plinth (brass band, a jade enamel plaque with
the bank's crest), a vase and a fluted shaft, then a brass hub that throws two swan-neck arms
along the frontage. A four-sided lantern hangs from each arm: jade roof, brass frame, and
frosted glass lit from within (a painted glow: a hot core falling to an ember rim, so it
blooms softly in the game). The whole lamp tops out at 3.17 m: under the bank's fascia
(3.2 m) and over a player's head (the lanterns' drops end at 2.3 m).

## Coordinates
The game's space, the origin on the pavement under the column (hs_street_kit.py). The
lanterns hang at x = +-ARM_X, their glass centred on LANTERN_Y: HSStreet's LAMP_ARM_X and
LANTERN_Y mirror them.
"""
import math
import os
import sys

from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hs_street_kit as K  # noqa: E402
from hs_street_kit import OCT, bezier  # noqa: E402

NAME = "hs_street_lamp"
ARM_X = 0.55  # each lantern's centre, along the frontage
LANTERN_TOP = 2.96  # the lantern's top knob; its glass is 2.42..2.74
LANTERN_Y = 2.58  # the glass's middle: where the game's lights sit


def standard(lamp):
	"""The plinth, the vase, the fluted shaft and the hub, bottom to top."""
	lamp.lathe("iron_dark", [(0.245, 0.0), (0.245, 0.045), (0.225, 0.065)], n=8, phase=OCT, smooth=False)
	lamp.lathe("iron", [(0.205, 0.065), (0.205, 0.11), (0.19, 0.14), (0.18, 0.56), (0.195, 0.60)], n=8, phase=OCT, smooth=False)
	lamp.lathe("brass", [(0.21, 0.60), (0.215, 0.615), (0.215, 0.655), (0.21, 0.67)], n=8, phase=OCT, smooth=False)
	lamp.lathe("iron", [(0.195, 0.67), (0.15, 0.74), (0.12, 0.76)], n=8, phase=OCT, smooth=False)
	# Four bolts on the base plate, on the diagonals.
	for i in range(4):
		a = math.pi / 4.0 + i * math.pi / 2.0
		lamp.ball("brass", (0.212 * math.cos(a), 0.068, 0.212 * math.sin(a)), 0.02, squash=0.7, u=6, v=4)
	# The plaque on the street face: a brass rim, jade enamel, the bank's crest.
	face = 0.185 * math.cos(OCT)
	lamp.box("brass", (0.0, 0.35, face), (0.125, 0.25, 0.02), bevel=0.006)
	lamp.box("jade", (0.0, 0.35, face + 0.008), (0.095, 0.22, 0.016), bevel=0.005)
	lamp.crest((0.0, 0.352, face + 0.016), 0.08, depth=0.007)
	# The bead, the vase and the ring under the shaft.
	lamp.lathe("brass", [(0.126, 0.76), (0.162, 0.775), (0.174, 0.795), (0.162, 0.815), (0.126, 0.83)], n=16)
	lamp.lathe("iron", [(0.12, 0.83), (0.15, 0.88), (0.162, 0.94), (0.15, 1.01), (0.126, 1.09), (0.114, 1.15)], n=16)
	lamp.lathe("brass", [(0.12, 1.15), (0.138, 1.162), (0.138, 1.19), (0.12, 1.20)], n=16)
	# The fluted shaft, tapering.
	lamp.lathe("iron", [(0.115, 1.20), (0.091, 2.46)], n=32, flutes=8, depth=0.22)
	# The knuckle, the neck and the hub the arms spring from.
	lamp.lathe("brass", [(0.096, 2.46), (0.122, 2.48), (0.13, 2.51), (0.122, 2.54), (0.096, 2.56)], n=16)
	lamp.lathe("iron", [(0.077, 2.56), (0.072, 2.76)], n=12)
	lamp.lathe("brass", [(0.074, 2.76), (0.103, 2.78), (0.113, 2.82), (0.103, 2.86), (0.074, 2.88)], n=16)
	# The crown: a jade cap, a brass ball and a spike (3.17 m, under the fascia's 3.2 m).
	lamp.lathe("jade", [(0.082, 2.88), (0.088, 2.90), (0.05, 2.97), (0.03, 2.99)], n=12)
	lamp.ball("brass", (0.0, 3.03, 0.0), 0.05)
	lamp.lathe("brass", [(0.022, 3.07), (0.006, 3.17)], n=8)


def arm(lamp, mirror):
	"""One swan-neck arm with its brace and ring, in the frontage's plane."""
	neck = bezier((0.03, 2.80), (0.24, 2.78), (0.20, 3.12), (0.42, 3.115), 14)
	hook = bezier((0.42, 3.115), (0.59, 3.11), (0.63, 3.02), (ARM_X, 3.005), 8)
	lamp.tube("brass", neck + hook[1:], 0.026, sides=8, mirror=mirror)
	brace = bezier((0.04, 2.62), (0.22, 2.62), (0.34, 2.76), (0.335, 3.02), 12)
	lamp.tube("iron", brace, 0.018, sides=6, mirror=mirror)
	ring = [(0.185 + 0.062 * math.cos(2 * math.pi * i / 14), 2.865 + 0.062 * math.sin(2 * math.pi * i / 14)) for i in range(14)]
	lamp.tube("brass", ring, 0.014, sides=6, closed=True, mirror=mirror)
	sx = -1.0 if mirror else 1.0
	lamp.ball("brass", (sx * 0.335, 3.045, 0.0), 0.034, u=8, v=5)
	lamp.ball("iron", (sx * 0.05, 2.62, 0.0), 0.03, u=8, v=5)


def lantern(lamp, cx):
	"""A four-sided hanging lantern, its top knob at LANTERN_TOP."""
	t = LANTERN_TOP
	c = (cx, 0.0)
	q = math.sqrt(2.0)  # a square's corner radius for a half-width
	# The hanger: a ring through the arm's hook, and the roof's knob.
	link = [(cx + 0.03 * math.cos(2 * math.pi * i / 10), t + 0.035 + 0.03 * math.sin(2 * math.pi * i / 10)) for i in range(10)]
	lamp.tube("brass", link, 0.009, sides=5, closed=True)
	lamp.ball("brass", (cx, t - 0.01, 0.0), 0.034, u=8, v=5)
	# The roof: a pagoda sweep in jade enamel over a brass eave.
	lamp.lathe("jade", [(0.035 * q, t - 0.03), (0.075 * q, t - 0.075), (0.17 * q, t - 0.135), (0.255 * q, t - 0.165), (0.255 * q, t - 0.185)], n=4, centre=c, phase=K.SQ, smooth=False)
	lamp.lathe("brass", [(0.225 * q, t - 0.185), (0.225 * q, t - 0.22)], n=4, centre=c, phase=K.SQ, smooth=False)
	# The glass, wide at the top.
	top, bot = t - 0.22, t - 0.54
	w_top, w_bot = 0.19, 0.12

	for ox, oz in ((1.0, 0.0), (-1.0, 0.0), (0.0, 1.0), (0.0, -1.0)):
		# One pane a side, its glow painted (hs_street_kit.glass_image): u across, v up.
		tx, tz = -oz, ox
		pts = [(cx + ox * w + tx * w * s, y, oz * w + tz * w * s) for (w, y, s) in ((w_bot, bot, -1.0), (w_bot, bot, 1.0), (w_top, top, 1.0), (w_top, top, -1.0))]
		lamp.quad("glass", pts, uvs=[(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)])
	# The frame: a brass bar down each corner, proud of the glass.
	for sx in (-1.0, 1.0):
		for sz in (-1.0, 1.0):
			a = Vector((cx + sx * (w_top + 0.004), top, sz * (w_top + 0.004)))
			b = Vector((cx + sx * (w_bot + 0.004), bot, sz * (w_bot + 0.004)))
			up = (a - b).normalized()
			side = up.cross(Vector((sx, 0.0, sz))).normalized()
			fwd = side.cross(up)
			lamp.box("brass", (a + b) / 2.0, (0.034, (a - b).length + 0.01, 0.034), side=side, up=up, fwd=fwd, bevel=0.007)
	# A glazing bar down the middle of each pane: a dark line against the glow.
	for ox, oz in ((1.0, 0.0), (-1.0, 0.0), (0.0, 1.0), (0.0, -1.0)):
		a = Vector((cx + ox * (w_top + 0.003), top, oz * (w_top + 0.003)))
		b = Vector((cx + ox * (w_bot + 0.003), bot, oz * (w_bot + 0.003)))
		up = (a - b).normalized()
		side = up.cross(Vector((ox, 0.0, oz))).normalized()
		lamp.box("brass", (a + b) / 2.0, (0.02, (a - b).length, 0.014), side=side, up=up, fwd=side.cross(up), bevel=0.004)
	# The foot: a brass band, a cup and a drop.
	lamp.lathe("brass", [(0.142 * q, bot), (0.142 * q, bot - 0.035)], n=4, centre=c, phase=K.SQ, smooth=False)
	lamp.lathe("brass", [(0.11, bot - 0.035), (0.08, bot - 0.07), (0.03, bot - 0.09)], n=8, centre=c, phase=OCT)
	lamp.ball("brass", (cx, bot - 0.105, 0.0), 0.03, u=8, v=5)


def build(scene):
	lamp = K.Kit(NAME)
	standard(lamp)
	for mirror in (False, True):
		arm(lamp, mirror)
		lantern(lamp, -ARM_X if mirror else ARM_X)
	return lamp.to_object(scene)


VIEWS = [  # (camera, target, lens) in game space
	((0.0, 1.7, 6.2), (0.0, 1.62, 0.0), 40),  # the whole lamp, from the street
	((2.3, 1.7, 2.6), (0.15, 2.55, 0.0), 42),  # the head, three-quarters, from eye height
	((0.9, 0.75, 1.3), (0.0, 0.42, 0.0), 50),  # the plinth and its crest
]


def main(argv):
	scene = K.new_scene(NAME)
	obj, tris = build(scene)
	K.export(scene, NAME, obj, tris)
	prefix = K.preview_prefix(argv)
	if prefix:
		K.render_previews(scene, prefix, VIEWS)


if __name__ == "__main__":
	main(sys.argv)
