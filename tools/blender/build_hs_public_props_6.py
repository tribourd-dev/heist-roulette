"""High Street's stand-ins from layout pass 2 (#851), the mine under the vault (#841)
and the deposit hall (#840), at the art bar (#856). Built in Blender, headless:

	blender -b --python tools/blender/build_hs_public_props_6.py [-- --preview=PREFIX]

The sixth props file (hs_props_parts.py has the rules and the build). Game space
(+y up, +z a piece's front); a kind's origin is the middle of its box's foot unless
its builder says otherwise.

  The hall (HSHallArt): hall_column, stair_base_side, stair_base_back, stair_base_top,
    mezz_fascia, mezz_fascia_wall, mezz_fascia_corner
  The staff doors (HSDoors): door_transom, door_transom_steel
  The security room and the cameras (HSSecurityArt): blind_window, cam_mount, cam_head
  Under the vault and the coal hoist (HSMineBreachArt), on the cellar and mine's own
    swatch sheet: vault_soffit, vault_soffit_spalled, vault_soffit_plate, vault_girder, vault_corbel, breach_shaft,
    breach_rim_top, hoist_panel, hoist_post, crate_step
  The deposit hall (HSDepositArt): dep_pillar, wall_bench, queue_rail, booth_partition,
    booth_header, booth_curtain, booth_table, booth_chair, box_tray, day_grille,
    guard_lectern, box_bank, box_bank_low

Writes:
  assets/models/high_street/hs_public_props_6.glb
  art/high_street/hs_public_props_6.blend
"""
import math
import random
import sys
from pathlib import Path

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hs_props_kit import B, rot  # noqa: E402
from hs_props_parts import Piece, build, cellar_swatches, disc, dome, frame  # noqa: E402

FRONT = rot("x", 90)
BACK = rot("x", -90)
FACES = ((1, FRONT), (-1, BACK))

# The grand stair's closed base as HSHall.base_points() lays it: its side's run and its height at the back.
BASE_RUN = 10.0
BASE_H = 3.446
BASE_W = 3.0

# kind -> the box it stays in, game space (x0, y0, z0, x1, y1, z1).
BOXES = {
	"hall_column": (-0.29, 0.0, -0.29, 0.29, 3.5, 0.29),
	"stair_base_side": (0.0, 0.0, 0.0, BASE_RUN, BASE_H, 0.06),
	"stair_base_back": (-1.5, 0.0, 0.0, 1.5, BASE_H, 0.105),
	"stair_base_top": (-0.5, -0.004, -0.5, 0.5, 0.0, 0.5),
	"mezz_fascia": (-0.5, -0.44, 0.0, 0.5, 0.0, 0.075),
	"mezz_fascia_wall": (-0.5, -0.2, 0.0, 0.5, 0.0, 0.24),
	"mezz_fascia_corner": (0.0, -0.46, 0.0, 0.09, 0.0, 0.09),
	"door_transom": (-1.0, 0.0, -0.07, 1.0, 0.31, 0.07),
	"door_transom_steel": (-1.0, 0.0, -0.07, 1.0, 0.31, 0.07),
	"blind_window": (-0.72, 0.94, 0.0, 0.72, 2.46, 0.11),
	"cam_mount": (-0.1, 0.0, -0.1, 0.1, 0.5, 0.1),
	"cam_head": (-0.17, -0.14, -0.34, 0.17, 0.15, 0.29),
	"vault_soffit": (-1.0, -0.05, -1.0, 1.0, 0.0, 1.0),
	"vault_soffit_spalled": (-1.0, -0.05, -1.0, 1.0, 0.0, 1.0),
	"vault_soffit_plate": (-1.0, -0.05, -1.0, 1.0, 0.0, 1.0),
	"vault_girder": (-0.16, -0.36, -3.0, 0.16, 0.0, 3.0),
	"vault_corbel": (-0.5, -0.5, 0.0, 0.5, 0.0, 0.43),
	"breach_shaft": (-0.81, -1.08, -0.81, 0.81, 0.0, 0.81),
	"breach_rim_top": (-1.08, 0.0, -1.08, 1.08, 0.1, 1.08),
	"hoist_panel": (-0.3, 0.0, -0.05, 0.3, 0.5, 0.13),
	"hoist_post": (-0.11, 0.0, -0.11, 0.11, 0.86, 0.11),
	"crate_step": (-0.4, 0.0, -0.5, 0.4, 0.3, 0.51),
	"dep_pillar": (-0.4, 0.0, -0.4, 0.4, 3.185, 0.4),
	"wall_bench": (-1.5, 0.0, -0.276, 1.5, 0.97, 0.276),
	"queue_rail": (-0.16, 0.0, -1.16, 0.16, 0.99, 1.16),
	"booth_partition": (-0.045, 0.0, -1.06, 0.045, 2.3, 1.06),
	"booth_header": (-3.545, 0.0, -0.055, 3.545, 0.25, 0.055),
	"booth_curtain": (-0.36, 0.0, -0.06, 0.36, 1.98, 0.06),
	"booth_table": (-0.56, 0.0, -0.285, 0.56, 1.06, 0.285),
	"booth_chair": (-0.235, 0.0, -0.235, 0.235, 1.03, 0.235),
	"box_tray": (-0.17, 0.0, -0.25, 0.17, 0.21, 0.25),
	"day_grille": (-0.1, 0.0, -0.16, 0.1, 2.3, 0.16),
	"guard_lectern": (-0.26, 0.0, -0.21, 0.26, 1.2, 0.23),
	"box_bank": (-0.5, 0.0, -0.225, 0.5, 2.1, 0.245),
	"box_bank_low": (-0.5, 0.0, -0.225, 0.5, 1.4, 0.245),
}
ORDER = ["hall_column", "stair_base_side", "stair_base_back", "stair_base_top", "mezz_fascia", "mezz_fascia_wall", "mezz_fascia_corner",
	"door_transom", "door_transom_steel", "blind_window", "cam_mount", "cam_head",
	"vault_soffit", "vault_soffit_spalled", "vault_soffit_plate", "vault_girder", "vault_corbel", "breach_shaft", "breach_rim_top", "hoist_panel", "hoist_post",
	"crate_step", "dep_pillar", "wall_bench", "queue_rail", "booth_partition", "booth_header", "booth_curtain", "booth_table", "booth_chair", "box_tray",
	"day_grille", "guard_lectern", "box_bank", "box_bank_low"]
VARIANTS = {}
HUNG = ("mezz_fascia", "mezz_fascia_wall", "mezz_fascia_corner", "vault_soffit", "vault_soffit_spalled", "vault_soffit_plate", "vault_girder", "vault_corbel", "breach_shaft")


# --- Helpers ---------------------------------------------------------------------------------------------

def poly(k, pts, sw: str, grad=(0.2, 1.0), y_range=None):
	"""A flat face through game points, counter-clockwise seen from its front."""
	f = k.bm.faces.new([k.bm.verts.new(B(q)) for q in pts])
	k.paint([f], sw, grad, False, y_range)
	return f


def slab_xy(k, pts, z0: float, z1: float, sw: str, grad=(0.2, 1.0), y_range=None) -> None:
	"""A convex outline of (x, y) points (counter-clockwise seen from +z) from z0 back to its face at z1; no back."""
	poly(k, [(x, y, z1) for x, y in pts], sw, grad, y_range)
	n = len(pts)
	for i in range(n):
		a, b = pts[i], pts[(i + 1) % n]
		poly(k, [(a[0], a[1], z1), (a[0], a[1], z0), (b[0], b[1], z0), (b[0], b[1], z1)], sw, grad, y_range)


def rock(k, c, r: float, sw: str, rng, squash=(1.0, 0.7, 1.0), grad=(0.25, 1.0)) -> None:
	"""An angular lump: a jittered icosphere, flat shaded (as the cellar kit's)."""
	made = bmesh.ops.create_icosphere(k.bm, subdivisions=1, radius=1.0)
	verts = made["verts"]
	turn = Matrix.Rotation(rng.random() * 6.283, 4, "Z") @ Matrix.Rotation(rng.random() * 0.8, 4, "X")
	for v in verts:
		p = v.co * (0.72 + 0.42 * rng.random())
		v.co = B(c) + turn @ Vector((p.x * r * squash[0], p.y * r * squash[2], p.z * r * squash[1]))
	k.paint(list({f for v in verts for f in v.link_faces}), sw, grad)


def lozenge(k, at, s: float, axis: str, sw: str = "brass", t: float = 0.006) -> None:
	"""A flat diamond on a face: `axis` is the game axis the face looks along ("z" or "x")."""
	if axis == "z":
		k.rbox(at, (s, s, t), 0.0, sw, xf=rot("z", 45), grad=(0.45, 0.95))
	else:
		k.rbox(at, (t, s, s), 0.0, sw, xf=rot("x", 45), grad=(0.45, 0.95))


# --- The hall ---------------------------------------------------------------------------------------------

def _pillar(k, h: float, shaft: float, base: float, cap: float) -> None:
	"""A square marble pillar, floor to ceiling: a green marble plinth with a brass torus, a cream shaft with a
	jade and brass inlay on each face, and a capital of a brass necking, a jade band of gold lozenges and a
	cream abacus."""
	k.rbox((0, 0.09, 0), (base, 0.18, base), 0.014, "marble_green", grad=(0.1, 0.9))
	k.rbox((0, 0.205, 0), (base - 0.07, 0.05, base - 0.07), 0.02, "brass", 1, True, grad=(0.35, 0.95))
	k.rbox((0, 0.265, 0), (shaft + 0.06, 0.07, shaft + 0.06), 0.02, "marble_cream", grad=(0.3, 0.9))
	y0, y1 = 0.3, h - 0.5
	mid = (y0 + y1) / 2.0
	k.rbox((0, mid, 0), (shaft, y1 - y0, shaft), 0.03, "marble_cream", grad=(0.12, 1.0))
	w = shaft * 0.44
	hh = y1 - y0 - 0.5
	off = shaft / 2.0
	for dx, dz in ((0, 1), (1, 0), (0, -1), (-1, 0)):
		for grow, t, sw, grad in ((0.035, 0.004, "brass", (0.3, 0.95)), (0.0, 0.007, "marble_green", (0.15, 1.0))):
			size = (w + grow if dz else t * 2, hh + grow, t * 2 if dz else w + grow)
			k.rbox((dx * off, mid, dz * off), size, 0.0, sw, grad=grad)
	# the capital
	k.rbox((0, y1 + 0.02, 0), (shaft + 0.035, 0.04, shaft + 0.035), 0.012, "brass", 1, True, grad=(0.4, 0.95))
	k.rbox((0, y1 + 0.08, 0), (shaft + 0.02, 0.08, shaft + 0.02), 0.01, "marble_cream", grad=(0.3, 0.9))
	band = (shaft + cap) / 2.0
	k.rbox((0, y1 + 0.18, 0), (band, 0.12, band), 0.008, "ceramic_jade", grad=(0.25, 1.0))
	for dx, dz in ((0, 1), (1, 0), (0, -1), (-1, 0)):
		lozenge(k, (dx * band / 2.0, y1 + 0.18, dz * band / 2.0), 0.06, "z" if dz else "x")
	k.rbox((0, y1 + 0.25, 0), (band + 0.012, 0.02, band + 0.012), 0.006, "brass", grad=(0.45, 0.95))
	k.rbox((0, (y1 + 0.26 + h) / 2.0, 0), (cap, h - y1 - 0.26, cap), 0.012, "marble_cream", grad=(0.35, 1.0))


def hall_column() -> Piece:
	"""A column under the mezzanine's walks: 0.5 m square, floor to the hall's ceiling. Its capital stays
	a centimetre inside the column's own 0.5 m (the balcony's fascia runs past its face)."""
	p = Piece("hall_column")
	_pillar(p.paint, 3.5, 0.42, 0.58, 0.48)
	return p


def dep_pillar() -> Piece:
	"""A deposit hall pillar: a 0.56 m shaft on a 0.78 m plinth, to the basement's ceiling."""
	p = Piece("dep_pillar")
	_pillar(p.paint, 3.185, 0.56, 0.78, 0.74)
	return p


def stair_base_side() -> Piece:
	"""One side of the grand stair's closed base: a raking stone wall from the origin (its foot, where the
	flight leaves the floor) along +x up to BASE_H at BASE_RUN, its face to +z. A green marble plinth, a brass
	fillet, a brass rake moulding under the flight over a jade band, and five jade panels in brass frames
	that grow with the flight."""
	p = Piece("stair_base_side")
	k = p.paint
	s = BASE_H / BASE_RUN
	yr = (0.0, BASE_H)
	poly(k, [(0, 0, 0.012), (BASE_RUN, 0, 0.012), (BASE_RUN, BASE_H, 0.012)], "marble_cream", (0.2, 1.0), yr)
	slab_xy(k, [(0, 0), (BASE_RUN, 0), (BASE_RUN, 0.3), (0.3 / s, 0.3)], 0.0, 0.05, "marble_green", (0.1, 0.85))
	slab_xy(k, [(0.3 / s, 0.3), (BASE_RUN, 0.3), (BASE_RUN, 0.335), (0.335 / s, 0.335)], 0.0, 0.058, "brass", (0.4, 0.95))
	slab_xy(k, [(1.2, s * 1.2 - 0.07), (BASE_RUN, BASE_H - 0.07), (BASE_RUN, BASE_H), (1.2, s * 1.2)], 0.0, 0.05, "brass", (0.35, 0.95))
	slab_xy(k, [(1.7, s * 1.7 - 0.19), (BASE_RUN, BASE_H - 0.19), (BASE_RUN, BASE_H - 0.07), (1.7, s * 1.7 - 0.07)], 0.0, 0.03, "ceramic_jade", (0.25, 1.0))
	for i in range(1, 6):
		xa = 2.2 + i * 1.3
		xb = xa + 1.05
		yb = 0.47
		top = lambda x: s * x - 0.31  # noqa: E731
		slab_xy(k, [(xa, yb), (xb, yb), (xb, top(xb)), (xa, top(xa))], 0.012, 0.03, "brass", (0.35, 0.95))
		slab_xy(k, [(xa + 0.045, yb + 0.045), (xb - 0.045, yb + 0.045), (xb - 0.045, top(xb - 0.045) - 0.045), (xa + 0.045, top(xa + 0.045) - 0.045)],
			0.012, 0.038, "marble_green", (0.15, 1.0))
		lozenge(k, ((xa + xb) / 2.0, (yb + top((xa + xb) / 2.0)) / 2.0, 0.04), 0.1, "z")
	return p


def stair_base_back() -> Piece:
	"""The base's back, under the stair's landing: BASE_W wide and BASE_H tall about the middle of its foot,
	its face to +z. The side's plinth, fillet and cornice, a jade panel either side, and between them a small
	jade service door (the cleaners' cupboard under the stairs) with a brass knob and a brass plate over it."""
	p = Piece("stair_base_back")
	k = p.paint
	hw = BASE_W / 2.0
	poly(k, [(-hw, 0, 0.012), (hw, 0, 0.012), (hw, BASE_H, 0.012), (-hw, BASE_H, 0.012)], "marble_cream", (0.2, 1.0))
	k.rbox((0, 0.15, 0.025), (BASE_W, 0.3, 0.05), 0.0, "marble_green", grad=(0.1, 0.85))
	k.rbox((0, 0.3175, 0.029), (BASE_W, 0.035, 0.058), 0.0, "brass", grad=(0.4, 0.95))
	k.rbox((0, BASE_H - 0.035, 0.025), (BASE_W, 0.07, 0.05), 0.0, "brass", grad=(0.35, 0.95))
	k.rbox((0, BASE_H - 0.13, 0.015), (BASE_W, 0.12, 0.03), 0.0, "ceramic_jade", grad=(0.25, 1.0))
	for sx in (-1, 1):
		frame(k, sx * 1.02, 1.72, 0.66, 2.3, [(0.0, 0.012), (0.0, 0.03), (0.045, 0.03), (0.045, 0.012)], "brass", grad=(0.35, 0.95))
		k.rbox((sx * 1.02, 1.72, 0.019), (0.57, 2.21, 0.038 - 0.012), 0.0, "marble_green", grad=(0.15, 1.0))
		lozenge(k, (sx * 1.02, 1.72, 0.035), 0.1, "z")
	# the service door
	frame(k, 0.0, 1.32, 1.06, 2.04, [(0.0, 0.012), (0.0, 0.06), (0.03, 0.066), (0.08, 0.05), (0.08, 0.012)], "walnut", grad=(0.2, 0.95))
	k.rbox((0, 1.32, 0.026), (0.9, 1.88, 0.03), 0.0, "ceramic_jade", grad=(0.1, 1.0))
	for cy, h in ((0.86, 0.72), (1.76, 0.72)):
		k.rbox((0, cy, 0.043), (0.66, h, 0.008), 0.004, "iron_green", grad=(0.25, 0.95))
		k.rbox((0, cy, 0.048), (0.54, h - 0.12, 0.008), 0.004, "ceramic_jade", grad=(0.3, 1.0))
	k.rbox((0, 0.46, 0.044), (0.84, 0.14, 0.006), 0.0, "brass", grad=(0.35, 0.95))
	k.lathe([(0.03, 0.0), (0.03, 0.006), (0.016, 0.014), (0.024, 0.03), (0.03, 0.045), (0.02, 0.058), (0.0, 0.06)], "brass", 8, c=(0.36, 1.3, 0.041), xf=FRONT,
		grad=(0.4, 1.0), cap_bottom=False)
	k.rbox((0, 2.5, 0.02), (0.5, 0.14, 0.016), 0.004, "brass", grad=(0.4, 0.95))
	k.rbox((0, 2.5, 0.03), (0.42, 0.08, 0.004), 0.0, "iron_green", grad=(0.4, 0.9))
	return p


def stair_base_top() -> Piece:
	"""The base's top under the flight: a metre square of shadowed stone hung from the origin (HSHallArt
	stretches and rakes it)."""
	p = Piece("stair_base_top")
	poly(p.paint, [(-0.5, 0, 0.5), (0.5, 0, 0.5), (0.5, 0, -0.5), (-0.5, 0, -0.5)], "marble_cream", (0.1, 0.3))
	poly(p.paint, [(-0.5, -0.004, -0.5), (0.5, -0.004, -0.5), (0.5, -0.004, 0.5), (-0.5, -0.004, 0.5)], "marble_cream", (0.1, 0.3))
	return p


def mezz_fascia() -> Piece:
	"""A metre of the mezzanine's balcony edge where it overhangs the hall: hung from the origin (on the
	slab's edge, at the walk's floor), its face to +z into the atrium, 7.5 cm proud and 0.44 m deep (it hides
	the slab's edge and hangs 0.24 m under the ceiling as a beam's face). A brass bead, a cream cyma, a jade
	frieze with a gold lozenge, a brass fillet and a cream foot."""
	p = Piece("mezz_fascia")
	k = p.paint
	k.rbox((0, -0.015, 0.0375), (1.0, 0.03, 0.075), 0.008, "brass", 1, True, grad=(0.4, 0.95))
	k.rbox((0, -0.065, 0.031), (1.0, 0.07, 0.062), 0.012, "marble_cream", grad=(0.35, 0.95))
	k.rbox((0, -0.22, 0.02), (1.0, 0.24, 0.04), 0.0, "ceramic_jade", grad=(0.2, 1.0))
	lozenge(k, (0.0, -0.22, 0.041), 0.085, "z")
	for sx in (-0.5, 0.5):
		lozenge(k, (sx * 0.5, -0.22, 0.041), 0.036, "z")
	k.rbox((0, -0.355, 0.027), (1.0, 0.03, 0.054), 0.006, "brass", grad=(0.4, 0.95))
	k.rbox((0, -0.405, 0.022), (1.0, 0.07, 0.044), 0.008, "marble_cream", grad=(0.25, 0.85))
	return p


def mezz_fascia_wall() -> Piece:
	"""A metre of the balcony's edge where a wall stands under it (the tellers' counter's): a coping from the
	slab's edge (the origin, at the walk's floor) out over the wall's top, 0.2 m deep to the wall's own
	cornice: a cream cyma, a jade band of lozenges and a brass capping."""
	p = Piece("mezz_fascia_wall")
	k = p.paint
	k.rbox((0, -0.165, 0.11), (1.0, 0.07, 0.22), 0.012, "marble_cream", grad=(0.3, 0.9))
	k.rbox((0, -0.09, 0.095), (1.0, 0.08, 0.19), 0.0, "ceramic_jade", grad=(0.2, 1.0))
	lozenge(k, (0.0, -0.09, 0.191), 0.05, "z")
	for sx in (-0.5, 0.5):
		lozenge(k, (sx * 0.5, -0.09, 0.191), 0.028, "z")
	k.rbox((0, -0.025, 0.12), (1.0, 0.05, 0.24), 0.01, "brass", 1, True, grad=(0.4, 0.95))
	return p


def mezz_fascia_corner() -> Piece:
	"""The block that turns the fascia round an outside corner: 9 cm square in +x, +z from the origin (the
	corner of the slab, at the walk's floor), the fascia's depth; a brass drop under it."""
	p = Piece("mezz_fascia_corner")
	k = p.paint
	k.rbox((0.045, -0.015, 0.045), (0.09, 0.03, 0.09), 0.008, "brass", 1, True, grad=(0.4, 0.95))
	k.rbox((0.04, -0.235, 0.04), (0.08, 0.41, 0.08), 0.008, "marble_cream", grad=(0.25, 0.95))
	k.lathe([(0.0, 0.0), (0.022, 0.012), (0.03, 0.03)], "brass", 6, c=(0.04, -0.46, 0.04), grad=(0.4, 0.95), cap_top=False)
	return p


# --- The staff doors' overpanels -----------------------------------------------------------------------

def door_transom() -> Piece:
	"""The fixed panel over a staff door's leaves, 2 m wide (stretched to its doorway), the same on both
	faces: the leaves' jade in a dark green frame, three brass-rimmed lights with a glazing bar, and a brass
	transom rail along its foot."""
	p = Piece("door_transom")
	k = p.paint
	k.rbox((0, 0.155, 0.0), (2.0, 0.31, 0.09), 0.006, "ceramic_jade", grad=(0.1, 1.0))
	for s, _face in FACES:
		z = s * 0.045
		k.rbox((0, 0.165, z + s * 0.004), (1.9, 0.23, 0.008), 0.003, "iron_green", grad=(0.25, 0.95))
		for cx in (-0.62, 0.0, 0.62):
			k.rbox((cx, 0.165, z + s * 0.009), (0.52, 0.17, 0.01), 0.004, "brass", grad=(0.4, 0.95))
			k.rbox((cx, 0.165, z + s * 0.014), (0.46, 0.115, 0.006), 0.0, "glass_pale", grad=(0.3, 0.95))
			for dx in (-0.077, 0.077):
				k.rbox((cx + dx, 0.165, z + s * 0.018), (0.01, 0.115, 0.004), 0.0, "brass", grad=(0.5, 0.9))
		k.rbox((0, 0.022, z + s * 0.007), (1.96, 0.03, 0.012), 0.004, "brass", grad=(0.4, 0.95))
	return p


def door_transom_steel() -> Piece:
	"""The side door's overpanel: its riveted dark green steel, a louvred vent behind a steel frame, both faces."""
	p = Piece("door_transom_steel")
	k = p.paint
	k.rbox((0, 0.155, 0.0), (2.0, 0.31, 0.09), 0.004, "iron_green", grad=(0.1, 1.0))
	for s, face in FACES:
		z = s * 0.045
		k.rbox((0, 0.155, z + s * 0.006), (1.5, 0.22, 0.012), 0.0, "steel", grad=(0.3, 0.9))
		k.rbox((0, 0.155, z + s * 0.008), (1.4, 0.16, 0.012), 0.0, "rubber", grad=(0.3, 0.7))
		for i in range(6):
			k.rbox((0, 0.092 + i * 0.026, z + s * 0.016), (1.4, 0.006, 0.022), 0.0, "steel", xf=rot("x", 32 * s), grad=(0.4, 0.95))
		for sx in (-1, 1):
			for sy in (-1, 1):
				dome(k, (sx * 0.88, 0.155 + sy * 0.1, z), 0.016, "steel", 4, grad=(0.6, 0.95), face=face)
	return p


# --- The security room's wall on the light-well, and the cameras -----------------------------------------

def blind_window() -> Piece:
	"""A blind window on a staff wall: the origin on the floor at the wall's face, the window from 0.95 to
	2.45 m, its face to +z. A walnut frame and sill, two frosted lights, a venetian blind drawn two thirds
	down behind the glass bars, its cord and brass acorn."""
	p = Piece("blind_window")
	k = p.paint
	frame(k, 0.0, 1.72, 1.3, 1.46, [(0.0, 0.0), (0.0, 0.06), (0.03, 0.07), (0.08, 0.05), (0.09, 0.02)], "walnut", grad=(0.2, 0.95))
	k.rbox((0, 1.72, 0.012), (1.14, 1.3, 0.016), 0.0, "glass_pale", grad=(0.25, 0.9))
	k.rbox((0, 1.22, 0.022), (1.12, 0.3, 0.004), 0.0, "glass_dark", grad=(0.3, 0.8))
	for i in range(13):
		k.rbox((0, 2.3 - i * 0.07, 0.03), (1.1, 0.008, 0.05), 0.0, "enamel_cream", xf=rot("x", 28), grad=(0.5, 0.95))
	k.rbox((0, 1.4, 0.03), (1.1, 0.03, 0.04), 0.004, "walnut_dark", grad=(0.3, 0.9))
	k.rbox((0, 2.36, 0.032), (1.12, 0.05, 0.05), 0.004, "walnut_dark", grad=(0.3, 0.9))
	k.rbox((0, 1.72, 0.048), (0.04, 1.3, 0.03), 0.004, "walnut", grad=(0.2, 0.95))
	k.rbox((0, 1.72, 0.048), (1.14, 0.035, 0.03), 0.004, "walnut", grad=(0.3, 0.9))
	k.tube([(0.5, 2.34, 0.062), (0.5, 1.6, 0.066)], 0.004, "cloth_cream", 4, grad=(0.4, 0.9), caps=False)
	k.lathe([(0.0, 0.0), (0.014, 0.012), (0.01, 0.03), (0.0, 0.036)], "brass", 6, c=(0.5, 1.565, 0.066), grad=(0.4, 0.95))
	k.rbox((0, 0.97, 0.05), (1.42, 0.05, 0.1), 0.012, "walnut", grad=(0.35, 1.0))
	k.rbox((0, 0.955, 0.03), (1.3, 0.03, 0.05), 0.006, "walnut_dark", grad=(0.3, 0.8))
	return p


def cam_mount() -> Piece:
	"""A security camera's ceiling bracket: the origin at the camera's pivot, a steel stem up from a brass
	boss over the housing (0.125 m up, clear of it) to a dark green rose on the ceiling 0.5 m above
	(HSSecurityArt stretches it to the ceiling over each camera)."""
	p = Piece("cam_mount")
	k = p.paint
	k.lathe([(0.03, 0.44), (0.06, 0.455), (0.085, 0.47), (0.085, 0.5)], "iron_green", 10, grad=(0.3, 0.95), cap_bottom=False)
	k.tube([(0, 0.13, 0), (0, 0.45, 0)], 0.02, "steel", 6, grad=(0.25, 0.95), caps=False)
	k.lathe([(0.0, 0.125), (0.045, 0.133), (0.045, 0.155), (0.024, 0.165)], "brass", 8, grad=(0.4, 0.95), cap_bottom=False, cap_top=False)
	k.lathe([(0.024, 0.4), (0.034, 0.41), (0.034, 0.43), (0.024, 0.44)], "brass", 8, grad=(0.4, 0.95), cap_bottom=False, cap_top=False)
	return p


def cam_head() -> Piece:
	"""A security camera's housing about its pivot, looking down -z (the base camera's head: its lamp and
	its light are the game's own): a cream enamel body with a jade band, a dark green sunshield, a brass-
	ringed lens and a cable looped back to the bracket."""
	p = Piece("cam_head")
	k = p.paint
	k.rbox((0, 0, 0), (0.24, 0.2, 0.5), 0.03, "enamel_cream", 1, True, grad=(0.25, 1.0))
	k.rbox((0, 0, 0.12), (0.246, 0.206, 0.05), 0.0, "ceramic_jade", grad=(0.3, 1.0))
	k.rbox((0, 0.112, -0.04), (0.29, 0.024, 0.56), 0.008, "iron_green", grad=(0.4, 0.95))
	for sx in (-1, 1):
		k.rbox((sx * 0.137, 0.07, -0.2), (0.016, 0.07, 0.22), 0.0, "iron_green", grad=(0.3, 0.9))
	k.lathe([(0.075, 0.0), (0.075, 0.04), (0.062, 0.052)], "rubber", 10, c=(0, -0.01, -0.25), xf=BACK, grad=(0.3, 0.9), cap_bottom=False)
	disc(k, (0, -0.01, -0.3), 0.058, 0.006, "glass_dark", 10, grad=(0.3, 0.95), face=BACK)
	k.lathe([(0.08, 0.0), (0.088, 0.008), (0.08, 0.016)], "brass", 10, c=(0, -0.01, -0.252), xf=BACK, grad=(0.4, 0.95), cap_bottom=False, cap_top=False)
	disc(k, (0, -0.02, 0.25), 0.03, 0.02, "steel", 8, grad=(0.4, 0.95), face=FRONT)
	k.tube([(0, -0.02, 0.265), (0, 0.03, 0.282), (0, 0.1, 0.26), (0, 0.14, 0.19)], 0.011, "rubber", 5, grad=(0.3, 0.9))
	return p


# --- Under the vault, the hole and the coal hoist (the cellar and mine's own swatches) -----------------------

def _soffit(name: str, v: int) -> Piece:
	"""The vault's underside over the old working: a 2 x 2 m bay hung from the origin (the middle of the
	ceiling's face; HSMineBreachArt tiles and stretches it over the chamber). Board-marked concrete with
	form-tie holes; look 1 has a spalled patch with the reinforcing bars showing, look 2 a
	riveted plate of the vault's steel lining let into the pour."""
	p = Piece(name)
	with cellar_swatches():
		k = p.cellar
		rng = random.Random(311 + v)
		k.rbox((0.0, -0.006, 0.0), (2.0, 0.012, 2.0), 0.0, "stone", grad=(0.35, 0.8))
		for i in range(5):  # the shuttering boards: every other one a shade paler, a dark joint between
			if i % 2 == 0:
				k.rbox((-0.8 + 0.4 * i, -0.0125, 0.0), (0.386, 0.002, 1.98), 0.0, "rock_pale", grad=(0.35, 0.7))
			k.rbox((-0.6 + 0.4 * i if i < 4 else -1.0 + 0.007, -0.0135, 0.0), (0.014, 0.004, 1.98), 0.0, "rock", grad=(0.3, 0.6))
		for x in (-0.6, 0.2, 0.6):
			for z in (-0.5, 0.5):
				k.rbox((x + 0.03 * rng.random(), -0.014, z), (0.035, 0.002, 0.035), 0.0, "soot", grad=(0.5, 0.9))
		if v == 1:
			k.rbox((0.25, -0.0125, -0.2), (0.7, 0.003, 0.55), 0.0, "soot", grad=(0.5, 1.0))
			for i in range(4):
				z = -0.4 + 0.13 * i
				k.tube([(-0.1, -0.016, z), (0.25, -0.03 - 0.006 * (i % 2), z + 0.01), (0.6, -0.016, z)], 0.011, "rust", sides=5, grad=(0.3, 1.0), caps=False)
			for i in range(4):
				x = 0.0 + 0.17 * i
				k.tube([(x, -0.03, -0.46), (x + 0.01, -0.04, -0.2), (x, -0.03, 0.06)], 0.009, "rust_pale", sides=5, grad=(0.3, 1.0), caps=False)
		elif v == 2:
			k.rbox((0.1, -0.02, 0.1), (1.0, 0.016, 0.8), 0.004, "iron", grad=(0.3, 0.9))
			k.rbox((0.1, -0.03, 0.1), (1.0, 0.006, 0.06), 0.0, "rust", grad=(0.3, 0.9))
			for i in range(5):
				for sz in (-1, 1):
					k.lathe([(0.02, 0.0), (0.014, 0.012), (0.0, 0.015)], "rust_pale", 6, c=(-0.3 + 0.2 * i, -0.028, 0.1 + sz * 0.34), xf=rot("x", 180.0),
						grad=(0.4, 0.9), cap_bottom=False)
	return p


def vault_soffit() -> Piece:
	"""A plain bay of the vault's underside (see _soffit)."""
	return _soffit("vault_soffit", 0)


def vault_soffit_spalled() -> Piece:
	"""A bay with a spalled patch, the reinforcing bars showing."""
	return _soffit("vault_soffit_spalled", 1)


def vault_soffit_plate() -> Piece:
	"""A bay with a riveted plate of the vault's steel lining let into the pour."""
	return _soffit("vault_soffit_plate", 2)


def vault_girder() -> Piece:
	"""A riveted steel girder under the vault's floor: 6 m along z about the origin (on the ceiling's face,
	its middle), 0.32 m deep. Flanges, a web with stiffeners, a row of rivets either side of the bottom
	flange, and a concrete padstone under each end where it bears on the old rock."""
	p = Piece("vault_girder")
	with cellar_swatches():
		k = p.cellar
		k.rbox((0, -0.015, 0), (0.26, 0.03, 6.0), 0.0, "iron", grad=(0.3, 0.8))
		k.rbox((0, -0.16, 0), (0.03, 0.26, 6.0), 0.0, "rust", grad=(0.2, 0.9))
		k.rbox((0, -0.305, 0), (0.26, 0.035, 6.0), 0.004, "iron", grad=(0.2, 0.85))
		for i in range(7):
			z = -2.7 + 0.9 * i
			k.rbox((0, -0.16, z), (0.24, 0.26, 0.02), 0.0, "iron", grad=(0.2, 0.85))
		for i in range(12):
			z = -2.75 + 0.5 * i
			for sx in (-1, 1):
				k.lathe([(0.018, 0.0), (0.013, 0.01), (0.0, 0.013)], "rust_pale", 5, c=(sx * 0.085, -0.3225, z), xf=rot("x", 180.0), grad=(0.4, 0.9), cap_bottom=False)
		for sz in (-1, 1):
			k.rbox((0, -0.34, sz * 2.86), (0.32, 0.035, 0.28), 0.006, "rock_pale", grad=(0.2, 0.8))
	return p


def vault_corbel() -> Piece:
	"""A metre of the vault's footing where its slab bears on the working's wall: hung from the origin (the
	wall's face at the ceiling), 0.42 m out and 0.5 m down in three board-marked steps, a rust run and a tie
	bar's end."""
	p = Piece("vault_corbel")
	with cellar_swatches():
		k = p.cellar
		k.rbox((0, -0.1, 0.21), (1.0, 0.2, 0.42), 0.0, "stone", grad=(0.3, 0.85))
		k.rbox((0, -0.29, 0.14), (1.0, 0.18, 0.28), 0.0, "stone", grad=(0.25, 0.8))
		k.rbox((0, -0.44, 0.07), (1.0, 0.12, 0.14), 0.0, "rock_pale", grad=(0.2, 0.75))
		for y, z in ((-0.2, 0.35), (-0.38, 0.21)):
			k.rbox((0, y, z + 0.071), (0.99, 0.012, 0.004), 0.0, "soot", grad=(0.5, 0.9))
		k.rbox((0.22, -0.1, 0.4215), (0.07, 0.19, 0.003), 0.0, "rust", grad=(0.3, 0.9))
		k.tube([(-0.25, -0.08, 0.41), (-0.25, -0.1, 0.415)], 0.012, "rust_pale", sides=5, grad=(0.3, 1.0))
	return p


def breach_shaft() -> Piece:
	"""The hole broken up through the vault's floor (1.6 m square, a metre of floor): the origin at its
	middle on the vault's floor. Its four broken faces down to the chamber's roof: the floor's screed, the
	torn edge of the vault's steel lining, a metre of concrete with cut bars sticking out, and a ragged lip
	of broken chunks along its foot, all inside the hole. The north face (-z) is left clean for the rope ladder."""
	p = Piece("breach_shaft")
	with cellar_swatches():
		k = p.cellar
		rng = random.Random(401)
		h = 0.8
		corners = [(-h, -h), (h, -h), (h, h), (-h, h)]
		layers = (("lime", 0.0, -0.05, (0.3, 0.9)), ("iron", -0.05, -0.09, (0.3, 0.9)), ("stone", -0.09, -1.0, (0.2, 0.9)))
		for i in range(4):
			a, b = corners[i], corners[(i + 1) % 4]
			for sw, y0, y1, grad in layers:  # faces look into the hole
				poly(k, [(a[0], y0, a[1]), (b[0], y0, b[1]), (b[0], y1, b[1]), (a[0], y1, a[1])], sw, grad)
		# cold joints and cut bars on the east, south and west faces
		for i, (nx, nz) in enumerate(((1, 0), (0, 1), (-1, 0))):
			for j in range(4):
				t = -0.55 + 0.37 * j + 0.08 * rng.random()
				y = -0.3 - 0.5 * rng.random()
				at = (nx * h + abs(nz) * t, y, nz * h + abs(nx) * t)
				tip = (at[0] - nx * (0.07 + 0.06 * rng.random()), y - 0.03 - 0.04 * rng.random(), at[2] - nz * (0.07 + 0.06 * rng.random()))
				k.tube([at, tip], 0.011, "rust" if j % 2 else "rust_pale", sides=5, grad=(0.3, 1.0))
			for j in range(5):  # the lip: chunks still hanging on the bars, flat against the face
				t = -0.62 + 0.31 * j + 0.06 * rng.random()
				d = 0.04 + 0.04 * rng.random()
				w = 0.2 + 0.1 * rng.random()
				tall = 0.1 + 0.08 * rng.random()
				c = (nx * (h - d / 2.0 - 0.01) + abs(nz) * t, -1.0 + tall / 2.0 - 0.04 * rng.random(), nz * (h - d / 2.0 - 0.01) + abs(nx) * t)
				k.rbox(c, (d, tall, w) if nx else (w, tall, d), 0.01, "stone" if j % 2 else "lime", xf=rot("x" if nx else "z", 24.0 * (rng.random() - 0.5)), grad=(0.25, 0.95))
	return p


def breach_rim_top() -> Piece:
	"""The broken rim round the hole on the vault's floor: about the hole's middle on the floor, the hole
	1.6 m square, the rim 0.28 m wide round it and no higher than 8 cm. Slabs of the floor heaved up and
	cracked, the concrete under them in lumps, dust."""
	p = Piece("breach_rim_top")
	with cellar_swatches():
		k = p.cellar
		rng = random.Random(409)
		for side, (nx, nz) in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
			n = 5
			for j in range(n):
				t = -0.78 + 1.56 * (j + 0.5) / n + 0.05 * (rng.random() - 0.5)
				d = 0.92 + 0.04 * rng.random()
				w = 0.27 + 0.05 * rng.random()
				tilt = (6.0 + 9.0 * rng.random()) * (1 if (j + side) % 2 else -1)
				c = (nx * d + abs(nz) * t, 0.052, nz * d + abs(nx) * t)
				size = (w, 0.03, 0.2) if nz else (0.2, 0.03, w)
				k.rbox(c, size, 0.004, "stone" if (j + side) % 3 else "lime", xf=rot("x" if nz else "z", tilt * (nz if nz else -nx)), grad=(0.3, 1.0))
				if j % 2 == 0:
					rock(k, (nx * (d + 0.06) + abs(nz) * (t + 0.1), 0.03, nz * (d + 0.06) + abs(nx) * (t + 0.1)), 0.03 + 0.015 * rng.random(), "stone", rng,
						squash=(1.0, 0.5, 1.0))
		for sx in (-1, 1):
			for sz in (-1, 1):
				k.rbox((sx * 0.92, 0.022, sz * 0.92), (0.22, 0.036, 0.22), 0.004, "lime", xf=rot("y", 12.0 * sx * sz), grad=(0.3, 1.0))
	return p


def hoist_panel() -> Piece:
	"""The old coal hoist's control: 0.6 wide, 0.5 tall, its back to the wall or its post at -z. A rusted
	iron backplate, a cast box with a knife switch (an oak handle, brass blades), a brass bell and a painted
	label plate, riveted at the corners."""
	p = Piece("hoist_panel")
	with cellar_swatches():
		k = p.cellar
		k.rbox((0, 0.25, -0.035), (0.6, 0.5, 0.03), 0.006, "rust", grad=(0.15, 0.95))
		for sx in (-1, 1):
			for sy in (-1, 1):
				dome(k, (sx * 0.26, 0.25 + sy * 0.21, -0.02), 0.016, "iron", 5, grad=(0.5, 0.95), face=FRONT)
		k.rbox((-0.1, 0.22, 0.01), (0.3, 0.36, 0.07), 0.012, "iron", grad=(0.2, 0.95))
		k.rbox((-0.1, 0.22, 0.047), (0.22, 0.28, 0.006), 0.0, "tin", grad=(0.3, 0.9))
		for sx in (-1, 1):
			k.rbox((-0.1 + sx * 0.05, 0.2, 0.056), (0.016, 0.2, 0.012), 0.0, "brass", grad=(0.35, 0.95))
		k.rbox((-0.1, 0.3, 0.07), (0.14, 0.02, 0.02), 0.004, "brass", grad=(0.4, 0.95))
		k.tube([(-0.1, 0.3, 0.07), (-0.1, 0.36, 0.105)], 0.016, "oak", 6, grad=(0.3, 1.0))
		k.lathe([(0.0, 0.0), (0.02, 0.006), (0.024, 0.022), (0.0, 0.03)], "oak", 6, c=(-0.1, 0.355, 0.1), xf=rot("x", 60), grad=(0.4, 1.0))
		k.lathe([(0.07, 0.0), (0.066, 0.02), (0.045, 0.04), (0.012, 0.05), (0.0, 0.05)], "brass", 10, c=(0.17, 0.33, -0.02), xf=FRONT, grad=(0.3, 1.0), cap_bottom=False)
		dome(k, (0.17, 0.33, 0.03), 0.012, "iron", 5, grad=(0.5, 0.95), face=FRONT)
		k.rbox((0.17, 0.12, -0.016), (0.18, 0.11, 0.008), 0.003, "paint_cream", grad=(0.4, 0.95))
		for i in range(3):
			k.rbox((0.17 - 0.01 * (i % 2), 0.15 - i * 0.03, -0.011), (0.12 - 0.02 * (i % 2), 0.008, 0.002), 0.0, "soot", grad=(0.5, 0.9))
		k.tube([(-0.1, 0.4, 0.0), (-0.1, 0.5, -0.01)], 0.014, "tin", 5, grad=(0.3, 0.9), caps=False)
	return p


def hoist_post() -> Piece:
	"""The post the yard's hoist control stands on: a rusted iron tube on a bolted foot, 0.86 m, a collar under its top."""
	p = Piece("hoist_post")
	with cellar_swatches():
		k = p.cellar
		k.rbox((0, 0.012, 0), (0.22, 0.024, 0.22), 0.004, "iron", grad=(0.3, 0.9))
		for sx in (-1, 1):
			for sz in (-1, 1):
				k.lathe([(0.016, 0.0), (0.016, 0.01), (0.0, 0.014)], "rust_pale", 5, c=(sx * 0.08, 0.024, sz * 0.08), grad=(0.4, 0.95), cap_bottom=False)
		k.lathe([(0.05, 0.024), (0.036, 0.06), (0.034, 0.78), (0.046, 0.8), (0.046, 0.84), (0.034, 0.86)], "rust", 8, grad=(0.15, 0.95))
	return p


def crate_step() -> Piece:
	"""The crate to step up onto the platform by: 0.8 x 0.3 x 1.0, old boards on a dark carcass, two battens
	across its top, a rope handle at one end."""
	p = Piece("crate_step")
	with cellar_swatches():
		k = p.cellar
		k.rbox((0, 0.145, 0), (0.76, 0.27, 0.96), 0.006, "oak_dark", grad=(0.1, 0.7))
		for i in range(2):
			y = 0.075 + 0.14 * i
			k.rbox((0, y, 0), (0.8, 0.12, 1.0), 0.008, "oak" if i else "timber", grad=(0.2, 0.95))
		for i in range(4):
			x = -0.3 + 0.2 * i
			k.rbox((x, 0.288, 0.0), (0.18, 0.024, 1.0), 0.005, "timber" if i % 2 else "oak", grad=(0.4, 1.0))
		for sx in (-1, 1):
			for sz in (-1, 1):
				k.rbox((sx * 0.37, 0.15, sz * 0.47), (0.06, 0.3, 0.06), 0.008, "oak", grad=(0.1, 1.0))
		k.tube([(-0.12, 0.2, 0.49), (-0.06, 0.13, 0.497), (0.06, 0.13, 0.497), (0.12, 0.2, 0.49)], 0.011, "straw", 5, grad=(0.3, 1.0))
	return p


# --- The deposit hall --------------------------------------------------------------------------------------

def wall_bench() -> Piece:
	"""A wall bench, 3 m, its back to the wall at -z: a walnut plinth and frame, three buttoned oxblood
	leather cushions, a panelled back under a dark cap rail, a scrolled arm at each end."""
	p = Piece("wall_bench")
	k = p.paint
	k.rbox((0, 0.18, -0.01), (2.94, 0.36, 0.5), 0.006, "walnut_dark", grad=(0.1, 0.85))
	k.rbox((0, 0.38, 0.0), (3.0, 0.05, 0.55), 0.012, "walnut", grad=(0.35, 0.95))
	for i in range(3):
		cx = -0.97 + 0.97 * i
		k.rbox((cx, 0.435, 0.03), (0.95, 0.07, 0.46), 0.028, "leather", 2, True, grad=(0.3, 1.0))
		for bx in (-0.24, 0.24):
			for bz in (-0.08, 0.14):
				k.lathe([(0.016, 0.0), (0.01, 0.006), (0.0, 0.007)], "leather_dark", 6, c=(cx + bx, 0.469, bz), grad=(0.3, 0.8), cap_bottom=False)
		k.rbox((cx, 0.72, -0.191), (0.86, 0.34, 0.012), 0.006, "walnut_dark", grad=(0.3, 0.95))
	k.rbox((0, 0.7, -0.236), (3.0, 0.5, 0.078), 0.008, "walnut", grad=(0.2, 1.0))
	k.rbox((0, 0.948, -0.225), (3.0, 0.044, 0.1), 0.012, "walnut_dark", 1, True, grad=(0.4, 0.95))
	for sx in (-1, 1):
		k.rbox((sx * 1.47, 0.5, 0.0), (0.06, 0.28, 0.55), 0.014, "walnut", grad=(0.25, 1.0))
		k.tube([(sx * 1.47, 0.655, -0.2), (sx * 1.47, 0.655, 0.25)], 0.028, "walnut_dark", 6, grad=(0.4, 0.95))
		k.rbox((sx * 1.4985, 0.5, 0.0), (0.004, 0.14, 0.3), 0.0, "brass", grad=(0.4, 0.95))
	return p


def queue_rail() -> Piece:
	"""A queue lane's rail, 2.1 m along z: three brass posts on round feet with ball tops, an oxblood velvet
	rope swagged between them on brass snap rings."""
	p = Piece("queue_rail")
	k = p.paint
	for z in (-1.0, 0.0, 1.0):
		k.lathe([(0.15, 0.0), (0.15, 0.012), (0.1, 0.03), (0.034, 0.045), (0.026, 0.08), (0.024, 0.82), (0.036, 0.84), (0.036, 0.87), (0.02, 0.89), (0.034, 0.915),
			(0.042, 0.945), (0.03, 0.975), (0.0, 0.985)], "brass", 10, c=(0, 0, z), grad=(0.25, 1.0))
	for z0 in (-1.0, 0.0):
		k.tube([(0, 0.85, z0 + 0.04), (0, 0.79, z0 + 0.25), (0, 0.76, z0 + 0.5), (0, 0.79, z0 + 0.75), (0, 0.85, z0 + 0.96)], 0.02, "leather", 6, grad=(0.3, 1.0), along=False)
		for z in (z0 + 0.05, z0 + 0.95):
			k.lathe([(0.026, 0.0), (0.03, 0.012), (0.026, 0.024)], "brass", 6, c=(0, 0.855, z), xf=FRONT if z < z0 + 0.5 else BACK, grad=(0.45, 0.95))
	return p


def booth_partition() -> Piece:
	"""A viewing booth's partition: 2.1 m along z, 2.3 m tall, 5 cm of walnut with raised dark panels on both
	faces under a brass strip, and at its front end (-z) a post with a brass collar up to 2.05 m, where the
	booths' header sits on it (the panel stops behind the header)."""
	p = Piece("booth_partition")
	k = p.paint
	k.rbox((0, 1.15, 0.06), (0.05, 2.3, 1.98), 0.004, "walnut", grad=(0.12, 1.0))
	for sx in (-1, 1):
		x = sx * 0.025
		for cz in (-0.45, 0.55):
			for cy, h in ((0.52, 0.72), (1.52, 1.08)):
				k.rbox((x + sx * 0.005, cy, cz), (0.012, h, 0.82), 0.005, "walnut_dark", grad=(0.25, 0.95))
		k.rbox((x + sx * 0.003, 2.2, 0.06), (0.008, 0.03, 1.94), 0.0, "brass", grad=(0.4, 0.95))
		k.rbox((x + sx * 0.004, 0.07, 0.06), (0.01, 0.14, 1.96), 0.0, "walnut_dark", grad=(0.2, 0.8))
	k.rbox((0, 1.025, -0.975), (0.086, 2.05, 0.17), 0.01, "walnut_dark", grad=(0.12, 1.0))
	k.rbox((0, 2.02, -0.975), (0.09, 0.03, 0.172), 0.008, "brass", grad=(0.4, 0.95))
	return p


def booth_header() -> Piece:
	"""The booths' header: a 7.09 m walnut beam across their fronts, 0.25 m deep: a dark cornice, a brass
	fillet along its foot, and a brass rosette over each partition, both faces."""
	p = Piece("booth_header")
	k = p.paint
	k.rbox((0, 0.125, 0.0), (7.09, 0.21, 0.08), 0.004, "walnut", grad=(0.2, 1.0))
	k.rbox((0, 0.233, 0.0), (7.09, 0.034, 0.108), 0.006, "walnut_dark", grad=(0.4, 0.95))
	k.rbox((0, 0.014, 0.0), (7.09, 0.028, 0.1), 0.004, "brass", grad=(0.4, 0.95))
	for cx in (-2.36, 0.0, 2.33):
		for s in (-1, 1):
			k.rbox((cx, 0.125, s * 0.041), (1.5, 0.12, 0.008), 0.004, "walnut_dark", grad=(0.3, 0.95))
	for cx in (-3.5, -1.175, 1.175, 3.5):
		for s, face in FACES:
			k.lathe([(0.045, 0.0), (0.045, 0.006), (0.028, 0.012), (0.022, 0.006)], "brass", 8, c=(max(-3.48, min(3.48, cx)), 0.125, s * 0.04), xf=face,
				grad=(0.4, 0.95), cap_bottom=False, cap_top=False)
			dome(k, (max(-3.48, min(3.48, cx)), 0.125, s * 0.04), 0.02, "brass", 6, grad=(0.5, 1.0), face=face)
	return p


def booth_curtain() -> Piece:
	"""A booth's curtain drawn to one side: 0.7 m of plum velvet in eight pleats, 1.95 m from its foot (the
	origin) to the rod, gathered by a brass tie-back at hand height; brass rings along its head."""
	p = Piece("booth_curtain")
	k = p.paint
	n = 8
	for i in range(n):
		x = -0.31 + 0.62 * i / (n - 1)
		pinch = x * 0.55 - 0.04
		z = 0.008 * (1 if i % 2 else -1)
		k.tube([(x, 1.93, z), (x, 1.35, z), (pinch, 1.0, z * 0.5), (x * 0.9 - 0.02, 0.5, z), (x * 0.96, 0.006, z)], [0.044, 0.046, 0.03, 0.046, 0.046], "velvet_plum", 5,
			grad=(0.12, 1.0), caps=True)
		k.lathe([(0.012, 0.0), (0.018, 0.008), (0.012, 0.016)], "brass", 5, c=(x, 1.932, 0.0), grad=(0.45, 0.95))
	k.rbox((-0.04, 1.0, 0.0), (0.4, 0.045, 0.066), 0.012, "brass", 1, True, grad=(0.35, 0.95))
	k.lathe([(0.0, 0.0), (0.02, 0.02), (0.014, 0.07), (0.0, 0.1)], "brass", 6, c=(0.12, 0.89, 0.025), grad=(0.35, 0.95))
	return p


def booth_table() -> Piece:
	"""A viewing booth's writing table, its back to the wall at +z: turned walnut legs, an apron with a
	drawer, a top with a jade leather inset, and a brass banker's lamp with a green glass shade (lit) at its
	right-hand end."""
	p = Piece("booth_table")
	k = p.paint
	for sx in (-1, 1):
		for sz in (-1, 1):
			k.lathe([(0.02, 0.0), (0.028, 0.03), (0.02, 0.08), (0.03, 0.5), (0.034, 0.56), (0.034, 0.68)], "walnut_dark", 6, c=(sx * 0.5, 0.0, sz * 0.225), grad=(0.1, 0.9))
	k.rbox((0, 0.63, 0.0), (1.04, 0.12, 0.49), 0.006, "walnut", grad=(0.2, 0.95))
	k.rbox((0, 0.63, -0.247), (0.5, 0.085, 0.01), 0.004, "walnut_dark", grad=(0.3, 0.95))
	dome(k, (0, 0.63, -0.252), 0.016, "brass", 6, grad=(0.5, 1.0), face=BACK)
	k.rbox((0, 0.72, 0.0), (1.1, 0.045, 0.55), 0.012, "walnut", grad=(0.5, 1.0))
	k.rbox((-0.08, 0.744, -0.02), (0.74, 0.006, 0.4), 0.0, "velvet_jade", grad=(0.6, 0.95))
	# the lamp
	lx, lz = 0.38, 0.075
	k.lathe([(0.075, 0.0), (0.075, 0.012), (0.03, 0.028), (0.012, 0.04), (0.012, 0.2)], "brass", 8, c=(lx, 0.7425, lz), scale=(1.0, 0.7), grad=(0.3, 1.0))
	k.tube([(lx, 0.94, lz), (lx, 0.97, lz - 0.03)], 0.01, "brass", 5, grad=(0.4, 0.95))
	k.lathe([(0.04, 0.0), (0.05, 0.03), (0.038, 0.062), (0.0, 0.066)], "ceramic_jade", 8, c=(lx, 0.965, lz - 0.02), scale=(2.0, 1.0), grad=(0.35, 1.0), cap_bottom=False)
	p.lamp.rbox((lx, 0.966, lz - 0.02), (0.17, 0.006, 0.07), 0.0, "amber", grad=(0.7, 0.95))
	return p


def booth_chair() -> Piece:
	"""An upright chair at the booth's table, its back at -z: walnut legs and rails, an oxblood leather seat
	and back pad, brass nails."""
	p = Piece("booth_chair")
	k = p.paint
	for sx in (-1, 1):
		k.tube([(sx * 0.19, 0.0, 0.19), (sx * 0.195, 0.42, 0.195)], 0.02, "walnut_dark", 5, grad=(0.1, 0.9))
		k.tube([(sx * 0.19, 0.0, -0.2), (sx * 0.195, 0.44, -0.2), (sx * 0.195, 1.0, -0.215)], 0.021, "walnut_dark", 5, grad=(0.1, 1.0))
	k.rbox((0, 0.41, 0.0), (0.43, 0.06, 0.43), 0.008, "walnut", grad=(0.3, 0.95))
	k.rbox((0, 0.455, 0.01), (0.4, 0.05, 0.39), 0.02, "leather", 2, True, grad=(0.3, 1.0))
	k.rbox((0, 0.78, -0.208), (0.36, 0.36, 0.03), 0.008, "walnut", grad=(0.2, 0.95))
	k.rbox((0, 0.78, -0.19), (0.3, 0.3, 0.024), 0.012, "leather", 1, True, grad=(0.3, 1.0))
	k.rbox((0, 1.0, -0.213), (0.44, 0.05, 0.04), 0.012, "walnut_dark", 1, True, grad=(0.4, 0.95))
	for sx in (-1, 1):
		for sy in (-1, 1):
			dome(k, (sx * 0.13, 0.78 + sy * 0.13, -0.178), 0.008, "brass", 4, grad=(0.5, 1.0), face=FRONT)
	k.rbox((0, 0.2, 0.0), (0.36, 0.024, 0.024), 0.0, "walnut_dark", grad=(0.3, 0.8))
	return p


def box_tray() -> Piece:
	"""A safe-deposit box out on a booth's table: a steel tin 0.32 x 0.12 x 0.46 with its hinged lid propped
	half open, a brass handle on its end and a number plate."""
	p = Piece("box_tray")
	k = p.paint
	k.rbox((0, 0.06, 0), (0.32, 0.12, 0.46), 0.006, "steel", grad=(0.15, 0.95))
	k.rbox((0, 0.119, 0), (0.28, 0.004, 0.42), 0.0, "rubber", grad=(0.4, 0.8))
	k.rbox((0, 0.155, 0.115), (0.32, 0.008, 0.25), 0.0, "steel", xf=rot("x", -22), grad=(0.4, 1.0))
	k.rbox((0, 0.121, -0.115), (0.32, 0.006, 0.23), 0.0, "steel", grad=(0.5, 1.0))
	k.tube([(-0.05, 0.06, -0.232), (-0.05, 0.06, -0.238), (0.05, 0.06, -0.238), (0.05, 0.06, -0.232)], 0.006, "brass", 4, grad=(0.45, 0.95))
	k.rbox((0, 0.095, -0.2315), (0.08, 0.025, 0.003), 0.0, "brass", grad=(0.45, 0.95))
	k.rbox((0.03, 0.125, -0.02), (0.14, 0.004, 0.2), 0.0, "enamel_cream", xf=rot("y", 12), grad=(0.6, 0.95))
	return p


def day_grille() -> Piece:
	"""Half of the strongroom's folding gate, folded back in its doorway's reveal: a stack of six dark green
	flats 2.2 m tall, zigzagged 0.3 m along z, their scissor links, a top track and a floor guide, and a
	brass lock plate and pull on the leading flat (+z... the opening's side is whichever HSDepositArt turns it to)."""
	p = Piece("day_grille")
	k = p.paint
	k.rbox((0, 2.27, 0), (0.16, 0.05, 0.3), 0.006, "iron_green", grad=(0.3, 0.9))
	k.rbox((0, 0.02, 0), (0.12, 0.04, 0.3), 0.004, "steel", grad=(0.3, 0.9))
	for j in range(6):
		x = 0.055 if j % 2 == 0 else -0.055
		z = -0.125 + j * 0.05
		k.rbox((x, 1.145, z), (0.03, 2.21, 0.022), 0.004, "iron_green", grad=(0.1, 1.0))
		k.lathe([(0.012, 0.0), (0.022, 0.03), (0.0, 0.09)], "brass", 4, c=(x, 2.16, z), grad=(0.4, 1.0), cap_bottom=False)
		if j < 5:
			for y in (0.45, 1.15, 1.85):
				k.rbox((0.0, y, z + 0.025), (0.118, 0.022, 0.008), 0.0, "iron_green", xf=rot("y", 24 * (1 if j % 2 else -1)), grad=(0.3, 0.9))
				dome(k, (0.0, y, z + 0.03), 0.01, "brass", 4, grad=(0.5, 1.0), face=FRONT)
	k.rbox((0.055, 1.1, 0.128), (0.06, 0.26, 0.02), 0.004, "brass", grad=(0.35, 0.95))
	k.tube([(0.07, 1.02, 0.138), (0.07, 1.02, 0.148), (0.07, 1.18, 0.148), (0.07, 1.18, 0.138)], 0.008, "brass", 5, grad=(0.45, 0.95))
	return p


def guard_lectern() -> Piece:
	"""The strongroom guard's lectern, its reading side to +z: a walnut pedestal on a dark foot, a sloped
	top with a lip, the sign-in book open on it with a pen on a brass chain, and a brass bell."""
	p = Piece("guard_lectern")
	k = p.paint
	k.rbox((0, 0.03, 0.0), (0.46, 0.06, 0.36), 0.008, "walnut_dark", grad=(0.2, 0.8))
	k.rbox((0, 0.5, -0.01), (0.34, 0.9, 0.26), 0.012, "walnut", grad=(0.1, 1.0))
	for s in (-1, 1):
		k.rbox((0, 0.52, -0.01 + s * 0.131), (0.24, 0.7, 0.01), 0.005, "walnut_dark", grad=(0.25, 0.95))
	k.rbox((0, 0.965, -0.01), (0.4, 0.05, 0.32), 0.01, "walnut_dark", grad=(0.35, 0.95))
	slope = rot("x", 16)
	k.rbox((0, 1.06, 0.0), (0.5, 0.03, 0.4), 0.008, "walnut", xf=slope, grad=(0.45, 1.0))
	k.rbox((0, 1.02, 0.2), (0.5, 0.045, 0.02), 0.006, "walnut_dark", grad=(0.4, 0.95))
	for sx in (-1, 1):
		k.rbox((sx * 0.105, 1.085, 0.01), (0.2, 0.014, 0.28), 0.004, "leather_dark", xf=slope, grad=(0.3, 0.9))
		k.rbox((sx * 0.102, 1.094, 0.01), (0.19, 0.008, 0.265), 0.0, "enamel_cream", xf=slope, grad=(0.6, 0.98))
		for i in range(5):
			dz = -0.09 + i * 0.045
			k.rbox((sx * 0.102, 1.0995 - dz * math.tan(math.radians(16)), 0.01 + dz), (0.14 if (i + sx) % 3 else 0.1, 0.001, 0.008), 0.0, "rubber", xf=slope, grad=(0.5, 0.85))
	k.lathe([(0.034, 0.0), (0.036, 0.01), (0.026, 0.03), (0.008, 0.04), (0.01, 0.052), (0.0, 0.056)], "brass", 8, c=(0.19, 1.118, -0.15), grad=(0.35, 1.0))
	k.tube([(-0.2, 1.085, 0.12), (-0.23, 1.0, 0.16), (-0.2, 0.96, 0.12)], 0.004, "brass", 4, grad=(0.4, 0.9), caps=False)
	return p


BOX_ROWS = (0.4, 0.4, 0.28, 0.28, 0.28, 0.28)
LOW_ROWS = (0.4, 0.4, 0.26, 0.22)


def _box_bank(k, h: float, cornice: bool, rows: tuple) -> None:
	"""A metre of safe-deposit boxes, its doors to +z, 0.45 m deep: a dark plinth, a steel carcass and rows
	of brass doors a centimetre proud (HSDepositHall's rows: two big, then smaller), a steel escutcheon and
	keyhole on each, a raised panel and a cream number plate on the big ones."""
	k.rbox((0, 0.05, -0.012), (1.0, 0.1, 0.42), 0.0, "iron_green", grad=(0.15, 0.7))
	top = h - (0.08 if cornice else 0.0)
	k.rbox((0, (0.1 + top) / 2.0, -0.006), (1.0, top - 0.1, 0.438), 0.0, "steel", grad=(0.1, 0.9))
	if cornice:
		k.rbox((0, h - 0.04, 0.0), (1.0, 0.08, 0.45), 0.012, "iron_green", grad=(0.3, 0.95))
		k.rbox((0, h - 0.07, 0.229), (1.0, 0.016, 0.012), 0.0, "brass", grad=(0.45, 0.95))
	y = 0.1
	cw = 1.0 / 3.0
	for rh in rows:
		for i in range(3):
			x = -0.5 + cw * (i + 0.5)
			cy = y + rh / 2.0
			k.rbox((x, cy, 0.219), (cw - 0.03, rh - 0.03, 0.012), 0.0, "brass", grad=(0.3, 0.95))
			big = rh >= 0.39
			if big:
				k.rbox((x, cy, 0.2265), (cw - 0.1, rh - 0.1, 0.003), 0.0, "brass", grad=(0.5, 1.0))
				k.rbox((x, cy + rh * 0.27, 0.229), (0.09, 0.034, 0.003), 0.0, "enamel_cream", grad=(0.6, 0.95))
			kx = x + (0.06 if big else 0.08)
			k.lathe([(0.018, 0.0), (0.014, 0.006), (0.0, 0.007)], "steel", 6, c=(kx, cy - (rh * 0.08 if big else 0.0), 0.225 + (0.003 if big else 0.0)), xf=FRONT,
				grad=(0.4, 0.95), cap_bottom=False)
			k.rbox((kx, cy - (rh * 0.08 if big else 0.0), 0.232 + (0.003 if big else 0.0)), (0.005, 0.018, 0.002), 0.0, "rubber", grad=(0.5, 0.8))
		y += rh


def box_bank() -> Piece:
	"""A metre of the strongroom's wall of boxes, 2.1 m tall under a dark green cornice with a brass bead."""
	p = Piece("box_bank")
	_box_bank(p.paint, 2.1, True, BOX_ROWS)
	return p


def box_bank_low() -> Piece:
	"""A metre of the strongroom's island: three rows of boxes, 1.4 m, under the island's walnut top."""
	p = Piece("box_bank_low")
	_box_bank(p.paint, 1.4, False, LOW_ROWS)
	return p


BUILDERS = {"hall_column": hall_column, "stair_base_side": stair_base_side, "stair_base_back": stair_base_back, "stair_base_top": stair_base_top,
	"mezz_fascia": mezz_fascia, "mezz_fascia_wall": mezz_fascia_wall, "mezz_fascia_corner": mezz_fascia_corner,
	"door_transom": door_transom, "door_transom_steel": door_transom_steel, "blind_window": blind_window, "cam_mount": cam_mount, "cam_head": cam_head,
	"vault_soffit": vault_soffit, "vault_soffit_spalled": vault_soffit_spalled, "vault_soffit_plate": vault_soffit_plate, "vault_girder": vault_girder, "vault_corbel": vault_corbel, "breach_shaft": breach_shaft, "breach_rim_top": breach_rim_top,
	"hoist_panel": hoist_panel, "hoist_post": hoist_post, "crate_step": crate_step,
	"dep_pillar": dep_pillar, "wall_bench": wall_bench, "queue_rail": queue_rail, "booth_partition": booth_partition, "booth_header": booth_header,
	"booth_curtain": booth_curtain, "booth_table": booth_table, "booth_chair": booth_chair, "box_tray": box_tray, "day_grille": day_grille,
	"guard_lectern": guard_lectern, "box_bank": box_bank, "box_bank_low": box_bank_low}

build("hs-props-6", "hs_public_props_6", ORDER, BOXES, BUILDERS, VARIANTS, HUNG)
