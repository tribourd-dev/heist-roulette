class_name SafeDialPanel
extends CanvasLayer
## The safe by ear's dial (#637): drawn in code (placeholder art,
## docs/ASSET_MANIFEST.md), small, under the crosshair, while you listen at a
## safe (SafeEar). Like the knot's panel the mouse stays captured: its sideways
## motion (swallowed here, so the view holds still) turns the dial, as does the
## right stick (the look stick, as bound). Each tumbler turns one way (the arrow): turning it that way is
## reported to the host (Safe.request_dial_turn) a few times a second, and the
## host turns the dial while it hears so. A thin waveform strip under the dial
## shows what you'd hear: a spike at the click, a jagged mess when noise masks
## it (for players who can't hear it).

const W := 300.0
const H := 170.0
const DIAL_R := 42.0
## How often a turn is reported (s), and the motion (px) in that time that counts as turning.
const SEND_EVERY := 0.1
const MIN_PX := 4.0
## The right stick past this turns the dial.
const STICK_ON := 0.35
## Pixels of mouse motion per full turn of the drawing.
const PX_PER_TURN := 600.0
const SAMPLES := 90

var dir := 1
var masked := false
var clicking := false

var _open := false
var _provider: Node
var _moved := 0.0  # net px towards `dir` since the last report (a wiggle nets nothing, #637 review)
var _send_t := 0.0
var _rot := 0.0
var _wave := PackedFloat32Array()
var _spike := 0.0
var _was_clicking := false
var _sent := 0
var _draw_node: Control


func _ready() -> void:
	layer = 5
	_draw_node = Control.new()
	_draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_node.draw.connect(_paint)
	add_child(_draw_node)
	_wave.resize(SAMPLES)
	visible = false


## Does this player turn the dial by hand? Not with "Hold instead" on (#628): then
## the dial turns itself as before and only the clicks are pressed (#637 review).
static func wanted() -> bool:
	return not bool(Settings.get_value("puzzle_hold_instead"))


func is_open() -> bool:
	return _open


## Start listening at `provider` (the Safe): it turns by hand from now on.
func open(provider: Node) -> void:
	_open = true
	_provider = provider
	_moved = 0.0
	_send_t = 0.0
	_sent = 0
	_wave.fill(0.0)
	visible = true
	if _provider != null and _provider.has_method("request_dial_by_hand"):
		_provider.request_dial_by_hand.rpc_id(1)


func close() -> void:
	_open = false
	visible = false
	_provider = null


## The host's status of our listening (SafeEar.hold_status).
func update(status: Dictionary) -> void:
	dir = int(status.get("dial", 1))
	masked = bool(status.get("masked", false))
	clicking = status.has("knot")
	if clicking and not _was_clicking:
		_spike = 1.0  # the click
	_was_clicking = clicking


## Turns reported so far (tests).
func sent() -> int:
	return _sent


## Motion of `px` (screen x) on the dial: mouse or stick.
func move(px: float) -> void:
	_rot += px / PX_PER_TURN * TAU
	_moved += px * float(dir)


func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()  # the view holds still while you turn the dial
		move((event as InputEventMouseMotion).relative.x)


func _process(delta: float) -> void:
	if not _open:
		return
	var stick := Input.get_axis("look_left", "look_right")  # any pad, as bound (#637 review)
	if absf(stick) >= STICK_ON:
		move(stick * 400.0 * delta)
	_send_t += delta
	if _send_t >= SEND_EVERY:
		_send_t = 0.0
		if _moved >= MIN_PX and not clicking and is_instance_valid(_provider):
			_provider.request_dial_turn.rpc_id(1, dir)
			_sent += 1
		_moved = 0.0
	# The waveform: what you'd hear, scrolling left.
	var v := randf_range(-0.08, 0.08)
	if masked:
		v = randf_range(-0.9, 0.9)
	elif _spike > 0.0:
		v = (1.0 if int(_spike * 20.0) % 2 == 0 else -1.0) * _spike
	_spike = maxf(0.0, _spike - delta * 3.0)
	for i in SAMPLES - 1:
		_wave[i] = _wave[i + 1]
	_wave[SAMPLES - 1] = v
	var vp := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280, 720)
	_draw_node.position = Vector2((vp.x - W) / 2.0, vp.y - H - 36.0)  # below the HUD's needle gauge
	_draw_node.size = Vector2(W, H)
	_draw_node.queue_redraw()


func _paint() -> void:
	var c := _draw_node
	c.draw_rect(Rect2(Vector2.ZERO, Vector2(W, H)), Color(0.09, 0.1, 0.12, 0.88))
	c.draw_rect(Rect2(Vector2.ZERO, Vector2(W, H)), Color(1, 1, 1, 0.15), false, 1.0)
	# The dial: numbers as ticks, turning with your hand.
	var at := Vector2(W / 2.0, 78.0)
	c.draw_circle(at, DIAL_R + 4.0, Color(0.15, 0.15, 0.17))
	c.draw_circle(at, DIAL_R, Color(0.55, 0.56, 0.6))
	for i in 20:
		var a := _rot + TAU * i / 20.0
		var long := i % 5 == 0
		c.draw_line(at + Vector2(cos(a), sin(a)) * (DIAL_R - (10.0 if long else 5.0)), at + Vector2(cos(a), sin(a)) * DIAL_R,
			Color(0.1, 0.1, 0.12), 3.0 if long else 1.5)
	c.draw_circle(at, 10.0, Color(0.3, 0.3, 0.33))
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -DIAL_R - 10), at + Vector2(-6, -DIAL_R - 20), at + Vector2(6, -DIAL_R - 20)]), Color(1, 0.85, 0.3))
	# Which way: a curved arrow beside the dial.
	var side := float(dir)
	var col := Color(1, 0.9, 0.3) if not clicking else Color(1, 1, 1, 0.3)
	var arc_c := at
	var r := DIAL_R + 22.0
	var a0 := -PI / 2.0 - 0.6 * side
	var a1 := -PI / 2.0 + 0.6 * side
	c.draw_arc(arc_c, r, minf(a0, a1), maxf(a0, a1), 16, col, 4.0)
	var tip := arc_c + Vector2(cos(a1), sin(a1)) * r
	var tang := Vector2(-sin(a1), cos(a1)) * side
	c.draw_colored_polygon(PackedVector2Array([tip + tang * 12.0, tip + Vector2(cos(a1), sin(a1)) * 8.0, tip - Vector2(cos(a1), sin(a1)) * 8.0]), col)
	# The waveform strip.
	var strip := Rect2(14, H - 34, W - 28, 24)
	c.draw_rect(strip, Color(0.05, 0.08, 0.07))
	var pts := PackedVector2Array()
	for i in SAMPLES:
		pts.append(Vector2(strip.position.x + strip.size.x * i / (SAMPLES - 1), strip.get_center().y - _wave[i] * strip.size.y * 0.5))
	var wc := Color(1, 0.45, 0.35) if masked else (Color(0.5, 1, 0.55) if clicking else Color(0.45, 0.8, 1.0))
	c.draw_polyline(pts, wc, 1.5, true)
