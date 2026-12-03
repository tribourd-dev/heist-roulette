class_name HudIcon
extends RefCounted
## Small HUD icons drawn in code (placeholder art until the icon set in
## docs/ASSET_MANIFEST.md lands; the ids stay the same). Each icon is a shape
## first and a colour second, so it still reads with the colour-blind palette.
## draw() paints icon `id` centred on `c`, about `s` pixels across, in `color`,
## with a dark outline so it reads on any background.

const IDS := ["eye", "person", "warning", "siren", "shield", "camera", "camera_off",
	"vault", "safe", "lock", "unlock", "bag", "job", "check", "crown", "hostage"]
const OUTLINE := Color(0, 0, 0, 0.85)


static func draw(ci: CanvasItem, id: String, c: Vector2, s: float, color: Color) -> void:
	var w := maxf(1.5, s * 0.11)  # stroke width
	match id:
		"eye":
			var pts := _lens(c, s * 0.5, s * 0.3)
			_line(ci, pts, color, w, true)
			_disc(ci, c, s * 0.16, color)
		"person":
			_disc(ci, c + Vector2(0, -s * 0.2), s * 0.17, color)
			_poly(ci, _arc_points(c + Vector2(0, s * 0.42), s * 0.34, PI, TAU, 10), color)
		"hostage":
			# Hands up: a person with both arms raised.
			_disc(ci, c + Vector2(0, -s * 0.12), s * 0.15, color)
			_poly(ci, _arc_points(c + Vector2(0, s * 0.46), s * 0.3, PI, TAU, 10), color)
			_line(ci, PackedVector2Array([c + Vector2(-s * 0.22, s * 0.18), c + Vector2(-s * 0.38, -s * 0.42)]), color, w)
			_line(ci, PackedVector2Array([c + Vector2(s * 0.22, s * 0.18), c + Vector2(s * 0.38, -s * 0.42)]), color, w)
		"warning":
			var tri := PackedVector2Array([c + Vector2(0, -s * 0.45), c + Vector2(s * 0.48, s * 0.4), c + Vector2(-s * 0.48, s * 0.4)])
			_line(ci, tri, color, w, true)
			_line(ci, PackedVector2Array([c + Vector2(0, -s * 0.15), c + Vector2(0, s * 0.12)]), color, w)
			_disc(ci, c + Vector2(0, s * 0.26), w * 0.7, color)
		"siren":
			_poly(ci, _arc_points(c + Vector2(0, s * 0.2), s * 0.28, PI, TAU, 10), color)
			_poly(ci, _rect(c + Vector2(-s * 0.4, s * 0.2), Vector2(s * 0.8, s * 0.16)), color)
			for a in [-0.55, 0.0, 0.55]:
				var d := Vector2(sin(a), -cos(a))
				_line(ci, PackedVector2Array([c + Vector2(0, s * 0.05) + d * s * 0.36, c + Vector2(0, s * 0.05) + d * s * 0.5]), color, w)
		"shield":
			_poly(ci, PackedVector2Array([c + Vector2(-s * 0.38, -s * 0.42), c + Vector2(s * 0.38, -s * 0.42),
				c + Vector2(s * 0.36, s * 0.05), c + Vector2(0, s * 0.48), c + Vector2(-s * 0.36, s * 0.05)]), color)
		"camera", "camera_off":
			_poly(ci, _rect(c + Vector2(-s * 0.45, -s * 0.2), Vector2(s * 0.62, s * 0.4)), color)
			_poly(ci, PackedVector2Array([c + Vector2(s * 0.12, 0), c + Vector2(s * 0.48, -s * 0.2), c + Vector2(s * 0.48, s * 0.2)]), color)
			# The wall bracket: up from the back of the body, then flat along the ceiling.
			_line(ci, PackedVector2Array([c + Vector2(-s * 0.3, -s * 0.2), c + Vector2(-s * 0.3, -s * 0.42), c + Vector2(-s * 0.5, -s * 0.42)]), color, w)
			if id == "camera_off":
				_line(ci, PackedVector2Array([c + Vector2(-s * 0.5, -s * 0.45), c + Vector2(s * 0.5, s * 0.45)]), color, w * 1.4)
		"vault":
			_line(ci, _arc_points(c, s * 0.42, 0.0, TAU, 20), color, w, true)
			for i in 3:
				var d := Vector2.RIGHT.rotated(i * PI / 3.0) * s * 0.3
				_line(ci, PackedVector2Array([c - d, c + d]), color, w)
			_disc(ci, c, s * 0.08, color)
		"safe":
			_line(ci, _rect(c - Vector2(s * 0.42, s * 0.42), Vector2(s * 0.84, s * 0.84)), color, w, true)
			_line(ci, _arc_points(c, s * 0.2, 0.0, TAU, 14), color, w, true)
			_disc(ci, c + Vector2(0, -s * 0.2), w * 0.6, color)
		"lock":
			_line(ci, PackedVector2Array([c + Vector2(-s * 0.2, 0), c + Vector2(-s * 0.2, -s * 0.12)])
				+ _arc_points(c + Vector2(0, -s * 0.12), s * 0.2, PI, TAU, 10)
				+ PackedVector2Array([c + Vector2(s * 0.2, 0)]), color, w)
			_poly(ci, _rect(c + Vector2(-s * 0.3, 0), Vector2(s * 0.6, s * 0.42)), color)
		"unlock":
			# The shackle swung open: one leg in the body, the arc off to the left and up.
			_line(ci, PackedVector2Array([c + Vector2(s * 0.2, 0), c + Vector2(s * 0.2, -s * 0.3)])
				+ _arc_points(c + Vector2(0, -s * 0.3), s * 0.2, 0.0, -PI, 10), color, w)
			_poly(ci, _rect(c + Vector2(-s * 0.3, 0), Vector2(s * 0.6, s * 0.42)), color)
		"bag":
			_disc(ci, c + Vector2(0, s * 0.1), s * 0.36, color)
			_poly(ci, PackedVector2Array([c + Vector2(0, -s * 0.24), c + Vector2(-s * 0.22, -s * 0.46), c + Vector2(s * 0.22, -s * 0.46)]), color)
			_text(ci, "$", c + Vector2(0, s * 0.1), s * 0.55, Color(0, 0, 0, 0.8))
		"job":
			_poly(ci, _rect(c + Vector2(-s * 0.44, -s * 0.18), Vector2(s * 0.88, s * 0.58)), color)
			_line(ci, _rect(c + Vector2(-s * 0.16, -s * 0.38), Vector2(s * 0.32, s * 0.2)), color, w, true)
		"check":
			_line(ci, PackedVector2Array([c + Vector2(-s * 0.38, 0), c + Vector2(-s * 0.1, s * 0.3), c + Vector2(s * 0.42, -s * 0.34)]), color, w * 1.5)
		"crown":
			_poly(ci, PackedVector2Array([c + Vector2(-s * 0.45, s * 0.3), c + Vector2(-s * 0.45, -s * 0.3), c + Vector2(-s * 0.2, 0),
				c + Vector2(0, -s * 0.4), c + Vector2(s * 0.2, 0), c + Vector2(s * 0.45, -s * 0.3), c + Vector2(s * 0.45, s * 0.3)]), color)


## A small badge in the bottom-right corner of an icon (a lock on the vault, a check on the job).
static func draw_badge(ci: CanvasItem, id: String, c: Vector2, s: float, color: Color) -> void:
	var b := c + Vector2(s * 0.45, s * 0.4)
	ci.draw_circle(b, s * 0.36, Color(0, 0, 0, 0.85))
	draw(ci, id, b, s * 0.62, color)


static func _lens(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 24:
		var t := TAU * i / 24.0
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry * absf(sin(t)) ** 0.3))
	return pts


static func _arc_points(c: Vector2, r: float, from: float, to: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var t := lerpf(from, to, float(i) / n)
		pts.append(c + Vector2(cos(t), sin(t)) * r)
	return pts


static func _rect(pos: Vector2, size: Vector2) -> PackedVector2Array:
	return PackedVector2Array([pos, pos + Vector2(size.x, 0), pos + size, pos + Vector2(0, size.y)])


static func _poly(ci: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, OUTLINE, 3.0, true)
	ci.draw_colored_polygon(pts, color)


static func _line(ci: CanvasItem, pts: PackedVector2Array, color: Color, w: float, closed := false) -> void:
	var p := pts.duplicate()
	if closed:
		p.append(pts[0])
	ci.draw_polyline(p, OUTLINE, w + 2.5, true)
	ci.draw_polyline(p, color, w, true)


static func _disc(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	ci.draw_circle(c, r + 1.2, OUTLINE)
	ci.draw_circle(c, r, color)


static func _text(ci: CanvasItem, t: String, c: Vector2, size: float, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var fs := int(size)
	var sz := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	ci.draw_string(font, c + Vector2(-sz.x / 2.0, font.get_ascent(fs) / 2.0 - 1.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
