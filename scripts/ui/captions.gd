class_name Captions
extends VBoxContainer
## Sound captions (#94): short "[Alarm blaring]" lines near the bottom of the
## screen for the heist's big audio moments, so they also reach players who
## can't hear them. Driven by the synced heist state (works the same on every
## peer); the Settings "captions" toggle hides them. cues() is pure and tested.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const SHOW_TIME := 4.0
const MAX_LINES := 3
## The same caption arriving again this soon (seconds) merges into one "×N" line.
const MERGE_TIME := 1.5
## Police timer (seconds left) under which "sirens getting closer" is captioned once.
const SIRENS_CLOSE := 15.0
## Docked at the top (over a menu or the results), at most this many lines: the
## results screen needs the room (first impression; repeats merge anyway).
const MAX_LINES_TOP := 2
## Docked at the top, a full stack of MAX_LINES_TOP captions ends above this
## (px): the results screen starts its column below it (test_results_fit.gd).
const TOP_BAND_END := 118.0

var _prev := {}
var _lines: Array[Dictionary] = []  # {label, t, text, count}


## Pure: caption lines for the change from snapshot `prev` to `now`
## ({state, vault_open, cameras_on, cuffed, time_left}; see snapshot()).
static func cues(prev: Dictionary, now: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if prev.is_empty() or now.state == HeistScript.State.STAGING:
		return out  # first look, or a reset back to the van: nothing happened
	if now.state != prev.state:
		match now.state:
			HeistScript.State.ALARM: out.append(I18n.t("[Alarm blaring]"))
			HeistScript.State.ESCAPED: out.append(I18n.t("[Van doors slam, engine roars]"))
			HeistScript.State.FAILED: out.append(I18n.t("[Police sirens all around]"))
			HeistScript.State.ASSAULT: out.append(I18n.t("[Police burst in]"))
	if now.vault_open and not prev.vault_open:
		out.append(I18n.t("[Vault door grinds open]"))
	if now.cameras_on != prev.cameras_on:
		out.append(I18n.t("[Cameras hum back on]") if now.cameras_on else I18n.t("[Cameras power down]"))
	if now.cuffed > prev.cuffed:
		out.append(I18n.t("[Handcuffs click]"))
	if now.state == HeistScript.State.ALARM and prev.state == HeistScript.State.ALARM \
			and now.time_left < SIRENS_CLOSE and prev.time_left >= SIRENS_CLOSE:
		out.append(I18n.t("[Sirens getting closer]"))
	return out


## The parts of the heist's synced state that captions follow.
static func snapshot(heist: Node) -> Dictionary:
	return {"state": heist.state, "vault_open": heist.vault_open, "cameras_on": heist.cameras_on,
		"cuffed": heist.cuffed_ids.size(), "time_left": heist.time_left}


func _ready() -> void:
	add_to_group("captions")
	dock_top(false)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Bottom centre while playing; at the top while a menu or the results screen
## is up, so captions never cover its buttons (K12). Called by game.gd.
func dock_top(top: bool) -> void:
	is_docked_top = top
	if top:
		set_anchors_preset(Control.PRESET_CENTER_TOP)
		offset_top = 42  # under the HUD's status line
		offset_bottom = 102
		grow_vertical = Control.GROW_DIRECTION_END
		alignment = BoxContainer.ALIGNMENT_BEGIN
	else:
		set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		offset_top = -170
		offset_bottom = -90
		grow_vertical = Control.GROW_DIRECTION_BEGIN
		alignment = BoxContainer.ALIGNMENT_END
	offset_left = -320
	offset_right = 320
	_trim()


var is_docked_top := false


func _process(delta: float) -> void:
	var heist := get_tree().get_first_node_in_group("heist")
	if heist == null:
		_prev = {}
		return
	var now := snapshot(heist)
	var on := Settings.get_value("captions") as bool
	for text in cues(_prev, now):
		if on:
			add_line(text)
	_prev = now
	for l in _lines.duplicate():
		l.t -= delta
		l.label.modulate.a = clampf(l.t, 0.0, 1.0)
		if l.t <= 0.0 or not on:
			l.label.queue_free()
			_lines.erase(l)


## The caption for `text` arriving `count` times in a row: "[Guard: Intruders!] ×3". Pure.
static func counted(text: String, count: int) -> String:
	return text if count <= 1 else "%s ×%d" % [text, count]


## Show one caption line (oldest goes first past MAX_LINES). The same text again
## within MERGE_TIME of its last arrival bumps that line's ×N count instead of
## stacking a copy (three guards shouting the same thing are one caption).
func add_line(text: String) -> void:
	for l in _lines:
		if l.text == text and SHOW_TIME - l.t <= MERGE_TIME:
			l.count += 1
			l.t = SHOW_TIME
			l.label.text = counted(text, l.count)
			# Now the newest: last in the stack, so the trim doesn't take it first.
			_lines.erase(l)
			_lines.append(l)
			move_child(l.label, -1)
			return
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	_lines.append({"label": label, "t": SHOW_TIME, "text": text, "count": 1})
	_trim()


## At most MAX_LINES (MAX_LINES_TOP docked over a menu or the results), oldest first.
func _trim() -> void:
	var most := MAX_LINES_TOP if is_docked_top else MAX_LINES
	while _lines.size() > most:
		_lines.pop_front().label.queue_free()


## Captions on screen right now (for tests).
func line_texts() -> Array[String]:
	var out: Array[String] = []
	for l in _lines:
		out.append(l.label.text)
	return out
