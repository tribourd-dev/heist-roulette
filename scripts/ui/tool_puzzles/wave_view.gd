class_name WaveView
extends Control
## The jammer's view (#636): PuzzleWave drawn in code (placeholder art,
## docs/ASSET_MANIFEST.md). The jammer's screen shows the camera's signal (a
## thick solid red wave, fuzzy) and yours over it (a thin dotted blue one: a
## shape as well as a colour); signal bars say how close they are, a ring fills
## while they match, and a bar runs down to the feedback whine. Below, two
## knobs, SPEED and HEIGHT: drag one (sideways or up and down) or scroll on it.
## A pad: the left stick turns them (sideways speed, up and down height), the
## D-pad or the arrow keys a notch at a time.

signal mistake(kind: String)

const SCREEN_H := 190.0
## The screen's top strip, above the waves.
const HEADER := 38.0
const KNOB_R := 34.0
## Pixels of drag that turn a knob from one end to the other.
const KNOB_TRAVEL := 220.0
const WHEEL_STEP := 0.02
const PAD_STEP := 0.02
## A knob's turn a second with the stick all the way over.
const STICK_RATE := 0.5
const DEAD_ZONE := 0.35
const CAMERA := Color(1.0, 0.42, 0.35)
const MINE := Color(0.45, 0.8, 1.0)
const SCREEN := Color(0.06, 0.1, 0.09)

var state := {}
var easy := false
var locked := false
## A guard's warning nearby (the panel's): the whine's clock waits (#379).
var paused := false

var _drag := ""  # the knob being dragged
var _stick := Vector2.ZERO
var _t := 0.0  # the waves' clock (drawing only)
var _whine_t := 0.0


func setup(s: Dictionary, easier: bool) -> void:
	state = s
	easy = easier
	custom_minimum_size = Vector2(360, 320)
	mouse_filter = Control.MOUSE_FILTER_STOP


## Where knob `k` is drawn (scenarios drag it).
func knob_center(k: String) -> Vector2:
	var y := SCREEN_H + (size.y - SCREEN_H) / 2.0 + 6.0
	return Vector2(size.x * (0.3 if k == "speed" else 0.7), y)


func knob_at(p: Vector2) -> String:
	for k in PuzzleWave.KNOBS:
		if p.distance_to(knob_center(k)) <= KNOB_R + 12.0:
			return k
	return ""


## Turn knob `k` to `value` (input of any kind ends here).
func turn(k: String, value: float) -> void:
	if locked or k == "":
		return
	state = PuzzleWave.turn(state, k, value)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var b := event as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_LEFT:
			_drag = knob_at(b.position) if b.pressed else ""
			accept_event()
		elif b.pressed and b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var k := knob_at(b.position)
			if k != "":
				turn(k, float(state.knob[k]) + (WHEEL_STEP if b.button_index == MOUSE_BUTTON_WHEEL_UP else -WHEEL_STEP))
				accept_event()
	elif event is InputEventMouseMotion and _drag != "":
		var rel := (event as InputEventMouseMotion).relative
		turn(_drag, float(state.knob[_drag]) + (rel.x - rel.y) / KNOB_TRAVEL)  # right or up turns it up
		accept_event()


## The left stick (the panel's): sideways turns speed, up and down height.
func pad_stick(v: Vector2) -> void:
	_stick = v


## The D-pad or the arrows: a notch.
func pad_move(d: Vector2i) -> void:
	if d.x != 0:
		turn("speed", float(state.knob.speed) + PAD_STEP * d.x)
	if d.y != 0:
		turn("height", float(state.knob.height) - PAD_STEP * d.y)  # up is higher


func pad_pick() -> void:
	pass


func pad_back() -> void:
	pass


func _process(delta: float) -> void:
	_t += delta
	_whine_t = maxf(0.0, _whine_t - delta)
	if state.is_empty():
		return
	# A dead zone per axis: pushing up for height doesn't drift the speed.
	if absf(_stick.x) >= DEAD_ZONE:
		turn("speed", float(state.knob.speed) + _stick.x * STICK_RATE * delta)
	if absf(_stick.y) >= DEAD_ZONE:
		turn("height", float(state.knob.height) - _stick.y * STICK_RATE * delta)
	if not PuzzleWave.over(state) and not paused:
		state = PuzzleWave.tick(state, delta, easy)
		if state.last == "whine":
			_whine_t = 0.6
			mistake.emit("whine")
	queue_redraw()


func _draw() -> void:
	if state.is_empty():
		return
	var font := get_theme_default_font()
	var shake := Vector2(sin(_t * 80.0) * 5.0 * _whine_t, 0)
	var scr := Rect2(Vector2(0, 0) + shake, Vector2(size.x, SCREEN_H - 10.0))
	draw_rect(scr, SCREEN)
	draw_rect(scr, Color(1, 1, 1, 0.2), false, 1.0)
	# A faint grid, the screen's middle line.
	for i in range(1, 8):
		var gx := scr.position.x + scr.size.x * i / 8.0
		draw_line(Vector2(gx, scr.position.y), Vector2(gx, scr.end.y), Color(1, 1, 1, 0.05), 1.0)
	# The waves keep below a header strip (the bars, the ring, the words) and above the timer.
	var top := scr.position.y + HEADER
	var bottom := scr.end.y - 16.0
	var mid := (top + bottom) / 2.0
	var half := (bottom - top) / 2.0 / 0.95  # the tallest wave (PuzzleWave.wave_y) just fits
	draw_line(Vector2(scr.position.x, mid), Vector2(scr.end.x, mid), Color(1, 1, 1, 0.1), 1.0)
	draw_line(Vector2(scr.position.x, top - 4.0), Vector2(scr.end.x, top - 4.0), Color(1, 1, 1, 0.12), 1.0)
	# The camera's wave: thick, solid, a little fuzz on it.
	var n := 90
	var cam := PackedVector2Array()
	for i in n + 1:
		var x := float(i) / n
		var fuzz := sin(i * 12.9898 + _t * 37.0) * 0.025
		var y := PuzzleWave.wave_y(float(state.want.speed), float(state.want.height), x, _t) + fuzz
		cam.append(Vector2(scr.position.x + 8.0 + x * (scr.size.x - 16.0), mid - y * half))
	draw_polyline(cam, CAMERA, 4.0, true)
	# Yours: thin and dotted.
	var prev := Vector2.ZERO
	for i in n + 1:
		var x := float(i) / n
		var y := PuzzleWave.wave_y(float(state.knob.speed), float(state.knob.height), x, _t)
		var p := Vector2(scr.position.x + 8.0 + x * (scr.size.x - 16.0), mid - y * half)
		if i > 0 and i % 2 == 0:
			draw_line(prev, p, MINE, 2.5, true)
		prev = p
	# Signal bars (top left): how close; a ring fills while they match (top right).
	var close := PuzzleWave.closeness(state)
	var lit := ceili(close * 5.0 - 0.01) if close > 0.0 else 0
	var on := PuzzleWave.matched(state, easy)
	for b in 5:
		var bh := 6.0 + b * 4.0
		var r := Rect2(scr.position + Vector2(10 + b * 9, 32 - bh), Vector2(6, bh))
		draw_rect(r, (Color(0.5, 1, 0.55) if on else MINE) if b < lit else Color(1, 1, 1, 0.15))
	var ring_at := Vector2(scr.end.x - 22.0, scr.position.y + 18.0)
	draw_arc(ring_at, 12.0, 0.0, TAU, 24, Color(1, 1, 1, 0.2), 3.0)
	if float(state.held) > 0.0:
		draw_arc(ring_at, 12.0, -PI / 2.0, -PI / 2.0 + TAU * minf(1.0, float(state.held) / PuzzleWave.HOLD), 24, Color(0.5, 1, 0.55), 3.0)
	if PuzzleWave.solved(state):
		_text(font, tr("JAMMED"), Vector2(scr.get_center().x, scr.position.y + 17.0), 20, Color(0.6, 1, 0.6))
	elif bool(state.whined):
		_text(font, tr("FEEDBACK!"), Vector2(scr.get_center().x, scr.position.y + 17.0), 20, Color(1, 0.5, 0.4))
	elif on:
		_text(font, tr("Hold it…"), Vector2(scr.get_center().x, scr.position.y + 17.0), 16, Color(0.6, 1, 0.6))
	# The time to the whine: a bar along the bottom of the screen.
	var left := PuzzleWave.time_left(state, easy) / PuzzleWave.window(easy)
	var bar := Rect2(scr.position + Vector2(8, scr.size.y - 12), Vector2(scr.size.x - 16, 5))
	draw_rect(bar, Color(1, 1, 1, 0.12))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), Color(1, 0.85, 0.3).lerp(Color(1, 0.35, 0.3), 1.0 - left))
	# The knobs.
	for k in PuzzleWave.KNOBS:
		var c := knob_center(k)
		var v := float(state.knob[k])
		draw_arc(c, KNOB_R + 7.0, deg_to_rad(135), deg_to_rad(405), 32, Color(1, 1, 1, 0.15), 3.0)
		draw_arc(c, KNOB_R + 7.0, deg_to_rad(135), deg_to_rad(135 + 270 * v), 32, MINE, 3.0)
		draw_circle(c, KNOB_R, Color(0.2, 0.21, 0.24) if _drag != k else Color(0.28, 0.3, 0.34))
		draw_arc(c, KNOB_R, 0.0, TAU, 32, Color(1, 1, 1, 0.3), 1.5)
		var a := deg_to_rad(135 + 270 * v)
		draw_line(c, c + Vector2(cos(a), sin(a)) * (KNOB_R - 6.0), Color(1, 1, 1), 4.0)
		_text(font, tr("SPEED") if k == "speed" else tr("HEIGHT"), c + Vector2(0, KNOB_R + 24.0), 13, Color(0.85, 0.85, 0.9))


func _text(font: Font, t: String, center: Vector2, fs: int, col: Color) -> void:
	var ts := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_string(font, center - Vector2(ts.x / 2.0, -fs / 3.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
