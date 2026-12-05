class_name ManualView
extends Control
## Heisting for Dummies, open in your hands (vault routes, #469; the book,
## #571): an open paperback on the right of the reader's screen, only while
## they read it (ManualItem.reading). Spread 1 is the title page and the
## contents (every step of the chosen route, ticked, crossed or marked); then
## two steps a page, each with a polaroid of its room (ManualPhotos, a real
## snapshot), its chapter, its long text and a note scribbled in the margin
## (ManualNotes). Done steps are struck through and stamped, skipped ones greyed
## with a shrug, the current one highlighted with YOU ARE HERE. The book opens
## at the current step's spread and turns there by itself when the crew moves
## on; the mouse wheel / D-pad (line_next / line_prev) turns the pages.
## Every peer reads synced state (GBRouteTracker); hud.gd adds it with one line.
##
## The book is laid out at BOOK size and scaled to the screen; the fonts are
## the system's (a serif for print, a handwriting face for the notes,
## oversampled so they scale cleanly), placeholders for a proper pair (docs/ASSET_MANIFEST.md).

const REFRESH_HZ := 4.0
const SKIPPED_TEXT := "(skipped)"
const NO_ROUTE_TEXT := "No route chosen. Pick one on the van's board next time."
const SUBTITLE_TEXT := "The Complete Fictional Guide"
const CONTENTS_TITLE := "Contents"
const STEP_TEXT := "Step %d"
const END_TITLE := "The End"

## The open book's layout size, before scaling to the screen.
const BOOK := Vector2(860, 590)
const MARGIN := 14.0  # the cover peeking round the pages
const PAGE := Vector2(416, 562)  # (BOOK - 2 MARGIN) / (2, 1)
const PAD_TOP := 26.0
const PAD_BOTTOM := 34.0
const PAD_OUTER := 24.0
const PAD_SPINE := 22.0
const STEPS_PER_PAGE := 2
## How much of the screen the book may take.
const SCREEN_W := 0.6
const SCREEN_H := 0.9
const POLAROID := Vector2(128, 146)
const TURN_TIME := 0.11
## A step's [chapter, text, note] font sizes, biggest first (fit_sizes()).
const SIZES := [[13, 15, 16], [12, 14, 15], [12, 13, 14], [11, 12, 13], [10, 11, 12]]
## Extra room fit_sizes() keeps for the labels' own line spacing.
const FIT_SLACK := 10.0
## The fonts' glyphs are drawn this much finer than their size, so the book
## stays crisp scaled up on a big screen (MSDF looked the same but cost ~2 ms a
## new letter: 200 ms the first time a page was read).
const OVERSAMPLING := 2.0

const PAPER := Color(0.97, 0.94, 0.86)
const PAPER_SHADE := Color(0.55, 0.45, 0.3)
const COVER := Color(0.98, 0.83, 0.12)
const INK := Color(0.1, 0.09, 0.08)
const INK_DIM := Color(0.42, 0.4, 0.37)
const PEN_BLUE := Color(0.12, 0.25, 0.62)
const PEN_RED := Color(0.78, 0.12, 0.1)
const MARKER := Color(1.0, 0.93, 0.2, 0.55)
const SERIF_FONTS := ["Georgia", "Cambria", "Book Antiqua", "Times New Roman", "DejaVu Serif", "Liberation Serif", "Noto Serif", "serif"]  # i18n-ignore (font names)
const HAND_FONTS := ["Segoe Print", "Ink Free", "Bradley Hand", "Comic Neue", "Comic Sans MS", "Chalkboard", "URW Chancery L", "cursive"]  # i18n-ignore (font names)
const POLAROID_SHADER := """
shader_type canvas_item;
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	c = vec3(1.0) - exp(-c * 2.6);
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), 0.22);
	c = c * vec3(1.05, 0.99, 0.86) + vec3(0.05, 0.04, 0.02);
	float v = distance(UV, vec2(0.5));
	c *= 1.0 - v * v * 0.8;
	COLOR = vec4(c, 1.0);
}
"""

## The spread showing: 0 the title and contents, then STEPS_PER_PAGE * 2 steps each.
var spread := 0
var _book: Control
var _pages: Array[BookPage] = []
var _photos: ManualPhotos
var _acc := 0.0
var _sig := ""
var _was_on := false
var _last_current := -1
var _turning := false
## A turn asked for during a flip, -1 for none.
var _queued := -1
var _route := {}
var _done := PackedInt32Array()
var _skipped := PackedInt32Array()
var _current := 0
var _level: Node3D
## Polaroid card -> its room code, while its photo develops.
var _pending := {}

static var _serif: Font
static var _hand: Font
static var _shader: Shader


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_photos = ManualPhotos.new()
	_photos.name = "Photos"
	add_child(_photos)
	_book = BookChrome.new()
	_book.size = BOOK
	_book.pivot_offset = BOOK / 2.0
	_book.rotation_degrees = -0.8
	add_child(_book)
	for i in 2:
		var p := BookPage.new()
		p.left = i == 0
		p.position = Vector2(MARGIN + i * PAGE.x, MARGIN)
		p.size = PAGE
		p.pivot_offset = Vector2(PAGE.x if p.left else 0.0, 0.0)  # pages turn about the spine
		_book.add_child(p)
		_pages.append(p)
	hide()


func _process(delta: float) -> void:
	_acc += delta
	if _acc < 1.0 / REFRESH_HZ:
		return
	_acc = 0.0
	refresh()


func _input(event: InputEvent) -> void:
	if not visible or _route.is_empty() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return  # a menu over the book: its wheel is the menu's
	var count := spread_count(_steps_count())
	if event.is_action_pressed("line_next"):
		turn_to(wrapi(spread + 1, 0, count))  # past the end, back to the start: a pad has one button for it
	elif event.is_action_pressed("line_prev"):
		turn_to(wrapi(spread - 1, 0, count))
	else:
		return
	get_viewport().set_input_as_handled()


func refresh() -> void:
	var heist := get_tree().get_first_node_in_group("heist") if is_inside_tree() else null
	var me := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 0
	if heist != null and not heist.heist_started.is_connected(_photos.forget):
		heist.heist_started.connect(_photos.forget)  # each heist's photos are tonight's
	var on := heist != null and ManualItem.reading_by(heist, me)
	visible = on
	var lvl = heist.get("level") if heist != null else null
	var tracker = lvl.get_node_or_null("RouteTracker") if lvl != null else null
	if not on:
		_was_on = false
		var m := ManualItem.of(heist) if heist != null else null
		if m != null and me != 0 and m.carried_by == me and tracker != null:
			prefetch(lvl as Node3D, tracker.route())  # in hand, not open yet: develop the photos now
		return
	show_state(lvl as Node3D, tracker.route() if tracker != null else {}, tracker.done if tracker != null else PackedInt32Array(),
		tracker.skipped if tracker != null else PackedInt32Array(), tracker.current if tracker != null else 0)


## Show this route state: opens at the current step's spread, turns there when
## the current step moves on, and redraws only when something changed.
func show_state(level: Node3D, route: Dictionary, done: PackedInt32Array, skipped: PackedInt32Array, current: int) -> void:
	_level = level
	_route = route
	_done = done
	_skipped = skipped
	_current = current
	_fit()
	var n := _steps_count()
	if not _was_on:
		_was_on = true
		_last_current = current
		spread = spread_of(current) if n > 0 else 0
		_sig = ""
	elif current != _last_current:
		_last_current = current
		turn_to(spread_of(current))
	spread = clampi(spread, 0, spread_count(n) - 1)
	var sig := "%s|%s|%s|%d|%d|%s|%d" % [route.get("id", route.get("name", "")), done, skipped, current, spread,
		TranslationServer.get_locale(), int(Glyphs.gamepad)]
	if sig != _sig and not _turning:
		_sig = sig
		_draw_spread()
	_develop()


## Queue the photos of every room on `route`, so they're ready when the book opens.
func prefetch(level: Node3D, route: Dictionary) -> void:
	if level == null or route.is_empty():
		return
	for s: Dictionary in route.steps:
		_photos.photo(level, String(s.room))


## Polaroids still developing on the open pages: put each photo in its frame as it comes.
func _develop() -> void:
	for card: Control in _pending.keys():
		if not is_instance_valid(card):
			_pending.erase(card)
			continue
		var tex := _photos.photo(_level, String(_pending[card])) if _level != null else null
		if tex != null:
			_pending.erase(card)
			var dark := card.get_node_or_null("Dark")
			if dark != null:
				var pic := _picture(tex, Rect2(dark.position, dark.size))
				card.add_child(pic)
				card.move_child(pic, dark.get_index())
				dark.queue_free()


func _steps_count() -> int:
	return (_route.steps as Array).size() if not _route.is_empty() else 0


## The book's size and place on this screen: the right of it, centred up and down.
func _fit() -> void:
	var screen := get_viewport_rect().size
	var s := minf(screen.x * SCREEN_W / BOOK.x, screen.y * SCREEN_H / BOOK.y)
	_book.scale = Vector2(s, s)
	_book.position = Vector2(screen.x - BOOK.x * (0.5 + 0.5 * s) - 18.0, (screen.y - BOOK.y) / 2.0)


## Turn to spread `to` with a flip of the page (no flip while hidden).
func turn_to(to: int) -> void:
	to = clampi(to, 0, spread_count(_steps_count()) - 1)
	if _turning:
		_queued = to  # the crew moved on mid-flip: turn there next
		return
	if to == spread:
		return
	if not visible or not is_inside_tree():
		spread = to
		return
	var forward := to > spread
	var leaving: BookPage = _pages[1] if forward else _pages[0]
	var coming: BookPage = _pages[0] if forward else _pages[1]
	_turning = true
	var tw := create_tween()
	tw.tween_property(leaving, "scale:x", 0.0, TURN_TIME).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		spread = to
		_draw_spread()
		leaving.scale.x = 1.0
		coming.scale.x = 0.0)
	tw.tween_property(coming, "scale:x", 1.0, TURN_TIME).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_turning = false
		_sig = ""
		if _queued >= 0:
			var next := _queued
			_queued = -1
			turn_to(next))


# --- Pure layout ------------------------------------------------------------------------------

## Spreads in a book of `n` steps: the title and contents, then the steps.
static func spread_count(n: int) -> int:
	return 1 + ceili(n / float(STEPS_PER_PAGE * 2))


## The spread with step `i` on it.
static func spread_of(i: int) -> int:
	return 1 + maxi(i, 0) / (STEPS_PER_PAGE * 2)


## The step indexes on page `p` (0 the title page, 1 the contents) of `n` steps.
static func steps_on_page(p: int, n: int) -> Array[int]:
	var out: Array[int] = []
	if p < 2:
		return out
	var first := (p - 2) * STEPS_PER_PAGE
	for i in range(first, mini(first + STEPS_PER_PAGE, n)):
		out.append(i)
	return out


## "done", "skipped", "current" or "todo".
static func status_of(i: int, done: PackedInt32Array, skipped: PackedInt32Array, current: int) -> String:
	if i in skipped:
		return "skipped"
	if i in done:
		return "done"
	return "current" if i == current else "todo"


## The chapter title for a route part: 0 the way in, 1-6 the vault's layers, 7 the way out. Pure.
static func chapter_for(layer: int) -> String:
	return ManualItem.CHAPTERS[clampi(layer, 0, 7) + 1]


## A step's chapter: its own "chapter" if it has one (a level whose layers
## aren't the Grand Bank's, #609), else its layer's. Pure.
static func chapter_of(step: Dictionary) -> int:
	return int(step.get("chapter", step.layer))


## The whole route as BBCode, one numbered line a step (dev_vault_route_run prints it). Pure.
static func page_text(route: Dictionary, done: PackedInt32Array, skipped: PackedInt32Array, current: int) -> String:
	var lines: Array[String] = ["[b]%s[/b]" % I18n.t(ManualItem.CHAPTERS[0])]
	if route.is_empty():
		lines.append(I18n.t(NO_ROUTE_TEXT))
		return "\n".join(lines)
	var steps: Array = route.steps
	var at: int = clampi(current, 0, steps.size() - 1)
	lines.append("[i]%s[/i] — %s" % [I18n.t(route.name), I18n.t(chapter_for(chapter_of(steps[at])))])  # i18n-ignore (markup round translated parts)
	lines.append("")
	for i in steps.size():
		var line := "%d. %s" % [i + 1, I18n.t(steps[i].long)]
		match status_of(i, done, skipped, current):
			"skipped":
				line = "[color=#777777]%s %s[/color]" % [line, I18n.t(SKIPPED_TEXT)]  # i18n-ignore (markup)
			"done":
				line = "[s]%s[/s]" % line
			"current":
				line = "[b][bgcolor=#ffffffaa]%s[/bgcolor][/b]" % line
		lines.append(line)
	lines.append("")
	lines.append("[i]%s[/i]" % I18n.t(ManualItem.CHAPTERS[9]))
	return "\n".join(lines)


## The words on the open pages (tests).
func page() -> String:
	var out: Array[String] = []
	for p in _pages:
		out.append(_text_of(p))
	return "\n".join(out)


static func _text_of(n: Node) -> String:
	var out: Array[String] = []
	if n is Label:
		out.append((n as Label).text)
	elif n is RichTextLabel:
		out.append((n as RichTextLabel).get_parsed_text())
	for c in n.get_children():
		var t := _text_of(c)
		if t != "":
			out.append(t)
	return "\n".join(out)


## How far the open pages' words run past their room, in layout pixels (0 or
## less when everything fits). Tests read it for every route.
func overflow() -> float:
	var worst := -INF
	for p in _pages:
		for box: Control in p.boxes:
			worst = maxf(worst, box.get_combined_minimum_size().y - float(box.get_meta("room")))
	return worst


## The polaroid camera (tests).
func photos() -> ManualPhotos:
	return _photos


# --- Drawing the pages ------------------------------------------------------------------------

func _draw_spread() -> void:
	_pending.clear()
	var n := _steps_count()
	for side in 2:
		var p := _pages[side]
		p.clear()
		var number := spread * 2 + side
		p.number = number + 1
		if number == 0:
			_title_page(p)
		elif number == 1:
			_contents_page(p)
		elif not steps_on_page(number, n).is_empty():
			_steps_page(p, steps_on_page(number, n))
		elif n > 0 and steps_on_page(number - 1, n).size() > 0:
			_end_page(p)
		_quiet(p)
		p.queue_redraw()


## Nothing in the book takes the mouse (a click at the screen's centre is a ping).
static func _quiet(n: Node) -> void:
	for c in n.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_quiet(c)


## A column of words on page `p`, inside its margins: `x0` in, from `top` down `height`.
func _column(p: BookPage, top: float, height: float, x0 := 0.0, width := -1.0) -> VBoxContainer:
	var inner_x := PAD_OUTER if p.left else PAD_SPINE
	var inner_w := PAGE.x - PAD_SPINE - PAD_OUTER
	var box := VBoxContainer.new()
	box.position = Vector2(inner_x + x0, top)
	box.size = Vector2(inner_w - x0 if width < 0.0 else width, height)
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_meta("room", height)
	p.add_child(box)
	p.boxes.append(box)
	return box


func _title_page(p: BookPage) -> void:
	var box := _column(p, PAD_TOP + 30.0, PAGE.y - PAD_TOP - PAD_BOTTOM - 30.0)
	var band := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = COVER
	st.border_color = INK
	st.set_border_width_all(3)
	st.set_content_margin_all(14)
	band.add_theme_stylebox_override("panel", st)
	var title := _label(tr(ManualItem.TITLE_TEXT), serif(), 34, INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	band.add_child(title)
	box.add_child(band)
	var sub := _label(tr(SUBTITLE_TEXT), serif(), 17, INK_DIM, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	box.add_child(_gap(26))
	var sticker := _label(I18n.t(ManualItem.CHAPTERS[9]), hand(), 18, PEN_RED)
	sticker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_tilted(sticker, -4.0))
	box.add_child(_gap(30))
	box.add_child(_tilted(_label(I18n.t(ManualNotes.OWNER), hand(), 17, PEN_BLUE), -2.0))
	if not _route.is_empty():
		box.add_child(_gap(10))
		box.add_child(_tilted(_label("%s %s" % [I18n.t(ManualNotes.TONIGHT), I18n.t(_route.name)], hand(), 22, PEN_RED), 1.5))  # i18n-ignore (two translated parts)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	var hint := _label(Glyphs.fill(I18n.t(ManualNotes.TURN)), hand(), 14, INK_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)


func _contents_page(p: BookPage) -> void:
	var box := _column(p, PAD_TOP, PAGE.y - PAD_TOP - PAD_BOTTOM)
	box.add_theme_constant_override("separation", 1)
	box.add_child(_label(tr(CONTENTS_TITLE), serif(), 24, INK))
	box.add_child(_gap(6))
	if _route.is_empty():
		box.add_child(_tilted(_label(I18n.t(NO_ROUTE_TEXT), hand(), 18, PEN_RED), -1.5))
		return
	var steps: Array = _route.steps
	for i in steps.size():
		var status := status_of(i, _done, _skipped, _current)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var mark: String = {"done": "x", "skipped": "-", "current": ">"}.get(status, " ")  # i18n-ignore (tick marks)
		var tick := _label("[%s]" % mark, hand(), 14, PEN_RED if status == "current" else PEN_BLUE, false, false)  # i18n-ignore (a tick box)
		tick.custom_minimum_size.x = 28
		row.add_child(tick)
		var line := _rich(13, INK_DIM if status in ["done", "skipped"] else INK)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var text := "%d. %s" % [i + 1, I18n.t(steps[i].short)]
		match status:
			"done":
				text = "[s]%s[/s]" % text
			"current":
				text = "[bgcolor=#fff06688]%s[/bgcolor]" % text  # i18n-ignore (markup)
		line.text = text
		row.add_child(line)
		box.add_child(row)


## After the last step: the end, and a last word from the previous owner.
func _end_page(p: BookPage) -> void:
	var box := _column(p, PAD_TOP + 120.0, PAGE.y - PAD_TOP - PAD_BOTTOM - 120.0)
	var end := _label(tr(END_TITLE), serif(), 30, INK, true)
	end.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(end)
	box.add_child(_gap(30))
	var last := _label(I18n.t(ManualNotes.LAST_WORD), hand(), 20, PEN_BLUE)
	last.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_tilted(last, -3.0))
	box.add_child(_gap(40))
	var sold := _label(I18n.t(ManualItem.CHAPTERS[9]), serif(), 13, INK_DIM)
	sold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sold)


func _steps_page(p: BookPage, idx: Array[int]) -> void:
	var height := (PAGE.y - PAD_TOP - PAD_BOTTOM) / STEPS_PER_PAGE
	var steps: Array = _route.steps if not _route.is_empty() else []
	var inner_w := PAGE.x - PAD_SPINE - PAD_OUTER
	for k in idx.size():
		var i := idx[k]
		var s: Dictionary = steps[i]
		var top := PAD_TOP + k * height
		var status := status_of(i, _done, _skipped, _current)
		# The polaroid on the page's outer edge, the words beside it.
		var pol := _polaroid(String(s.room), status, _wobble(String(s.id)))
		pol.position = Vector2(PAD_OUTER if p.left else PAGE.x - PAD_OUTER - POLAROID.x, top + 8.0)
		p.add_child(pol)
		var text_x := POLAROID.x + 14.0 if p.left else 0.0
		var col_w := inner_w - POLAROID.x - 14.0
		var box := _column(p, top, height - 8.0, text_x, col_w)
		var chapter := I18n.t(chapter_for(chapter_of(s))) if k == 0 or chapter_of(steps[i - 1]) != chapter_of(s) else ""
		var long := I18n.t(s.long)
		var note := I18n.t(ManualNotes.SKIPPED) if status == "skipped" else ManualNotes.note_for(String(s.id))
		var px := fit_sizes(chapter, long, note, col_w, height - 8.0)
		if chapter != "":
			box.add_child(_label(chapter, serif(), px[0], INK_DIM, true))
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		var step := _label(tr(STEP_TEXT) % (i + 1), serif(), 19, INK, false, false)
		if status == "current":
			var hl := StyleBoxFlat.new()
			hl.bg_color = MARKER
			hl.set_content_margin_all(2)
			hl.skew = Vector2(-0.15, 0)
			step.add_theme_stylebox_override("normal", hl)
		head.add_child(step)
		if status == "current":
			head.add_child(_label("<- %s" % I18n.t(ManualNotes.HERE), hand(), 14, PEN_RED, false, false))  # i18n-ignore (an arrow and a translated part)
		box.add_child(head)
		var body := _rich(px[1], INK_DIM if status in ["done", "skipped"] else INK)
		body.text = "[s]%s[/s]" % long if status == "done" else long
		box.add_child(body)
		box.add_child(_tilted(_label(note, hand(), px[2], PEN_RED if status == "skipped" else PEN_BLUE), -1.5 if i % 2 == 0 else 1.0))


## The sizes for a step's [chapter, text, note] beside its polaroid: the
## biggest of SIZES whose words fit `room` px down a `width` column (a longer
## translation gets smaller print, not a step running into the next).
func fit_sizes(chapter: String, long: String, note: String, width: float, room: float) -> Array:
	for px: Array in SIZES:
		var h := 26.0 + 3 * 4.0 + FIT_SLACK  # the step's number, the gaps
		if chapter != "":
			h += serif().get_multiline_string_size(chapter, HORIZONTAL_ALIGNMENT_LEFT, width, px[0]).y
		h += serif().get_multiline_string_size(long, HORIZONTAL_ALIGNMENT_LEFT, width, px[1]).y
		h += hand().get_multiline_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, width, px[2]).y
		if h <= room:
			return px
	return SIZES[-1]


## A polaroid of room `code`: the photo (or a dark frame while it develops),
## taped on at `angle` degrees, captioned by hand; a done step is stamped.
func _polaroid(code: String, status: String, angle: float) -> Control:
	var card := Panel.new()
	card.size = POLAROID
	card.pivot_offset = POLAROID / 2.0
	card.rotation_degrees = angle
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.99, 0.99, 0.97)
	st.shadow_color = Color(0, 0, 0, 0.28)
	st.shadow_size = 4
	st.shadow_offset = Vector2(2, 3)
	card.add_theme_stylebox_override("panel", st)
	var window := Rect2(8, 8, POLAROID.x - 16, POLAROID.x - 22)
	var tex := _photos.photo(_level, code) if _level != null else null
	if tex != null:
		card.add_child(_picture(tex, window))
	else:
		var dark := ColorRect.new()
		dark.name = "Dark"
		dark.color = Color(0.16, 0.15, 0.14)
		dark.position = window.position
		dark.size = window.size
		card.add_child(dark)
		if _level != null and ManualPhotos.can_take():
			_pending[card] = code  # developing: _develop() puts it in
	var table := ManualPhotos.table_of(_level)
	var room := ManualPhotos.room_of(code, table) if table != null else {}
	var name := tr(String(room.get("name", code)))
	var cap_px := 13
	while cap_px > 8 and hand().get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, cap_px).x > POLAROID.x - 10:
		cap_px -= 1  # a long room name gets smaller writing
	var caption := _label(name, hand(), cap_px, INK, false, false)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.position = Vector2(4, window.end.y + 1)
	caption.size = Vector2(POLAROID.x - 8, POLAROID.y - window.end.y - 3)
	caption.clip_text = true
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(caption)
	var tape := ColorRect.new()
	tape.color = Color(0.95, 0.9, 0.72, 0.8)
	tape.size = Vector2(52, 16)
	tape.position = Vector2(POLAROID.x / 2.0 - 26, -7)
	tape.pivot_offset = tape.size / 2.0
	tape.rotation_degrees = -angle * 1.6 + 3.0
	card.add_child(tape)
	if status == "done":
		var stamp := _label(I18n.t(ManualNotes.DONE), hand(), 30, PEN_RED, false, false)
		stamp.position = Vector2(16, 30)
		stamp.rotation_degrees = -14.0
		card.add_child(stamp)
	return card


func _picture(tex: Texture2D, window: Rect2) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.position = window.position
	pic.size = window.size
	pic.clip_contents = true
	var mat := ShaderMaterial.new()
	mat.shader = _polaroid_shader()
	pic.material = mat
	return pic


## A small steady tilt per step, so the photos don't sit in a grid. Pure.
static func _wobble(id: String) -> float:
	return float(absi(id.hash()) % 9) - 4.0


func _label(text: String, font: Font, px: int, color: Color, italic := false, wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := font
	if italic:
		var v := FontVariation.new()
		v.base_font = font
		v.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
		f = v
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	return l


func _rich(px: int, color: Color) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["normal_font", "bold_font", "italics_font", "bold_italics_font"]:
		r.add_theme_font_override(k, serif())
	for k in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size"]:
		r.add_theme_font_size_override(k, px)
	r.add_theme_color_override("default_color", color)
	return r


## `c` turned by `deg`, in a holder that keeps its place in a container.
func _tilted(c: Control, deg: float) -> Control:
	var holder := MarginContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(c)
	c.rotation_degrees = deg
	holder.resized.connect(func() -> void: c.pivot_offset = holder.size / 2.0)
	return holder


func _gap(h: float) -> Control:
	var g := Control.new()
	g.custom_minimum_size.y = h
	return g


static func serif() -> Font:
	if _serif == null:
		_serif = _system_font(SERIF_FONTS)
	return _serif


static func hand() -> Font:
	if _hand == null:
		_hand = _system_font(HAND_FONTS)
	return _hand


static func _system_font(names: Array) -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(names)
	f.oversampling = OVERSAMPLING
	var cjk := load(I18n.CJK_FONT) as Font
	if cjk != null:
		f.fallbacks = [cjk]
	return f


static func _polaroid_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = POLAROID_SHADER
	return _shader


## The book's yellow cover and the page edges, behind the pages.
class BookChrome:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var m := ManualView.MARGIN
		draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0, 0.3))
		draw_rect(r, ManualView.COVER)
		draw_rect(r, ManualView.INK, false, 2.0)
		# The pages underneath, blank: what a turning page uncovers.
		draw_rect(Rect2(Vector2(m, m), size - Vector2(m, m) * 2.0), ManualView.PAPER.darkened(0.06))
		draw_line(Vector2(size.x / 2.0, m), Vector2(size.x / 2.0, size.y - m), ManualView.PAPER_SHADE, 1.0)
		# The page stack's edges under the open pages.
		for k in 3:
			var o := 3.0 + k * 2.5
			var c := ManualView.PAPER.darkened(0.12 + k * 0.05)
			draw_line(Vector2(m - o, m + 4), Vector2(m - o, size.y - m - 2 + k), c, 1.5)
			draw_line(Vector2(size.x - m + o, m + 4), Vector2(size.x - m + o, size.y - m - 2 + k), c, 1.5)


## One page: paper, the shade into the spine, its number; its words are children.
class BookPage:
	extends Control
	var left := true
	var number := 1
	## The columns of words on it (ManualView.overflow()).
	var boxes: Array[Control] = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func clear() -> void:
		boxes.clear()
		for c in get_children():
			remove_child(c)
			c.queue_free()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), ManualView.PAPER)
		# The spine's shade: darker into the fold.
		for k in 14:
			var a := 0.32 * (1.0 - k / 14.0)
			var x := size.x - (k + 1) * 3.0 if left else k * 3.0
			draw_rect(Rect2(x, 0, 3.0, size.y), Color(ManualView.PAPER_SHADE, a * a))
		var f := ManualView.serif()
		var txt := str(number)
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var x0 := ManualView.PAD_OUTER if left else size.x - ManualView.PAD_OUTER - w
		draw_string(f, Vector2(x0, size.y - 14), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ManualView.INK_DIM)
