"""High Street's street and yard props at the art bar: #798 flagpole and flag,
#806 yard and alley fence, #805 yard roll-up gate, #809 fire escape, #801 news
van, #807 courier van, #808 cash cart. Built in Blender, headless:

	blender -b --python tools/blender/build_hs_street_props.py [-- --preview=PREFIX]

One file, one material: every mesh is kit__<kind>__paint on the props' swatch
sheet, hs_props_paint.png (read here, never repainted), read by HSArtProps and
laid by HSYardArt. Game space (+y up). No picture, no lamp: the street front is
the map's tightest view, so a kind costs one draw call at most and the fence,
the fire escape and the flagpole are merged into one mesh in the game.

	yard_fence       one 2 m bay along +x from its post at x = -1: a kerb, a corrugated sheet, a spiked rail
	yard_fence_post  the post that closes a run
	yard_gate        the roll-up gate in its frame, about its box's foot (4 x 2.4 x 0.15); -z is the lane
	fire_escape      the whole flight from its foot (the origin) up +z: 14 m of run, 7.4 m of rise, 1.4 m wide;
	                 -x is the building's wall (the hand rail hangs on it)
	flagpole         9 m, about its foot; the flag flies along +x
	news_van         about its box's foot (5.0 x 2.6 x 2.2), its bonnet to +x
	courier_van      about its box's foot (3.0 x 2.1 x 1.8), its bonnet to +x
	cash_cart        about its box's foot (1.3 x 0.6 x 0.8); its deck is the box's top, its push bar rises at -x

Writes:
  assets/models/high_street/hs_street_props.glb
  art/high_street/hs_street_props.blend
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
from hs_props_kit import B, Kit, move, rot  # noqa: E402

GLB = ROOT / "assets/models/high_street/hs_street_props.glb"
BLEND = ROOT / "art/high_street/hs_street_props.blend"
TEX_DIR = ROOT / "assets/textures/high_street"

# The fire escape's flight (HSLinks.STAIRS' FireEscape row) and the flagpole's height (HSStreet.FLAG_TOP).
RUN = 14.0
RISE = 7.4
STEPS = 40
FLAG_TOP = 9.0

# kind -> the box it stays in, game space (x0, y0, z0, x1, y1, z1).
BOXES = {
	"yard_fence": (-1.06, 0.0, -0.06, 1.0, 2.4, 0.06),
	"yard_fence_post": (-0.06, 0.0, -0.06, 0.06, 2.4, 0.06),
	"yard_gate": (-2.0, 0.0, -0.075, 2.0, 2.4, 0.075),
	"fire_escape": (-0.86, 0.0, -0.02, 0.76, RISE + 1.0, RUN + 0.02),
	"flagpole": (-0.3, 0.0, -0.3, 2.1, FLAG_TOP, 0.3),
	"news_van": (-2.5, 0.0, -1.1, 2.5, 2.6, 1.1),
	"courier_van": (-1.5, 0.0, -0.9, 1.5, 2.1, 0.9),
	"cash_cart": (-0.65, 0.0, -0.4, 0.65, 0.98, 0.4),  # the collider is 0.6 high: the push bar rises over it
}
ORDER = ["yard_fence", "yard_fence_post", "yard_gate", "flagpole", "cash_cart", "courier_van", "news_van", "fire_escape"]


# --- Helpers -----------------------------------------------------------------------------------------

def extrude(k: Kit, outline, axis: str, a0: float, a1: float, sw: str, grad=(0.15, 1.0)) -> list:
	"""A closed prism: `outline` swept from a0 to a1 along game `axis`. Along "z" the outline is (x, y);
	along "x" it is (z, y)."""
	def pt(u: float, v: float, a: float) -> Vector:
		return B((u, v, a)) if axis == "z" else B((a, v, u))
	r0 = [k.bm.verts.new(pt(u, v, a0)) for u, v in outline]
	r1 = [k.bm.verts.new(pt(u, v, a1)) for u, v in outline]
	n = len(outline)
	faces = [k.bm.faces.new([r0[i], r0[(i + 1) % n], r1[(i + 1) % n], r1[i]]) for i in range(n)]
	faces.append(k.bm.faces.new(r0))
	faces.append(k.bm.faces.new(list(reversed(r1))))
	bmesh.ops.recalc_face_normals(k.bm, faces=faces)
	k.paint(faces, sw, grad)
	return faces


def face(k: Kit, pts, want, sw: str, grad=(0.15, 1.0), y_range=None) -> None:
	"""One flat face through game points, turned to look along game direction `want`."""
	f = k.bm.faces.new([k.bm.verts.new(B(q)) for q in pts])
	f.normal_update()
	if f.normal.dot(B(want)) < 0.0:
		f.normal_flip()
	k.paint([f], sw, grad, y_range=y_range)


def leaf(k: Kit, pts, sw: str, grad=(0.15, 1.0), y_range=None) -> None:
	"""A quad seen from both sides (a sheet with no thickness)."""
	a = k.bm.faces.new([k.bm.verts.new(B(q)) for q in pts])
	b = k.bm.faces.new([k.bm.verts.new(B(q)) for q in reversed(pts)])
	k.paint([a, b], sw, grad, y_range=y_range)


def wheel(k: Kit, x: float, r: float, z: float, w: float, sides: int = 8, hub: str = "steel") -> None:
	"""A tyre on its axle along z at (x, r, z), w wide, its hub cap on the outside (z's sign)."""
	out = 1.0 if z > 0.0 else -1.0
	turn = rot("x", 90.0 * out)  # the lathe's axis laid along +-z, pointing out
	y = r * math.cos(math.pi / sides)  # a flat of the tyre on the ground (ten sides: a flat is lowest)
	k.lathe([(r * 0.6, -w / 2), (r, -w / 2 + 0.035), (r, w / 2 - 0.035), (r * 0.6, w / 2)], "rubber", sides, c=(x, y, z), xf=turn, grad=(0.3, 0.95),
		cap_bottom=False, cap_top=False)
	k.lathe([(r * 0.6, w / 2 - 0.01), (r * 0.5, w / 2 + 0.03), (r * 0.2, w / 2 + 0.045), (0.0, w / 2 + 0.045)], hub, sides, c=(x, y, z), xf=turn, grad=(0.4, 1.0),
		cap_bottom=False, cap_top=False)


def roundel(k: Kit, x: float, y: float, z: float, r: float, ring: str, field: str) -> None:
	"""A badge on a side looking +-z (z's sign): a ring and a domed field."""
	turn = rot("x", 90.0 if z > 0.0 else -90.0)
	k.lathe([(r, 0.0), (r, 0.012), (r * 0.8, 0.016)], ring, 10, c=(x, y, z), xf=turn, grad=(0.4, 1.0), cap_bottom=False, cap_top=False)
	k.lathe([(r * 0.8, 0.014), (r * 0.5, 0.026), (0.0, 0.03)], field, 10, c=(x, y, z), xf=turn, grad=(0.45, 1.0), cap_bottom=False, cap_top=False)


def lamp_x(k: Kit, x: float, y: float, z: float, r: float, sw: str, front: bool = True, sides: int = 8) -> None:
	"""A round lamp on an end looking +x (front) or -x: a steel rim and a lens."""
	turn = rot("z", -90.0 if front else 90.0)
	k.lathe([(r, 0.0), (r, 0.02), (r * 0.82, 0.03)], "steel", sides, c=(x, y, z), xf=turn, grad=(0.4, 1.0), cap_bottom=False, cap_top=False)
	k.lathe([(r * 0.82, 0.025), (r * 0.5, 0.045), (0.0, 0.05)], sw, sides, c=(x, y, z), xf=turn, grad=(0.6, 1.0), cap_bottom=False, cap_top=False)


# --- The yard's fence and gate ---------------------------------------------------------------------

def fence_post(k: Kit, x: float) -> None:
	k.rbox((x, 1.14, 0.0), (0.12, 2.28, 0.12), 0.012, "iron_green", grad=(0.1, 0.7))
	k.lathe([(0.085, 0.0), (0.085, 0.03), (0.0, 0.12)], "brass", 4, c=(x, 2.28, 0.0), grad=(0.4, 1.0), cap_bottom=False, turn=0.5, soft=False)


def yard_fence() -> Kit:
	"""A 2 m bay: a concrete kerb, a corrugated sheet between two rails, a row of spikes, its post at x = -1."""
	k = Kit("yard_fence")
	k.rbox((0.0, 0.09, 0.0), (2.0, 0.18, 0.12), 0.0, "marble_cream", grad=(0.05, 0.45))
	ridges = 16
	for i in range(ridges):
		x0 = -1.0 + 2.0 * i / ridges
		x1 = -1.0 + 2.0 * (i + 1) / ridges
		z0 = 0.028 if i % 2 == 0 else -0.028
		leaf(k, [(x0, 0.18, z0), (x1, 0.18, -z0), (x1, 2.16, -z0), (x0, 2.16, z0)], "iron_green", (0.25, 1.0))
	for y in (0.42, 2.16):
		k.rbox((0.0, y + 0.03, 0.0), (2.0, 0.06, 0.1), 0.0, "steel", grad=(0.25, 0.8))
	for i in range(8):
		k.lathe([(0.04, 0.0), (0.0, 0.18)], "steel", 4, c=(-0.875 + i * 0.25, 2.22, 0.0), grad=(0.3, 1.0), cap_bottom=False, turn=0.5, soft=False)
	fence_post(k, -1.0)
	return k


def yard_fence_post() -> Kit:
	k = Kit("yard_fence_post")
	fence_post(k, 0.0)
	return k


def yard_gate() -> Kit:
	"""A roll-up shutter between two steel guides under its roller's housing: ribbed slats, a hazard bar at
	its foot, a padlocked hasp low on the lane's side (where the charge burns) and a lift handle inside."""
	k = Kit("yard_gate")
	for sx in (-1, 1):
		k.rbox((sx * 1.93, 1.02, 0.0), (0.14, 2.04, 0.14), 0.012, "iron_green", grad=(0.1, 0.75))
	k.rbox((0.0, 2.22, 0.0), (3.96, 0.36, 0.14), 0.02, "iron_green", grad=(0.3, 0.95))
	for sx in (-1, 1):
		k.rbox((sx * 1.92, 2.22, 0.0), (0.16, 0.3, 0.15), 0.0, "enamel_coral", grad=(0.3, 0.95))
	k.rbox((0.0, 2.22, -0.069), (0.7, 0.14, 0.01), 0.0, "brass", grad=(0.4, 0.95))
	slats = 16
	y0, y1 = 0.14, 2.04
	for i in range(slats * 2):
		ya = y0 + (y1 - y0) * i / (slats * 2)
		yb = y0 + (y1 - y0) * (i + 1) / (slats * 2)
		za = 0.022 if i % 2 == 0 else -0.022
		leaf(k, [(-1.86, ya, za), (1.86, ya, za), (1.86, yb, -za), (-1.86, yb, -za)], "steel", (0.2, 0.9), y_range=(y0, y1))
	k.rbox((0.0, 0.07, 0.0), (3.72, 0.14, 0.1), 0.0, "amber", grad=(0.3, 1.0))
	for i in range(5):
		k.rbox((-1.4 + i * 0.7, 0.07, 0.0), (0.2, 0.142, 0.104), 0.0, "rubber", grad=(0.3, 0.8))
	# the lock, on the lane's side
	k.rbox((0.0, 0.3, -0.045), (0.3, 0.2, 0.04), 0.008, "steel", grad=(0.3, 0.95))
	k.rbox((0.0, 0.27, -0.066), (0.11, 0.1, 0.018), 0.004, "brass", grad=(0.4, 1.0))
	k.tube([(-0.03, 0.32, -0.066), (-0.03, 0.365, -0.066), (0.03, 0.365, -0.066), (0.03, 0.32, -0.066)], 0.008, "steel", 4, grad=(0.5, 1.0))
	# the lift handle, on the yard's side
	k.tube([(-0.22, 0.5, 0.03), (-0.22, 0.5, 0.058), (0.22, 0.5, 0.058), (0.22, 0.5, 0.03)], 0.014, "brass", 4, grad=(0.5, 1.0))
	return k


# --- The fire escape ---------------------------------------------------------------------------------

def fire_escape() -> Kit:
	"""An iron stair up the wall: open steel treads with a painted nosing between two green stringers, beams
	out of the wall under its upper half, a hand rail on the wall's side. Its open side has no rail: the
	flight's collider has none (HSRailings' rule for the plain flights)."""
	k = Kit("fire_escape")
	s = RISE / RUN
	going = RUN / STEPS
	rise = RISE / STEPS
	for i in range(STEPS):
		z0 = i * going
		top = (i + 0.5) * rise  # a tread's top is the ramp's height at its middle
		k.rbox((0.0, top - 0.015, z0 + going / 2 + 0.02), (1.4, 0.03, going - 0.04), 0.0, "steel", grad=(0.25, 0.85))
		k.rbox((0.0, top - 0.02, z0 + 0.02), (1.4, 0.045, 0.04), 0.0, "amber", grad=(0.4, 1.0))
	foot = 0.3 / s
	for sx in (-1, 1):
		x0, x1 = sorted((sx * 0.70, sx * 0.74))
		extrude(k, [(0.0, 0.0), (foot, 0.0), (RUN, RISE - 0.3), (RUN, RISE + 0.03), (0.0, 0.03)], "x", x0, x1, "iron_green", (0.15, 0.95))
	for z in (5.0, 7.25, 9.5, 11.75, 13.6):
		y = z * s - 0.36
		k.rbox((-0.05, y, z), (1.6, 0.12, 0.08), 0.0, "iron_green", grad=(0.1, 0.6))
		k.rbox((-0.79, y - 0.2, z), (0.1, 0.28, 0.07), 0.0, "iron_green", grad=(0.1, 0.6))
	rail = 0.95
	k.tube([(-0.79, rail, 0.0), (-0.79, RISE + rail, RUN)], 0.024, "brass", 5, grad=(0.45, 1.0), along=True)
	for i in range(8):
		z = 0.2 + i * (RUN - 0.4) / 7
		k.rbox((-0.825, z * s + rail - 0.03, z), (0.07, 0.03, 0.03), 0.0, "steel", grad=(0.3, 0.9))
	return k


# --- The flagpole ------------------------------------------------------------------------------------

def flagpole() -> Kit:
	"""A cream pole on a stepped iron base with brass collars and a brass ball, a halyard on its cleat, and
	the bank's flag: jade with a cream band, caught mid-wave."""
	k = Kit("flagpole")
	k.lathe([(0.26, 0.0), (0.26, 0.1), (0.2, 0.14), (0.2, 0.42), (0.15, 0.5), (0.12, 0.92), (0.1, 0.98)], "iron_green", 8, grad=(0.15, 0.9), soft=False)
	k.lathe([(0.115, 0.98), (0.125, 1.02), (0.09, 1.08)], "brass", 8, grad=(0.4, 1.0), cap_bottom=False, cap_top=False)
	k.lathe([(0.075, 1.06), (0.045, FLAG_TOP - 0.3)], "enamel_cream", 8, grad=(0.35, 1.0), cap_bottom=False, cap_top=False)
	k.lathe([(0.06, FLAG_TOP - 0.3), (0.075, FLAG_TOP - 0.27), (0.03, FLAG_TOP - 0.2), (0.07, FLAG_TOP - 0.14), (0.085, FLAG_TOP - 0.075), (0.06, FLAG_TOP - 0.02),
		(0.0, FLAG_TOP)], "brass", 8, grad=(0.4, 1.0), cap_bottom=False, cap_top=False)
	k.rbox((0.0, 1.3, 0.1), (0.03, 0.05, 0.1), 0.0, "brass", grad=(0.4, 1.0))  # the cleat
	k.tube([(0.0, 1.3, 0.13), (0.02, 4.5, 0.09), (0.0, FLAG_TOP - 0.38, 0.06)], 0.006, "cloth_cream", 3, grad=(0.5, 0.9), caps=False)
	# the flag: 1.8 x 1.1, its hoist on the pole; three bands, each a strip of leaves over a slow wave
	top, drop, fly, cols = FLAG_TOP - 0.42, 1.1, 1.8, 8
	bands = ((0.0, 0.36, "velvet_jade"), (0.36, 0.64, "cloth_cream"), (0.64, 1.0, "velvet_jade"))

	def at(i: int, t: float) -> tuple:
		u = i / cols
		return (0.06 + fly * u - 0.04 * u * t, top - drop * t - 0.1 * u * u, 0.13 * u * math.sin(u * 5.0 + t * 0.8))

	for t0, t1, sw in bands:
		for i in range(cols):
			leaf(k, [at(i, t1), at(i + 1, t1), at(i + 1, t0), at(i, t0)], sw, (0.45, 1.0), y_range=(top - drop - 0.1, top))
	for y in (top - 0.04, top - drop + 0.04):
		k.tube([(0.0, y, 0.0), (0.07, y, 0.0)], 0.008, "brass", 3, grad=(0.5, 1.0))
	return k


# --- The cash cart -----------------------------------------------------------------------------------

def cash_cart() -> Kit:
	"""A flat steel trolley on four castors: its deck is the collider's top (the bags lie on it), a shelf
	under it with two strong boxes and banded notes, a push bar at one end."""
	k = Kit("cash_cart")
	k.rbox((0.0, 0.575, 0.0), (1.29, 0.05, 0.79), 0.008, "steel", grad=(0.3, 0.95))
	k.rbox((0.0, 0.565, 0.0), (1.3, 0.02, 0.8), 0.0, "amber", grad=(0.4, 1.0))
	k.rbox((0.0, 0.2, 0.0), (1.16, 0.03, 0.66), 0.0, "steel", grad=(0.2, 0.75))
	for sx in (-1, 1):
		for sz in (-1, 1):
			k.rbox((sx * 0.56, 0.36, sz * 0.31), (0.04, 0.4, 0.04), 0.0, "iron_green", grad=(0.15, 0.85))
			k.rbox((sx * 0.56, 0.135, sz * 0.31), (0.05, 0.1, 0.07), 0.0, "steel", grad=(0.2, 0.8))
			k.lathe([(0.045, -0.02), (0.075, -0.012), (0.075, 0.012), (0.045, 0.02)], "rubber", 8, c=(sx * 0.56, 0.075, sz * 0.31), xf=rot("x", 90.0), grad=(0.3, 0.95))
	# the shelf's load
	k.rbox((-0.25, 0.32, -0.06), (0.42, 0.2, 0.3), 0.012, "iron_green", grad=(0.2, 1.0))
	k.rbox((-0.25, 0.39, 0.092), (0.08, 0.05, 0.012), 0.0, "brass", grad=(0.4, 1.0))
	k.rbox((-0.25, 0.425, -0.06), (0.424, 0.012, 0.304), 0.0, "brass", grad=(0.4, 1.0))
	k.rbox((0.26, 0.29, 0.08), (0.34, 0.15, 0.24), 0.012, "enamel_coral", grad=(0.25, 1.0))
	k.rbox((0.26, 0.335, 0.202), (0.07, 0.04, 0.012), 0.0, "brass", grad=(0.4, 1.0))
	for i, (x, z, turn) in enumerate(((0.2, -0.2, 8.0), (0.38, -0.17, -12.0), (0.28, -0.19, 20.0))):
		y = 0.235 + (0.04 if i == 2 else 0.0)
		k.rbox((x, y, z), (0.16, 0.04, 0.075), 0.0, "cash", xf=rot("y", turn), grad=(0.4, 1.0))
		k.rbox((x, y, z), (0.04, 0.042, 0.077), 0.0, "enamel_cream", xf=rot("y", turn), grad=(0.6, 1.0))
	# the push bar
	for sz in (-1, 1):
		k.tube([(-0.6, 0.58, sz * 0.33), (-0.63, 0.95, sz * 0.33)], 0.016, "steel", 5, grad=(0.3, 1.0), along=True)
	k.tube([(-0.63, 0.95, -0.34), (-0.63, 0.95, 0.34)], 0.018, "rubber", 5, grad=(0.4, 0.9))
	return k


# --- The vans ----------------------------------------------------------------------------------------

def van(k: Kit, length: float, width: float, floor: float, roof: float, cab: float, cab_roof: float, body: str, band: str, band_y: float,
		wheel_r: float, axles: tuple, wheel_sides: int = 8) -> dict:
	"""A box van, its bonnet to +x: a cargo box, a cab with a raked windscreen and side windows, bumpers,
	a grille and lamps, a band down each side, four wheels. Returns the measures its trim hangs on."""
	hl, hw = length / 2, width / 2
	split = hl - cab
	side = hw - 0.04
	bonnet = floor + (cab_roof - floor) * 0.46
	k.rbox((0.0, floor - 0.07, 0.0), (length - 0.24, 0.14, width - 0.5), 0.0, "rubber", grad=(0.2, 0.6))
	back = -hl + 0.06
	k.rbox(((back + split) / 2, (floor + roof) / 2, 0.0), (split - back, roof - floor, side * 2), 0.05, body, grad=(0.2, 1.0))
	nose = hl - 0.05
	a = (hl - cab * 0.4, bonnet + 0.05)
	b = (hl - cab * 0.66, cab_roof)
	cab_side = side - 0.03
	extrude(k, [(split - 0.02, floor), (nose, floor), (nose, bonnet - 0.12), (nose - 0.1, bonnet), a, b, (split - 0.02, cab_roof)], "z", -cab_side, cab_side, body, (0.2, 1.0))
	# the glass
	dx, dy = b[0] - a[0], b[1] - a[1]
	ln = math.hypot(dx, dy)
	nx, ny = dy / ln * 0.008, -dx / ln * 0.008
	lo = (a[0] + dx * 0.1 + nx, a[1] + dy * 0.1 + ny)
	hi = (a[0] + dx * 0.9 + nx, a[1] + dy * 0.9 + ny)
	gz = cab_side - 0.1
	face(k, [(lo[0], lo[1], -gz), (lo[0], lo[1], gz), (hi[0], hi[1], gz), (hi[0], hi[1], -gz)], (1.0, 0.4, 0.0), "glass_dark", (0.3, 1.0))
	for sz in (-1, 1):
		z = sz * (cab_side + 0.006)
		face(k, [(split + 0.1, bonnet + 0.12, z), (a[0] - 0.04, bonnet + 0.12, z), (b[0] - 0.02, cab_roof - 0.09, z), (split + 0.1, cab_roof - 0.09, z)], (0.0, 0.0, sz), "glass_dark", (0.3, 1.0))
		k.rbox((split + 0.2, bonnet + 0.02, z), (0.12, 0.03, 0.02), 0.0, "steel", grad=(0.4, 1.0))  # the door's handle
		k.rbox((a[0] - 0.02, bonnet + 0.2, sz * (cab_side + 0.02)), (0.04, 0.14, 0.05), 0.0, "rubber", grad=(0.3, 0.9))  # a mirror
		k.rbox(((back + split) / 2, band_y, sz * (side + 0.003)), (split - back - 0.16, 0.2, 0.008), 0.0, band, grad=(0.4, 1.0))
		k.rbox((hl - cab * 0.5, floor - 0.02, sz * (cab_side - 0.06)), (cab * 0.5, 0.05, 0.14), 0.0, "steel", grad=(0.2, 0.8))  # the step
	# bumpers, the grille, lamps and plates
	k.rbox((hl - 0.057, floor + 0.01, 0.0), (0.09, 0.17, width - 0.14), 0.02, "steel", grad=(0.3, 1.0))
	k.rbox((-hl + 0.04, floor + 0.01, 0.0), (0.08, 0.17, width - 0.14), 0.02, "steel", grad=(0.3, 1.0))
	grille_y = (floor + 0.14 + bonnet - 0.12) / 2
	grille_h = bonnet - 0.12 - floor - 0.2
	k.rbox((nose + 0.004, grille_y, 0.0), (0.012, grille_h, width * 0.42), 0.0, "rubber", grad=(0.3, 0.8))
	for i in range(3):
		k.rbox((nose + 0.012, grille_y - grille_h * 0.3 + i * grille_h * 0.3, 0.0), (0.014, grille_h * 0.1, width * 0.44), 0.0, "steel", grad=(0.4, 1.0))
	for sz in (-1, 1):
		lamp_x(k, nose, grille_y + 0.02, sz * (hw - 0.3), 0.1, "glass_pale", True)
		k.rbox((nose + 0.004, grille_y - 0.16, sz * (hw - 0.3)), (0.012, 0.06, 0.12), 0.0, "amber", grad=(0.5, 1.0))
		k.rbox((back - 0.004, floor + 0.3, sz * (side - 0.12)), (0.012, 0.2, 0.09), 0.0, "enamel_coral", grad=(0.5, 1.0))
	k.rbox((hl - 0.008, floor + 0.02, 0.0), (0.012, 0.1, 0.36), 0.0, "enamel_cream", grad=(0.6, 1.0))
	k.rbox((back - 0.04, floor + 0.02, 0.0), (0.012, 0.1, 0.36), 0.0, "enamel_cream", grad=(0.6, 1.0))
	for ax in axles:
		for sz in (-1, 1):
			wheel(k, ax, wheel_r, sz * (hw - 0.22), 0.22, wheel_sides)
	return {"hl": hl, "hw": hw, "split": split, "side": side, "back": back, "nose": nose, "bonnet": bonnet, "cab_side": cab_side}


def courier_van() -> Kit:
	"""The cash courier's van: a squat green strong-box on wheels with a cream band and the firm's brass
	seal, a barred window, double doors under a hasp and padlock, an amber beacon and a roof vent."""
	k = Kit("courier_van")
	m = van(k, 3.0, 1.8, 0.42, 1.98, 1.05, 1.7, "iron_green", "enamel_cream", 0.95, 0.34, (0.95, -0.85), 10)
	mid = (m["back"] + m["split"]) / 2
	for sz in (-1, 1):
		z = sz * (m["side"] + 0.004)
		roundel(k, mid - 0.25, 1.45, z, 0.2, "brass", "ceramic_jade")
		face(k, [(mid + 0.25, 1.3, z), (mid + 0.75, 1.3, z), (mid + 0.75, 1.62, z), (mid + 0.25, 1.62, z)], (0.0, 0.0, sz), "glass_dark", (0.3, 1.0))
		for i in range(4):
			k.rbox((mid + 0.31 + i * 0.127, 1.46, sz * (m["side"] + 0.012)), (0.022, 0.36, 0.016), 0.0, "steel", grad=(0.3, 1.0))
	# the back: two doors, hinges, the hasp
	bx = m["back"] - 0.006
	for sz in (-1, 1):
		k.rbox((bx, 1.2, sz * 0.4), (0.016, 1.36, 0.74), 0.0, "iron_green", grad=(0.3, 1.0))
		for y in (0.75, 1.65):
			k.rbox((bx - 0.008, y, sz * 0.74), (0.02, 0.1, 0.08), 0.0, "steel", grad=(0.3, 1.0))
	k.rbox((bx - 0.012, 1.15, 0.0), (0.02, 0.09, 0.5), 0.0, "steel", grad=(0.3, 1.0))
	k.rbox((bx - 0.026, 1.08, 0.0), (0.03, 0.13, 0.12), 0.006, "brass", grad=(0.4, 1.0))
	# the roof
	k.lathe([(0.1, 0.0), (0.1, 0.03), (0.075, 0.035), (0.07, 0.09), (0.0, 0.118)], "amber", 8, c=(m["split"] + 0.25, 1.98, 0.0), grad=(0.4, 1.0), cap_bottom=False)
	k.rbox((mid - 0.3, 2.01, 0.0), (0.5, 0.06, 0.5), 0.015, "steel", grad=(0.3, 0.9))
	return k


def news_van() -> Kit:
	"""The news crew's van: cream with a coral band and a jade skirt, the station's roundel, a dark edit-suite
	window, a roof rack with a dish on its mast, a whip aerial and a ladder up the back."""
	k = Kit("news_van")
	m = van(k, 5.0, 2.2, 0.5, 2.06, 1.5, 1.86, "enamel_cream", "enamel_coral", 1.02, 0.42, (1.6, -1.45), 10)
	mid = (m["back"] + m["split"]) / 2
	span = m["split"] - m["back"]
	for sz in (-1, 1):
		z = sz * (m["side"] + 0.003)
		k.rbox((mid, 0.64, z), (span - 0.16, 0.24, 0.008), 0.0, "ceramic_jade", grad=(0.3, 1.0))
		roundel(k, mid - 0.95, 1.55, sz * (m["side"] + 0.004), 0.3, "brass", "enamel_coral")
		face(k, [(mid - 0.3, 1.3, sz * (m["side"] + 0.006)), (mid + 1.0, 1.3, sz * (m["side"] + 0.006)), (mid + 1.0, 1.8, sz * (m["side"] + 0.006)),
			(mid - 0.3, 1.8, sz * (m["side"] + 0.006))], (0.0, 0.0, sz), "glass_dark", (0.3, 1.0))
		k.rbox((mid + 0.35, 1.55, sz * (m["side"] + 0.008)), (1.38, 0.03, 0.012), 0.0, "steel", grad=(0.4, 1.0))
		k.rbox((mid + 1.2, 1.2, sz * (m["side"] + 0.004)), (0.02, 1.3, 0.01), 0.0, "rubber", grad=(0.3, 0.8))  # the sliding door's edge
		k.tube([(m["back"] + 0.25, 2.2, sz * 0.9), (m["split"] - 0.15, 2.2, sz * 0.9)], 0.02, "steel", 4, grad=(0.4, 1.0))
		for x in (m["back"] + 0.3, mid, m["split"] - 0.2):
			k.rbox((x, 2.13, sz * 0.9), (0.04, 0.14, 0.04), 0.0, "steel", grad=(0.3, 0.9))
	# the back: a door, a ladder to the roof
	bx = m["back"] - 0.006
	k.rbox((bx, 1.25, -0.3), (0.016, 1.4, 1.2), 0.0, "enamel_cream", grad=(0.35, 0.95))
	k.rbox((bx - 0.01, 1.2, 0.26), (0.02, 0.14, 0.05), 0.0, "steel", grad=(0.4, 1.0))
	for z in (0.55, 0.9):
		k.tube([(bx - 0.03, 0.62, z), (bx - 0.03, 2.2, z), (bx + 0.2, 2.2, z)], 0.016, "steel", 4, grad=(0.4, 1.0))
	for i in range(5):
		k.tube([(bx - 0.03, 0.8 + i * 0.3, 0.55), (bx - 0.03, 0.8 + i * 0.3, 0.9)], 0.014, "steel", 4, grad=(0.4, 1.0), caps=False)
	# the roof: the dish on its mast, a whip aerial, an equipment case
	dx = mid - 0.5
	k.lathe([(0.11, 0.0), (0.11, 0.05), (0.05, 0.07), (0.045, 0.2)], "steel", 6, c=(dx, 2.06, 0.0), grad=(0.3, 0.9), cap_bottom=False)
	dish = k.lathe([(0.0, 0.0), (0.2, 0.025), (0.38, 0.1), (0.4, 0.125), (0.37, 0.125), (0.19, 0.055), (0.0, 0.03)], "enamel_cream", 10, c=(dx, 2.22, 0.0),
		xf=rot("z", -34.0), grad=(0.45, 1.0), cap_bottom=False, cap_top=False)
	bmesh.ops.recalc_face_normals(k.bm, faces=[f for f in dish if f.is_valid])
	tip = rot("z", -34.0) @ B((0.0, 0.3, 0.0))
	k.tube([(dx, 2.25, 0.0), (dx + tip.x, 2.22 + tip.z, 0.0)], 0.012, "steel", 3, grad=(0.4, 1.0))
	k.lathe([(0.035, -0.03), (0.035, 0.03)], "enamel_coral", 5, c=(dx + tip.x, 2.22 + tip.z, 0.0), xf=rot("z", -34.0), grad=(0.5, 1.0))
	k.tube([(mid + 0.9, 2.06, -0.5), (mid + 0.88, 2.59, -0.5)], [0.014, 0.004], "rubber", 3, grad=(0.4, 0.9))
	k.rbox((mid + 0.7, 2.14, 0.3), (0.7, 0.16, 0.45), 0.015, "iron_green", grad=(0.3, 1.0))
	k.rbox((mid + 0.7, 2.225, 0.3), (0.2, 0.012, 0.05), 0.0, "brass", grad=(0.4, 1.0))
	return k


BUILDERS = {"yard_fence": yard_fence, "yard_fence_post": yard_fence_post, "yard_gate": yard_gate, "fire_escape": fire_escape, "flagpole": flagpole,
	"cash_cart": cash_cart, "courier_van": courier_van, "news_van": news_van}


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


def check_fits(k: Kit, kind: str) -> bool:
	x0, y0, z0, x1, y1, z1 = BOXES[kind]
	tol = 0.002
	lo, hi = k.bounds()
	inside = lo[0] >= x0 - tol and hi[0] <= x1 + tol and lo[1] >= y0 - tol and hi[1] <= y1 + tol and lo[2] >= z0 - tol and hi[2] <= z1 + tol
	print("[hs-street-props] %-16s x %.3f..%.3f  y %.3f..%.3f  z %.3f..%.3f  %s" % (kind, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2],
		"fits" if inside else "OUTSIDE %s" % (BOXES[kind],)))
	return inside


def main() -> None:
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	preview = next((a.split("=", 1)[1] for a in argv if a.startswith("--preview=")), "")
	scene = bpy.context.scene
	for obj in list(scene.objects):
		bpy.data.objects.remove(obj, do_unlink=True)
	path = TEX_DIR / "hs_props_paint.png"
	if not path.exists():
		raise SystemExit("missing %s: build_hs_public_props.py paints it" % path)
	material = image_material("hs_props_paint", bpy.data.images.load(str(path)))

	objects = {}
	tris = {}
	outside = []
	for kind in ORDER:
		k = BUILDERS[kind]()
		if not check_fits(k, kind):
			outside.append(kind)
		mesh_name = "kit__%s__paint" % kind
		mesh = k.to_mesh(bpy, mesh_name, material)
		obj = bpy.data.objects.new(mesh_name, mesh)
		scene.collection.objects.link(obj)
		objects[kind] = obj
		tris[kind] = len(mesh.polygons)
		print("[hs-street-props] %-16s %5d triangles" % (kind, tris[kind]))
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
	print("[hs-street-props] %d kinds, %d triangles -> %s" % (len(ORDER), sum(tris.values()), GLB))
	if preview:
		render_previews(scene, objects, preview)


def render_previews(scene, objects: dict, prefix: str) -> None:
	"""Workbench stills (textured, studio light): each kind on a floor, from two sides."""
	x = 0.0
	spots = {}
	for kind, obj in objects.items():
		b = BOXES[kind]
		x += -b[0] + 1.0
		obj.location = Vector((x, 0.0, 0.0))
		spots[kind] = (Vector((x + (b[0] + b[3]) / 2, -(b[2] + b[5]) / 2, (b[1] + b[4]) / 2)), max(b[3] - b[0], b[4] - b[1], (b[5] - b[2]) * 0.6))
		x += b[3] + 1.0
	floor_mesh = bpy.data.meshes.new("PreviewFloor")
	floor_mesh.from_pydata([(-3, 6, 0), (x + 3, 6, 0), (x + 3, -20, 0), (-3, -20, 0)], [], [(0, 3, 2, 1)])
	floor_mat = bpy.data.materials.new("PreviewFloor")
	floor_mat.diffuse_color = (0.45, 0.45, 0.5, 1.0)
	floor_mesh.materials.append(floor_mat)
	scene.collection.objects.link(bpy.data.objects.new("PreviewFloor", floor_mesh))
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
	cam.lens = 50
	scene.render.resolution_x, scene.render.resolution_y = (900, 800)
	for kind, (target, reach) in spots.items():
		for tag, yaw in (("a", 32.0), ("b", 212.0)):
			for other, obj in objects.items():
				obj.hide_render = other != kind
			a = math.radians(yaw)
			pt = math.radians(14.0)
			cam_obj.location = target + Vector((math.sin(a) * math.cos(pt), -math.cos(a) * math.cos(pt), math.sin(pt))) * (reach * 2.1 + 0.6)
			cam_obj.rotation_euler = (target - cam_obj.location).normalized().to_track_quat("-Z", "Y").to_euler()
			scene.render.filepath = "%s_%s_%s.png" % (prefix, kind, tag)
			bpy.ops.render.render(write_still=True)


main()
