"""High Street's office and back-room props at the art bar (#722 drinks cabinet,
#723 trophy case, #724 counting table, #730 archive box stack, #732 cash trolley,
#733 coat stand, #734 money pallet), and the two scripted obstacles that were
boxes drawn in code (#718 the deposit hall clerk's desk, #726 the tellers' gate).

One function per piece, each returning an hs_props_kit.Kit; build_hs_public_props.py
builds, checks and exports them with the public-room props (one file, one painted
sheet). Game space: +y up, +z the front, the origin on the floor in the footprint's
middle. The seven dressing kinds keep GBPolishKit's footprints (HSDressing plans
and collides them); the desk and the gate fill their obstacles' boxes.
"""
import math

from hs_props_kit import B, Kit, rot

# kind -> footprint (x, height, z): GBPolishKit.KINDS for the dressing kinds, the collider for the two obstacles.
SIZES = {
	"drinks_cabinet": (1.3, 1.7, 0.5), "trophy_case": (1.4, 1.9, 0.5), "count_table": (2.0, 1.0, 1.0), "box_stack": (0.7, 0.95, 0.5),
	"cash_trolley": (1.1, 1.15, 0.65), "coat_stand": (0.5, 1.85, 0.5), "money_pallet": (1.2, 1.05, 1.0),
	"deposit_desk": (2.4, 1.0, 0.8), "teller_gate": (2.0, 2.4, 0.15),
}
# What stands on the desk may rise above its collider (a lamp, a bell): this much.
DESK_TOPPING = 0.5


def spun(degrees: float, x: float, z: float) -> tuple:
	"""The floor offset (x, z) turned about the vertical, as rot("y", degrees) turns a box."""
	v = rot("y", degrees) @ B((x, 0.0, z))
	return (v.x, -v.y)


def knob(k: Kit, at, r: float = 0.018, sw: str = "brass") -> None:
	"""A dome on a face looking +z."""
	k.lathe([(r, 0.0), (r * 0.75, r * 0.5), (0.0, r * 0.75)], sw, 6, c=at, xf=rot("x", 90), grad=(0.55, 0.9), cap_bottom=False)


def foot(k: Kit, x: float, z: float, h: float = 0.06, r: float = 0.04) -> None:
	k.lathe([(r * 0.6, 0.0), (r, h * 0.5), (r * 0.7, h)], "brass", 5, c=(x, 0.0, z), grad=(0.1, 0.85), cap_bottom=False, cap_top=False)


def bottle(k: Kit, at, sw: str, h: float = 0.27, r: float = 0.036, cap: str = "brass") -> None:
	k.lathe([(r * 0.9, 0.0), (r, 0.02), (r, h * 0.55), (r * 0.4, h * 0.74), (r * 0.4, h * 0.93)], sw, 6, c=at, grad=(0.2, 1.0), cap_top=False)
	k.lathe([(r * 0.46, h * 0.93), (r * 0.46, h), (0.0, h)], cap, 6, c=at, grad=(0.5, 0.9), cap_bottom=False)


def wad(k: Kit, c, s, band: str = "enamel_cream", xf=None) -> None:
	"""A banded brick of notes, its band across the middle."""
	k.rbox(c, s, 0.008, "cash", 1, False, xf=xf, grad=(0.25, 1.0))
	k.rbox(c, (s[0] * 0.24, s[1] + 0.006, s[2] + 0.006), 0.0, band, 1, False, xf=xf, grad=(0.5, 0.95))


def sack(k: Kit, at, r: float = 0.13, h: float = 0.3, sw: str = "cloth_cream") -> None:
	"""A tied coin sack."""
	k.lathe([(r * 0.7, 0.0), (r, h * 0.2), (r * 0.95, h * 0.58), (r * 0.36, h * 0.82), (r * 0.5, h)], sw, 6, c=at, grad=(0.15, 1.0))
	k.lathe([(r * 0.4, h * 0.79), (r * 0.44, h * 0.82), (r * 0.4, h * 0.85)], "enamel_coral", 6, c=at, grad=(0.5, 0.9), cap_bottom=False, cap_top=False)


def drinks_cabinet() -> Kit:
	"""A walnut cocktail cabinet against the wall: panelled doors on brass feet, a green marble top with a tray of
	tumblers and a row of bottles, a mirrored back with a shelf of more, a brass cornice."""
	k = Kit("drinks_cabinet")
	for sx in (-1, 1):
		for sz in (-1, 1):
			foot(k, sx * 0.56, sz * 0.18)
	k.rbox((0, 0.48, 0.0), (1.26, 0.84, 0.46), 0.03, "walnut", 1, False, grad=(0.1, 0.9))
	for sx in (-1, 1):
		k.rbox((sx * 0.305, 0.48, 0.232), (0.55, 0.66, 0.02), 0.012, "walnut_dark", 1, False, grad=(0.2, 0.95))
		k.rbox((sx * 0.305, 0.48, 0.24), (0.39, 0.50, 0.012), 0.008, "walnut", 1, False, grad=(0.3, 1.0))
		knob(k, (sx * 0.07, 0.52, 0.234), 0.02)
	k.rbox((0, 0.885, 0.0), (1.28, 0.03, 0.48), 0.008, "brass", 1, False, grad=(0.3, 0.9))
	k.rbox((0, 0.925, 0.0), (1.3, 0.05, 0.5), 0.016, "marble_green", 1, False, grad=(0.5, 1.0))
	# the back: side cheeks, a mirror, a shelf, a cornice
	for sx in (-1, 1):
		k.rbox((sx * 0.615, 1.30, -0.10), (0.05, 0.70, 0.28), 0.014, "walnut", 1, False, grad=(0.3, 1.0))
	k.rbox((0, 1.30, -0.215), (1.2, 0.70, 0.05), 0.0, "walnut_dark", 1, False, grad=(0.3, 0.9))
	k.rbox((0, 1.30, -0.186), (1.08, 0.58, 0.012), 0.004, "glass_pale", 1, False, grad=(0.2, 1.0))
	k.rbox((0, 1.30, -0.09), (1.19, 0.03, 0.24), 0.008, "walnut", 1, False, grad=(0.5, 1.0))
	k.rbox((0, 1.67, -0.09), (1.3, 0.06, 0.32), 0.02, "brass", 1, False, grad=(0.3, 0.95))
	# on the marble: a brass tray of tumblers, an ice bucket, bottles
	k.rbox((-0.36, 0.957, 0.09), (0.36, 0.014, 0.2), 0.005, "brass", 1, False, grad=(0.5, 0.9))
	for i in range(3):
		k.lathe([(0.026, 0.0), (0.032, 0.075), (0.027, 0.075), (0.0, 0.03)], "glass_pale", 5, c=(-0.47 + i * 0.11, 0.964, 0.09 + 0.03 * (i % 2)),
			grad=(0.4, 1.0))
	k.lathe([(0.05, 0.0), (0.065, 0.11), (0.07, 0.12), (0.06, 0.12), (0.0, 0.09)], "brass", 6, c=(0.47, 0.95, 0.10), grad=(0.3, 0.95))
	for i, sw in enumerate(("glass_dark", "amber", "ceramic_jade", "amber")):
		bottle(k, (-0.08 + i * 0.125, 0.95, -0.02 + 0.05 * (i % 2)), sw, 0.26 + 0.03 * (i % 3))
	# on the shelf: a decanter and three more
	k.lathe([(0.05, 0.0), (0.062, 0.03), (0.055, 0.10), (0.02, 0.14), (0.02, 0.18), (0.03, 0.19), (0.0, 0.215)], "amber", 8, c=(-0.42, 1.315, -0.09),
		grad=(0.3, 1.0))
	for i, sw in enumerate(("enamel_coral", "glass_dark", "amber", "ceramic_jade")):
		bottle(k, (-0.15 + i * 0.2, 1.315, -0.09), sw, 0.24 + 0.03 * ((i + 1) % 2), 0.034)
	return k


def trophy_case() -> Kit:
	"""A walnut and brass display case against the wall: drawers below, and above a plum velvet back with two glass
	shelves of cups, a shield and a rosette."""
	k = Kit("trophy_case")
	k.rbox((0, 0.04, 0.0), (1.4, 0.08, 0.5), 0.012, "walnut_dark", 1, False, grad=(0.05, 0.5))
	k.rbox((0, 0.47, 0.0), (1.36, 0.78, 0.46), 0.025, "walnut", 1, False, grad=(0.15, 0.95))
	for sx in (-1, 1):
		for y in (0.29, 0.65):
			k.rbox((sx * 0.33, y, 0.232), (0.60, 0.30, 0.02), 0.012, "walnut_dark", 1, False, grad=(0.25, 0.95))
			k.rbox((sx * 0.33, y, 0.238), (0.2, 0.03, 0.022), 0.008, "brass", 1, False, grad=(0.4, 0.95))
	k.rbox((0, 0.885, 0.0), (1.4, 0.05, 0.5), 0.014, "brass", 1, False, grad=(0.3, 0.95))
	# the case: a velvet back, brass posts, glass cheeks and shelves, a brass cap
	k.rbox((0, 1.375, -0.21), (1.34, 0.93, 0.06), 0.0, "velvet_plum", 1, False, grad=(0.15, 1.0))
	for sx in (-1, 1):
		k.rbox((sx * 0.67, 1.375, 0.215), (0.05, 0.93, 0.05), 0.012, "brass", 1, False, grad=(0.2, 0.95))
		k.rbox((sx * 0.675, 1.375, 0.0), (0.014, 0.9, 0.38), 0.0, "glass_pale", 1, False, grad=(0.2, 1.0))
	k.rbox((0, 1.36, 0.0), (1.3, 0.02, 0.42), 0.0, "glass_pale", 1, False, grad=(0.7, 1.0))
	k.rbox((0, 1.868, 0.0), (1.4, 0.055, 0.5), 0.016, "brass", 1, False, grad=(0.3, 0.95))
	# the lower shelf: the big cup, a shield, a silver bowl
	cup = [(0.075, 0.0), (0.075, 0.025), (0.022, 0.045), (0.022, 0.10), (0.07, 0.15), (0.105, 0.30), (0.095, 0.31)]
	k.lathe(cup, "brass", 8, c=(0, 0.91, 0.02), grad=(0.2, 1.0))
	for sx in (-1, 1):
		k.tube([(sx * 0.085, 1.19, 0.02), (sx * 0.15, 1.18, 0.02), (sx * 0.155, 1.11, 0.02), (sx * 0.075, 1.07, 0.02)], 0.012, "brass", 5, grad=(0.4, 0.95),
			caps=False)
	k.rbox((-0.42, 1.08, -0.10), (0.24, 0.30, 0.03), 0.012, "walnut_dark", 1, False, xf=rot("x", -12), grad=(0.3, 1.0))
	k.lathe([(0.075, 0.0), (0.06, 0.012), (0.0, 0.016)], "brass", 8, c=(-0.42, 1.09, -0.078), xf=rot("x", 78), grad=(0.4, 0.95), cap_bottom=False)
	k.lathe([(0.05, 0.0), (0.05, 0.015), (0.02, 0.03), (0.02, 0.05), (0.10, 0.11), (0.105, 0.12), (0.09, 0.12), (0.0, 0.07)], "steel", 8,
		c=(0.42, 0.91, 0.02), grad=(0.2, 1.0))
	# the upper shelf: three cups and a rosette
	for x, sw, s in ((-0.4, "steel", 0.62), (0.0, "brass", 0.74), (0.4, "brass", 0.56)):
		k.lathe([(r * s, y * s) for r, y in cup], sw, 7, c=(x, 1.37, 0.0), grad=(0.2, 1.0))
	k.lathe([(0.06, 0.0), (0.045, 0.012), (0.0, 0.014)], "enamel_coral", 8, c=(0.2, 1.50, -0.178), xf=rot("x", 90), grad=(0.4, 0.95), cap_bottom=False)
	k.lathe([(0.03, 0.0), (0.02, 0.01), (0.0, 0.012)], "brass", 6, c=(0.2, 1.50, -0.164), xf=rot("x", 90), grad=(0.5, 0.95), cap_bottom=False)
	for dx in (-0.018, 0.018):
		k.rbox((0.2 + dx, 1.43, -0.176), (0.028, 0.1, 0.006), 0.0, "enamel_coral", 1, False, xf=rot("z", dx * 500), grad=(0.3, 0.8))
	return k


def count_table() -> Kit:
	"""The counting table: a baize top in a walnut rim on steel legs, two note counters, banded stacks of notes,
	a tray of rolled coins, and coin sacks on the shelf underneath."""
	k = Kit("count_table")
	for sx in (-1, 1):
		for sz in (-1, 1):
			k.rbox((sx * 0.9, 0.345, sz * 0.42), (0.07, 0.69, 0.07), 0.014, "steel", 1, False, grad=(0.05, 0.9))
	k.rbox((0, 0.2, 0.0), (1.86, 0.04, 0.9), 0.01, "steel", 1, False, grad=(0.3, 0.8))
	k.rbox((0, 0.72, 0.0), (1.98, 0.06, 0.98), 0.018, "walnut", 1, False, grad=(0.4, 1.0))
	k.rbox((0, 0.752, 0.0), (1.84, 0.012, 0.84), 0.0, "velvet_jade", 1, False, grad=(0.7, 1.0))
	top = 0.758
	for sx in (-1, 1):  # the note counters: a cream body, a dark hopper with a wad in it, a screen, two buttons
		x = sx * 0.56
		k.rbox((x, top + 0.095, -0.2), (0.36, 0.19, 0.32), 0.035, "enamel_cream", 1, True, grad=(0.2, 1.0))
		k.rbox((x, top + 0.2, -0.25), (0.26, 0.035, 0.2), 0.008, "rubber", 1, False, xf=rot("x", -14), grad=(0.3, 1.0))
		wad(k, (x, top + 0.215, -0.25), (0.16, 0.03, 0.075), xf=rot("x", -14))
		k.rbox((x - 0.06, top + 0.11, -0.036), (0.15, 0.07, 0.012), 0.004, "glass_dark", 1, False, grad=(0.3, 1.0))
		for i, sw in enumerate(("enamel_coral", "ceramic_jade")):
			knob(k, (x + 0.07 + i * 0.05, top + 0.11, -0.04), 0.016, sw)
	for i in range(6):  # banded stacks along the front
		h = 0.05 + 0.03 * (i % 3)
		wad(k, (-0.8 + i * 0.32, top + h / 2, 0.3), (0.17, h, 0.085), xf=rot("y", (i % 2) * 14 - 5))
	k.rbox((0.0, top + 0.012, 0.02), (0.3, 0.024, 0.2), 0.006, "brass", 1, False, grad=(0.4, 0.9))
	for i in range(4):  # rolled coins on the tray
		k.lathe([(0.02, 0.0), (0.02, 0.15)], "brass" if i % 2 else "steel", 5, c=(-0.105 + i * 0.07, top + 0.044, 0.095), xf=rot("x", -90),
			grad=(0.4, 0.95))
	for x, r in ((-0.6, 0.15), (-0.2, 0.13), (0.28, 0.15), (0.66, 0.12)):
		sack(k, (x, 0.22, -0.06 if x < 0 else 0.1), r, 0.34)
	return k


def box_stack() -> Kit:
	"""Three archive boxes, a little askew: lipped lids, hand holes, labels with a coral stripe; the top lid sits
	ajar on a sheaf of papers."""
	k = Kit("box_stack")
	y = 0.0
	for i, turn in enumerate((3.0, -4.0, 2.0)):
		x = 0.012 * (i - 1)
		t = rot("y", turn)
		k.rbox((x, y + 0.13, 0.0), (0.6, 0.26, 0.4), 0.012, "cardboard", 1, False, xf=t, grad=(0.1, 0.9), y_range=(y, y + 0.31))
		hx, hz = spun(turn, 0.0, 0.2)
		for back in (1, -1):  # a hand hole in each long side
			k.rbox((x + back * hx, y + 0.168, back * hz), (0.13, 0.04, 0.008), 0.0, "rubber", 1, False, xf=t, grad=(0.3, 0.6))
		lx, lz = spun(turn, -0.17, 0.2)
		k.rbox((x + lx, y + 0.09, lz), (0.2, 0.09, 0.008), 0.0, "enamel_cream", 1, False, xf=t, grad=(0.6, 0.95))
		k.rbox((x + lx, y + 0.118, lz), (0.2, 0.022, 0.012), 0.0, "enamel_coral", 1, False, xf=t, grad=(0.5, 0.9))
		if i < 2:
			k.rbox((x, y + 0.28, 0.0), (0.63, 0.06, 0.43), 0.012, "cardboard", 1, False, xf=t, grad=(0.55, 1.0), y_range=(y, y + 0.31))
		y += 0.31
	# the top box: papers showing, its lid ajar
	k.rbox((0.012, y - 0.045, 0.0), (0.54, 0.02, 0.34), 0.0, "enamel_cream", 1, False, xf=rot("y", 2), grad=(0.7, 1.0))
	k.rbox((0.012, y - 0.022, 0.0), (0.63, 0.05, 0.43), 0.012, "cardboard", 1, False, xf=rot("y", -4) @ rot("x", -4), grad=(0.55, 1.0))
	return k


def cash_trolley() -> Kit:
	"""A bank's cash trolley: two steel decks on four posts and rubber castors, a brass push handle, bricks of
	notes and a jade cash box above, coin sacks below."""
	k = Kit("cash_trolley")
	for y in (0.22, 0.74):
		k.rbox((0.03, y, 0.0), (1.0, 0.045, 0.6), 0.014, "steel", 1, False, grad=(0.3, 0.9))
		k.rbox((0.03, y + 0.04, 0.0), (0.94, 0.012, 0.54), 0.0, "rubber", 1, False, grad=(0.5, 0.9))
	for sx in (-1, 1):
		for sz in (-1, 1):
			x = 0.03 + sx * 0.45
			k.tube([(x, 0.13, sz * 0.27), (x, 0.84, sz * 0.27)], 0.02, "steel", 6, grad=(0.1, 0.95))
			k.lathe([(0.0, -0.02), (0.05, -0.02), (0.055, 0.0), (0.05, 0.02), (0.0, 0.02)], "rubber", 8, c=(x, 0.055, sz * 0.27), xf=rot("x", 90),
				grad=(0.2, 0.9))
			k.rbox((x, 0.12, sz * 0.27), (0.05, 0.03, 0.05), 0.0, "steel", 1, False, grad=(0.2, 0.6))
	# the push handle, at the -x end
	k.tube([(-0.42, 0.84, -0.27), (-0.49, 1.02, -0.27), (-0.51, 1.10, -0.2), (-0.51, 1.10, 0.2), (-0.49, 1.02, 0.27), (-0.42, 0.84, 0.27)], 0.02, "brass", 6,
		grad=(0.3, 0.95), caps=False)
	# the load
	top = 0.786
	for i in range(5):
		layers = 2 if i % 2 == 0 else 1
		for j in range(layers):
			wad(k, (-0.22 + 0.15 * i, top + 0.045 + j * 0.09, -0.1 + 0.05 * (i % 2)), (0.13, 0.085, 0.2), xf=rot("y", 6 * (i % 3) - 6))
	k.rbox((0.3, top + 0.07, 0.15), (0.3, 0.14, 0.2), 0.02, "ceramic_jade", 1, True, grad=(0.2, 1.0))
	k.rbox((0.3, top + 0.146, 0.15), (0.1, 0.014, 0.03), 0.004, "brass", 1, False, grad=(0.5, 0.9))
	knob(k, (0.3, top + 0.08, 0.25), 0.016)
	for i, r in enumerate((0.13, 0.14, 0.12)):
		sack(k, (-0.26 + 0.3 * i, 0.268, 0.03 * (i % 2 * 2 - 1)), r, 0.32)
	return k


def coat_stand() -> Kit:
	"""A turned walnut coat stand on a weighted base, brass hooks and a ball finial; a cream mackintosh hangs from
	one hook, a plum scarf from another, and a bowler sits on a third."""
	k = Kit("coat_stand")
	k.lathe([(0.21, 0.0), (0.22, 0.015), (0.2, 0.04), (0.08, 0.07), (0.045, 0.11)], "walnut_dark", 12, grad=(0.05, 0.8), cap_top=False)
	k.lathe([(0.045, 0.11), (0.03, 0.2), (0.042, 0.42), (0.026, 0.5), (0.026, 1.1), (0.04, 1.18), (0.026, 1.26), (0.026, 1.58), (0.045, 1.64), (0.03, 1.70)],
		"walnut", 8, grad=(0.1, 1.0), cap_bottom=False, cap_top=False)
	k.lathe([(0.03, 1.70), (0.05, 1.735), (0.052, 1.77), (0.03, 1.81), (0.0, 1.83)], "brass", 8, grad=(0.3, 0.95), cap_bottom=False)
	for i in range(4):
		a = math.pi / 2 * i + math.pi / 4
		dx, dz = math.cos(a), math.sin(a)
		k.tube([(dx * 0.03, 1.56, dz * 0.03), (dx * 0.13, 1.60, dz * 0.13), (dx * 0.19, 1.67, dz * 0.19), (dx * 0.185, 1.72, dz * 0.185)],
			[0.014, 0.013, 0.012, 0.016], "brass", 5, grad=(0.3, 0.95))
	a = math.pi / 4
	hx, hz = math.cos(a) * 0.17, math.sin(a) * 0.17
	# the mackintosh, on the front-right hook: a flat drape flaring to its hem, a belt, sleeves, a collar
	t = rot("y", -45)
	cx, cz = hx * 0.72, hz * 0.72
	drape = [(0.132, 0.0), (0.136, 0.03), (0.118, 0.34), (0.108, 0.44), (0.112, 0.62), (0.128, 0.80), (0.10, 0.88), (0.04, 0.93), (0.03, 0.97)]
	k.lathe(drape, "cloth_cream", 8, c=(cx, 0.66, cz), scale=(1.0, 0.44), xf=t, grad=(0.1, 1.0))
	k.lathe([(0.112, 0.40), (0.116, 0.43), (0.112, 0.46)], "walnut", 8, c=(cx, 0.66, cz), scale=(1.0, 0.46), xf=t, grad=(0.4, 0.9), cap_bottom=False,
		cap_top=False)
	k.rbox((cx, 1.48, cz), (0.004, 0.05, 0.004), 0.0, "brass", 1, False, xf=t, grad=(0.5, 0.9))
	for side in (-1, 1):
		ax, az = spun(-45, side * 0.128, 0.0)
		k.tube([(cx + ax * 0.9, 1.50, cz + az * 0.9), (cx + ax, 1.30, cz + az), (cx + ax, 0.98, cz + az)], [0.03, 0.036, 0.032], "cloth_cream", 5,
			grad=(0.15, 0.95))
		lx, lz = spun(-45, side * 0.04, 0.052)
		k.rbox((cx + lx, 1.50, cz + lz), (0.07, 0.13, 0.012), 0.004, "cloth_cream", 1, False, xf=t @ rot("z", side * -24), grad=(0.75, 1.0))
	# the scarf, on the back-left hook
	k.rbox((-hx * 0.95, 1.40, -hz * 0.95), (0.07, 0.5, 0.03), 0.012, "velvet_plum", 1, True, xf=rot("y", -45), grad=(0.2, 1.0))
	k.rbox((-hx * 0.95 + 0.03, 1.32, -hz * 0.95 + 0.03), (0.07, 0.36, 0.03), 0.012, "velvet_plum", 1, True, xf=rot("y", -45), grad=(0.2, 0.9))
	# the bowler, on the front-left hook
	bx, bz = -math.cos(a) * 0.14, math.sin(a) * 0.14
	k.lathe([(0.105, 0.0), (0.11, 0.008), (0.075, 0.016), (0.078, 0.07), (0.055, 0.105), (0.0, 0.115)], "rubber", 10, c=(bx, 1.72, bz), xf=rot("z", 14),
		grad=(0.2, 1.0))
	k.lathe([(0.079, 0.02), (0.081, 0.035), (0.079, 0.05)], "velvet_plum", 10, c=(bx, 1.72, bz), xf=rot("z", 14), grad=(0.5, 0.9), cap_bottom=False,
		cap_top=False)
	return k


def money_pallet() -> Kit:
	"""A pallet of money: banded bricks of notes three layers deep on a wooden pallet, strapped, with a coral
	tally tag; the top layer is a brick short and one sits askew."""
	k = Kit("money_pallet")
	for z in (-0.42, 0.0, 0.42):
		k.rbox((0, 0.05, z), (1.18, 0.1, 0.12), 0.008, "trunk", 1, False, grad=(0.05, 0.6))
	for i in range(5):
		k.rbox((-0.5 + i * 0.25, 0.122, 0.0), (0.2, 0.035, 0.98), 0.008, "cardboard", 1, False, grad=(0.4, 0.9))
	base = 0.14
	bw, bh, bd = 0.335, 0.26, 0.42
	for layer in range(3):
		for ix in range(3):
			for iz in range(2):
				if layer == 2 and ix == 2 and iz == 1:
					continue
				askew = 9.0 if (layer == 2 and ix == 0 and iz == 1) else 0.0
				c = ((ix - 1) * (bw + 0.02), base + bh / 2 + layer * (bh + 0.012), (iz - 0.5) * (bd + 0.02))
				k.rbox(c, (bw, bh, bd), 0.02, "cash", 1, False, xf=rot("y", askew), grad=(0.15, 1.0), y_range=(base, base + 0.84))
				k.rbox(c, (bw * 0.3, bh + 0.008, bd + 0.008), 0.0, "enamel_cream", 1, False, xf=rot("y", askew), grad=(0.4, 0.95),
					y_range=(base, base + 0.84))
	for x in (-0.36, 0.0):  # the straps over the two full columns
		k.rbox((x, base + 0.41, 0.0), (0.05, 0.835, 0.905), 0.0, "steel", 1, False, grad=(0.3, 0.9))
	k.rbox((0.36, base + 0.36, 0.447), (0.2, 0.14, 0.008), 0.0, "enamel_coral", 1, False, xf=rot("z", -6), grad=(0.5, 0.95))
	k.rbox((0.36, base + 0.37, 0.452), (0.13, 0.03, 0.004), 0.0, "enamel_cream", 1, False, xf=rot("z", -6), grad=(0.7, 0.95))
	return k


def deposit_desk() -> Kit:
	"""The deposit hall clerk's desk (#718): a walnut counter with a panelled front and a brass foot rail, a green
	marble top; on it a banker's lamp, the open register, a brass bell and a pen in its stand."""
	k = Kit("deposit_desk")
	k.rbox((0, 0.05, 0.0), (2.38, 0.1, 0.78), 0.012, "walnut_dark", 1, False, grad=(0.05, 0.5))
	k.rbox((0, 0.51, -0.01), (2.34, 0.84, 0.72), 0.03, "walnut", 1, False, grad=(0.15, 0.95))
	for i in range(3):  # the customers' side: three panels in brass rules
		x = -0.76 + i * 0.76
		k.rbox((x, 0.52, 0.352), (0.66, 0.62, 0.016), 0.01, "brass", 1, False, grad=(0.2, 0.95))
		k.rbox((x, 0.52, 0.358), (0.6, 0.56, 0.02), 0.012, "walnut_dark", 1, False, grad=(0.2, 0.95))
		k.rbox((x, 0.52, 0.372), (0.4, 0.36, 0.012), 0.0, "iron_green", 1, False, grad=(0.2, 1.0))
	k.tube([(-1.12, 0.17, 0.375), (1.12, 0.17, 0.375)], 0.022, "brass", 6, grad=(0.3, 0.95))
	for x in (-1.1, 0.0, 1.1):
		k.rbox((x, 0.17, 0.362), (0.04, 0.05, 0.03), 0.0, "brass", 1, False, grad=(0.3, 0.9))
	k.rbox((0, 0.945, 0.0), (2.36, 0.03, 0.78), 0.008, "brass", 1, False, grad=(0.3, 0.9))
	k.rbox((0, 0.978, 0.0), (2.4, 0.044, 0.8), 0.014, "marble_green", 1, False, grad=(0.5, 1.0))
	top = 1.0
	# the clerk's side: a kneehole and two drawers
	k.rbox((0, 0.5, -0.366), (0.8, 0.7, 0.03), 0.0, "rubber", 1, False, grad=(0.2, 0.6))
	for sx in (-1, 1):
		for y in (0.36, 0.7):
			k.rbox((sx * 0.78, y, -0.372), (0.56, 0.28, 0.016), 0.01, "walnut_dark", 1, False, grad=(0.25, 0.95))
			k.rbox((sx * 0.78, y, -0.384), (0.16, 0.026, 0.016), 0.0, "brass", 1, False, grad=(0.4, 0.95))
	# the banker's lamp
	k.lathe([(0.09, 0.0), (0.095, 0.012), (0.03, 0.03), (0.016, 0.05), (0.016, 0.27)], "brass", 8, c=(-0.78, top, 0.05), grad=(0.2, 0.95), cap_top=False)
	k.tube([(-0.78, top + 0.27, 0.05), (-0.78, top + 0.31, 0.08), (-0.78, top + 0.33, 0.12)], 0.014, "brass", 5, grad=(0.5, 0.95), caps=False)
	k.rbox((-0.78, top + 0.33, 0.13), (0.34, 0.09, 0.15), 0.035, "ceramic_jade", 1, True, grad=(0.35, 1.0))
	k.rbox((-0.78, top + 0.287, 0.13), (0.3, 0.012, 0.11), 0.0, "enamel_cream", 1, False, grad=(0.85, 1.0))
	# the register: open, on a leather blotter, a ribbon down the gutter
	k.rbox((0.0, top + 0.006, 0.02), (0.74, 0.012, 0.5), 0.004, "leather_dark", 1, False, grad=(0.5, 0.9))
	for sx in (-1, 1):
		k.rbox((sx * 0.155, top + 0.03, 0.02), (0.3, 0.036, 0.4), 0.012, "enamel_cream", 1, True, xf=rot("z", sx * 3.0), grad=(0.6, 1.0))
		for j in range(3):
			k.rbox((sx * 0.155, top + 0.0495 + 0.0005 * j, 0.13 - j * 0.1), (0.22, 0.002, 0.012), 0.0, "rubber", 1, False, xf=rot("z", sx * 3.0),
				grad=(0.5, 0.7))
	k.rbox((0.0, top + 0.042, 0.02), (0.02, 0.01, 0.42), 0.0, "enamel_coral", 1, False, grad=(0.5, 0.9))
	# the bell and the pen stand
	k.lathe([(0.07, 0.0), (0.072, 0.012), (0.06, 0.02), (0.055, 0.05), (0.03, 0.075), (0.0, 0.08)], "brass", 10, c=(0.72, top, 0.2), grad=(0.25, 1.0))
	k.lathe([(0.012, 0.08), (0.012, 0.095), (0.0, 0.1)], "rubber", 6, c=(0.72, top, 0.2), grad=(0.4, 0.8), cap_bottom=False)
	k.rbox((0.86, top + 0.02, -0.12), (0.2, 0.04, 0.1), 0.012, "walnut_dark", 1, False, grad=(0.4, 1.0))
	k.tube([(0.83, top + 0.04, -0.12), (0.76, top + 0.2, -0.16)], [0.008, 0.005], "enamel_coral", 5, grad=(0.3, 1.0))
	k.lathe([(0.03, 0.0), (0.034, 0.04), (0.0, 0.04)], "glass_dark", 6, c=(0.91, top + 0.04, -0.12), grad=(0.4, 0.9))
	return k


def teller_gate() -> Kit:
	"""The tellers' gate (#726): a wide walnut staff gate, the same on both faces: two panelled lower halves with
	a brass kick plate, frosted panes behind a brass grille above, a middle post, a brass push plate and pull on
	its free edge (+x). It fills its collider (2.0 x 2.4 x 0.15) and hinges on -x."""
	k = Kit("teller_gate")
	w, h = 1.98, 2.38
	for x, t in ((-(w / 2 - 0.07), 0.14), (0.0, 0.12), (w / 2 - 0.07, 0.14)):  # the stiles and the middle post
		k.rbox((x, h / 2 + 0.01, 0.0), (t, h, 0.11), 0.014, "walnut", 1, False, grad=(0.1, 1.0))
	for y, t in ((0.11, 0.2), (1.12, 0.14), (h - 0.07, 0.16)):  # the rails
		k.rbox((0, y, 0.0), (w - 0.26, t, 0.1), 0.012, "walnut", 1, False, grad=(0.2, 1.0), y_range=(0.0, h))
	k.rbox((0, 0.62, 0.0), (w - 0.26, 0.86, 0.07), 0.0, "walnut_dark", 1, False, grad=(0.15, 0.9))
	k.rbox((0, 1.75, 0.0), (w - 0.26, 1.14, 0.03), 0.0, "glass_pale", 1, False, grad=(0.15, 1.0))
	for face in (-1, 1):
		z = face * 0.058
		for sx in (-1, 1):
			k.rbox((sx * 0.46, 0.64, face * 0.04), (0.6, 0.6, 0.02), 0.012, "walnut", 1, False, grad=(0.3, 1.0))
			for i in range(4):  # the grille
				x = sx * (0.16 + i * 0.2)
				k.tube([(x, 1.19, face * 0.03), (x, 2.23, face * 0.03)], 0.014, "brass", 5, grad=(0.2, 0.95), caps=False)
		k.rbox((0, 0.13, z), (w - 0.3, 0.16, 0.008), 0.004, "brass", 1, False, grad=(0.3, 0.95))
		k.rbox((0, 1.72, face * 0.03), (w - 0.28, 0.03, 0.03), 0.008, "brass", 1, False, grad=(0.4, 0.95))
		k.rbox((w / 2 - 0.07, 1.02, z), (0.09, 0.3, 0.01), 0.004, "brass", 1, False, grad=(0.3, 0.95))
		k.tube([(w / 2 - 0.07, 0.95, face * 0.05), (w / 2 - 0.07, 0.95, face * 0.063), (w / 2 - 0.07, 1.09, face * 0.063), (w / 2 - 0.07, 1.09, face * 0.05)],
			0.011, "brass", 5, grad=(0.4, 0.95), caps=False)
	for y in (0.3, 1.2, 2.1):  # the hinges' knuckles
		k.lathe([(0.0, -0.07), (0.022, -0.06), (0.022, 0.06), (0.0, 0.07)], "brass", 6, c=(-w / 2 + 0.012, y, 0.0), grad=(0.3, 0.95))
	return k


BUILDERS = {"drinks_cabinet": drinks_cabinet, "trophy_case": trophy_case, "count_table": count_table, "box_stack": box_stack,
	"cash_trolley": cash_trolley, "coat_stand": coat_stand, "money_pallet": money_pallet, "deposit_desk": deposit_desk, "teller_gate": teller_gate}
# Left to right in the preview's row.
ORDER = ["drinks_cabinet", "trophy_case", "count_table", "box_stack", "cash_trolley", "coat_stand", "money_pallet", "deposit_desk", "teller_gate"]
