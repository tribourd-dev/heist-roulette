class_name PasswordView
extends Control
## The laptop's password puzzle's view (#630): PuzzlePassword drawn in code
## (placeholder art, docs/ASSET_MANIFEST.md). A cartoon login screen: three
## slots at the top, the last guesses under them, and five symbol keys at the
## bottom, each with its name. Click a key to add it, a slot to take it back;
## the third symbol sends the guess. Marks are shapes as well as colours: a
## tick (right place), a dot (elsewhere), a cross (not in it). A pad: the
## stick moves along the keys (pad_move), A adds (pad_pick), B takes back (pad_back).

signal mistake(kind: String)

const KEY_R := 26.0
const SLOT_R := 24.0
const HISTORY := 3
const GREEN := Color(0.35, 0.85, 0.4)
const YELLOW := Color(0.95, 0.8, 0.25)
const GREY := Color(0.45, 0.45, 0.48)

var state := {}
var easy := false
var locked := false

var _pad_key := 0
var _pad_on := false
var _buzz_t := 0.0
var _hover := -1


func setup(s: Dictionary, easier: bool) -> void:
	state = s
	easy = easier
	custom_minimum_size = Vector2(360, 300)
	mouse_filter = Control.MOUSE_FILTER_STOP


## The centre of symbol key `sym` (scenarios click here).
func key_pos(sym: int) -> Vector2:
	var n := PuzzlePassword.SYMBOLS.size()
	return Vector2(size.x * (sym + 0.5) / float(n), size.y - KEY_R - 34.0)  # its name fits under it


## The centre of entry slot `slot`.
func slot_pos(slot: int) -> Vector2:
	return Vector2(size.x * (0.3 + 0.2 * slot), size.y * 0.14)


func _key_at(p: Vector2) -> int:
	for i in PuzzlePassword.SYMBOLS.size():
		if p.distance_to(key_pos(i)) <= KEY_R + 8.0:
			return i
	return -1


func _slot_at(p: Vector2) -> int:
	for i in PuzzlePassword.LENGTH:
		if p.distance_to(slot_pos(i)) <= SLOT_R + 6.0:
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover = _key_at((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
			and (event as InputEventMouseButton).pressed:
		var b := event as InputEventMouseButton
		_pad_on = false
		var k := _key_at(b.position)
		if k >= 0:
			press_key(k)
		else:
			var sl := _slot_at(b.position)
			if sl >= 0 and not locked:
				state = PuzzlePassword.clear_slot(state, sl)
		accept_event()
		queue_redraw()


## Add symbol `sym` (the view's one move; scenarios use it through real clicks).
func press_key(sym: int) -> void:
	if locked:
		return
	state = PuzzlePassword.add(state, sym)
	if state.last == "wrong":
		_buzz_t = 0.4
		mistake.emit("beep")
	queue_redraw()


func pad_move(d: Vector2i) -> void:
	_pad_on = true
	if d.x != 0:
		var n := PuzzlePassword.SYMBOLS.size()
		for k in n:  # skip the ruled-out ones
			_pad_key = posmod(_pad_key + d.x, n)
			if not _pad_key in state.out:
				break
	queue_redraw()


func pad_pick() -> void:
	_pad_on = true
	press_key(_pad_key)


func pad_back() -> void:
	if not locked:
		state = PuzzlePassword.back(state)
	queue_redraw()


func _process(delta: float) -> void:
	if _buzz_t > 0.0:
		_buzz_t = maxf(0.0, _buzz_t - delta)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.16, 0.3, 0.95))  # the login screen
	var shake := Vector2(sin(_buzz_t * 80.0) * 6.0 * _buzz_t, 0)
	for i in PuzzlePassword.LENGTH:
		var at := slot_pos(i) + shake
		var lock: bool = state.locked[i]
		draw_rect(Rect2(at - Vector2(SLOT_R, SLOT_R), Vector2(SLOT_R, SLOT_R) * 2.0), Color(0.05, 0.07, 0.12))
		draw_rect(Rect2(at - Vector2(SLOT_R, SLOT_R), Vector2(SLOT_R, SLOT_R) * 2.0),
			GREEN if lock else (Color(1, 0.3, 0.3) if _buzz_t > 0.0 else Color(0.6, 0.65, 0.8)), false, 3.0)
		var sym: int = state.entry[i]
		if sym >= 0:
			_draw_symbol(at, SLOT_R * 0.75, sym, false)
		if lock:
			_draw_mark(at + Vector2(SLOT_R * 0.7, -SLOT_R * 0.7), "right")
	# The last few guesses, small, with their marks.
	var gs: Array = state.guesses
	var first := maxi(0, gs.size() - HISTORY)
	for row in range(first, gs.size()):
		var y := size.y * (0.33 + 0.1 * (row - first))
		for i in PuzzlePassword.LENGTH:
			var at := Vector2(size.x * (0.36 + 0.14 * i), y)
			_draw_symbol(at, 10.0, gs[row].entry[i], false)
			_draw_mark(at + Vector2(14, -8), gs[row].marks[i], 0.6)
	var font := get_theme_default_font()
	for k in PuzzlePassword.SYMBOLS.size():
		var at := key_pos(k)
		var m := PuzzlePassword.mark(state, k)
		var dim := m == "out"
		var face := Color(0.85, 0.87, 0.92) if not dim else Color(0.3, 0.3, 0.33)
		if k == _hover and not dim:
			face = face.lightened(0.1)
		draw_circle(at, KEY_R, face)
		draw_arc(at, KEY_R, 0.0, TAU, 28, Color(0, 0, 0, 0.7), 2.0)
		_draw_symbol(at, KEY_R * 0.7, k, dim)
		if m != "":
			_draw_mark(at + Vector2(KEY_R * 0.75, -KEY_R * 0.75), m)
		var name_text := tr(PuzzlePassword.NAMES[PuzzlePassword.SYMBOLS[k]])
		draw_string(font, at + Vector2(-KEY_R * 1.4, KEY_R + 18.0), name_text, HORIZONTAL_ALIGNMENT_CENTER, KEY_R * 2.8, 14,
			Color(0.9, 0.9, 0.95) if not dim else GREY)
		if _pad_on and k == _pad_key:
			draw_arc(at, KEY_R + 6.0, 0.0, TAU, 28, Color(1, 0.9, 0.3), 3.0)


## A mark as a shape and a colour: a tick, a dot or a cross.
func _draw_mark(at: Vector2, m: String, scale := 1.0) -> void:
	var r := 9.0 * scale
	match m:
		"right":
			draw_circle(at, r + 2.0, GREEN)
			draw_polyline(PackedVector2Array([at + Vector2(-r * 0.55, 0), at + Vector2(-r * 0.1, r * 0.5), at + Vector2(r * 0.6, -r * 0.5)]),
				Color(0.05, 0.2, 0.05), 2.5 * scale, true)
		"elsewhere":
			draw_circle(at, r + 2.0, YELLOW)
			draw_circle(at, r * 0.35, Color(0.3, 0.2, 0.0))
		"out":
			draw_circle(at, r + 2.0, GREY)
			draw_line(at + Vector2(-r * 0.5, -r * 0.5), at + Vector2(r * 0.5, r * 0.5), Color(0.1, 0.1, 0.1), 2.5 * scale)
			draw_line(at + Vector2(r * 0.5, -r * 0.5), at + Vector2(-r * 0.5, r * 0.5), Color(0.1, 0.1, 0.1), 2.5 * scale)


## The cartoon symbols, drawn in code (placeholders), each its own silhouette.
func _draw_symbol(at: Vector2, r: float, sym: int, dim: bool) -> void:
	if sym < 0:
		return
	var a := 0.35 if dim else 1.0
	var ink := Color(0.1, 0.1, 0.12, a)
	match PuzzlePassword.SYMBOLS[sym]:
		"cat":
			var c := Color(0.95, 0.6, 0.25, a)
			draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.8, -r * 0.2), at + Vector2(-r * 0.7, -r * 1.0), at + Vector2(-r * 0.2, -r * 0.6)]), c)
			draw_colored_polygon(PackedVector2Array([at + Vector2(r * 0.8, -r * 0.2), at + Vector2(r * 0.7, -r * 1.0), at + Vector2(r * 0.2, -r * 0.6)]), c)
			draw_circle(at + Vector2(0, r * 0.1), r * 0.75, c)
			draw_circle(at + Vector2(-r * 0.28, 0), r * 0.1, ink)
			draw_circle(at + Vector2(r * 0.28, 0), r * 0.1, ink)
		"cactus":
			var g := Color(0.3, 0.7, 0.35, a)
			draw_rect(Rect2(at + Vector2(-r * 0.22, -r * 0.9), Vector2(r * 0.44, r * 1.8)), g)
			draw_rect(Rect2(at + Vector2(-r * 0.75, -r * 0.4), Vector2(r * 0.3, r * 0.6)), g)
			draw_rect(Rect2(at + Vector2(-r * 0.75, r * 0.05), Vector2(r * 0.55, r * 0.25)), g)
			draw_rect(Rect2(at + Vector2(r * 0.45, -r * 0.7), Vector2(r * 0.3, r * 0.6)), g)
			draw_rect(Rect2(at + Vector2(r * 0.2, -r * 0.25), Vector2(r * 0.55, r * 0.25)), g)
		"duck":
			var y := Color(0.98, 0.88, 0.25, a)
			draw_circle(at + Vector2(-r * 0.1, r * 0.3), r * 0.65, y)
			draw_circle(at + Vector2(r * 0.25, -r * 0.45), r * 0.4, y)
			draw_colored_polygon(PackedVector2Array([at + Vector2(r * 0.6, -r * 0.55), at + Vector2(r * 1.0, -r * 0.4), at + Vector2(r * 0.6, -r * 0.3)]),
				Color(0.95, 0.5, 0.15, a))
			draw_circle(at + Vector2(r * 0.32, -r * 0.55), r * 0.08, ink)
		"donut":
			draw_arc(at, r * 0.62, 0.0, TAU, 28, Color(0.95, 0.55, 0.7, a), r * 0.55)
			draw_arc(at, r * 0.62, PI * 0.9, PI * 2.1, 20, Color(0.75, 0.5, 0.3, a), r * 0.2)
		_:  # a sock
			var s := Color(0.75, 0.4, 0.85, a)
			draw_rect(Rect2(at + Vector2(-r * 0.4, -r * 0.95), Vector2(r * 0.55, r * 1.3)), s)
			draw_rect(Rect2(at + Vector2(-r * 0.4, r * 0.15), Vector2(r * 1.15, r * 0.5)), s)
			draw_rect(Rect2(at + Vector2(-r * 0.4, -r * 0.95), Vector2(r * 0.55, r * 0.25)), Color(1, 1, 1, a))
