class_name ResultsScreen
extends ColorRect
## End-of-heist panel: outcome title, summary text, Play again (host only) and
## Leave game. Emits signals; the game scene decides what they do.

signal play_again_pressed
signal leave_pressed

var _title: Label
var _body: Label
var _play_again: Button
var _waiting: Label


func _ready() -> void:
	color = Color(0, 0, 0, 0.65)
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -220
	box.offset_right = 220
	box.offset_top = -150
	box.offset_bottom = 150
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	_title = _make_label(34)
	box.add_child(_title)
	_body = _make_label(18)
	box.add_child(_body)

	_play_again = Button.new()
	_play_again.text = "Play again"
	_play_again.pressed.connect(play_again_pressed.emit)
	box.add_child(_play_again)

	_waiting = _make_label(16)
	_waiting.text = "Waiting for the host to start again…"
	_waiting.modulate = Color(0.8, 0.8, 0.8)
	box.add_child(_waiting)

	var leave := Button.new()
	leave.text = "Leave game"
	leave.pressed.connect(leave_pressed.emit)
	box.add_child(leave)


## Show the panel. Only the host gets the Play again button.
func show_result(success: bool, is_host: bool) -> void:
	_title.text = "HEIST COMPLETE" if success else "HEIST FAILED"
	_title.modulate = Color(0.4, 1, 0.5) if success else Color(1, 0.35, 0.35)
	_play_again.visible = is_host
	_waiting.visible = not is_host
	show()


func set_body(text: String) -> void:
	_body.text = text


func _make_label(size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	return l
