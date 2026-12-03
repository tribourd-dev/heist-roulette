class_name CrewPhotoView
extends Control
## The crew photo on the results screen (#424): a polaroid of the crew, posed
## as the host decided (crew_photo.gd), drawn in a small world of its own (a
## SubViewport), so the level behind never shows and every peer sees the same.
##
## The bodies are ToonBody stand-ins posed through `npc_pose`, so the photo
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

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const PHOTO_SIZE := Vector2i(960, 540)
## Seconds the photo stays up by itself before tucking away.
const HOLD := 6.0
const FLASH_TIME := 0.35
const POP_FROM := 1.12
const POP_TIME := 0.25
const DIR := "user://photos"
## Between two players in the line-up (m), and the camera.
const SPACING := 1.2
const CAM_POS := Vector3(0, 1.25, 5.0)
const CAM_LOOK := Vector3(0, 0.95, 0)
const CAM_FOV := 38.0
const SHUTTER := "photo_shutter"
## The longest step the bodies' animation takes at once (s).
const STEP := 1.0 / 30.0
## The backdrop per mood: wall, floor.
const BACKDROPS := {
	"clean": [Color(0.98, 0.78, 0.3), Color(0.45, 0.3, 0.2)],
	"loud": [Color(0.55, 0.42, 0.36), Color(0.25, 0.22, 0.22)],
	"busted": [Color(0.72, 0.76, 0.8), Color(0.3, 0.32, 0.36)],
}
const CASH := Color(0.35, 0.75, 0.35)
const GOLD := Color(0.96, 0.74, 0.2)

var _photo := {}
var _card: PanelContainer
## The photo on the card: the viewport's picture, scaled (the viewport keeps
## PHOTO_SIZE, so the caption and a saved PNG look the same at any window size).
var _pic: TextureRect
var _vp: SubViewport
var _stage: Node3D
var _caption: Label
var _saved: Label
var _flash: ColorRect
var _shutter: AudioStreamPlayer
var _bodies: Array[ToonBody] = []
## Falling bills in a clean run's photo: [node, speed].
var _bills: Array = []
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
	_bodies.clear()
	_bills.clear()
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
	for b in _bodies:
		b.apply_state(b.get_meta("photo_state"), minf(delta, STEP))  # a hitch mustn't blow up the spring
	if not _reduced_motion():
		for bill: Array in _bills:
			var n: Node3D = bill[0]
			n.position.y -= float(bill[1]) * delta
			n.rotation.y += delta * 2.0
			if n.position.y < 0.05:
				n.position.y = 3.0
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
	var out: Array[float] = []
	for i in n:
		out.append((i - (n - 1) / 2.0) * SPACING)
	return out


func _build_stage(photo: Dictionary) -> void:
	_stage = Node3D.new()
	_stage.name = "Stage"
	_vp.add_child(_stage)
	var mood := str(photo.get("mood", "clean"))
	var colors: Array = BACKDROPS.get(mood, BACKDROPS.clean)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = colors[0]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(20), 0)
	_stage.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = CAM_FOV
	cam.position = CAM_POS
	_stage.add_child(cam)
	cam.look_at_from_position(CAM_POS, CAM_LOOK, Vector3.UP)
	cam.current = true
	_box(_stage, Vector3(14, 0.2, 8), Vector3(0, -0.1, 1), colors[1])  # floor
	_box(_stage, Vector3(14, 6, 0.2), Vector3(0, 3, -1.4), colors[0])  # wall
	match mood:
		"busted":
			_height_chart()
		"loud":
			for i in 7:
				var puff := _sphere(_stage, 0.35 + 0.1 * (i % 3), Vector3(-3.2 + i * 1.05, 2.3 + 0.3 * sin(i * 1.7), -1.1),
					Color(0.3, 0.3, 0.3, 0.55))
				puff.scale.y = 0.7
		_:
			_bills_fall()
	var crew: Array = photo.get("crew", [])
	var xs := line_up(crew.size())
	for i in crew.size():
		_add_member(crew[i], xs[i])


func _add_member(c: Dictionary, x: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0, 0.3 if c.pose == "tied" else 0.0)
	root.rotation.y = PI + (0.5 if c.pose == "tied" else 0.0)  # face the camera (a ToonBody faces -Z)
	_stage.add_child(root)
	var t := ToonBody.new()
	t.force_build = DisplayServer.get_name() != "headless"
	root.add_child(t)
	var outfit := Unlocks.get_def(str(c.get("outfit", "")))
	var look: Dictionary = (outfit.look if not outfit.is_empty() else {"color": Color(0.2, 0.2, 0.22)}).duplicate()
	if c.get("singed", false):
		look["color"] = (look.get("color", Color(0.2, 0.2, 0.22)) as Color).darkened(0.45)
	var mask := Unlocks.get_def(str(c.get("mask", "")))
	t.set_look(look, PlayerScript.color_for_peer(int(c.id)), mask.look if not mask.is_empty() else {})
	t.set_meta("photo_state", {"npc_pose": str(c.pose), "masked": false})  # masks off for the camera: faces
	for i in 30:  # settle into the pose (small steps: the squash spring is explicit)
		t.apply_state(t.get_meta("photo_state"), STEP)
	_bodies.append(t)
	if t.built:
		var before := t.find_children("*", "MeshInstance3D", true, false)
		for p: String in c.get("props", []):
			_prop(t, p, c)
		for mi: MeshInstance3D in t.find_children("*", "MeshInstance3D", true, false):
			if not mi in before:
				mi.set_meta(ToonKitSkin.KEEP_META, true)  # a prop: the kit draws the body, not this
		ToonKitSkin.attach(t, int(c.id))  # the crew's toon kit look (#423)


## Builds prop `p` on toon `t` (body space: -Z is the front).
func _prop(t: ToonBody, p: String, c: Dictionary) -> void:
	match p:
		"cash":
			for i in 3:
				var b := _box(t.part("mitt_r"), Vector3(0.2, 0.02, 0.1), Vector3(0.05 * i - 0.05, 0.1 + 0.02 * i, -0.05), CASH)
				b.rotation.y = 0.35 * (i - 1)
			_box(t, Vector3(0.36, 0.16, 0.22), Vector3(-0.55, 0.08, -0.2), CASH)  # a stack at their feet
		"bag":
			var bag := ItemModels.make("bag")
			if bag != null:
				t.add_child(bag)
				bag.position = Vector3(0, 0.55, -0.5)
			else:
				_sphere(t, 0.3, Vector3(0, 0.85, -0.5), Color(0.35, 0.25, 0.15))
		"statue":
			var s := Node3D.new()
			s.position = Vector3(0, 0.95, -0.55)
			t.add_child(s)
			var bodyc := CapsuleMesh.new()
			bodyc.radius = 0.16
			bodyc.height = 1.9
			var mi := _mesh_in(s, bodyc, GOLD, true)
			mi.rotation.z = PI / 2.0
			_sphere(s, 0.2, Vector3(1.05, 0.05, 0), GOLD)
			_box(s, Vector3(0.1, 0.5, 0.1), Vector3(0.75, 0.3, 0), GOLD).rotation.z = -0.5  # a heroic arm
		"cuffs":
			for side in ["mitt_l", "mitt_r"]:
				var tor := TorusMesh.new()
				tor.inner_radius = 0.09
				tor.outer_radius = 0.13
				var cuff := _mesh_in(t.part(side), tor, Color(0.75, 0.77, 0.8), false)
				cuff.position.y = -0.12
		"rope":
			for y in [-0.3, 0.0, 0.25]:
				var tor := TorusMesh.new()
				tor.inner_radius = 0.37
				tor.outer_radius = 0.43
				var r := _mesh_in(t.part("body"), tor, Color(0.62, 0.48, 0.3), false)
				r.position.y = y
		"phone":
			_box(t.part("mitt_r"), Vector3(0.07, 0.16, 0.03), Vector3(-0.05, 0.05, 0), Color(0.08, 0.08, 0.1))
		"placard":
			var board := _box(t, Vector3(0.62, 0.3, 0.03), Vector3(0, 0.75 if c.pose == "cower" else 0.95, -0.62), Color(0.08, 0.08, 0.1))
			var l := Label3D.new()
			l.text = str(c.get("name", ""))  # i18n-ignore (a player's name)
			l.font_size = 40
			l.pixel_size = 0.004
			l.outline_size = 0
			l.modulate = Color(0.95, 0.95, 0.9)
			l.position = Vector3(0, 0, -0.02)
			l.rotation.y = PI  # read from the front
			board.add_child(l)
		"soot":
			for i in 3:
				_sphere(t.part("head"), 0.08 + 0.03 * i, Vector3(-0.12 + 0.12 * i, 0.42 + 0.1 * i, 0), Color(0.25, 0.25, 0.25, 0.7))


func _height_chart() -> void:
	for i in 5:
		var y := 0.5 + 0.4 * i
		_box(_stage, Vector3(9, 0.025, 0.01), Vector3(0, y, -1.28), Color(0.15, 0.15, 0.18))
		var l := Label3D.new()
		l.text = str(4 + i)  # a height mark
		l.font_size = 48
		l.pixel_size = 0.004
		l.modulate = Color(0.15, 0.15, 0.18)
		l.outline_size = 0
		l.position = Vector3(-3.6, y + 0.1, -1.27)
		_stage.add_child(l)


func _bills_fall() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424  # the same bills on every peer
	for i in 18:
		var b := _box(_stage, Vector3(0.2, 0.01, 0.1), Vector3(rng.randf_range(-3.6, 3.6), rng.randf_range(0.3, 3.0),
			rng.randf_range(-1.0, 1.4)), CASH)
		b.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf(), rng.randf_range(-0.6, 0.6))
		_bills.append([b, rng.randf_range(0.25, 0.5)])


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.7
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _mesh_in(parent: Node3D, mesh: Mesh, c: Color, shiny: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := _mat(c)
	if shiny:
		m.metallic = 0.8
		m.roughness = 0.3
	mi.material_override = m
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := _mesh_in(parent, bm, c, false)
	mi.position = pos
	return mi


func _sphere(parent: Node3D, r: float, pos: Vector3, c: Color) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	var mi := _mesh_in(parent, sm, c, false)
	mi.position = pos
	return mi
