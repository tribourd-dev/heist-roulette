"""The painted sheet for High Street's wall pieces (#785 pictures, #786 portraits,
#789 posters, #794 charts, and the small plates on #788 the extinguisher, #791 the
switch box and #755 the drum): hs_wall_art.png, 1024 x 1024.

Every picture is painted here from shapes with hs_paint's brush (no photographs, no
lettering: a poster's words are bars, so nothing needs translating and a mirrored
layout reads the same). REGIONS gives each picture's rectangle on the sheet in UV
(u0, v0, u1, v1), v up, already inset from its neighbours.

	portrait_0..2   the founder, the dowager, the prize pig          256 x 384
	landscape_0..2  a sunset sail, the hills, a still life            256 x 192
	poster_0..3     save!, keys, a holiday, employee of the month    192 x 256
	chart_0..1      a rising line over bars, a pie and bars           384 x 256
	sign_fire, sign_volt, label_drum                                  192 x 192
"""
import math

import numpy as np

from hs_paint import Sheet, fbm, smooth, srgb

SIZE = 1024
# name: (x, y, w, h) in pixels, y from the bottom
PIXELS = {
	"portrait_0": (0, 640, 256, 384), "portrait_1": (256, 640, 256, 384), "portrait_2": (512, 640, 256, 384),
	"landscape_0": (0, 448, 256, 192), "landscape_1": (256, 448, 256, 192), "landscape_2": (512, 448, 256, 192),
	"poster_0": (768, 768, 192, 256), "poster_1": (768, 512, 192, 256), "poster_2": (768, 256, 192, 256), "poster_3": (768, 0, 192, 256),
	"chart_0": (0, 192, 384, 256), "chart_1": (384, 192, 384, 256),
	"sign_fire": (0, 0, 192, 192), "sign_volt": (192, 0, 192, 192), "label_drum": (384, 0, 192, 192),
}
INSET = 2.5  # pixels kept clear inside each rectangle (mipmaps bleed)
REGIONS = {name: ((x + INSET) / SIZE, (y + INSET) / SIZE, (x + w - INSET) / SIZE, (y + h - INSET) / SIZE) for name, (x, y, w, h) in PIXELS.items()}

SKIN = ("#E2A882", "#F0C09A")
INK = "#1E1A1A"
CREAM = ("#F4E9CB", "#FBF3DC")
CORAL = ("#D2503C", "#E0654C")
JADE = ("#1F8A6E", "#2CA383")
BRASS = ("#D9A441", "#EDC668")
PLUM = ("#5A3458", "#7A4A78")


class Canvas:
	"""One picture: 1 unit tall, w / h wide (self.a), y up."""

	def __init__(self, w: int, h: int, seed: int) -> None:
		self.s = Sheet(1.0, seed, w, h, w / h)
		self.X = self.s.X
		self.Y = self.s.Y
		self.a = w / h
		self.px = 1.0 / h
		self.w = w
		self.h = h

	def col(self, pair, blotch: float = 0.3) -> np.ndarray:
		base, alt = (pair, None) if isinstance(pair, str) else pair
		return self.s.painted(base, alt, blotch=blotch, amount=0.06, stroke=0.05)

	def lay(self, mask: np.ndarray, pair, alpha: float = 1.0) -> np.ndarray:
		self.s.blend(mask * alpha, self.col(pair))
		return mask

	def edge(self, d: np.ndarray) -> np.ndarray:
		"""A signed distance (inside > 0) to a soft-edged mask."""
		return smooth(-self.px, self.px, d)

	def ellipse(self, cx: float, cy: float, rx: float, ry: float = None) -> np.ndarray:
		ry = rx if ry is None else ry
		d = np.hypot((self.X - cx) / rx, (self.Y - cy) / ry)
		return self.edge((1.0 - d) * min(rx, ry))

	def ring(self, cx: float, cy: float, r: float, width: float) -> np.ndarray:
		return self.edge(width / 2.0 - np.abs(np.hypot(self.X - cx, self.Y - cy) - r))

	def rect(self, x0: float, y0: float, x1: float, y1: float) -> np.ndarray:
		return self.edge(np.minimum(np.minimum(self.X - x0, x1 - self.X), np.minimum(self.Y - y0, y1 - self.Y)))

	def poly(self, pts) -> np.ndarray:
		"""A convex polygon."""
		area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(pts, pts[1:] + pts[:1]))
		sign = 1.0 if area > 0 else -1.0
		d = np.full_like(self.X, 9.0)
		for a, b in zip(pts, pts[1:] + pts[:1]):
			length = max(1e-6, math.hypot(b[0] - a[0], b[1] - a[1]))
			d = np.minimum(d, sign * ((b[0] - a[0]) * (self.Y - a[1]) - (b[1] - a[1]) * (self.X - a[0])) / length)
		return self.edge(d)

	def line(self, a, b, width: float) -> np.ndarray:
		ax, ay = a
		bx, by = b
		t = np.clip(((self.X - ax) * (bx - ax) + (self.Y - ay) * (by - ay)) / max(1e-9, (bx - ax) ** 2 + (by - ay) ** 2), 0, 1)
		return self.edge(width / 2.0 - np.hypot(self.X - (ax + t * (bx - ax)), self.Y - (ay + t * (by - ay))))

	def below(self, curve: np.ndarray) -> np.ndarray:
		return self.edge(curve - self.Y)

	def lit(self, mask: np.ndarray, cx: float, cy: float, r: float, amount: float = 0.3) -> None:
		"""A round form: a warm light at its upper left, a cool shadow at its lower right."""
		d = ((self.X - cx) - (self.Y - cy)) / (r * 1.5)
		self.s.shade(mask * amount * np.clip(-d, -1, 1))

	def vignette(self, amount: float = 0.4) -> None:
		d = np.hypot((self.X - self.a / 2) / self.a, self.Y - 0.55)
		self.s.shade(-amount * smooth(0.3, 0.75, d))

	def strokes(self, amount: float = 0.10) -> None:
		n = fbm(self.h, self.w, 26, 8, self.s._seed(), 2)
		self.s.shade((n - 0.5) * amount * 2)

	def bars(self, rows, pair) -> None:
		"""A poster's words: bars (x0, y, x1, height)."""
		for x0, y, x1, hgt in rows:
			self.lay(self.rect(x0, y, x1, y + hgt), pair)


def top_hat(c: Canvas, cx: float, y: float, w: float, h: float, band) -> None:
	c.lay(c.rect(cx - w / 2, y, cx + w / 2, y + h), ("#1A1818", "#2E2A2A"))
	c.s.shade(c.rect(cx - w * 0.38, y, cx - w * 0.2, y + h) * 0.22)
	c.lay(c.rect(cx - w / 2, y, cx + w / 2, y + h * 0.2), band)
	c.lay(c.ellipse(cx, y, w * 0.85, h * 0.11), ("#1A1818", "#2A2626"))


def bust(c: Canvas, coat, shirt=CREAM) -> float:
	"""Shoulders, a shirt front and a neck; returns the middle."""
	cx = c.a / 2
	sh = c.lay(c.ellipse(cx, -0.06, 0.37, 0.40), coat)
	c.s.shade(sh * -0.25 * smooth(cx, cx + 0.3, c.X))
	c.lay(c.poly([(cx - 0.085, 0.335), (cx, 0.10), (cx + 0.085, 0.335)]), shirt)
	return cx


def head(c: Canvas, cx: float, cy: float, rx: float, ry: float, skin=SKIN) -> None:
	c.lay(c.rect(cx - rx * 0.36, cy - ry * 1.45, cx + rx * 0.36, cy), (skin[0], skin[0]))
	c.s.shade(c.rect(cx - rx * 0.36, cy - ry * 1.45, cx + rx * 0.36, cy - ry * 0.8) * -0.3)
	m = c.lay(c.ellipse(cx, cy, rx, ry), skin)
	c.lit(m, cx, cy, rx, 0.28)


def portrait_founder(c: Canvas) -> None:
	c.s.fill(c.X > -1, c.col(("#1F5A4A", "#2A7A62")))
	c.vignette(0.55)
	cx = bust(c, ("#2A2540", "#3A3458"))
	c.lay(c.poly([(cx - 0.085, 0.335), (cx - 0.20, 0.30), (cx - 0.03, 0.10)]), ("#1C1830", "#262040"))
	c.lay(c.poly([(cx + 0.085, 0.335), (cx + 0.03, 0.10), (cx + 0.20, 0.30)]), ("#1C1830", "#262040"))
	head(c, cx, 0.55, 0.15, 0.19)
	c.lay(c.ellipse(cx, 0.315, 0.06, 0.04), CORAL)
	for side in (-1, 1):
		c.lay(c.ellipse(cx + side * 0.15, 0.54, 0.026, 0.042), SKIN)
		c.lay(c.ellipse(cx + side * 0.085, 0.50, 0.04, 0.03), CORAL, 0.3)
		c.lay(c.ellipse(cx + side * 0.065, 0.465, 0.078, 0.032), ("#3A2418", "#4E3222"))
		c.lay(c.ring(cx + side * 0.145, 0.487, 0.02, 0.014), ("#3A2418", "#4E3222"))
		c.lay(c.ellipse(cx + side * 0.06, 0.60, 0.014), INK)
		c.lay(c.line((cx + side * 0.095, 0.632), (cx + side * 0.03, 0.648), 0.016), ("#3A2418", "#4E3222"))
	c.lay(c.ellipse(cx, 0.525, 0.026, 0.042), ("#D09070", "#DCA080"))
	c.lay(c.ring(cx + 0.06, 0.60, 0.04, 0.011), BRASS)
	c.lay(c.line((cx + 0.075, 0.562), (cx + 0.13, 0.33), 0.006), BRASS)
	top_hat(c, cx, 0.70, 0.23, 0.24, CORAL)


def portrait_dowager(c: Canvas) -> None:
	c.s.fill(c.X > -1, c.col(PLUM))
	c.vignette(0.5)
	cx = bust(c, JADE, SKIN)
	c.lay(c.ellipse(cx, 0.60, 0.20, 0.215), ("#C8C4C0", "#E8E4DE"))
	head(c, cx, 0.55, 0.135, 0.175)
	c.lay(c.ellipse(cx, 0.715, 0.135, 0.055), ("#C8C4C0", "#E8E4DE"))
	bun = c.lay(c.ellipse(cx, 0.83, 0.095, 0.075), ("#C8C4C0", "#E8E4DE"))
	c.lit(bun, cx, 0.83, 0.095, 0.25)
	c.lay(c.poly([(cx - 0.02, 0.86), (cx + 0.02, 0.86), (cx + 0.13, 0.97), (cx + 0.09, 0.985)]), CORAL)  # a feather
	for i in range(11):
		t = (i - 5) / 5.0 * 1.25
		c.lay(c.ellipse(cx + 0.105 * math.sin(t), 0.335 - 0.085 * math.cos(t), 0.013), ("#F4EEDC", "#FFFFFF"))
	c.lay(c.ellipse(cx, 0.19, 0.03, 0.036), BRASS)
	c.lay(c.ellipse(cx, 0.19, 0.014, 0.018), CORAL)
	for side in (-1, 1):
		c.lay(c.ellipse(cx + side * 0.137, 0.47, 0.014, 0.026), BRASS)
		c.lay(c.ellipse(cx + side * 0.055, 0.585, 0.02, 0.012), INK)
		c.lay(c.line((cx + side * 0.085, 0.63), (cx + side * 0.03, 0.655), 0.009), ("#8A8480", "#9A9490"))
		c.lay(c.ellipse(cx + side * 0.08, 0.50, 0.035, 0.026), CORAL, 0.32)
	c.lay(c.ellipse(cx, 0.52, 0.018, 0.034), ("#D09070", "#DCA080"))
	c.lay(c.ellipse(cx, 0.455, 0.034, 0.013), CORAL)
	c.lay(c.ring(cx + 0.055, 0.585, 0.034, 0.008), BRASS)  # a lorgnette, held up
	c.lay(c.ring(cx - 0.055, 0.585, 0.034, 0.008), BRASS)
	c.lay(c.line((cx + 0.089, 0.585), (cx + 0.22, 0.42), 0.008), BRASS)


def portrait_pig(c: Canvas) -> None:
	c.s.fill(c.X > -1, c.col(("#B86A26", "#DC8E38")))
	ang = np.arctan2(c.Y - 0.56, c.X - c.a / 2)
	c.s.shade(0.12 * (np.sin(ang * 12) > 0))
	c.vignette(0.45)
	cx = bust(c, ("#4A2A16", "#5E3820"))
	pink = ("#EE9C9C", "#F8B8B0")
	for side in (-1, 1):
		c.lay(c.poly([(cx + side * 0.17, 0.60), (cx + side * 0.07, 0.70), (cx + side * 0.175, 0.79)]), ("#DC8484", "#E89898"))
		c.lay(c.poly([(cx, 0.305), (cx + side * 0.085, 0.35), (cx + side * 0.085, 0.26)]), JADE)
	head(c, cx, 0.55, 0.175, 0.175, pink)
	c.lay(c.ellipse(cx, 0.305, 0.022), ("#167058", "#1F8A6E"))
	snout = c.lay(c.ellipse(cx, 0.50, 0.078, 0.058), ("#E48484", "#EE9898"))
	c.lit(snout, cx, 0.50, 0.078, 0.2)
	for side in (-1, 1):
		c.lay(c.ellipse(cx + side * 0.03, 0.50, 0.012, 0.022), ("#A85050", "#B86060"))
		c.lay(c.ellipse(cx + side * 0.072, 0.615, 0.016), INK)
		c.lay(c.ellipse(cx + side * 0.068, 0.621, 0.005), "#FFFFFF")
		c.lay(c.ellipse(cx + side * 0.115, 0.52, 0.035, 0.026), CORAL, 0.3)
	c.lay(c.line((cx - 0.05, 0.425), (cx + 0.05, 0.425), 0.009), ("#A85050", "#B86060"))
	top_hat(c, cx + 0.02, 0.715, 0.17, 0.19, BRASS)


def landscape_sail(c: Canvas) -> None:
	c.s.fill(c.X > -1, c.col(("#F4D9A0", "#F7E6BC")))
	c.s.blend(smooth(0.55, 1.0, c.Y) * 0.85, c.col(("#E0705A", "#EC866C")))
	for x, y, r in ((0.25, 0.80, 0.11), (0.40, 0.77, 0.08), (1.10, 0.86, 0.10)):
		c.lay(c.ellipse(x, y, r, r * 0.3), CREAM, 0.75)
	c.lay(c.ellipse(0.93, 0.60, 0.10), ("#FFF3C8", "#FFFBE6"))
	sea = c.lay(c.rect(-1, -1, 3, 0.46), JADE)
	c.s.shade(sea * -0.35 * smooth(0.46, 0.0, c.Y))
	c.lay(c.ellipse(0.93, 0.30, 0.05, 0.16), ("#FFF3C8", "#FFFBE6"), 0.4)
	for i in range(9):
		y = 0.05 + i * 0.045
		x = (i * 0.37) % 1.0
		c.lay(c.line((x, y), (x + 0.22, y), 0.008), CREAM, 0.5)
	c.lay(c.poly([(0.33, 0.37), (0.39, 0.29), (0.59, 0.29), (0.65, 0.37)]), ("#6A3E20", "#8E572E"))
	c.lay(c.line((0.49, 0.37), (0.49, 0.76), 0.01), INK)
	sail = c.lay(c.poly([(0.505, 0.40), (0.67, 0.40), (0.505, 0.73)]), CREAM)
	c.s.shade(sail * -0.2 * smooth(0.5, 0.67, c.X))
	c.lay(c.poly([(0.475, 0.42), (0.475, 0.68), (0.36, 0.42)]), ("#E6D6AE", "#F0E4C4"))
	c.lay(c.poly([(0.49, 0.76), (0.49, 0.71), (0.56, 0.735)]), CORAL)


def landscape_hills(c: Canvas) -> None:
	c.s.fill(c.X > -1, c.col(("#BFE3DC", "#E2F4EE")))
	c.lay(c.ellipse(0.30, 0.80, 0.085), ("#FFF3C8", "#FFFBE6"))
	c.lay(c.ellipse(0.95, 0.84, 0.16, 0.04), "#FFFFFF", 0.8)
	c.lay(c.below(0.58 + 0.08 * np.sin(c.X * 5.0 + 1.0)), ("#5AA07A", "#72B48C"))
	mid = 0.43 + 0.07 * np.sin(c.X * 4.0 + 3.0)
	c.lay(c.below(mid), ("#2E9A45", "#52B84E"))
	# the branch on its hill
	c.lay(c.rect(0.86, 0.45, 1.04, 0.55), CREAM)
	c.lay(c.poly([(0.84, 0.55), (1.06, 0.55), (0.95, 0.63)]), CORAL)
	for x in (0.89, 0.95, 1.01):
		c.lay(c.rect(x - 0.012, 0.45, x + 0.012, 0.53), ("#D9C9A0", "#E6D6AE"))
	c.lay(c.below(0.26 + 0.05 * np.sin(c.X * 6.0)), ("#1C6E38", "#2A8644"))
	for t in range(12):
		y0 = 0.02 + t * 0.03
		x0 = 0.55 + 0.20 * math.sin(y0 * 9.0) + y0 * 0.75
		wide = 0.07 * (1.0 - y0 / 0.5) + 0.012
		c.lay(c.ellipse(x0, y0, wide, 0.022), ("#EADBB4", "#F4E9CB"))
	for x, y, r in ((0.16, 0.30, 0.07), (0.30, 0.25, 0.055), (1.20, 0.30, 0.065)):
		c.lay(c.rect(x - 0.01, y - r * 1.5, x + 0.01, y), ("#6E4A2A", "#84593A"))
		crown = c.lay(c.ellipse(x, y + r * 0.4, r, r * 1.25), ("#1C6E38", "#2E9A45"))
		c.lit(crown, x, y + r * 0.4, r, 0.3)


def landscape_still_life(c: Canvas) -> None:
	c.s.fill(c.X > -1, c.col(("#3A2418", "#4E3020")))
	c.vignette(0.5)
	cloth = c.lay(c.rect(-1, -1, 3, 0.30), ("#E6D6AE", "#F0E4C4"))
	c.s.shade(cloth * -0.35 * smooth(0.30, 0.0, c.Y))
	c.s.shade(c.ellipse(0.52, 0.27, 0.36, 0.05) * -0.4)
	for x, y, r, pair in ((0.40, 0.50, 0.085, CORAL), (0.56, 0.52, 0.09, ("#E0933A", "#F0AC50")), (0.66, 0.47, 0.06, ("#2E9A45", "#52B84E"))):
		f = c.lay(c.ellipse(x, y, r), pair)
		c.lit(f, x, y, r, 0.4)
		c.lay(c.ellipse(x - r * 0.35, y + r * 0.4, r * 0.16), "#FFFFFF", 0.7)
	for i, (dx, dy) in enumerate(((0, 0), (0.05, 0.01), (0.025, -0.045), (0.075, -0.035), (0.05, -0.085))):
		g = c.lay(c.ellipse(0.25 + dx, 0.47 + dy, 0.03), PLUM)
		c.lit(g, 0.25 + dx, 0.47 + dy, 0.03, 0.4)
	bowl = c.lay(c.ellipse(0.48, 0.44, 0.29, 0.17) * c.edge(0.44 - c.Y), JADE)
	c.lit(bowl, 0.48, 0.36, 0.29, 0.3)
	c.lay(c.rect(0.40, 0.25, 0.56, 0.285), ("#167058", "#1F8A6E"))
	c.lay(c.line((0.20, 0.44), (0.76, 0.44), 0.012), ("#2CA383", "#58C4A4"))
	for i in range(7):
		y = 0.29 + i * 0.028
		c.lay(c.ellipse(1.03 + 0.008 * (i % 2), y, 0.085, 0.024), ("#8A621E", "#A87828"))
		c.lay(c.ellipse(1.03 + 0.008 * (i % 2), y + 0.009, 0.085, 0.024), BRASS)
	c.lay(c.ellipse(0.86, 0.25, 0.07, 0.022), BRASS)
	c.lay(c.ring(1.2, 0.36, 0.062, 0.02), BRASS)


def frame_lines(c: Canvas, pair, inset: float = 0.035, width: float = 0.012) -> None:
	for a, b in (((inset, inset), (c.a - inset, inset)), ((c.a - inset, inset), (c.a - inset, 1 - inset)),
			((c.a - inset, 1 - inset), (inset, 1 - inset)), ((inset, 1 - inset), (inset, inset))):
		c.lay(c.line(a, b, width), pair)


def poster_save(c: Canvas) -> None:
	c.s.fill(c.X > -1, c.col(("#D8503C", "#EE6D52")))
	cx = c.a / 2
	ang = np.arctan2(c.Y - 0.58, c.X - cx)
	c.s.blend((np.sin(ang * 14) > 0) * 0.16, c.col(CREAM))
	frame_lines(c, CREAM)
	pig = ("#FFF0D0", "#FFF8E6")
	for x in (-0.12, -0.06, 0.06, 0.12):
		c.lay(c.rect(cx + x - 0.022, 0.37, cx + x + 0.022, 0.47), ("#EADBB4", "#F4E9CB"))
	body = c.lay(c.ellipse(cx, 0.55, 0.21, 0.145), pig)
	c.lit(body, cx, 0.55, 0.21, 0.22)
	c.lay(c.ellipse(cx + 0.20, 0.55, 0.055, 0.048), ("#F4D8B8", "#FBE6CC"))
	c.lay(c.poly([(cx + 0.07, 0.66), (cx + 0.15, 0.66), (cx + 0.13, 0.75)]), ("#F4D8B8", "#FBE6CC"))
	c.lay(c.ellipse(cx + 0.11, 0.59, 0.014), INK)
	c.lay(c.ring(cx - 0.23, 0.60, 0.028, 0.012), pig)
	c.lay(c.line((cx - 0.06, 0.688), (cx + 0.04, 0.688), 0.014), INK)
	coin = c.lay(c.ellipse(cx - 0.01, 0.82, 0.058), BRASS)
	c.lit(coin, cx - 0.01, 0.82, 0.058, 0.3)
	c.lay(c.ring(cx - 0.01, 0.82, 0.04, 0.008), ("#A87828", "#B88830"))
	c.bars(((0.11, 0.22, c.a - 0.11, 0.055), (0.19, 0.13, c.a - 0.19, 0.035)), CREAM)


def poster_keys(c: Canvas) -> None:
	c.s.fill(c.X > -1, c.col(("#1A5E4C", "#2A8468")))
	frame_lines(c, BRASS)
	for a, b, w in (((0.31, 0.66), (0.57, 0.36), 0.04), ((0.50, 0.44), (0.56, 0.49), 0.03), ((0.55, 0.385), (0.62, 0.445), 0.03)):
		c.lay(c.line(a, b, w), BRASS)
	c.lay(c.ring(0.24, 0.74, 0.085, 0.04), BRASS)
	c.s.shade(c.ring(0.24, 0.74, 0.085, 0.012) * 0.4)
	for x, y, r in ((0.57, 0.80, 0.045), (0.16, 0.42, 0.03), (0.62, 0.62, 0.025)):
		c.lay(c.poly([(x - r, y), (x, y - r * 0.28), (x + r, y), (x, y + r * 0.28)]), CREAM)
		c.lay(c.poly([(x, y - r), (x + r * 0.28, y), (x, y + r), (x - r * 0.28, y)]), CREAM)
	c.bars(((0.11, 0.20, c.a - 0.11, 0.05), (0.11, 0.12, c.a - 0.26, 0.035)), CREAM)


def poster_holiday(c: Canvas) -> None:
	c.s.fill(c.X > -1, c.col(("#F4E9CB", "#FBF3DC")))
	cx = c.a / 2
	ang = np.arctan2(c.Y - 0.60, c.X - cx)
	r = np.hypot(c.X - cx, c.Y - 0.60)
	c.s.blend((np.sin(ang * 16) > 0.1) * c.edge(0.33 - r) * c.edge(r - 0.20), c.col(("#E8A33A", "#F2B850")))
	sun = c.lay(c.ellipse(cx, 0.60, 0.17), CORAL)
	c.lit(sun, cx, 0.60, 0.17, 0.2)
	c.lay(c.below(0.43 + 0.018 * np.sin(c.X * 34.0)), ("#2CA383", "#58C4A4"))
	c.lay(c.below(0.36 + 0.018 * np.sin(c.X * 30.0 + 2.0)), JADE)
	c.lay(c.below(0.29 + 0.016 * np.sin(c.X * 26.0 + 4.0)), ("#167058", "#1F8A6E"))
	c.lay(c.rect(-1, -1, 3, 0.245), CREAM)
	frame_lines(c, JADE)
	c.bars(((0.11, 0.15, c.a - 0.11, 0.05), (0.22, 0.08, c.a - 0.22, 0.03)), JADE)


def poster_month(c: Canvas) -> None:
	c.s.fill(c.X > -1, c.col(PLUM))
	cx = c.a / 2
	frame_lines(c, BRASS)
	panel = c.rect(0.17, 0.37, c.a - 0.17, 0.87)
	c.lay(c.rect(0.155, 0.355, c.a - 0.155, 0.885), BRASS)
	c.lay(panel, CREAM)
	c.lay(c.ellipse(cx, 0.44, 0.17, 0.15) * panel, ("#8A7890", "#A090A8"))
	c.lay(c.ellipse(cx, 0.68, 0.085, 0.10), ("#8A7890", "#A090A8"))
	rx, ry = c.a - 0.19, 0.37
	c.lay(c.poly([(rx - 0.03, ry), (rx - 0.07, ry - 0.14), (rx - 0.01, ry - 0.10)]), CORAL)
	c.lay(c.poly([(rx + 0.03, ry), (rx + 0.01, ry - 0.10), (rx + 0.07, ry - 0.14)]), CORAL)
	ros = c.lay(c.ellipse(rx, ry, 0.075), BRASS)
	c.lit(ros, rx, ry, 0.075, 0.3)
	for k in range(5):
		a0 = math.pi / 2 + k * 2 * math.pi / 5
		tip = (rx + 0.055 * math.cos(a0), ry + 0.055 * math.sin(a0))
		l = (rx + 0.022 * math.cos(a0 + 2.2), ry + 0.022 * math.sin(a0 + 2.2))
		r = (rx + 0.022 * math.cos(a0 - 2.2), ry + 0.022 * math.sin(a0 - 2.2))
		c.lay(c.poly([tip, l, r]), CREAM)
	c.lay(c.ellipse(rx, ry, 0.026), CREAM)
	c.bars(((0.11, 0.19, c.a - 0.30, 0.05), (0.11, 0.11, c.a - 0.36, 0.035)), CREAM)


def board(c: Canvas) -> None:
	c.s.fill(c.X > -1, c.col(("#F2EBD6", "#FBF6E8")))
	grid = (np.minimum(np.mod(c.X, 0.1), 0.1 - np.mod(c.X, 0.1)) < c.px * 0.8) | (np.minimum(np.mod(c.Y, 0.1), 0.1 - np.mod(c.Y, 0.1)) < c.px * 0.8)
	c.s.blend(grid * 0.3, c.col(("#9AA4AC", "#B4BEC6")))


def chart_rising(c: Canvas) -> None:
	board(c)
	c.lay(c.line((0.14, 0.14), (0.14, 0.88), 0.012), INK)
	c.lay(c.line((0.14, 0.14), (1.40, 0.14), 0.012), INK)
	heights = (0.12, 0.18, 0.15, 0.26, 0.33, 0.30, 0.44)
	for i, hgt in enumerate(heights):
		x = 0.25 + i * 0.16
		bar = c.lay(c.rect(x - 0.045, 0.146, x + 0.045, 0.146 + hgt), JADE)
		c.s.shade(bar * -0.2 * smooth(x, x + 0.045, c.X))
	pts = [(0.20, 0.34), (0.38, 0.45), (0.56, 0.40), (0.74, 0.56), (0.92, 0.52), (1.10, 0.70), (1.28, 0.84)]
	for a, b in zip(pts[:-1], pts[1:]):
		c.lay(c.line(a, b, 0.022), CORAL)
	for p in pts[:-1]:
		c.lay(c.ellipse(p[0], p[1], 0.022), CREAM)
		c.lay(c.ring(p[0], p[1], 0.022, 0.01), CORAL)
	c.lay(c.poly([(1.36, 0.915), (1.235, 0.865), (1.305, 0.79)]), CORAL)
	c.lay(c.ellipse(0.07, 0.93, 0.03), CORAL)
	c.lay(c.ellipse(c.a - 0.07, 0.93, 0.03), JADE)


def chart_pie(c: Canvas) -> None:
	board(c)
	cx, cy, r = 0.42, 0.52, 0.30
	ang = np.degrees(np.arctan2(c.Y - cy, c.X - cx)) % 360.0
	disc = c.ellipse(cx, cy, r)
	c.lay(disc, ("#E8A33A", "#F2B850"))
	c.lay(disc * (ang < 150), CORAL)
	c.lay(disc * (ang >= 150) * (ang < 245), JADE)
	c.lit(disc, cx, cy, r, 0.15)
	c.lay(c.ring(cx, cy, r, 0.012), INK)
	for deg in (0, 150, 245):
		c.lay(c.line((cx, cy), (cx + r * math.cos(math.radians(deg)), cy + r * math.sin(math.radians(deg))), 0.01), INK)
	for i, (length, pair) in enumerate(((0.44, CORAL), (0.30, JADE), (0.36, ("#E8A33A", "#F2B850")), (0.16, PLUM))):
		y = 0.62 - i * 0.12
		c.lay(c.rect(0.88, y, 0.88 + length, y + 0.07), pair)
	c.lay(c.line((0.88, 0.14), (0.88, 0.74), 0.01), INK)
	note = c.lay(c.poly([(1.20, 0.74), (1.38, 0.77), (1.35, 0.95), (1.17, 0.92)]), ("#F2D060", "#F8E080"))
	c.s.shade(note * -0.15 * smooth(0.9, 0.74, c.Y))
	c.lay(c.line((1.22, 0.86), (1.33, 0.88), 0.012), INK, 0.7)
	c.lay(c.line((1.225, 0.82), (1.30, 0.833), 0.012), INK, 0.7)
	c.lay(c.ellipse(0.07, 0.93, 0.03), JADE)


def sign_fire(c: Canvas) -> None:
	c.s.fill(c.X > -1, c.col(("#D2503C", "#E0654C")))
	frame_lines(c, CREAM, 0.06, 0.03)
	c.lay(c.ellipse(0.5, 0.40, 0.19, 0.20), CREAM)
	c.lay(c.poly([(0.325, 0.47), (0.675, 0.47), (0.54, 0.86)]), CREAM)
	c.lay(c.poly([(0.60, 0.50), (0.72, 0.50), (0.70, 0.70)]), CREAM)
	c.lay(c.ellipse(0.5, 0.35, 0.10, 0.11), CORAL)
	c.lay(c.poly([(0.405, 0.38), (0.595, 0.38), (0.49, 0.62)]), CORAL)


def sign_volt(c: Canvas) -> None:
	c.s.fill(c.X > -1, c.col(("#E8A33A", "#F2B850")))
	c.lay(c.poly([(0.08, 0.12), (0.92, 0.12), (0.5, 0.90)]), INK)
	c.lay(c.poly([(0.20, 0.185), (0.80, 0.185), (0.5, 0.755)]), ("#F2B850", "#F8CC70"))
	c.lay(c.poly([(0.57, 0.62), (0.40, 0.42), (0.52, 0.42)]), INK)
	c.lay(c.poly([(0.47, 0.455), (0.60, 0.455), (0.45, 0.235)]), INK)


def label_drum(c: Canvas) -> None:
	c.s.fill(c.X > -1, c.col(CREAM))
	frame_lines(c, INK, 0.05, 0.022)
	c.lay(c.poly([(0.5, 0.92), (0.16, 0.58), (0.5, 0.24), (0.84, 0.58)]), CORAL)
	c.lay(c.ellipse(0.5, 0.52, 0.10), CREAM)
	c.lay(c.poly([(0.415, 0.57), (0.585, 0.57), (0.5, 0.78)]), CREAM)
	c.bars(((0.16, 0.10, 0.84, 0.05),), INK)


PAINTERS = {
	"portrait_0": portrait_founder, "portrait_1": portrait_dowager, "portrait_2": portrait_pig,
	"landscape_0": landscape_sail, "landscape_1": landscape_hills, "landscape_2": landscape_still_life,
	"poster_0": poster_save, "poster_1": poster_keys, "poster_2": poster_holiday, "poster_3": poster_month,
	"chart_0": chart_rising, "chart_1": chart_pie,
	"sign_fire": sign_fire, "sign_volt": sign_volt, "label_drum": label_drum,
}
# Oil on canvas: brush strokes and an old varnish; print and plates stay clean.
OILS = ("portrait_", "landscape_")


def paint_sheet(seed: int = 523) -> np.ndarray:
	"""The whole sheet as RGBA floats (row 0 at the bottom)."""
	out = np.zeros((SIZE, SIZE, 3), np.float32)
	out[:] = srgb("#3A332C")
	for i, (name, (x, y, w, h)) in enumerate(PIXELS.items()):
		c = Canvas(w, h, seed + i * 7)
		PAINTERS[name](c)
		if name.startswith(OILS):
			c.strokes(0.10)
			c.vignette(0.22)
		out[y:y + h, x:x + w] = np.clip(c.s.img, 0, 1)
	rgba = np.ones((SIZE, SIZE, 4), np.float32)
	rgba[..., :3] = out
	return rgba
