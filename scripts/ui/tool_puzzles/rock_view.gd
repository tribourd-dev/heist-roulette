class_name RockView
extends Control
## The drill's jam (#637): PuzzleRock drawn in code (placeholder art,
## docs/ASSET_MANIFEST.md). The lock plate with the bit stuck in it and the
## drill swinging on it; arrows at both ends show where to swing to, and a pip
## per notch loosened (filled diamonds: a shape, not only a colour). Hold the
## button and drag left and right. A pad: the left stick (or the D-pad and
## arrows) swings it, at a pace that never clanks.

signal mistake(kind: String)

## Pixels of drag from one end of the swing to the other.
const SWING_PX := 180.0
## A pad swings at most this much of the swing (-1..1) a second.
const PAD_RATE := 7.0
const DEAD_ZONE := 0.3
const PLATE := Color(0.42, 0.44, 0.48)
const DRILL := Color(0.95, 0.7, 0.2)

var state := {}
var easy := false
var locked := false

var _down := false
var _t := 0.0
var _pad_to := 0.0
var _pad_on := false
var _clank_t := 0.0
var _notch_t := 0.0


func setup(s: Dictionary, easier: bool) -> void:
	easy = easier
	state = PuzzleRock.with_easy(s, easier)
	state.left_end = -1000.0  # kept from an earlier opening, its time was on that view's clock (#637 review)
	custom_minimum_size = Vector2(360, 260)
	mouse_filter = Control.MOUSE_FILTER_STOP


## Where the drill's handle is drawn for swing place `pos` (scenarios drag from it).
func handle_at(pos: float) -> Vector2:
	return pivot() + Vector2(pos * SWING_PX / 2.0, 70.0)


func pivot() -> Vector2:
	return Vector2(size.x / 2.0, size.y * 0.32)


## Swing to `pos` (input of any kind ends here).
func swing(pos: float) -> void:
	if locked:
		return
	state = PuzzleRock.swing_to(state, pos, _t, easy)
	match str(state.last):
		"clank":
			_clank_t = 0.5
			mistake.emit("clank")
		"notch", "free":
			_notch_t = 0.35
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_down = (event as InputEventMouseButton).pressed
		_pad_on = false
		accept_event()
	elif event is InputEventMouseMotion and _down:
		swing(float(state.pos) + (event as InputEventMouseMotion).relative.x / (SWING_PX / 2.0))
		accept_event()


## The left stick (the panel's): its sideways push is where to swing to.
func pad_stick(v: Vector2) -> void:
	_pad_on = absf(v.x) >= DEAD_ZONE
	if _pad_on:
		_pad_to = signf(v.x)


## The D-pad or the arrows: swing to that end.
func pad_move(d: Vector2i) -> void:
	if d.x != 0:
		_pad_on = true
		_pad_to = float(d.x)


func pad_pick() -> void:
	pass


func pad_back() -> void:
	pass


func _process(delta: float) -> void:
	_t += delta
	_clank_t = maxf(0.0, _clank_t - delta)
	_notch_t = maxf(0.0, _notch_t - delta)
	if _pad_on and not state.is_empty() and not PuzzleRock.solved(state):
		var pos := float(state.pos)
		var next := move_toward(pos, _pad_to, PAD_RATE * delta)
		if next != pos:
			swing(next)
	queue_redraw()


func _draw() -> void:
	if state.is_empty():
		return
	var font := get_theme_default_font()
	var shake := Vector2(sin(_t * 90.0) * 7.0 * _clank_t, 0)
	var c := pivot() + shake
	# The door and its lock plate, the bit's hole.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.13, 0.15))
	draw_rect(Rect2(c - Vector2(70, 50), Vector2(140, 100)), PLATE)
	draw_rect(Rect2(c - Vector2(70, 50), Vector2(140, 100)), Color(1, 1, 1, 0.25), false, 2.0)
	for k in [Vector2(-58, -38), Vector2(58, -38), Vector2(-58, 38), Vector2(58, 38)]:
		draw_circle(c + k, 4.0, Color(0.25, 0.26, 0.3))
	# The drill: from the bit in the plate down to its handle, swinging.
	var pos := float(state.pos)
	var hand := handle_at(pos) + shake
	var dir := (hand - c).normalized()
	var side := Vector2(-dir.y, dir.x)
	draw_line(c, c + dir * 26.0, Color(0.75, 0.75, 0.8), 6.0)  # the bit
	var body := PackedVector2Array([c + dir * 24.0 + side * 18.0, c + dir * 24.0 - side * 18.0, hand - side * 12.0, hand + side * 12.0])
	draw_colored_polygon(body, DRILL if _clank_t <= 0.0 else Color(1, 0.4, 0.3))
	draw_polyline(body + PackedVector2Array([body[0]]), Color(0, 0, 0, 0.5), 2.0)
	draw_circle(hand, 13.0, Color(0.2, 0.2, 0.22))
	draw_circle(c, 7.0, Color(0.15, 0.15, 0.17))
	# Where to swing to: arrows at both ends, the next one bright.
	var y := c.y + 70.0
	var want := -int(state.side) if int(state.side) != 0 else 0
	for e in [-1, 1]:
		var tip := Vector2(pivot().x + e * (SWING_PX / 2.0 + 34.0), y)
		var col := Color(1, 0.9, 0.3) if want == e or want == 0 else Color(1, 1, 1, 0.25)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-e * 16, -11), tip + Vector2(-e * 16, 11)]), col)
	# The notches loosened.
	var need := int(state.get("need", PuzzleRock.SWINGS))
	for i in need:
		var at := Vector2(size.x / 2.0 + (i - (need - 1) / 2.0) * 30.0, size.y - 46.0)
		var pts := PackedVector2Array([at + Vector2(0, -9), at + Vector2(9, 0), at + Vector2(0, 9), at + Vector2(-9, 0)])
		if i < int(state.swings):
			draw_colored_polygon(pts, Color(0.5, 1, 0.55))
		else:
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 1, 1, 0.4), 2.0)
	var text := ""
	var col := Color(0.85, 0.85, 0.9)
	if PuzzleRock.solved(state):
		text = tr("It's free!")
		col = Color(0.6, 1, 0.6)
	elif _clank_t > 0.0:
		text = tr("CLANK! Easy does it")
		col = Color(1, 0.5, 0.4)
	elif _notch_t > 0.0:
		text = tr("It gives a little…")
		col = Color(0.6, 1, 0.6)
	if text != "":
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
		draw_string(font, Vector2((size.x - ts.x) / 2.0, size.y - 14.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
