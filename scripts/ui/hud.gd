class_name Hud
extends Control
## In-game HUD: status bar (top left: crew pips, keycaps), mode badge (top
## centre: icon, word, countdown), heist banner under it (at most 3
## lines, wrapped to the screen), the full brief panel by the van in staging
## (right, under the banner: BriefPanel), stat chips (top right: loot bar, camera/vault/safe/job icons), crosshair dot (screen centre) with the
## detection arcs around it (#225), the "Hold E" prompt with its progress bar,
## and the secret corner (bottom left) with your objective or the saboteur's tasks.
## The game scene shows/hides the whole HUD via `visible` and feeds it text.

const DetectionIndicatorScript := preload("res://scripts/ui/detection_indicator.gd")

## The prompt's top edge, in pixels below the screen centre (the role card stays above it).
const PROMPT_TOP := 40.0
## Height of one prompt line (22 pt): the bar and gauge go under the last line.
const PROMPT_LINE := 31.0
## The banner's half width and the stats block's width (pixels).
const BANNER_HALF := 400.0
const STATS_WIDTH := 220.0
## The hold-up lines' left edge, pixels right of the centre (#267).
const LINES_LEFT := 70.0
## The banner's top edge: under the mode badge (HudMode at 10 px, HEIGHT tall).
const BANNER_TOP := 52.0
## One banner line (20 pt with its outline); the banner has at most 3.
const BANNER_LINE := 30.0

var _banner: Label
var _route_line: RouteLine
var _brief: BriefPanel
var _crosshair: ColorRect
var _prompt: HudPrompt
var _progress: ProgressBar
var _gauge: Control
var _gauge_data := {}
var _secret: Label
var _secret_hidden_by_player := false
## Held back while the role card is up; it appears as the card lands (#278).
var _secret_held := false
## Hold-up lines (#267): the list beside the crosshair while aiming the pistol.
var _lines: Label
var _lines_key := ""
## Pictures instead of sentences: the status bar (crew pips, keycaps), the
## mode badge (top centre) and the stat chips (top right).
var _status_bar: HudStatusBar
var _mode: HudMode
var _chips: HudStatChips


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_secret = _make_label(15)
	_secret.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_secret.offset_left = 16
	_secret.offset_right = 640
	_secret.offset_top = -260
	_secret.offset_bottom = -16
	_secret.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	# Long task lists grow upwards from the bottom edge instead of off-screen.
	_secret.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_secret.autowrap_mode = TextServer.AUTOWRAP_WORD
	_secret.hide()
	add_child(_secret)

	_chips = HudStatChips.new()
	_chips.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_chips.offset_left = -16 - HudStatChips.WIDTH
	_chips.offset_right = -16
	_chips.hide()
	add_child(_chips)

	_status_bar = HudStatusBar.new()
	_status_bar.position = Vector2(16, 10)
	_status_bar.size = Vector2(700, HudStatusBar.H)
	add_child(_status_bar)

	_mode = HudMode.new()
	_mode.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_mode.offset_left = -BANNER_HALF
	_mode.offset_right = BANNER_HALF
	_mode.offset_top = 10
	_mode.offset_bottom = 10 + HudMode.HEIGHT
	_mode.hide()
	add_child(_mode)
	_place_stats()
	resized.connect(_place_stats)

	add_child(MapView.new())  # the bank's map, while you read it (#575)
	add_child(ManualView.new())  # vault routes (#469, #571): Heisting for Dummies, while you read it (under the arcs)
	add_child(DetectionIndicatorScript.new())
	add_child(PrepBoard.new())  # vault routes (#464): the Grand Bank's six layer pips and the hold-B board
	_route_line = RouteLine.new()
	add_child(_route_line)  # vault routes (#467): "Next: ..." under the mode badge

	_banner = _make_label(20)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_left = -BANNER_HALF
	_banner.offset_right = BANNER_HALF
	_banner.offset_top = banner_top(false)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Wrapped and clamped to the screen (first impression): never off an edge.
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_banner)
	resized.connect(_fit_banner)
	_route_line.visibility_changed.connect(_place_banner)
	_fit_banner()

	# The full brief by the van in staging (first impression), right of the view.
	_brief = BriefPanel.new()
	_brief.banner = _banner
	add_child(_brief)

	# Small dot in the middle of the screen.
	_crosshair = ColorRect.new()
	_crosshair.color = Color(1, 1, 1, 0.85)
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -2
	_crosshair.offset_right = 2
	_crosshair.offset_top = -2
	_crosshair.offset_bottom = 2
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.hide()
	add_child(_crosshair)

	# Keycaps and short verbs, white; shouting lines red (HudPrompt).
	_prompt = HudPrompt.new()
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.offset_left = -400
	_prompt.offset_right = 400
	_prompt.offset_top = PROMPT_TOP
	_prompt.offset_bottom = PROMPT_TOP + PROMPT_LINE * 3.0
	_prompt.hide()
	add_child(_prompt)

	_progress = ProgressBar.new()
	_progress.set_anchors_preset(Control.PRESET_CENTER)
	_progress.offset_left = -120
	_progress.offset_right = 120
	_progress.offset_top = 75
	_progress.offset_bottom = 92
	_progress.max_value = 1.0
	_progress.show_percentage = false
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.hide()
	add_child(_progress)

	# Lockpick gauge (#228): the sweet spot in gold, the needle in white, under the bar.
	_gauge = Control.new()
	_gauge.set_anchors_preset(Control.PRESET_CENTER)
	_gauge.offset_left = -120
	_gauge.offset_right = 120
	_gauge.offset_top = 100
	_gauge.offset_bottom = 116
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge.draw.connect(_draw_gauge)
	_gauge.hide()
	add_child(_gauge)

	# Hold-up lines (#267): right of the crosshair, clear of the prompt below it.
	_lines = _make_label(19)
	_lines.set_anchors_preset(Control.PRESET_CENTER)
	_lines.offset_left = LINES_LEFT
	_lines.offset_right = LINES_LEFT + 380.0
	_lines.offset_top = -260.0
	_lines.offset_bottom = 20.0  # above the "Hold E" prompt (PROMPT_TOP)
	_lines.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_lines.hide()
	add_child(_lines)


## Secret corner (bottom left): your objective, or the saboteur's tasks.
## Tab toggles it (toggle_secret). Empty lines hide it. `held` keeps it back
## until reveal_secret() (the role card shrinking into it, #278).
func set_secret(lines: PackedStringArray, color: Color, held := false) -> void:
	_secret.text = "\n".join(lines)
	_secret.modulate = color
	_secret_hidden_by_player = false
	_secret_held = held
	_update_secret()


## New text for the secret corner, keeping whether it's shown or hidden (the
## informant's progress, #517: never pops a hidden corner open).
func update_secret_lines(lines: PackedStringArray) -> void:
	_secret.text = "\n".join(lines)
	_update_secret()


func reveal_secret() -> void:
	_secret_held = false
	_update_secret()


func _update_secret() -> void:
	_secret.visible = _secret.text != "" and not _secret_held and not _secret_hidden_by_player


func clear_secret() -> void:
	set_secret(PackedStringArray(), Color.WHITE)


## Returns true when this showed the corner (game.gd recalls the role card then).
func toggle_secret() -> bool:
	if _secret.text == "":
		return false
	if _secret_held:  # the card is still up: game.gd collapses it (never under a spin)
		return false
	_secret_hidden_by_player = not _secret_hidden_by_player
	_update_secret()
	return _secret.visible


func is_secret_visible() -> bool:
	return _secret.visible


## The status bar: crew pips (`count` of `max_count`, a crown when hosting).
func set_crew(count: int, max_count: int, is_host: bool) -> void:
	_status_bar.set_crew(count, max_count, is_host)


## The key hints as keycaps: [[key, verb], ...] (empty: none).
func set_hints(pairs: Array) -> void:
	_status_bar.set_hints(pairs)


## The mode badge (HudMode.MODES id, "" hides it) with an optional countdown.
func set_mode(id: String, timer := "") -> void:
	_mode.set_mode(id, timer)
	_status_bar.max_x = status_room(size.x, _mode.badge_width() if _mode.visible else 0.0)


## The stat chips (HudStatChips data; empty hides them).
func set_stat_data(d: Dictionary) -> void:
	_chips.set_data(d)


## Pure (tested): how far right the status bar may draw (its own x) on a
## screen `width` wide with a centred badge `badge_w` wide (0: none): its keycaps
## stop short of the badge instead of running under it.
static func status_room(width: float, badge_w: float) -> float:
	var room := width / 2.0 - badge_w / 2.0 - 16.0 - 16.0 if badge_w > 0.0 else width - 32.0
	return maxf(room, 0.0)


func _place_stats() -> void:
	var top := stats_top(size.x, _route_line != null and _route_line.visible)
	_status_bar.max_x = status_room(size.x, _mode.badge_width() if _mode.visible else 0.0)
	_chips.offset_top = top
	_chips.offset_bottom = top + HudStatChips.BAR_H + HudStatChips.GAP + HudStatChips.CHIP + 4.0


## The icon widgets (for tests).
func mode_badge() -> HudMode:
	return _mode


func stat_chips() -> HudStatChips:
	return _chips


func status_bar() -> HudStatusBar:
	return _status_bar


func set_crosshair_visible(on: bool) -> void:
	_crosshair.visible = on


## Heist state lines under the top edge. `alarm` tints it red. Empty text hides it.
func set_banner(text: String, alarm := false) -> void:
	_banner.text = text
	_banner.visible = text != ""
	_banner.modulate = Palette.danger(Palette.enabled()) if alarm else Color.WHITE


## Pure (tested): the banner's half width on a screen `width` wide: BANNER_HALF,
## or less so it keeps a margin from both edges.
static func banner_half(width: float) -> float:
	return minf(BANNER_HALF, width / 2.0 - 16.0)


## Pure (tested): the banner's top edge: under the route line while it shows
## (they used to share a line, the route line drawn over the banner's text).
static func banner_top(route_shown: bool) -> float:
	return BANNER_TOP + (RouteLine.HEIGHT if route_shown else 0.0)


func _place_banner() -> void:
	_banner.offset_top = banner_top(_route_line.visible)
	_place_stats()


func _fit_banner() -> void:
	var half := banner_half(get_viewport_rect().size.x)
	_banner.offset_left = -half
	_banner.offset_right = half


## The full brief panel (empty lines hide it).
func set_brief(lines: PackedStringArray) -> void:
	_brief.set_lines(lines)
	_update_brief_block()


## The brief panel (for tests).
func brief_panel() -> BriefPanel:
	return _brief


## The banner label (for tests).
func banner_label() -> Label:
	return _banner


## Pure (tested): the stats block's top edge for a screen `width` wide. Beside
## the banner when there's room; below it on narrow screens (big UI scale).
static func stats_top(width: float, route_shown := false) -> float:
	return 12.0 if width / 2.0 - BANNER_HALF >= STATS_WIDTH + 20.0 else banner_top(route_shown) + 3.0 * BANNER_LINE + 8.0


## Pure (tested): the progress bar's top edge (pixels below the centre) for a
## prompt of `lines` lines, so a hint or pin line never sits under the bar.
static func bar_top(lines: int) -> float:
	return PROMPT_TOP + PROMPT_LINE * maxi(lines, 1) + 4.0


## "Hold E — ..." under the crosshair. Empty text hides it; the bar shows while progress > 0.
func set_prompt(text: String, progress := 0.0) -> void:
	_prompt.set_text(text)
	_progress.value = progress
	_progress.visible = text != "" and progress > 0.0
	var top := bar_top(text.count("\n") + 1)
	_progress.offset_top = top
	_progress.offset_bottom = top + 17.0
	_gauge.offset_top = top + 24.0
	_gauge.offset_bottom = top + 40.0
	_update_brief_block()


## The prompt's text on screen (its label is wider than the words).
func prompt_rect() -> Rect2:
	return _prompt.content_rect()


## K1: the brief panel steps aside while it would cover the prompt.
func _update_brief_block() -> void:
	_brief.set_blocked(_prompt.visible and _brief.text() != ""
		and prompt_rect().intersects(_brief.get_global_rect()))


## Pure (tested, #267): the list text for hold-up `lines` (HoldupLines ids) with
## `pick` highlighted, numbered for the number keys, under a how-to line.
static func lines_text(lines: Array[String], pick: int, how: String) -> String:
	var rows: PackedStringArray = [how]
	for i in lines.size():
		var id: String = lines[i]
		var text := I18n.t(HoldupLines.LINES[id].text) if HoldupLines.LINES.has(id) else id
		if id == "shot":
			text = "*%s*" % text
		elif HoldupLines.LINES.get(id, {}).get("crowd", false):
			text = "%s  [%s]" % [text, I18n.t("crowd")]
		rows.append(("▶ %d  %s" if i == pick else "   %d  %s") % [i + 1, text])
	return "\n".join(rows)


## The hold-up lines while aiming the pistol; an empty list hides them.
func set_lines(lines: Array[String], pick: int) -> void:
	_lines.visible = not lines.is_empty()
	if lines.is_empty():
		return
	var key := "%s|%d|%d" % [",".join(lines), pick, int(Glyphs.gamepad)]
	if key == _lines_key:
		return
	_lines_key = key
	_lines.text = lines_text(lines, pick, Glyphs.fill(tr("{takedown}/{fire} say · {line_next} next · 1-9")))


## The lockpick gauge: {needle, lo, hi} (0..1), or {} to hide it.
func set_gauge(g: Dictionary) -> void:
	_gauge_data = g
	_gauge.visible = not g.is_empty()
	_gauge.queue_redraw()


func _draw_gauge() -> void:
	if _gauge_data.is_empty():
		return
	var w := _gauge.size.x
	var h := _gauge.size.y
	_gauge.draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.65))
	var lo: float = clampf(_gauge_data.lo, 0.0, 1.0)
	var hi: float = clampf(_gauge_data.hi, 0.0, 1.0)
	# Gold: where to press. Red ("hot"): the drill's heat meter, where not to be.
	_gauge.draw_rect(Rect2(lo * w, 0, (hi - lo) * w, h), Color(0.9, 0.2, 0.15) if _gauge_data.get("hot", false) else Color(1, 0.8, 0.2))
	_gauge.draw_rect(Rect2(_gauge_data.needle * w - 2.0, -4.0, 4.0, h + 8.0), Color.WHITE)


func _make_label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
