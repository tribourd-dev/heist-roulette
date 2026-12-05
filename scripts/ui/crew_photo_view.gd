class_name CrewPhotoView
extends Control
## The crew photo on the results screen (#424): a polaroid of the crew, posed
## as the host decided (crew_photo.gd), drawn in a small world of its own (a
## SubViewport), so the level behind never shows and every peer sees the same.
##
## The scene is a PhotoStage (photo_stage.gd), the same one the Lineup's
## mugshot ballot uses. The bodies are ToonBody stand-ins posed through `npc_pose`, so the photo
## works whatever the crew's in-game look is. The caption is drawn inside the
## photo, so a saved PNG carries it.
##
## It pops up with a camera flash when the reveal arrives (a plain fade-in with
## camera motion off), tucks itself away after HOLD seconds or a click, and the
## results screen's "Crew photo" button brings it back. P or "Save photo"
## writes a PNG to user://photos/. It never covers the results' buttons: the
## results screen hands it the room above them (place()).
##
## Headless builds no meshes (ToonBody's own rule); the nodes and data still
## exist, so tests run.

signal closed

const PHOTO_SIZE := Vector2i(960, 540)
## Seconds the photo stays up by itself before tucking away.
const HOLD := 6.0
const FLASH_TIME := 0.35
const POP_FROM := 1.12
const POP_TIME := 0.25
const DIR := "user://photos"
## Between two players in the line-up (m): the stage's (photo_stage.gd).
const SPACING := PhotoStage.SPACING
const SHUTTER := "photo_shutter"

var _photo := {}
var _card: PanelContainer
## The photo on the card: the viewport's picture, scaled (the viewport keeps
## PHOTO_SIZE, so the caption and a saved PNG look the same at any window size).
var _pic: TextureRect
var _vp: SubViewport
var _stage: PhotoStage  # the scene itself (photo_stage.gd), shared with the Lineup's ballot
var _caption: Label
var _saved: Label
var _flash: ColorRect
var _shutter: AudioStreamPlayer
var _hold_left := 0.0
var _area := Rect2()
var _last_saved := ""


func _ready() -> void:
	name = "CrewPhoto"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # only the card itself takes clicks
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", _polaroid_style())
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.gui_input.connect(_card_input)
	add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_card.add_child(col)
	_pic = TextureRect.new()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pic.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(_pic)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = PHOTO_SIZE
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED  # renders only while the card is up
	add_child(_vp)
	_pic.texture = _vp.get_texture()
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_size_override("font_size", 30)
	_caption.add_theme_color_override("font_color", Color(0.12, 0.1, 0.1))
	_caption.add_theme_constant_override("outline_size", 0)
	_caption.add_theme_stylebox_override("normal", UiTheme.box(Color(0.97, 0.95, 0.88, 0.92), Color(0, 0, 0, 0), 0, 6))
	_caption.anchor_left = 0.0
	_caption.anchor_right = 1.0
	_caption.anchor_top = 1.0
	_caption.anchor_bottom = 1.0
	_caption.offset_left = 24
	_caption.offset_right = -24
	_caption.offset_top = -100
	_caption.offset_bottom = -14
	_vp.add_child(_caption)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var save := Button.new()
	save.text = tr("Save photo (P)")
	save.pressed.connect(save_png)
	row.add_child(save)
	var close := Button.new()
	close.text = tr("Close")
	close.pressed.connect(tuck)
	row.add_child(close)
	_saved = Label.new()
	_saved.add_theme_color_override("font_color", Color(0.15, 0.15, 0.15))
	_saved.add_theme_constant_override("outline_size", 0)
	_saved.add_theme_font_size_override("font_size", 14)
	_saved.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_saved.hide()
	col.add_child(_saved)
	_shutter = AudioStreamPlayer.new()
	_shutter.bus = "UI" if AudioServer.get_bus_index("UI") >= 0 else "Master"
	_shutter.volume_db = -8.0
	add_child(_shutter)
	hide()


## The photo renders only while it's on screen.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _vp != null:
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
		if _stage != null:
			_stage.active = is_visible_in_tree()  # tucked away: the bodies stop too


func _polaroid_style() -> StyleBoxFlat:
	var s := UiTheme.box(Color(0.97, 0.96, 0.92), Color(0.2, 0.2, 0.2), 2, 4)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 14
	s.content_margin_bottom = 10
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 10
	return s


# --- The photo ---------------------------------------------------------------------

## A new photo (the reveal's "photo"): builds the scene and pops it up.
func develop(photo: Dictionary) -> void:
	clear()
	if photo.is_empty() or Array(photo.get("crew", [])).is_empty():
		return
	_photo = photo
	_caption.text = I18n.show(str(photo.get("caption", "")))
	_build_stage(photo)
	if Network.dev_log_positions:
		print("[photo] %s" % summary(photo))
	open(true)


## Forget the photo (a new heist).
func clear() -> void:
	_photo = {}
	if _stage != null:
		_stage.queue_free()
		_stage = null
	_saved.hide()
	_last_saved = ""
	hide()


func has_photo() -> bool:
	return not _photo.is_empty()


func is_open() -> bool:
	return visible


## The photo as the host sent it (for tests and logs).
func photo() -> Dictionary:
	return _photo


## Pure: one line saying what's in the photo, the same on every peer.
static func summary(photo: Dictionary) -> String:
	var who := PackedStringArray()
	for c: Dictionary in photo.get("crew", []):
		who.append("%d:%s%s" % [int(c.id), c.pose, ("+" + "+".join(PackedStringArray(c.props))) if not c.props.is_empty() else ""])
	return "%s \"%s\" %s" % [photo.get("mood", "?"), I18n.show(str(photo.get("caption", ""))), " ".join(who)]


## Show it; `fresh` pops it up with the flash and starts the hold.
func open(fresh := false) -> void:
	if _photo.is_empty():
		return
	show()
	_place()
	_hold_left = HOLD if fresh else 0.0
	if fresh:
		_snap()


## Put it away (the results screen's button brings it back).
func tuck() -> void:
	if not visible:
		return
	hide()
	_hold_left = 0.0
	closed.emit()


## The room it may use (above the results' buttons), in this control's space.
func place(area: Rect2) -> void:
	_area = area
	if visible:
		_place()


func _place() -> void:
	var area := _area if _area.size.x > 0.0 else get_rect()
	var extra := Vector2(28, 24 + 48)  # the polaroid's margins, the buttons row
	var aspect := float(PHOTO_SIZE.x) / PHOTO_SIZE.y
	var w := minf(area.size.x - extra.x, 900.0)
	var h := w / aspect
	if h + extra.y > area.size.y:
		h = maxf(60.0, area.size.y - extra.y)
		w = h * aspect
	_pic.custom_minimum_size = Vector2(w, h)
	_card.reset_size()
	_card.size = _card.get_combined_minimum_size()
	# The buttons row's real height (a bigger font, another language) may be
	# more than `extra` guessed: take the difference off the picture, so the
	# card never reaches the results' buttons.
	var over := _card.size.y - area.size.y
	if over > 0.0:
		h = maxf(60.0, h - ceilf(over))
		_pic.custom_minimum_size = Vector2(h * aspect, h)
		_card.reset_size()
		_card.size = _card.get_combined_minimum_size()
	_card.position = area.position + (area.size - _card.size) / 2.0
	_card.pivot_offset = _card.size / 2.0


func _reduced_motion() -> bool:
	return float(Settings.get_value("camera_motion")) <= 0.0


## The flash, the pop and the shutter.
func _snap() -> void:
	if _shutter.stream == null:
		var f := Sfx.file_for(SHUTTER)
		_shutter.stream = load(f) if f != "" else Sfx.placeholder(SHUTTER)
	_shutter.play()
	if _reduced_motion():
		_card.modulate.a = 0.0
		create_tween().tween_property(_card, "modulate:a", 1.0, POP_TIME)
		return
	_flash.color.a = 0.85
	create_tween().tween_property(_flash, "color:a", 0.0, FLASH_TIME)
	_card.scale = Vector2.ONE * POP_FROM
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_card, "scale", Vector2.ONE, POP_TIME)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	# Counts down wherever the mouse is: it sits mid-screen, over the card, after the heist.
	if _hold_left > 0.0:
		_hold_left -= delta
		if _hold_left <= 0.0:
			tuck()


func _card_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		tuck()  # a click on the photo puts it away (its buttons take their own clicks)
		accept_event()


## Writes the photo to user://photos/ as a PNG. Returns the path, or "" (headless).
func save_png() -> String:
	if _photo.is_empty():
		return ""
	if not visible:
		open()
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image() if _vp.get_texture() != null else null
	if img == null or img.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := "%s/%s" % [DIR, file_name(Time.get_datetime_dict_from_system())]
	if img.save_png(path) != OK:
		return ""
	_last_saved = path
	_saved.text = tr("Saved to %s") % ProjectSettings.globalize_path(path)
	_saved.show()
	_hold_left = 0.0  # they're looking at it: don't tuck it away under them
	_place()
	print("[photo] saved %s" % path)
	return path


## Pure: the PNG's name for a date dict (Time.get_datetime_dict_from_system()).
static func file_name(d: Dictionary) -> String:
	return "crew_%04d%02d%02d_%02d%02d%02d.png" % [d.get("year", 0), d.get("month", 0), d.get("day", 0),
		d.get("hour", 0), d.get("minute", 0), d.get("second", 0)]


# --- The scene -----------------------------------------------------------------------

## Pure: where each of `n` players stands (x, m), centred.
static func line_up(n: int) -> Array[float]:
	return PhotoStage.line_up(n)


func _build_stage(photo: Dictionary) -> void:
	_stage = PhotoStage.new()
	_vp.add_child(_stage)
	_stage.build(photo)
	_stage.active = is_visible_in_tree()
