class_name PumpView
extends Control
## The bolt cutters' pump's view (#632): PuzzlePump drawn in code (placeholder
## art, docs/ASSET_MANIFEST.md). A pair of cartoon bolt cutters on a chain
## link: hold the left button and drag down to squeeze the handles shut, up to
## open them. The bite shows as notches cut into the link (and pips under it);
## the strain bar beside it (a bar and a spring that coils tighter) shows how
## fast you squeeze: over the line, a squeak, a shake and the bite slips back.
## A pad: the right trigger is the handles (pulled is shut; pad_axis).

signal mistake(kind: String)

## Pixels of mouse travel from open to shut.
const TRAVEL_PX := 150.0
const OPEN_ANGLE := 30.0
const SHUT_ANGLE := 5.0
const STEEL := Color(0.62, 0.65, 0.7)
const GRIP := Color(0.85, 0.25, 0.2)
const LINK := Color(0.75, 0.72, 0.6)
const BAR_W := 18.0

var state := {}
var easy := false
var locked := false

var _grab := false
var _grab_y := 0.0
var _grab_h := 0.0
var _last_us := 0
var _pad_on := false
var _squeak_t := 0.0
var _baseline := true  # the pad's first trigger reading after opening only says where the handles are


func setup(s: Dictionary, easier: bool) -> void:
	state = PuzzlePump.let_go(s)  # reopened: the handles start open
	easy = easier
	_baseline = true
	custom_minimum_size = Vector2(360, 300)
	mouse_filter = Control.MOUSE_FILTER_STOP


## The pivot of the cutters on screen.
func pivot() -> Vector2:
	return Vector2((size.x - BAR_W - 16.0) * 0.5, size.y * 0.38)


## Where to grab the handles (scenarios press here).
func grab_point() -> Vector2:
	return pivot() + Vector2(0, 120)


## The mouse y that puts the handles at `h`, for a grab at `from_y` with the
## handles at `from_h` (scenarios drag there).
func y_for(h: float, from_y: float, from_h: float) -> float:
	return from_y + (h - from_h) * TRAVEL_PX


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var b := event as InputEventMouseButton
		_pad_on = false
		_grab = b.pressed
		if b.pressed:
			_grab_y = b.position.y
			_grab_h = float(state.handle)
			_last_us = Time.get_ticks_usec()
		accept_event()
	elif event is InputEventMouseMotion and _grab:
		var m := event as InputEventMouseMotion
		set_handle(_grab_h + (m.position.y - _grab_y) / TRAVEL_PX)
		accept_event()


## The handles to `h` (0 open .. 1 shut), timed by the real clock. `baseline`:
## only where they are (the pad's first reading: a trigger already pulled).
func set_handle(h: float, baseline := false) -> void:
	var now := Time.get_ticks_usec()
	var dt := maxf(0.0, (now - _last_us) / 1000000.0) if _last_us > 0 else 1.0 / 60.0  # the rules cap it (MAX_DT)
	_last_us = now
	if locked or baseline:
		# Opening with the trigger already pulled, or held through a squeak's
		# pause: the handles follow but bite nothing, and stay spoiled until
		# opened again after the pause (a squeeze made in it doesn't count).
		state.handle = clampf(h, 0.0, 1.0)
		state.speed = 0.0
		if not locked:
			state.armed = float(state.handle) <= PuzzlePump.OPEN_AT
		queue_redraw()
		return
	state = PuzzlePump.move(state, h, dt, easy)
	if state.last == "squeak":
		_squeak_t = 0.5
		mistake.emit("squeak")
	queue_redraw()


# --- A pad ---------------------------------------------------------------------

## The right trigger: how far it's pulled is how shut the handles are.
func pad_axis(value: float) -> void:
	_pad_on = true
	set_handle(value, _baseline)
	_baseline = false


func pad_move(_d: Vector2i) -> void:
	pass


func pad_pick() -> void:
	pass


func pad_back() -> void:
	pass


func _process(delta: float) -> void:
	_squeak_t = maxf(0.0, _squeak_t - delta)
	if not _grab and not _pad_on and float(state.handle) > 0.0:
		state = PuzzlePump.let_go(state)  # let go: they spring open
	# Held still, the strain eases off (as the next move's smoothing would say).
	if float(state.speed) > 0.01 and Time.get_ticks_usec() - _last_us > 30000:
		state.speed = float(state.speed) * exp(-delta / PuzzlePump.SPEED_TIME)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.11, 0.13))
	var shake := Vector2(sin(_squeak_t * 90.0) * 7.0 * _squeak_t, 0)
	var pv := pivot() + shake
	var h := float(state.handle)
	var half := deg_to_rad(lerpf(OPEN_ANGLE, SHUT_ANGLE, h))
	# The chain link the jaws bite: an oval, notched as deep as the bite.
	var link := pv + Vector2(0, -78)
	draw_arc(link, 20.0, 0.0, TAU, 32, LINK, 8.0)
	var bite := float(state.bite) / PuzzlePump.BITES
	if bite > 0.0:  # the jaws bite in from both sides: dark notches, deeper each bite
		for side in [-1.0, 1.0]:
			var edge := link + Vector2(side * 25.0, 0)
			draw_colored_polygon(PackedVector2Array([edge + Vector2(0, -7), edge + Vector2(0, 7),
				edge + Vector2(-side * 14.0 * bite, 0)]), Color(0.1, 0.11, 0.13))
	# The jaws (short, above the pivot) and the handles (long, below).
	for side in [-1.0, 1.0]:
		var jaw := pv + Vector2(sin(-side * half * 0.6), -1).normalized() * 62.0
		draw_line(pv, jaw, STEEL, 10.0)
		var end := pv + Vector2(sin(side * half), cos(half)) * 170.0
		var mid := pv + Vector2(sin(side * half), cos(half)) * 60.0
		draw_line(pv, mid, STEEL, 9.0)
		draw_line(mid, end, GRIP, 14.0)
	draw_circle(pv, 9.0, Color(0.4, 0.42, 0.46))
	# Bite pips: a filled square per bite (half-filled after a slip).
	for i in PuzzlePump.BITES:
		var at := Vector2(16 + i * 22, size.y - 26)
		draw_rect(Rect2(at, Vector2(16, 16)), Color(1, 1, 1, 0.5), false, 2.0)
		var f := clampf(float(state.bite) - i, 0.0, 1.0)
		if f > 0.0:
			draw_rect(Rect2(at, Vector2(16 * f, 16)), Color(0.95, 0.85, 0.3))
	# The strain bar, with a spring above it coiling tighter as it rises.
	var st := clampf(PuzzlePump.strain(state, easy), 0.0, 1.4)
	var bx := size.x - BAR_W - 8.0
	var bh := size.y - 60.0
	var top := 40.0
	draw_rect(Rect2(bx, top, BAR_W, bh), Color(0.16, 0.16, 0.19))
	var line_y := top + bh * (1.0 - 1.0 / 1.4)
	var fill := st / 1.4
	var col := Color(0.4, 0.85, 0.45) if st < PuzzlePump.WARN else (Color(1.0, 0.75, 0.2) if st < 1.0 else Color(1.0, 0.3, 0.25))
	draw_rect(Rect2(bx, top + bh * (1.0 - fill), BAR_W, bh * fill), col)
	draw_line(Vector2(bx - 4, line_y), Vector2(bx + BAR_W + 4, line_y), Color(1, 1, 1, 0.9), 2.0)  # the limit
	draw_rect(Rect2(bx, top, BAR_W, bh), Color(1, 1, 1, 0.4), false, 1.5)
	var coils := 3 + int(st * 4.0)
	var spring := PackedVector2Array()
	for k in coils * 2 + 1:
		spring.append(Vector2(bx + (2.0 if k % 2 == 0 else BAR_W - 2.0), 8.0 + 24.0 * k / float(coils * 2)))
	draw_polyline(spring, Color(0.85, 0.85, 0.9), 2.0)
	if _squeak_t > 0.0:  # a squeak: little lines bursting from the pivot
		for i in 8:
			var a := TAU * i / 8.0
			draw_line(pv + Vector2(cos(a), sin(a)) * 16.0, pv + Vector2(cos(a), sin(a)) * (16.0 + 40.0 * _squeak_t), Color(1, 0.9, 0.4, _squeak_t * 2.0), 3.0)
	if _pad_on:
		draw_arc(pv + Vector2(0, 150), 12.0, 0.0, TAU, 16, Color(1, 0.9, 0.3), 2.0)
