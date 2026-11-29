class_name PauseMenu
extends ColorRect
## Pause panel shown while the mouse is free: Resume / Leave game.
## Emits signals; the game scene decides what they do.

signal resume_pressed
signal leave_pressed


func _ready() -> void:
	color = Color(0, 0, 0, 0.6)
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -120
	box.offset_right = 120
	box.offset_top = -60
	box.offset_bottom = 60
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)

	var resume := Button.new()
	resume.text = "Resume"
	resume.pressed.connect(resume_pressed.emit)
	box.add_child(resume)

	var leave := Button.new()
	leave.text = "Leave game"
	leave.pressed.connect(leave_pressed.emit)
	box.add_child(leave)
