"""The painted sheets of High Street's old wine cellar and forgotten coal mine (#823's
art pass), drawn with hs_paint (see there for the method). build_hs_cellar_mine.py
saves them under assets/textures/high_street/.

| Sheet | Where | What |
|---|---|---|
| hs_wall_cellar | CEL's walls (HSWalls "cellar") | old handmade brick over a stone plinth: flaking limewash, lime bloom, rising damp, soot under the joists |
| hs_wall_mine | MIN's and TUN's walls (HSWalls "mine", "tunnel") | bedded shale with a thick coal seam at knee height and a thin one overhead, pick marks, ironstone stains |
| hs_floor_flagstone | CEL's floor (HSSurfaces) | worn flagstones, dark joints, damp and coal dust |
| hs_floor_coal | MIN's and TUN's floor | trodden coal dirt over rock, slack and small coal |
| hs_ceiling_cellar | CEL's ceiling | old floorboards seen from under, between the joists |
| hs_ceiling_mine | MIN's and TUN's roof | fractured shale, a coal patch, pick scars |
| hs_cellar_decals | cobwebs, dust, scrapes, stains (alpha) | 4 x 2 cells, see DECALS |

The wall sheets are elevations (4 m along, 3.5 m up: the tunnel's 1.3 m crawl
shows the foot of the mine's sheet, scree and the thick seam). The floors and
ceilings are plans, 4 m x 4 m, wrapping both ways, with a height field for a
normal map. Nothing here is lettering: no text on any sheet.
"""
import numpy as np

from hs_paint import Sheet, fbm, smooth, srgb, vnoise

H_IN = 3.5
TILE_M = 4.0

BRICK = "#74402C"
BRICK_ALT = "#935536"
MORTAR = "#4B4239"
LIMEWASH = "#B9AE94"
PLINTH = "#5A534B"
SHALE = "#3F3A35"
SHALE_ALT = "#514A42"
COAL = "#111113"
COAL_ALT = "#1F1F24"
IRONSTONE = "#7A4526"
FLAG = "#5E584D"
FLAG_ALT = "#746C5D"

# The decal sheet's cells (4 across, 2 up; cell 0 is bottom left).
DECALS = ["web_corner", "web_sheet", "coal_dust", "scrapes", "stain", "coal_scatter", "glass_shards", "damp"]
DECAL_COLS = 4
DECAL_ROWS = 2


def _wrapd(a: np.ndarray, period: float) -> np.ndarray:
	return np.mod(a + period / 2.0, period) - period / 2.0


def _old_bricks(s: Sheet, y0: float, y1: float, bw: float, bh: float, seed: int) -> np.ndarray:
	"""Handmade bricks in running bond: every one its own tone, rounded arrises, a few burnt dark, a few
	spalled away. Returns each pixel's distance to its brick's edge (m)."""
	m = s.band(y0, y1)
	row = np.floor((s.Y - y0) / bh).astype(int)
	xo = s.X + (row % 2) * bw / 2.0 + (row % 3) * 0.013
	cols = max(1, round(s.lm / bw))
	col = np.floor(xo / bw).astype(int) % cols
	rng = np.random.default_rng(seed)
	tone = rng.random((512, 64)).astype(np.float32)[row % 512, col % 64]
	kind = rng.random((512, 64)).astype(np.float32)[row % 512, col % 64]
	field = s.painted(BRICK, BRICK_ALT, blotch=0.5, amount=0.07, stroke=0.05)
	field = field * (1 + (tone[..., None] - 0.5) * 0.42)
	burnt = (kind > 0.90)[..., None]
	field = np.where(burnt, field * np.array([0.55, 0.52, 0.62], np.float32), field)  # clinker: dark, a little blue
	pale = ((kind > 0.80) & (kind <= 0.90))[..., None]
	field = np.where(pale, field * np.array([1.18, 1.12, 0.98], np.float32), field)
	s.fill(m, np.clip(field, 0, 1))
	fx = np.mod(xo, bw)
	fy = np.mod(s.Y - y0, bh)
	edge = np.minimum(np.minimum(fx, bw - fx), np.minimum(fy, bh - fy))
	joint = 0.012
	# a worn, rounded arris: lit along the top, dark along the foot
	lit = np.where(bh - fy < joint * 2.6, 0.26, np.where(fy < joint * 2.6, -0.34, 0.0)) * (edge >= joint / 2)
	s.shade(np.where(m, lit, 0.0))
	s.shade(np.where(m & (fx < joint * 2.0) & (edge >= joint / 2), 0.10, 0.0))
	# a spalled face: the brick's front gone, a shadowed hollow with a lit lower lip
	gone = (kind < 0.045) & m & (edge >= joint / 2)
	s.shade(np.where(gone, -0.55 + 0.5 * smooth(bh * 0.55, bh * 0.1, fy), 0.0))
	s.blend(((edge < joint / 2) & m).astype(np.float32), srgb(MORTAR))
	# mortar washed out of some joints: darker, deeper
	deep = fbm(s.h, s.w, 9, 10, s._seed(), 2)
	s.shade(np.where((edge < joint / 2) & m, -0.5 * smooth(0.5, 0.7, deep), 0.0))
	return edge


def wall_cellar(seed: int = 131) -> Sheet:
	"""The wine cellar's wall: old brick over a rough stone plinth, patches of flaking limewash, white lime
	bloom, damp rising from the flags, soot under the joists."""
	s = Sheet(H_IN, seed)
	_old_bricks(s, 0.32, 3.5, 0.25, (3.5 - 0.32) / 40.0, seed + 1)
	# the plinth: three rough stones to the metre... no: long squared stones, two courses
	m = s.band(0.0, 0.32)
	row = np.floor(s.Y / 0.16).astype(int)
	xo = s.X + (row % 2) * 0.33
	bw = 0.5
	col = np.floor(xo / bw).astype(int) % 8
	tone = np.random.default_rng(seed + 2).random((4, 8)).astype(np.float32)[row % 4, col]
	stone = s.painted(PLINTH, "#6E665B", blotch=0.3, amount=0.08, stroke=0.03) * (1 + (tone[..., None] - 0.5) * 0.26)
	s.fill(m, np.clip(stone, 0, 1))
	fx = np.mod(xo, bw)
	fy = np.mod(s.Y, 0.16)
	e = np.minimum(np.minimum(fx, bw - fx), np.minimum(fy, 0.16 - fy))
	s.shade(np.where(m & (e < 0.022) & (e >= 0.007), np.where(0.16 - fy == e, 0.3, np.where(fy == e, -0.4, 0.0)), 0.0))
	s.blend((m & (e < 0.007)).astype(np.float32), srgb("#2C2723"))
	s.line_y(0.325, 0.014, 0.26)
	s.shadow_above(0.32, 0.05, 0.26)
	# flaking limewash: big ragged patches, mostly high on the wall, the brick ghosting through
	wash = fbm(s.h, s.w, 5, 6, s._seed(), 4)
	flake = fbm(s.h, s.w, 40, 46, s._seed(), 2)
	keep = smooth(0.61, 0.69, wash + (flake - 0.5) * 0.22) * smooth(0.5, 1.5, s.Y) * (s.Y > 0.33)
	s.blend(keep * 0.4, s.painted(LIMEWASH, "#CFC6AE", blotch=0.4, amount=0.06, stroke=0.05, along="y"))
	edge_shadow = smooth(0.55, 0.61, wash + (flake - 0.5) * 0.22) * (1 - smooth(0.61, 0.67, wash + (flake - 0.5) * 0.22))
	s.shade(-0.18 * edge_shadow * (s.Y > 0.4))
	# lime bloom: white salts weeping down from a few courses
	bloom = fbm(s.h, s.w, 4, 22, s._seed(), 3)
	s.shade(0.16 * smooth(0.60, 0.80, bloom) * smooth(0.3, 0.9, s.Y) * smooth(2.6, 1.4, s.Y))
	# rising damp: dark, a green tinge at the foot; old drips
	damp = fbm(s.h, s.w, 3, 7, s._seed(), 3)
	rise = smooth(1.15 + 0.5 * (damp - 0.5), 0.1, s.Y)
	s.shade(-0.40 * rise)
	green = (smooth(0.55, 0.75, fbm(s.h, s.w, 8, 12, s._seed(), 3)) * smooth(0.75, 0.2, s.Y))[..., None]
	s.img = s.img * (1 - green * 0.45) + s.img * np.array([0.72, 1.04, 0.70], np.float32) * green * 0.45
	drip = fbm(s.h, s.w, 2, 60, s._seed(), 2)
	s.shade(-0.20 * smooth(0.66, 0.85, drip) * smooth(3.4, 1.0, s.Y))
	# soot and cobweb grey under the joists
	s.shade(-0.42 * smooth(2.75, 3.5, s.Y))
	s.shade(-0.5 * smooth(0.10, 0.0, s.Y))
	return s


def wall_mine(seed: int = 149) -> Sheet:
	"""The workings' wall: bedded shale, a thick coal seam from shin to waist (the tunnel's crawl shows it),
	a thin one overhead, pick marks, ironstone stains, scree at the foot."""
	s = Sheet(H_IN, seed)
	wave = 0.07 * np.sin(s.X * np.pi * 2 / 4.0 + 0.7) + 0.045 * np.sin(s.X * np.pi * 2 / 2.0 + 2.1)
	warp = (fbm(s.h, s.w, 5, 8, s._seed(), 3) - 0.5) * 0.16
	yb = s.Y + wave + warp  # the beds' own height
	s.img[:] = s.painted(SHALE, SHALE_ALT, blotch=0.5, amount=0.10, stroke=0.07)
	# beds of uneven thickness: each a tone, split by dark partings, some thick and blocky, some thin and shaly
	thick = fbm(s.h, s.w, 3, 2, s._seed(), 2)
	bed = yb / 0.2 + 2.2 * thick
	bi = np.floor(bed).astype(int)
	tone = np.random.default_rng(seed + 1).random(96).astype(np.float32)[bi % 96]
	s.shade((tone - 0.5) * 0.30)
	fb = bed - bi
	s.shade(-0.34 * (1 - smooth(0.0, 0.07, fb)))
	s.shade(0.08 * (1 - smooth(0.0, 0.05, 1 - fb)) * (tone > 0.5))
	# thin laminations inside the darker beds
	lam = np.sin(bed * np.pi * 2 * 5.0 + 4.0 * fbm(s.h, s.w, 6, 5, s._seed(), 2))
	s.shade(-0.07 * smooth(0.3, 0.9, lam) * (tone < 0.5))
	# a few joints: near-vertical cracks that cross a bed or two and stop
	jx = s.X + np.random.default_rng(seed + 2).random(96).astype(np.float32)[bi % 96] * 1.3 + 0.10 * (fbm(s.h, s.w, 9, 4, s._seed(), 3) - 0.5)
	jd = np.abs(_wrapd(jx, 1.0))
	gate = np.random.default_rng(seed + 3).random((96, 4)).astype(np.float32)[bi % 96, np.floor(jx).astype(int) % 4]
	crack = (1 - smooth(0.003, 0.010, jd)) * (gate > 0.5)
	s.shade(-0.42 * crack)
	s.shade(0.08 * (1 - smooth(0.0, 0.016, np.abs(jd - 0.02))) * (gate > 0.5))
	# the seams: black, bright-banded, glinting
	for y0, y1, k in ((0.34, 1.06, 1.0), (2.36, 2.58, 0.9)):
		t0 = 0.035 * (fbm(s.h, s.w, 2, 9, s._seed(), 2) - 0.5)
		inside = smooth(y0 - 0.012, y0 + 0.012, yb + t0) * (1 - smooth(y1 - 0.012, y1 + 0.012, yb - t0))
		coal = s.painted(COAL, COAL_ALT, blotch=0.25, amount=0.10, stroke=0.10)
		band = fbm(s.h, s.w, 26, 3, s._seed(), 3)
		coal = coal * (1 + 0.9 * smooth(0.55, 0.75, band)[..., None])  # bright coal in streaks along the bed
		facet = np.round(fbm(s.h, s.w, 16, 20, s._seed(), 2) * 4.0) / 4.0
		coal = coal * (0.7 + 0.7 * facet[..., None])
		s.blend(inside * k, np.clip(coal, 0, 1))
		cleat = fbm(s.h, s.w, 5, 34, s._seed(), 2)
		s.shade(-0.4 * inside * (1 - smooth(0.0, 0.035, np.abs(cleat - 0.5))))
		glint = (vnoise(s.h, s.w, 330, 380, s._seed()) > 0.965) & (facet > 0.4)
		s.shade(0.45 * inside * glint)
		# the seam's shadowed top (the rock overhangs it) and its lit foot
		s.shade(-0.4 * inside * smooth(y1 - 0.14, y1, yb) + 0.14 * np.exp(-np.abs(yb + t0 - y0 + 0.012) / 0.012) * (1 - inside))
	# pick marks: short bright diagonal scars, in a few clusters on the rock
	rng = np.random.default_rng(seed + 5)
	for _ in range(9):
		gx, gy = rng.random() * 4.0, 1.25 + rng.random() * 1.9
		for _ in range(7):
			cx, cy = gx + (rng.random() - 0.5) * 0.5, gy + (rng.random() - 0.5) * 0.4
			a = -1.0 + rng.random() * 0.3
			ln = 0.025 + rng.random() * 0.035
			dx = _wrapd(s.X - cx, 4.0)
			dy = s.Y - cy
			along = dx * np.cos(a) + dy * np.sin(a)
			across = -dx * np.sin(a) + dy * np.cos(a)
			body = (np.abs(along) < ln)
			s.shade(0.13 * body * (1 - smooth(0.002, 0.006, np.abs(across))) - 0.2 * body * (1 - smooth(0.002, 0.006, np.abs(across + 0.006))))
	# ironstone: rusty weeps under a couple of beds
	rust = smooth(0.62, 0.8, fbm(s.h, s.w, 3, 9, s._seed(), 3)) * smooth(0.6, 0.85, fbm(s.h, s.w, 1, 40, s._seed(), 2))
	rcol = srgb(IRONSTONE)[None, None, :]
	s.img = s.img * (1 - 0.5 * rust[..., None]) + rcol * 0.5 * rust[..., None]
	# scree and slack at the foot; dark overhead
	foot = smooth(0.30 + 0.12 * (fbm(s.h, s.w, 2, 14, s._seed(), 3) - 0.5), 0.02, s.Y)
	s.blend(foot * 0.85, s.painted("#1C1B1B", "#2C2A28", blotch=0.12, amount=0.12, stroke=0.0))
	lump = vnoise(s.h, s.w, 90, 110, s._seed())
	s.shade(foot * np.where(lump > 0.78, 0.22, np.where(lump < 0.2, -0.3, 0.0)))
	s.shade(-0.34 * smooth(2.7, 3.5, s.Y))
	return s


def _plan(seed: int) -> Sheet:
	return Sheet(TILE_M, seed, 1024, 1024, TILE_M, wrap_y=True)


def floor_flagstone(seed: int = 157):
	"""The cellar's floor: worn flagstones in half-metre courses of random lengths, dark open joints, a
	cracked flag or two, damp patches and coal dust trodden in."""
	s = _plan(seed)
	height = np.full((s.h, s.w), 0.5, np.float32)
	rng = np.random.default_rng(seed + 1)
	course = 0.5
	rows = int(TILE_M / course)
	field = s.painted(FLAG, FLAG_ALT, blotch=0.5, amount=0.08, stroke=0.0)
	out = np.zeros_like(field)
	edge = np.zeros((s.h, s.w), np.float32)
	fxn = np.zeros((s.h, s.w), np.float32)
	fyn = np.zeros((s.h, s.w), np.float32)
	tone = np.zeros((s.h, s.w), np.float32)
	ri = np.floor(s.Y / course).astype(int) % rows
	fy = np.mod(s.Y, course)
	for r in range(rows):
		cuts = [0.0]
		while cuts[-1] < TILE_M - 1.3:
			cuts.append(cuts[-1] + 0.55 + rng.random() * 0.55)
		cuts.append(TILE_M)
		shift = rng.random() * TILE_M
		cuts = np.array(cuts, np.float32)
		tones = rng.random(len(cuts)).astype(np.float32)
		m = ri == r
		x = np.mod(s.X + shift, TILE_M)
		i = np.clip(np.searchsorted(cuts, x, side="right") - 1, 0, len(cuts) - 2)
		left = cuts[i]
		right = cuts[i + 1]
		e = np.minimum(np.minimum(x - left, right - x), np.minimum(fy, course - fy))
		edge = np.where(m, e, edge)
		fxn = np.where(m, (x - left) / (right - left), fxn)
		fyn = np.where(m, fy / course, fyn)
		tone = np.where(m, tones[i], tone)
	out = field * (1 + (tone[..., None] - 0.5) * 0.30)
	s.img[:] = np.clip(out, 0, 1)
	# each flag dished by a century of feet: paler in the middle
	dish = np.clip(1 - ((fxn - 0.5) ** 2 + (fyn - 0.5) ** 2) * 3.2, 0, 1)
	s.shade(0.10 * dish - 0.06)
	# the arris: lit up-left, dark down-right (the light is painted from the top left)
	joint = 0.014
	near = (edge < 0.035) & (edge >= joint)
	lit = np.where(fyn > 0.5, 1.0, -1.0) * (np.minimum(fyn, 1 - fyn) * course < 0.035) + np.where(fxn < 0.5, 0.5, -0.5) * 0
	s.shade(np.where(near, lit * 0.22, 0.0))
	jm = 1 - smooth(joint * 0.6, joint * 1.2, edge)
	s.blend(jm, srgb("#211E1B"))
	height -= jm * 0.45
	height += (dish - 0.5) * 0.10 * (1 - jm)
	# cracks across a few flags
	cr = fbm(s.h, s.w, 4, 4, s._seed(), 4, True)
	gate = smooth(0.58, 0.72, fbm(s.h, s.w, 2, 2, s._seed(), 2, True))
	crack = (1 - smooth(0.0, 0.007, np.abs(cr - 0.5))) * gate * (1 - jm)
	s.shade(-0.5 * crack)
	height -= crack * 0.25
	# pitting, damp and coal dust
	pit = vnoise(s.h, s.w, 260, 260, s._seed(), True)
	s.shade(np.where(pit > 0.9, 0.10, np.where(pit < 0.08, -0.2, 0.0)))
	damp = fbm(s.h, s.w, 4, 4, s._seed(), 3, True)
	s.shade(-0.26 * smooth(0.58, 0.78, damp))
	dust = fbm(s.h, s.w, 6, 6, s._seed(), 3, True)
	s.blend(0.30 * smooth(0.55, 0.8, dust), srgb("#151414"))
	return s, height


def floor_coal(seed: int = 163):
	"""The workings' floor: trodden coal dirt and slack over rock, small coal pressed in, a paler dusty crust
	where nobody has stepped since 1931."""
	s = _plan(seed)
	height = np.full((s.h, s.w), 0.5, np.float32)
	s.img[:] = s.painted("#262321", "#35302B", blotch=0.7, amount=0.12, stroke=0.0)
	big = fbm(s.h, s.w, 5, 5, s._seed(), 4, True)
	s.shade((big - 0.5) * 0.30)
	height += (big - 0.5) * 0.5
	# bedrock showing through in worn patches
	rib = smooth(0.60, 0.74, fbm(s.h, s.w, 5, 5, s._seed(), 4, True))
	s.blend(rib * 0.45, s.painted("#3F3A35", "#4D463F", blotch=0.3, amount=0.08, stroke=0.0))
	height += rib * 0.25
	# small coal: angular dark lumps with a glint on the up-left face
	rng = np.random.default_rng(seed + 2)
	px = s.px
	for _ in range(520):
		cx, cy = rng.random() * TILE_M, rng.random() * TILE_M
		r = 0.012 + 0.04 * rng.random() ** 2.2
		n = int(np.ceil(r * 1.6 / px)) + 2
		ix, iy = int(cx / px), int(cy / px)
		xs = np.arange(ix - n, ix + n + 1)
		ys = np.arange(iy - n, iy + n + 1)
		X, Y = np.meshgrid((xs + 0.5) * px - cx, (ys + 0.5) * px - cy)
		k = rng.integers(4, 7)
		a0 = rng.random() * np.pi * 2
		d = np.full(X.shape, 1e9, np.float32)
		lit = np.zeros(X.shape, np.float32)
		for j in range(k):
			a = a0 + j * np.pi * 2 / k + (rng.random() - 0.5) * 0.8
			rr = r * (0.6 + 0.5 * rng.random())
			nx, ny = np.cos(a), np.sin(a)
			dj = rr - (X * nx + Y * ny)
			lit = np.where(dj < d, -nx * 0.7 + ny * 0.7, lit)
			d = np.minimum(d, dj)
		cover = smooth(0.0, px * 1.3, d)
		wy, wx = ys % s.h, xs % s.w
		tone = 0.05 + 0.05 * rng.random()
		col = np.clip(np.array([tone, tone, tone * 1.1], np.float32)[None, None, :] * (1 + 2.2 * np.clip(lit, 0, 1)[..., None]), 0, 1)
		patch = s.img[np.ix_(wy, wx)]
		# a contact shadow down-right first
		sh = smooth(-px * 5, 0.0, d) * (1 - cover) * 0.35
		patch = patch * (1 - sh[..., None])
		s.img[np.ix_(wy, wx)] = patch * (1 - cover[..., None]) + col * cover[..., None]
		height[np.ix_(wy, wx)] += cover * 0.3
	# the dusty crust, and fine slack
	crust = fbm(s.h, s.w, 7, 7, s._seed(), 3, True)
	s.shade(0.12 * smooth(0.55, 0.78, crust))
	fine = vnoise(s.h, s.w, 300, 300, s._seed(), True)
	s.shade(np.where(fine > 0.9, 0.10, np.where(fine < 0.12, -0.2, 0.0)))
	height += (fine - 0.5) * 0.08
	return s, np.clip(height, 0, 1)


def ceiling_cellar(seed: int = 167):
	"""The cellar's ceiling: the café floor's old boards from underneath, running across the joists: wide
	planks, black gaps, nail heads in rows, water stains, grey cobweb dust."""
	s = _plan(seed)
	height = np.full((s.h, s.w), 0.5, np.float32)
	plank = 0.2
	rows = int(TILE_M / plank)
	ri = np.floor(s.Y / plank).astype(int) % rows
	rng = np.random.default_rng(seed + 1)
	tone = rng.random(rows).astype(np.float32)[ri]
	s.img[:] = s.painted("#3B2C1F", "#4C3A29", blotch=0.6, amount=0.08, stroke=0.0)
	grain = fbm(s.h, s.w, 130, 5, s._seed(), 3, True)
	s.shade((grain - 0.5) * 0.30 + (tone - 0.5) * 0.30)
	fy = np.mod(s.Y, plank)
	gap = 1 - smooth(0.004, 0.009, np.minimum(fy, plank - fy))
	# butt joints: one or two a plank, at its own place
	off = rng.random(rows).astype(np.float32)[ri] * TILE_M
	bx = np.abs(_wrapd(s.X - off, 2.0 + 0.0 * tone))
	butt = 1 - smooth(0.003, 0.007, bx)
	g = np.maximum(gap, butt)
	s.shade(np.where((fy > 0.009) & (fy < 0.022), -0.2, 0.0))
	s.blend(g, srgb("#0C0A08"))
	height -= g * 0.5
	# nails where the joists are (every 1.2 m: HSCellarArt's joists), two a plank
	nx = np.abs(_wrapd(s.X - 0.6, 1.2))
	ny = np.minimum(np.abs(fy - 0.05), np.abs(fy - 0.15))
	nail = 1 - smooth(0.006, 0.011, np.hypot(nx, ny))
	s.blend(nail * 0.9, srgb("#17120E"))
	s.shade(0.25 * (1 - smooth(0.003, 0.006, np.hypot(nx + 0.004, ny - 0.004))))
	stain = fbm(s.h, s.w, 4, 4, s._seed(), 3, True)
	s.shade(-0.3 * smooth(0.58, 0.78, stain))
	dust = fbm(s.h, s.w, 9, 9, s._seed(), 3, True)
	s.blend(0.16 * smooth(0.5, 0.8, dust), srgb("#8C877E"))
	return s, height


def _voronoi(s: Sheet, count: int, seed: int) -> tuple:
	"""Wrapped Voronoi cells over a plan sheet: (cell id, distance to the cell's edge in metres)."""
	rng = np.random.default_rng(seed)
	pts = rng.random((count, 2)) * TILE_M
	d1 = np.full((s.h, s.w), 1e9, np.float32)
	d2 = np.full((s.h, s.w), 1e9, np.float32)
	ident = np.zeros((s.h, s.w), np.int32)
	for i, (px, py) in enumerate(pts):
		d = np.hypot(_wrapd(s.X - px, TILE_M), _wrapd(s.Y - py, TILE_M) * 1.5).astype(np.float32)
		closer = d < d1
		d2 = np.where(closer, d1, np.minimum(d2, d))
		ident = np.where(closer, i, ident)
		d1 = np.where(closer, d, d1)
	return ident, (d2 - d1) / 2.0


def ceiling_mine(seed: int = 173):
	"""The workings' roof: shale broken into angular plates along its bedding, some dropped a little (a
	shadowed step), a coal patch, soot."""
	s = _plan(seed)
	height = np.full((s.h, s.w), 0.5, np.float32)
	s.img[:] = s.painted("#312D2A", "#433D37", blotch=0.6, amount=0.10, stroke=0.06)
	ident, edge = _voronoi(s, 46, seed + 1)
	rng = np.random.default_rng(seed + 2)
	tone = rng.random(64).astype(np.float32)[ident % 64]
	drop = rng.random(64).astype(np.float32)[(ident * 7 + 3) % 64]
	s.shade((tone - 0.5) * 0.34)
	height += (drop - 0.5) * 0.5
	wob = 0.012 * (fbm(s.h, s.w, 30, 30, s._seed(), 2, True) - 0.5)
	crack = 1 - smooth(0.006, 0.02, edge + wob)
	s.shade(-0.55 * crack)
	lip = (1 - smooth(0.02, 0.07, edge + wob)) * (1 - crack)
	s.shade(lip * (drop - 0.45) * 0.5)
	height -= crack * 0.35
	coal = smooth(0.60, 0.68, fbm(s.h, s.w, 3, 3, s._seed(), 3, True))
	s.blend(coal * 0.85, s.painted(COAL, COAL_ALT, blotch=0.2, amount=0.1, stroke=0.1))
	glint = (vnoise(s.h, s.w, 300, 300, s._seed(), True) > 0.96)
	s.shade(0.4 * coal * glint)
	rust = smooth(0.68, 0.84, fbm(s.h, s.w, 4, 4, s._seed(), 3, True))
	s.img = s.img * (1 - 0.25 * rust[..., None]) + srgb(IRONSTONE)[None, None, :] * 0.25 * rust[..., None]
	grit = vnoise(s.h, s.w, 260, 260, s._seed(), True)
	s.shade(np.where(grit > 0.9, 0.08, np.where(grit < 0.1, -0.14, 0.0)))
	return s, np.clip(height, 0, 1)


# --- The decals (RGBA) ------------------------------------------------------------------------------

def _seg(X, Y, a, b) -> np.ndarray:
	"""Distance from every pixel to segment a-b."""
	ax, ay = a
	bx, by = b
	dx, dy = bx - ax, by - ay
	t = np.clip(((X - ax) * dx + (Y - ay) * dy) / max(1e-9, dx * dx + dy * dy), 0, 1)
	return np.hypot(X - (ax + dx * t), Y - (ay + dy * t))


def _thread(alpha, X, Y, pts, w: float, k: float = 1.0) -> None:
	for a, b in zip(pts[:-1], pts[1:]):
		alpha[:] = np.maximum(alpha, k * (1 - smooth(w * 0.4, w, _seg(X, Y, a, b))))


def decals(cell: int = 256, seed: int = 181) -> np.ndarray:
	"""The decal sheet (rows up, RGBA): see DECALS for the cells."""
	w, h = cell * DECAL_COLS, cell * DECAL_ROWS
	out = np.zeros((h, w, 4), np.float32)
	rng = np.random.default_rng(seed)
	g = (np.arange(cell, dtype=np.float32) + 0.5) / cell
	X, Y = np.meshgrid(g, g)

	def put(name: str, rgb, alpha) -> None:
		i = DECALS.index(name)
		c, r = i % DECAL_COLS, i // DECAL_COLS
		# a clear rim, so a cell never bleeds into its neighbour
		rim = smooth(0.0, 0.03, np.minimum(np.minimum(X, 1 - X), np.minimum(Y, 1 - Y)))
		block = out[r * cell:(r + 1) * cell, c * cell:(c + 1) * cell]
		block[..., :3] = rgb if isinstance(rgb, np.ndarray) else np.array(rgb, np.float32)[None, None, :]
		block[..., 3] = np.clip(alpha * rim, 0, 1)

	web_col = np.array([0.80, 0.80, 0.76], np.float32)
	# a corner web: spokes from the top-left corner, sagging rungs between them, a dusty veil
	al = np.zeros((cell, cell), np.float32)
	spokes = [0.02, 0.2, 0.42, 0.62, 0.84, 1.08, 1.3, 1.55]
	for a in spokes:
		ln = 0.72 + 0.25 * rng.random()
		_thread(al, X, Y, [(0.03, 0.97), (0.03 + np.sin(a) * ln, 0.97 - np.cos(a) * ln)], 0.007, 0.8)
	for ring in np.linspace(0.14, 0.9, 9):
		rr = ring + 0.02 * rng.random()
		for a0, a1 in zip(spokes[:-1], spokes[1:]):
			p0 = (0.03 + np.sin(a0) * rr, 0.97 - np.cos(a0) * rr)
			p1 = (0.03 + np.sin(a1) * rr, 0.97 - np.cos(a1) * rr)
			mid = ((p0[0] + p1[0]) / 2 - 0.03 * np.sin((a0 + a1) / 2) * 0.5, (p0[1] + p1[1]) / 2 + 0.03 * np.cos((a0 + a1) / 2) * 0.5)
			if rng.random() > 0.14:
				_thread(al, X, Y, [p0, mid, p1], 0.005, 0.6)
	d = np.hypot(X - 0.03, Y - 0.97)
	veil = 0.24 * smooth(0.95, 0.1, d) * (0.5 + fbm(cell, cell, 5, 5, seed + 3, 3))
	put("web_corner", web_col, np.maximum(al, veil * (d < 0.95)))
	# a hanging web: threads strung from the top edge, torn, with dust clots
	al = np.zeros((cell, cell), np.float32)
	tops = np.linspace(0.05, 0.95, 9)
	ends = []
	for x0 in tops:
		x1 = x0 + (rng.random() - 0.5) * 0.25
		y1 = 0.08 + rng.random() * 0.5
		ends.append((x1, y1))
		_thread(al, X, Y, [(x0, 0.98), ((x0 + x1) / 2 + 0.03, (0.98 + y1) / 2), (x1, y1)], 0.007, 0.75)
	for lvl in np.linspace(0.3, 0.92, 8):
		pts = []
		for x0, (x1, y1) in zip(tops, ends):
			t = (0.98 - lvl) / max(0.05, 0.98 - y1)
			if t <= 1.0:
				pts.append((x0 + (x1 - x0) * t, lvl - 0.02 * rng.random()))
		for p0, p1 in zip(pts[:-1], pts[1:]):
			if rng.random() > 0.2:
				_thread(al, X, Y, [p0, ((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2 - 0.022), p1], 0.005, 0.55)
	veil = 0.26 * smooth(0.25, 0.95, Y) * (0.4 + fbm(cell, cell, 6, 6, seed + 4, 3))
	put("web_sheet", web_col, np.maximum(al, veil))
	# coal dust blown out along v: dense at the foot (v = 0, the gap under the boards), feathering out
	n = fbm(cell, cell, 6, 6, seed + 5, 4)
	streak = fbm(cell, cell, 3, 26, seed + 6, 3)
	body = smooth(1.0, 0.0, Y + (streak - 0.5) * 0.7) * smooth(0.5, 0.25, np.abs(X - 0.5) - 0.12 * (1 - Y))
	speck = (vnoise(cell, cell, 120, 120, seed + 7) > 0.8) * smooth(1.0, 0.3, Y) * 0.6
	put("coal_dust", [0.035, 0.035, 0.04], np.clip(body * (0.55 + 0.7 * n) + speck * smooth(0.48, 0.3, np.abs(X - 0.5)), 0, 0.95))
	# scrape marks: pale parallel arcs where a rack's feet were dragged (along u)
	al = np.zeros((cell, cell), np.float32)
	for y0 in (0.2, 0.26, 0.74, 0.8):
		pts = [(x, y0 + 0.05 * np.sin(x * 2.6 + y0 * 9.0) + 0.012 * rng.random()) for x in np.linspace(0.04, 0.96, 14)]
		_thread(al, X, Y, pts, 0.011, 0.7)
	al *= 0.45 + 0.55 * fbm(cell, cell, 5, 30, seed + 8, 3)
	put("scrapes", [0.64, 0.60, 0.52], al * smooth(0.0, 0.2, X) * smooth(1.0, 0.8, X))
	# a dried spill: a dark pool with a darker tide line and a few splashes
	d = np.hypot((X - 0.5) * 1.15, Y - 0.5) + 0.10 * (fbm(cell, cell, 5, 5, seed + 9, 3) - 0.5)
	pool = 1 - smooth(0.28, 0.31, d)
	tide = 1 - smooth(0.0, 0.02, np.abs(d - 0.295))
	al = np.clip(pool * 0.62 + tide * 0.3, 0, 1)
	for _ in range(9):
		cx, cy, r = 0.5 + (rng.random() - 0.5) * 0.8, 0.5 + (rng.random() - 0.5) * 0.8, 0.012 + 0.02 * rng.random()
		al = np.maximum(al, 0.6 * (1 - smooth(r * 0.7, r, np.hypot(X - cx, Y - cy))))
	put("stain", [0.16, 0.035, 0.05], al)
	# a scatter of slack and coal crumbs
	n = vnoise(cell, cell, 70, 70, seed + 10)
	n2 = fbm(cell, cell, 4, 4, seed + 11, 3)
	dd = np.hypot(X - 0.5, Y - 0.5)
	al = (n > 0.7) * smooth(0.5, 0.2, dd + (n2 - 0.5) * 0.3) * 0.9 + 0.5 * smooth(0.42, 0.1, dd + (n2 - 0.5) * 0.3)
	put("coal_scatter", [0.03, 0.03, 0.035], np.clip(al, 0, 0.95))
	# bottle glass: angular green slivers
	rgb = np.zeros((cell, cell, 3), np.float32)
	rgb[:] = np.array([0.10, 0.30, 0.14], np.float32)
	al = np.zeros((cell, cell), np.float32)
	for _ in range(46):
		cx, cy = 0.5 + (rng.random() - 0.5) * 0.8, 0.5 + (rng.random() - 0.5) * 0.8
		a = rng.random() * np.pi
		ln, wd = 0.02 + 0.05 * rng.random(), 0.006 + 0.014 * rng.random()
		u = (X - cx) * np.cos(a) + (Y - cy) * np.sin(a)
		v = -(X - cx) * np.sin(a) + (Y - cy) * np.cos(a)
		tri = (np.abs(u) < ln) & (np.abs(v) < wd * (1 - np.abs(u) / ln))
		al = np.maximum(al, tri * 0.9)
		rgb[tri] = np.array([0.10, 0.30, 0.14], np.float32) * (0.7 + 1.6 * rng.random())
	put("glass_shards", rgb, al)
	# a damp patch: a soft dark bloom
	d = np.hypot(X - 0.5, Y - 0.5) + 0.16 * (fbm(cell, cell, 4, 4, seed + 12, 3) - 0.5)
	put("damp", [0.03, 0.035, 0.03], 0.5 * smooth(0.42, 0.12, d))
	return out


def decal_uv(name: str, fu: float, fv: float) -> tuple:
	"""A point of cell `name` (fu across, fv up, 0..1) on the decal sheet."""
	i = DECALS.index(name)
	c, r = i % DECAL_COLS, i // DECAL_COLS
	return ((c + fu) / DECAL_COLS, (r + fv) / DECAL_ROWS)


WALLS = {"hs_wall_cellar": wall_cellar, "hs_wall_mine": wall_mine}
PLANS = {"hs_floor_flagstone": floor_flagstone, "hs_floor_coal": floor_coal, "hs_ceiling_cellar": ceiling_cellar,
	"hs_ceiling_mine": ceiling_mine}
