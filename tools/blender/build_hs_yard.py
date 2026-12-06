"""High Street's yard at the art bar (#691, docs/art/ART_BIBLE.md): the loading canopy and the
yard's floodlight, built headless, one asset a run:

    D:/blender/blender.exe -b --python tools/blender/build_hs_yard.py -- --asset=hs_loading_canopy
    ... --asset=hs_yard_floodlight      --preview=PREFIX renders PREFIX_1..3.png

Writes assets/models/high_street/<asset>.glb and art/high_street/<asset>.blend.

## Where it stands
The origin is the dock door's centre, on the ground, on the yard wall; +x runs out into the
yard, z along the wall. The fire escape's flight climbs along that wall over the door (0.3 to
1.7 m out), so everything here stands CLEAR of it, 1.8 m out and beyond, and is the same on
both sides of the door (a mirrored layout turns the piece half a turn, the flight then climbs
the other way).

## The canopy (hs_loading_canopy)
A cantilevered shelter: two bottle-green posts on concrete feet beside the flight (POST_X,
+-POST_Z: HSStreet gives each a collider), a tapered beam from each out over the dock on a
curved iron brace, three purlins, a corrugated teal roof with a gutter, two caged bulkhead
lamps under it, and a lit box sign on the gutter's face: a crate under an arrow (no lettering).

## The floodlight (hs_yard_floodlight)
A short mast off the canopy's front purlin with a cross-arm and two floodlight heads, aimed
out and down into the yard (HSLighting's spot sits between them, HEAD_AT).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hs_street_kit as K  # noqa: E402
from hs_street_kit import bezier, OCT  # noqa: E402

PALETTE = dict(K.PALETTE)
PALETTE.pop("glass")
PALETTE.pop("jade")
PALETTE.update({
	"concrete": ("#B7B09E", 0.8, 0.0, 0.0),
	"roof": ("#2B6C72", 0.5, 0.45, 0.0),  # painted corrugated steel, the bank's green pushed to teal
	"enamel_red": ("#C2352A", 0.35, 0.1, 0.0),
	"bulb": ("#FFDFA0", 0.35, 0.0, 3.0),
	"sign_lit": ("#FFE7B0", 0.5, 0.0, 1.9),
	"flood": ("#FFF4D8", 0.35, 0.0, 3.4),
})

POST_X, POST_Z = 2.1, 1.55  # HSStreet.CANOPY_POST_X / _Z
IN_X, OUT_X = 1.82, 4.4  # the roof's inner and outer edges
HALF_Z = 1.9
Y_IN, Y_OUT = 3.32, 3.0  # the beams' top line: a fall to the yard
HEAD_AT = (4.62, 3.86, 0.0)  # between the floodlight's lenses: HSLighting.YARD_HEAD
PITCH = math.radians(38.0)  # the heads look this far below the horizon


def top_y(x):
	return Y_IN + (Y_OUT - Y_IN) * (x - IN_X) / (OUT_X - IN_X)


def canopy(kit):
	for side in (-1.0, 1.0):
		z = side * POST_Z
		# The foot: a chamfered concrete block, a base plate with four bolts.
		kit.lathe("concrete", [(0.25, 0.0), (0.25, 0.3), (0.21, 0.36)], n=8, centre=(POST_X, z), phase=OCT, smooth=False)
		kit.box("iron_dark", (POST_X, 0.375, z), (0.3, 0.03, 0.3), bevel=0.008)
		for bx in (-0.118, 0.118):
			for bz in (-0.118, 0.118):
				kit.ball("brass", (POST_X + bx, 0.392, z + bz), 0.02, squash=0.7, u=6, v=4)
		# The post: a square iron section, a red band at hand height, a brass collar, a cap under the beam.
		kit.box("iron", (POST_X, 1.72, z), (0.2, 2.66, 0.2), bevel=0.022)
		kit.box("enamel_red", (POST_X, 1.12, z), (0.222, 0.22, 0.222), bevel=0.012)
		for y in (0.99, 1.25):
			kit.box("brass", (POST_X, y, z), (0.24, 0.04, 0.24), bevel=0.012)
		kit.box("iron_dark", (POST_X, 3.07, z), (0.3, 0.05, 0.3), bevel=0.012)
		# The beam: a tapered web between two flanges, from behind the post out over the dock.
		a, b = (IN_X, top_y(IN_X) - 0.13, z), (OUT_X - 0.06, top_y(OUT_X - 0.06) - 0.09, z)
		kit.bar("iron", a, b, 0.2, 0.1, bevel=0.012, hint=(0, 0, 1))
		for drop, w in ((0.012, 0.2), (0.215, 0.18)):
			kit.bar("iron_dark", (IN_X, top_y(IN_X) - drop, z), (OUT_X - 0.02, top_y(OUT_X - 0.02) - drop * 0.75, z), 0.028, w, bevel=0.008, hint=(0, 0, 1))
		# The brace: a curved iron stay from the post up to the beam, a brass ring in its crook.
		stay = bezier((POST_X + 0.08, 2.2, z), (POST_X + 0.5, 2.22, z), (3.3, 2.5, z), (3.55, top_y(3.55) - 0.2, z), 12)
		kit.tube("iron", stay, 0.045, sides=8)
		ring = [(POST_X + 0.36 + 0.14 * math.cos(t), 2.72 + 0.14 * math.sin(t), z) for t in [2.0 * math.pi * i / 14 for i in range(14)]]
		kit.tube("brass", ring, 0.024, sides=6, closed=True)
		kit.ball("brass", (3.55, top_y(3.55) - 0.2, z), 0.062, u=8, v=5)
		kit.ball("iron", (POST_X + 0.09, 2.2, z), 0.062, u=8, v=5)
	# Three purlins across the beams.
	for x in (IN_X + 0.1, (IN_X + OUT_X) / 2.0, OUT_X - 0.14):
		kit.box("iron_dark", (x, top_y(x) + 0.03, 0.0), (0.07, 0.07, 2.0 * HALF_Z - 0.1), bevel=0.01)
	# The roof: corrugated sheet, its waves running down the fall.
	waves, per = 15, 4
	cols = waves * per
	grid = []
	for i in range(cols + 1):
		z = -HALF_Z + 2.0 * HALF_Z * i / cols
		lift = 0.028 * math.cos(2.0 * math.pi * i / per)
		grid.append([(x, top_y(x) + 0.095 + lift, z) for x in (IN_X - 0.06, (IN_X + OUT_X) / 2.0, OUT_X + 0.1)])
	kit.sheet(grid, ["roof"] * cols, 0.014)
	# The gutter along the outer edge, and a brass ball on each end.
	gy = top_y(OUT_X) - 0.02
	kit.box("iron", (OUT_X + 0.04, gy, 0.0), (0.13, 0.2, 2.0 * HALF_Z + 0.06), bevel=0.02)
	for side in (-1.0, 1.0):
		kit.ball("brass", (OUT_X + 0.04, gy, side * (HALF_Z + 0.05)), 0.06, u=8, v=5)
	# Two caged bulkhead lamps under the roof.
	for side in (-1.0, 1.0):
		c = (3.2, side * 0.85)
		y = top_y(3.2) - 0.03
		kit.lathe("iron_dark", [(0.11, y), (0.11, y - 0.04), (0.085, y - 0.055)], n=12, centre=c)
		kit.lathe("bulb", [(0.075, y - 0.05), (0.07, y - 0.11), (0.04, y - 0.15), (0.012, y - 0.16)], n=12, centre=c)
		for k in range(4):
			a = math.pi / 4.0 + k * math.pi / 2.0
			rib = [(c[0] + r * math.cos(a), yy, c[1] + r * math.sin(a)) for r, yy in ((0.1, y - 0.04), (0.098, y - 0.11), (0.06, y - 0.165), (0.0, y - 0.18))]
			kit.tube("iron_dark", rib, 0.008, sides=4)
		hoop = [(c[0] + 0.1 * math.cos(t), y - 0.1, c[1] + 0.1 * math.sin(t)) for t in [2.0 * math.pi * i / 12 for i in range(12)]]
		kit.tube("iron_dark", hoop, 0.008, sides=4, closed=True)
	box_sign(kit, gy)


def box_sign(kit, gutter_y):
	"""A lit box sign hung on the gutter, facing the yard: a crate under an arrow."""
	w, h, d = 1.3, 0.56, 0.16
	x0 = OUT_X + 0.1
	cy = gutter_y - 0.1 - h / 2.0
	kit.box("iron_dark", (x0 + d / 2.0, cy, 0.0), (d, h, w), bevel=0.022)
	for side in (-1.0, 1.0):
		kit.box("iron", (x0 + 0.05, gutter_y - 0.05, side * 0.42), (0.05, 0.14, 0.07), bevel=0.01)
	face_x = x0 + d
	kit.box("sign_lit", (face_x, cy, 0.0), (0.012, h - 0.11, w - 0.11), bevel=0.0)
	for sy in (-1.0, 1.0):
		for sz in (-1.0, 1.0):
			kit.ball("brass", (face_x + 0.004, cy + sy * (h / 2.0 - 0.03), sz * (w / 2.0 - 0.03)), 0.022, u=6, v=4)
	# The picture, proud of the glass: right is -z seen from the yard (the face looks along +x).
	o, right, up = (face_x + 0.006, cy, 0.0), (0, 0, -1), (0, 1, 0)

	def at(u, v):
		return (o[0], o[1] + v, o[2] - u)

	s = 0.105  # the crate's half-size
	cx, cv = 0.27, -0.045
	crate = [(cx - s, cv - s), (cx + s, cv - s), (cx + s, cv + s), (cx - s, cv + s)]
	kit.prism("iron_dark", crate, 0.014, origin=o, right=right, up=up, bevel=0.004)
	inner = [(cx - s + 0.028, cv - s + 0.028), (cx + s - 0.028, cv - s + 0.028), (cx + s - 0.028, cv + s - 0.028), (cx - s + 0.028, cv + s - 0.028)]
	kit.prism("enamel_red", inner, 0.006, origin=(o[0] + 0.014, o[1], o[2]), right=right, up=up)
	for a, b in (((cx - s + 0.03, cv - s + 0.03), (cx + s - 0.03, cv + s - 0.03)), ((cx - s + 0.03, cv + s - 0.03), (cx + s - 0.03, cv - s + 0.03))):
		pa, pb = at(*a), at(*b)
		kit.bar("iron_dark", (pa[0] + 0.022, pa[1], pa[2]), (pb[0] + 0.022, pb[1], pb[2]), 0.026, 0.008, bevel=0.0, hint=(1, 0, 0))
	# The arrow: a shaft and a head pointing down at the dock, left of the crate.
	ax = -0.27
	arrow = [(ax - 0.035, 0.17), (ax - 0.035, -0.02), (ax - 0.115, -0.02), (ax, -0.17), (ax + 0.115, -0.02), (ax + 0.035, -0.02), (ax + 0.035, 0.17)]
	kit.prism("iron_dark", arrow, 0.014, origin=o, right=right, up=up, bevel=0.004)
	# Three short bars between them: a loading bay's stripes.
	for i in range(3):
		u = -0.075 + i * 0.065
		kit.prism("iron_dark", [(u, -0.15), (u + 0.03, -0.15), (u + 0.085, 0.15), (u + 0.055, 0.15)], 0.01, origin=o, right=right, up=up)


def floodlight(kit):
	# The mast, off the front purlin, and its cross-arm.
	mx = OUT_X - 0.14
	base = top_y(mx) + 0.06
	arm_y = HEAD_AT[1] + 0.02
	kit.box("iron_dark", (mx, base + 0.03, 0.0), (0.2, 0.06, 0.2), bevel=0.012)
	kit.lathe("iron", [(0.05, base + 0.06), (0.042, arm_y)], n=10, centre=(mx, 0.0))
	kit.lathe("brass", [(0.05, base + 0.3), (0.064, base + 0.32), (0.064, base + 0.36), (0.05, base + 0.38)], n=10, centre=(mx, 0.0))
	kit.tube("iron", [(mx, arm_y, -0.72), (mx, arm_y, 0.72)], 0.036, sides=8)
	kit.ball("brass", (mx, arm_y + 0.075, 0.0), 0.055, u=10, v=6)
	stay = bezier((mx, base + 0.45, 0.0), (mx, base + 0.5, 0.3), (mx, arm_y - 0.14, 0.5), (mx, arm_y - 0.03, 0.56), 8)
	for side in (-1.0, 1.0):
		kit.tube("iron", [(p[0], p[1], side * p[2]) for p in stay], 0.016, sides=6)
		kit.ball("brass", (mx, arm_y, side * 0.74), 0.05, u=8, v=5)
		head(kit, (mx, arm_y, side * 0.42), side)


def head(kit, pivot, side):
	"""One floodlight head on a yoke under the cross-arm: it looks out (+x) and down, splayed a little to its side."""
	yaw = side * math.radians(14.0)
	fwd = K.Vector((math.cos(PITCH) * math.cos(yaw), -math.sin(PITCH), math.cos(PITCH) * math.sin(yaw)))
	sidev = K.Vector((-math.sin(yaw), 0.0, math.cos(yaw)))
	upv = sidev.cross(fwd) * -1.0
	if upv.y < 0.0:
		upv = -upv
	c = K.Vector(pivot) + fwd * 0.12 + K.Vector((0.0, -0.2, 0.0))
	w, h, d = 0.4, 0.3, 0.2
	# The yoke: a strap down each side from the arm, a bolt at each pivot.
	for s in (-1.0, 1.0):
		top = K.Vector(pivot) + sidev * (s * (w / 2.0 + 0.03))
		kit.bar("iron_dark", top, c + sidev * (s * (w / 2.0 + 0.03)), 0.045, 0.014, bevel=0.004, hint=tuple(sidev))
		kit.ball("brass", c + sidev * (s * (w / 2.0 + 0.045)), 0.026, u=6, v=4)
	kit.bar("iron_dark", K.Vector(pivot) - sidev * (w / 2.0 + 0.04), K.Vector(pivot) + sidev * (w / 2.0 + 0.04), 0.05, 0.03, bevel=0.006, hint=(0, 1, 0))
	# The housing, a hood over the lens, cooling fins on its back.
	kit.box("iron", c, (w, h, d), side=sidev, up=upv, fwd=fwd, bevel=0.03)
	kit.box("iron_dark", c + fwd * (d / 2.0 + 0.012), (w + 0.03, h + 0.03, 0.04), side=sidev, up=upv, fwd=fwd, bevel=0.012)
	kit.box("iron_dark", c + fwd * (d / 2.0 + 0.07) + upv * (h / 2.0 + 0.012), (w + 0.05, 0.02, 0.16), side=sidev, up=upv, fwd=fwd, bevel=0.006)
	for i in range(5):
		kit.box("iron_dark", c - fwd * (d / 2.0 + 0.03) + sidev * ((i - 2) * 0.075), (0.02, h - 0.06, 0.07), side=sidev, up=upv, fwd=fwd, bevel=0.005)
	# The lens, and the guard's bars across it.
	face = c + fwd * (d / 2.0 + 0.034)
	kit.box("flood", face, (w - 0.05, h - 0.05, 0.012), side=sidev, up=upv, fwd=fwd, bevel=0.0)
	for u in (-0.1, 0.1):
		kit.bar("iron_dark", face + fwd * 0.012 + sidev * u - upv * (h / 2.0 - 0.02), face + fwd * 0.012 + sidev * u + upv * (h / 2.0 - 0.02), 0.012, 0.012, bevel=0.0, hint=tuple(fwd))
	kit.bar("iron_dark", face + fwd * 0.012 - sidev * (w / 2.0 - 0.02), face + fwd * 0.012 + sidev * (w / 2.0 - 0.02), 0.012, 0.012, bevel=0.0, hint=tuple(fwd))


ASSETS = {"hs_loading_canopy": canopy, "hs_yard_floodlight": floodlight}
VIEWS = {
	"hs_loading_canopy": [((9.5, 1.7, 3.5), (3.0, 2.2, 0.0), 32), ((6.5, 1.7, -4.5), (3.2, 2.4, 0.0), 32), ((7.0, 1.7, 0.6), (4.4, 2.8, 0.0), 50)],
	"hs_yard_floodlight": [((7.5, 1.7, 2.0), (4.4, 3.6, 0.0), 60), ((6.4, 3.0, -1.6), (4.5, 3.6, 0.0), 50), ((3.0, 4.6, 2.2), (4.4, 3.6, 0.0), 50)],
}


def main(argv):
	args = argv[argv.index("--") + 1:] if "--" in argv else []
	asset = next((a.split("=", 1)[1] for a in args if a.startswith("--asset=")), "")
	if asset not in ASSETS:
		raise SystemExit("usage: build_hs_yard.py -- --asset={%s} [--preview=PREFIX]" % ",".join(ASSETS))
	scene = K.new_scene(asset)
	kit = K.Kit(asset, PALETTE)
	ASSETS[asset](kit)
	obj, tris = kit.to_object(scene)
	K.export(scene, asset, obj, tris, PALETTE)
	prefix = K.preview_prefix(argv)
	if prefix:
		K.render_previews(scene, prefix, VIEWS[asset], size=(1280, 720), wall_x=0.0, half=7.0)


if __name__ == "__main__":
	main(sys.argv)
