class_name LineupScreen
extends CanvasLayer
## The Lineup's ballot (#376) as a mugshot line-up: over the results screen
## while the crew votes, the suspects stand against the police height chart
## holding name placards (the crew photo's own stage, photo_stage.gd, #424),
## and you point at the saboteur by clicking them, or their name button below,
## or "No saboteur". Your pick gets an arrow over their head. You stand in the
## line-up too (the others can pick you) but can't pick yourself. A countdown;
## how many have voted, never who for. A pick can be changed until time's up.
## Built in code; gamepad focus starts on the first suspect's button.

signal picked(pick: int)

const PICKED := Color(1, 0.85, 0.3)
const ARROW_Y := 2.05  # above a member's feet (m)

var _suspects: Array = []
var _left := 0.0
var _voters := 0
var _me := 0
var _timer: Label
var _count_label: Label
var _buttons := {}  # pick -> Button
var _pick := -1
var _vp: SubViewport
var _stage: PhotoStage
var _frame: PanelContainer
var _pic: TextureRect
var _arrow: MeshInstance3D
var _t := 0.0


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
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	dim.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	var title := Label.new()
	title.text = tr("THE LINEUP")
	title.add_theme_font_size_override("font_size", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var ask := Label.new()
	ask.text = tr("Who was the saboteur? Point them out. Ballots stay secret until the reveal.")
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ask.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(ask)
	_build_photo(box)
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 6)
	box.add_child(row)
	var first: Button = null
	for s: Dictionary in _sorted():
		if int(s.id) == _me:
			continue
		var b := _button(str(s.name), int(s.id))  # a player's name, not translated
		row.add_child(b)
		if first == null:
			first = b
	row.add_child(_button(tr("No saboteur"), Lineup.NOBODY))
	var status := HBoxContainer.new()
	status.alignment = BoxContainer.ALIGNMENT_CENTER
	status.add_theme_constant_override("separation", 24)
	box.add_child(status)
	_timer = Label.new()
	status.add_child(_timer)
	_count_label = Label.new()
	status.add_child(_count_label)
	set_count(0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if first != null:
		first.grab_focus.call_deferred()


## The suspects in id order, as the stage lines them up.
func _sorted() -> Array:
	var out: Array = _suspects.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.id) < int(b.id))
	return out


## The mugshot line-up: a PhotoStage in its own world, shown as a picture
## that fills the room between the question and the buttons.
func _build_photo(box: VBoxContainer) -> void:
	_frame = PanelContainer.new()
	var style := UiTheme.box(Color(0.97, 0.96, 0.92), Color(0.2, 0.2, 0.2), 2, 4)
	for side in ["left", "right", "top", "bottom"]:
		style.set("content_margin_" + side, 6)
	_frame.add_theme_stylebox_override("panel", style)
	_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_frame)
	_pic = TextureRect.new()
	_pic.name = "Mugshots"
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pic.mouse_filter = Control.MOUSE_FILTER_STOP
	_pic.gui_input.connect(_pic_input)
	_frame.add_child(_pic)
	box.resized.connect(_fit)
	_frame.resized.connect(_fit)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = CrewPhotoView.PHOTO_SIZE
	_vp.msaa_3d = Viewport.MSAA_4X
	add_child(_vp)
	_pic.texture = _vp.get_texture()
	_stage = PhotoStage.new()
	_vp.add_child(_stage)
	_stage.build(CrewPhoto.lineup_photo(_suspects))
	var cone := CylinderMesh.new()  # tip down: "this one"
	cone.top_radius = 0.16
	cone.bottom_radius = 0.0
	cone.height = 0.32
	_arrow = PhotoStage.mesh_in(_stage, cone, PICKED, false)
	_arrow.visible = false


## Keep the picture 16:9 at the widest the frame's height and the screen allow.
func _fit() -> void:
	var room := _frame.get_parent() as Control
	var aspect := float(CrewPhotoView.PHOTO_SIZE.x) / CrewPhotoView.PHOTO_SIZE.y
	var w := minf(room.size.x - 12.0, maxf(48.0, _frame.size.y - 12.0) * aspect)
	if absf(_pic.custom_minimum_size.x - w) > 1.0:
		_pic.custom_minimum_size.x = maxf(w, 64.0)


func _button(text: String, pick: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(140, 40)
	b.pressed.connect(func() -> void: choose(pick))
	_buttons[pick] = b
	return b


## Pick `pick` (a suspect's id or Lineup.NOBODY): highlight it and tell the host.
func choose(pick: int) -> void:
	if pick == _me:
		return  # you can't point at yourself
	_pick = pick
	for k in _buttons:
		(_buttons[k] as Button).modulate = PICKED if k == pick else Color(1, 1, 1)
	var m := _stage.member(pick) if _stage != null else null
	_arrow.visible = m != null
	if m != null:
		_arrow.position = m.position + Vector3(0, ARROW_Y, 0)
	picked.emit(pick)


## The pick so far (-1: none yet).
func current_pick() -> int:
	return _pick


func arrow_shown() -> bool:
	return _arrow != null and _arrow.visible


## The picture's scale and offset: it's drawn centred, aspect kept, in _pic.
func _view() -> Array:
	var full := Vector2(CrewPhotoView.PHOTO_SIZE)
	var k := minf(_pic.size.x / full.x, _pic.size.y / full.y)
	return [k, (_pic.size - full * k) / 2.0]


## The suspect under `at` in the picture control's own coordinates (0: nobody, or yourself).
func suspect_at(at: Vector2) -> int:
	if _pic.size.x <= 0.0 or _pic.size.y <= 0.0:
		return 0
	var v := _view()
	var id := _stage.member_at((at - v[1]) / v[0])
	return 0 if id == _me else id


## Where suspect `id`'s chest is in the picture control's own coordinates
## ((-1, -1) if they're not in it): for tests and scripted clicks.
func point_of(id: int) -> Vector2:
	var m := _stage.member(id)
	if m == null or _stage.camera == null:
		return Vector2(-1, -1)
	var v := _view()
	return v[1] + _stage.camera.unproject_position(m.position + Vector3(0, 1.0, 0)) * v[0]


## The picture control (scripted clicks aim at it).
func picture() -> Control:
	return _pic


func _pic_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_pic.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if suspect_at(e.position) != 0 else Control.CURSOR_ARROW
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var id := suspect_at(e.position)
		if id != 0:
			choose(id)
			_pic.accept_event()


func set_count(n: int) -> void:
	if _count_label != null:
		_count_label.text = tr("%d of %d have voted") % [n, _voters]


func _process(delta: float) -> void:
	_left = maxf(0.0, _left - delta)
	if _timer != null:
		_timer.text = tr("%d s") % ceili(_left)
	var m := _stage.member(_pick) if _arrow.visible else null
	if m != null and float(Settings.get_value("camera_motion")) > 0.0:
		_t += delta
		_arrow.position.y = m.position.y + ARROW_Y + 0.06 * sin(_t * 5.0)
