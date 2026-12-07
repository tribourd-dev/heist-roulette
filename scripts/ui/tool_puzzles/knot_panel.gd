class_name KnotPanel
extends CanvasLayer
## The knot's panel (#635): PuzzleKnot drawn in code (placeholder art,
## docs/ASSET_MANIFEST.md), small, under the crosshair, while the host has a
## tie paused at its knot. Unlike the tool puzzles' panel the mouse stays
## captured: a flick of it (its relative motion, swallowed here so the view
## doesn't turn) is a move, as is an arrow key, the D-pad or the left stick.
## The player stands still while it's up (player.gd; the arrows also walk).
##
## Shows the rope, the three moves as arrows in tonight's order (done ones
## ticked, the next one pulsing) and the slack bar, the hostage's wriggle.
## `result()` says how it ended ("tight", "slip") for the player to send.

const W := 340.0
const H := 150.0
## A flick is the mouse's travel within this long (s).
const FLICK_WINDOW := 0.15
## After a flick, motion is ignored this long (the same swipe isn't two).
const FLICK_REST := 0.12
## ... and motion back the other way this long (the hand coming home, #635 review).
const RETURN_REST := 0.25
## Motion is ignored this long after it opens (the aim still settling).
const OPEN_REST := 0.2
const ROPE := Color(0.85, 0.72, 0.45)

var state := {}
var easy := false

var _open := false
var _acc := Vector2.ZERO
var _acc_t := 0.0
var _rest := 0.0
var _back := 0.0  # s left ignoring motion against `_last`
var _last := Vector2.ZERO  # the last flick's direction
var _stick_on := false
var _shake := 0.0
var _done_t := 0.0
var _draw_node: Control


func _ready() -> void:
	layer = 5
	_draw_node = Control.new()
	_draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_node.draw.connect(_paint)
	add_child(_draw_node)
	visible = false


func is_open() -> bool:
	return _open


## Start the knot (`s`: PuzzleKnot.make's).
func open(s: Dictionary, easier: bool) -> void:
	state = s
	easy = easier
	_open = true
	_acc = Vector2.ZERO
	_acc_t = 0.0
	_rest = OPEN_REST
	_back = 0.0
	_last = Vector2.ZERO
	_done_t = 0.0
	# A stick already pushed (it also walks) has to come back to the middle first.
	_stick_on = Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)).length() > 0.3
	visible = true


func close() -> void:
	_open = false
	visible = false


## "tight", "slip", or "" while it's still being tied.
func result() -> String:
	if state.is_empty():
		return ""
	if PuzzleKnot.tight(state):
		return "tight"
	return "slip" if PuzzleKnot.slipped(state) else ""


## A move (the panel's input, and tests).
func play(move: String) -> void:
	if not _open or PuzzleKnot.over(state) or move == "":
		return
	state = PuzzleKnot.flick(state, move, easy)
	if state.last in ["wrong", "slip"]:
		_shake = 1.0
	_rest = FLICK_REST
	_back = RETURN_REST
	_last = PuzzleKnot.vector_of(move)


func _process(delta: float) -> void:
	if not _open:
		return
	if not PuzzleKnot.over(state):
		state = PuzzleKnot.tick(state, delta, easy)
		if state.last == "slip":
			_shake = 1.0
	else:
		_done_t += delta
	_rest = maxf(0.0, _rest - delta)
	_back = maxf(0.0, _back - delta)
	_acc_t += delta
	if _acc_t > FLICK_WINDOW:
		_acc = Vector2.ZERO  # too slow to be a flick: start again
		_acc_t = 0.0
	_shake = maxf(0.0, _shake - delta * 3.0)
	_layout()
	_draw_node.queue_redraw()


func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()  # the view holds still while you tie
		var rel := (event as InputEventMouseMotion).relative
		if _rest > 0.0 or (_back > 0.0 and rel.dot(_last) < 0.0):
			return  # the same swipe, or the hand coming back from it
		if _acc == Vector2.ZERO:
			_acc_t = 0.0
		_acc += rel
		if _acc.length() >= PuzzleKnot.FLICK_PX:
			var m := PuzzleKnot.move_of(_acc)
			_acc = Vector2.ZERO
			play(m)
		return
	if event is InputEventJoypadMotion:
		var j := event as InputEventJoypadMotion
		if j.axis != JOY_AXIS_LEFT_X and j.axis != JOY_AXIS_LEFT_Y:
			return
		var stick := Vector2(Input.get_joy_axis(j.device, JOY_AXIS_LEFT_X), Input.get_joy_axis(j.device, JOY_AXIS_LEFT_Y))
		stick[j.axis] = j.axis_value  # this event's own value (it may not be in Input yet)
		if stick.length() > 0.6 and not _stick_on:
			_stick_on = true
			play(PuzzleKnot.move_of(stick))
		elif stick.length() < 0.3:
			_stick_on = false
		get_viewport().set_input_as_handled()
		return
	if event.is_echo():
		return
	for pair in [["ui_up", "over"], ["ui_down", "under"], ["ui_right", "through"]]:
		if event.is_action_pressed(pair[0]):
			play(pair[1])
			get_viewport().set_input_as_handled()
			return


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280, 720)
	_draw_node.position = Vector2((vp.x - W) / 2.0, vp.y * 0.62) + Vector2(sin(Time.get_ticks_msec() * 0.06) * 6.0 * _shake, 0)
	_draw_node.size = Vector2(W, H)


func _paint() -> void:
	var c := _draw_node
	var font := c.get_theme_default_font()
	c.draw_rect(Rect2(Vector2.ZERO, Vector2(W, H)), Color(0.09, 0.1, 0.12, 0.9))
	c.draw_rect(Rect2(Vector2.ZERO, Vector2(W, H)), Color(1, 1, 1, 0.15), false, 1.0)
	var seq: Array = state.get("seq", [])
	var done := int(state.get("done", 0))
	# The rope: across the top, a loop forming as the moves go in.
	var y := 34.0
	var wr := sin(Time.get_ticks_msec() * 0.02) * 3.0 * float(state.get("slack", 0.0))  # the wriggle
	var rope := PackedVector2Array()
	for k in 25:
		var x := 20.0 + k * (W - 40.0) / 24.0
		rope.append(Vector2(x, y + sin(k * 0.9) * 4.0 + wr))
	c.draw_polyline(rope, ROPE, 6.0, true)
	if done > 0:
		c.draw_arc(Vector2(W / 2.0, y), 8.0 + done * 4.0, 0.0, TAU * done / 3.0, 24, ROPE, 5.0)
	# The three moves, in order.
	for i in seq.size():
		var at := Vector2(W / 2.0 + (i - 1) * 90.0, 82.0)
		var move: String = seq[i]
		var col := Color(0.55, 0.9, 0.55) if i < done else (Color(1, 0.9, 0.3) if i == done else Color(0.6, 0.6, 0.65))
		var r := 20.0 * (1.0 + (0.12 * sin(Time.get_ticks_msec() * 0.012) if i == done else 0.0))
		c.draw_circle(at, r + 4.0, Color(0, 0, 0, 0.4))
		var v := PuzzleKnot.vector_of(move)
		var side := Vector2(-v.y, v.x)
		c.draw_line(at - v * r * 0.7, at + v * r * 0.6, col, 6.0)
		c.draw_colored_polygon(PackedVector2Array([at + v * r, at + v * r * 0.25 + side * r * 0.55, at + v * r * 0.25 - side * r * 0.55]), col)
		var word: String = {"over": tr("Over"), "under": tr("Under"), "through": tr("Through")}[move]
		var ws := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		c.draw_string(font, at + Vector2(-ws.x / 2.0, r + 16.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
		if i < done:
			c.draw_line(at + Vector2(-8, 0), at + Vector2(-2, 7), Color(1, 1, 1), 3.0)
			c.draw_line(at + Vector2(-2, 7), at + Vector2(9, -7), Color(1, 1, 1), 3.0)
	# The slack bar: the hostage wriggling loose.
	var slack := float(state.get("slack", 0.0))
	var bar := Rect2(20, H - 22, W - 40, 10)
	c.draw_rect(bar, Color(0.2, 0.2, 0.24))
	var fill := Color(0.4, 0.8, 0.45).lerp(Color(1.0, 0.3, 0.25), slack)
	c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * slack, bar.size.y)), fill)
	c.draw_rect(bar, Color(1, 1, 1, 0.35), false, 1.0)
	var res := result()
	if res != "":
		var text := tr("Tight!") if res == "tight" else tr("It slipped!")
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
		c.draw_string(font, Vector2((W - ts.x) / 2.0, y + 7.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
			Color(0.6, 1, 0.6) if res == "tight" else Color(1, 0.5, 0.4))
