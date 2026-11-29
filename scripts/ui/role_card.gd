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

## The card's band, in pixels from the screen centre: above the crosshair, the
## detection arcs and the "Hold E" prompt (#225), so it never covers them.
const BAND_TOP := -262.0  # at 720p this clears a 2-line banner at the top
const BAND_BOTTOM := -90.0
const SPIN_TIME := 1.5   # the roulette flicker
const SHOW_TIME := 5.0   # total time on screen
const FADE_TIME := 0.5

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

	var band := ColorRect.new()
	band.color = Color(0, 0, 0, 0.7)
	band.set_anchors_preset(Control.PRESET_CENTER)
	band.offset_left = -520
	band.offset_right = 520
	band.offset_top = BAND_TOP
	band.offset_bottom = BAND_BOTTOM
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(box)

	_spin = _make_label(54)
	box.add_child(_spin)
	_title = _make_label(24)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(_title)
	_objective = _make_label(22)
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(_objective)
	hide()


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
