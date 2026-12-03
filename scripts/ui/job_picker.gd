class_name JobPicker
extends ColorRect
## The job board's picker: at staging, the host presses E on the board by the van
## and picks the target from a list instead of cycling through every one (each
## step rebuilt the level). One card per target (JobListings): name, pitch,
## storeys and ways in, and whether you've escaped from it before; the loaded
## one is marked in words, not just colour.
## Mouse, keyboard and gamepad: arrows / D-pad move, Enter / A or a click picks,
## Esc / B closes. Emits `picked`; game.gd sends it to the host (Heist.request_job).
## Built in code like the other UI; sized to the viewport, so it fits at any
## window size and interface scale (the list scrolls when it can't).

signal picked(id: String)
signal closed

## Margin to the screen edge, the most room the panel takes, a card's narrowest
## width before the grid drops to one column, and the gap between cards (px).
const EDGE := 20.0
const MAX_SIZE := Vector2(1000, 680)
const MIN_CARD := 360.0
const GAP := 8.0
## Inside a card: padding and the gap between its lines (px). Sized so all
## eight targets fit at 1280x720 without scrolling.
const PAD := 10.0
const LINE_GAP := 2.0
const NAME_SIZE := 18
const TEXT_SIZE := 14

var _panel: Panel
var _title: Label
var _subtitle: Label
var _scroll: ScrollContainer
var _grid: GridContainer
var _footer: Label
var _cards: Array[Button] = []
var _entries: Array[Dictionary] = []
## The device the footer's button names were written for (they follow Glyphs).
var _footer_pad := false


func _ready() -> void:
	add_to_group("job_picker")
	color = Color(0, 0, 0, 0.72)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_panel = Panel.new()
	# Opaque: the banner and the brief panel behind it mustn't read through.
	_panel.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.PANEL, 1.0), Color(1, 1, 1, 0.12), 2))
	add_child(_panel)

	_title = Label.new()
	_title.text = "PICK THE JOB"
	_title.add_theme_font_size_override("font_size", 28)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_title)

	_subtitle = Label.new()
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_subtitle)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true  # D-pad down past the bottom scrolls the list
	_panel.add_child(_scroll)

	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", int(GAP))
	_grid.add_theme_constant_override("v_separation", int(GAP))
	_scroll.add_child(_grid)

	_footer = Label.new()
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_footer)

	get_viewport().size_changed.connect(_fit)
	hide()


## Show the picker with `entries` (JobListings.entries()) and the crew's
## difficulty tier name (already translated). Focus starts on the current target.
func open(entries: Array[Dictionary], tier_name: String) -> void:
	_entries = entries
	_subtitle.text = tr("Difficulty: %s. Change it on the sign under the board.") % tier_name
	if Demo.is_demo():
		_subtitle.text += " " + tr("More jobs in the full game.")  # the demo's list is just the bank
	elif not Levels.all_levels and Levels.available().size() < Levels.ORDER.size():
		_subtitle.text += " " + tr("More jobs coming after launch.")  # the launch roster (Levels.LAUNCH)
	_footer_pad = not Glyphs.gamepad
	_update_footer()
	for c in _cards:
		_grid.remove_child(c)  # now: the grid lays out only the new cards
		c.queue_free()
	_cards.clear()
	for e in entries:
		_cards.append(_make_card(e))
	show()
	_fit()
	_focus_start.call_deferred()


## Focus the loaded target's card (the first if it isn't listed), once laid out.
func _focus_start() -> void:
	if not visible or _cards.is_empty():
		return
	var c := _cards[maxi(current_index(_entries), 0)]
	if c.is_inside_tree():
		c.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


## The ids on the cards, in order (tests).
func ids() -> Array[String]:
	var out: Array[String] = []
	for e in _entries:
		out.append(e.id)
	return out


## The card for target `id`, or null (tests, scenarios).
func card(id: String) -> Button:
	for i in _entries.size():
		if _entries[i].id == id:
			return _cards[i]
	return null


## The id of the card with keyboard / gamepad focus, or "" (tests, scenarios).
func focused_id() -> String:
	for i in _cards.size():
		if _cards[i].has_focus():
			return _entries[i].id
	return ""


## Card columns in the current layout (1 or 2).
func columns() -> int:
	return _grid.columns


## Pure: the index of the loaded target among `entries`, or -1.
static func current_index(entries: Array[Dictionary]) -> int:
	for i in entries.size():
		if entries[i].get("current", false):
			return i
	return -1


## Pure: how many card columns fit a list `width` px wide (1 or 2).
static func columns_for(width: float) -> int:
	return 2 if width >= 2.0 * MIN_CARD + GAP else 1


## Pure: the panel's size on a `screen`-sized viewport (already divided by the
## interface scale: that's what the UI lays out in).
static func panel_size(screen: Vector2) -> Vector2:
	return Vector2(minf(MAX_SIZE.x, screen.x - 2.0 * EDGE), minf(MAX_SIZE.y, screen.y - 2.0 * EDGE))


func _process(_delta: float) -> void:
	if not visible:
		return
	var heist := get_tree().get_first_node_in_group("heist")
	if heist != null and not heist.is_staging():
		close()  # the heist started under us (a dev timer); game.gd closes it on leaving
		return
	_update_footer()


## The controls line, in the buttons of the device used last (Glyphs).
func _update_footer() -> void:
	if _footer_pad == Glyphs.gamepad:
		return
	_footer_pad = Glyphs.gamepad
	var line := tr("{ui_accept} or click: take the job   ·   {ui_cancel}: close")
	if Glyphs.gamepad:
		line = tr("{ui_accept}: take the job   ·   {ui_cancel}: close")
	_footer.text = Glyphs.fill(line)
	_fit()


func _input(event: InputEvent) -> void:
	# Esc / B closes it (before game.gd would open the pause menu on the same press).
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _make_card(e: Dictionary) -> Button:
	var b := Button.new()
	b.name = "Job_%s" % e.id
	b.focus_mode = Control.FOCUS_ALL
	b.clip_contents = true
	if e.get("current", false):
		# The loaded target: a lighter card with a coloured edge, and a tag in words.
		var good := Palette.good(Palette.enabled())
		b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.PANEL_LIGHT, good, 2))
		b.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.PANEL_LIGHT.lightened(0.08), good, 2))
	var id: String = e.id
	b.pressed.connect(func() -> void: _pick(id))
	var name_l := _line("Name", e.name, NAME_SIZE, UiTheme.TEXT)  # i18n-ignore (node name)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # the banks' long names wrap, never cut (stage 6, K45)
	b.add_child(name_l)
	if e.get("current", false):
		var tag := _line("Tag", tr("CURRENT JOB"), TEXT_SIZE - 2, Palette.good(Palette.enabled()))  # i18n-ignore (node name)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.add_child(tag)
	var pitch := _line("Pitch", e.pitch, TEXT_SIZE, UiTheme.TEXT)  # i18n-ignore (node name)
	pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(pitch)
	var facts := _line("Facts", JobListings.facts(e.storeys, e.ways_in), TEXT_SIZE, UiTheme.ACCENT)  # i18n-ignore (node name)
	facts.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_child(facts)
	if e.get("cleared", false):
		# Your own record (the profile): you've escaped from this one before.
		var done := _line("Cleared", tr("ESCAPED BEFORE"), TEXT_SIZE - 2, UiTheme.TEXT_DIM)  # i18n-ignore (node name)
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.add_child(done)
	_grid.add_child(b)
	return b


func _line(n: String, text: String, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.name = n
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # translated already (JobListings)
	return l


func _pick(id: String) -> void:
	hide()
	closed.emit()
	picked.emit(id)


## Lay the panel out for the viewport: centred, cards in one or two columns,
## every card as tall as the tallest (their pitches wrap at the card's width).
func _fit() -> void:
	if not visible or _panel == null:
		return
	var screen := get_viewport_rect().size
	var ps := panel_size(screen)
	_panel.position = (screen - ps) / 2.0
	_panel.size = ps
	var inner := ps.x - 2.0 * PAD
	var y := PAD
	_title.position = Vector2(PAD, y)
	_title.size = Vector2(inner, 0)
	y += _title.get_minimum_size().y
	var sub_h := UiTheme.wrapped_height(_subtitle, inner, TEXT_SIZE)
	_subtitle.position = Vector2(PAD, y)
	_subtitle.size = Vector2(inner, sub_h)
	y += sub_h + GAP
	var foot_h := UiTheme.wrapped_height(_footer, inner, TEXT_SIZE)

	var cols := columns_for(inner)
	_grid.columns = cols
	var card_w := floorf((inner - GAP * (cols - 1)) / cols) - 1.0
	var text_w := card_w - 2.0 * PAD
	var card_h := 0.0
	for c in _cards:
		card_h = maxf(card_h, _layout_card(c, text_w))
	for c in _cards:
		c.custom_minimum_size = Vector2(card_w, card_h)
	# No taller than the cards need (the demo's one card); scrolls if they can't fit.
	var rows := ceili(_cards.size() / float(cols))
	var grid_h := rows * card_h + maxf(0.0, rows - 1.0) * GAP
	ps.y = minf(ps.y, y + grid_h + GAP + foot_h + PAD)
	_panel.position = (screen - ps) / 2.0
	_panel.size = ps
	_footer.position = Vector2(PAD, ps.y - PAD - foot_h)
	_footer.size = Vector2(inner, foot_h)
	_scroll.position = Vector2(PAD, y)
	_scroll.size = Vector2(inner, maxf(0.0, _footer.position.y - GAP - y))


## Places a card's lines at text width `w`; returns the card's height.
func _layout_card(c: Button, w: float) -> float:
	var y := PAD
	var name_l := c.get_node("Name") as Label
	var tag := c.get_node_or_null("Tag") as Label
	var tag_w := tag.get_minimum_size().x if tag != null else 0.0
	var name_w := maxf(0.0, w - tag_w - (GAP if tag != null else 0.0))
	var name_h := UiTheme.wrapped_height(name_l, name_w, NAME_SIZE)
	name_l.position = Vector2(PAD, y)
	name_l.size = Vector2(name_w, name_h)
	if tag != null:
		tag.position = Vector2(PAD + w - tag_w, y + 3.0)
		tag.size = Vector2(tag_w, 0)
	y += name_h + LINE_GAP
	var pitch := c.get_node("Pitch") as Label
	var ph := UiTheme.wrapped_height(pitch, w, TEXT_SIZE)
	pitch.position = Vector2(PAD, y)
	pitch.size = Vector2(w, ph)
	y += ph + LINE_GAP
	var facts := c.get_node("Facts") as Label
	var done := c.get_node_or_null("Cleared") as Label
	var done_w := done.get_minimum_size().x if done != null else 0.0
	facts.position = Vector2(PAD, y)
	facts.size = Vector2(maxf(0.0, w - done_w - (GAP if done != null else 0.0)), 0)
	if done != null:
		done.position = Vector2(PAD + w - done_w, y + 2.0)
		done.size = Vector2(done_w, 0)
	y += facts.get_minimum_size().y
	return y + PAD
