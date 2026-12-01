class_name ResultsScreen
extends ColorRect
## End-of-heist panel: outcome title, summary text, Play again (host only) and
## Leave game. Emits signals; the game scene decides what they do.
##
## The Reveal (#23): once Roles' reveal arrives, the title says who won and the
## body lists each player's outcome + objective (✓/✗ when tracked, #11) and
## unmasks the saboteur.
##
## First impression: the body is two columns (the reveal and objectives on the
## left; the outcome, payout, XP and rank on the right) at the largest text size
## that fits, so a typical result needs no scrolling at 1280x720, even at UI
## scale 1.5. The layout seed isn't shown (it goes to the log).
##
## The tutorial puts its words here while the panel is up (set_note: its own
## prompt would sit under the panel), plus a button for its next step
## (set_extra: "Advanced training").

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")
const GREEN := Palette.NORMAL_GOOD
const RED := Palette.NORMAL_DANGER
## Space kept clear below the panel (px, before UI scaling).
const MARGIN := 16.0
## How far one press of up / down scrolls the body (px).
const SCROLL_STEP := 60
## The body's two columns: widest column and the gap between them (px).
const COL_MAX := 520.0
const COL_GAP := 36.0
## Body text sizes tried, largest first, until the body fits without scrolling
## (the scroll bar is only the last resort).
const FONT_SIZES: Array[int] = [18, 16, 14, 13, 12]

signal play_again_pressed
signal leave_pressed
signal extra_pressed

## The widest the tutorial's note gets (px).
const NOTE_MAX := 760.0

var _title: Label
var _stamp: BustedStamp
## The left column: the outcome, everyone's status and objective, the saboteur.
var _body: Label
## The right column: the payout, XP, rank and bank. Hidden until it arrives.
var _side: Label
var _cols: HBoxContainer
## The body scrolls only when it's taller than the window allows even at the
## smallest text size, so the title and buttons always stay on screen.
var _scroll: ScrollContainer
var _box: VBoxContainer
var _play_again: Button
## Demo builds only (#89): opens the store page.
var _wishlist: Button
var _waiting: Label
## The tutorial's note under the title, and its extra button (hidden when unset).
var _note: Label
var _extra: Button
## Roles' reveal for the heist just ended, or {} until it arrives.
var _reveal := {}
## Our own payout summary (#77), or {} until it arrives.
var _payout := {}


func _ready() -> void:
	add_to_group("results_screen")  # the tutorial talks on the panel (set_note)
	color = Color(0, 0, 0, 0.82)  # a solid enough backing to read over any scene
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	# A centred column between the captions' band at the top (they dock there
	# while this is up, K12) and MARGIN off the bottom.
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.0
	box.anchor_bottom = 1.0
	box.offset_top = Captions.TOP_BAND_END
	box.offset_bottom = -MARGIN
	box.custom_minimum_size.x = 440
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	# Reveal lines can be wider than the box: grow both ways so it stays centred.
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	_box = box

	_title = _make_label(34)
	box.add_child(_title)
	_stamp = BustedStamp.new()  # the comic stamp on a failed heist (#73)
	add_child(_stamp)
	_stamp.anchor = _title
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cols = HBoxContainer.new()
	_cols.add_theme_constant_override("separation", int(COL_GAP))
	_cols.alignment = BoxContainer.ALIGNMENT_CENTER
	_cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_cols)
	_body = _make_column()
	_side = _make_column()
	_side.hide()
	box.add_child(_scroll)
	_scroll.gui_input.connect(_scroll_input)

	if Demo.is_demo():
		var thanks := _make_label(18)
		thanks.text = "Thanks for playing the Heist Roulette demo!"
		box.add_child(thanks)

	# The tutorial's note sits just above the buttons (clear of the title's stamp).
	_note = _make_label(20)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.add_theme_color_override("font_color", Color(1, 0.88, 0.35))  # the tutorial prompt's gold
	_note.hide()
	box.add_child(_note)

	# The buttons share one row: a row less to fit at a large interface size.
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	_play_again = Button.new()
	_play_again.text = "Play again"
	_play_again.pressed.connect(play_again_pressed.emit)
	row.add_child(_play_again)
	_extra = Button.new()
	_extra.hide()
	_extra.pressed.connect(extra_pressed.emit)
	row.add_child(_extra)
	if Demo.is_demo():
		_wishlist = Button.new()
		_wishlist.text = "Wishlist on Steam"
		_wishlist.pressed.connect(Demo.open_store)
		row.add_child(_wishlist)
	var leave := Button.new()
	leave.text = "Leave game"
	leave.pressed.connect(leave_pressed.emit)
	row.add_child(leave)

	_waiting = _make_label(16)
	_waiting.text = "Waiting for the host to start again…"
	_waiting.modulate = Color(0.8, 0.8, 0.8)
	box.add_child(_waiting)
	resized.connect(_fit_body)


## The tutorial's words under the title ("" hides them). Already translated.
func set_note(text: String) -> void:
	if _note.text == text and _note.visible == (text != ""):
		return
	_note.text = text
	_note.visible = text != ""
	_fit_body()


## A button for the tutorial's next step next to Play again ("" hides it). Translated.
func set_extra(label: String) -> void:
	if _extra.text == label and _extra.visible == (label != ""):
		return
	_extra.text = label
	_extra.visible = label != ""


func note_label() -> Label:
	return _note


func extra_button() -> Button:
	return _extra


## The demo's wishlist button, or null in the full game (for tests).
func wishlist_button() -> Button:
	return _wishlist


## Show the panel. Only the host gets the Play again button.
func show_result(success: bool, is_host: bool) -> void:
	_title.text = tr("HEIST COMPLETE") if success else tr("HEIST FAILED")
	_title.modulate = Palette.good(Palette.enabled()) if success else Palette.danger(Palette.enabled())
	_apply_reveal_title()
	_play_again.visible = is_host
	_waiting.visible = not is_host
	show()
	_fit_body()
	_stamp.stamp(not success)  # once shown, so it's laid out on the screen
	UiFocus.focus_first(self)  # gamepad navigation (Phase 10)


## Roles.reveal_received: who won, the saboteur, everyone's objectives.
func set_reveal(reveal: Dictionary) -> void:
	_reveal = reveal
	_apply_reveal_title()


## Roles.payout_received: what we earned (Profile.apply_heist's summary).
func set_payout(summary: Dictionary) -> void:
	_payout = summary


## Back to a fresh heist: forget the last reveal and payout.
func clear_reveal() -> void:
	_reveal = {}
	_payout = {}


## players: [{id, name, status}] (status: escaped / caught / tied / left behind / busted).
## Two columns once the payout is in: the crew (everyone's outcome, objective,
## the saboteur) on the left; the heist's outcome and our payout on the right.
func update_body(result_text: String, players: Array) -> void:
	var crew := PackedStringArray()
	if _reveal.is_empty():
		for p in players:
			crew.append("%s — %s" % [p.name, I18n.show(p.status)])
	else:
		crew.append_array(format_reveal(_reveal, players))
	var outcome := I18n.show(result_text)
	var body := outcome + "\n\n" + "\n".join(crew)
	var side := ""
	if not _payout.is_empty():
		body = "\n".join(crew)
		side = outcome + "\n\n" + "\n".join(format_payout(_payout))
	if body == _body.text and side == _side.text:
		return  # called every frame while shown: lay out only on a change
	_body.text = body
	_side.text = side
	_fit_body()


## Lay the body out: one or two columns as wide as the window allows, at the
## largest text size that fits between the captions' band, the title and the
## buttons; it scrolls only if even the smallest size doesn't fit.
func _fit_body() -> void:
	if _scroll == null:
		return
	var screen := get_viewport_rect().size
	var two := _side.text != ""
	_side.visible = two
	var cols := 2.0 if two else 1.0
	var col_w := minf(COL_MAX, (screen.x - 4.0 * MARGIN - (COL_GAP if two else 0.0)) / cols)
	_note.custom_minimum_size.x = minf(NOTE_MAX, screen.x - 4.0 * MARGIN)
	var others := 0.0
	var shown := 0
	for c in _box.get_children():
		if c is Control and c.visible:
			shown += 1
			if c != _scroll:
				others += c.get_combined_minimum_size().y
	others += _box.get_theme_constant("separation") * maxi(0, shown - 1)
	var room := maxf(0.0, screen.y - Captions.TOP_BAND_END - MARGIN - others)
	for l in [_body, _side]:
		l.custom_minimum_size.x = col_w
	var want := 0.0
	for fs in FONT_SIZES:  # leaves both columns at the size that fits (or the smallest)
		want = maxf(UiTheme.wrapped_height(_body, col_w, fs), UiTheme.wrapped_height(_side, col_w, fs))
		if want <= room:
			break
	var h := minf(want, room)
	var bar := _scroll.get_v_scroll_bar().get_combined_minimum_size().x + 8.0 if h < want else 0.0
	_scroll.custom_minimum_size = Vector2(col_w * cols + (COL_GAP if two else 0.0) + 2.0 * bar, h)  # both sides: stays centred
	# A focus stop only when there's something to scroll (gamepad and keys).
	_scroll.focus_mode = Control.FOCUS_ALL if h < want else Control.FOCUS_NONE


## Up / down scroll the focused body; at either end they move focus on as usual.
func _scroll_input(e: InputEvent) -> void:
	if not e.is_pressed():
		return
	var bar := _scroll.get_v_scroll_bar()
	var step := SCROLL_STEP
	if e.is_action("ui_down") and _scroll.scroll_vertical < int(bar.max_value - bar.page):
		_scroll.scroll_vertical += step
	elif e.is_action("ui_up") and _scroll.scroll_vertical > 0:
		_scroll.scroll_vertical -= step
	else:
		return
	get_viewport().set_input_as_handled()


## The payout summary: each line, the total, XP and rank. Pure.
static func format_payout(p: Dictionary) -> PackedStringArray:
	var out := PackedStringArray([I18n.t("YOUR PAYOUT")])
	for l in p.get("lines", []):
		var amount: int = l[1]
		out.append("%s   %s$%s" % [I18n.show(l[0]), "-" if amount < 0 else "+", HeistScript.money(absi(amount))])
	out.append(I18n.t("Total: $%s   ·   +%d XP") % [HeistScript.money(p.get("total", 0)), p.get("xp", 0)])
	var before: int = p.get("rank_before", 1)
	var after: int = p.get("rank_after", before)
	var xp_total: int = p.get("xp_total", 0)
	var bar := Progression.rank_progress(xp_total)
	var filled := int(round(bar * 20))
	var rank_line := I18n.t("Rank %d") % after + "  [%s%s]" % ["#".repeat(filled), "-".repeat(20 - filled)]
	if after > before:
		rank_line = I18n.t("RANK UP → %d!") % after + "   " + rank_line
	out.append(rank_line)
	out.append(I18n.t("Bank: $%s") % HeistScript.money(p.get("cash_total", 0)))
	return out


## Body lines for the reveal: one per player, a blank, then the saboteur line.
static func format_reveal(reveal: Dictionary, players: Array) -> PackedStringArray:
	var saboteur: int = reveal.get("saboteur", -1)
	var objectives: Dictionary = reveal.get("objectives", {})
	var completed: Dictionary = reveal.get("completed", {})
	var lines := PackedStringArray()
	for p in players:
		var line := "%s — %s" % [p.name, I18n.show(p.status)]
		if p.id == saboteur:
			line += " · SABOTEUR"
		elif objectives.has(p.id):
			line += " · " + Objectives.get_def(objectives[p.id]).get("text", "?")
			if completed.has(p.id):
				line += " ✓" if completed[p.id] else " ✗"
		lines.append(line)
	lines.append("")
	if saboteur == -1:
		lines.append(I18n.t("There was no saboteur this time."))
	elif reveal.get("saboteur_left", false):
		lines.append(I18n.t("The saboteur (%s) left the game.") % PlayerScript.name_for(saboteur))
	else:
		lines.append(I18n.t("The saboteur was: %s") % PlayerScript.name_for(saboteur))
	return lines


## One player's outcome. van_left: the van drove off (with anyone in it), so a
## free player who wasn't aboard was left behind, even if the heist failed.
static func player_status(escaped: bool, caught: bool, tied: bool, van_left: bool) -> String:
	if escaped:
		return I18n.pack("escaped")
	if caught:
		return I18n.pack("caught")
	if tied:
		return I18n.pack("tied")
	return I18n.pack("left behind") if van_left else I18n.pack("busted")


## {text, color} for the winner, or {} to keep the heist's own title ("none").
static func title_for(winner: String, colorblind := false) -> Dictionary:
	match winner:
		"crew":
			return {"text": "CREW WINS", "color": Palette.good(colorblind)}
		"saboteur":
			return {"text": "SABOTEUR WINS", "color": Palette.danger(colorblind)}
	return {}


func _apply_reveal_title() -> void:
	var t := title_for(_reveal.get("winner", "none"), Palette.enabled())
	if not t.is_empty():
		_title.text = t.text
		_title.modulate = t.color


## One body column: wrapped, left-aligned text in the columns' row.
func _make_column() -> Label:
	var l := _make_label(FONT_SIZES[0])
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN  # both columns start at the top
	_cols.add_child(l)
	return l


func _make_label(size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	return l


## The column holding title, body and buttons (for tests).
func body_box() -> VBoxContainer:
	return _box


## The body's columns: [reveal, payout] (for tests).
func columns() -> Array[Label]:
	return [_body, _side]


## The body's scroll area (for tests).
func body_scroll() -> ScrollContainer:
	return _scroll


## The BUSTED stamp (for tests).
func stamp() -> BustedStamp:
	return _stamp
