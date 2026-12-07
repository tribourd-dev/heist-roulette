class_name TapesView
extends Control
## The security tapes' view (#634): PuzzleTapes drawn in code (placeholder art,
## docs/ASSET_MANIFEST.md). The recorder's display at the top left shows
## tonight's channel (its symbol and number) and time; the monitor beside it
## plays a silly clip when a wrong tape is ejected. Below, the shelf: tape
## spines with a channel symbol, "CH n" and a time or a joke. Click a tape to
## eject it. A pad: the stick or D-pad moves along the shelf, A ejects.

signal mistake(kind: String)

const PER_ROW := 4
const TOP_H := 96.0
const SCREEN := Color(0.1, 0.22, 0.14)
const GLOW := Color(0.55, 1.0, 0.6)
const SPINE := Color(0.16, 0.16, 0.18)
const LABEL := Color(0.95, 0.93, 0.85)

var state := {}
var easy := false
var locked := false

var _mouse := Vector2(-1000, -1000)
var _pad_on := false
var _pad_k := 0  # index into shown()
var _clip_t := 0.0
var _clip_tape := -1
var _out_t := 0.0


func setup(s: Dictionary, easier: bool) -> void:
	state = s
	easy = easier
	custom_minimum_size = Vector2(360, 300)
	mouse_filter = Control.MOUSE_FILTER_STOP


## The shelf positions on show, in the order drawn.
func shown() -> Array:
	return PuzzleTapes.shown(state, easy)


## The spine of the `k`th tape on show (scenarios click its middle).
func tape_rect(k: int) -> Rect2:
	var n := shown().size()
	var rows := ceili(n / float(PER_ROW))
	var row := k / PER_ROW
	var in_row := mini(PER_ROW, n - row * PER_ROW)
	var gap := 10.0
	var w := (size.x - gap * (PER_ROW + 1)) / PER_ROW
	var h := (size.y - TOP_H - gap * (rows + 1)) / rows
	var x0 := (size.x - (w * in_row + gap * (in_row - 1))) / 2.0  # a short row sits in the middle
	return Rect2(x0 + (k % PER_ROW) * (w + gap), TOP_H + gap + row * (h + gap), w, h)


## Where to click to eject shelf position `i` (scenarios), or Vector2.INF if it's not on show.
func tape_center(i: int) -> Vector2:
	var k := shown().find(i)
	return tape_rect(k).get_center() if k >= 0 else Vector2.INF


func tape_at(p: Vector2) -> int:
	var list := shown()
	for k in list.size():
		if tape_rect(k).has_point(p):
			return int(list[k])
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = (event as InputEventMouseMotion).position
		_pad_on = false
		queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var b := event as InputEventMouseButton
		_mouse = b.position
		_pad_on = false
		if b.pressed:
			try_eject(tape_at(b.position))
		accept_event()


## Eject shelf position `i` (the view's one move).
func try_eject(i: int) -> void:
	if locked or i < 0:
		return
	state = PuzzleTapes.eject(state, i)
	if state.last == "wrong":
		_clip_t = PuzzleTapes.WRONG_LOCK
		_clip_tape = i
		mistake.emit("wrong")
	elif state.last == "eject":
		_out_t = 0.4
	queue_redraw()


func pad_move(d: Vector2i) -> void:
	_pad_on = true
	var n := shown().size()
	_pad_k = clampi(_pad_k + d.x + d.y * PER_ROW, 0, n - 1)
	queue_redraw()


func pad_pick() -> void:
	_pad_on = true
	var list := shown()
	if _pad_k < list.size():
		try_eject(int(list[_pad_k]))


func pad_back() -> void:
	pass


func _process(delta: float) -> void:
	if _clip_t > 0.0 or _out_t > 0.0:
		_clip_t = maxf(0.0, _clip_t - delta)
		_out_t = maxf(0.0, _out_t - delta)
		queue_redraw()


## The largest font size up to `max_size` (down to 9) at which `text` fits in `width` px.
static func fit_size(font: Font, text: String, width: float, max_size: int) -> int:
	var fs := max_size
	while fs > 9 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	return fs


## A label's text: "CH 3" and the time or the joke.
static func label_lines(tape: Dictionary) -> Array:
	var second: String = str(tape.time) if str(tape.joke) == "" else I18n.t(str(tape.joke))
	return [I18n.t("CH %d") % int(tape.ch), second]


func _draw() -> void:
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.13, 0.16, 0.92))
	# The recorder: a grey deck with tonight's channel and time on its display.
	var deck := Rect2(8, 8, size.x * 0.5 - 12, TOP_H - 16)
	draw_rect(deck, Color(0.3, 0.3, 0.34))
	var disp := deck.grow(-10)
	draw_rect(disp, SCREEN)
	_draw_symbol(disp.position + Vector2(18, disp.size.y / 2.0), int(state.ch), 10.0)
	var tonight := tr("CH %d") % int(state.ch) + " · " + str(state.time)
	var fs := fit_size(font, tonight, disp.size.x - 40, 20)  # the clue is never cut off
	draw_string(font, disp.position + Vector2(34, disp.size.y / 2.0 + fs * 0.35), tonight, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, GLOW)
	# The monitor: static, or the silly clip of a wrong tape.
	var mon := Rect2(size.x * 0.5 + 4, 8, size.x * 0.5 - 12, TOP_H - 16)
	draw_rect(mon, Color(0.22, 0.22, 0.25))
	var glass := mon.grow(-6)
	if _clip_t > 0.0 and _clip_tape >= 0:
		_draw_clip(glass, font)
	else:
		draw_rect(glass, Color(0.05, 0.05, 0.07))
		for k in 6:  # a little static
			var y := glass.position.y + fposmod(k * 11.0 + Time.get_ticks_msec() * 0.03, glass.size.y)
			draw_line(Vector2(glass.position.x, y), Vector2(glass.end.x, y), Color(1, 1, 1, 0.06), 1.0)
	# The shelf.
	var list := shown()
	var hover := tape_at(_mouse)
	for k in list.size():
		var i: int = list[k]
		var rect := tape_rect(k)
		if i == int(state.right) and PuzzleTapes.solved(state):
			rect.position.y -= 8.0 * (1.0 - _out_t / 0.4)  # ejected: it slides out (not over the deck)
		var tape: Dictionary = state.tapes[i]
		var crossed: bool = state.crossed[i]
		draw_rect(rect, SPINE)
		var lab := Rect2(rect.position + Vector2(4, 6), Vector2(rect.size.x - 8, rect.size.y - 12))
		draw_rect(lab, Color(LABEL, 0.45 if crossed else 1.0))
		_draw_symbol(lab.position + Vector2(12, 14), int(tape.ch), 8.0)
		var lines := label_lines(tape)
		var ink := Color(0.1, 0.1, 0.12, 0.4 if crossed else 1.0)
		draw_string(font, lab.position + Vector2(24, 19), str(lines[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fit_size(font, str(lines[0]), lab.size.x - 28, 14), ink)
		var js := 13
		while js > 9 and font.get_multiline_string_size(str(lines[1]), HORIZONTAL_ALIGNMENT_CENTER, lab.size.x - 8, js).y > lab.size.y - 28:
			js -= 1  # a long (translated) joke shrinks to fit its label
		draw_multiline_string(font, lab.position + Vector2(4, 26 + js), str(lines[1]), HORIZONTAL_ALIGNMENT_CENTER, lab.size.x - 8, js, -1, ink)
		if crossed:
			draw_line(lab.position, lab.end, Color(0.85, 0.2, 0.2), 3.0)
			draw_line(Vector2(lab.position.x, lab.end.y), Vector2(lab.end.x, lab.position.y), Color(0.85, 0.2, 0.2), 3.0)
		if (hover == i and not _pad_on) or (_pad_on and _pad_k == k):
			draw_rect(rect.grow(3), Color(1, 0.9, 0.3), false, 3.0)


## The silly clip on the monitor: the tape's label and a little figure dancing.
func _draw_clip(glass: Rect2, font: Font) -> void:
	draw_rect(glass, Color(0.2, 0.35, 0.55))
	var t := Time.get_ticks_msec() / 1000.0
	var c := glass.get_center() + Vector2(0, 6)
	var bob := sin(t * 14.0) * 4.0
	var ink := Color(1, 1, 1)
	draw_circle(c + Vector2(0, -16 + bob), 6.0, ink)
	draw_line(c + Vector2(0, -10 + bob), c + Vector2(0, 6 + bob), ink, 3.0)
	draw_line(c + Vector2(0, -4 + bob), c + Vector2(-10, -12 + sin(t * 20.0) * 8.0), ink, 3.0)
	draw_line(c + Vector2(0, -4 + bob), c + Vector2(10, -12 - sin(t * 20.0) * 8.0), ink, 3.0)
	draw_line(c + Vector2(0, 6 + bob), c + Vector2(-7, 18), ink, 3.0)
	draw_line(c + Vector2(0, 6 + bob), c + Vector2(7, 18), ink, 3.0)
	var tape: Dictionary = state.tapes[_clip_tape]
	var caption := str(tape.joke) if str(tape.joke) != "" else PuzzleTapes.CLIPS[_clip_tape % PuzzleTapes.CLIPS.size()]
	draw_string(font, glass.position + Vector2(4, 14), tr(caption), HORIZONTAL_ALIGNMENT_LEFT, glass.size.x - 8, 12, Color(1, 1, 0.7))


## A channel's symbol: its shape and colour (colour is never the only cue).
func _draw_symbol(at: Vector2, ch: int, r: float) -> void:
	var c: Color = PuzzleWires.COLOURS[(ch - 1) % PuzzleWires.COLOURS.size()]
	var edge := Color(0, 0, 0, 0.8)
	var pts := PackedVector2Array()
	match PuzzleWires.SHAPES[(ch - 1) % PuzzleWires.SHAPES.size()]:
		"round":
			draw_circle(at, r, c)
			draw_arc(at, r, 0.0, TAU, 20, edge, 1.5)
			return
		"square":
			pts = PackedVector2Array([at + Vector2(-r, -r), at + Vector2(r, -r), at + Vector2(r, r), at + Vector2(-r, r)])
		"triangle":
			pts = PackedVector2Array([at + Vector2(0, -r * 1.15), at + Vector2(r * 1.1, r * 0.9), at + Vector2(-r * 1.1, r * 0.9)])
		_:  # a star
			for k in 10:
				var rr := r * 1.25 if k % 2 == 0 else r * 0.5
				var ang := -PI / 2.0 + k * PI / 5.0
				pts.append(at + Vector2(cos(ang), sin(ang)) * rr)
	draw_colored_polygon(pts, c)
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, edge, 1.5, true)
