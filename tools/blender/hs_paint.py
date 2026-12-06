"""A small hand-painted-look texture painter for the High Street kits (#684, #690),
used by build_hs_walls.py and build_hs_signage.py inside Blender's Python (numpy
ships with Blender). No photographs, no noise maps passed off as detail: flat
palette colours broken into soft painted blotches and brush strokes, bevels and
contact shadows painted in (a warm light from the top left, cool shadows), and
patterns drawn from distance fields.

A Sheet is a wall's elevation: x runs along the wall (TEX_M metres per repeat,
tileable), y up it (row 0 is the floor). Everything is addressed in metres, so a
band painted at 0.98..1.08 m lines up with the moulding modelled there.
"""
import numpy as np

TEX_M = 4.0  # metres of wall per texture repeat

WARM = np.array([1.0, 0.95, 0.82], np.float32)  # a highlight leans warm
COOL = np.array([0.42, 0.46, 0.62], np.float32)  # a shadow leans cool (multiplied in)


def srgb(hex_or_rgb) -> np.ndarray:
	if isinstance(hex_or_rgb, str):
		s = hex_or_rgb.lstrip("#")
		return np.array([int(s[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)
	return np.array(hex_or_rgb, np.float32)


def vnoise(h: int, w: int, cy: int, cx: int, seed: int, wrap_y: bool = False) -> np.ndarray:
	"""Smooth value noise, cy x cx cells over the sheet, tileable along x (and y if wrap_y)."""
	cy = max(1, int(cy))
	cx = max(1, int(cx))
	g = np.random.default_rng(seed).random((cy + 1, cx)).astype(np.float32)
	if wrap_y:
		g[cy] = g[0]
	ys = np.arange(h, dtype=np.float32) * cy / h
	xs = np.arange(w, dtype=np.float32) * cx / w
	y0 = np.floor(ys).astype(int)
	x0 = np.floor(xs).astype(int)
	fy = ys - y0
	fx = xs - x0
	fy = fy * fy * (3 - 2 * fy)
	fx = fx * fx * (3 - 2 * fx)
	x1 = (x0 + 1) % cx
	y1 = np.minimum(y0 + 1, cy)
	a = g[y0][:, x0]
	b = g[y0][:, x1]
	c = g[y1][:, x0]
	d = g[y1][:, x1]
	top = a * (1 - fx) + b * fx
	bot = c * (1 - fx) + d * fx
	return top * (1 - fy)[:, None] + bot * fy[:, None]


def fbm(h: int, w: int, cy: int, cx: int, seed: int, octaves: int = 4, wrap_y: bool = False) -> np.ndarray:
	out = np.zeros((h, w), np.float32)
	amp = 1.0
	total = 0.0
	for o in range(octaves):
		out += amp * vnoise(h, w, cy * 2 ** o, cx * 2 ** o, seed + o * 101, wrap_y)
		total += amp
		amp *= 0.5
	return out / total


def smooth(e0: float, e1: float, x: np.ndarray) -> np.ndarray:
	t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3 - 2 * t)


class Sheet:
	"""One painted elevation, height_m tall and TEX_M long."""

	def __init__(self, height_m: float, seed: int, w: int = 1024, h: int = 1024, length_m: float = TEX_M, wrap_y: bool = False) -> None:
		self.hm = height_m
		self.lm = length_m
		self.w = w
		self.h = h
		self.seed = seed
		self.wrap_y = wrap_y
		self.img = np.zeros((h, w, 3), np.float32)
		self.glow = np.zeros((h, w, 3), np.float32)
		xs = (np.arange(w, dtype=np.float32) + 0.5) / w * length_m
		ys = (np.arange(h, dtype=np.float32) + 0.5) / h * height_m
		self.X, self.Y = np.meshgrid(xs, ys)
		self.px = length_m / w  # metres per pixel along x
		self._n = 0

	def _seed(self) -> int:
		self._n += 1
		return self.seed * 1000 + self._n * 17

	def cells(self, size_m: float) -> tuple:
		"""Noise cells (cy, cx) for blotches about size_m across."""
		return max(1, round(self.hm / size_m)), max(1, round(self.lm / size_m))

	def band(self, y0: float, y1: float) -> np.ndarray:
		return (self.Y >= y0) & (self.Y < y1)

	def painted(self, base, alt=None, blotch: float = 0.7, amount: float = 0.10, stroke: float = 0.06, along: str = "x") -> np.ndarray:
		"""A hand-painted field of `base`: soft blotches toward `alt` (default a lighter, warmer base), in a few
		flat steps as a brush leaves them, with faint strokes along `along`."""
		base = srgb(base)
		alt = srgb(alt) if alt is not None else np.clip(base * 1.16 + np.array([0.02, 0.02, 0.0]), 0, 1)
		cy, cx = self.cells(blotch)
		n = fbm(self.h, self.w, cy, cx, self._seed(), 3, self.wrap_y)
		n = (n - n.min()) / max(1e-6, n.max() - n.min())
		steps = np.round(n * 4.0) / 4.0
		n = 0.45 * n + 0.55 * steps
		# a second, smaller family of dabs
		cy2, cx2 = self.cells(blotch * 0.3)
		dabs = fbm(self.h, self.w, cy2, cx2, self._seed(), 2, self.wrap_y)
		n = np.clip(n + (dabs - 0.5) * 0.35, 0, 1)
		out = base[None, None, :] * (1 - n[..., None]) + alt[None, None, :] * n[..., None]
		if stroke > 0:
			sy, sx = self.cells(0.035)
			if along == "x":
				s = fbm(self.h, self.w, sy, max(1, round(self.lm / 0.9)), self._seed(), 2, self.wrap_y)
			else:
				s = fbm(self.h, self.w, max(1, round(self.hm / 0.9)), sx, self._seed(), 2, self.wrap_y)
			out = out * (1 + stroke * (s[..., None] - 0.5) * 2)
		out = out * (1 + amount * (fbm(self.h, self.w, *self.cells(blotch * 2.2), self._seed(), 2, self.wrap_y)[..., None] - 0.5) * 2)
		return np.clip(out, 0, 1)

	def fill(self, mask: np.ndarray, colour) -> None:
		if isinstance(colour, np.ndarray) and colour.ndim == 3:
			self.img[mask] = colour[mask]
		else:
			self.img[mask] = srgb(colour)

	def blend(self, mask_f: np.ndarray, colour) -> None:
		"""Lays `colour` over the sheet with a soft (0..1) mask."""
		c = colour if isinstance(colour, np.ndarray) and colour.ndim == 3 else srgb(colour)[None, None, :]
		m = np.clip(mask_f, 0, 1)[..., None]
		self.img = self.img * (1 - m) + c * m

	def shade(self, t: np.ndarray) -> None:
		"""t > 0 lifts toward a warm highlight, t < 0 sinks into a cool shadow (per pixel, -1..1)."""
		up = np.clip(t, 0, 1)[..., None]
		down = np.clip(-t, 0, 1)[..., None]
		self.img = self.img + (WARM - self.img) * up
		self.img = self.img * (1 - down) + (self.img * COOL) * down

	def xm(self, period: float, offset: float = 0.0) -> np.ndarray:
		return np.mod(self.X + offset, period)

	def line_y(self, y: float, width: float, t: float, soft: float = 0.004) -> None:
		"""A horizontal painted line (highlight or shadow) at height y."""
		d = np.abs(self.Y - y)
		self.shade(t * (1 - smooth(width / 2, width / 2 + soft, d)))

	def shadow_below(self, y: float, reach: float, t: float) -> None:
		"""The soft contact shadow a moulding at y throws on the wall under it."""
		d = y - self.Y
		m = np.where(d > 0, np.exp(-d / reach), 0.0)
		self.shade(-t * m)

	def shadow_above(self, y: float, reach: float, t: float) -> None:
		d = self.Y - y
		m = np.where(d > 0, np.exp(-d / reach), 0.0)
		self.shade(-t * m)

	def bevel_rect(self, xm: np.ndarray, x0: float, x1: float, y0: float, y1: float, b: float, raised: bool = True, k: float = 0.3) -> np.ndarray:
		"""Paints the four bevels of a rectangle (raised: lit top and left). Returns its inside mask."""
		dt = y1 - self.Y
		db = self.Y - y0
		dl = xm - x0
		dr = x1 - xm
		m = np.minimum(np.minimum(dt, db), np.minimum(dl, dr))
		inside = m > 0
		ring = inside & (m < b)
		lit = np.where(dt == m, 1.0, np.where(dl == m, 0.45, np.where(dr == m, -0.55, -1.0)))
		if not raised:
			lit = -lit
		self.shade(np.where(ring, lit * k, 0.0))
		return inside

	def brass_band(self, y0: float, y1: float, base="#D9A441") -> None:
		"""A rounded brass rail painted as a painter would: dark underside, body, a hot streak near the top."""
		m = self.band(y0, y1)
		v = (self.Y - y0) / (y1 - y0)
		base = srgb(base)
		dark = base * np.array([0.52, 0.42, 0.30])
		hot = np.array([1.0, 0.95, 0.70], np.float32)
		body = self.painted(base, base * np.array([1.08, 1.02, 0.85]), blotch=0.5, amount=0.05, stroke=0.10)
		col = body * smooth(0.0, 0.45, v)[..., None] + dark[None, None, :] * (1 - smooth(0.0, 0.45, v))[..., None]
		streak = np.exp(-((v - 0.72) / 0.10) ** 2)
		wob = 0.75 + 0.25 * vnoise(self.h, self.w, 1, round(self.lm / 0.35), self._seed())
		col = col + (hot[None, None, :] - col) * (streak * wob * 0.85)[..., None]
		col = col * (1 - 0.35 * smooth(0.88, 1.0, v))[..., None]
		self.img[m] = np.clip(col, 0, 1)[m]

	def to_bytes(self, arr: np.ndarray = None) -> np.ndarray:
		a = np.clip(self.img if arr is None else arr, 0, 1)
		rgba = np.ones((self.h, self.w, 4), np.float32)
		rgba[..., :3] = a
		return rgba


def save_png(bpy, name: str, rgba: np.ndarray, path: str):
	"""Writes an RGBA float array (row 0 at the bottom, sRGB values) as an 8-bit sRGB PNG; returns the image."""
	h, w = rgba.shape[:2]
	img = bpy.data.images.get(name) or bpy.data.images.new(name, w, h, alpha=False)
	img.colorspace_settings.name = "sRGB"
	img.alpha_mode = "NONE"
	img.pixels.foreach_set(rgba.reshape(-1).astype(np.float32))
	img.filepath_raw = path
	img.file_format = "PNG"
	img.save()  # as painted: no view transform, 24-bit (the image has no alpha)
	return img
