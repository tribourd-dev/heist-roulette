class_name Hud
extends Control
## In-game HUD: status line (top left) and crosshair dot (screen centre).
## The game scene shows/hides the whole HUD via `visible` and feeds it text.

var _status: Label
var _crosshair: ColorRect


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_status = Label.new()
	_status.position = Vector2(16, 12)
	_status.add_theme_font_size_override("font_size", 18)
	_status.add_theme_constant_override("outline_size", 6)
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_status)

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


func set_status(text: String) -> void:
	_status.text = text


func set_crosshair_visible(on: bool) -> void:
	_crosshair.visible = on
