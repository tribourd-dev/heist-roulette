class_name BriefPanel
extends Panel
## The full job brief (first impression): during staging, while you stand by the
## van, the whole brief (the job, the target, every way in, hired help) sits on
## the right of the view, wrapped. The banner keeps only three short lines.
## Laid out to the safe area: under the banner, clear of the crosshair's prompt
## (K1), and its text shrinks (down to MIN_FONT) before it would run off the
## bottom. Owned by the HUD (Hud.set_brief); empty lines hide it.

## Text sizes tried, largest first, until the brief fits the height left.
const FONT_SIZES: Array[int] = [17, 15, 14, 13, 12, 11, 10]  # 10 px of layout at UI scale 1.5 = 15 px on screen
## Widest the panel gets, and the room kept for the centred prompt (px either
## side of the screen centre) so the panel never sits under it.
const MAX_WIDTH := 420.0
const MIN_WIDTH := 200.0
const PROMPT_HALF := 180.0
const EDGE := 16.0
const GAP := 12.0
## Inner padding around the text (px).
const PAD := 10.0

var _label: Label
var _text := ""
## (screen width, height, banner bottom) of the last fit.
var _fitted_for := Vector3(-1, -1, -1)
var _overflows := false
var _blocked := false
## The banner above us: we start under its last line.
var banner: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The game's panel look, a little see-through: reads over busy 3D labels.
	add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.PANEL, 0.8)))
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	hide()


## Show `lines` (already translated), or hide on an empty list.
func set_lines(lines: PackedStringArray) -> void:
	var text := "\n".join(lines)
	visible = text != "" and not _blocked
	if text == _text:
		return
	_text = text
	_label.text = text
	_fit()


func _process(_delta: float) -> void:
	if not visible:
		return
	# The window, the banner's height or the captions can change under us.
	if _bounds() != _fitted_for:
		_fit()


## [screen width, top, bottom] the panel must stay within: under the banner,
## above the screen edge, and above sound captions while any are up (they're
## an accessibility feature: never covered).
func _bounds() -> Vector3:
	var screen := get_viewport_rect().size
	var top := EDGE
	if banner != null and banner.visible:
		top = banner.get_global_rect().end.y + GAP
	var bottom := screen.y - EDGE
	var cap := get_tree().get_first_node_in_group("captions") as Captions if is_inside_tree() else null
	if cap != null and not cap.is_docked_top and not cap.line_texts().is_empty():
		bottom = minf(bottom, cap.get_global_rect().position.y - GAP)
	return Vector3(screen.x, top, bottom)


## Pure (tested): the panel's [x, width] on a screen `width` wide: right-aligned,
## at most MAX_WIDTH, never left of the centred prompt's PROMPT_HALF.
static func columns(width: float) -> Vector2:
	var w := clampf(width / 2.0 - PROMPT_HALF - EDGE, MIN_WIDTH, MAX_WIDTH)
	return Vector2(width - EDGE - w, w)


func _fit() -> void:
	_fitted_for = _bounds()
	var top := _fitted_for.y
	var col := columns(_fitted_for.x)
	var room := _fitted_for.z - top
	var inner := col.y - 2.0 * PAD
	var h := 0.0
	for s in FONT_SIZES:  # leaves the label at the size that fits (or the smallest)
		h = UiTheme.wrapped_height(_label, inner, s)
		if h + 2.0 * PAD <= room:
			break
	position = Vector2(col.x, top)
	size = Vector2(col.y, minf(h + 2.0 * PAD, maxf(room, 0.0)))
	# Placed by hand (a container would size the wrapped label from its own guess);
	# clipped only if even the smallest text can't fit (a tiny window).
	_label.position = Vector2(PAD, PAD)
	_label.clip_text = h + 2.0 * PAD > room
	_label.size = Vector2(inner, maxf(0.0, size.y - 2.0 * PAD))
	_overflows = _label.clip_text


## Hide the panel while it would cover the centred prompt (K1: the next action's
## prompt always wins; on narrow layouts or with a long prompt). The HUD decides.
func set_blocked(on: bool) -> void:
	_blocked = on
	visible = _text != "" and not on


## True when even the smallest text didn't fit and the brief is clipped (tests).
func overflows() -> bool:
	return _overflows


## The text shown (for tests).
func text() -> String:
	return _text


## The font size picked to fit (for tests).
func font_size() -> int:
	return _label.get_theme_font_size("font_size")
