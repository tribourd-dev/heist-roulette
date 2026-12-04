class_name ToonKitSkin
extends Node3D
## The crew's and the NPCs' look (docs/art/toon-kit.md, the default since #423):
## draws a ToonBody with the toon character kit. The ToonBody keeps picking and
## easing every pose (so the game's rules, poses and capsules are untouched);
## this copies its six parts onto the kit's performance bones, hides the old
## shapes and adds a face: blinks, a gaze, and an expression per pose. Purely
## visual and local; `--bean-bodies` turns it off (the old look).

const PARTS := {"body": "torso", "head": "head", "mitt_l": "mitt_l", "mitt_r": "mitt_r", "foot_l": "foot_l", "foot_r": "foot_r"}
const PRESETS: Array[String] = ["blinker", "foreman", "gulper", "mix"]
const APPEARANCES := "res://tools/blender/toon_kit/appearances/%s.json"
const SKINS: Array[String] = ["#f2c5a0", "#e0a878", "#b97a50", "#8a5a3c", "#f6d7bd"]
const HAIRS: Array[String] = ["#241f1e", "#40261a", "#d9b25a", "#8c4019", "#9a9a9a"]
const KEPT: Array[String] = ["Star", "Torch"]  # i18n-ignore (node names)
## A mesh under the ToonBody with this meta stays drawn (a prop on a part: the crew photo's).
const KEEP_META := &"toon_kit_keep"
const FACE_ZERO := {"open": 0.0, "smile": 0.0, "purse": 0.0, "brow": 0.0, "pop": 1.0, "blink": 0.0, "squint": 0.0,
	"grip": 0.0, "spread": 0.0}
## The face that goes with a ToonBody pose (anything else: the resting face).
const FACES := {
	"shocked": {"open": 1.0, "brow": 0.036, "pop": 1.2, "spread": 1.0},
	"hands_up": {"open": 0.6, "brow": 0.036, "pop": 1.15, "spread": 1.0},
	"grabbed": {"open": 0.7, "brow": 0.03, "pop": 1.15},
	"cower": {"open": 0.4, "smile": -0.8, "brow": 0.03, "squint": 0.5},
	"ko": {"blink": 1.0, "open": 0.35},
	"dragged": {"blink": 1.0, "open": 0.2},
	"stagger": {"squint": 1.0, "open": 0.5, "smile": -0.5},
	"tied": {"smile": -0.9, "brow": -0.015},
	"no": {"smile": -0.7, "brow": -0.02},
	"arms_folded": {"squint": 0.6, "smile": -0.3},
	"run": {"open": 0.3, "brow": 0.02},
	"punch": {"squint": 0.8, "open": 0.4, "grip": 1.0},
	"aim": {"squint": 0.7, "brow": -0.02, "grip": 1.0},
	"pistol": {"squint": 0.7, "brow": -0.02, "grip": 1.0},
	"torch": {"squint": 0.35, "grip": 1.0},
	"carry": {"smile": -0.3, "squint": 0.3, "grip": 1.0},
	"coffee": {"smile": 0.6, "grip": 1.0},
	"phone": {"smile": 0.3, "grip": 1.0},
	"talk": {"smile": 0.4},
	"work": {"purse": 0.5},
	"interact": {"purse": 0.6, "squint": 0.3},
}
const TALKING: Array[String] = ["talk", "phone"]
const EYES_SHUT: Array[String] = ["ko", "dragged"]
## Faces aren't readable past this (m from the camera): blinks, expressions and
## the gaze stop there and the face keeps its last state (#423, frame cost).
const FACE_RANGE := 14.0
## An old shape is drawn only beyond this far (m) from the camera: never.
const HIDDEN_FROM := 100000.0
## How often (frames) the outfit, belt and mask are compared with the ToonBody's.
const LOOK_EVERY := 10
## Within NEAR (m) of the camera the pose is copied every frame, within FAR every
## 2nd frame, beyond it every 3rd (#423, frame cost in the Grand Bank's crowd).
const NEAR := 10.0
const FAR := 20.0

## On unless Network saw `--bean-bodies`. A static, so the body scripts stay
## loadable without the autoloads (tools/toon_contact_sheet.gd).
static var enabled := true

var body: ToonBody
var kit: ToonKit
var _app := {}
var _look_key := ""
var _bone := {}  # part -> bone index
var _rest := {}  # part -> the bone's rest position
var _home := {}  # part -> where ToonBody rests it
var _face := FACE_ZERO.duplicate()
var _t := 0.0
var _phase := 0.0
var _blink_in := 2.0
var _blink_left := 0.0
var _hide_in := 0
var _given := 0
var _look_in := 0
var _frame := 0
var _stagger := 0
var _skip_dt := 0.0
var _face_bones := {}  # "lid_up_l", "brow_r", "pupil_l"... -> bone index
var _mitt_meshes: Array[String] = []  # the shown mitts' mesh names (kit.mesh() keys)


## Dresses a built `b` in the kit. `pick_seed` picks the same character on every peer;
## `extras`: headwear (option id), headwear_color, accessories (ids to add).
static func attach(b: ToonBody, pick_seed: int, extras := {}) -> ToonKitSkin:
	if b == null or not b.built:
		return null
	var k := ToonKit.create()
	if k == null:
		return null
	var s := ToonKitSkin.new()
	s.name = "ToonKitSkin"
	s.body = b
	k.wardrobe_role = (b as ToonNpc).role if b is ToonNpc else "crew"
	k.pose_from_body = true
	s.kit = k
	s._app = appearance_for(pick_seed, extras)
	if b is ToonNpc:
		# Keep unmasked bank faces readable across the full set of seeded presets.
		s._app.sliders.eye_size = clampf(s._app.sliders.eye_size, 0.062, 0.084)
		s._app.sliders.eye_bulge = clampf(s._app.sliders.eye_bulge, 0.37, 0.54)
		s._app.sliders.lid_droop = minf(s._app.sliders.lid_droop, 0.48)
		if not extras.has("headwear_color"):
			s._app.colors.headwear = "#" + b.body_color().darkened(0.42).to_html(false)
	s._phase = float(pick_seed % 628) * 0.01
	s._stagger = absi(pick_seed) % 6
	s.add_child(k)
	b.add_child(s)
	return s


## A character for `pick_seed`: a preset, or a remix of the kit's options and sliders.
static func appearance_for(pick_seed: int, extras := {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = pick_seed
	var spec: Dictionary = ToonKitSpec.DATA
	var pick := pick_seed % (PRESETS.size() + 3)
	var app := {"options": {}, "sliders": {}}
	if pick < PRESETS.size():
		app = JSON.parse_string(FileAccess.get_file_as_string(APPEARANCES % PRESETS[pick]))
	else:
		for slot: String in spec.options:
			if slot in ["accessories", "mask"]:
				continue
			var ids: Array = spec.options[slot].keys() if spec.options[slot] is Dictionary else spec.options[slot]
			if slot in AwardRewards.SLOTS:
				ids = AwardRewards.free_ids(slot)  # nobody wears a hat they'd have to earn (#443)
			app.options[slot] = ids[rng.randi() % ids.size()]
		var acc: Array = []
		for a: String in ["glasses", "moustache"]:
			if rng.randf() < 0.3:
				acc.append(a)
		app.options["accessories"] = acc
		for k: String in spec.sliders:
			var b: Array = spec.sliders[k]
			app.sliders[k] = lerpf(b[2], rng.randf_range(b[0], b[1]), 0.6)
	app = ToonKit.sanitize(app).duplicate(true)
	app.colors.skin = SKINS[rng.randi() % SKINS.size()]
	app.colors.hair = HAIRS[rng.randi() % HAIRS.size()]
	if extras.has("headwear"):
		app.options.headwear = extras.headwear
	if extras.has("headwear_color"):
		app.colors.headwear = "#" + (extras.headwear_color as Color).to_html(false)
	for a: String in extras.get("accessories", []):
		if not a in app.options.accessories:
			app.options.accessories.append(a)
	return ToonKit.sanitize(app)


func _ready() -> void:
	var sk := kit.skeleton
	var home := ToonBody.pose_targets("none", 0.0)
	for p: String in PARTS:
		_bone[p] = sk.find_bone(PARTS[p])
		_rest[p] = sk.get_bone_rest(_bone[p]).origin
		_home[p] = home[p].pos
	for sd: String in ["l", "r"]:
		for b: String in ["lid_up_", "lid_low_", "brow_", "eye_", "pupil_"]:
			_face_bones[b + sd] = sk.find_bone(b + sd)
	var torch := body.part("mitt_r").get_node_or_null("Torch") as Node3D  # i18n-ignore (node name)
	if torch != null:
		torch.reparent(kit.socket("socket_tool_r"), false)
		torch.position = Vector3.ZERO
	_sync_look()
	_hide_old()


## A player's own saved look (from their synced profile) replaces the seeded one.
## Whatever arrives is bounded by ToonKit.sanitize().
func set_appearance(app) -> void:
	if not app is Dictionary or app.is_empty() or app.hash() == _given:
		return
	_given = app.hash()
	_app = ToonKit.sanitize(app).duplicate(true)
	_look_key = ""


## The old shapes stop drawing (ToonBody still toggles their `visible`).
## Not by their render layers: changing those on meshes a light already lights
## leaves the renderer's light pairing broken at exit (Godot 4.7.2, "indexing did
## not unpair geometries from light"); a draw range that starts past any camera
## culls them the same way.
func _hide_old() -> void:
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if is_ancestor_of(mi) or String(mi.name) in KEPT or mi.has_meta(KEEP_META):
			continue
		mi.visibility_range_begin = HIDDEN_FROM
		mi.visibility_range_end = 0.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Outfit colour, belt colour and mask follow the ToonBody.
func _sync_look() -> void:
	var masked := not body.eyes_visible()
	var look: Array = body.look()
	var mask_look: Dictionary = look[2] if look.size() > 2 else {}
	var key := "%s|%s|%s|%s" % [body.body_color(), body.belt_color(), masked, mask_look]
	if key == _look_key:
		return
	_look_key = key
	_app.colors.body = "#" + body.body_color().to_html(false)
	if body is ToonNpc and (body as ToonNpc).role in ["staff", "civilian"]:
		_app.colors.gloves = _app.colors.skin
	else:
		_app.colors.gloves = "#" + body.body_color().darkened(0.42).to_html(false)
	kit.apply(_app, body.belt_color())
	if masked:
		kit.set_masked(true, mask_look if not mask_look.is_empty() else ToonKit.DEFAULT_MASK)
	_hide_in = 2  # a new mask model was just built under the old head
	_mitt_meshes.clear()
	for mname: String in kit.resolved.visible:
		if mname.begins_with("mitt__"):
			_mitt_meshes.append(mname)


func _process(delta: float) -> void:
	if body == null or not body.built:
		return
	_t += delta
	# Hidden (out of sight in the Grand Bank's districts, or no pose): nothing to draw.
	if not body.is_visible_in_tree():
		return
	_look_in -= 1
	if _look_in <= 0:
		_look_in = LOOK_EVERY
		_sync_look()
	_hide_in -= 1
	if _hide_in <= 0:
		_hide_in = 30
		_hide_old()
	# Further away, the pose is copied every 2nd or 3rd frame (each copy re-skins
	# every part of the body), staggered per body so the cost spreads out.
	_skip_dt += delta
	var cam := get_viewport().get_camera_3d()
	var d2 := cam.global_position.distance_squared_to(kit.global_position) if cam != null else 0.0
	var every := 1 if d2 < NEAR * NEAR else (2 if d2 < FAR * FAR else 3)
	_frame += 1
	if (_frame + _stagger) % every != 0:
		return
	var dt := _skip_dt
	_skip_dt = 0.0
	var sk := kit.skeleton
	for p: String in PARTS:
		var node := body.part(p)
		var i: int = _bone[p]
		sk.set_bone_pose_position(i, _rest[p] + node.position - _home[p])
		sk.set_bone_pose_rotation(i, Quaternion.from_euler(node.rotation))
		sk.set_bone_pose_scale(i, node.scale)
	kit.pose_limbs()
	if d2 < FACE_RANGE * FACE_RANGE:
		_step_face(dt, cam)


func _step_face(delta: float, cam: Camera3D) -> void:
	var pose := body.current_pose()
	var want := FACE_ZERO.duplicate()
	want.merge(FACES.get(pose, {}), true)
	if pose in TALKING or body.is_speaking():  # a spoken line (#383) moves the mouth in any pose
		want.open = maxf(want.open, 0.15 + 0.5 * absf(sin(_t * 9.0 + _phase)))
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_in = 2.0 + fmod(_t * 7.3 + _phase, 3.0)
		_blink_left = 0.12
	_blink_left -= delta
	if _blink_left > 0.0:
		want.blink = 1.0
	var k := 1.0 - exp(-16.0 * delta)
	for f: String in _face:
		_face[f] = lerpf(_face[f], want[f], 1.0 if f == "blink" and want.blink > 0.5 else k)
	var b: Dictionary = ToonKitSpec.DATA.base
	var sk := kit.skeleton
	kit.set_key("mouth", "mouth_open", _face.open)
	kit.set_key("mouth", "mouth_smile", maxf(_face.smile, 0.0))
	kit.set_key("mouth", "mouth_frown", maxf(-_face.smile, 0.0))
	kit.set_key("mouth", "mouth_purse", _face.purse)
	var bl := deg_to_rad(b.lid_blink)
	for sd: String in ["l", "r"]:
		var up := -minf(bl, bl * _face.blink + deg_to_rad(b.lid_squint) * _face.squint)
		sk.set_bone_pose_rotation(_face_bones["lid_up_" + sd], Quaternion.from_euler(Vector3(up, 0, 0)))
		sk.set_bone_pose_rotation(_face_bones["lid_low_" + sd], Quaternion.from_euler(Vector3(deg_to_rad(b.lid_low_squint) * _face.squint, 0, 0)))
		var brow: int = _face_bones["brow_" + sd]
		sk.set_bone_pose_position(brow, sk.get_bone_rest(brow).origin + Vector3(0, _face.brow, 0))
		sk.set_bone_pose_scale(_face_bones["eye_" + sd], Vector3.ONE * _face.pop)
	for mname: String in _mitt_meshes:
		kit.set_key(mname, "mitt_grip", _face.grip)
		kit.set_key(mname, "mitt_open", _face.spread)
	# Eyes: on whoever is watching when they are close, else a slow look around
	# (a guard on his round looks further to each side).
	if pose in EYES_SHUT:
		return
	var head := sk.global_transform * sk.get_bone_global_pose(_bone["head"]).origin
	if cam != null and cam.global_position.distance_to(head) < 7.0:
		kit.look_at_point(cam.global_position)
	else:
		var sweep := deg_to_rad(minf(28.0 if pose == "torch" else 12.0, b.gaze_yaw))
		var q := Quaternion.from_euler(Vector3(0, sin(_t * 0.8 + _phase) * sweep, 0))
		sk.set_bone_pose_rotation(_face_bones["pupil_l"], q)
		sk.set_bone_pose_rotation(_face_bones["pupil_r"], q)
