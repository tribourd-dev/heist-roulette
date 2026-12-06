"""The painted floor sheets of High Street (#815): one tiling plan per floor kind,
drawn with hs_paint (see there for the method). build_hs_floors.py saves them
under assets/textures/high_street/; HSSurfaces lays them on the floors' batches,
4 m to the repeat, level space, so the 2 m brass grid lands on the rooms' 1 m
plan grid (a strip under every other wall, a panel centred in a 4 m corridor).

| Sheet | Floors | Bible colour |
|---|---|---|
| hs_floor_terrazzo | public: hall, café, loans, deposit hall, mezzanine | #4A4238 warm umber |
| hs_floor_concrete | staff: corridors, offices, back of house | #3A3F46 cool grey |
| hs_floor_terrazzo_vault | the vault level | a warmer, richer umber |

A Sheet here is a plan, not an elevation: x and y are both floor metres and both
wrap. The light is still painted from the top left. Each sheet also gets a height
field (0..1, 0.5 = the floor's face) for a faint normal map: the strips and
joints only, since terrazzo is ground flat.
"""
import numpy as np

from hs_paint import Sheet, fbm, smooth, srgb, vnoise

TILE_M = 4.0
PANEL_M = 2.0

UMBER = "#4A4238"
UMBER_DEEP = "#3E362E"
COOL_GREY = "#3A3F46"
BRASS = "#D9A441"
CREAM = "#EADBB4"
JADE = "#2F7A62"
PLUM = "#7C5B73"
OXBLOOD = "#8E2B22"


def _sheet(seed: int, size: int = 1024) -> Sheet:
	return Sheet(TILE_M, seed, size, size, TILE_M, wrap_y=True)


def _wrapd(a: np.ndarray, period: float) -> np.ndarray:
	"""Signed distance to the nearest multiple of `period`."""
	return np.mod(a + period / 2.0, period) - period / 2.0


def _chips(s: Sheet, count: int, colours: list, weights: list, size: tuple, seed: int, alpha: float = 0.92, mask: np.ndarray = None) -> None:
	"""Terrazzo chips: angular flecks (a few random half-planes round a centre), each its own tone, with a
	painted lit edge up-left and a dark one down-right. Wraps both ways."""
	rng = np.random.default_rng(seed)
	cols = [srgb(c) for c in colours]
	w = np.array(weights, np.float64)
	w /= w.sum()
	px = s.px
	for _ in range(count):
		cx = rng.random() * s.lm
		cy = rng.random() * s.hm
		r = size[0] + (size[1] - size[0]) * rng.random() ** 1.6
		col = cols[rng.choice(len(cols), p=w)] * (0.86 + 0.28 * rng.random())
		n = int(np.ceil(r * 1.5 / px)) + 2
		ix = int(cx / px)
		iy = int(cy / px)
		xs = np.arange(ix - n, ix + n + 1)
		ys = np.arange(iy - n, iy + n + 1)
		gx = (xs + 0.5) * px - cx
		gy = (ys + 0.5) * px - cy
		X, Y = np.meshgrid(gx, gy)
		# the chip: inside every one of k half-planes at about r from the centre
		k = rng.integers(4, 7)
		a0 = rng.random() * np.pi * 2
		d = np.full(X.shape, 1e9, np.float32)
		lit = np.zeros(X.shape, np.float32)
		for j in range(k):
			a = a0 + j * np.pi * 2 / k + (rng.random() - 0.5) * 0.9
			rr = r * (0.55 + 0.6 * rng.random())
			nx, ny = np.cos(a), np.sin(a)
			dj = rr - (X * nx + Y * ny)
			closer = dj < d
			lit = np.where(closer, (-nx * 0.7 + ny * 0.7), lit)  # the edge facing up-left is lit
			d = np.minimum(d, dj)
		cover = smooth(0.0, px * 1.2, d) * alpha
		if cover.max() <= 0:
			continue
		rim = (d > 0) & (d < px * 2.2)
		shade = np.where(rim, lit * 0.22, 0.0)
		wy = ys % s.h
		wx = xs % s.w
		patch = s.img[np.ix_(wy, wx)]
		if mask is not None:
			cover = cover * mask[np.ix_(wy, wx)]
		c3 = np.clip(col[None, None, :] * (1 + shade[..., None]), 0, 1)
		s.img[np.ix_(wy, wx)] = patch * (1 - cover[..., None]) + c3 * cover[..., None]


def _brass_grid(s: Sheet, height: np.ndarray, period: float, width: float, offset: float = 0.0, colour=BRASS) -> np.ndarray:
	"""Brass divider strips on a `period` grid: a body with a hot line up-left, a contact shadow down-right.
	Returns the strips' mask (0..1)."""
	dx = _wrapd(s.X - offset, period)
	dy = _wrapd(s.Y - offset, period)
	half = width / 2.0
	base = srgb(colour)
	body = s.painted(base * np.array([0.80, 0.74, 0.60]), base, blotch=0.4, amount=0.06, stroke=0.0)
	mx = 1 - smooth(half - s.px * 0.6, half + s.px * 0.6, np.abs(dx))
	my = 1 - smooth(half - s.px * 0.6, half + s.px * 0.6, np.abs(dy))
	m = np.maximum(mx, my)
	# the shadow the strip's edge leaves on the terrazzo (light from the top left: +y is "up" the sheet)
	sh = np.maximum((dx > half) * np.exp(-np.clip(dx - half, 0, 1) / 0.012), (dy < -half) * np.exp(-np.clip(-dy - half, 0, 1) / 0.012))
	s.shade(-0.30 * sh * (1 - m))
	s.blend(m, body)
	hot = np.maximum((np.abs(dx + half * 0.35) < s.px * 0.8) * mx, (np.abs(dy - half * 0.35) < s.px * 0.8) * my)
	s.shade(0.55 * hot)
	height += (m - 0.5 * np.clip(sh, 0, 1) * (1 - m)) * 0.25
	return m


def _studs(s: Sheet, height: np.ndarray, period: float, half: float, colour=BRASS, inner=None, offset: float = 0.0) -> None:
	"""A brass diamond where the strips cross (with an inlaid stone in `inner`)."""
	dx = _wrapd(s.X - offset, period)
	dy = _wrapd(s.Y - offset, period)
	d = np.abs(dx) + np.abs(dy)
	m = 1 - smooth(half - s.px, half + s.px, d)
	base = srgb(colour)
	s.shade(-0.28 * np.where((d > half) & (d < half + 0.03) & (dy - dx < 0), 1.0, 0.0))
	s.blend(m, s.painted(base * np.array([0.82, 0.76, 0.62]), base, blotch=0.3, amount=0.05, stroke=0.0))
	s.shade(0.5 * m * np.where((d > half * 0.78) & (dy - dx > 0), 1.0, 0.0))
	s.shade(-0.3 * m * np.where((d > half * 0.78) & (dy - dx <= 0), 1.0, 0.0))
	if inner is not None:
		mi = 1 - smooth(half * 0.55 - s.px, half * 0.55 + s.px, d)
		s.blend(mi, s.painted(inner, None, blotch=0.2, amount=0.06, stroke=0.0))
		s.shade(-0.25 * mi * np.where((d > half * 0.38) & (dy - dx > 0), 1.0, 0.0))
	height += m * 0.25


def _polish(s: Sheet, amount: float) -> None:
	"""Broad soft tone shifts, as a ground floor takes the light, and footfall wear."""
	n = fbm(s.h, s.w, 2, 2, s._seed(), 3, True)
	s.shade((n - 0.5) * 2 * amount)


def terrazzo(seed: int = 71):
	"""Public floors: warm umber terrazzo, panels a shade apart in a 2 m chequer, chips in cream, jade,
	plum and ochre, brass strips between the panels and a brass diamond with a jade stone at each crossing."""
	s = _sheet(seed)
	height = np.full((s.h, s.w), 0.5, np.float32)
	a = s.painted("#574C40", "#63584A", blotch=0.8, amount=0.08, stroke=0.0)
	b = s.painted("#4A4036", "#554A3F", blotch=0.8, amount=0.08, stroke=0.0)
	cheq = (np.floor(s.X / PANEL_M) + np.floor(s.Y / PANEL_M)) % 2 == 0
	s.img[:] = np.where(cheq[..., None], a, b)
	# a fine ground of small chips, then the big chunky ones
	_chips(s, 4200, ["#6F6354", "#3A332C", "#85765F", "#3F7564", "#75607A"], [5, 4, 3, 1.2, 1.0], (0.006, 0.016), seed + 1, 0.55)
	_chips(s, 950, ["#B9AB88", "#9A8C6C", "#3A7C66", "#4A8C74", "#7A6480", "#A47C3E", "#332C26"], [3.5, 4, 2.6, 1.4, 1.8, 1.8, 3.0], (0.016, 0.046), seed + 2, 0.72)
	_polish(s, 0.07)
	_brass_grid(s, height, PANEL_M, 0.026)
	_studs(s, height, PANEL_M, 0.085, BRASS, JADE)
	return s, height


def terrazzo_vault(seed: int = 83):
	"""The vault level: a deeper, redder umber, chips in brass ochre, cream and oxblood, 1 m panels set
	on the diagonal by brass strips, a plain brass stud at each crossing."""
	s = _sheet(seed)
	height = np.full((s.h, s.w), 0.5, np.float32)
	a = s.painted("#5E3D2D", "#6A4634", blotch=0.8, amount=0.08, stroke=0.0)
	b = s.painted("#4E3226", "#5A3A2C", blotch=0.8, amount=0.08, stroke=0.0)
	cheq = (np.floor(s.X / 1.0) + np.floor(s.Y / 1.0)) % 2 == 0
	s.img[:] = np.where(cheq[..., None], a, b)
	_chips(s, 4200, ["#7A5A3C", "#3A261E", "#94754A", "#7E3329"], [5, 4, 3, 1.5], (0.006, 0.016), seed + 1, 0.55)
	_chips(s, 950, ["#BBAA84", "#C4963F", "#A87C38", "#8A3328", "#A5493C", "#33241E", "#3A7C66"], [3, 3, 3, 2.4, 1.2, 2.6, 0.6], (0.016, 0.046), seed + 2, 0.72)
	_polish(s, 0.07)
	_brass_grid(s, height, 1.0, 0.020)
	_studs(s, height, 2.0, 0.07, BRASS, None)
	_studs(s, height, 2.0, 0.07, BRASS, OXBLOOD, offset=1.0)
	return s, height


def concrete(seed: int = 97):
	"""Staff floors: sealed cool-grey concrete in 2 m slabs: trowel sweeps, a fine aggregate speckle,
	saw-cut joints, a paler worn path, a few hairline cracks and old stains."""
	s = _sheet(seed)
	height = np.full((s.h, s.w), 0.5, np.float32)
	s.img[:] = s.painted("#4A4B4C", "#57585A", blotch=1.1, amount=0.10, stroke=0.0)
	# each slab a touch its own tone
	slab = (np.floor(s.X / PANEL_M) * 2 + np.floor(s.Y / PANEL_M)).astype(int) % 4
	tone = np.array([0.05, -0.05, -0.02, 0.04], np.float32)[slab]
	s.shade(tone)
	# trowel sweeps: arcs round a few centres, drawn as soft ripples
	rng = np.random.default_rng(seed + 3)
	for _ in range(5):
		cx, cy = rng.random() * TILE_M, rng.random() * TILE_M
		d = np.hypot(_wrapd(s.X - cx, TILE_M), _wrapd(s.Y - cy, TILE_M))
		d = d + 0.10 * (fbm(s.h, s.w, 6, 6, s._seed(), 2, True) - 0.5)  # a hand's wobble
		ripple = np.sin(d / 0.31 * np.pi * 2 + rng.random() * 6.0) * np.exp(-((d - 0.9) / 0.45) ** 2)
		s.shade(ripple * 0.035)
	# speckle: fine dark and light aggregate
	n = vnoise(s.h, s.w, 300, 300, s._seed(), True)
	s.shade(np.where(n > 0.88, 0.16, np.where(n < 0.10, -0.16, 0.0)))
	# stains (dark, soft) and the worn, paler path down the middle of each slab row
	st = fbm(s.h, s.w, 5, 5, s._seed(), 3, True)
	s.shade(-0.22 * smooth(0.62, 0.80, st))
	wear = fbm(s.h, s.w, 3, 3, s._seed(), 3, True)
	s.shade(0.09 * smooth(0.52, 0.75, wear))
	# hairline cracks: the zero line of a noise field, kept to a few places
	cr = fbm(s.h, s.w, 3, 3, s._seed(), 4, True)
	gate = smooth(0.55, 0.7, fbm(s.h, s.w, 2, 2, s._seed(), 2, True))
	crack = (1 - smooth(0.0, 0.006, np.abs(cr - 0.5))) * gate
	s.shade(-0.5 * crack)
	height -= crack * 0.2
	# saw-cut joints: a dark groove, a lit lip down-right of it
	dx = _wrapd(s.X, PANEL_M)
	dy = _wrapd(s.Y, PANEL_M)
	half = 0.008
	g = np.maximum(1 - smooth(half - s.px * 0.5, half + s.px * 0.7, np.abs(dx)), 1 - smooth(half - s.px * 0.5, half + s.px * 0.7, np.abs(dy)))
	lip = np.maximum((dx > half) & (dx < half + 0.012), (dy < -half) & (dy > -half - 0.012))
	dirt = np.maximum(np.exp(-np.abs(dx) / 0.05), np.exp(-np.abs(dy) / 0.05))
	s.shade(-0.10 * dirt)
	s.shade(0.20 * lip * (1 - g))
	s.blend(g * 0.9, srgb("#1B1E22"))
	height -= g * 0.35
	return s, height


def normal_from_height(height: np.ndarray, metres: float, depth_m: float = 0.004) -> np.ndarray:
	"""An OpenGL-style tangent normal map (RGB 0..1, row 0 at the bottom) from a wrapped height field."""
	h = height * depth_m
	px = metres / height.shape[1]
	dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px)
	dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * px)
	# soften: a 3x3 box, twice
	for _ in range(2):
		dx = (dx + np.roll(dx, 1, 0) + np.roll(dx, -1, 0) + np.roll(dx, 1, 1) + np.roll(dx, -1, 1)) / 5.0
		dy = (dy + np.roll(dy, 1, 0) + np.roll(dy, -1, 0) + np.roll(dy, 1, 1) + np.roll(dy, -1, 1)) / 5.0
	n = np.stack([-dx, -dy, np.ones_like(dx)], -1)
	n /= np.linalg.norm(n, axis=-1, keepdims=True)
	rgba = np.ones((*height.shape, 4), np.float32)
	rgba[..., :3] = n * 0.5 + 0.5
	return rgba


MEDALLION_R = 2.2  # metres: the hall's inlay, in front of the door


def medallion(seed: int = 109) -> Sheet:
	"""The hall's inlay, a 4.4 m roundel set in the terrazzo before the front door: a brass rim, a jade band
	of cream lozenges between brass rings, a pale cream terrazzo field and a sixteen-point compass star
	(brass and oxblood long points, jade short ones, each split light and dark), a brass boss in the middle.
	Outside the rim the sheet is plain umber (the disc's mesh ends at the rim)."""
	size = MEDALLION_R * 2
	s = Sheet(size, seed, 1024, 1024, size)
	X = s.X - MEDALLION_R
	Y = s.Y - MEDALLION_R
	r = np.hypot(X, Y)
	th = np.arctan2(Y, X)
	px = s.px
	R = MEDALLION_R
	s.img[:] = s.painted(UMBER, None, blotch=0.8, amount=0.06, stroke=0.0)

	def ring(r0: float, r1: float) -> np.ndarray:
		return smooth(r0 - px, r0 + px, r) * (1 - smooth(r1 - px, r1 + px, r))

	def brass_ring(r0: float, r1: float) -> None:
		m = ring(r0, r1)
		body = s.painted(srgb(BRASS) * np.array([0.80, 0.74, 0.60]), BRASS, blotch=0.4, amount=0.06, stroke=0.0)
		s.shade(-0.32 * ring(r0 - 0.03, r0) * (Y - X > 0) - 0.32 * ring(r1, r1 + 0.03) * (Y - X < 0))
		s.blend(m, body)
		v = (r - r0) / (r1 - r0)
		lit = np.cos(th - np.pi * 0.75)  # the light from the top left
		s.shade(m * (0.45 * np.exp(-((v - 0.5 - 0.3 * lit) / 0.16) ** 2) - 0.12))

	# the cream field, with its own chips
	field = ring(0.0, 1.62)
	s.blend(field, s.painted("#CDBE98", "#DCCFAC", blotch=0.6, amount=0.06, stroke=0.0))
	_chips(s, 900, ["#EFE4C4", "#A8966E", "#8E7C5C", JADE, "#B9853A"], [4, 4, 2, 1, 1], (0.010, 0.030), seed + 1, 0.9, field)
	# the jade band and its lozenges
	band = ring(1.66, 2.02)
	s.blend(band, s.painted(JADE, "#3C9173", blotch=0.5, amount=0.07, stroke=0.0))
	_chips(s, 500, ["#1D5345", "#58B08E", "#24604F"], [3, 2, 3], (0.008, 0.022), seed + 2, 0.8, band)
	n_loz = 24
	seg = np.mod(th / (2 * np.pi) * n_loz, 1.0) - 0.5
	d = np.abs(seg) / 0.30 + np.abs(r - 1.84) / 0.13
	loz = (1 - smooth(1.0 - 0.06, 1.0 + 0.06, d)) * band
	s.blend(loz, s.painted(CREAM, None, blotch=0.3, amount=0.05, stroke=0.0))
	s.shade(0.25 * loz * (d > 0.7) * (np.cos(th - np.pi * 0.75) * np.sign(r - 1.84) > 0) - 0.2 * loz * (d > 0.7) * (np.cos(th - np.pi * 0.75) * np.sign(r - 1.84) <= 0))
	brass_ring(1.61, 1.67)
	brass_ring(2.01, R - 0.01)
	# the star: 4 long cardinal points, 4 diagonal, 8 short between
	def point(angle: float, length: float, half_w: float, light, dark, r_in: float = 0.0) -> None:
		along = X * np.cos(angle) + Y * np.sin(angle)
		lat = -X * np.sin(angle) + Y * np.cos(angle)
		w = half_w * (1 - (along - r_in) / (length - r_in))
		edge = w - np.abs(lat)
		inside = smooth(-px, px, edge) * (along > r_in * 0.0) * (along < length)
		s.shade(-0.30 * smooth(0.035, 0.0, -edge) * (edge < 0) * (along > 0.2) * (along < length) * (1 - field * 0 ))
		col = np.where((lat > 0)[..., None], s.painted(light, None, blotch=0.3, amount=0.05, stroke=0.0), s.painted(dark, None, blotch=0.3, amount=0.05, stroke=0.0))
		s.blend(inside, col)
		s.blend(inside * (np.abs(lat) < px * 1.2) * 0.7, srgb("#2A241F"))  # the ridge line

	for i in range(8):
		point(np.pi / 8 + i * np.pi / 4, 0.92, 0.17, "#3C9173", "#1D5345")
	for i in range(4):
		point(np.pi / 4 + i * np.pi / 2, 1.22, 0.26, "#B5483A", "#6E2019")
	for i in range(4):
		point(i * np.pi / 2, 1.56, 0.30, "#F0C766", "#A87722")
	# the boss
	brass_ring(0.0, 0.22)
	s.blend(ring(0.0, 0.11), s.painted(JADE, "#3C9173", blotch=0.2, amount=0.05, stroke=0.0))
	s.shade(0.4 * ring(0.0, 0.11) * np.exp(-(np.hypot(X + 0.035, Y - 0.035) / 0.035) ** 2))
	return s


SHEETS = {
	"hs_floor_terrazzo": terrazzo,
	"hs_floor_concrete": concrete,
	"hs_floor_terrazzo_vault": terrazzo_vault,
}
