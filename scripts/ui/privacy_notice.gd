class_name PrivacyNotice
extends ColorRect
## First-launch privacy notice (#91 / #154): says crash reports are sent (on by
## default) and offers anonymous heist stats (off by default). Shown once from
## the main menu; nothing is sent before it's answered. Both choices can be
## changed later in Settings → Privacy. What's collected: docs/privacy.md.

## The Telemetry autoload (tests set their own).
var telemetry: Node

var _crash: CheckBox
var _stats: CheckBox


func _ready() -> void:
	if telemetry == null:
		telemetry = get_node_or_null("/root/Telemetry")
	color = Color(0.03, 0.03, 0.05, 0.97)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -300
	box.offset_right = 300
	box.offset_top = -150
	box.offset_bottom = 150
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	var title := Label.new()
	title.text = "BEFORE YOU START"
	title.add_theme_font_size_override("font_size", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	text.custom_minimum_size.x = 600
	text.text = "Heist Roulette sends crash reports so we can fix bugs. They contain no personal data: no names, no Steam IDs, no IP addresses.\n\nYou can also send anonymous heist stats (who won, how long it took) to help us balance the saboteur.\n\nYou can change both any time in Settings → Privacy."
	box.add_child(text)
	_crash = CheckBox.new()
	_crash.text = "Send crash reports"
	_crash.button_pressed = true
	box.add_child(_crash)
	_stats = CheckBox.new()
	_stats.text = "Send anonymous heist stats"
	box.add_child(_stats)
	var ok := Button.new()
	ok.text = "OK"
	ok.pressed.connect(confirm)
	box.add_child(ok)
	ok.call_deferred("grab_focus")  # gamepad: OK is the answer to give (Phase 10)


## Whether the notice still needs answering.
func should_show() -> bool:
	return telemetry != null and not telemetry.notice_seen()


func open() -> void:
	show()


func confirm() -> void:
	if telemetry:
		telemetry.answer_notice(_crash.button_pressed, _stats.button_pressed)
	hide()


func crash_box() -> CheckBox:
	return _crash


func stats_box() -> CheckBox:
	return _stats
