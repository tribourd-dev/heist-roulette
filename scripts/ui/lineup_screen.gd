class_name LineupScreen
extends CanvasLayer
## The Lineup's ballot (#376): over the results screen while the crew votes.
## One button per suspect (not yourself) and "No saboteur"; a countdown; how
## many have voted, never who for. A pick can be changed until time's up.
## Built in code; gamepad focus starts on the first suspect.

signal picked(pick: int)

var _suspects: Array = []
var _left := 0.0
var _voters := 0
var _me := 0
var _timer: Label
var _count_label: Label
var _buttons := {}  # pick -> Button
var _pick := -1


func setup(suspects: Array, seconds: float, voters: int, me: int) -> void:
	_suspects = suspects
	_left = seconds
	_voters = voters
	_me = me


func _ready() -> void:
	layer = 40
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -260
	box.offset_right = 260
	box.offset_top = -220
	box.offset_bottom = 220
	box.add_theme_constant_override("separation", 10)
	dim.add_child(box)
	var title := Label.new()
	title.text = tr("THE LINEUP")
	title.add_theme_font_size_override("font_size", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var ask := Label.new()
	ask.text = tr("Who was the saboteur? Ballots stay secret until the reveal.")
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ask.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(ask)
	var first: Button = null
	for s: Dictionary in _suspects:
		if int(s.id) == _me:
			continue
		var b := _button(str(s.name), int(s.id))  # a player's name, not translated
		box.add_child(b)
		if first == null:
			first = b
	box.add_child(_button(tr("No saboteur"), Lineup.NOBODY))
	_timer = Label.new()
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_timer)
	_count_label = Label.new()
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_count_label)
	set_count(0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if first != null:
		first.grab_focus.call_deferred()


func _button(text: String, pick: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(func() -> void: choose(pick))
	_buttons[pick] = b
	return b


## Pick `pick` (a suspect's id or Lineup.NOBODY): highlight it and tell the host.
func choose(pick: int) -> void:
	_pick = pick
	for k in _buttons:
		(_buttons[k] as Button).modulate = Color(1, 0.85, 0.3) if k == pick else Color(1, 1, 1)
	picked.emit(pick)


func set_count(n: int) -> void:
	if _count_label != null:
		_count_label.text = tr("%d of %d have voted") % [n, _voters]


func _process(delta: float) -> void:
	_left = maxf(0.0, _left - delta)
	if _timer != null:
		_timer.text = tr("%d s") % ceili(_left)
