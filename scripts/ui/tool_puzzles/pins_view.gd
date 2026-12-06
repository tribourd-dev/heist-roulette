class_name PinsView
extends Control
## The lockpicks puzzle's view (#629): PuzzlePins drawn in code (placeholder art,
## docs/ASSET_MANIFEST.md). A cartoon cylinder with springy pins side by side.
## Press on a pin and drag up to push it; let go to try to set it. The binding
## pin is the steady one (the rest sway, loose) and trembles near its height;
## a set pin shows a tick. A pad: the stick picks a pin (pad_move), the right
## trigger pushes it (pad_axis: how far it's pulled is how high), and easing off
## the trigger lets go.

signal mistake(kind: String)

const PIN_WIDTH := 34.0
const PIN_LENGTH := 46.0
const HIT_MARGIN := 18.0
## Mouse travel feels stiffer near the top: lift = raw * (1 - STIFF * raw) / (1 - STIFF).
const STIFF := 0.3
## The trigger counts as let go once it falls this far below its deepest pull.
const TRIGGER_EASE := 0.12
const BOING_TEXT := "Boing!"

var state := {}
var easy := false
var locked := false

var _drag := -1  # the pin being pushed
var _drag_from := 0.0  # the mouse's y where the push began
var _pad_pin := 0
var _pad_on := false
var _trigger_peak := 0.0
var _flop := {}  # pin -> seconds left of its flop wobble
var _boing_t := 0.0
var _set_t := {}  # pin -> seconds left of its click flash
var _t := 0.0


func setup(s: Dictionary, easier: bool) -> void:
	state = s
	easy = easier
	custom_minimum_size = Vector2(360, 300)
	mouse_filter = Control.MOUSE_FILTER_STOP


func pins() -> int:
	return int(state.get("pins", 0))


## The x of pin `i`'s centre.
func pin_x(i: int) -> float:
	return size.x * (0.2 + 0.6 * (i + 0.5) / float(maxi(pins(), 1)))


## The y of a pin's top at lift 0 and at lift 1 (the travel).
func rest_y() -> float:
	return size.y * 0.62


func top_y() -> float:
	return size.y * 0.13


func travel() -> float:
	return rest_y() - top_y()


## Where to grab pin `i` (its top as it stands): scenarios drag from here.
func grab_point(i: int) -> Vector2:
	var lift := float(state.lift[i]) if i >= 0 and i < pins() else 0.0
	return Vector2(pin_x(i), rest_y() - lift * travel() + 10.0)


## The mouse y that pushes pin `i`, grabbed at grab_point, to `lift` (the
## inverse of the stiffness curve; scenarios aim with it).
func aim_y(i: int, lift: float) -> float:
	var target := clampf(lift, 0.0, 1.0) * (1.0 - STIFF)
	# raw * (1 - STIFF * raw) = target -> STIFF raw^2 - raw + target = 0
	var raw := (1.0 - sqrt(maxf(0.0, 1.0 - 4.0 * STIFF * target))) / (2.0 * STIFF)
	var now := float(state.lift[i]) if i >= 0 and i < pins() else 0.0
	return grab_point(i).y + now * travel() - raw * travel()  # begin() counts from the pin's rest


static func stiff(raw: float) -> float:
	var r := clampf(raw, 0.0, 1.0)
	return r * (1.0 - STIFF * r) / (1.0 - STIFF)


func _pin_at(p: Vector2) -> int:
	for i in pins():
		if absf(p.x - pin_x(i)) <= PIN_WIDTH / 2.0 + HIT_MARGIN and p.y >= top_y() - 30.0 and p.y <= size.y:
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var b := event as InputEventMouseButton
		_pad_on = false
		if b.pressed:
			if not locked:
				begin(_pin_at(b.position), b.position.y)
		elif _drag >= 0:
			let_go()
		accept_event()
	elif event is InputEventMouseMotion and _drag >= 0:
		push_to(stiff((_drag_from - (event as InputEventMouseMotion).position.y) / travel()))
		accept_event()


## Start pushing pin `i` (the mouse's y at `from_y`).
func begin(i: int, from_y: float) -> void:
	if i < 0 or locked:
		return
	if state.set[i]:
		return
	if i != PuzzlePins.binding(state):
		_flop[i] = 0.4  # loose: it flops and goes nowhere
		queue_redraw()
		return
	_drag = i
	_drag_from = from_y + float(state.lift[i]) * travel()


## Push the pin being pushed to `lift`.
func push_to(lift: float) -> void:
	if _drag < 0 or locked:
		return
	state = PuzzlePins.push(state, _drag, lift)
	if state.last == "boing":
		_drag = -1
		_boing_t = 0.5
		mistake.emit("boing")
	queue_redraw()


## Let go of the pin being pushed.
func let_go() -> void:
	if _drag < 0:
		return
	var pin := _drag
	_drag = -1
	state = PuzzlePins.release(state, pin)
	if state.last == "set":
		_set_t[pin] = 0.4
		var nxt := PuzzlePins.binding(state)
		if nxt >= 0:
			_pad_pin = nxt if _pad_on else _pad_pin
	queue_redraw()


func pad_move(d: Vector2i) -> void:
	_pad_on = true
	if d.x != 0 and _drag < 0:
		_pad_pin = posmod(_pad_pin + d.x, maxi(pins(), 1))
	queue_redraw()


## The right trigger at `value` (0..1): pulling pushes the picked pin, easing
## off lets go.
func pad_axis(value: float) -> void:
	_pad_on = true
	if locked:
		_trigger_peak = 1.0  # after a boing: wait for the trigger to come all the way back
		return
	if _drag < 0:
		if value > 0.05 and _trigger_peak <= 0.0:
			begin(_pad_pin, 0.0)
			_drag_from = 0.0
			if _drag < 0:
				_trigger_peak = 1.0  # a loose pin: wait for the trigger to come back
				return
		elif value <= 0.05:
			_trigger_peak = 0.0
			return
		else:
			return
	if value > _trigger_peak:
		_trigger_peak = value
		push_to(value)
		if _drag < 0:
			return  # boing
	elif value < _trigger_peak - TRIGGER_EASE or value <= 0.05:
		let_go()
		_trigger_peak = 1.0 if value > 0.05 else 0.0


func pad_pick() -> void:
	_pad_on = true


func pad_back() -> void:
	if _drag >= 0:
		state.lift[_drag] = 0.0
		_drag = -1
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_boing_t = maxf(0.0, _boing_t - delta)
	for d: Dictionary in [_flop, _set_t]:
		for k in d.keys():
			d[k] = float(d[k]) - delta
			if d[k] <= 0.0:
				d.erase(k)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.13, 0.16, 0.92))
	var body := Rect2(Vector2(size.x * 0.12, top_y() - 30.0), Vector2(size.x * 0.76, rest_y() - top_y() + PIN_LENGTH + 40.0))
	draw_rect(body, Color(0.55, 0.45, 0.25))  # the brass cylinder
	draw_rect(body, Color(0, 0, 0, 0.7), false, 3.0)
	var bind := PuzzlePins.binding(state)
	for i in pins():
		var x := pin_x(i)
		var lift := float(state.lift[i])
		var sway := 0.0
		if i != bind and not state.set[i]:
			sway = sin(_t * 5.0 + i) * 2.5  # loose pins sway; the binding one is steady
		if _flop.has(i):
			sway += sin(_flop[i] * 50.0) * 7.0
		if i == bind:
			sway += sin(_t * 70.0) * 4.0 * PuzzlePins.tremble(state, i)  # near its height: it trembles
		var top := rest_y() - lift * travel()
		draw_rect(Rect2(Vector2(x - PIN_WIDTH / 2.0 - 4.0, top_y() - 20.0), Vector2(PIN_WIDTH + 8.0, rest_y() - top_y() + PIN_LENGTH + 24.0)), Color(0.18, 0.15, 0.1))  # the shaft
		# The spring above the pin, squashed as it rises.
		var coil := PackedVector2Array()
		var n := 8
		for k in n + 1:
			var y := lerpf(top_y() - 20.0, top, float(k) / n)
			coil.append(Vector2(x + sway + (8.0 if k % 2 == 0 else -8.0), y))
		draw_polyline(coil, Color(0.8, 0.8, 0.85), 3.0 if i == bind else 2.0, true)
		var pin := Rect2(Vector2(x - PIN_WIDTH / 2.0 + sway, top), Vector2(PIN_WIDTH, PIN_LENGTH))
		var col := Color(0.85, 0.75, 0.35) if not state.set[i] else Color(0.45, 0.85, 0.45)
		if _set_t.has(i):
			col = col.lerp(Color.WHITE, float(_set_t[i]) / 0.4)
		draw_rect(pin, col)
		draw_rect(pin, Color(0, 0, 0, 0.75), false, 2.0)
		if state.set[i]:  # a tick, not only a colour
			var c := Vector2(x, top + 18.0)
			draw_polyline(PackedVector2Array([c + Vector2(-8, 0), c + Vector2(-2, 7), c + Vector2(9, -8)]), Color(0.05, 0.2, 0.05), 3.0, true)
		if easy and not state.set[i]:  # Easier: a faint mark at its height
			var hy := rest_y() - float(state.heights[i]) * travel()
			draw_line(Vector2(x - PIN_WIDTH, hy), Vector2(x + PIN_WIDTH, hy), Color(1, 1, 1, 0.35), 2.0)
	# The pick, under the binding pin, wobbling with it.
	if bind >= 0:
		var px := pin_x(bind)
		var tip_y := rest_y() - float(state.lift[bind]) * travel() + PIN_LENGTH
		var wob := sin(_t * 60.0) * 3.0 * PuzzlePins.tremble(state, bind)
		draw_line(Vector2(size.x * 0.02, rest_y() + PIN_LENGTH + 20.0), Vector2(px, tip_y + 4.0 + wob), Color(0.75, 0.78, 0.85), 5.0, true)
	if _pad_on:
		var at := Vector2(pin_x(_pad_pin), rest_y() + PIN_LENGTH + 22.0)
		draw_arc(at, 12.0, 0.0, TAU, 20, Color(1, 0.9, 0.3), 3.0)
	if _boing_t > 0.0:
		var f := get_theme_default_font()
		draw_string(f, Vector2(size.x * 0.5 - 40.0, top_y() - 34.0 - (0.5 - _boing_t) * 30.0), tr(BOING_TEXT),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.85, 0.3, _boing_t * 2.0))
