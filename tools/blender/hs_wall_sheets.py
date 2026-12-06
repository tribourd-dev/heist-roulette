"""The painted trim sheets of High Street's wall kit (#684): one elevation per
wall style, drawn with hs_paint (see there for the method). build_hs_walls.py
saves them under assets/textures/high_street/ and models the mouldings these
bands sit on, so the heights here and the profiles there are one table:

| Interior (3.5 m) | from | to |
|---|---|---|
| skirting | 0.00 | 0.19 |
| wainscot (a 1 m panel per metre, 0.10..0.90 x 0.27..0.90) | 0.19 | 0.98 |
| dado rail | 0.98 | 1.08 |
| upper wall | 1.08 | 2.92 |
| picture rail | 2.92 | 2.97 |
| frieze | 2.97 | 3.22 |
| cornice | 3.22 | 3.50 |

| Façade, ground (3.7 m) | from | to |
|---|---|---|
| plinth | 0.00 | 0.60 |
| face (blocks or brick) | 0.60 | 3.05 |
| band | 3.05 | 3.15 |
| frieze | 3.15 | 3.42 |
| belt course | 3.42 | 3.70 |

| Façade, upper (3.7 m) | face 0..3.3 with two windows per 4 m | crown cornice 3.3..3.7 |

Every sheet is 4 m long and plain at x = 0 (a stile, a pier), so a corner or a
short return can take that one column.
"""
import numpy as np

from hs_paint import Sheet, smooth, srgb, vnoise, fbm

H_IN = 3.5
H_OUT = 3.7
H_PARAPET = 1.25

# The art bible's High Street palette.
JADE = "#2F7A62"
JADE_LIGHT = "#3C9173"
JADE_DEEP = "#1D5345"
SLATE = "#6B6A78"
SLATE_PAINT = "#6C6B74"  # the slate a touch greyer on the wall: the profile's saturation gives the blue back
BRASS = "#D9A441"
CREAM = "#EADBB4"
CREAM_LIGHT = "#F4E9CB"
PLUM = "#7C5B73"
OXBLOOD = "#8E2B22"
WALNUT = "#7A4826"


def _diamonds(s: Sheet, y_mid: float, period: float, a: float, b: float, phase: float = 0.0) -> np.ndarray:
	"""Distance field of a row of diamonds (1 at the edge, < 1 inside), half-widths a and b."""
	xm = np.mod(s.X + phase, period) - period / 2.0
	return np.abs(xm) / a + np.abs(s.Y - y_mid) / b


def _cornice(s: Sheet, y0: float, base, bead=None) -> None:
	"""A stepped cornice from y0 to y0 + 0.28: three fascias, the coves between them in shadow."""
	s.fill(s.band(y0, y0 + 0.30), s.painted(base, None, blotch=0.6, amount=0.05, stroke=0.05))
	for cove0, cove1 in ((0.0, 0.02), (0.08, 0.10), (0.18, 0.22)):
		m = s.band(y0 + cove0, y0 + cove1)
		s.shade(np.where(m, -0.42, 0.0))
	for top in (0.08, 0.18, 0.28):
		s.line_y(y0 + top - 0.006, 0.008, 0.5)
	if bead is not None:
		s.brass_band(y0 + 0.105, y0 + 0.135, bead)
	s.shadow_below(y0, 0.09, 0.42)


def _frieze(s: Sheet, y0: float, y1: float, ground, motif, outline) -> None:
	s.fill(s.band(y0, y1), s.painted(ground, None, blotch=0.5, amount=0.05))
	mid = (y0 + y1) / 2.0
	half = (y1 - y0) / 2.0
	d = _diamonds(s, mid, 0.5, 0.085, half * 0.62)
	s.blend((1 - smooth(0.92, 1.06, d)), srgb(outline))
	s.blend((1 - smooth(0.62, 0.74, d)), s.painted(motif, None, blotch=0.2, amount=0.08))
	s.shade(np.where(d < 0.62, (0.62 - d) * 0.35 * np.sign(s.Y - mid + 0.02), 0.0))
	# the thin line that strings them, and a stud between each pair
	xm = np.mod(s.X, 0.5) - 0.25
	line = (np.abs(s.Y - mid) < 0.006) & (np.abs(xm) > 0.10)
	s.blend(line.astype(np.float32) * 0.85, srgb(motif))
	stud = np.hypot(np.mod(s.X + 0.25, 0.5) - 0.25, s.Y - mid)
	s.blend(1 - smooth(0.016, 0.022, stud), srgb(outline))
	s.shade(np.where(stud < 0.016, 0.5 * (1 - stud / 0.016) * (s.Y > mid), 0.0))
	s.line_y(y0 + 0.012, 0.006, -0.25)
	s.line_y(y1 - 0.014, 0.006, -0.25)


def _skirting(s: Sheet, base, vein=None, top: float = 0.19) -> None:
	m = s.band(0.0, top)
	s.fill(m, s.painted(base, None, blotch=0.5, amount=0.10, stroke=0.08))
	if vein is not None:
		n = fbm(s.h, s.w, *s.cells(0.45), s._seed(), 3)
		line = (1 - smooth(0.006, 0.02, np.abs(n - 0.5))) * m
		s.blend(line * 0.55, srgb(vein))
	s.line_y(top - 0.02, 0.012, 0.42)  # the bevel's lit edge
	s.shade(np.where(m, -0.35 * smooth(0.07, 0.0, s.Y), 0.0))  # scuffed and dark at the floor


def _grime(s: Sheet, y0: float, y1: float, amount: float = 0.16) -> None:
	"""The wall just above a moulding is a little darker and blotchy, as paint ages."""
	n = fbm(s.h, s.w, 3, 14, s._seed(), 3)
	t = smooth(y1, y0, s.Y) * (0.5 + n) * amount
	s.shade(np.where(s.band(y0, y1), -t, 0.0))


def public(seed: int = 11) -> Sheet:
	"""The public rooms: jade plaster with a tone-on-tone harlequin stencil, a deep jade panelled
	wainscot on a dark marble skirting, brass rails, a cream frieze of jade diamonds and a cream cornice."""
	s = Sheet(H_IN, seed)
	# upper wall
	wall = s.painted(JADE, JADE_LIGHT, blotch=0.9, amount=0.07, stroke=0.05, along="y")
	s.fill(s.band(1.08, 2.92), wall)
	pitch_y = 0.36
	row = np.floor((s.Y - 1.12) / pitch_y)
	ym = np.mod(s.Y - 1.12, pitch_y) - pitch_y / 2.0
	xm = np.mod(s.X + np.mod(row, 2) * 0.25, 0.5) - 0.25
	d = np.abs(xm) / 0.085 + np.abs(ym) / 0.125
	ring = (1 - smooth(0.82, 1.0, d)) * smooth(0.5, 0.66, d) + (1 - smooth(0.16, 0.3, d))
	inside = s.band(1.12, 1.12 + pitch_y * 5)
	s.blend(ring * inside * 0.20, srgb("#58B08E"))
	# lighter where the lamps reach, darker into the corners of the band
	v = (s.Y - 1.08) / (2.92 - 1.08)
	s.shade(np.where(s.band(1.08, 2.92), 0.07 * np.sin(np.clip(v, 0, 1) * np.pi) - 0.03, 0.0))
	_grime(s, 1.08, 1.5, 0.14)
	# wainscot: a panel a metre
	wood = s.painted(JADE_DEEP, "#27664F", blotch=0.5, amount=0.08, stroke=0.10, along="y")
	s.fill(s.band(0.19, 0.98), wood)
	xm1 = s.xm(1.0)
	inside = s.bevel_rect(xm1, 0.10, 0.90, 0.27, 0.90, 0.022, True, 0.42)
	s.blend(inside * 0.16, srgb("#2F7A62"))
	s.bevel_rect(xm1, 0.17, 0.83, 0.34, 0.83, 0.008, False, 0.30)  # the inner bead
	# a soft shadow round each panel, where it stands off the frame
	dt = np.minimum(np.minimum(xm1 - 0.10, 0.90 - xm1), np.minimum(s.Y - 0.27, 0.90 - s.Y))
	s.shade(np.where((dt < 0) & (dt > -0.018) & s.band(0.2, 0.97), -0.28, 0.0))
	_skirting(s, "#12302A", "#5E9C86")
	s.brass_band(0.98, 1.08)
	s.brass_band(2.92, 2.97)
	_frieze(s, 2.97, 3.22, CREAM, JADE, BRASS)
	_cornice(s, 3.22, CREAM_LIGHT, BRASS)
	s.shadow_below(0.98, 0.07, 0.40)
	s.shadow_above(1.08, 0.03, 0.30)
	s.shadow_below(2.92, 0.10, 0.36)
	s.shadow_above(0.19, 0.03, 0.30)
	return s


def staff(seed: int = 23) -> Sheet:
	"""The staff side: slate paint over a tongue-and-groove dado in a darker blue slate, a walnut rail."""
	s = Sheet(H_IN, seed)
	s.fill(s.band(1.08, 3.22), s.painted(SLATE_PAINT, "#7C7B86", blotch=0.9, amount=0.07, stroke=0.05, along="y"))
	v = (s.Y - 1.08) / (3.22 - 1.08)
	s.shade(np.where(s.band(1.08, 3.22), 0.10 * smooth(0.0, 1.0, v) - 0.03, 0.0))
	_grime(s, 1.08, 1.55, 0.16)
	# two cream pinstripes under the rail
	for y in (2.80, 2.85):
		s.blend(((np.abs(s.Y - y) < 0.006)).astype(np.float32) * 0.8, srgb("#D9D2C2"))
	boards = s.painted("#474A56", "#565A68", blotch=0.4, amount=0.08, stroke=0.12, along="y")
	s.fill(s.band(0.19, 0.98), boards)
	# every board a touch its own tone, a dark groove and a lit edge between
	board = np.floor((s.X + 0.0625) / 0.125)
	tone = np.random.default_rng(seed).random(64)[(board.astype(int)) % 32]
	s.shade(np.where(s.band(0.19, 0.98), (tone - 0.5) * 0.16, 0.0))
	g = np.mod(s.X + 0.0625, 0.125)
	s.shade(np.where(s.band(0.19, 0.98) & (g < 0.008), -0.6, 0.0))
	s.shade(np.where(s.band(0.19, 0.98) & (g >= 0.008) & (g < 0.016), 0.22, 0.0))
	_skirting(s, "#24262C", None)
	s.brass_band(0.98, 1.08, WALNUT)
	s.brass_band(2.92, 2.97, WALNUT)
	s.fill(s.band(2.97, 3.22), s.painted("#8A8992", "#9998A0", blotch=0.6, amount=0.05))
	_cornice(s, 3.22, "#DAD5CB", None)
	s.shadow_below(0.98, 0.07, 0.40)
	s.shadow_above(1.08, 0.03, 0.30)
	s.shadow_below(2.92, 0.10, 0.34)
	s.shadow_above(0.19, 0.03, 0.30)
	return s


def _bricks(s: Sheet, y0: float, y1: float, bw: float, bh: float, base, alt, mortar, seed: int, glaze: float = 0.0,
		vary: float = 0.22, joint: float = 0.010, mortar_mix: float = 1.0) -> None:
	"""Running-bond bricks, each its own tone between base and alt, a painted lit top and shadowed foot."""
	m = s.band(y0, y1)
	row = np.floor((s.Y - y0) / bh).astype(int)
	xo = s.X + (row % 2) * bw / 2.0
	col = np.floor(xo / bw).astype(int) % max(1, round(s.lm / bw))
	rng = np.random.default_rng(seed)
	tone = rng.random((512, 64)).astype(np.float32)[row % 512, col % 64]
	base = srgb(base)
	alt = srgb(alt)
	field = s.painted(base, alt, blotch=0.6, amount=0.05, stroke=0.04)
	field = field * (1 + (tone[..., None] - 0.5) * vary)
	fx = np.mod(xo, bw)
	fy = np.mod(s.Y - y0, bh)
	s.fill(m, np.clip(field, 0, 1))
	edge = np.minimum(np.minimum(fx, bw - fx), np.minimum(fy, bh - fy))
	lit = np.where(bh - fy < joint * 2.2, 0.30, np.where(fy < joint * 2.2, -0.30, 0.0)) * (edge >= joint / 2)
	s.shade(np.where(m, lit, 0.0))
	if glaze > 0:
		streak = np.exp(-((fy / bh - 0.72) / 0.12) ** 2) * (0.6 + 0.4 * tone)
		s.shade(np.where(m, glaze * streak, 0.0))
	s.blend(((edge < joint / 2) & m).astype(np.float32) * mortar_mix, srgb(mortar))


def works(seed: int = 31) -> Sheet:
	"""Back of house: bottle-green glazed brick to the dado, an oxblood tile band, cream painted brick above."""
	s = Sheet(H_IN, seed)
	_bricks(s, 1.08, 3.5, 0.25, 0.0875 * (2.42 / 2.45), "#D8CBA8", "#E6DBBB", "#B9AC8C", seed + 1, 0.0, 0.10, 0.008, 0.55)
	v = (s.Y - 1.08) / 2.4
	s.shade(np.where(s.band(1.08, 3.5), 0.06 * smooth(0, 1, v) - 0.04, 0.0))
	_grime(s, 1.08, 1.7, 0.22)
	_bricks(s, 0.19, 0.98, 0.25, 0.079, "#1D4A3D", "#2A6351", "#0E2620", seed + 2, 0.34, 0.20, 0.008)
	_skirting(s, "#55554F", None)
	s.brass_band(0.98, 1.08, OXBLOOD)
	s.brass_band(2.92, 2.97, "#1D4A3D")
	_cornice(s, 3.22, "#CFC3A4", None)
	s.shadow_below(0.98, 0.07, 0.40)
	s.shadow_above(1.08, 0.03, 0.30)
	s.shadow_below(2.92, 0.08, 0.30)
	s.shadow_above(0.19, 0.03, 0.30)
	return s


def _rivets(s: Sheet, xs, ys, period: float, r: float, colour) -> None:
	for y in ys:
		for x in xs:
			d = np.hypot(np.mod(s.X - x + period / 2.0, period) - period / 2.0, s.Y - y)
			s.shade(np.where((d >= r) & (d < r * 1.9) & (s.Y < y), -0.35, 0.0))  # its little shadow
			s.blend(1 - smooth(r * 0.8, r, d), srgb(colour))
			s.shade(np.where(d < r, 0.55 * (1 - np.hypot(np.mod(s.X - x + r * 0.3 + period / 2.0, period) - period / 2.0, s.Y - y - r * 0.3) / r), 0.0))


def vault(seed: int = 43) -> Sheet:
	"""The vault level: riveted gunmetal plate below a brass band, blued steel sheets above, a studded frieze."""
	s = Sheet(H_IN, seed)
	steel = s.painted("#4E6068", "#5F747C", blotch=1.0, amount=0.08, stroke=0.10, along="x")
	s.fill(s.band(1.08, 2.92), steel)
	# two rows of 2 m sheets, their seams painted as bevels
	for y0, y1 in ((1.08, 2.0), (2.0, 2.92)):
		off = 0.0 if y0 < 1.5 else 1.0
		s.bevel_rect(s.xm(2.0, off), 0.006, 1.994, y0 + 0.006, y1 - 0.006, 0.014, True, 0.36)
		_rivets(s, [0.08 - off, 1.0 - off, 1.92 - off], [y0 + 0.08, y1 - 0.08], 2.0, 0.016, "#B88A35")
	_grime(s, 1.08, 1.6, 0.16)
	plate = s.painted("#34424A", "#40525B", blotch=0.6, amount=0.08, stroke=0.10, along="x")
	s.fill(s.band(0.19, 0.98), plate)
	xm1 = s.xm(1.0)
	inside = s.bevel_rect(xm1, 0.10, 0.90, 0.27, 0.90, 0.022, True, 0.42)
	s.blend(inside * 0.14, srgb("#52666F"))
	_rivets(s, [0.05, 0.95], [0.30, 0.585, 0.87], 1.0, 0.014, "#B88A35")
	_rivets(s, [0.16, 0.84], [0.33, 0.84], 1.0, 0.012, "#8FA2AA")
	_skirting(s, "#1A2024", None)
	s.brass_band(0.98, 1.08)
	s.brass_band(2.92, 2.97)
	s.fill(s.band(2.97, 3.22), s.painted("#273035", "#303B41", blotch=0.5, amount=0.06))
	_rivets(s, [0.125], [3.095], 0.25, 0.02, "#D9A441")
	_cornice(s, 3.22, "#3C4A52", BRASS)
	s.shadow_below(0.98, 0.07, 0.40)
	s.shadow_above(1.08, 0.03, 0.30)
	s.shadow_below(2.92, 0.10, 0.36)
	s.shadow_above(0.19, 0.03, 0.30)
	return s


def _blocks(s: Sheet, y0: float, y1: float, bw: float, bh: float, base, alt, joint_colour, seed: int, glaze: float,
		vary: float = 0.16, bevel: float = 0.02, joint: float = 0.012) -> None:
	"""Big dressed blocks (faience or ashlar) in running bond: a painted bevel, a tone each, a glaze streak."""
	m = s.band(y0, y1)
	row = np.floor((s.Y - y0) / bh).astype(int)
	xo = s.X + (row % 2) * bw / 2.0
	col = np.floor(xo / bw).astype(int) % max(1, round(s.lm / bw))
	tone = np.random.default_rng(seed).random((64, 64)).astype(np.float32)[row % 64, col % 64]
	field = s.painted(base, alt, blotch=0.5, amount=0.06, stroke=0.05) * (1 + (tone[..., None] - 0.5) * vary)
	s.fill(m, np.clip(field, 0, 1))
	fx = np.mod(xo, bw)
	fy = np.mod(s.Y - y0, bh)
	dt = bh - fy
	db = fy
	dl = fx
	dr = bw - fx
	e = np.minimum(np.minimum(dt, db), np.minimum(dl, dr))
	ring = (e < bevel) & (e >= joint / 2)
	lit = np.where(dt == e, 1.0, np.where(dl == e, 0.5, np.where(dr == e, -0.5, -1.0)))
	s.shade(np.where(m & ring, lit * 0.34, 0.0))
	if glaze > 0:
		# a diagonal sheen across the upper left of each block
		u = fx / bw
		v = fy / bh
		sheen = np.exp(-(((u * 0.6 + (1 - v)) - 0.42) / 0.10) ** 2) * (e > bevel) * (0.5 + 0.5 * tone)
		s.shade(np.where(m, glaze * sheen, 0.0))
		s.shade(np.where(m & (e > bevel), -0.10 * smooth(0.5, 0.0, v), 0.0))
	s.blend(((e < joint / 2) & m).astype(np.float32), srgb(joint_colour))


def _belt(s: Sheet, y0: float, base, bead=None) -> None:
	"""The belt course on a ground façade: 0.28 m of stepped stone, its soffit in shadow."""
	s.fill(s.band(y0, y0 + 0.30), s.painted(base, None, blotch=0.6, amount=0.05))
	s.shade(np.where(s.band(y0, y0 + 0.03), -0.45, 0.0))
	s.shade(np.where(s.band(y0 + 0.10, y0 + 0.13), -0.38, 0.0))
	s.line_y(y0 + 0.094, 0.008, 0.5)
	s.line_y(y0 + 0.272, 0.008, 0.5)
	if bead is not None:
		s.brass_band(y0 + 0.045, y0 + 0.075, bead)
	s.shadow_below(y0, 0.10, 0.45)


def _plinth(s: Sheet, base, speck) -> None:
	m = s.band(0.0, 0.60)
	s.fill(m, s.painted(base, None, blotch=0.5, amount=0.12, stroke=0.06))
	n = vnoise(s.h, s.w, 260, 300, s._seed())
	s.blend(((n > 0.86) & m).astype(np.float32) * 0.5, srgb(speck))
	s.line_y(0.555, 0.014, 0.45)
	s.shade(np.where(s.band(0.56, 0.60), 0.18, 0.0))
	s.shade(np.where(m, -0.40 * smooth(0.18, 0.0, s.Y), 0.0))  # street dirt at the foot
	s.shadow_above(0.60, 0.05, 0.35)


def facade_bank_ground(seed: int = 53) -> Sheet:
	"""The bank's street face: jade faience blocks on a dark granite plinth, a brass band, a cream frieze."""
	s = Sheet(H_OUT, seed)
	_blocks(s, 0.60, 3.05, 1.0, 0.49, JADE, "#3F9478", "#17382F", seed + 1, 0.30)
	_plinth(s, "#182623", "#5E7F74")
	s.brass_band(3.05, 3.15)
	_frieze(s, 3.15, 3.42, CREAM, JADE, BRASS)
	_belt(s, 3.42, CREAM_LIGHT, BRASS)
	s.shadow_below(3.05, 0.12, 0.35)
	return s


def _windows(s: Sheet, frame, blind, blind_alt, stone, sill_y: float = 0.85, w: float = 1.0, h: float = 1.8) -> None:
	"""Two tall windows per 4 m (at x = 1 and 3), blinds drawn and lit from inside. Also writes the glow."""
	xm = np.mod(s.X, 2.0) - 1.0  # 0 at each window's middle
	ax = np.abs(xm)
	y0 = sill_y
	y1 = sill_y + h
	# the stone surround and its keystone
	sur = (ax < w / 2 + 0.12) & s.band(y0 - 0.02, y1 + 0.14)
	s.blend(sur.astype(np.float32), s.painted(stone, None, blotch=0.3, amount=0.05))
	edge = np.minimum(w / 2 + 0.12 - ax, np.minimum(s.Y - (y0 - 0.02), y1 + 0.14 - s.Y))
	s.shade(np.where(sur & (edge < 0.02), np.where(s.Y > y1 + 0.10, 0.4, np.where(xm < 0, 0.2, -0.3)), 0.0))
	key = (ax < 0.09 + (s.Y - y1) * 0.25) & s.band(y1, y1 + 0.2)
	s.blend(key.astype(np.float32), srgb(stone) * 1.04)
	s.shade(np.where(key & (ax > 0.06 + (s.Y - y1) * 0.25), -0.25, 0.0))
	# the sill, a slab with a shadow under it
	sill = (ax < w / 2 + 0.18) & s.band(y0 - 0.10, y0)
	s.blend(sill.astype(np.float32), srgb(stone) * 1.03)
	s.line_y(y0 - 0.012, 0.01, 0.0)
	s.shade(np.where(sill & (s.Y > y0 - 0.03), 0.35, 0.0))
	under = (ax < w / 2 + 0.18) & (s.Y < y0 - 0.10)
	s.shade(np.where(under, -0.45 * np.exp(-(y0 - 0.10 - s.Y) / 0.07), 0.0))
	# the frame
	fr = (ax < w / 2) & s.band(y0, y1)
	s.blend(fr.astype(np.float32), s.painted(frame, None, blotch=0.2, amount=0.06))
	# the glass: a blind, lit, with slats; a transom and one mullion
	gl = (ax < w / 2 - 0.06) & s.band(y0 + 0.06, y1 - 0.06)
	bars = (ax < 0.022) | (np.abs(s.Y - (y1 - 0.5)) < 0.022)
	pane = gl & ~bars
	b0 = srgb(blind)
	b1 = srgb(blind_alt)
	vv = (s.Y - y0) / h
	lamp = np.exp(-((vv - 0.45) / 0.45) ** 2) * (0.75 + 0.25 * np.cos(xm * 2.2))
	col = b1[None, None, :] * (1 - lamp[..., None]) + b0[None, None, :] * lamp[..., None]
	slat = np.mod(s.Y - y0, 0.075) / 0.075
	col = col * (1 - 0.16 * (slat < 0.18))[..., None]
	s.fill(pane, np.clip(col, 0, 1))
	s.shade(np.where(gl & ~pane, -0.12, 0.0))
	# the reveal's shadow at the top and left of the glass
	s.shade(np.where(pane & ((y1 - 0.06 - s.Y) < 0.05), -0.22, 0.0))
	s.shade(np.where(pane & ((xm + w / 2 - 0.06) < 0.035), -0.16, 0.0))
	s.glow[pane] = (col * (0.55 + 0.45 * lamp[..., None]))[pane]


def _crown(s: Sheet, y0: float, base, bead, dentil) -> None:
	"""The crown cornice, 0.4 m: a dentil course under two fascias."""
	s.fill(s.band(y0, y0 + 0.42), s.painted(base, None, blotch=0.6, amount=0.05))
	d = s.band(y0 + 0.04, y0 + 0.13)
	tooth = np.mod(s.X, 0.125) < 0.07
	s.shade(np.where(d & ~tooth, -0.5, 0.0))
	s.shade(np.where(d & tooth & (np.mod(s.X, 0.125) < 0.012), 0.3, 0.0))
	s.blend((d & tooth).astype(np.float32) * 0.25, srgb(dentil))
	s.shade(np.where(s.band(y0, y0 + 0.04), -0.40, 0.0))
	s.shade(np.where(s.band(y0 + 0.13, y0 + 0.16), -0.30, 0.0))
	s.shade(np.where(s.band(y0 + 0.26, y0 + 0.30), -0.34, 0.0))
	s.line_y(y0 + 0.254, 0.008, 0.5)
	s.line_y(y0 + 0.392, 0.008, 0.5)
	s.brass_band(y0 + 0.17, y0 + 0.205, bead)
	s.shadow_below(y0, 0.14, 0.45)


def facade_bank_upper(seed: int = 61) -> Sheet:
	"""The bank's upper storey: warm ashlar, tall jade-framed windows with their blinds lit, a dentilled crown."""
	s = Sheet(H_OUT, seed)
	_blocks(s, 0.0, 3.3, 1.0, 0.4125, "#E0CB9C", "#EEDDB6", "#B79F74", seed + 1, 0.0, 0.10, 0.016, 0.010)
	_windows(s, JADE_DEEP, "#FFE9A8", "#F2A95A", CREAM_LIGHT)
	_crown(s, 3.3, CREAM_LIGHT, BRASS, CREAM)
	return s


def facade_bank_parapet(seed: int = 67) -> Sheet:
	"""The roof's parapet from the street: two courses of ashlar under a jade coping with a brass line."""
	s = Sheet(H_PARAPET, seed, 1024, 256)
	_blocks(s, 0.0, 1.07, 1.0, 0.535, "#E0CB9C", "#EEDDB6", "#B79F74", seed + 1, 0.0, 0.10, 0.016, 0.010)
	s.brass_band(1.07, 1.11)
	s.fill(s.band(1.11, 1.25), s.painted(JADE_DEEP, JADE, blotch=0.5, amount=0.08))
	s.line_y(1.235, 0.012, 0.45)
	s.shadow_below(1.07, 0.08, 0.4)
	return s


def facade_cafe_ground(seed: int = 71) -> Sheet:
	"""The café's street face: warm red brick on an oxblood glazed plinth, a cream band and frieze."""
	s = Sheet(H_OUT, seed)
	_bricks(s, 0.60, 3.05, 0.25, 0.0875, "#B24A2E", "#CC6A3E", "#E3D3B0", seed + 1, 0.0, 0.26, 0.012)
	_plinth(s, "#4A1C19", "#9A4A3E")
	s.fill(s.band(3.05, 3.15), s.painted(CREAM_LIGHT, None, blotch=0.4, amount=0.05))
	s.line_y(3.14, 0.008, 0.4)
	s.shade(np.where(s.band(3.05, 3.07), -0.35, 0.0))
	_frieze(s, 3.15, 3.42, CREAM, OXBLOOD, "#B24A2E")
	_belt(s, 3.42, CREAM_LIGHT, OXBLOOD)
	s.shadow_below(3.05, 0.12, 0.35)
	return s


def facade_cafe_upper(seed: int = 79) -> Sheet:
	"""The café's upper storey: the same brick, cream-dressed windows with oxblood frames, a cream crown."""
	s = Sheet(H_OUT, seed)
	_bricks(s, 0.0, 3.3, 0.25, 0.0825, "#B24A2E", "#CC6A3E", "#E3D3B0", seed + 1, 0.0, 0.26, 0.012)
	_windows(s, "#6A1E1A", "#FFE2A0", "#EE9A52", CREAM_LIGHT)
	_crown(s, 3.3, CREAM_LIGHT, OXBLOOD, CREAM)
	return s


def brick_plum(seed: int = 83) -> Sheet:
	"""The neighbours' walls: dusk-plum brick, tileable both ways (4 m x 4 m), for a box-projected wall."""
	s = Sheet(4.0, seed, 1024, 1024, 4.0, True)
	_bricks(s, 0.0, 4.0, 0.25, 4.0 / 48.0, "#6F5368", "#84667A", "#3A2A3C", seed + 1, 0.0, 0.30, 0.011)
	return s


def stone_cream(seed: int = 89) -> Sheet:
	"""The bare wall's own stone (door reveals, the parapet's back): cream, softly blotched, tileable both ways."""
	s = Sheet(4.0, seed, 512, 512, 4.0, True)
	s.img[:] = s.painted("#E2D2A8", "#EFE2BF", blotch=0.9, amount=0.06, stroke=0.04)
	return s


def trim(seed: int = 97) -> Sheet:
	"""The uprights' sheet, 2 m of strips x 3.5 m: [0, 0.5) the hall's cream pilaster (flutes, a brass-banded
	base and capital), [0.5, 1.0) the façade's jade faience pier, then four 0.25 m door casings: walnut and
	brass (public), painted grey (staff), stone (the street), steel (the vault)."""
	s = Sheet(H_IN, seed, 512, 1024, 2.0)
	X = s.X
	# --- the cream pilaster -----------------------------------------------------------------
	m = X < 0.5
	s.fill(m, s.painted(CREAM_LIGHT, "#FFF6DC", blotch=0.4, amount=0.05, stroke=0.05, along="y"))
	shaft = m & s.band(0.42, 3.06)
	fl = np.mod(X - 0.07, 0.072) / 0.072  # five flutes across the 0.36 m shaft face
	in_fl = shaft & (X > 0.07) & (X < 0.43) & s.band(0.50, 2.98)
	s.shade(np.where(in_fl, -0.36 * np.sin(np.clip(fl, 0, 1) * np.pi) * (1 - 0.7 * (fl > 0.5)), 0.0))
	s.shade(np.where(in_fl & (fl > 0.86), 0.30, 0.0))
	s.shade(np.where(shaft & (X < 0.03), 0.25, 0.0))
	s.shade(np.where(shaft & (X > 0.47), -0.25, 0.0))
	base = m & s.band(0.0, 0.34)
	s.fill(base, s.painted("#12302A", None, blotch=0.4, amount=0.10))
	n = fbm(s.h, s.w, 8, 5, s._seed(), 3)
	s.blend((1 - smooth(0.006, 0.02, np.abs(n - 0.5))) * base * 0.5, srgb("#5E9C86"))
	s.line_y(0.325, 0.012, 0.0)
	s.shade(np.where(base & (s.Y > 0.315), 0.4, 0.0))
	cap = m & s.band(3.14, 3.5)
	s.fill(cap, s.painted(CREAM_LIGHT, None, blotch=0.3, amount=0.05))
	for a, b in ((0.34, 0.42), (3.06, 3.14)):
		keep = s.img.copy()
		s.brass_band(a, b)
		s.img[~m] = keep[~m]
	# a painted fan on the capital
	cx = 0.25
	r = np.hypot(X - cx, s.Y - 3.17)
	ang = np.arctan2(s.Y - 3.17, X - cx)
	fan = cap & (r < 0.2) & (s.Y > 3.19)
	s.blend(fan.astype(np.float32) * 0.9, srgb(JADE))
	s.blend((fan & (np.mod(ang, np.pi / 7) < 0.07)).astype(np.float32), srgb(BRASS))
	s.blend((cap & (np.abs(r - 0.2) < 0.012) & (s.Y > 3.19)).astype(np.float32), srgb(BRASS))
	s.shade(np.where(cap & (s.Y > 3.47), 0.3, 0.0))
	s.shade(np.where(cap & (s.Y < 3.17), -0.25, 0.0))
	# --- the jade faience pier ---------------------------------------------------------------
	keep = s.img.copy()
	_blocks(s, 0.60, 3.05, 0.5, 0.49, JADE_DEEP, JADE, "#0F2A23", seed + 2, 0.34, 0.10, 0.03)
	_plinth(s, "#182623", "#5E7F74")
	s.brass_band(0.60, 0.68)
	s.brass_band(2.97, 3.05)
	s.fill(s.band(3.05, 3.5), s.painted(CREAM_LIGHT, None, blotch=0.3, amount=0.05))
	d = np.abs(np.mod(X, 0.5) - 0.25) / 0.11 + np.abs(s.Y - 3.27) / 0.15
	s.blend((1 - smooth(0.9, 1.05, d)), srgb(BRASS))
	s.blend((1 - smooth(0.62, 0.74, d)), srgb(JADE))
	s.shade(np.where(s.band(3.05, 3.08), -0.4, 0.0))
	pier = (X >= 0.5) & (X < 1.0)
	s.img[~pier] = keep[~pier]
	# --- the casings -----------------------------------------------------------------------
	def casing(x0: float, body, body_alt, foot, band_colour, along="y") -> None:
		keep = s.img.copy()
		mm = (X >= x0) & (X < x0 + 0.25)
		s.img[:] = s.painted(body, body_alt, blotch=0.35, amount=0.08, stroke=0.14, along=along)
		u = (X - x0) / 0.25
		# a moulded face: a raised bead a third in from each edge
		s.shade(np.where(np.abs(u - 0.22) < 0.035, 0.34, 0.0))
		s.shade(np.where(np.abs(u - 0.30) < 0.03, -0.3, 0.0))
		s.shade(np.where(np.abs(u - 0.70) < 0.03, 0.26, 0.0))
		s.shade(np.where(np.abs(u - 0.78) < 0.035, -0.34, 0.0))
		s.shade(np.where(u < 0.06, 0.3, np.where(u > 0.94, -0.3, 0.0)))
		if foot is not None:
			f = s.band(0.0, 0.30)
			s.fill(f, s.painted(foot, None, blotch=0.3, amount=0.08, stroke=0.10))
			s.shade(np.where(f, 0.5 * np.exp(-((u - 0.3) / 0.12) ** 2) - 0.2 * (u > 0.8), 0.0))
			s.shade(np.where(s.band(0.28, 0.30), 0.4, 0.0))
			s.shade(np.where(s.band(0.0, 0.05), -0.3, 0.0))
		if band_colour is not None:
			s.brass_band(3.30, 3.36, band_colour)
		s.img[~mm] = keep[~mm]
	casing(1.0, WALNUT, "#96602F", BRASS, BRASS)
	casing(1.25, "#C9C5BC", "#DAD6CC", "#24262C", None)
	casing(1.5, "#E2D2A8", "#EFE2BF", "#182623", BRASS)
	casing(1.75, "#34424A", "#465860", "#1A2024", BRASS)
	return s


SHEETS = {
	"hs_wall_public": public, "hs_wall_staff": staff, "hs_wall_works": works, "hs_wall_vault": vault,
	"hs_wall_bank_ground": facade_bank_ground, "hs_wall_bank_upper": facade_bank_upper,
	"hs_wall_bank_parapet": facade_bank_parapet, "hs_wall_cafe_ground": facade_cafe_ground,
	"hs_wall_cafe_upper": facade_cafe_upper, "hs_wall_brick_plum": brick_plum, "hs_wall_stone": stone_cream,
	"hs_wall_trim": trim,
}
## The sheets that also write a glow map (<name>_glow.png): the lit windows.
GLOWS = ["hs_wall_bank_upper", "hs_wall_cafe_upper"]
