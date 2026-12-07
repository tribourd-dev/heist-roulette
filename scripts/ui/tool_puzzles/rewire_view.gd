class_name RewireView
extends WiresView
## Rewiring a ripped-out phone (#633): the wires view with PuzzleRewire's 6
## pairs, and a strip under it with the phone's cradle and the handset dangling
## on its cord. Once every wire is in, drag the handset onto the cradle; let go
## short and it clatters and swings back. Placeholder art drawn in code
## (docs/ASSET_MANIFEST.md). A pad: the wires as WiresView; then A picks the
## handset up, the stick or D-pad moves it a step, A lets go, B puts it back.

## The handset strip's height under the wires.
const STRIP := 100.0
const GRAB_R := 34.0
const PAD_STEP := 30.0

var _held := false
var _hand := Vector2.INF  # where the handset is while held
var _swing_t := 0.0


func setup(s: Dictionary, easier: bool) -> void:
	super(s, easier)
	custom_minimum_size = Vector2(360, PuzzleRewire.PAIRS * 46.0 + STRIP)


func wires_height() -> float:
	return size.y - STRIP


## Where the cradle is (scenarios drag the handset here).
func cradle_pos() -> Vector2:
	return Vector2(size.x * 0.72, size.y - STRIP * 0.5)


## Where the handset hangs when nobody holds it.
func rest_pos() -> Vector2:
	return Vector2(size.x * 0.3, size.y - STRIP * 0.3)


## Where the handset is now.
func handset_pos() -> Vector2:
	if bool(state.get("clipped", false)):
		return cradle_pos()
	if _held and _hand != Vector2.INF:
		return _hand
	return rest_pos() + Vector2(sin(_swing_t * 14.0) * 26.0 * _swing_t, 0)


func _gui_input(event: InputEvent) -> void:
	if not PuzzleRewire.wired(state):
		super(event)
		return
	if event is InputEventMouseMotion:
		_mouse = (event as InputEventMouseMotion).position
		if _held:
			_hand = _mouse
		queue_redraw()
		accept_event()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var b := event as InputEventMouseButton
		_mouse = b.position
		_pad_on = false
		if b.pressed:
			if not locked and not bool(state.clipped) and b.position.distance_to(handset_pos()) <= GRAB_R:
				_held = true
				_hand = b.position
		elif _held:
			let_go(b.position)
		accept_event()
		queue_redraw()


## Let go of the handset at `p` (on the cradle, or short of it).
func let_go(p: Vector2) -> void:
	_held = false
	_hand = Vector2.INF
	if locked:
		return
	state = PuzzleRewire.drop(state, p.distance_to(cradle_pos()) / maxf(size.x, 1.0), easy)
	if state.last == "clatter":
		_swing_t = 0.8
		mistake.emit("clatter")
	queue_redraw()


func pad_move(d: Vector2i) -> void:
	if not PuzzleRewire.wired(state):
		super(d)
		return
	_pad_on = true
	if _held:
		_hand += Vector2(d) * PAD_STEP
		_hand = _hand.clamp(Vector2.ZERO, size)
	queue_redraw()


func pad_pick() -> void:
	if not PuzzleRewire.wired(state):
		super()
		return
	_pad_on = true
	if locked or bool(state.clipped):
		return
	if not _held:
		_held = true
		_hand = handset_pos()
	else:
		let_go(_hand)
	queue_redraw()


func pad_back() -> void:
	if not PuzzleRewire.wired(state):
		super()
		return
	_held = false  # put it back down where it hangs: no clatter
	_hand = Vector2.INF
	queue_redraw()


func _process(delta: float) -> void:
	super(delta)
	if _swing_t > 0.0:
		_swing_t = maxf(0.0, _swing_t - delta)
		queue_redraw()


func _draw() -> void:
	super()
	var top := wires_height()
	draw_line(Vector2(8, top + 4), Vector2(size.x - 8, top + 4), Color(1, 1, 1, 0.15), 1.0)
	var wired := PuzzleRewire.wired(state)
	# The phone's body and its cradle (two prongs).
	var cr := cradle_pos()
	draw_rect(Rect2(cr + Vector2(-46, 6), Vector2(92, STRIP * 0.4)), Color(0.3, 0.3, 0.34))
	var ring := Color(1, 0.9, 0.3, 0.9) if wired and not bool(state.clipped) else Color(1, 1, 1, 0.25)
	draw_line(cr + Vector2(-30, 6), cr + Vector2(-30, -6), Color(0.55, 0.55, 0.6), 5.0)
	draw_line(cr + Vector2(30, 6), cr + Vector2(30, -6), Color(0.55, 0.55, 0.6), 5.0)
	var r := (PuzzleRewire.EASY_CLIP_R if easy else PuzzleRewire.CLIP_R) * size.x
	draw_arc(cr, r, 0.0, TAU, 32, ring, 2.0)
	# The cord from the phone to the handset, then the handset.
	var hs := handset_pos()
	var cord_from := cr + Vector2(-46, 20)
	var mid := (cord_from + hs) / 2.0 + Vector2(0, 30)
	var cord := PackedVector2Array()
	for k in 13:
		var t := k / 12.0
		cord.append(cord_from.lerp(mid, t).lerp(mid.lerp(hs, t), t) + Vector2(0, sin(t * 30.0) * 3.0))
	draw_polyline(cord, Color(0.2, 0.2, 0.22), 3.0)
	var c := Color(0.95, 0.85, 0.3) if wired else Color(0.5, 0.5, 0.5)
	draw_line(hs + Vector2(-26, 0), hs + Vector2(26, 0), c, 10.0)
	draw_circle(hs + Vector2(-28, 4), 11.0, c)
	draw_circle(hs + Vector2(28, 4), 11.0, c)
	if _pad_on and wired and not bool(state.clipped):
		draw_arc(hs, GRAB_R, 0.0, TAU, 24, Color(1, 0.9, 0.3), 3.0)
