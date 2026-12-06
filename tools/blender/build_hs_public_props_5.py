"""High Street's scripted props that were still flat grey boxes, at the art bar: #749
staff door, #750 side door, #773 key hook, #721 the combination's digit spots, #746
the cash office's safe book, #720 security console, #767 time-lock gate, #768 day
gate and lobby door, #769 bullion cage (its gate and its bars), #771 safe-deposit
box, #748 plant room breaker, #725 fire alarm call point. Built in Blender, headless:

	blender -b --python tools/blender/build_hs_public_props_5.py [-- --preview=PREFIX]

The fifth props file (hs_props_parts.py has the rules and the build). Each kind is
drawn over a scripted obstacle's box (HSArtProps.dress): its origin is the middle of
the box's bottom, its front +z, and it stays inside the box (the collider, never
touched) but for a handle or a flange a few centimetres proud (the breaker and the
call point are drawn by their own scripts from the floor point). A door or a gate is
built along x, the same on both faces, so no doorway needs to know which way it looks.

Writes:
  assets/models/high_street/hs_public_props_5.glb
  art/high_street/hs_public_props_5.blend
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hs_props_kit import rot  # noqa: E402
from hs_props_parts import Piece, build, disc, dome, flat_sheet  # noqa: E402

# kind -> the box it stays in, game space (x0, y0, z0, x1, y1, z1).
BOXES = {
	"staff_door": (-1.00, 0.0, -0.11, 1.00, 2.40, 0.11),
	"side_door": (-1.00, 0.0, -0.14, 1.00, 2.40, 0.14),
	"key_hook": (-0.15, 0.0, -0.15, 0.15, 0.30, 0.15),
	"digit_spot": (-0.60, 0.0, -0.30, 0.60, 1.00, 0.30),
	"safe_book": (-0.40, 0.0, -0.25, 0.40, 1.00, 0.28),
	"security_console": (-0.80, 0.0, -0.35, 0.80, 1.20, 0.35),
	"timelock_gate": (-1.00, 0.0, -0.11, 1.00, 2.40, 0.11),
	"day_gate": (-1.31, 0.0, -0.08, 1.31, 2.40, 0.08),
	"lobby_door": (-1.00, 0.0, -0.08, 1.00, 2.40, 0.08),
	"bullion_cage": (-0.90, 0.0, -0.085, 0.90, 2.40, 0.085),
	"cage_bars": (-0.50, 0.0, -0.05, 0.50, 2.40, 0.05),
	"deposit_box": (-0.25, -0.03, -0.125, 0.25, 0.47, 0.145),
	"breaker": (-0.45, 0.0, -0.14, 0.45, 1.80, 0.35),
	"fire_alarm": (-0.15, 1.24, -0.05, 0.15, 1.61, 0.09),
}
ORDER = ["staff_door", "side_door", "key_hook", "digit_spot", "safe_book", "security_console", "timelock_gate", "day_gate", "lobby_door",
	"bullion_cage", "cage_bars", "deposit_box", "breaker", "fire_alarm"]
FRONT = rot("x", 90)
BACK = rot("x", -90)
DOWN = rot("x", 180)
FACES = ((1, FRONT), (-1, BACK))


def bars(k, x0: float, x1: float, n: int, y0: float, y1: float, r: float, sw: str, z: float = 0.0, sides: int = 4, grad=(0.25, 0.95)) -> None:
	"""n upright bars evenly between x0 and x1."""
	for i in range(n):
		x = x0 + (x1 - x0) * i / max(n - 1, 1)
		k.tube([(x, y0, z), (x, y1, z)], r, sw, sides, grad=grad, caps=False)


# --- The doors ------------------------------------------------------------------------------------------

def _staff_leaf(p: Piece, x0: float, x1: float, meet: int, reader: bool) -> None:
	"""One leaf of the staff door between x0 and x1; `meet` is the side (+1 / -1) its handle is on."""
	k = p.paint
	cx = (x0 + x1) / 2.0
	w = x1 - x0
	hx = cx + meet * (w / 2.0 - 0.14)
	k.rbox((cx, 1.2, 0.0), (w, 2.4, 0.07), 0.006, "ceramic_jade", grad=(0.1, 1.0))
	for s, face in FACES:
		z = s * 0.035
		for cy, h in ((0.57, 0.62), (2.02, 0.44)):
			k.rbox((cx, cy, z + s * 0.006), (w - 0.3, h, 0.012), 0.004, "iron_green", grad=(0.25, 0.95))
			k.rbox((cx, cy, z + s * 0.012), (w - 0.42, h - 0.12, 0.012), 0.005, "ceramic_jade", grad=(0.3, 1.0))
		k.rbox((cx, 0.13, z + s * 0.004), (w - 0.08, 0.22, 0.008), 0.003, "brass", grad=(0.35, 0.95))
		k.lathe([(0.23, 0.0), (0.23, 0.014), (0.185, 0.022), (0.175, 0.008)], "brass", 12, c=(cx, 1.42, z), xf=face, grad=(0.4, 0.95), cap_bottom=False, cap_top=False)
		disc(k, (cx, 1.42, z + s * 0.002), 0.18, 0.004, "glass_pale", 12, grad=(0.3, 0.95), face=face)
		k.rbox((cx, 1.42, z + s * 0.008), (0.36, 0.012, 0.004), 0.0, "brass", grad=(0.5, 0.9))
		k.rbox((cx, 1.42, z + s * 0.008), (0.012, 0.36, 0.004), 0.0, "brass", grad=(0.5, 0.9))
		k.rbox((hx, 1.08, z + s * 0.005), (0.12, 0.36, 0.008), 0.003, "brass", grad=(0.4, 0.95))
		k.tube([(hx, 0.96, z + s * 0.01), (hx, 0.96, z + s * 0.06), (hx, 1.2, z + s * 0.06), (hx, 1.2, z + s * 0.01)], 0.014, "brass", 5, grad=(0.45, 0.95))
		if reader:
			k.rbox((hx, 1.42, z + s * 0.022), (0.11, 0.16, 0.04), 0.008, "rubber", grad=(0.3, 0.95))
			k.rbox((hx, 1.4, z + s * 0.044), (0.07, 0.07, 0.004), 0.0, "steel", grad=(0.5, 0.95))
			p.lamp.rbox((hx, 1.47, z + s * 0.044), (0.05, 0.016, 0.004), 0.0, "amber", grad=(0.7, 0.95))
	hinge = cx - meet * (w / 2.0 - 0.018)
	for y in (0.35, 2.05):
		k.tube([(hinge, y - 0.06, 0.0), (hinge, y + 0.06, 0.0)], 0.018, "brass", 5, grad=(0.4, 0.95))


def staff_door() -> Piece:
	"""The staff door: a pair of jade panelled leaves, each with a round brass-rimmed window, a brass kick
	plate and a pull, and the badge reader on the right-hand leaf, the same on both faces."""
	p = Piece("staff_door")
	_staff_leaf(p, -1.0, -0.004, 1, False)
	_staff_leaf(p, 0.004, 1.0, -1, True)
	return p


def _side_leaf(k, x0: float, x1: float, meet: int, lock: bool) -> None:
	"""One riveted steel leaf of the side door between x0 and x1."""
	cx = (x0 + x1) / 2.0
	w = x1 - x0
	k.rbox((cx, 1.2, 0.0), (w, 2.4, 0.07), 0.004, "iron_green", grad=(0.1, 1.0))
	for s, face in FACES:
		z = s * 0.035
		for y in (0.42, 1.3, 2.3):
			k.rbox((cx, y, z + s * 0.008), (w, 0.07, 0.012), 0.0, "steel", grad=(0.3, 0.9))
			for i in range(3):
				dome(k, (cx - w * 0.36 + i * w * 0.36, y, z + s * 0.014), 0.016, "steel", 4, grad=(0.6, 0.95), face=face)
		k.rbox((cx, 0.18, z + s * 0.006), (w - 0.08, 0.3, 0.008), 0.0, "steel", grad=(0.25, 0.9))
		k.rbox((cx, 1.82, z + s * 0.008), (0.3, 0.56, 0.014), 0.004, "steel", grad=(0.3, 0.95))
		k.rbox((cx, 1.82, z + s * 0.014), (0.22, 0.48, 0.006), 0.0, "glass_pale", grad=(0.3, 0.9))
		for i in range(3):
			k.rbox((cx - 0.055 + i * 0.055, 1.82, z + s * 0.018), (0.005, 0.48, 0.003), 0.0, "rubber", grad=(0.5, 0.9))
		for i in range(5):
			k.rbox((cx, 1.63 + i * 0.095, z + s * 0.018), (0.22, 0.005, 0.003), 0.0, "rubber", grad=(0.5, 0.9))
		for sx in (-1, 1):
			k.rbox((cx + sx * (w / 2.0 - 0.12), 1.02, z + s * 0.035), (0.07, 0.12, 0.07), 0.01, "steel", grad=(0.3, 0.95))
		k.tube([(cx - w / 2.0 + 0.12, 1.02, z + s * 0.075), (cx + w / 2.0 - 0.12, 1.02, z + s * 0.075)], 0.026, "enamel_coral", 6, grad=(0.3, 1.0))
		if lock:
			lx = cx + meet * (w / 2.0 - 0.12)
			k.rbox((lx, 1.22, z + s * 0.01), (0.1, 0.16, 0.016), 0.004, "brass", grad=(0.4, 0.95))
			disc(k, (lx, 1.24, z + s * 0.018), 0.024, 0.012, "brass", 8, grad=(0.5, 0.95), face=face)
			k.rbox((lx, 1.24, z + s * 0.031), (0.006, 0.022, 0.002), 0.0, "rubber", grad=(0.5, 0.8))
	hinge = cx - meet * (w / 2.0 - 0.015)
	for y in (0.3, 2.1):
		k.rbox((hinge, y, 0.0), (0.03, 0.2, 0.1), 0.0, "steel", grad=(0.3, 0.95))


def side_door() -> Piece:
	"""The side doors to the lane: a pair of riveted steel leaves in the bank's dark green, each with a
	wired slot window, a coral push bar and a kick plate, and a brass lock (the one the lockpicks work)
	where they meet; both faces."""
	p = Piece("side_door")
	_side_leaf(p.paint, -1.0, -0.004, 1, False)
	_side_leaf(p.paint, 0.004, 1.0, -1, True)
	return p


def _grille_leaf(k, x0: float, x1: float, lock_at: float = None) -> None:
	"""One leaf of a bank grille between x0 and x1: a dark green frame, twisted-look brass-collared bars, a
	scrolled mid band of rosettes and spear finials under the top rail."""
	w = x1 - x0
	cx = (x0 + x1) / 2.0
	for x in (x0 + 0.03, x1 - 0.03):
		k.rbox((x, 1.2, 0.0), (0.06, 2.4, 0.07), 0.008, "iron_green", grad=(0.1, 1.0))
	for y, h in ((0.05, 0.1), (1.08, 0.07), (1.3, 0.07), (2.2, 0.07), (2.36, 0.08)):
		k.rbox((cx, y, 0.0), (w - 0.1, h, 0.06), 0.0, "iron_green", grad=(0.3, 1.0))
	n = max(int(round((w - 0.12) / 0.16)), 2)
	for i in range(n):
		x = x0 + 0.06 + (w - 0.12) * (i + 0.5) / n
		k.tube([(x, 0.1, 0.0), (x, 1.05, 0.0)], 0.013, "iron_green", 4, grad=(0.2, 0.9), caps=False)
		k.tube([(x, 1.33, 0.0), (x, 2.17, 0.0)], 0.013, "iron_green", 4, grad=(0.2, 0.9), caps=False)
		k.lathe([(0.022, 0.0), (0.028, 0.014), (0.022, 0.028)], "brass", 4, c=(x, 0.56 if i % 2 else 1.74, 0.0), grad=(0.45, 0.95))
		k.lathe([(0.012, 0.0), (0.024, 0.03), (0.0, 0.1)], "brass", 4, c=(x, 2.235, 0.0), grad=(0.4, 1.0), cap_bottom=False)
	m = max(int(round((w - 0.12) / 0.42)), 1)
	for i in range(m):
		x = x0 + 0.06 + (w - 0.12) * (i + 0.5) / m
		for s, face in FACES:
			k.lathe([(0.075, 0.0), (0.075, 0.006), (0.05, 0.012), (0.045, 0.006)], "brass", 8, c=(x, 1.19, s * 0.03), xf=face, grad=(0.4, 0.95), cap_bottom=False,
				cap_top=False)
			dome(k, (x, 1.19, s * 0.03), 0.03, "brass", 6, grad=(0.5, 1.0), face=face)
	if lock_at is not None:
		k.rbox((lock_at, 1.19, 0.0), (0.16, 0.3, 0.11), 0.012, "iron_green", grad=(0.2, 1.0))
		for s, face in FACES:
			k.rbox((lock_at, 1.19, s * 0.057), (0.11, 0.24, 0.006), 0.003, "brass", grad=(0.4, 0.95))
			disc(k, (lock_at, 1.24, s * 0.06), 0.022, 0.01, "steel", 8, grad=(0.5, 0.95), face=face)
			k.rbox((lock_at, 1.235, s * 0.071), (0.005, 0.02, 0.002), 0.0, "rubber", grad=(0.5, 0.8))
			k.tube([(lock_at, 1.14, s * 0.06), (lock_at, 1.14, s * 0.068), (lock_at - 0.07, 1.14, s * 0.068)], 0.011, "brass", 5, grad=(0.45, 0.95))


def day_gate() -> Piece:
	"""The day gate across the checkpoint's flight: two leaves of dark green grille with brass collars,
	rosettes and spear finials, meeting on a brass-plated lock (the day-gate key's)."""
	p = Piece("day_gate")
	_grille_leaf(p.paint, -1.31, -0.01, None)
	_grille_leaf(p.paint, 0.01, 1.31, 0.1)
	return p


def lobby_door() -> Piece:
	"""The vault lobby's doors: the day gate's grille as a narrower pair, the lock where they meet."""
	p = Piece("lobby_door")
	_grille_leaf(p.paint, -1.0, -0.01, None)
	_grille_leaf(p.paint, 0.01, 1.0, 0.1)
	return p


def timelock_gate() -> Piece:
	"""The time-lock gate: a wall of round steel bars in a heavy steel frame, three cross flats, and in the
	middle the time lock itself: a brass case with a cream clock face, its hands and three winding arbors."""
	p = Piece("timelock_gate")
	k = p.paint
	for x in (-0.96, 0.96):
		k.rbox((x, 1.2, 0.0), (0.08, 2.4, 0.12), 0.0, "steel", grad=(0.1, 1.0))
	for y, h in ((0.05, 0.1), (2.35, 0.1)):
		k.rbox((0.0, y, 0.0), (1.84, h, 0.12), 0.0, "steel", grad=(0.3, 1.0))
	bars(k, -0.84, 0.84, 13, 0.1, 2.3, 0.022, "steel", 0.0, 5, (0.15, 1.0))
	for y in (0.55, 1.25, 1.95):
		for s in (-1, 1):
			k.rbox((0.0, y, s * 0.028), (1.84, 0.07, 0.012), 0.0, "steel", grad=(0.35, 0.9))
			for i in range(6):
				dome(k, (-0.77 + i * 0.308, y, s * 0.034), 0.014, "steel", 4, grad=(0.6, 1.0), face=FRONT if s > 0 else BACK)
	k.rbox((0.0, 1.25, 0.0), (0.46, 0.5, 0.17), 0.016, "brass", grad=(0.25, 1.0))
	for s, face in FACES:
		z = s * 0.085
		k.lathe([(0.17, 0.0), (0.17, 0.012), (0.145, 0.018), (0.14, 0.006)], "brass", 12, c=(0.0, 1.31, z), xf=face, grad=(0.4, 0.95), cap_bottom=False, cap_top=False)
		disc(k, (0.0, 1.31, z), 0.142, 0.005, "enamel_cream", 12, grad=(0.7, 0.98), face=face)
		for i in range(12):
			a = math.radians(i * 30)
			k.rbox((0.12 * math.sin(a), 1.31 + 0.12 * math.cos(a), z + s * 0.006), (0.008, 0.024 if i % 3 == 0 else 0.012, 0.002), 0.0, "rubber", xf=rot("z", -i * 30 * s),
				grad=(0.5, 0.8))
		k.rbox((0.0, 1.345, z + s * 0.008), (0.011, 0.08, 0.002), 0.0, "rubber", grad=(0.5, 0.8))
		k.rbox((0.045 * s, 1.326, z + s * 0.009), (0.1, 0.008, 0.002), 0.0, "enamel_coral", xf=rot("z", 18), grad=(0.6, 0.95))
		dome(k, (0.0, 1.31, z + s * 0.008), 0.012, "brass", 6, grad=(0.5, 1.0), face=face)
		for i in range(3):
			disc(k, (-0.12 + i * 0.12, 1.08, z), 0.026, 0.014, "steel", 8, grad=(0.5, 0.95), face=face)
			k.rbox((-0.12 + i * 0.12, 1.08, z + s * 0.016), (0.012, 0.012, 0.008), 0.0, "rubber", grad=(0.5, 0.8))
		for sx in (-1, 1):
			for sy in (-1, 1):
				dome(k, (sx * 0.2, 1.25 + sy * 0.22, z), 0.012, "steel", 5, grad=(0.6, 1.0), face=face)
	return p


def _cage_panel(k, x0: float, x1: float, n: int) -> None:
	"""Square steel bars between two flats and a mid flat: the bullion cage's side."""
	cx = (x0 + x1) / 2.0
	w = x1 - x0
	for y, h in ((0.04, 0.08), (2.36, 0.08)):
		k.rbox((cx, y, 0.0), (w, h, 0.07), 0.004, "steel", grad=(0.3, 1.0))
	for i in range(n):
		x = x0 + w * (i + 0.5) / n
		k.rbox((x, 1.2, 0.0), (0.03, 2.24, 0.03), 0.0, "steel", xf=rot("y", 45), grad=(0.12, 1.0))
	for y in (0.8, 1.6):
		for s in (-1, 1):
			k.rbox((cx, y, s * 0.026), (w, 0.06, 0.01), 0.0, "steel", grad=(0.35, 0.9))


def cage_bars() -> Piece:
	"""A metre of the bullion cage's side: square steel bars set on the diagonal between flats."""
	p = Piece("cage_bars")
	_cage_panel(p.paint, -0.5, 0.5, 8)
	return p


def bullion_cage() -> Piece:
	"""The bullion cage's gate: the cage's bars in a heavier frame on three hinges, a coral hazard band at
	hand height and a brass padlock on a hasp (the cage key's, or the bolt cutters')."""
	p = Piece("bullion_cage")
	k = p.paint
	_cage_panel(k, -0.82, 0.82, 12)
	for x in (-0.86, 0.86):
		k.rbox((x, 1.2, 0.0), (0.08, 2.4, 0.09), 0.008, "steel", grad=(0.1, 1.0))
	for y in (0.35, 1.2, 2.05):
		k.tube([(-0.876, y - 0.07, 0.0), (-0.876, y + 0.07, 0.0)], 0.022, "steel", 6, grad=(0.4, 0.95))
	for s, face in FACES:
		k.rbox((0.0, 1.2, s * 0.034), (1.64, 0.12, 0.008), 0.0, "enamel_coral", grad=(0.35, 0.95))
		for i in range(6):
			k.rbox((-0.69 + i * 0.276, 1.2, s * 0.039), (0.05, 0.12, 0.002), 0.0, "enamel_cream", xf=rot("z", 30 * s), grad=(0.6, 0.95))
		k.rbox((0.7, 1.02, s * 0.04), (0.2, 0.09, 0.012), 0.003, "steel", grad=(0.35, 0.9))
		k.tube([(0.66, 0.99, s * 0.046), (0.66, 0.95, s * 0.058), (0.74, 0.95, s * 0.058), (0.74, 0.99, s * 0.046)], 0.009, "steel", 5, grad=(0.5, 0.95))
		k.rbox((0.7, 0.88, s * 0.058), (0.13, 0.12, 0.04), 0.012, "brass", grad=(0.3, 1.0))
		disc(k, (0.7, 0.87, s * 0.078), 0.016, 0.004, "steel", 6, grad=(0.5, 0.9), face=face)
	return p


# --- The wall and floor pieces ---------------------------------------------------------------------------

def key_hook() -> Piece:
	"""A walnut key board on the wall: a brass rail of four hooks, one key on a coral fob, another on a
	ring, a cream label strip over them."""
	p = Piece("key_hook")
	k = p.paint
	k.rbox((0.0, 0.15, -0.138), (0.3, 0.3, 0.024), 0.008, "walnut", grad=(0.2, 1.0))
	k.rbox((0.0, 0.15, -0.124), (0.25, 0.25, 0.006), 0.003, "walnut_dark", grad=(0.3, 0.95))
	k.rbox((0.0, 0.255, -0.119), (0.2, 0.034, 0.004), 0.0, "enamel_cream", grad=(0.6, 0.95))
	k.rbox((-0.02, 0.255, -0.1165), (0.12, 0.007, 0.001), 0.0, "rubber", grad=(0.5, 0.8))
	k.rbox((0.0, 0.205, -0.117), (0.23, 0.02, 0.008), 0.003, "brass", grad=(0.4, 0.95))
	for i in range(4):
		x = -0.084 + i * 0.056
		k.tube([(x, 0.205, -0.114), (x, 0.2, -0.085), (x, 0.215, -0.075)], 0.005, "brass", 4, grad=(0.45, 0.95))
	# the key on its fob (the one worth taking), and a spare on a ring
	k.tube([(-0.028, 0.2, -0.086), (-0.03, 0.168, -0.09)], 0.004, "steel", 4, grad=(0.5, 0.9), caps=False)
	k.rbox((-0.03, 0.115, -0.094), (0.056, 0.1, 0.012), 0.012, "enamel_coral", grad=(0.3, 1.0))
	disc(k, (-0.03, 0.14, -0.088), 0.012, 0.004, "brass", 6, grad=(0.5, 0.95), face=FRONT)
	disc(k, (0.03, 0.175, -0.1), 0.02, 0.005, "brass", 8, grad=(0.45, 0.95), face=FRONT)
	k.rbox((0.03, 0.118, -0.098), (0.012, 0.085, 0.005), 0.0, "brass", grad=(0.35, 0.95))
	k.rbox((0.042, 0.09, -0.098), (0.018, 0.014, 0.005), 0.0, "brass", grad=(0.4, 0.9))
	k.rbox((0.042, 0.115, -0.098), (0.014, 0.012, 0.005), 0.0, "brass", grad=(0.4, 0.9))
	k.lathe([(0.016, 0.0), (0.02, 0.003), (0.016, 0.006)], "steel", 8, c=(0.084, 0.17, -0.09), xf=FRONT, grad=(0.5, 0.95))
	k.rbox((0.084, 0.115, -0.092), (0.01, 0.08, 0.004), 0.0, "steel", grad=(0.4, 0.95))
	k.rbox((0.094, 0.085, -0.092), (0.016, 0.014, 0.004), 0.0, "steel", grad=(0.4, 0.9))
	return p


def digit_spot() -> Piece:
	"""Where a digit of the combination hides: a walnut writing table with a drawer on each side, and on its
	leather top a card index with one card pulled, a stack of minutes, a guest book and a brass bell."""
	p = Piece("digit_spot")
	k = p.paint
	for sx in (-1, 1):
		for sz in (-1, 1):
			k.lathe([(0.02, 0.0), (0.03, 0.03), (0.022, 0.08), (0.03, 0.5), (0.034, 0.56), (0.034, 0.72)], "walnut_dark", 6, c=(sx * 0.54, 0.0, sz * 0.24), grad=(0.1, 0.9))
	k.rbox((0.0, 0.2, 0.0), (1.06, 0.03, 0.46), 0.006, "walnut_dark", grad=(0.4, 0.95))
	k.rbox((0.0, 0.66, 0.0), (1.12, 0.14, 0.52), 0.008, "walnut", grad=(0.2, 0.95))
	k.rbox((0.0, 0.752, 0.0), (1.2, 0.045, 0.6), 0.012, "walnut", 1, False, grad=(0.5, 1.0))
	k.rbox((0.0, 0.776, 0.0), (0.9, 0.006, 0.42), 0.0, "leather", grad=(0.6, 0.95))
	for s, face in FACES:
		for sx in (-1, 1):
			k.rbox((sx * 0.27, 0.66, s * 0.262), (0.46, 0.1, 0.01), 0.004, "walnut_dark", grad=(0.35, 0.95))
			dome(k, (sx * 0.27, 0.66, s * 0.267), 0.018, "brass", 6, grad=(0.5, 1.0), face=face)
	top = 0.779
	# the card index, a card standing proud
	k.rbox((-0.36, top + 0.06, 0.02), (0.2, 0.12, 0.3), 0.008, "ceramic_jade", grad=(0.25, 1.0))
	k.rbox((-0.36, top + 0.118, 0.02), (0.17, 0.008, 0.27), 0.0, "enamel_cream", grad=(0.6, 0.95))
	for i in range(6):
		k.rbox((-0.36, top + 0.127, -0.09 + i * 0.044), (0.16, 0.014, 0.004), 0.0, ("amber", "enamel_cream", "enamel_coral")[i % 3], grad=(0.6, 0.95))
	k.rbox((-0.345, top + 0.155, 0.02), (0.14, 0.07, 0.004), 0.0, "enamel_cream", xf=rot("x", -8), grad=(0.6, 0.98))
	k.rbox((-0.345, top + 0.168, 0.0235), (0.09, 0.008, 0.001), 0.0, "rubber", xf=rot("x", -8), grad=(0.5, 0.8))
	for s in (-1, 1):
		k.rbox((-0.36, top + 0.06, 0.02 + s * 0.152), (0.07, 0.034, 0.004), 0.0, "brass", grad=(0.45, 0.95))
	# the minutes: a stack of paper under a brass bell; the guest book open beside it
	for i in range(5):
		k.rbox((0.02 + 0.006 * math.sin(i * 2.1), top + 0.006 + i * 0.011, -0.03 + 0.008 * math.cos(i * 1.7)), (0.22, 0.011, 0.3), 0.0,
			"enamel_cream" if i % 2 == 0 else "cloth_cream", xf=rot("y", 4 * math.sin(i * 3.0)), grad=(0.55, 0.95))
	flat_sheet(k, 0.02, top + 0.064, -0.03, 0.2, 0.28, 3, "enamel_cream", 4)
	k.lathe([(0.04, 0.0), (0.042, 0.012), (0.03, 0.036), (0.008, 0.046), (0.01, 0.06), (0.0, 0.064)], "brass", 8, c=(0.02, top + 0.064, 0.06), grad=(0.35, 1.0))
	for sx in (-1, 1):
		k.rbox((0.38 + sx * 0.085, top + 0.012, 0.0), (0.168, 0.022, 0.26), 0.004, "leather_dark", xf=rot("z", sx * 4), grad=(0.3, 0.9))
		k.rbox((0.38 + sx * 0.085, top + 0.024, 0.0), (0.155, 0.006, 0.245), 0.0, "enamel_cream", xf=rot("z", sx * 4), grad=(0.65, 0.98))
		for i in range(4):
			k.rbox((0.38 + sx * 0.085, top + 0.0285, -0.08 + i * 0.05), (0.11, 0.001, 0.008), 0.0, "rubber", xf=rot("z", sx * 4), grad=(0.5, 0.8))
	k.tube([(0.4, top + 0.035, -0.11), (0.52, top + 0.04, 0.1)], 0.006, "enamel_coral", 5, grad=(0.3, 1.0), along=True)
	return p


def safe_book() -> Piece:
	"""The cash office's safe book on its stand: a dark green iron cupboard with a brass-handled door, a
	sloped walnut reading top with a lip, and the big oxblood ledger open on it, chained to the stand."""
	p = Piece("safe_book")
	k = p.paint
	k.rbox((0.0, 0.03, 0.0), (0.74, 0.06, 0.44), 0.0, "rubber", grad=(0.2, 0.7))
	k.rbox((0.0, 0.42, -0.01), (0.78, 0.72, 0.46), 0.014, "iron_green", grad=(0.08, 1.0))
	k.rbox((0.0, 0.42, 0.224), (0.62, 0.58, 0.012), 0.006, "ceramic_jade", grad=(0.25, 1.0))
	k.rbox((0.0, 0.42, 0.232), (0.5, 0.46, 0.006), 0.004, "iron_green", grad=(0.3, 0.95))
	disc(k, (0.2, 0.44, 0.236), 0.034, 0.012, "brass", 8, grad=(0.45, 0.95), face=FRONT)
	k.tube([(0.2, 0.44, 0.25), (0.2, 0.44, 0.266), (0.2, 0.37, 0.266)], 0.009, "brass", 5, grad=(0.45, 0.95))
	for y in (0.24, 0.6):
		k.rbox((-0.3, y, 0.232), (0.03, 0.09, 0.016), 0.004, "brass", grad=(0.4, 0.95))
	slope = rot("x", 18)
	k.rbox((0.0, 0.83, 0.0), (0.8, 0.035, 0.5), 0.008, "walnut", xf=slope, grad=(0.45, 1.0))
	k.rbox((0.0, 0.79, 0.232), (0.8, 0.05, 0.022), 0.006, "walnut_dark", grad=(0.4, 0.95))
	k.rbox((0.0, 0.8, -0.2), (0.76, 0.1, 0.08), 0.006, "walnut_dark", grad=(0.3, 0.9))
	for sx in (-1, 1):
		k.rbox((sx * 0.165, 0.868, 0.015), (0.32, 0.035, 0.4), 0.006, "leather", xf=slope, grad=(0.3, 0.95))
		k.rbox((sx * 0.16, 0.888, 0.012), (0.3, 0.012, 0.38), 0.0, "enamel_cream", xf=slope, grad=(0.62, 0.98))
		for i in range(6):
			dz = -0.14 + i * 0.055
			k.rbox((sx * 0.16, 0.896 - dz * math.tan(math.radians(18)), 0.012 + dz), (0.22 if (i + sx) % 3 else 0.16, 0.001, 0.01), 0.0,
				"rubber" if i != 2 else "enamel_coral", xf=slope, grad=(0.5, 0.85))
	k.rbox((0.0, 0.874, 0.014), (0.03, 0.04, 0.4), 0.006, "leather_dark", xf=slope, grad=(0.3, 0.9))
	k.tube([(0.02, 0.9, -0.17), (0.03, 0.87, 0.0), (0.02, 0.83, 0.2), (0.02, 0.76, 0.25)], 0.006, "cloth_coral", 4, grad=(0.3, 1.0), along=True)
	k.tube([(0.34, 0.95, -0.15), (0.385, 0.84, -0.18), (0.38, 0.7, -0.22)], 0.007, "brass", 4, grad=(0.4, 0.95), along=True)
	return p


def security_console() -> Piece:
	"""The security room's console: a dark green steel desk with a sloped panel of coloured keys and a
	keypad (where the override code goes in), two round-cornered monitors on its hood, one lit, a row of
	lit tell-tales, a microphone on a stalk and a coral telephone handset."""
	p = Piece("security_console")
	k = p.paint
	k.rbox((0.0, 0.04, 0.0), (1.5, 0.08, 0.6), 0.0, "rubber", grad=(0.2, 0.7))
	k.rbox((0.0, 0.42, -0.03), (1.6, 0.68, 0.62), 0.016, "iron_green", grad=(0.08, 1.0))
	for sx in (-1, 1):
		k.rbox((sx * 0.4, 0.4, 0.284), (0.66, 0.5, 0.01), 0.006, "ceramic_jade", grad=(0.25, 1.0))
		for i in range(5):
			k.rbox((sx * 0.4, 0.24 + i * 0.045, 0.291), (0.44, 0.014, 0.004), 0.0, "rubber", grad=(0.4, 0.8))
		dome(k, (sx * 0.4 + 0.27, 0.56, 0.29), 0.014, "brass", 6, grad=(0.5, 1.0), face=FRONT)
	slope = rot("x", 28)
	k.rbox((0.0, 0.8, 0.12), (1.6, 0.06, 0.48), 0.012, "iron_green", xf=slope, grad=(0.35, 1.0))
	k.rbox((0.0, 0.826, 0.125), (1.46, 0.012, 0.38), 0.0, "steel", xf=slope, grad=(0.45, 0.95))
	t = math.tan(math.radians(28))

	def on_panel(x: float, dz: float, lift: float = 0.0) -> tuple:
		return (x, 0.836 - dz * t + lift, 0.125 + dz)

	keys = ("enamel_cream", "enamel_coral", "amber", "ceramic_jade")
	for row in range(3):
		for col in range(8):
			sw = keys[(row * 3 + col * 5) % 4]
			k.rbox(on_panel(-0.62 + col * 0.075, -0.1 + row * 0.07, 0.004), (0.05, 0.02, 0.045), 0.0, sw, xf=slope, grad=(0.45, 1.0))
	# the keypad: a cream plate, twelve keys, a lit slot over them
	k.rbox(on_panel(0.2, 0.0, 0.002), (0.26, 0.012, 0.32), 0.003, "enamel_cream", xf=slope, grad=(0.6, 0.98))
	for row in range(4):
		for col in range(3):
			k.rbox(on_panel(0.13 + col * 0.07, -0.05 + row * 0.058, 0.01), (0.05, 0.016, 0.04), 0.0, "rubber" if (row, col) != (3, 2) else "enamel_coral", xf=slope,
				grad=(0.4, 0.95))
	p.lamp.rbox(on_panel(0.2, -0.125, 0.009), (0.2, 0.004, 0.03), 0.0, "amber", xf=slope, grad=(0.7, 0.95))
	for i in range(5):
		(p.lamp if i in (0, 3) else k).rbox(on_panel(0.44 + i * 0.06, -0.12, 0.008), (0.03, 0.012, 0.03), 0.004, ("leaf", "enamel_coral", "amber")[i % 3], xf=slope,
			grad=(0.6, 1.0))
	k.rbox(on_panel(0.56, 0.04, 0.012), (0.22, 0.03, 0.07), 0.012, "enamel_coral", xf=slope, grad=(0.3, 1.0))
	for sx in (-1, 1):
		k.rbox(on_panel(0.56 + sx * 0.085, 0.04, 0.02), (0.06, 0.04, 0.085), 0.014, "enamel_coral", xf=slope, grad=(0.3, 1.0))
	k.tube([on_panel(0.47, 0.04, 0.02), on_panel(0.43, 0.1, 0.01), on_panel(0.48, 0.14, 0.004)], 0.005, "rubber", 4, grad=(0.4, 0.8))
	# the hood and its two monitors
	k.rbox((0.0, 0.83, -0.22), (1.6, 0.14, 0.24), 0.012, "iron_green", grad=(0.3, 1.0))
	for i, x in enumerate((-0.42, 0.2)):
		k.rbox((x, 1.045, -0.2), (0.5, 0.3, 0.26), 0.03, "enamel_cream", grad=(0.2, 1.0))
		k.rbox((x, 1.05, -0.066), (0.42, 0.24, 0.012), 0.012, "rubber", grad=(0.3, 0.9))
		if i == 0:
			p.lamp.rbox((x, 1.05, -0.058), (0.37, 0.2, 0.004), 0.0, "glass_pale", grad=(0.35, 0.9))
			for j in range(4):
				k.rbox((x - 0.11 + (j % 2) * 0.185, 1.095 - (j // 2) * 0.095, -0.0555), (0.175, 0.085, 0.001), 0.0, "glass_dark", grad=(0.3 + 0.15 * j, 0.9))
		else:
			k.rbox((x, 1.05, -0.058), (0.37, 0.2, 0.004), 0.0, "glass_dark", grad=(0.25, 0.95))
			k.rbox((x - 0.06, 1.09, -0.0555), (0.2, 0.012, 0.001), 0.0, "leaf", grad=(0.6, 0.95))
			k.rbox((x - 0.09, 1.06, -0.0555), (0.14, 0.012, 0.001), 0.0, "leaf", grad=(0.6, 0.95))
		for j in range(2):
			disc(k, (x + 0.15 + j * 0.05, 0.915, -0.07), 0.012, 0.008, "brass", 6, grad=(0.5, 0.95), face=FRONT)
	k.tube([(0.62, 0.9, -0.2), (0.62, 1.06, -0.2), (0.6, 1.14, -0.12), (0.58, 1.15, -0.06)], 0.008, "steel", 5, grad=(0.4, 0.95), along=True)
	k.lathe([(0.0, -0.03), (0.022, -0.02), (0.026, 0.0), (0.022, 0.02), (0.0, 0.03)], "rubber", 6, c=(0.575, 1.15, -0.04), xf=FRONT, grad=(0.3, 0.9))
	return p


def deposit_box() -> Piece:
	"""One safe-deposit box in the wall of them: a steel flange that meets its neighbours', a brushed door
	on a brass hinge, a blank brass number plate, the bank's keyhole and the customer's, and a ring pull."""
	p = Piece("deposit_box")
	k = p.paint
	k.rbox((0.0, 0.22, 0.0), (0.44, 0.44, 0.25), 0.0, "iron_green", grad=(0.15, 0.9))
	k.rbox((0.0, 0.22, 0.118), (0.5, 0.5, 0.014), 0.004, "steel", grad=(0.25, 0.9))
	k.rbox((0.0, 0.22, 0.126), (0.42, 0.42, 0.014), 0.008, "steel", 1, False, grad=(0.45, 1.0))
	k.rbox((0.0, 0.22, 0.1335), (0.36, 0.36, 0.002), 0.0, "steel", grad=(0.6, 1.0))
	for y in (0.1, 0.34):
		k.tube([(-0.21, y - 0.04, 0.13), (-0.21, y + 0.04, 0.13)], 0.01, "brass", 5, grad=(0.4, 0.95))
	k.rbox((0.0, 0.345, 0.134), (0.16, 0.06, 0.003), 0.002, "brass", grad=(0.45, 0.98))
	k.rbox((0.0, 0.345, 0.1352), (0.12, 0.034, 0.001), 0.0, "enamel_cream", grad=(0.65, 0.95))
	for x in (-0.07, 0.07):
		disc(k, (x, 0.22, 0.133), 0.024, 0.004, "brass", 8, grad=(0.45, 0.95), face=FRONT)
		k.rbox((x, 0.22, 0.1345), (0.005, 0.02, 0.0015), 0.0, "rubber", grad=(0.5, 0.8))
	k.lathe([(0.03, 0.0), (0.034, 0.004), (0.03, 0.008), (0.026, 0.004)], "brass", 8, c=(0.0, 0.1, 0.1335), xf=FRONT, grad=(0.45, 0.95), cap_bottom=False, cap_top=False)
	dome(k, (0.0, 0.132, 0.134), 0.01, "brass", 5, grad=(0.5, 1.0), face=FRONT)
	return p


def breaker() -> Piece:
	"""The plant room's breaker: a grey-green steel cabinet on a plinth with a louvred door, a gauge, an
	amber warning diamond, a lit tell-tale, conduits out of its top and the big coral knife-switch handle."""
	p = Piece("breaker")
	k = p.paint
	k.rbox((0.0, 0.05, 0.02), (0.84, 0.1, 0.3), 0.0, "rubber", grad=(0.2, 0.7))
	k.rbox((0.0, 0.92, 0.02), (0.9, 1.64, 0.32), 0.016, "iron_green", grad=(0.08, 1.0))
	k.rbox((0.0, 1.745, 0.02), (0.9, 0.03, 0.32), 0.004, "steel", grad=(0.5, 1.0))
	k.rbox((-0.1, 0.92, 0.184), (0.56, 1.46, 0.012), 0.006, "ceramic_jade", grad=(0.2, 1.0))
	for i in range(6):
		k.rbox((-0.1, 0.3 + i * 0.05, 0.192), (0.42, 0.018, 0.012), 0.0, "iron_green", xf=rot("x", -30), grad=(0.3, 0.9))
	for y in (0.4, 0.92, 1.44):
		k.rbox((-0.385, y, 0.19), (0.03, 0.12, 0.016), 0.004, "steel", grad=(0.4, 0.95))
	k.lathe([(0.085, 0.0), (0.085, 0.02), (0.07, 0.026), (0.066, 0.012)], "brass", 12, c=(-0.2, 1.42, 0.19), xf=FRONT, grad=(0.4, 0.95), cap_bottom=False, cap_top=False)
	disc(k, (-0.2, 1.42, 0.19), 0.068, 0.012, "enamel_cream", 12, grad=(0.7, 0.98), face=FRONT)
	k.rbox((-0.185, 1.44, 0.2035), (0.008, 0.06, 0.002), 0.0, "enamel_coral", xf=rot("z", -35), grad=(0.6, 0.95))
	k.rbox((-0.1, 0.95, 0.192), (0.17, 0.17, 0.004), 0.0, "amber", xf=rot("z", 45), grad=(0.5, 1.0))
	k.rbox((-0.1, 0.965, 0.195), (0.022, 0.07, 0.002), 0.0, "rubber", grad=(0.5, 0.8))
	k.rbox((-0.1, 0.905, 0.195), (0.022, 0.022, 0.002), 0.0, "rubber", grad=(0.5, 0.8))
	disc(k, (0.02, 1.42, 0.19), 0.024, 0.01, "steel", 8, grad=(0.5, 0.95), face=FRONT)
	dome(p.lamp, (0.02, 1.42, 0.198), 0.018, "leaf", 6, grad=(0.7, 0.98), face=FRONT)
	# the knife switch: a slotted steel plate and the lever up in its ON notch
	k.rbox((0.29, 1.2, 0.186), (0.2, 0.62, 0.014), 0.006, "steel", grad=(0.3, 0.95))
	k.rbox((0.29, 1.2, 0.194), (0.04, 0.46, 0.004), 0.0, "rubber", grad=(0.3, 0.8))
	k.tube([(0.29, 1.06, 0.2), (0.29, 1.2, 0.26), (0.29, 1.34, 0.28)], 0.02, "steel", 6, grad=(0.4, 0.95))
	k.lathe([(0.0, -0.085), (0.03, -0.075), (0.036, -0.03), (0.03, 0.04), (0.036, 0.075), (0.0, 0.085)], "enamel_coral", 8, c=(0.29, 1.38, 0.28), xf=rot("x", 20),
		grad=(0.3, 1.0))
	for sx in (-1, 1):
		dome(k, (0.29 + sx * 0.075, 1.47, 0.193), 0.012, "brass", 5, grad=(0.5, 1.0), face=FRONT)
		dome(k, (0.29 + sx * 0.075, 0.93, 0.193), 0.012, "brass", 5, grad=(0.5, 1.0), face=FRONT)
	for x, r in ((-0.25, 0.03), (-0.12, 0.022), (0.2, 0.036)):
		k.tube([(x, 1.74, -0.04), (x, 1.8, -0.04)], r, "steel", 6, grad=(0.4, 0.95))
		k.lathe([(r * 1.4, 0.0), (r * 1.4, 0.014), (r, 0.02)], "brass", 6, c=(x, 1.76, -0.04), grad=(0.45, 0.95), cap_bottom=False)
	return p


def fire_alarm() -> Piece:
	"""The fire alarm's call point at hand height on its wall: a coral box on a cream back plate, a glass
	pane over a black button in a steel bezel, a brass hammer hanging on its chain beside it."""
	p = Piece("fire_alarm")
	k = p.paint
	k.rbox((0.0, 1.4, -0.044), (0.3, 0.3, 0.012), 0.004, "enamel_cream", grad=(0.3, 1.0))
	k.rbox((-0.02, 1.4, -0.005), (0.22, 0.24, 0.07), 0.014, "enamel_coral", grad=(0.15, 1.0))
	k.rbox((-0.02, 1.4, 0.031), (0.16, 0.16, 0.006), 0.004, "steel", grad=(0.4, 0.95))
	k.rbox((-0.02, 1.4, 0.035), (0.13, 0.13, 0.004), 0.0, "glass_pale", grad=(0.3, 0.95))
	disc(k, (-0.02, 1.4, 0.037), 0.028, 0.006, "rubber", 8, grad=(0.4, 0.9), face=FRONT)
	k.rbox((-0.02, 1.496, 0.031), (0.1, 0.022, 0.003), 0.0, "enamel_cream", grad=(0.6, 0.95))
	k.rbox((-0.02, 1.304, 0.031), (0.1, 0.022, 0.003), 0.0, "enamel_cream", grad=(0.6, 0.95))
	for sx in (-1, 1):
		for sy in (-1, 1):
			dome(k, (sx * 0.13, 1.4 + sy * 0.13, -0.038), 0.008, "brass", 4, grad=(0.5, 1.0), face=FRONT)
	k.tube([(0.07, 1.5, -0.03), (0.115, 1.47, -0.02), (0.12, 1.4, -0.02)], 0.004, "brass", 4, grad=(0.45, 0.95), caps=False)
	k.tube([(0.12, 1.41, -0.02), (0.12, 1.3, -0.02)], 0.008, "walnut", 5, grad=(0.3, 0.95))
	k.rbox((0.12, 1.425, -0.02), (0.05, 0.028, 0.028), 0.006, "steel", grad=(0.4, 0.95))
	k.lathe([(0.006, 0.0), (0.034, 0.004), (0.03, 0.03), (0.02, 0.05), (0.0, 0.056)], "brass", 8, c=(-0.02, 1.55, -0.012), grad=(0.4, 1.0))
	return p


BUILDERS = {"staff_door": staff_door, "side_door": side_door, "key_hook": key_hook, "digit_spot": digit_spot, "safe_book": safe_book,
	"security_console": security_console, "timelock_gate": timelock_gate, "day_gate": day_gate, "lobby_door": lobby_door, "bullion_cage": bullion_cage,
	"cage_bars": cage_bars, "deposit_box": deposit_box, "breaker": breaker, "fire_alarm": fire_alarm}

build("hs-props-5", "hs_public_props_5", ORDER, BOXES, BUILDERS)
