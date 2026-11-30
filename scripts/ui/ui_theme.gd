class_name UiTheme
extends RefCounted
## The game's UI look (#73), built in code like the rest of the UI and set on the
## default theme, so every menu, panel, button, slider and prompt inherits it.
## Art direction (docs/superpowers/specs/2026-11-29-art-direction-design.md,
## "UI style"): chunky, slightly rounded, readable over bright daytime scenes,
## heavy black outlines on text. Colours: dark caper navy panels, a warm gold
## accent for focus and hover (gamepad focus must be obvious), and Palette's
## good / danger colours where screens use them, so the colour-blind setting
## keeps working.

const PANEL := Color(0.08, 0.1, 0.16, 0.92)
const PANEL_LIGHT := Color(0.16, 0.19, 0.28, 0.95)
const ACCENT := Color(1.0, 0.78, 0.25)  # gold: focus, hover, the role card's edge
const TEXT := Color(0.96, 0.95, 0.9)
const TEXT_DIM := Color(0.62, 0.64, 0.7)
const RADIUS := 10
const FONT_SIZE := 16  # Godot's own default: menus keep their headroom
const OUTLINE := 4  # reads over bright scenes, no smudge on small text


## A rounded panel style.
static func box(bg: Color, border := Color(0, 0, 0, 0), border_w := 0, radius := RADIUS) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	s.anti_aliasing = true
	return s


## The height of `label`'s text wrapped to `width` at `font_size` (px), as the
## label itself lays it out (its theme, line spacing and wrap mode). Leaves the
## label at that width and size; the caller places it.
static func wrapped_height(label: Label, width: float, font_size: int) -> float:
	if label.text == "":
		return 0.0
	var clip := label.clip_text
	label.clip_text = false
	label.add_theme_font_size_override("font_size", font_size)
	label.size = Vector2(width, label.size.y)
	var h := label.get_minimum_size().y
	label.clip_text = clip
	return h


static func build() -> Theme:
	var t := Theme.new()
	t.default_font_size = FONT_SIZE

	# Text: light with a black outline, so it reads over the daytime level.
	for type: String in ["Label", "Button", "CheckBox", "CheckButton", "OptionButton", "LinkButton"]:  # i18n-ignore (theme type names)
		t.set_color("font_color", type, TEXT)
		t.set_color("font_outline_color", type, Color.BLACK)
		t.set_constant("outline_size", type, OUTLINE)
	# Gold means focus, and only focus: hover just lightens (a pad must see what A presses).
	for type: String in ["Button", "CheckBox", "CheckButton", "OptionButton"]:  # i18n-ignore (theme type names)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_focus_color", type, ACCENT)
		t.set_color("font_pressed_color", type, Color.WHITE)
		t.set_color("font_disabled_color", type, TEXT_DIM)

	# Chunky rounded buttons; focus and hover get the gold edge (gamepad play).
	for type: String in ["Button", "OptionButton"]:  # i18n-ignore (theme type names)
		t.set_stylebox("normal", type, box(PANEL, Color(1, 1, 1, 0.12), 2))
		t.set_stylebox("hover", type, box(PANEL_LIGHT, Color(1, 1, 1, 0.3), 2))
		t.set_stylebox("pressed", type, box(PANEL_LIGHT.darkened(0.2), Color(1, 1, 1, 0.3), 2))
		t.set_stylebox("focus", type, box(Color(0, 0, 0, 0), ACCENT, 3))
		t.set_stylebox("disabled", type, box(PANEL.darkened(0.3), Color(1, 1, 1, 0.05), 2))

	# The gold focus edge on every other control a pad can land on.
	for type: String in ["CheckBox", "CheckButton", "HSlider"]:  # i18n-ignore (theme type names)
		t.set_stylebox("focus", type, box(Color(0, 0, 0, 0), ACCENT, 3, 6))
	for type: String in ["TabContainer", "TabBar"]:  # i18n-ignore (theme type names)
		t.set_stylebox("tab_focus", type, box(Color(0, 0, 0, 0), ACCENT, 3, 6))

	# Panels, popups and tooltips.
	for type: String in ["Panel", "PanelContainer"]:  # i18n-ignore (theme type names)
		t.set_stylebox("panel", type, box(PANEL, Color(1, 1, 1, 0.08), 2))
	t.set_stylebox("panel", "PopupPanel", box(PANEL, ACCENT, 2))
	t.set_stylebox("panel", "PopupMenu", box(PANEL, ACCENT, 2))
	t.set_stylebox("panel", "TooltipPanel", box(PANEL, ACCENT, 1, 6))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_color("font_hover_color", "PopupMenu", ACCENT)

	# Tabs (settings): the selected tab is lighter with a gold strip on top, not a
	# gold frame (that's focus). Narrow margins: six tabs fit 600 px in German too.
	var selected := box(PANEL_LIGHT, ACCENT, 0)
	selected.border_width_top = 3
	t.set_stylebox("tab_selected", "TabContainer", _narrow(selected))
	t.set_stylebox("tab_unselected", "TabContainer", _narrow(box(PANEL, Color(1, 1, 1, 0.08), 1)))
	t.set_stylebox("tab_hovered", "TabContainer", _narrow(box(PANEL_LIGHT, Color(1, 1, 1, 0.2), 1)))
	t.set_stylebox("panel", "TabContainer", box(PANEL, Color(1, 1, 1, 0.08), 2))
	t.set_color("font_selected_color", "TabContainer", Color.WHITE)
	t.set_color("font_unselected_color", "TabContainer", TEXT_DIM)

	# Sliders and bars: a gold fill on a dark track.
	t.set_stylebox("slider", "HSlider", box(PANEL_LIGHT, Color(0, 0, 0, 0), 0, 4))
	t.set_stylebox("grabber_area", "HSlider", box(ACCENT.darkened(0.15), Color(0, 0, 0, 0), 0, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT, Color(0, 0, 0, 0), 0, 4))
	t.set_stylebox("background", "ProgressBar", box(PANEL, Color(1, 1, 1, 0.12), 2, 6))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, Color(0, 0, 0, 0), 0, 6))

	# Text fields (the join-IP box, names).
	t.set_stylebox("normal", "LineEdit", box(PANEL, Color(1, 1, 1, 0.15), 2))
	t.set_stylebox("focus", "LineEdit", box(PANEL, ACCENT, 3))
	t.set_color("font_color", "LineEdit", TEXT)
	return t


static func _narrow(s: StyleBoxFlat) -> StyleBoxFlat:
	s.content_margin_left = 7
	s.content_margin_right = 7
	return s


static var _applied := false


## Merges the look into Godot's default theme once (Settings calls it at
## start-up): every Control uses it, including those under CanvasLayers, which
## a theme on the root window doesn't reach.
static func apply() -> void:
	if _applied:
		return
	_applied = true
	ThemeDB.get_default_theme().merge_with(build())


static func is_applied() -> bool:
	return _applied
