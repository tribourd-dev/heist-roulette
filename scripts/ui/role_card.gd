class_name RoleCard
extends Control
## Start-of-heist role card. A short CREW / SABOTEUR "roulette" spin, then your
## role (plus your objective if you're crew), then it fades away. Every player
## gets one, so getting a card gives nothing away. Roles.role_received drives it
## (see game.gd). The text helpers are pure and unit-tested.

const COLOR_CREW := Color(0.85, 0.9, 1.0)
const COLOR_LOYAL := Palette.NORMAL_GOOD
const COLOR_CHAOS := Palette.NORMAL_CHAOS
const COLOR_SABOTEUR := Palette.NORMAL_DANGER

const CREW_TITLE := "You are CREW — pull off the heist, and watch your back."
const SABOTEUR_TITLE := "You are the SABOTEUR — get the alarm tripped, then run out the clock."

## The card's band ends this far above the screen centre: above the crosshair,
## the detection arcs and the "Hold E" prompt (#225), so it never covers them.
## It grows upwards to fit its text and is scaled down if the screen is too
## short (big UI scale), never pushed down (fit_band).
const BAND_BOTTOM := -90.0
const BAND_HALF_WIDTH := 400.0  # K1 (#73): narrower than the old 520
const BAND_PAD := 24.0
const SCREEN_MARGIN := 8.0
const SPIN_TIME := 1.5   # the roulette flicker
const SHOW_TIME := 5.0   # total time on screen
const FADE_TIME := 0.5

var _band: Panel
var _box: VBoxContainer
var _spin: Label
var _title: Label
var _objective: Label
var _card := {}
var _role := ""
var _t := -1.0


## Title, objective text, colour and type label ("LOYAL" / "CHAOS", so colour
## isn't the only signal) for a role. `objective_id` is "" for the saboteur and
## for players who joined mid-heist. `colorblind` picks Palette's safe colours.
static func card_for(role: String, objective_id: String, colorblind := false) -> Dictionary:
	if role == "saboteur":
		return {"title": SABOTEUR_TITLE, "objective": "", "color": Palette.danger(colorblind), "type_label": ""}
	var def := Objectives.get_def(objective_id)
	if def.is_empty():
		return {"title": CREW_TITLE, "objective": "", "color": COLOR_CREW, "type_label": ""}
	var loyal: bool = def.type == Objectives.Type.LOYAL
	return {"title": I18n.t(CREW_TITLE), "objective": I18n.t(def.text),
		"color": Palette.loyal(colorblind) if loyal else Palette.chaos(colorblind),
		"type_label": "LOYAL" if loyal else "CHAOS"}


## Lines for the HUD's secret corner: your objective, or the saboteur's tasks.
static func secret_lines(role: String, objective_id: String, task_lines: PackedStringArray) -> PackedStringArray:
	var lines := PackedStringArray()
	if role == "saboteur":
		lines.append(I18n.t("SABOTAGE — only you can see this"))
		for t in task_lines:
			lines.append("• " + t)
		return lines
	var def := Objectives.get_def(objective_id)
	if not def.is_empty():
		lines.append(I18n.t("YOUR OBJECTIVE (LOYAL)") if def.type == Objectives.Type.LOYAL else I18n.t("YOUR OBJECTIVE (CHAOS)"))
		lines.append(I18n.t(def.text))
	return lines


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# A rounded panel with a gold edge (#73); smaller type than before (K1).
	var band := Panel.new()
	band.add_theme_stylebox_override("panel", UiTheme.box(Color(0.05, 0.06, 0.1, 0.78), UiTheme.ACCENT, 2, 14))
	band.set_anchors_preset(Control.PRESET_CENTER)
	band.offset_left = -BAND_HALF_WIDTH
	band.offset_right = BAND_HALF_WIDTH
	band.offset_top = BAND_BOTTOM - 200.0
	band.offset_bottom = BAND_BOTTOM
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)
	_band = band

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 18  # text clear of the rounded gold edge
	box.offset_right = -18
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(box)
	_box = box

	_spin = _make_label(40)
	box.add_child(_spin)
	_title = _make_label(19)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(_title)
	_objective = _make_label(18)
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(_objective)
	hide()


## Pure (tested): where the band goes on a `screen` (logical size) for text
## `content_h` tall. {top, bottom, half_width} in pixels from the centre, and
## `scale` (< 1 when the text doesn't fit above BAND_BOTTOM).
static func fit_band(screen: Vector2, content_h: float) -> Dictionary:
	var need := content_h + BAND_PAD
	var room := screen.y / 2.0 + BAND_BOTTOM - SCREEN_MARGIN
	return {"top": BAND_BOTTOM - need, "bottom": BAND_BOTTOM,
		"half_width": minf(BAND_HALF_WIDTH, screen.x / 2.0 - 16.0),
		"scale": minf(1.0, room / need) if need > 0.0 else 1.0}


func _fit() -> void:
	var f := fit_band(size, _box.get_combined_minimum_size().y)
	_band.offset_left = -f.half_width
	_band.offset_right = f.half_width
	_band.offset_top = f.top
	_band.offset_bottom = f.bottom
	_band.pivot_offset = Vector2(_band.size.x / 2.0, _band.size.y)  # shrink towards its bottom edge
	_band.scale = Vector2(f.scale, f.scale)


## Spin, then show this player's role. `objective_id` is "" for the saboteur.
func show_role(role: String, objective_id: String) -> void:
	_role = role
	_card = card_for(role, objective_id, Palette.enabled())
	_t = 0.0
	_title.text = ""
	_objective.text = ""
	modulate.a = 1.0
	show()


func hide_card() -> void:
	_t = -1.0
	hide()


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	_fit()
	if _t < SPIN_TIME:
		# Flicker between the two outcomes, slowing down towards the end.
		var step := 0.06 + 0.12 * (_t / SPIN_TIME)
		var crew_now := int(_t / step) % 2 == 0
		_spin.text = "CREW" if crew_now else "SABOTEUR"
		_spin.modulate = COLOR_CREW if crew_now else Palette.danger(Palette.enabled())
		return
	_spin.text = "SABOTEUR" if _role == "saboteur" else "CREW"
	_spin.modulate = _card.color
	_title.text = _card.title
	_objective.text = _card.objective if _card.type_label == "" else "%s — %s" % [tr(_card.type_label), _card.objective]
	_objective.modulate = _card.color
	modulate.a = clampf((SHOW_TIME - _t) / FADE_TIME, 0.0, 1.0)
	if _t >= SHOW_TIME:
		hide_card()


func _make_label(size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
