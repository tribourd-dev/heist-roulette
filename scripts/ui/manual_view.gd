class_name ManualView
extends PanelContainer
## The open page of Heisting for Dummies (vault routes, #469; spec section 6):
## on the right 45% of the screen, only on the reader's own screen while they
## read it (ManualItem.reading). The book's title, the chapter of the current
## step's part of the route, then the chosen route's steps, numbered, with
## their long text: done ones struck through, the current one highlighted,
## skipped ones grey with "(skipped)". Every peer reads synced state
## (GBRouteTracker); hud.gd adds it with one line.

const REFRESH_HZ := 4.0
const WIDTH := 0.45
const SKIPPED_TEXT := "(skipped)"
const NO_ROUTE_TEXT := "No route chosen. Pick one on the van's board next time."

var _text: RichTextLabel
var _acc := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.99, 0.93, 0.55, 0.96)  # the yellow page
	style.set_content_margin_all(18)
	add_theme_stylebox_override("panel", style)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = false
	_text.scroll_active = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_color_override("default_color", Color(0.08, 0.08, 0.08))
	for k in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size"]:
		_text.add_theme_font_size_override(k, 14)  # fourteen steps, two lines each, on a 720 p screen
	add_child(_text)
	hide()


func _process(delta: float) -> void:
	_acc += delta
	if _acc < 1.0 / REFRESH_HZ:
		return
	_acc = 0.0
	refresh()


func refresh() -> void:
	var heist := get_tree().get_first_node_in_group("heist") if is_inside_tree() else null
	var me := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 0
	var on := heist != null and ManualItem.reading_by(heist, me)
	visible = on
	if not on:
		return
	var screen := get_viewport_rect().size
	position = Vector2(screen.x * (1.0 - WIDTH), 0)
	size = Vector2(screen.x * WIDTH, screen.y)
	var lvl = heist.get("level")
	var tracker = lvl.get_node_or_null("RouteTracker") if lvl != null else null
	_text.text = page_text(tracker.route() if tracker != null else {}, tracker.done if tracker != null else PackedInt32Array(),
		tracker.skipped if tracker != null else PackedInt32Array(), tracker.current if tracker != null else 0)


func page() -> String:
	return _text.text


## The chapter title for a route part: 0 the way in, 1-6 the vault's layers, 7 the way out. Pure.
static func chapter_for(layer: int) -> String:
	return ManualItem.CHAPTERS[clampi(layer, 0, 7) + 1]


## The page, as BBCode. Pure.
static func page_text(route: Dictionary, done: PackedInt32Array, skipped: PackedInt32Array, current: int) -> String:
	var lines: Array[String] = ["[b]%s[/b]" % I18n.t(ManualItem.CHAPTERS[0])]
	if route.is_empty():
		lines.append(I18n.t(NO_ROUTE_TEXT))
		return "\n".join(lines)
	var steps: Array = route.steps
	var at: int = clampi(current, 0, steps.size() - 1)
	lines.append("[i]%s[/i] — %s" % [I18n.t(route.name), I18n.t(chapter_for(int(steps[at].layer)))])  # i18n-ignore (markup round translated parts)
	lines.append("")
	for i in steps.size():
		var s: Dictionary = steps[i]
		var line := "%d. %s" % [i + 1, I18n.t(s.long)]
		if i in skipped:
			line = "[color=#777777]%s %s[/color]" % [line, I18n.t(SKIPPED_TEXT)]  # i18n-ignore (markup)
		elif i in done:
			line = "[s]%s[/s]" % line
		elif i == current:
			line = "[b][bgcolor=#ffffffaa]%s[/bgcolor][/b]" % line
		lines.append(line)
	lines.append("")
	lines.append("[i]%s[/i]" % I18n.t(ManualItem.CHAPTERS[9]))
	return "\n".join(lines)
