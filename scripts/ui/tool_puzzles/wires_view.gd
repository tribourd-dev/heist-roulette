class_name WiresView
extends Control
## The wires puzzle's view (#628): PuzzleWires drawn in code (placeholder art,
## docs/ASSET_MANIFEST.md). Stubs on the left, partners on the right; each end
## has a colour and a shape. Drag a stub onto a partner, or click one then the
## other; a pad moves a cursor (pad_move), picks (pad_pick) and backs off (pad_back).

signal mistake(kind: String)

const END_RADIUS := 14.0
const HIT_RADIUS := 30.0

var state := {}
var easy := false
var locked := false

var _drag := -1  # the stub being dragged (or picked by a click / the pad)
var _mouse := Vector2.ZERO
var _pad_side := 0  # 0: choosing a stub; 1: choosing its partner
var _pad_row := 0
var _pad_on := false  # the pad cursor shows once the pad is used
var _spark_at := Vector2.INF
var _spark_t := 0.0


func setup(s: Dictionary, easier: bool) -> void:
	state = s
	easy = easier
	custom_minimum_size = Vector2(360, 260)
	mouse_filter = Control.MOUSE_FILTER_STOP


func pairs() -> int:
	return int(state.get("pairs", 0))


## The height the wires use (the rewire view keeps a strip under them, #633).
func wires_height() -> float:
	return size.y


func stub_pos(i: int) -> Vector2:
	return Vector2(size.x * 0.16, wires_height() * (i + 0.5) / float(maxi(pairs(), 1)))


func slot_pos(j: int) -> Vector2:
	return Vector2(size.x * 0.84, wires_height() * (j + 0.5) / float(maxi(pairs(), 1)))


func _stub_at(p: Vector2) -> int:
	for i in pairs():
		if p.distance_to(stub_pos(i)) <= HIT_RADIUS and not state.linked[i]:
			return i
	return -1


func _slot_at(p: Vector2) -> int:
	for j in pairs():
		if p.distance_to(slot_pos(j)) <= HIT_RADIUS:
			return j
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = (event as InputEventMouseMotion).position
		queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var b := event as InputEventMouseButton
		_mouse = b.position
		_pad_on = false
		if b.pressed:
			if locked:
				return
			var i := _stub_at(b.position)
			if i >= 0:
				_drag = i
			elif _drag >= 0:
				_drop_on(_slot_at(b.position))  # clicked a stub earlier, now a partner
		elif _drag >= 0:
			var j := _slot_at(b.position)
			if j >= 0:
				_drop_on(j)
			# released on the stub itself: it stays picked, for a click on a partner
		accept_event()
		queue_redraw()


func _drop_on(slot: int) -> void:
	if slot < 0 or _drag < 0:
		_drag = -1
		return
	try_connect(_drag, slot)
	_drag = -1


## Try stub -> slot (the view's one move; scenarios call it through real input).
func try_connect(stub: int, slot: int) -> void:
	if locked:
		return
	state = PuzzleWires.connect_wire(state, stub, slot)
	if state.last == "spark":
		_spark_at = (stub_pos(stub) + slot_pos(slot)) / 2.0
		_spark_t = 0.35
		mistake.emit("spark")
	queue_redraw()


func pad_move(d: Vector2i) -> void:
	_pad_on = true
	if d.x != 0:
		if d.x > 0 and _pad_side == 0 and _drag < 0:
			pad_pick()
		elif d.x < 0:
			pad_back()
		return
	_pad_row = posmod(_pad_row + d.y, maxi(pairs(), 1))
	queue_redraw()


func pad_pick() -> void:
	_pad_on = true
	if locked:
		return
	if _pad_side == 0:
		if not state.linked[_pad_row]:
			_drag = _pad_row
			_pad_side = 1
	else:
		try_connect(_drag, _pad_row)
		_drag = -1
		_pad_side = 0
		for k in pairs():  # on to the next wire still loose
			var i := (_pad_row + k) % pairs()
			if not state.linked[i]:
				_pad_row = i
				break
	queue_redraw()


func pad_back() -> void:
	_drag = -1
	_pad_side = 0
	queue_redraw()


func _process(delta: float) -> void:
	if _spark_t > 0.0:
		_spark_t = maxf(0.0, _spark_t - delta)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.13, 0.16, 0.92))
	var h := wires_height()
	draw_rect(Rect2(Vector2(size.x * 0.05, 4), Vector2(size.x * 0.06, h - 8)), Color(0.3, 0.3, 0.34))  # the wall box
	draw_rect(Rect2(Vector2(size.x * 0.89, 4), Vector2(size.x * 0.06, h - 8)), Color(0.3, 0.3, 0.34))  # the phone's block
	for i in pairs():
		var c: Color = PuzzleWires.COLOURS[i]
		var a := Vector2(size.x * 0.11, stub_pos(i).y)
		if state.linked[i]:
			var to := slot_pos(PuzzleWires.partner_slot(state, i))
			draw_line(a, to, c, 6.0, true)
		elif i == _drag:
			var tip := _mouse if not _pad_on else slot_pos(_pad_row)
			draw_line(a, tip, c, 6.0, true)
			_draw_end(tip, i)
		else:
			draw_line(a, stub_pos(i), c, 6.0, true)
		_draw_end(stub_pos(i), i)
	for j in pairs():
		var w: int = state.right[j]
		draw_line(slot_pos(j), Vector2(size.x * 0.89, slot_pos(j).y), PuzzleWires.COLOURS[w], 6.0, true)
		_draw_end(slot_pos(j), w)
		if easy and _drag >= 0 and w == _drag:
			draw_arc(slot_pos(j), END_RADIUS + 8.0, 0.0, TAU, 24, Color(1, 1, 1, 0.9), 3.0)  # Easier: the right partner glows
	if _pad_on and not PuzzleWires.solved(state):  # (the rewire's handset takes the pad after, #633)
		var at := stub_pos(_pad_row) if _pad_side == 0 else slot_pos(_pad_row)
		draw_arc(at, END_RADIUS + 12.0, 0.0, TAU, 24, Color(1, 0.9, 0.3), 3.0)
	if _spark_t > 0.0 and _spark_at != Vector2.INF:
		for k in 6:
			var ang := k * TAU / 6.0 + _spark_t * 20.0
			draw_line(_spark_at, _spark_at + Vector2(cos(ang), sin(ang)) * 26.0 * (_spark_t / 0.35), Color(1, 0.95, 0.5), 3.0)


## An end: its colour and its shape (colour is never the only cue), outlined
## in its own shape so the shapes read apart.
func _draw_end(at: Vector2, wire: int) -> void:
	var c: Color = PuzzleWires.COLOURS[wire]
	var edge := Color(0, 0, 0, 0.75)
	var r := END_RADIUS
	var pts := PackedVector2Array()
	match PuzzleWires.SHAPES[wire]:
		"round":
			draw_circle(at, r, c)
			draw_arc(at, r, 0.0, TAU, 24, edge, 2.0)
			return
		"square":
			pts = PackedVector2Array([at + Vector2(-r, -r), at + Vector2(r, -r), at + Vector2(r, r), at + Vector2(-r, r)])
		"triangle":
			pts = PackedVector2Array([at + Vector2(0, -r * 1.15), at + Vector2(r * 1.1, r * 0.9), at + Vector2(-r * 1.1, r * 0.9)])
		"star":
			for k in 10:
				var rr := r * 1.25 if k % 2 == 0 else r * 0.5
				var ang := -PI / 2.0 + k * PI / 5.0
				pts.append(at + Vector2(cos(ang), sin(ang)) * rr)
		"diamond":
			pts = PackedVector2Array([at + Vector2(0, -r * 1.2), at + Vector2(r, 0), at + Vector2(0, r * 1.2), at + Vector2(-r, 0)])
		_:  # a cross
			var a := r * 0.38
			pts = PackedVector2Array([at + Vector2(-a, -r), at + Vector2(a, -r), at + Vector2(a, -a), at + Vector2(r, -a),
				at + Vector2(r, a), at + Vector2(a, a), at + Vector2(a, r), at + Vector2(-a, r), at + Vector2(-a, a),
				at + Vector2(-r, a), at + Vector2(-r, -a), at + Vector2(-a, -a)])
	draw_colored_polygon(pts, c)
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, edge, 2.0, true)
