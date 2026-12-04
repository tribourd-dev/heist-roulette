class_name ReplayView
extends Control
## The slow-mo replay on the results screen (#426): the heist's best moment
## (moment_replay.gd picked it on the host and sent it in the reveal), played
## back in the real level with stand-in bodies, slowed down around the moment,
## and filmed by a slow dramatic camera that circles it. Shown as a card like
## the crew photo, with "INSTANT REPLAY" over it and the moment's line under it.
##
## How: a SubViewport that shares the level's world, with its own camera. The
## stand-ins (ToonBody / ToonNpc / item models) are built in that world; the
## real players, NPCs and items are moved onto HIDE_LAYER while it plays (the
## replay camera doesn't see that layer, the player's own camera still does)
## and have their shadows off, and everything is put back when it stops.
##
## With camera motion off (Settings) the camera holds still; the slow motion
## stays. Headless builds nothing (the data and the log line still exist).

signal closed

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const VIEW_SIZE := Vector2i(960, 540)
## The render layer real things move to while the replay plays (layer 20).
const HIDE_LAYER := 1 << 19
## The camera: distance and height from the moment, and how far it circles (rad) over the clip.
const CAM_DIST := 5.5
const CAM_HEIGHT := 2.4
const CAM_SWEEP := 0.7
const CAM_FOV := 50.0
## Directions tried around the moment for the camera.
const ANGLES := 16
## The slow-motion whoosh (`sfx_slowmo_whoosh`).
const WHOOSH := "slowmo_whoosh"
## Seconds the last frame holds before the card tucks itself away.
const END_HOLD := 2.5
const GOLD := Color(0.96, 0.74, 0.2)

var _clip := {}
var _card: PanelContainer
var _pic: TextureRect
var _vp: SubViewport
var _cam: Camera3D
var _stage: Node3D
var _title: Label
var _caption: Label
var _ents: Array = []  # [{node: Node3D, toon: ToonBody or null, ent: Dictionary, kind: "p"|"n"|"i"}]
var _hidden: Array = []  # [[VisualInstance3D, layers, cast_shadow or -1]]
var _f := 0.0
var _playing := false
var _end_left := 0.0
var _whoosh: AudioStreamPlayer
var _whooshed := false
var _cam_base := 0.0
var _cam_dist := CAM_DIST
var _area := Rect2()


func _ready() -> void:
	name = "Replay"  # i18n-ignore (node name)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = PanelContainer.new()
	var st := UiTheme.box(Color(0.04, 0.04, 0.06, 0.96), GOLD, 3, 6)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	_card.add_theme_stylebox_override("panel", st)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_card.add_child(col)
	_title = Label.new()
	_title.text = "INSTANT REPLAY"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 24)
	_title.add_theme_color_override("font_color", GOLD)
	col.add_child(_title)
	_pic = TextureRect.new()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	col.add_child(_pic)
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_size_override("font_size", 20)
	col.add_child(_caption)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var again := Button.new()
	again.text = tr("Watch again")
	again.pressed.connect(play)
	row.add_child(again)
	var close := Button.new()
	close.text = tr("Close")
	close.pressed.connect(tuck)
	row.add_child(close)
	_vp = SubViewport.new()
	_vp.size = VIEW_SIZE
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_pic.texture = _vp.get_texture()
	hide()


## A clip from the reveal ({} = nothing funny happened: no replay).
func load_clip(clip: Dictionary) -> void:
	clear()
	if clip.is_empty() or Array(clip.get("ents", [])).is_empty():
		return
	_clip = clip
	_caption.text = I18n.show(str(clip.get("caption", "")))
	if Network.dev_log_positions:
		print("[replay] %s" % MomentReplay.summary(clip))


func has_clip() -> bool:
	return not _clip.is_empty()


func clip() -> Dictionary:
	return _clip


func is_open() -> bool:
	return visible


func is_playing() -> bool:
	return _playing


## Where playback is (clip frames).
func frame() -> float:
	return _f


## Open and play from the start.
func play() -> void:
	if _clip.is_empty():
		return
	show()
	_place()
	if _stage == null:
		_build()
	_hide_real(true)
	_f = 0.0
	_whooshed = false
	_end_left = END_HOLD
	_playing = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_pose_all(0.0, 1.0)


## Stop and put it away; the level's own things show again.
func tuck() -> void:
	if not visible:
		return
	_playing = false
	_stop_whoosh()
	_hide_real(false)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide()
	closed.emit()


func clear() -> void:
	_playing = false
	_stop_whoosh()
	_hide_real(false)
	_clip = {}
	_ents.clear()
	if _stage != null:
		_stage.queue_free()
		_stage = null
	_cam = null
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide()


func _exit_tree() -> void:
	_hide_real(false)  # never leave the level's things hidden


## The room it may use (above the results' buttons).
func place(area: Rect2) -> void:
	_area = area
	if visible:
		_place()


func _place() -> void:
	var area := _area if _area.size.x > 0.0 else get_rect()
	var extra := Vector2(20, 16 + 34 + 30 + 48)  # margins, title, caption, buttons
	var aspect := float(VIEW_SIZE.x) / VIEW_SIZE.y
	var w := minf(area.size.x - extra.x, 860.0)
	var h := w / aspect
	if h + extra.y > area.size.y:
		h = maxf(60.0, area.size.y - extra.y)
		w = h * aspect
	_pic.custom_minimum_size = Vector2(w, h)
	_caption.custom_minimum_size.x = w
	_card.reset_size()
	_card.size = _card.get_combined_minimum_size()
	_card.position = area.position + (area.size - _card.size) / 2.0


func _process(delta: float) -> void:
	if not _playing or not is_visible_in_tree():
		return
	var n := _frames()
	if _f < n - 1:
		_f = minf(float(n - 1), _f + MomentReplay.play_speed(_f, int(_clip.get("event", 0)), float(_clip.get("rate", MomentReplay.RATE))) * delta)
		_pose_all(_f, delta)
		if not _whooshed and _f >= MomentReplay.slow_from(int(_clip.get("event", 0))):
			_whooshed = true
			_play_whoosh()
	else:
		_end_left -= delta
		if _end_left <= 0.0:
			tuck()  # done: the results are underneath


## Whether the slow-mo whoosh has played this time round, and whether it's sounding (tests).
func whooshed() -> bool:
	return _whooshed


func whoosh_playing() -> bool:
	return _whoosh != null and _whoosh.playing


func _stop_whoosh() -> void:
	if _whoosh != null:
		_whoosh.stop()


## The tape-slowing "wooo" as the replay slows down around the moment (#444).
func _play_whoosh() -> void:
	if _whoosh == null:
		_whoosh = AudioStreamPlayer.new()
		_whoosh.bus = "UI" if AudioServer.get_bus_index("UI") >= 0 else "Master"
		_whoosh.volume_db = -14.0  # a −16 LUFS clip; near the photo's peak-limited shutter
		var f := Sfx.file_for(WHOOSH)
		_whoosh.stream = load(f) if f != "" else Sfx.placeholder(WHOOSH)
		add_child(_whoosh)
	_whoosh.play()


func _frames() -> int:
	var ents: Array = _clip.get("ents", [])
	return (ents[0].p as PackedVector3Array).size() if not ents.is_empty() else 0


func _reduced_motion() -> bool:
	return float(Settings.get_value("camera_motion")) <= 0.0


# --- The stand-ins -------------------------------------------------------------------

func _build() -> void:
	_stage = Node3D.new()
	_stage.name = "ReplayStage"
	_vp.add_child(_stage)
	var heist := get_tree().get_first_node_in_group("heist") as Node3D
	if heist != null:
		_vp.world_3d = heist.get_world_3d()  # the level itself
	_cam = Camera3D.new()
	_cam.fov = CAM_FOV
	_cam.cull_mask = 0xFFFFF & ~HIDE_LAYER
	_stage.add_child(_cam)
	_cam.current = true
	var start := _camera_start(_clip.get("focus", Vector3.ZERO))
	_cam_base = start[0]
	_cam_dist = start[1]
	if DisplayServer.get_name() == "headless":
		return
	var poses: PackedStringArray = _clip.get("poses", PackedStringArray())
	for ent: Dictionary in _clip.get("ents", []):
		var m: Dictionary = ent.m
		var node: Node3D
		var toon: ToonBody = null
		match str(m.get("t", "i")):
			"p":
				toon = ToonBody.new()
				toon.force_build = true
				node = toon
				_stage.add_child(node)
				var outfit := Unlocks.get_def(str(m.get("outfit", "")))
				var mask := Unlocks.get_def(str(m.get("mask", "")))
				toon.set_look(outfit.look if not outfit.is_empty() else {"color": Color(0.2, 0.2, 0.22)},
					PlayerScript.color_for_peer(int(m.get("id", 0))), mask.look if not mask.is_empty() else {})
				ToonKitSkin.attach(toon, int(m.get("id", 0)))  # the crew's toon kit look (#423)
			"n":
				var npc := ToonNpc.for_role(str(m.get("role", "civilian")), str(m.get("name", "")), m.get("color", Color(0.55, 0.55, 0.6)))
				npc.force_build = true
				toon = npc
				node = npc
				_stage.add_child(node)
			_:
				node = _item(m)
				_stage.add_child(node)
		_ents.append({"node": node, "toon": toon, "ent": ent, "kind": str(m.get("t", "i")), "poses": poses})


## An item's stand-in: a copy of the real item's meshes (the same item on this
## peer, by its path), or a model by kind when it's gone.
func _item(m: Dictionary) -> Node3D:
	var heist := get_tree().get_first_node_in_group("heist")
	var src := heist.get_node_or_null(NodePath(str(m.get("path", "")))) as Node3D if heist != null and m.has("path") else null
	if src != null:
		var copy := copy_look(src)
		if copy.get_child_count() > 0:
			return copy
		copy.free()
	var model := str(m.get("model", "bag"))
	if model == "statue":
		var s := Node3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.16
		cap.height = 1.9
		var mi := MeshInstance3D.new()
		mi.mesh = cap
		var mat := StandardMaterial3D.new()
		mat.albedo_color = GOLD
		mat.metallic = 0.8
		mat.roughness = 0.3
		mi.material_override = mat
		mi.rotation.z = PI / 2.0
		mi.position.y = 0.4
		s.add_child(mi)
		return s
	var n := ItemModels.make(model)
	if n != null:
		return n
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.4, 0.3, 0.3)
	box.mesh = bm
	return box


## A node holding copies of `src`'s visible meshes, placed as they sit on it
## (its own transform left out: the replay places the copy).
static func copy_look(src: Node3D) -> Node3D:
	var root := Node3D.new()
	var inv := src.global_transform.affine_inverse() if src.is_inside_tree() else Transform3D.IDENTITY
	for v in src.find_children("*", "MeshInstance3D", true, false):
		var mi := v as MeshInstance3D
		if mi.mesh == null or not mi.visible:
			continue
		var c := MeshInstance3D.new()
		c.mesh = mi.mesh
		c.material_override = mi.material_override
		for i in mi.get_surface_override_material_count():
			c.set_surface_override_material(i, mi.get_surface_override_material(i))
		c.transform = inv * mi.global_transform if src.is_inside_tree() else mi.transform
		root.add_child(c)
	return root


## Places every stand-in at frame `f` and moves the camera.
func _pose_all(f: float, delta: float) -> void:
	for e: Dictionary in _ents:
		var s := MomentReplay.sample_at(e.ent, f)
		var node: Node3D = e.node
		var pose: String = e.poses[s.pose] if s.pose < e.poses.size() else "none"
		node.position = s.pos
		node.rotation = Vector3(s.get("pitch", 0.0), s.yaw, s.get("roll", 0.0))
		if e.toon != null:
			if e.kind == "n":
				(e.toon as ToonNpc).set_pose("" if pose in ["idle", "walk", "run"] else pose)
			else:
				e.toon.apply_state({"npc_pose": pose, "masked": true} if pose != "none" else {"escaped": true},
					minf(delta, 1.0 / 30.0))
		else:
			node.visible = pose != "none"
	_aim_camera(f)


## The camera circles the moment slowly (still with camera motion off).
func _aim_camera(f: float) -> void:
	if _cam == null:
		return
	var focus: Vector3 = _clip.get("focus", Vector3.ZERO)
	var n := maxf(1.0, float(_frames() - 1))
	var a := _cam_base + (0.0 if _reduced_motion() else CAM_SWEEP * (f / n - 0.5))
	var pos := focus + Vector3(sin(a) * _cam_dist, CAM_HEIGHT, cos(a) * _cam_dist)
	_cam.look_at_from_position(pos, focus + Vector3(0, 0.9, 0), Vector3.UP)


## Where the camera starts: [angle around the moment (rad), distance (m)].
## In front of whoever it happened to, where there's room (rays against the level).
func _camera_start(focus: Vector3) -> Array:
	var face := _focus_yaw()
	var heist := get_tree().get_first_node_in_group("heist") as Node3D
	if heist == null or not heist.is_inside_tree():
		return [face, CAM_DIST]
	var space := heist.get_world_3d().direct_space_state
	var rooms: Array[float] = []
	for i in ANGLES:
		var a := TAU * i / ANGLES
		var from := focus + Vector3(0, CAM_HEIGHT * 0.8, 0)
		var to := focus + Vector3(sin(a) * CAM_DIST, CAM_HEIGHT, cos(a) * CAM_DIST)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
		rooms.append(from.distance_to(hit.position) if not hit.is_empty() else CAM_DIST)
	var best := pick_angle(rooms, face, CAM_DIST)
	return [TAU * best / ANGLES, clampf(rooms[best] - 0.4, 1.5, CAM_DIST)]


## Pure: which of the evenly spaced angles (room: clear distance each way) to
## film from. Enough room first, then the nearest to `face` (rad), then the most room.
static func pick_angle(rooms: Array[float], face: float, want: float) -> int:
	var best := 0
	var best_score := -INF
	for i in rooms.size():
		var a := TAU * i / rooms.size()
		var score := (100.0 if rooms[i] >= want * 0.8 else 0.0) - absf(angle_difference(a, face)) * 10.0 + rooms[i]
		if score > best_score:
			best_score = score
			best = i
	return best


## The angle that looks at the face of the player the moment happened to.
func _focus_yaw() -> float:
	var focus: Vector3 = _clip.get("focus", Vector3.ZERO)
	var ev := int(_clip.get("event", 0))
	var best := INF
	var yaw := 0.0
	for e: Dictionary in _clip.get("ents", []):
		if str(e.m.get("t", "")) != "p" or ev >= (e.p as PackedVector3Array).size():
			continue
		var d := (e.p[ev] as Vector3).distance_to(focus)
		if d < best:
			best = d
			yaw = MomentReplay.byte_yaw(e.y[ev])
	return yaw + PI  # a body faces -Z: the camera goes the way it faces


## Moves the level's real players, NPCs and items off the replay camera (on),
## or back (off).
func _hide_real(on: bool) -> void:
	if not on:
		for h: Array in _hidden:
			if is_instance_valid(h[0]):
				(h[0] as VisualInstance3D).layers = h[1]
				if h[2] >= 0:
					(h[0] as GeometryInstance3D).cast_shadow = h[2]
		_hidden.clear()
		return
	if not _hidden.is_empty() or DisplayServer.get_name() == "headless":
		return
	var heist := get_tree().get_first_node_in_group("heist")
	if heist == null:
		return
	var roots: Array = heist.get_players() + heist.get_guards() + heist.get_civilians() + heist.get_bags() + heist.get_tools()
	var lvl = heist.get("level")
	if lvl != null and lvl.get("keyholder") != null and is_instance_valid(lvl.keyholder):
		roots.append(lvl.keyholder)
	for r in roots:
		if not is_instance_valid(r):
			continue
		for v in r.find_children("*", "VisualInstance3D", true, false):
			var g := v as GeometryInstance3D
			_hidden.append([v, v.layers, g.cast_shadow if g != null else -1])
			v.layers = HIDE_LAYER
			if g != null:
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
