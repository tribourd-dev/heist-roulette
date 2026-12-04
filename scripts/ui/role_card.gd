class_name RoleCard
extends Control
## Start-of-heist role card. A short CREW / SABOTEUR "roulette" spin, then your
## role and where your secret objective is, then it shrinks into the secret
## corner (bottom left), which appears as it lands (#278). The first
## interaction collapses it early; showing the corner again with its key
## recalls it. It never repeats the objective itself (the corner has it). Every
## player gets one, so getting a card gives nothing away. Roles.role_received
## drives it (see game.gd). The text helpers are pure and unit-tested.

## The card finished shrinking into the corner (game.gd reveals the corner).
signal collapsed

const COLOR_CREW := Color(0.85, 0.9, 1.0)
const COLOR_LOYAL := Palette.NORMAL_GOOD
const COLOR_CHAOS := Palette.NORMAL_CHAOS
const COLOR_SABOTEUR := Palette.NORMAL_DANGER

const CREW_TITLE := "You are CREW — make the score and get out. An informant? Maybe not."
const SABOTEUR_TITLE := "You are the INFORMANT — get the evidence, call it in, ride the van."

## The card's band ends this far above the screen centre: above the crosshair,
## the detection arcs and the "Hold E" prompt (#225), so it never covers them.
## It grows upwards to fit its text and is scaled down if the screen is too
## short (big UI scale), never pushed down (fit_band).
const BAND_BOTTOM := -90.0
const BAND_HALF_WIDTH := 400.0  # K1 (#73): narrower than the old 520
const BAND_PAD := 24.0
## Kept clear at the top: the status line and the banner's first line (#278:
## at UI scale 1.5 the card used to cover the banner).
const TOP_CLEAR := 72.0
const SPIN_TIME := 1.5   # the roulette flicker
const SHOW_TIME := 6.0   # total time on screen before it shrinks away
const COLLAPSE_TIME := 0.35  # shrinking into the corner
const RECALL_TIME := 3.0  # on screen when recalled (no spin)
## Gameplay actions whose first press collapses the card early (after the spin).
const COLLAPSE_ACTIONS := ["interact", "take", "fire", "aim", "takedown", "mask", "drop", "throw"]

var _band: Panel
var _box: VBoxContainer
var _spin: Label
var _title: Label
var _objective: Label
var _card := {}
var _role := ""
var _objective_id := ""
var _t := -1.0
var _show_until := SHOW_TIME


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
## `informant` (the saboteur's own machine, Informant: #517): {missions: [ids],
## done: [ids], called: bool, sting: bool}. Empty before the missions arrive.
static func secret_lines(role: String, objective_id: String, task_lines: PackedStringArray,
		informant := {}) -> PackedStringArray:
	var lines := PackedStringArray()
	if role == "saboteur":
		lines.append(I18n.t("INFORMANT — only you can see this"))
		lines.append(I18n.t("Get the evidence, call it in, and be on the van when it leaves."))
		lines.append_array(informant_lines(informant))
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


## What an informant mission asks (Informant.POOL), translated. Pure.
static func mission_text(id: String) -> String:
	match id:
		"tag_bag":
			return I18n.t("Slip a tracker into a loot bag (hold {take} on it) and see that bag secured.")
		"witness_job":
			return I18n.t("Be there, in sight, when the vault or safe opens.")
		"hands_on":
			return I18n.t("Use two different van tools on the job yourself.")
		"face_time":
			return I18n.t("Get up close to every crew member while casing.")
		"insider":
			return I18n.t("Hold up, grab, lead or tie a member of staff, or make one open up.")
	return id


## The informant's progress (Pure): each mission with ✓ once done, then the
## call once both are, then the sting; the stall once they've called.
static func informant_lines(inf: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var missions: Array = inf.get("missions", [])
	var done: Array = inf.get("done", [])
	for m in missions:
		out.append(("✓ " if m in done else "• ") + Glyphs.fill(mission_text(m)))
	if missions.is_empty() or done.size() < missions.size():
		return out
	var called: bool = inf.get("called", false)
	out.append(("✓ " if called else "• ") + I18n.t("Call your contact from a pay phone."))
	if called:
		if inf.get("sting", false):
			out.append("✓ " + I18n.t("The sting is in place."))
		else:
			out.append("… " + I18n.t("The sting is setting up: keep the van here."))
		out.append(("✓ " if inf.get("stalled", false) else "• ") + Glyphs.fill(I18n.t("Hold {interact} on the van's hood to stall it (once).")))
	return out


## Pure (tested): where the band goes on a `screen` (logical size) for text
## `content_h` tall. {top, bottom, half_width} in pixels from the centre, and
## `scale` (< 1 when the text doesn't fit above BAND_BOTTOM).
static func fit_band(screen: Vector2, content_h: float) -> Dictionary:
	var need := content_h + BAND_PAD
	var room := screen.y / 2.0 + BAND_BOTTOM - TOP_CLEAR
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
	_objective_id = objective_id
	_card = card_for(role, objective_id, Palette.enabled())
	_t = 0.0
	_show_until = SHOW_TIME
	_title.text = ""
	_objective.text = ""
	modulate.a = 1.0
	show()


func hide_card() -> void:
	_t = -1.0
	hide()


## Shrink into the corner now (the first interaction). Never during the spin.
func collapse_now() -> void:
	if _t >= SPIN_TIME and _t < _show_until:
		_show_until = _t


## Show the card again for a moment, without the spin (the corner's key).
func recall() -> void:
	if _role == "":
		return
	_t = SPIN_TIME
	_show_until = SPIN_TIME + RECALL_TIME
	modulate.a = 1.0
	show()


## Whether the card is up (spinning, showing or shrinking).
func is_showing() -> bool:
	return _t >= 0.0


## Pure (tested): the line under the title. It points at the corner instead of
## repeating the objective (#278).
static func pointer_text(role: String, objective_id: String) -> String:
	if role == "saboteur":
		return I18n.t("Your sabotage tasks are bottom left")
	if Objectives.get_def(objective_id).is_empty():
		return ""
	return I18n.t("Your secret objective is bottom left")


## Pure (tested): the band's scale and how far (0..1) it has moved toward the
## corner, `k` (0..1) of the way through the collapse.
static func collapse_pose(k: float) -> Dictionary:
	var e := clampf(k, 0.0, 1.0)
	e = e * e  # ease in: starts slow, lands quickly
	return {"scale": lerpf(1.0, 0.12, e), "travel": e}


## Unhandled, with the mouse captured: a click on the pause menu's Resume or
## the click back into the window doesn't count as an interaction.
func _unhandled_input(event: InputEvent) -> void:
	if _t < 0.0 or event.is_echo() or not HudDeclutter.in_play():
		return
	for a in COLLAPSE_ACTIONS:
		if InputMap.has_action(a) and event.is_action_pressed(a):
			collapse_now()
			return


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	_fit()
	if _t < SPIN_TIME:
		# Flicker between the two outcomes, slowing down towards the end.
		var step := 0.06 + 0.12 * (_t / SPIN_TIME)
		var crew_now := int(_t / step) % 2 == 0
		_spin.text = "CREW" if crew_now else "INFORMANT"
		_spin.modulate = COLOR_CREW if crew_now else Palette.danger(Palette.enabled())
		return
	_spin.text = "INFORMANT" if _role == "saboteur" else "CREW"
	_spin.modulate = _card.color
	_title.text = _card.title
	var pointer := pointer_text(_role, _objective_id)
	if _card.type_label != "":
		pointer = "%s — %s" % [tr(_card.type_label), pointer]  # not by colour alone
	_objective.text = pointer
	_objective.modulate = _card.color
	_objective.visible = pointer != ""
	if _t < _show_until:
		return
	# Shrink toward the secret corner (bottom left), then hand over to it.
	var pose := collapse_pose((_t - _show_until) / COLLAPSE_TIME)
	var start := _band.position
	var target := Vector2(16.0, size.y - 40.0)
	_band.pivot_offset = Vector2(0.0, _band.size.y)  # shrink toward its bottom-left corner
	_band.scale *= pose.scale
	_band.position = start.lerp(target - Vector2(0.0, _band.size.y), pose.travel)
	if _t >= _show_until + COLLAPSE_TIME:
		hide_card()
		collapsed.emit()


func _make_label(size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
