class_name CircleView
extends Control
## The glass cutter's circle's view (#631): PuzzleCircle drawn in code
## (placeholder art, docs/ASSET_MANIFEST.md). A pane of glass with a dotted
## circle; hold the left button on the line and go round it with the cutter
## wheel (the scored part turns solid). Off the line: a scratch and the crack
## meter (a bar with a crack shape) fills; full, a crack (the panel tells the
## host). Once round, a suction cup in the middle: click it and the disc pops.
## A pad: the left stick puts the wheel round the circle (pad_stick), the right
## trigger holds it down (pad_axis), A pops the disc (pad_pick).

signal mistake(kind: String)

const WHEEL_R := 9.0
const CUP_R := 26.0
const GLASS := Color(0.55, 0.8, 0.9, 0.35)
const SCORE := Color(0.95, 0.97, 1.0)
const DOT := Color(0.9, 0.95, 1.0, 0.7)
const SCRATCH := Color(0.25, 0.3, 0.35, 0.8)
const METER_W := 18.0
const PAD_ON_LINE := 0.6

var state := {}
var easy := false
var locked := false

var _wheel := Vector2.ZERO  # in unit space
var _last_us := 0
var _pad_on := false
var _pad_down := false
var _mouse_down := false
var _stick := Vector2.ZERO
var _crack_t := 0.0
var _pop_t := 0.0


func setup(s: Dictionary, easier: bool) -> void:
	state = s
	easy = easier
	state.down = false  # reopened: the wheel starts lifted
	custom_minimum_size = Vector2(360, 300)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_wheel = PuzzleCircle.point_at(state, float(state.start))


## The glass's centre on screen.
func centre() -> Vector2:
	return Vector2((size.x - METER_W - 16.0) * 0.5, size.y * 0.5)


## Pixels per unit (the circle's nominal radius is up to 1 unit).
func scale_px() -> float:
	return minf(size.x - METER_W - 16.0, size.y) * 0.42


func to_px(p: Vector2) -> Vector2:
	return centre() + p * scale_px()


func to_unit(px: Vector2) -> Vector2:
	return (px - centre()) / maxf(scale_px(), 1.0)


## Where the suction cup is (scenarios click it).
func cup_pos() -> Vector2:
	return centre()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pad_on = false
		_wheel_to(to_unit((event as InputEventMouseMotion).position))
		accept_event()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var b := event as InputEventMouseButton
		_pad_on = false
		_mouse_down = b.pressed
		if b.pressed:
			if state.cut and b.position.distance_to(cup_pos()) <= CUP_R + 8.0:
				pop()
			else:
				press_at(to_unit(b.position))
		else:
			lift()
		accept_event()


## Put the wheel down at `p` (unit space).
func press_at(p: Vector2) -> void:
	_wheel = p
	if locked:
		return
	var now := Time.get_ticks_usec()
	state = PuzzleCircle.press(state, p, easy, (now - _last_us) / 1000000.0 if _last_us > 0 else 1.0)
	_last_us = now
	queue_redraw()


func lift() -> void:
	state = PuzzleCircle.release(state)
	queue_redraw()


## Pop the disc (once the circle is cut).
func pop() -> void:
	if locked:
		return
	state = PuzzleCircle.pop(state)
	if state.last == "pop":
		_pop_t = 0.6
	queue_redraw()


func _wheel_to(p: Vector2) -> void:
	var now := Time.get_ticks_usec()
	var dt := maxf(0.0, (now - _last_us) / 1000000.0) if _last_us > 0 else 0.0  # real time: the speed needs it (the rules cap the meter's share)
	_last_us = now
	_wheel = p
	if locked:
		if state.down:
			state = PuzzleCircle.release(state)
		queue_redraw()
		return
	state = PuzzleCircle.move(state, p, dt, easy)
	if state.last == "crack":
		_crack_t = 0.5
		mistake.emit("crack")
	queue_redraw()


# --- A pad ---------------------------------------------------------------------

## The left stick: the wheel goes round the circle where it points; pushed
## past PAD_ON_LINE it is on the line (a thumb easing off the rim stays on).
func pad_stick(v: Vector2) -> void:
	_pad_on = true
	_stick = v


## The right trigger: pulled, the wheel is down.
func pad_axis(value: float) -> void:
	_pad_on = true
	if value > 0.5 and not _pad_down:
		_pad_down = true
		press_at(_stick_point())
	elif value < 0.3 and _pad_down:
		_pad_down = false
		lift()


func pad_move(_d: Vector2i) -> void:
	pass  # the stick is continuous here (pad_stick)


func pad_pick() -> void:
	_pad_on = true
	pop()


func pad_back() -> void:
	lift()


func _stick_point() -> Vector2:
	if _stick.length() < 0.3:
		return _wheel
	var a := _stick.angle()
	return Vector2(cos(a), sin(a)) * PuzzleCircle.radius_at(state, a) * minf(_stick.length() / PAD_ON_LINE, 1.0)


func _process(delta: float) -> void:
	if _pad_on and _stick.length() >= 0.3:
		_wheel_to(_stick_point())
	# The button or trigger still held when a crack's lock ends: the wheel goes
	# back down by itself (near the line), no need to let go and press again.
	if not locked and not state.down and not state.cut and (_pad_down or _mouse_down):
		press_at(_wheel)
	_crack_t = maxf(0.0, _crack_t - delta)
	_pop_t = maxf(0.0, _pop_t - delta)
	if _crack_t > 0.0 or _pop_t > 0.0 or bool(state.get("down", false)):
		queue_redraw()


func _draw() -> void:
	var c := centre()
	var k := scale_px()
	var shake := Vector2(sin(_crack_t * 90.0) * 6.0 * _crack_t, 0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.1, 0.13))
	draw_circle(c + shake, k * 1.15, GLASS)  # the pane
	draw_arc(c + shake, k * 1.15, 0.0, TAU, 48, Color(0.8, 0.9, 1.0, 0.5), 2.0)
	var tol := PuzzleCircle.tolerance(easy) * float(state.radius)
	# The tolerance band, faint, and the dotted line; scored parts solid.
	var pts_in := PackedVector2Array()
	var pts_out := PackedVector2Array()
	var n := 96
	for i in n + 1:
		var a := TAU * i / n
		var r := PuzzleCircle.radius_at(state, a)
		pts_in.append(c + shake + Vector2(cos(a), sin(a)) * (r - tol) * k)
		pts_out.append(c + shake + Vector2(cos(a), sin(a)) * (r + tol) * k)
	draw_polyline(pts_in, Color(1, 1, 1, 0.12), 1.0)
	draw_polyline(pts_out, Color(1, 1, 1, 0.12), 1.0)
	var bins := PuzzleCircle.BINS
	for b in bins:
		var a0 := TAU * b / bins
		if state.covered[b]:
			var seg := PackedVector2Array()
			for j in 5:
				var a := a0 + TAU / bins * j / 4.0
				seg.append(c + shake + PuzzleCircle.point_at(state, a) * k)
			draw_polyline(seg, SCORE, 3.0)
		else:
			draw_circle(c + shake + PuzzleCircle.point_at(state, a0 + TAU / bins * 0.5) * k, 2.2, DOT)
	# Where the dots start: a small notch (somewhere to begin).
	var s0 := PuzzleCircle.point_at(state, float(state.start))
	draw_line(c + shake + s0 * k * 0.9, c + shake + s0 * k * 1.1, Color(1, 0.85, 0.3), 3.0)
	for p: Vector2 in state.scratches:  # off the line: a scratch where the wheel went
		var at := c + shake + p * k
		draw_line(at + Vector2(-5, -3), at + Vector2(5, 3), SCRATCH, 2.0)
	if state.cut:
		var lift := (0.6 - _pop_t) * 30.0 if state.popped else 0.0
		if state.popped:  # the disc comes away on the cup
			draw_circle(c + Vector2(0, -lift), k * float(state.radius) * 0.95, Color(0.7, 0.9, 1.0, 0.25 * _pop_t / 0.6))
		else:
			draw_circle(c, CUP_R, Color(0.85, 0.2, 0.25))  # the suction cup: red rubber and a handle
			draw_circle(c, CUP_R * 0.55, Color(0.6, 0.1, 0.15))
			draw_rect(Rect2(c + Vector2(-5, -CUP_R - 14), Vector2(10, 16)), Color(0.3, 0.3, 0.33))
	# The wheel.
	var w := c + shake + _wheel * k
	var down: bool = state.get("down", false)
	draw_circle(w, WHEEL_R, Color(0.85, 0.87, 0.9) if down else Color(0.6, 0.62, 0.66))
	draw_arc(w, WHEEL_R, 0.0, TAU, 16, Color(0.1, 0.1, 0.12), 2.0)
	var spin := Time.get_ticks_msec() * 0.01 if down else 0.0
	for i in 3:
		var a := spin + TAU * i / 3.0
		draw_line(w, w + Vector2(cos(a), sin(a)) * WHEEL_R * 0.8, Color(0.1, 0.1, 0.12), 1.5)
	if _pad_on:
		draw_arc(w, WHEEL_R + 5.0, 0.0, TAU, 16, Color(1, 0.9, 0.3), 2.0)
	# The crack meter: a bar on the right, and a crack's zigzag over it.
	var mx := size.x - METER_W - 8.0
	var mh := size.y - 40.0
	draw_rect(Rect2(mx, 20, METER_W, mh), Color(0.15, 0.15, 0.18))
	var fill := float(state.crack)
	draw_rect(Rect2(mx, 20 + mh * (1.0 - fill), METER_W, mh * fill), Color(1.0, 0.35 + 0.4 * (1.0 - fill), 0.2))
	draw_rect(Rect2(mx, 20, METER_W, mh), Color(1, 1, 1, 0.4), false, 1.5)
	var zig := PackedVector2Array([Vector2(mx + 4, 8), Vector2(mx + 10, 2), Vector2(mx + 8, 10), Vector2(mx + 14, 4)])
	draw_polyline(zig, Color(1, 1, 1, 0.8), 2.0)
	if _crack_t > 0.0:  # a crack: lines across the glass
		for i in 6:
			var a := TAU * i / 6.0 + 0.3
			draw_line(c, c + Vector2(cos(a), sin(a)) * k * 1.1, Color(1, 1, 1, _crack_t * 1.6), 2.0)
