"""High Street's four everywhere-seen room props and eight more interior kinds at the
art bar: #706 desk with drawers, #705 fern, #731 filing cabinet, #719 records
shelf, #761 parcel cage, #758 canteen serving counter, and six ceiling pieces,
#784 pendant, #783 hanging lantern, #782 vent, #781 caged bulkhead lamp, #780
sprinkler head, #779 cable tray. Built in Blender, headless:

	blender -b --python tools/blender/build_hs_public_props_4.py [-- --preview=PREFIX]

The fourth props file (hs_props_parts.py has the rules and the build). A floor kind
keeps its stand-in's footprint (the collider HSDressing plans); the desk's lamp and
telephone stand above its top, and the fern's fronds arch out past its pot, as the
stand-ins' did. A ceiling kind (ovh_<kind>, HSOverheads' kind) has its origin on the
ceiling and hangs inside HSOverheads.KINDS' box, so every head still walks under it.

Writes:
  assets/models/high_street/hs_public_props_4.glb
  art/high_street/hs_public_props_4.blend
"""
import math
import sys
from pathlib import Path

from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hs_props_kit import B, Kit, rot, swatch_uv  # noqa: E402
from hs_props_parts import Piece, build, can, disc, dome, flat_sheet  # noqa: E402

# kind -> the box it stays in, game space (x0, y0, z0, x1, y1, z1).
BOXES = {
	"desk_drawers": (-0.80, 0.0, -0.40, 0.80, 1.25, 0.40),
	"plant_fern": (-0.46, 0.0, -0.46, 0.46, 1.40, 0.46),
	"filing_cabinet": (-0.25, 0.0, -0.30, 0.25, 1.30, 0.30),
	"records_shelf": (-0.60, 0.0, -0.20, 0.60, 2.30, 0.20),
	"parcel_cage": (-0.60, 0.0, -0.45, 0.60, 1.70, 0.45),
	"serving_counter": (-1.50, 0.0, -0.425, 1.50, 1.20, 0.425),
	"ovh_pendant": (-0.22, -0.41, -0.22, 0.22, 0.0, 0.22),
	"ovh_lantern": (-0.15, -0.45, -0.15, 0.15, 0.0, 0.15),
	"ovh_vent": (-0.30, -0.08, -0.30, 0.30, 0.0, 0.30),
	"ovh_bulkhead": (-0.42, -0.18, -0.23, 0.42, 0.0, 0.23),
	"ovh_sprinkler": (-0.05, -0.12, -0.05, 0.05, 0.0, 0.05),
	"ovh_cable_tray": (-0.90, -0.21, -0.16, 0.90, 0.0, 0.16),
}
ORDER = ["desk_drawers", "plant_fern", "filing_cabinet", "records_shelf", "parcel_cage", "serving_counter",
	"ovh_pendant", "ovh_lantern", "ovh_vent", "ovh_bulkhead", "ovh_sprinkler", "ovh_cable_tray"]
HUNG = tuple(kind for kind in ORDER if kind.startswith("ovh_"))
UP = Matrix.Identity(4)
DOWN = rot("x", 180)
BACK = rot("x", -90)
# A ceiling piece is seen from below: its faces looking down take this much of the swatch's height
# (Kit.paint sinks a down face to half the gradient's foot), the rest its lit top.
UNDER = (1.5, 1.5)


def aim(k: Kit, faces: list, towards, sw: str, grad, soft: bool = True) -> None:
	"""Turns `faces` to look the way towards(face centre, Blender space) points, then paints them."""
	for f in faces:
		f.normal_update()
		if f.normal.dot(towards(f.calc_center_median())) < 0.0:
			f.normal_flip()
	k.paint(faces, sw, grad, soft)


def inward(c) -> callable:
	"""For aim(): towards the vertical through game point c (the inside of a shade)."""
	axis = B(c)
	return lambda at: Vector((axis.x - at.x, axis.y - at.y, 0.0))


def band(k: Kit, c, s, sw: str, across: str = "x", w: float = 0.025, proud: float = 0.004, xf=None) -> None:
	"""A string or a strap round a parcel (centre c, size s): a thin box a hair proud of it."""
	size = (w, s[1] + proud * 2, s[2] + proud * 2) if across == "x" else (s[0] + proud * 2, s[1] + proud * 2, w)
	k.rbox(c, size, 0.0, sw, xf=xf, grad=(0.3, 0.95))


# --- The four everywhere-seen kinds -------------------------------------------------------------------

def desk_drawers() -> Piece:
	"""A walnut partners' desk: two pedestals of three brass-pulled drawers, a kneehole drawer, a jade
	panel with the bank's brass seal on its back; on the leather blotter an open ledger, with a banker's
	lamp (lit), a coral telephone, an in-tray, a pen pot and a brass name plate."""
	p = Piece("desk_drawers")
	k = p.paint
	fz = 0.36
	for sx in (-1, 1):
		x = sx * 0.57
		k.rbox((x, 0.03, -0.01), (0.4, 0.06, 0.68), 0.0, "walnut_dark", grad=(0.1, 0.5))
		k.rbox((x, 0.385, -0.01), (0.44, 0.65, 0.74), 0.016, "walnut", 1, False, grad=(0.08, 1.0))
		for y in (0.17, 0.385, 0.6):
			k.rbox((x, y, fz + 0.008), (0.36, 0.185, 0.02), 0.006, "walnut_dark", 1, False, grad=(0.4, 1.0))
			k.tube([(x - 0.075, y + 0.03, fz + 0.016), (x - 0.06, y + 0.03, fz + 0.03), (x + 0.06, y + 0.03, fz + 0.03), (x + 0.075, y + 0.03, fz + 0.016)],
				0.009, "brass", 4, grad=(0.45, 0.95))
			k.rbox((x, y - 0.045, fz + 0.019), (0.12, 0.042, 0.004), 0.0, "brass", grad=(0.45, 0.9))
			k.rbox((x, y - 0.045, fz + 0.0215), (0.096, 0.026, 0.002), 0.0, "enamel_cream", grad=(0.65, 0.95))
	k.rbox((0.0, 0.745, 0.0), (1.6, 0.07, 0.79), 0.02, "walnut", 1, False, grad=(0.5, 1.0))
	k.rbox((0.0, 0.745, 0.396), (1.46, 0.022, 0.008), 0.0, "brass", grad=(0.45, 0.9))
	k.rbox((0.0, 0.655, 0.3), (0.7, 0.1, 0.05), 0.008, "walnut_dark", 1, False, grad=(0.4, 1.0))
	dome(k, (0.0, 0.655, 0.325), 0.024, "brass", 6)
	k.rbox((0.0, 0.44, -0.35), (0.72, 0.54, 0.03), 0.0, "walnut_dark", grad=(0.15, 0.9))
	k.rbox((0.0, 0.44, -0.3665), (0.58, 0.4, 0.004), 0.0, "velvet_jade", grad=(0.25, 0.95))
	disc(k, (0.0, 0.44, -0.3685), 0.1, 0.008, "brass", 10, grad=(0.35, 0.95), face=BACK)
	disc(k, (0.0, 0.44, -0.3765), 0.06, 0.004, "ceramic_jade", 8, grad=(0.5, 0.95), face=BACK)
	top = 0.78
	# the blotter and the ledger
	k.rbox((0.0, top + 0.003, 0.14), (0.66, 0.006, 0.42), 0.0, "velvet_jade", grad=(0.6, 0.95))
	for sx in (-1, 1):
		k.rbox((sx * 0.305, top + 0.005, 0.14), (0.05, 0.01, 0.42), 0.0, "leather", grad=(0.5, 0.95))
	k.rbox((0.0, top + 0.01, 0.14), (0.4, 0.008, 0.27), 0.0, "leather_dark", xf=rot("y", 4), grad=(0.5, 0.9))
	for sx in (-1, 1):
		k.rbox((sx * 0.097, top + 0.02, 0.14 - sx * 0.007), (0.185, 0.014, 0.25), 0.004, "enamel_cream", 1, False, xf=rot("y", 4), grad=(0.6, 1.0))
		for i in range(3):
			oz = -0.07 + i * 0.065
			k.rbox((sx * 0.097 + oz * 0.07, top + 0.0275, 0.14 - sx * 0.007 + oz), (0.13 if i % 2 == 0 else 0.1, 0.001, 0.012), 0.0, "rubber",
				xf=rot("y", 4), grad=(0.6, 0.9))
	k.tube([(0.2, top + 0.035, 0.2), (0.3, top + 0.014, 0.3)], [0.008, 0.005], "enamel_coral", 5, grad=(0.4, 1.0))  # a pen
	# the banker's lamp
	lx, lz = 0.54, -0.2
	k.lathe([(0.085, 0.0), (0.092, 0.012), (0.06, 0.03), (0.022, 0.045)], "brass", 10, c=(lx, top, lz), grad=(0.3, 0.95), cap_top=False)
	k.tube([(lx, top + 0.04, lz), (lx, top + 0.27, lz), (lx, top + 0.32, lz + 0.03), (lx, top + 0.335, lz + 0.09)], 0.012, "brass", 6, grad=(0.3, 0.95))
	k.lathe([(0.0, -0.17), (0.06, -0.165), (0.085, -0.12), (0.085, 0.12), (0.06, 0.165), (0.0, 0.17)], "ceramic_jade", 8, c=(lx, top + 0.345, lz + 0.12),
		scale=(0.72, 1.0), xf=rot("z", 90), grad=(0.3, 1.0))
	p.lamp.rbox((lx, top + 0.287, lz + 0.12), (0.27, 0.014, 0.1), 0.0, "enamel_cream")
	k.tube([(lx + 0.1, top + 0.3, lz + 0.12), (lx + 0.1, top + 0.21, lz + 0.12)], 0.004, "brass", 4, grad=(0.4, 0.9), caps=False)
	k.lathe([(0.0, 0.0), (0.012, 0.008), (0.0, 0.022)], "brass", 5, c=(lx + 0.1, top + 0.19, lz + 0.12), grad=(0.4, 0.95))
	# the telephone
	tx, tz = -0.52, -0.17
	k.rbox((tx, top + 0.045, tz), (0.21, 0.09, 0.17), 0.03, "enamel_coral", 1, True, grad=(0.2, 1.0))
	for sx in (-1, 1):
		k.rbox((tx + sx * 0.06, top + 0.1, tz - 0.02), (0.03, 0.03, 0.06), 0.008, "enamel_coral", 1, True, grad=(0.5, 1.0))
	k.tube([(tx - 0.12, top + 0.105, tz - 0.02), (tx - 0.085, top + 0.128, tz - 0.02), (tx + 0.085, top + 0.128, tz - 0.02), (tx + 0.12, top + 0.105, tz - 0.02)],
		[0.03, 0.02, 0.02, 0.03], "rubber", 6, grad=(0.5, 1.0))
	disc(k, (tx, top + 0.05, tz + 0.085), 0.052, 0.012, "enamel_cream", 10, grad=(0.5, 1.0))
	disc(k, (tx, top + 0.05, tz + 0.097), 0.02, 0.006, "brass", 6, grad=(0.5, 0.95))
	k.tube([(tx - 0.12, top + 0.09, tz - 0.02), (tx - 0.15, top + 0.02, tz + 0.02), (tx - 0.1, top + 0.012, tz + 0.1), (tx - 0.02, top + 0.012, tz + 0.12)],
		0.006, "rubber", 4, grad=(0.5, 0.9), caps=False)
	# the in-tray, the pen pot, the name plate
	ix, iz = -0.12, -0.23
	k.rbox((ix, top + 0.008, iz), (0.27, 0.016, 0.3), 0.0, "walnut_dark", grad=(0.5, 0.9))
	for dx, dz, sx_, sz_ in ((-0.129, 0.0, 0.012, 0.3), (0.129, 0.0, 0.012, 0.3), (0.0, -0.144, 0.27, 0.012)):
		k.rbox((ix + dx, top + 0.04, iz + dz), (sx_, 0.05, sz_), 0.0, "walnut_dark", grad=(0.5, 1.0))
	k.rbox((ix, top + 0.032, iz + 0.01), (0.22, 0.03, 0.26), 0.0, "enamel_cream", grad=(0.45, 0.95))
	flat_sheet(k, ix + 0.005, top + 0.052, iz + 0.012, 0.21, 0.26, -5, "enamel_cream", 4)
	px, pz = 0.3, -0.26
	k.lathe([(0.04, 0.0), (0.046, 0.01), (0.046, 0.1), (0.038, 0.1), (0.038, 0.06), (0.0, 0.06)], "ceramic_jade", 8, c=(px, top, pz), grad=(0.25, 1.0))
	for dx, dz, sw, lean in ((-0.012, 0.01, "enamel_coral", 0.03), (0.014, -0.006, "enamel_cream", -0.02), (0.0, 0.016, "amber", 0.01)):
		k.tube([(px + dx, top + 0.06, pz + dz), (px + dx + lean, top + 0.17, pz + dz + lean * 0.5)], 0.007, sw, 4, grad=(0.4, 1.0))
	k.rbox((0.47, top + 0.007, 0.32), (0.28, 0.014, 0.06), 0.0, "walnut_dark", grad=(0.5, 0.9))
	k.rbox((0.47, top + 0.037, 0.32), (0.25, 0.05, 0.014), 0.004, "brass", 1, False, xf=rot("x", -12), grad=(0.4, 0.95))
	return p


def plant_fern() -> Piece:
	"""A Boston fern in a glazed coral pot with a brass band on a walnut foot: three rings of arching
	fronds, each a rib with pairs of pointed leaflets, the outer ones dark and low, the heart light and upright."""
	p = Piece("plant_fern")
	k = p.paint
	k.lathe([(0.13, 0.0), (0.15, 0.015), (0.15, 0.035), (0.11, 0.05)], "walnut_dark", 10, grad=(0.2, 0.8), cap_top=False)
	k.lathe([(0.115, 0.045), (0.15, 0.085), (0.2, 0.3), (0.215, 0.38), (0.237, 0.39), (0.242, 0.43), (0.225, 0.447), (0.198, 0.447), (0.19, 0.415)],
		"enamel_coral", 12, grad=(0.08, 1.0), cap_top=False)
	k.lathe([(0.171, 0.155), (0.18, 0.162), (0.189, 0.2), (0.182, 0.207)], "brass", 12, grad=(0.4, 0.95), cap_bottom=False, cap_top=False)
	k.lathe([(0.192, 0.412), (0.1, 0.43), (0.0, 0.435)], "soil", 10, grad=(0.4, 0.9), cap_bottom=False)
	# (fronds, reach, rise, how far over they bend, turn, swatch, leaflet length)
	rings = ((9, 0.34, 0.5, 0.74, 0.0, "leaf_dark", 0.125), (6, 0.24, 0.74, 0.66, 0.5, "leaf", 0.115), (4, 0.1, 0.86, 0.56, 0.25, "leaf", 0.095))
	stations = 5
	for n, reach, rise, bend, phase, sw, long in rings:
		for i in range(n):
			a = 2.0 * math.pi * (i + phase) / n + 0.17 * math.sin(i * 2.3 + n)
			ca, sa = math.cos(a), math.sin(a)
			side = Vector((-sa, 0.0, ca))
			spine = []
			for j in range(stations + 1):
				t = j / stations
				r = 0.03 + reach * t ** 0.9 * (1.0 + 0.08 * math.sin(i * 1.7))
				spine.append(Vector((ca * r, 0.42 + rise * math.sin(t * math.pi * bend), sa * r)))
			k.blade([tuple(q) for q in spine], [0.024] * stations + [0.008], "leaf_dark", fold=0.5, two_sided=False, side=tuple(side))
			# the leaflets: a pair of pointed blades at each station, longest at the frond's middle, drooping a little
			for j in range(1, stations + 1):
				t = j / stations
				at = spine[j]
				along = (spine[min(stations, j + 1)] - spine[j - 1]).normalized()
				step = (spine[j] - spine[j - 1]).length
				reach_out = long * (0.45 + 0.75 * math.sin(math.pi * min(1.0, t * 0.92 + 0.08))) * (0.6 if j == stations else 1.0)
				drop = Vector((0.0, -reach_out * 0.16, 0.0))
				for s_ in (-1, 1):
					out = side * (s_ * reach_out)
					a0 = at - along * step * 0.3
					a1 = at + out * 0.45 + along * step * 0.62 + drop * 0.3
					a2 = at + out + along * step * 0.2 + drop
					a3 = at + out * 0.5 - along * step * 0.62 + drop * 0.4
					uvs = [swatch_uv(sw, 0.5, 0.15), swatch_uv(sw, 0.85, 0.6), swatch_uv(sw, 0.5, 1.0), swatch_uv(sw, 0.15, 0.6)]
					pts = [tuple(a0), tuple(a1), tuple(a2), tuple(a3)]
					if s_ < 0:
						pts.reverse()
						uvs.reverse()
					k.quad(pts[0], pts[1], pts[2], pts[3], uvs)
					k.quad(pts[3], pts[2], pts[1], pts[0], list(reversed(uvs)))
	return p


def filing_cabinet() -> Piece:
	"""A four-drawer cabinet in deep green steel: jade drawer fronts with brass pulls and card holders, a
	lock, the third drawer left open on its coloured files, a folder and a letter on its steel top."""
	p = Piece("filing_cabinet")
	k = p.paint
	k.rbox((0.0, 0.03, -0.06), (0.46, 0.06, 0.44), 0.0, "rubber", grad=(0.2, 0.7))
	k.rbox((0.0, 0.665, -0.06), (0.5, 1.21, 0.48), 0.018, "iron_green", 1, False, grad=(0.08, 1.0))
	k.rbox((0.0, 1.277, -0.06), (0.47, 0.014, 0.45), 0.004, "steel", 1, False, grad=(0.6, 1.0))
	face = 0.18
	for i in range(4):
		y = 0.22 + i * 0.285
		out = 0.065 if i == 2 else 0.0
		z = face + out
		k.rbox((0.0, y, z + 0.01), (0.44, 0.255, 0.02), 0.008, "ceramic_jade", 1, False, grad=(0.3, 1.0))
		k.rbox((0.0, y + 0.06, z + 0.022), (0.16, 0.054, 0.005), 0.0, "brass", grad=(0.45, 0.9))
		k.rbox((0.0, y + 0.06, z + 0.0252), (0.13, 0.034, 0.002), 0.0, "enamel_cream", grad=(0.65, 0.95))
		k.rbox((-0.01, y + 0.06, z + 0.0266), (0.08, 0.008, 0.001), 0.0, "rubber", grad=(0.6, 0.9))
		k.tube([(-0.085, y - 0.04, z + 0.018), (-0.07, y - 0.04, z + 0.04), (0.07, y - 0.04, z + 0.04), (0.085, y - 0.04, z + 0.018)], 0.01, "brass", 4,
			grad=(0.45, 0.95))
		if out > 0.0:
			k.rbox((0.0, y - 0.02, face + out / 2.0), (0.42, 0.2, out), 0.0, "steel", grad=(0.3, 0.9))
			for j, sw in enumerate(("enamel_cream", "amber", "enamel_coral")):
				k.rbox((-0.05 + j * 0.05, y + 0.11, face + 0.012 + j * 0.018), (0.3, 0.075, 0.006), 0.0, sw, grad=(0.5, 1.0))
	disc(k, (0.17, 1.165, face + 0.02), 0.017, 0.008, "brass", 6, grad=(0.45, 0.95))
	k.rbox((-0.04, 1.288, -0.08), (0.3, 0.008, 0.36), 0.0, "enamel_coral", xf=rot("y", 10), grad=(0.6, 0.95))
	flat_sheet(k, 0.03, 1.2965, -0.04, 0.2, 0.28, -8, "enamel_cream", 4)
	return p


def records_shelf() -> Piece:
	"""A walnut records bay under a brass-lined cornice: archive boxes at the foot, a row of box files in
	the bank's colours, a run of bound ledgers against a brass bookend, more files and a little plant."""
	p = Piece("records_shelf")
	k = p.paint
	k.rbox((0.0, 0.06, 0.0), (1.16, 0.12, 0.38), 0.0, "walnut_dark", grad=(0.1, 0.6))
	k.rbox((0.0, 1.17, -0.185), (1.12, 2.1, 0.02), 0.0, "walnut_dark", grad=(0.15, 0.8))
	for sx in (-1, 1):
		k.rbox((sx * 0.57, 1.16, 0.0), (0.06, 2.08, 0.38), 0.01, "walnut", 1, False, grad=(0.08, 1.0))
	k.rbox((0.0, 2.25, 0.0), (1.2, 0.1, 0.4), 0.02, "walnut", 1, False, grad=(0.5, 1.0))
	k.rbox((0.0, 2.185, 0.19), (1.08, 0.022, 0.008), 0.0, "brass", grad=(0.45, 0.9))
	shelves = (0.135, 0.64, 1.145, 1.65)
	for i, y in enumerate(shelves):
		k.rbox((0.0, y, 0.0), (1.08, 0.035, 0.36), 0.0, "walnut", grad=(0.5, 0.95))
		k.rbox((-0.34 + i * 0.2, y, 0.181), (0.13, 0.024, 0.002), 0.0, "enamel_cream", grad=(0.65, 0.95))
	base = [y + 0.0175 for y in shelves]
	# the foot: three archive boxes
	for i, x in enumerate((-0.36, 0.0, 0.36)):
		turn = rot("y", (4, 0, -6)[i])
		k.rbox((x, base[0] + 0.15, 0.0), (0.32, 0.3, 0.3), 0.012, "cardboard", 1, False, xf=turn, grad=(0.15, 0.9))
		k.rbox((x, base[0] + 0.265, 0.0), (0.332, 0.075, 0.312), 0.0, "cardboard", xf=turn, grad=(0.75, 1.0))
		k.rbox((x, base[0] + 0.14, 0.158), (0.15, 0.085, 0.003), 0.0, "enamel_cream", xf=turn, grad=(0.65, 0.95))
		k.rbox((x, base[0] + 0.115, 0.1602), (0.15, 0.02, 0.001), 0.0, ("enamel_coral", "ceramic_jade", "amber")[i], xf=turn, grad=(0.5, 0.9))
	# box files
	def box_file(x: float, y0: float, sw: str, lean: float = 0.0, h: float = 0.36) -> None:
		turn = rot("z", lean)
		k.rbox((x, y0 + h / 2.0, 0.015), (0.14, h, 0.29), 0.01, sw, 1, False, xf=turn, grad=(0.15, 1.0))
		k.rbox((x, y0 + h * 0.62, 0.1615), (0.09, 0.11, 0.003), 0.0, "enamel_cream" if sw != "enamel_cream" else "cloth_coral", xf=turn, grad=(0.65, 0.95))
		k.rbox((x, y0 + h * 0.2, 0.1615), (0.04, 0.04, 0.003), 0.0, "rubber", xf=turn, grad=(0.5, 0.9))
	for i, sw in enumerate(("enamel_coral", "enamel_cream", "ceramic_jade", "ceramic_jade", "amber")):
		box_file(-0.46 + i * 0.148, base[1], sw)
	box_file(0.36, base[1], "velvet_plum", 9.0)
	box_file(0.47, base[1], "enamel_coral")
	# the ledgers
	x = -0.53
	for w, h, sw in ((0.09, 0.36, "leather"), (0.07, 0.33, "leather_dark"), (0.1, 0.38, "velvet_jade"), (0.08, 0.34, "walnut_dark"), (0.09, 0.36, "leather"),
			(0.07, 0.31, "velvet_plum"), (0.1, 0.37, "leather_dark")):
		k.rbox((x + w / 2.0, base[2] + h / 2.0, 0.02), (w - 0.006, h, 0.26), 0.01, sw, 1, True, grad=(0.15, 1.0))
		k.rbox((x + w / 2.0, base[2] + h * 0.78, 0.1492), (w - 0.012, 0.03, 0.003), 0.0, "brass", grad=(0.45, 0.9))
		x += w
	k.rbox((x + 0.012, base[2] + 0.1, 0.02), (0.012, 0.2, 0.16), 0.0, "brass", grad=(0.3, 0.95))
	k.rbox((x + 0.06, base[2] + 0.006, 0.02), (0.1, 0.012, 0.16), 0.0, "brass", grad=(0.5, 0.9))
	for i, sw in enumerate(("ceramic_jade", "enamel_coral")):
		y = base[2] + 0.035 + i * 0.07
		turn = rot("y", (-5, 7)[i])
		k.rbox((0.35, y, 0.01), (0.3, 0.066, 0.24), 0.01, sw, 1, True, xf=turn, grad=(0.3, 1.0))
		k.rbox((0.35, y, 0.016), (0.29, 0.046, 0.236), 0.0, "enamel_cream", xf=turn, grad=(0.6, 0.95))
	# the top shelf
	for i, sw in enumerate(("velvet_plum", "enamel_cream", "enamel_coral", "ceramic_jade")):
		box_file(-0.46 + i * 0.148, base[3], sw, h=0.34 if i % 2 else 0.36)
	px = 0.34
	k.lathe([(0.055, 0.0), (0.075, 0.1), (0.082, 0.105), (0.082, 0.125), (0.066, 0.125), (0.062, 0.11), (0.0, 0.11)], "ceramic_jade", 8, c=(px, base[3], 0.02),
		grad=(0.2, 1.0))
	for i in range(6):
		a = math.radians(i * 60 + 15)
		ca, sa = math.cos(a), math.sin(a)
		tall = 0.3 if i % 2 else 0.22
		spine = [(px + ca * 0.02, base[3] + 0.11, 0.02 + sa * 0.02), (px + ca * 0.07, base[3] + 0.11 + tall * 0.7, 0.02 + sa * 0.06),
			(px + ca * 0.15, base[3] + 0.11 + tall, 0.02 + sa * 0.11)]
		k.blade(spine, [0.03, 0.07, 0.015], "leaf" if i % 2 else "leaf_dark", fold=0.3, side=(-sa, 0.0, ca))
	return p


# --- Two more floor kinds -----------------------------------------------------------------------------

def parcel_cage() -> Piece:
	"""A post-room roll cage on four castors: a green deck, steel posts, rails and wires, an open front
	with a numbered plate; inside, tied parcels, a taped box, a gift, a poster tube and a mail sack."""
	p = Piece("parcel_cage")
	k = p.paint
	for sx in (-1, 1):
		for sz in (-1, 1):
			at = (sx * 0.5, 0.055, sz * 0.36)
			k.lathe([(0.0, -0.022), (0.048, -0.022), (0.055, -0.01), (0.055, 0.01), (0.048, 0.022), (0.0, 0.022)], "rubber", 7, c=at, xf=rot("z", 90), grad=(0.3, 0.9))
			k.rbox((at[0], 0.108, at[2]), (0.075, 0.026, 0.06), 0.0, "steel", grad=(0.4, 0.9))
	k.rbox((0.0, 0.15, 0.0), (1.16, 0.06, 0.86), 0.012, "iron_green", 1, False, grad=(0.3, 1.0))
	px, pz = 0.555, 0.405
	for sx in (-1, 1):
		for sz in (-1, 1):
			k.tube([(sx * px, 0.18, sz * pz), (sx * px, 1.655, sz * pz)], 0.022, "steel", 6, grad=(0.1, 1.0))
			k.lathe([(0.026, 0.0), (0.026, 0.02), (0.014, 0.036), (0.0, 0.04)], "brass", 6, c=(sx * px, 1.655, sz * pz), grad=(0.4, 0.95), cap_bottom=False)
	for y in (1.63, 1.2, 0.7):
		r = 0.018 if y > 1.5 else 0.013
		k.tube([(-px, y, -pz), (px, y, -pz)], r, "steel", 4, grad=(0.5, 0.95), caps=False)
		for sx in (-1, 1):
			k.tube([(sx * px, y, -pz), (sx * px, y, pz)], r, "steel", 4, grad=(0.5, 0.95), caps=False)
	k.tube([(-px, 1.63, pz), (px, 1.63, pz)], 0.018, "steel", 4, grad=(0.5, 0.95), caps=False)
	k.tube([(-px, 0.7, pz), (px, 0.7, pz)], 0.013, "steel", 4, grad=(0.5, 0.95), caps=False)
	for i in range(7):
		x = -0.42 + i * 0.14
		k.tube([(x, 0.18, -pz), (x, 1.63, -pz)], 0.006, "steel", 4, grad=(0.15, 0.95), caps=False)
	for sx in (-1, 1):
		for z in (-0.2, 0.0, 0.2):
			k.tube([(sx * px, 0.18, z), (sx * px, 1.63, z)], 0.006, "steel", 4, grad=(0.15, 0.95), caps=False)
	k.rbox((0.0, 0.7, pz + 0.022), (0.32, 0.11, 0.008), 0.0, "enamel_cream", grad=(0.6, 0.95))
	k.rbox((0.0, 0.735, pz + 0.0265), (0.32, 0.03, 0.002), 0.0, "enamel_coral", grad=(0.5, 0.9))
	k.rbox((0.0, 0.685, pz + 0.0265), (0.2, 0.016, 0.002), 0.0, "rubber", grad=(0.6, 0.9))
	# the post
	deck = 0.18
	a_c, a_s, a_t = (-0.26, deck + 0.21, -0.1), (0.5, 0.42, 0.5), rot("y", 4)
	k.rbox(a_c, a_s, 0.014, "cardboard", 1, False, xf=a_t, grad=(0.15, 1.0))
	band(k, a_c, a_s, "cloth_cream", "x", xf=a_t)
	band(k, a_c, a_s, "cloth_cream", "z", xf=a_t)
	b_c, b_s, b_t = (0.29, deck + 0.15, 0.13), (0.42, 0.3, 0.38), rot("y", -9)
	k.rbox(b_c, b_s, 0.014, "enamel_cream", 1, False, xf=b_t, grad=(0.15, 1.0))
	band(k, b_c, b_s, "ceramic_jade", "x", 0.04, xf=b_t)
	c_c, c_s, c_t = (-0.3, deck + 0.54, -0.06), (0.36, 0.24, 0.32), rot("y", -14)
	k.rbox(c_c, c_s, 0.012, "cardboard", 1, False, xf=c_t, grad=(0.3, 1.0))
	band(k, c_c, c_s, "enamel_coral", "z", 0.05, 0.002, xf=c_t)
	k.rbox((c_c[0], c_c[1], c_c[2]), (0.16, 0.1, c_s[2] + 0.004), 0.0, "enamel_cream", xf=c_t, grad=(0.6, 0.95))
	g_c, g_s, g_t = (-0.33, deck + 0.73, -0.05), (0.2, 0.14, 0.2), rot("y", 20)
	k.rbox(g_c, g_s, 0.01, "enamel_coral", 1, False, xf=g_t, grad=(0.3, 1.0))
	band(k, g_c, g_s, "enamel_cream", "x", 0.03, xf=g_t)
	band(k, g_c, g_s, "enamel_cream", "z", 0.03, xf=g_t)
	k.lathe([(0.0, 0.0), (0.14, 0.02), (0.185, 0.14), (0.16, 0.3), (0.075, 0.4), (0.055, 0.425), (0.085, 0.475), (0.0, 0.46)], "cloth_cream", 8,
		c=(0.29, deck + 0.3, 0.1), scale=(1.0, 0.85), grad=(0.1, 1.0))
	k.lathe([(0.064, 0.405), (0.076, 0.42), (0.064, 0.435)], "enamel_coral", 8, c=(0.29, deck + 0.3, 0.1), scale=(1.0, 0.85), grad=(0.4, 0.95),
		cap_bottom=False, cap_top=False)
	k.tube([(0.08, deck + 0.02, -0.3), (0.13, deck + 0.9, -0.36)], 0.05, "amber", 8, grad=(0.15, 1.0))
	k.tube([(0.1285, deck + 0.875, -0.3582), (0.1315, deck + 0.925, -0.3618)], 0.053, "enamel_cream", 8, grad=(0.6, 1.0))
	return p


def serving_counter() -> Piece:
	"""The canteen's servery: a cream counter with jade panels and brass roundels under a steel top, a
	three-bar tray slide, three wells of food with ladles under a glass guard and heat lamps (lit), a
	stack of trays and plates at one end and a green till at the other."""
	p = Piece("serving_counter")
	k = p.paint
	fz = 0.25
	k.rbox((0.0, 0.05, -0.0875), (2.9, 0.1, 0.62), 0.0, "rubber", grad=(0.2, 0.6))
	k.rbox((0.0, 0.49, -0.0875), (2.96, 0.78, 0.675), 0.02, "enamel_cream", 1, False, grad=(0.08, 1.0))
	for x in (-1.08, -0.36, 0.36, 1.08):
		k.rbox((x, 0.49, fz + 0.004), (0.64, 0.6, 0.012), 0.008, "ceramic_jade", 1, False, grad=(0.15, 1.0))
		dome(k, (x, 0.49, fz + 0.01), 0.05, "brass", 8, grad=(0.4, 0.95), tall=0.5)
	k.rbox((0.0, 0.905, -0.0775), (3.0, 0.05, 0.695), 0.012, "steel", 1, False, grad=(0.5, 1.0))
	for z in (0.31, 0.36, 0.41):
		k.tube([(-1.46, 0.86, z), (1.46, 0.86, z)], 0.013, "steel", 6, grad=(0.5, 0.95))
	for x in (-1.3, -0.45, 0.45, 1.3):
		k.rbox((x, 0.838, 0.335), (0.03, 0.03, 0.17), 0.0, "steel", grad=(0.3, 0.8))
	top = 0.93
	# the wells
	for i, (x, sw) in enumerate(((-0.75, "enamel_coral"), (-0.15, "amber"), (0.45, "leaf"))):
		k.rbox((x, top + 0.005, -0.13), (0.52, 0.014, 0.38), 0.004, "steel", 1, False, grad=(0.6, 1.0))
		k.rbox((x, top + 0.012, -0.13), (0.46, 0.014, 0.32), 0.0, sw, grad=(0.55, 1.0))
		for dx, dz in ((-0.12, 0.05), (0.02, -0.07), (0.13, 0.06)):
			k.lathe([(0.07, 0.0), (0.05, 0.022), (0.0, 0.03)], sw, 6, c=(x + dx, top + 0.018, -0.13 + dz), grad=(0.6, 1.0), cap_bottom=False)
		k.tube([(x + 0.1, top + 0.03, -0.16), (x + 0.2, top + 0.11, -0.25)], 0.008, "steel", 4, grad=(0.5, 0.95))
		dome(k, (x + 0.1, top + 0.02, -0.16), 0.035, "steel", 6, grad=(0.5, 0.95), face=UP)
	# the guard
	gx0, gx1 = -1.05, 0.75
	for x in (gx0, gx1):
		for z in (-0.37, -0.03):
			k.tube([(x, top, z), (x, top + 0.235, z)], 0.016, "brass", 6, grad=(0.3, 0.95))
	mid = (gx0 + gx1) / 2.0
	k.rbox((mid, top + 0.25, -0.2), (gx1 - gx0 + 0.1, 0.03, 0.42), 0.008, "steel", 1, False, grad=(0.5, 1.0))
	k.quad((gx0, top + 0.07, 0.11), (gx1, top + 0.07, 0.11), (gx1, top + 0.24, 0.01), (gx0, top + 0.24, 0.01), _swatch_rect("glass_pale"))
	k.quad((gx1, top + 0.07, 0.11), (gx0, top + 0.07, 0.11), (gx0, top + 0.24, 0.01), (gx1, top + 0.24, 0.01), _swatch_rect("glass_pale"))
	k.tube([(gx0, top + 0.07, 0.11), (gx1, top + 0.07, 0.11)], 0.008, "brass", 4, grad=(0.5, 0.95))
	for x in (-0.75, -0.15, 0.45):
		p.lamp.lathe([(0.0, -0.035), (0.045, -0.025), (0.06, 0.0)], "enamel_cream", 8, c=(x, top + 0.235, -0.16), cap_top=False)
		k.lathe([(0.06, -0.004), (0.07, 0.0)], "brass", 8, c=(x, top + 0.235, -0.16), grad=UNDER, cap_bottom=False, cap_top=False)
	# the trays and the plates
	for i in range(5):
		k.rbox((-1.26, top + 0.008 + i * 0.015, 0.0), (0.4, 0.013, 0.3), 0.0, "enamel_coral" if i % 2 == 0 else "ceramic_jade", xf=rot("y", (0, 3, -2, 4, 1)[i]),
			grad=(0.5, 1.0))
	k.lathe([(0.07, 0.0), (0.11, 0.02), (0.11, 0.03), (0.104, 0.035), (0.11, 0.04), (0.11, 0.05), (0.104, 0.055), (0.11, 0.06), (0.11, 0.07), (0.07, 0.062), (0.0, 0.062)],
		"enamel_cream", 9, c=(-1.3, top, -0.27), grad=(0.3, 1.0))
	can(k, (0.86, top, 0.08), 0.05, 0.11, "steel", 7, "steel")
	for dx, sw in ((-0.015, "enamel_cream"), (0.02, "enamel_coral")):
		k.tube([(0.86 + dx, top + 0.1, 0.08), (0.86 + dx * 2.5, top + 0.19, 0.075)], 0.008, sw, 4, grad=(0.4, 1.0))
	# the till
	tx, tz = 1.18, -0.12
	k.rbox((tx, top + 0.07, tz), (0.38, 0.14, 0.36), 0.02, "iron_green", 1, False, grad=(0.15, 1.0))
	k.rbox((tx, top + 0.045, tz + 0.182), (0.32, 0.06, 0.008), 0.003, "brass", 1, False, grad=(0.4, 0.95))
	dome(k, (tx, top + 0.045, tz + 0.186), 0.014, "brass", 6)
	k.rbox((tx, top + 0.2, tz - 0.09), (0.34, 0.12, 0.14), 0.014, "iron_green", 1, False, grad=(0.3, 1.0))
	for sz in (-1, 1):
		k.rbox((tx, top + 0.21, tz - 0.09 + sz * 0.071), (0.24, 0.06, 0.003), 0.0, "enamel_cream", grad=(0.6, 0.95))
		k.rbox((tx - 0.02, top + 0.21, tz - 0.09 + sz * 0.073), (0.13, 0.03, 0.001), 0.0, "rubber", grad=(0.6, 0.9))
	for row in range(2):
		for i in range(4):
			dome(k, (tx - 0.12 + i * 0.08, top + 0.14, tz + 0.04 + row * 0.075), 0.026, ("enamel_cream", "brass", "enamel_cream", "enamel_coral")[i], 6,
				grad=(0.5, 1.0), tall=0.8, face=UP)
	k.tube([(tx + 0.19, top + 0.09, tz), (tx + 0.23, top + 0.09, tz), (tx + 0.23, top + 0.16, tz + 0.05)], 0.01, "brass", 5, grad=(0.3, 0.95))
	k.lathe([(0.0, -0.018), (0.018, 0.0), (0.0, 0.018)], "enamel_coral", 6, c=(tx + 0.23, top + 0.17, tz + 0.058), grad=(0.4, 1.0))
	return p


def _swatch_rect(sw: str) -> list:
	return [swatch_uv(sw, 0.1, 0.35), swatch_uv(sw, 0.9, 0.35), swatch_uv(sw, 0.9, 0.95), swatch_uv(sw, 0.1, 0.95)]


# --- The ceiling pieces -------------------------------------------------------------------------------

def ovh_pendant() -> Piece:
	"""A schoolhouse pendant: a brass ceiling rose and stem, a jade enamel shade with a brass lip and a
	cream lining, and a lit opal globe."""
	p = Piece("ovh_pendant")
	k = p.paint
	k.lathe([(0.03, -0.046), (0.07, -0.036), (0.086, -0.02), (0.086, 0.0)], "brass", 10, grad=UNDER, cap_top=False)
	k.tube([(0.0, -0.04, 0.0), (0.0, -0.15, 0.0)], 0.012, "brass", 6, grad=(0.5, 0.95), caps=False)
	shade = [(0.212, -0.33), (0.205, -0.3), (0.17, -0.24), (0.11, -0.185), (0.05, -0.155), (0.028, -0.14)]
	k.lathe(shade, "ceramic_jade", 12, grad=(0.25, 1.0), cap_bottom=False)
	lining = k.lathe([(r - 0.006, y) for r, y in shade[:-1]], "enamel_cream", 12, cap_bottom=False, cap_top=False)
	aim(k, lining, inward((0.0, 0.0, 0.0)), "enamel_cream", (1.7, 1.7))
	k.lathe([(0.206, -0.337), (0.22, -0.33), (0.214, -0.318)], "brass", 12, grad=UNDER, cap_bottom=False, cap_top=False)
	r, cy = 0.086, -0.318
	p.lamp.lathe([(r * math.sin(math.radians(a)), cy - r * math.cos(math.radians(a))) for a in (0, 30, 60, 90, 120, 150, 180)], "enamel_cream", 10)
	k.lathe([(0.05, -0.262), (0.058, -0.25), (0.05, -0.238)], "brass", 10, grad=UNDER, cap_bottom=False, cap_top=False)
	return p


def ovh_lantern() -> Piece:
	"""A six-sided brass lantern on a beaded stem: a peaked cap, six posts round lit opal panes, a
	moulded foot and a drop finial."""
	p = Piece("ovh_lantern")
	k = p.paint
	k.lathe([(0.02, -0.036), (0.05, -0.028), (0.062, -0.014), (0.062, 0.0)], "brass", 8, grad=UNDER, cap_top=False)
	k.tube([(0.0, -0.03, 0.0), (0.0, -0.14, 0.0)], 0.008, "brass", 5, grad=(0.5, 0.95), caps=False)
	for y in (-0.066, -0.104):
		k.lathe([(0.0, -0.016), (0.016, -0.008), (0.016, 0.008), (0.0, 0.016)], "brass", 6, c=(0.0, y, 0.0), grad=(0.4, 0.95))
	k.lathe([(0.118, -0.212), (0.146, -0.2), (0.14, -0.188), (0.05, -0.142), (0.02, -0.13)], "brass", 6, grad=(0.3, 0.95))
	p.lamp.lathe([(0.1, -0.385), (0.1, -0.205)], "enamel_cream", 6, cap_bottom=False, cap_top=False)
	for i in range(6):
		a = math.radians(i * 60)
		x, z = math.cos(a) * 0.112, math.sin(a) * 0.112
		k.tube([(x, -0.205, z), (x, -0.385, z)], 0.011, "brass", 4, grad=(0.4, 0.95), caps=False)
	k.lathe([(0.108, -0.3), (0.118, -0.293), (0.108, -0.286)], "brass", 6, grad=(0.5, 0.95), cap_bottom=False, cap_top=False)
	k.lathe([(0.0, -0.448), (0.016, -0.44), (0.022, -0.425), (0.07, -0.41), (0.124, -0.398), (0.13, -0.386), (0.118, -0.378)], "brass", 6, grad=UNDER, cap_top=False)
	return p


def ovh_vent() -> Piece:
	"""A square air diffuser in cream enamel: a stepped frame with brass screws, three sloped louvre
	rings over a grey throat, and a centre boss."""
	p = Piece("ovh_vent")
	k = p.paint
	sq = dict(sides=4, turn=0.5)
	k.lathe([(0.39, -0.024), (0.42, -0.016), (0.42, 0.0)], "enamel_cream", grad=UNDER, cap_bottom=False, cap_top=False, soft=False, **sq)
	k.rbox((0.0, -0.016, 0.0), (0.55, 0.008, 0.55), 0.0, "steel", grad=(0.8, 0.8))
	down = lambda at: Vector((0.0, 0.0, -1.0))  # noqa: E731
	for r in (0.39, 0.3, 0.21):
		ring = k.lathe([(r, -0.024), (r - 0.062, -0.058)], "enamel_cream", cap_bottom=False, cap_top=False, soft=False, **sq)
		aim(k, ring, down, "enamel_cream", (1.8, 1.8), False)
		lip = k.lathe([(r - 0.062, -0.058), (r - 0.07, -0.05)], "enamel_cream", cap_bottom=False, cap_top=False, soft=False, **sq)
		aim(k, lip, down, "enamel_cream", (1.2, 1.2), False)
	k.lathe([(0.0, -0.066), (0.085, -0.062), (0.11, -0.046), (0.11, -0.02)], "enamel_cream", grad=UNDER, cap_top=False, soft=False, **sq)
	dome(k, (0.0, -0.064, 0.0), 0.018, "brass", 6, grad=UNDER, face=DOWN)
	for sx in (-1, 1):
		for sz in (-1, 1):
			dome(k, (sx * 0.278, -0.018, sz * 0.278), 0.012, "brass", 5, grad=UNDER, face=DOWN)
	return p


def ovh_bulkhead() -> Piece:
	"""A caged bulkhead lamp: an oval green body, a lit opal lens under a steel cage, and its junction
	box with a conduit stub and brass screws."""
	p = Piece("ovh_bulkhead")
	k = p.paint
	c = (-0.1, 0.0, 0.0)
	oval = (1.0, 0.62)
	k.lathe([(0.262, -0.052), (0.286, -0.04), (0.286, 0.0)], "iron_green", 12, c=c, scale=oval, grad=UNDER, cap_top=False)
	p.lamp.lathe([(0.0, -0.158), (0.1, -0.15), (0.185, -0.118), (0.232, -0.075), (0.24, -0.05)], "enamel_cream", 12, c=c, scale=oval, cap_top=False)
	k.lathe([(0.246, -0.064), (0.262, -0.056), (0.25, -0.046)], "steel", 12, c=c, scale=oval, grad=UNDER, cap_bottom=False, cap_top=False)
	angles = (180, 150, 120, 90, 60, 30, 0)
	for z0 in (-0.062, 0.062):
		k.tube([(c[0] + 0.238 * math.cos(math.radians(a)), -0.052 - 0.116 * math.sin(math.radians(a)), z0) for a in angles], 0.008, "steel", 4,
			grad=UNDER, caps=False)
	k.tube([(c[0], -0.052 - 0.116 * math.sin(math.radians(a)), 0.15 * math.cos(math.radians(a))) for a in angles], 0.008, "steel", 4, grad=UNDER, caps=False)
	k.rbox((0.3, -0.04, 0.0), (0.2, 0.08, 0.16), 0.012, "iron_green", 1, False, grad=UNDER)
	k.rbox((0.3, -0.083, 0.0), (0.15, 0.006, 0.11), 0.0, "steel", grad=UNDER)
	for sx in (-1, 1):
		dome(k, (0.3 + sx * 0.055, -0.086, 0.0), 0.011, "brass", 5, grad=UNDER, face=DOWN)
	k.tube([(0.17, -0.036, 0.0), (0.21, -0.036, 0.0)], 0.022, "steel", 6, grad=UNDER, caps=False)
	k.tube([(0.39, -0.036, 0.0), (0.42, -0.036, 0.0)], 0.022, "steel", 6, grad=UNDER)
	return p


def ovh_sprinkler() -> Piece:
	"""A sprinkler head: a brass rose and body, two frame arms, a coral glass bulb and a steel deflector."""
	p = Piece("ovh_sprinkler")
	k = p.paint
	k.lathe([(0.03, -0.014), (0.046, -0.008), (0.046, 0.0)], "brass", 8, grad=UNDER, cap_top=False)
	k.lathe([(0.012, -0.058), (0.019, -0.048), (0.019, -0.012)], "brass", 6, grad=(0.5, 0.95), cap_top=False)
	for sx in (-1, 1):
		k.tube([(sx * 0.016, -0.05, 0.0), (sx * 0.024, -0.082, 0.0), (0.0, -0.103, 0.0)], 0.004, "brass", 4, grad=(0.5, 0.95), caps=False)
	k.lathe([(0.0, -0.094), (0.008, -0.086), (0.008, -0.066), (0.0, -0.058)], "enamel_coral", 5, grad=(0.6, 1.0))
	k.lathe([(0.0, -0.118), (0.04, -0.113), (0.046, -0.105), (0.012, -0.1)], "steel", 8, grad=UNDER)
	return p


def ovh_cable_tray() -> Piece:
	"""A ladder tray on two rod hangers: steel rails and rungs carrying five cables in the bank's colours,
	strapped twice."""
	p = Piece("ovh_cable_tray")
	k = p.paint
	for x in (-0.6, 0.6):
		for sz in (-1, 1):
			k.tube([(x, 0.0, sz * 0.146), (x, -0.196, sz * 0.146)], 0.006, "steel", 4, grad=(0.5, 0.95), caps=False)
			k.rbox((x, -0.005, sz * 0.146), (0.05, 0.01, 0.026), 0.0, "steel", grad=UNDER)
		k.rbox((x, -0.199, 0.0), (0.04, 0.02, 0.318), 0.0, "steel", grad=UNDER)
	for sz in (-1, 1):
		k.rbox((0.0, -0.152, sz * 0.132), (1.8, 0.064, 0.012), 0.0, "steel", grad=(0.75, 0.95))
	for i in range(9):
		k.rbox((-0.8 + i * 0.2, -0.178, 0.0), (0.03, 0.012, 0.252), 0.0, "steel", grad=UNDER)
	cables = ((-0.088, 0.02, "rubber"), (-0.04, 0.016, "enamel_coral"), (0.002, 0.014, "enamel_cream"), (0.046, 0.018, "ceramic_jade"), (0.092, 0.013, "amber"))
	for n, (z, r, sw) in enumerate(cables):
		pts = [(-0.9 + i * 0.3, -0.172 + r + 0.006 * math.sin(i * 1.9 + n), z + 0.006 * math.sin(i * 1.3 + n * 2.0)) for i in range(7)]
		k.tube(pts, r, sw, 5, grad=UNDER)
	return p


BUILDERS = {"desk_drawers": desk_drawers, "plant_fern": plant_fern, "filing_cabinet": filing_cabinet, "records_shelf": records_shelf,
	"parcel_cage": parcel_cage, "serving_counter": serving_counter, "ovh_pendant": ovh_pendant, "ovh_lantern": ovh_lantern, "ovh_vent": ovh_vent,
	"ovh_bulkhead": ovh_bulkhead, "ovh_sprinkler": ovh_sprinkler, "ovh_cable_tray": ovh_cable_tray}

build("hs-props-4", "hs_public_props_4", ORDER, BOXES, BUILDERS, hung=HUNG)
