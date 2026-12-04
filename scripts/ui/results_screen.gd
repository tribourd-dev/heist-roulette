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
## The blooper reel (blooper_reel.gd, in the reveal): 3 to 5 lines under the
## crew that retell the heist, appearing one by one with a soft tick, and each
## player's award beside their name. The lines keep their place from the start
## (they only fade in), so nothing moves and the buttons work at once; Enter,
## A or a click shows the rest. On a small window the reel drops to its best 3
## lines before the body ever scrolls.
##
## The crew photo (crew_photo_view.gd, #424, in the reveal): a polaroid of the
## crew that pops up over the body when the reveal arrives, tucks away by
## itself, and comes back with the "Crew photo" button. It never covers the
## buttons. The reel waits while it's up.
##
## The slow-mo replay (replay_view.gd, #426, in the reveal): the heist's best
## moment replayed in the level, after the photo (one card at a time), with a
## "Replay" button to watch it again. Nothing funny happened: no replay.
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

## The blooper reel: the wait before its first line, then between lines (s).
const REEL_DELAY := 0.9
const REEL_STEP := 0.55
const REEL_FADE := 0.15
## Presses this soon after the reel starts don't skip it (keys still held from the heist).
const REEL_SKIP_GRACE := 0.5
## The fewest reel lines kept when the window is short.
const REEL_MIN := 3
## The tick as a line appears (`sfx_ui_tick`, #444), quiet and pitched up a step per line.
const REEL_TICK := "ui_tick"
const REEL_TICK_DB := -10.0
const GOLD := Color(1, 0.88, 0.35)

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
## The left column's stack: the crew, then the blooper reel.
var _left: VBoxContainer
var _reel_box: VBoxContainer
var _reel_gap: Control
var _reel_head: Label
var _reel_lines: Array[Label] = []
## How many reel lines fit (the rest are hidden), and how many have appeared.
var _reel_keep := 0
var _reel_shown := 0
## Seconds since the reel started on screen; it runs while _reel_live.
var _reel_clock := 0.0
var _reel_live := false
## The body's lines are set closer together (a short window with a long result).
var _tight := false
var _tick: AudioStreamPlayer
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
## The crew photo (#424) and the button that brings it back.
var _photo: CrewPhotoView
var _photo_btn: Button
## The slow-mo replay (#426), its button, and whether it has played by itself yet.
var _replay: ReplayView
var _replay_btn: Button
var _replay_due := false


func _ready() -> void:
	add_to_group("results_screen")  # Achievements (#277) and the tutorial (set_note) talk to it  # the tutorial talks on the panel (set_note)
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
	_left = VBoxContainer.new()
	_left.add_theme_constant_override("separation", 0)
	_left.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_cols.add_child(_left)
	_body = _make_column(_left)
	_reel_box = VBoxContainer.new()
	_reel_box.add_theme_constant_override("separation", 0)
	_reel_box.hide()
	_left.add_child(_reel_box)
	_reel_gap = Control.new()
	_reel_box.add_child(_reel_gap)
	_reel_head = _make_column(_reel_box)
	_reel_head.text = "BLOOPER REEL"
	_reel_head.add_theme_color_override("font_color", GOLD)
	_side = _make_column(_cols)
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
	_note.add_theme_color_override("font_color", GOLD)  # the tutorial prompt's gold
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
	_photo_btn = Button.new()
	_photo_btn.text = "Crew photo"
	_photo_btn.hide()
	_photo_btn.pressed.connect(_toggle_photo)
	row.add_child(_photo_btn)
	_replay_btn = Button.new()
	_replay_btn.text = "Replay"
	_replay_btn.hide()
	_replay_btn.pressed.connect(_toggle_replay)
	row.add_child(_replay_btn)
	var leave := Button.new()
	leave.text = "Leave game"
	leave.pressed.connect(leave_pressed.emit)
	row.add_child(leave)

	_waiting = _make_label(16)
	_waiting.text = "Waiting for the host to start again…"
	_waiting.modulate = Color(0.8, 0.8, 0.8)
	box.add_child(_waiting)
	_tick = AudioStreamPlayer.new()
	_tick.bus = "UI" if AudioServer.get_bus_index("UI") >= 0 else "Master"
	_tick.volume_db = REEL_TICK_DB
	add_child(_tick)
	_replay = ReplayView.new()
	add_child(_replay)
	_photo = CrewPhotoView.new()  # last: over everything else on the panel
	add_child(_photo)
	_photo.closed.connect(_play_replay_if_due)
	resized.connect(_fit_body)


func _toggle_photo() -> void:
	if _photo.is_open():
		_photo.tuck()
	else:
		_replay.tuck()
		_photo.open()


func _toggle_replay() -> void:
	if _replay.is_open():
		_replay.tuck()
	else:
		_photo.tuck()
		_replay_due = false
		_replay.play()


## The replay plays by itself once, after the photo (or at once without one).
func _play_replay_if_due() -> void:
	if _replay_due and _replay.has_clip() and is_visible_in_tree():
		_replay_due = false
		_replay.play()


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
	_set_reel(reveal.get("reel", {}).get("lines", PackedStringArray()))
	_replay.load_clip(reveal.get("replay", {}))
	_replay_btn.visible = _replay.has_clip()
	_replay_due = _replay.has_clip()
	_photo.develop(reveal.get("photo", {}))
	_photo_btn.visible = _photo.has_photo()
	if not _photo.is_open():
		_play_replay_if_due()


## Roles.payout_received: what we earned (Profile.apply_heist's summary).
func set_payout(summary: Dictionary) -> void:
	_payout = summary


var _unlocks := PackedStringArray()


## Achievements (#277): what this heist unlocked or completed, under the payout.
func set_unlocks(lines: PackedStringArray, bonus_cash := 0, bonus_xp := 0) -> void:
	_unlocks = lines
	if not _payout.is_empty() and (bonus_cash > 0 or bonus_xp > 0):
		_payout = with_bonus(_payout, bonus_cash, bonus_xp)  # the bank and rank lines count the bonus


var _award_line := ""


## Earned cosmetics (#443): the one line saying which kit item our crew award
## just unlocked (AwardLocker; "" for none). It goes under the payout.
func set_award_unlock(line: String) -> void:
	_award_line = line


## Pure (#277): a payout summary with challenge money and XP added after it was made.
static func with_bonus(p: Dictionary, cash: int, xp: int) -> Dictionary:
	var q := p.duplicate(true)
	q.cash_total = int(p.get("cash_total", 0)) + cash
	q.xp_total = int(p.get("xp_total", 0)) + xp
	q.rank_after = Progression.rank_for(int(q.xp_total))
	return q


## Pure (#277): the lines for new achievements and completed challenges, or none.
static func format_unlocks(achievement_ids: Array[String], challenge_ids: Array[String]) -> PackedStringArray:
	var out := PackedStringArray()
	if achievement_ids.is_empty() and challenge_ids.is_empty():
		return out
	out.append(I18n.t("UNLOCKED"))
	for id in achievement_ids:
		out.append(I18n.t("Achievement: %s") % I18n.t(Achievements.LIST.get(id, [id, ""])[0]))
	for id in challenge_ids:
		out.append(Challenges.done_line(id))
	return out


## Back to a fresh heist: forget the last reveal and payout.
func clear_reveal() -> void:
	_reveal = {}
	_payout = {}
	_unlocks = PackedStringArray()
	_award_line = ""
	_set_reel(PackedStringArray())
	_photo.clear()
	_photo_btn.hide()
	_replay.clear()
	_replay_btn.hide()
	_replay_due = false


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
		if not _unlocks.is_empty():
			side += "\n\n" + "\n".join(_unlocks)
		if _award_line != "":  # the kit item our crew award just unlocked (#443)
			side += ("\n\n" if _unlocks.is_empty() else "\n") + _award_line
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
	# The whole reel at the largest size that fits; if none does, its best lines;
	# and if those don't either, the same with the lines set closer together.
	for tight: bool in [false, true] if not _reel_lines.is_empty() else [false]:
		_set_tight(tight)
		_reel_keep = _reel_lines.size()
		while true:
			for fs in FONT_SIZES:  # leaves both columns at the size that fits (or the smallest)
				want = maxf(UiTheme.wrapped_height(_body, col_w, fs) + _reel_height(col_w, fs),
					UiTheme.wrapped_height(_side, col_w, fs))
				if want <= room:
					break
			if want <= room or _reel_keep <= mini(REEL_MIN, _reel_lines.size()):
				break
			_reel_keep -= 1
		if want <= room:
			break
	var h := minf(want, room)
	var bar := _scroll.get_v_scroll_bar().get_combined_minimum_size().x + 8.0 if h < want else 0.0
	_scroll.custom_minimum_size = Vector2(col_w * cols + (COL_GAP if two else 0.0) + 2.0 * bar, h)  # both sides: stays centred
	# A focus stop only when there's something to scroll (gamepad and keys).
	_scroll.focus_mode = Control.FOCUS_ALL if h < want else Control.FOCUS_NONE


## The blooper reel's lines (packed; none hides it). They start unseen and
## appear one by one once the panel is up.
func _set_reel(lines: PackedStringArray) -> void:
	for l in _reel_lines:
		l.queue_free()
	_reel_lines.clear()
	for line in lines:
		var l := _make_column(_reel_box)
		l.text = I18n.show(line)
		l.modulate.a = 0.0
		_reel_lines.append(l)
	_reel_box.visible = not _reel_lines.is_empty()
	_reel_shown = 0
	_reel_clock = 0.0
	_reel_live = not _reel_lines.is_empty()
	_fit_body()


## Set the body's lines closer together (the last resort before scrolling).
func _set_tight(on: bool) -> void:
	_tight = on
	var labels: Array[Label] = [_body, _side, _reel_head]
	for l: Label in labels + _reel_lines:
		if on:
			l.add_theme_constant_override("line_spacing", 0)
		else:
			l.remove_theme_constant_override("line_spacing")


## The reel's height at text size `fs`, showing its first _reel_keep lines.
func _reel_height(width: float, fs: int) -> float:
	if _reel_lines.is_empty():
		return 0.0
	_reel_gap.custom_minimum_size.y = roundf(fs * (0.3 if _tight else 0.7))
	_reel_head.custom_minimum_size.x = width
	# Between its lines, the same space a column has between its own.
	var sep := 0 if _tight else _body.get_theme_constant("line_spacing")
	_reel_box.add_theme_constant_override("separation", sep)
	var h := _reel_gap.custom_minimum_size.y + sep + UiTheme.wrapped_height(_reel_head, width, fs)
	for i in _reel_lines.size():
		var l := _reel_lines[i]
		l.visible = i < _reel_keep
		l.custom_minimum_size.x = width
		if l.visible:
			h += sep + UiTheme.wrapped_height(l, width, fs)
	return h


func _process(delta: float) -> void:
	if (_photo.is_open() or _replay.is_open()) and is_visible_in_tree():
		# The room above the buttons row (#424): the photo and the replay never cover them.
		var top := Captions.TOP_BAND_END
		var area := Rect2(MARGIN, top, size.x - 2.0 * MARGIN, _play_again.get_parent().position.y + _box.position.y - top - 8.0)
		_photo.place(area)
		_replay.place(area)
		return  # the reel waits for them
	if _replay_due and _replay.has_clip() and is_visible_in_tree():
		_play_replay_if_due()  # the reveal came while the panel was hidden
		return
	if not _reel_live or not is_visible_in_tree():
		return
	_reel_clock += delta
	while _reel_live and _reel_clock >= REEL_DELAY + REEL_STEP * _reel_shown:
		_show_reel_line(true)


## Enter, A or a click shows the rest of the reel at once. The press isn't
## used up: a button under it still gets it.
func _input(e: InputEvent) -> void:
	# P saves the crew photo (#424).
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_P and is_visible_in_tree() and _photo.has_photo():
		_photo.save_png()
		get_viewport().set_input_as_handled()
		return
	if not _reel_live or not is_visible_in_tree() or _reel_clock < REEL_SKIP_GRACE or not e.is_pressed() or e.is_echo():
		return
	if e.is_action("ui_accept") or (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		skip_reel()


## Show every reel line now (no ticks).
func skip_reel() -> void:
	while _reel_live:
		_show_reel_line(false)


func _show_reel_line(animated: bool) -> void:
	if _reel_shown >= mini(_reel_keep, _reel_lines.size()):
		_reel_live = false
		return
	var l := _reel_lines[_reel_shown]
	_reel_shown += 1
	if not animated:
		l.modulate.a = 1.0
		return
	create_tween().tween_property(l, "modulate:a", 1.0, REEL_FADE)
	if _tick.stream == null:
		var f := Sfx.file_for(REEL_TICK)
		_tick.stream = load(f) if f != "" else Sfx.placeholder(REEL_TICK)
	_tick.pitch_scale = 1.0 + 0.06 * (_reel_shown - 1)  # each line a touch higher
	_tick.play()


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
	var awards: Dictionary = reveal.get("reel", {}).get("awards", {})
	var lines := PackedStringArray()
	for p in players:
		var who: String = p.name
		if awards.has(p.id):
			who += " “%s”" % I18n.t(awards[p.id])  # the crew award, like a nickname
		var line := "%s — %s" % [who, I18n.show(p.status)]
		if p.id == saboteur:
			line += " · " + I18n.t("INFORMANT")
		elif objectives.has(p.id):
			line += " · " + Objectives.get_def(objectives[p.id]).get("text", "?")
			if completed.has(p.id):
				line += " ✓" if completed[p.id] else " ✗"
		lines.append(line)
	var lu: Dictionary = reveal.get("lineup", {})
	if not lu.is_empty():  # the vote before the reveal (#376)
		var names := {Lineup.NOBODY: I18n.t("no saboteur")}
		for p in players:
			names[int(p.id)] = str(p.name)
		lines.append("")
		lines.append(I18n.t("THE LINEUP"))
		var ballots: Dictionary = lu.get("ballots", {})
		for p in players:
			if ballots.has(p.id):
				lines.append("%s → %s" % [p.name, names.get(int(ballots[p.id]), "?")])  # i18n-ignore (names)
		var v: Dictionary = lu.get("verdict", {})
		match str(v.get("kind", "")):
			"caught":
				lines.append(I18n.t("Verdict: the saboteur got caught."))
			"framed":
				lines.append(I18n.t("Verdict: %s got framed.") % names.get(int(v.get("target", 0)), "?"))
			"nobody":
				lines.append(I18n.t("Verdict: no saboteur, and the crew knew it."))
			_:
				lines.append(I18n.t("Verdict: split, no majority."))
	lines.append("")
	if str(reveal.get("ending", "")) != "":
		lines.append(I18n.show(reveal.ending))  # the Informant's ending (#517)
	if saboteur == -1:
		lines.append(I18n.t("There was no informant this time."))
	elif reveal.get("saboteur_left", false):
		lines.append(I18n.t("The informant (%s) left the game.") % PlayerScript.name_for(saboteur))
	else:
		lines.append(I18n.t("%s was the informant.") % PlayerScript.name_for(saboteur))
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
			return {"text": "THE INFORMANT WINS", "color": Palette.danger(colorblind)}
	return {}


func _apply_reveal_title() -> void:
	var t := title_for(_reveal.get("winner", "none"), Palette.enabled())
	if not t.is_empty():
		_title.text = t.text
		_title.modulate = t.color


## One body column: wrapped, left-aligned text in `parent` (the columns' row,
## or the left column's stack).
func _make_column(parent: Node) -> Label:
	var l := _make_label(FONT_SIZES[0])
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN  # both columns start at the top
	parent.add_child(l)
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


## The blooper reel's lines that fit, in order (for tests).
func reel_labels() -> Array[Label]:
	return _reel_lines.slice(0, _reel_keep)


## How many reel lines have appeared so far (for tests).
func reel_shown() -> int:
	return _reel_shown


## The body's scroll area (for tests).
func body_scroll() -> ScrollContainer:
	return _scroll


## The crew photo (for tests).
func crew_photo() -> CrewPhotoView:
	return _photo


## The "Crew photo" button (for tests).
func photo_button() -> Button:
	return _photo_btn


## The slow-mo replay and its button (for tests).
func replay_view() -> ReplayView:
	return _replay


func replay_button() -> Button:
	return _replay_btn


## The BUSTED stamp (for tests).
func stamp() -> BustedStamp:
	return _stamp
