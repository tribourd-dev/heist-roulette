class_name TangleView
extends Control
## The phone's tangle (#633): PuzzleTangle drawn in code (placeholder art,
## docs/ASSET_MANIFEST.md). The wall box along the top, its sockets with what
## they feed drawn above them (the phone's handset, plugs for the rest), and
## WIRES identical wires down to the snip points along the bottom. Click a snip
## point to snip it. Every wire has a dark edge, so which one is on top at a
## crossing reads. Easier timing: the wire under the mouse (or ending at the
## hovered snip point) lights up along its whole length. A pad: left and right
## pick a snip point (its wire lit too), A snips.

signal mistake(kind: String)

const HIT_RADIUS := 28.0
## How near a wire the mouse must be to light it (Easier).
const HOVER_PX := 14.0
const SAMPLES := 40
const COPPER := Color(0.78, 0.55, 0.32)
const EDGE := Color(0.05, 0.05, 0.07)
const LIT := Color(1.0, 0.92, 0.45)

var state := {}
var easy := false
var locked := false

var _mouse := Vector2(-1000, -1000)
var _pad_on := false
var _pad_j := 0
var _ring_t := 0.0
var _snip_t := 0.0
var _snip_at := -1


func setup(s: Dictionary, easier: bool) -> void:
	state = s
	easy = easier
	custom_minimum_size = Vector2(360, 300)
	mouse_filter = Control.MOUSE_FILTER_STOP


func to_px(u: Vector2) -> Vector2:
	return Vector2(u.x * size.x, u.y * size.y)


## Where snip point `j` is on screen (scenarios click here).
func snip_pos(j: int) -> Vector2:
	return to_px(Vector2(PuzzleTangle.column(j), PuzzleTangle.BOTTOM))


func socket_pos(i: int) -> Vector2:
	return to_px(Vector2(PuzzleTangle.column(i), PuzzleTangle.TOP))


## The wire from socket `i` on screen.
func wire_points(i: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in SAMPLES + 1:
		pts.append(to_px(PuzzleTangle.point(state, i, k / float(SAMPLES))))
	return pts


func snip_at(p: Vector2) -> int:
	for j in PuzzleTangle.WIRES:
		if p.distance_to(snip_pos(j)) <= HIT_RADIUS:
			return j
	return -1


## The wire (by socket) the point `p` is on, nearest first, or -1.
func wire_at(p: Vector2) -> int:
	var best := -1
	var best_d := HOVER_PX
	for i in PuzzleTangle.WIRES:
		var pts := wire_points(i)
		for k in pts.size() - 1:
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[k], pts[k + 1]))
			if d < best_d:
				best_d = d
				best = i
	return best


## The wire lit now (Easier: under the mouse or the pad's pick), or -1.
func lit_wire() -> int:
	if not easy:
		return -1
	if _pad_on:
		return PuzzleTangle.wire_to(state, _pad_j)
	var j := snip_at(_mouse)
	if j >= 0:
		return PuzzleTangle.wire_to(state, j)
	return wire_at(_mouse)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = (event as InputEventMouseMotion).position
		_pad_on = false
		queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var b := event as InputEventMouseButton
		_mouse = b.position
		_pad_on = false
		if b.pressed:
			try_snip(snip_at(b.position))
		accept_event()


## Snip point `j` (the view's one move).
func try_snip(j: int) -> void:
	if locked or j < 0:
		return
	state = PuzzleTangle.snip(state, j)
	if state.last != "":
		_snip_at = j
		_snip_t = 0.3
	if state.last == "ring":
		_ring_t = 0.8
		mistake.emit("ring")
	queue_redraw()


func pad_move(d: Vector2i) -> void:
	_pad_on = true
	if d.x != 0:
		_pad_j = posmod(_pad_j + d.x, PuzzleTangle.WIRES)
	queue_redraw()


func pad_pick() -> void:
	_pad_on = true
	try_snip(_pad_j)


func pad_back() -> void:
	pass


func _process(delta: float) -> void:
	if _ring_t > 0.0 or _snip_t > 0.0:
		_ring_t = maxf(0.0, _ring_t - delta)
		_snip_t = maxf(0.0, _snip_t - delta)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.13, 0.16, 0.92))
	# The wall box along the top.
	var box_y := size.y * (PuzzleTangle.TOP - 0.05)
	draw_rect(Rect2(Vector2(size.x * 0.03, box_y), Vector2(size.x * 0.94, size.y * 0.1)), Color(0.3, 0.3, 0.34))
	var lit := lit_wire()
	var ends: Array = state.ends
	# Wires: snipped ones first (faded), then the rest, the lit one last (on top).
	var order: Array = range(PuzzleTangle.WIRES)
	order.sort_custom(func(a: int, b: int) -> bool: return _rank(a, lit) < _rank(b, lit))
	for i in order:
		var pts := wire_points(i)
		var gone: bool = state.snipped[int(ends[i])]
		if gone:
			pts = pts.slice(0, SAMPLES - 3)  # cut just above its snip point
		var col := LIT if i == lit else COPPER
		if gone:
			col = Color(COPPER, 0.35)
		draw_polyline(pts, Color(EDGE, 0.4 if gone else 1.0), 9.0, true)
		draw_polyline(pts, col, 5.0, true)
	# The sockets, and what each feeds: the phone's handset, plugs for the rest.
	for i in PuzzleTangle.WIRES:
		var at := socket_pos(i)
		draw_circle(at, 7.0, Color(0.18, 0.18, 0.2))
		var icon := at + Vector2(0, -size.y * 0.09)
		if i == int(state.socket):
			var shake := Vector2(sin(_ring_t * 80.0) * 5.0 * _ring_t, 0)
			_draw_handset(icon + shake)
		else:
			_draw_plug(icon)
	# The snip points along the bottom.
	for j in PuzzleTangle.WIRES:
		var at := snip_pos(j)
		var gone: bool = state.snipped[j]
		var hover := snip_at(_mouse) == j and not _pad_on
		draw_rect(Rect2(at + Vector2(-9, 0), Vector2(18, 22)), Color(0.35, 0.35, 0.4))
		draw_circle(at, 9.0, Color(0.25, 0.25, 0.28) if gone else Color(0.6, 0.6, 0.66))
		if gone:  # a cross where it was snipped
			draw_line(at + Vector2(-8, -8), at + Vector2(8, 8), Color(0.9, 0.3, 0.25), 3.0)
			draw_line(at + Vector2(-8, 8), at + Vector2(8, -8), Color(0.9, 0.3, 0.25), 3.0)
		if (hover or (_pad_on and _pad_j == j)) and not gone:
			draw_arc(at, HIT_RADIUS - 6.0, 0.0, TAU, 24, Color(1, 0.9, 0.3), 3.0)
	if _snip_t > 0.0 and _snip_at >= 0:  # the snip: the jaws close
		var at := snip_pos(_snip_at) + Vector2(0, -16)
		var open := 10.0 * _snip_t / 0.3
		draw_line(at + Vector2(-14, -open), at, Color(0.85, 0.85, 0.9), 4.0)
		draw_line(at + Vector2(-14, open), at, Color(0.85, 0.85, 0.9), 4.0)
	if _ring_t > 0.0:
		var font := get_theme_default_font()
		var at := socket_pos(int(state.socket)) + Vector2(18, -size.y * 0.1)
		draw_string(font, at, tr("RING!"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.85, 0.3, minf(1.0, _ring_t * 2.0)))
	if PuzzleTangle.solved(state):  # the line's dead: the handset greys out
		var at := socket_pos(int(state.socket)) + Vector2(0, -size.y * 0.09)
		draw_line(at + Vector2(-14, -10), at + Vector2(14, 10), Color(0.9, 0.3, 0.25), 3.0)


func _rank(i: int, lit: int) -> int:
	if i == lit:
		return 2
	return 0 if state.snipped[int(state.ends[i])] else 1


## A cartoon handset (the phone's socket): a bar with a fat end each side.
func _draw_handset(at: Vector2) -> void:
	var c := Color(0.95, 0.85, 0.3)
	draw_line(at + Vector2(-12, 2), at + Vector2(12, 2), c, 6.0)
	draw_circle(at + Vector2(-13, 5), 6.0, c)
	draw_circle(at + Vector2(13, 5), 6.0, c)
	draw_arc(at, 15.0, PI * 1.1, PI * 1.9, 12, Color(c, 0.6), 2.0)


## A plug (anything else on the wall box: no reading, just "not the phone").
func _draw_plug(at: Vector2) -> void:
	var c := Color(0.55, 0.55, 0.6)
	draw_rect(Rect2(at + Vector2(-7, -4), Vector2(14, 12)), c)
	draw_line(at + Vector2(-3, -4), at + Vector2(-3, -10), c, 2.0)
	draw_line(at + Vector2(3, -4), at + Vector2(3, -10), c, 2.0)
