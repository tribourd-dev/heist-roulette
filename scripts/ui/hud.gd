class_name Hud
extends Control
## In-game HUD: status line (top left), heist banner (top centre), crosshair
## dot (screen centre), and the "Hold E" prompt with its progress bar.
## The game scene shows/hides the whole HUD via `visible` and feeds it text.

var _status: Label
var _banner: Label
var _crosshair: ColorRect
var _prompt: Label
var _progress: ProgressBar


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_status = _make_label(18)
	_status.position = Vector2(16, 12)
	add_child(_status)

	_banner = _make_label(20)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_left = -400
	_banner.offset_right = 400
	_banner.offset_top = 40
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_banner)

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

	_prompt = _make_label(22)
	_prompt.modulate = Color(1, 0.92, 0.6)
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.offset_left = -300
	_prompt.offset_right = 300
	_prompt.offset_top = 40
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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


func set_status(text: String) -> void:
	_status.text = text


func set_crosshair_visible(on: bool) -> void:
	_crosshair.visible = on


## Heist state lines under the top edge. `alarm` tints it red. Empty text hides it.
func set_banner(text: String, alarm := false) -> void:
	_banner.text = text
	_banner.visible = text != ""
	_banner.modulate = Color(1, 0.35, 0.35) if alarm else Color.WHITE


## "Hold E — ..." under the crosshair. Empty text hides it; the bar shows while progress > 0.
func set_prompt(text: String, progress := 0.0) -> void:
	_prompt.text = text
	_prompt.visible = text != ""
	_progress.value = progress
	_progress.visible = text != "" and progress > 0.0


func _make_label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
