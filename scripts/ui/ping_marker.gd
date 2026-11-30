class_name PingMarker
extends Control
## Draws the crew's pings (#275, Pings): a diamond on the spot with "Ace: Guard
## · 12 m" under it, or an arrow at the screen edge pointing the way when it's
## off screen or behind you. Gold with a black outline, so it reads on any
## background and in the colour-blind palette (the shape and label carry the
## meaning, not the colour). Lives inside the HUD, so it scales with the UI.

## Arrows keep this far from the screen edge (pixels).
const EDGE := 36.0
const SIZE := 10.0
const FONT_SIZE := 16
const COLOR := UiTheme.ACCENT


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


var _drawing := false


## Redraws only while there are pings (and once more to clear the last one).
func _process(_delta: float) -> void:
	var pings := get_tree().get_first_node_in_group("pings")
	var any: bool = pings != null and not pings.live.is_empty()
	if any or _drawing:
		queue_redraw()
	_drawing = any


## Pure (tested): where a marker goes on a `screen`-sized view: {pos, on_screen,
## angle}. `projected` is the camera's unproject_position, `behind` whether the
## point is behind the camera. Off-screen points clamp to the edge (inset by
## EDGE), with `angle` pointing from the centre toward them.
static func place(projected: Vector2, behind: bool, screen: Vector2) -> Dictionary:
	var centre := screen / 2.0
	if screen.x <= EDGE * 2.0 or screen.y <= EDGE * 2.0:
		return {"pos": centre, "on_screen": false, "angle": 0.0}  # not laid out yet
	var p := projected
	if behind:
		p = centre - (p - centre) * 1000.0  # mirrored: behind you is "turn around"
	var inner := Rect2(Vector2(EDGE, EDGE), screen - Vector2(EDGE, EDGE) * 2.0)
	if not behind and inner.has_point(p):
		return {"pos": p, "on_screen": true, "angle": 0.0}
	var d := p - centre
	if d.length_squared() < 0.0001:
		d = Vector2(0, 1)
	var half := inner.size / 2.0
	var k := minf(half.x / maxf(absf(d.x), 0.0001), half.y / maxf(absf(d.y), 0.0001))
	return {"pos": centre + d * k, "on_screen": false, "angle": d.angle()}


func _draw() -> void:
	var pings := get_tree().get_first_node_in_group("pings")
	var cam := get_viewport().get_camera_3d()
	if pings == null or cam == null:
		return
	var font := get_theme_default_font()
	var screen := get_viewport_rect().size  # this Control's own size can lag behind
	for p: Dictionary in pings.visible_pings():
		var world: Vector3 = p.pos
		var at := place(cam.unproject_position(world), cam.is_position_behind(world), screen)
		var col := Color(COLOR, p.alpha)
		var outline := Color(0, 0, 0, 0.8 * p.alpha)
		if at.on_screen:
			_diamond(at.pos, col, outline)
		else:
			_arrow(at.pos, at.angle, col, outline)
		var text := tr("%s · %d m") % [Pings.label(Network.display_name(p.peer), p.kind),
			roundi(cam.global_position.distance_to(world))]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var tp: Vector2 = at.pos + Vector2(-w / 2.0, SIZE + FONT_SIZE + 2.0)
		tp.x = clampf(tp.x, 4.0, screen.x - w - 4.0)
		if not at.on_screen and at.pos.y > screen.y / 2.0:
			tp.y = at.pos.y - SIZE - 6.0  # bottom edge: the label goes above the arrow
		draw_string_outline(font, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 5, outline)
		draw_string(font, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)


func _diamond(c: Vector2, col: Color, outline: Color) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -SIZE), c + Vector2(SIZE, 0), c + Vector2(0, SIZE), c + Vector2(-SIZE, 0)])
	var ring := pts.duplicate()
	ring.append(pts[0])
	draw_polyline(ring, outline, 5.0)
	draw_colored_polygon(pts, col)


func _arrow(c: Vector2, angle: float, col: Color, outline: Color) -> void:
	var f := Vector2.from_angle(angle)
	var s := f.orthogonal()
	var pts := PackedVector2Array([c + f * SIZE * 1.4, c - f * SIZE + s * SIZE, c - f * SIZE * 0.4, c - f * SIZE - s * SIZE])
	var ring := pts.duplicate()
	ring.append(pts[0])
	draw_polyline(ring, outline, 5.0)
	draw_colored_polygon(pts, col)
