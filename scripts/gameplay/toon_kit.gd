class_name ToonKit
extends Node3D
## The modular toon character (docs/art/toon-kit.md): one shared skeleton and every
## option mesh from assets/models/shared/char_toon_kit.glb, dressed from a saved
## appearance. ToonKitSkin dresses every ToonBody with it (#423); ToonBody still poses them.
##
## Two layers that never mix:
##  - identity: apply() puts a saved appearance on the `*_id` and `socket_*` bones,
##    on the `id_*` shape keys, on which meshes show and on the colours;
##  - performance: clips, look_at_point() and the mouth_* / mitt_* shape keys move
##    only the other bones, as offsets, so neutral() always gives the saved face back.
## resolve() is the same maths as tools/blender/build_toon_kit.py (the test compares them).

const SCENE_PATH := "res://assets/models/shared/char_toon_kit.glb"
const TOP_STYLES := ["jacket", "crew_neck", "zip_hoodie"]
const TROUSER_STYLES := ["charcoal", "denim", "khaki"]
const SIDES := [["l", -1.0], ["r", 1.0]]
## Meshes too small to cast a shadow worth drawing (each would be one more draw call).
const NO_SHADOW: Array[String] = ["eye_", "pupil_", "lid_", "brow__", "mouth", "teeth__", "nose__", "buckle__",
	"acc__glasses", "acc__moustache", "acc__badge", "acc__halo"]
## Mask fit (#423): how much bigger than the head a locker mask is made, across
## (x) and front to back / top to bottom. A generated mask is a whole head, so it
## takes the head's place (the head is hidden under it) at about the head's size.
const MASK_MARGIN := Vector3(1.04, 1.02, 1.02)
## The mask of someone with none on record (a tutorial bot, an empty profile):
## the locker's plain one (#423), or its black box shape without the model.
const DEFAULT_MASK := {"model": "mask_plain", "shape": "box", "color": Color(0.1, 0.1, 0.1)}
## How far a mask may be stretched upward beyond its own shape for a tall head.
const MASK_STRETCH_Y := 1.6
## How far a mask may be widened or deepened out of its own shape to match a head.
const MASK_SQUASH := 1.35

var wardrobe_role := "crew"
var pose_from_body := false
var _garment: MeshInstance3D
static var _limb_mesh: SphereMesh
var _limbs := MultiMesh.new()
var _limb_bones := PackedInt32Array()
var _baseball_cap: MeshInstance3D
var _mask_look := {}
var _ears: Array[MeshInstance3D] = []
static var _ear_mesh: SphereMesh
var skeleton: Skeleton3D
var anim: AnimationPlayer
## The last resolve() result: bones, keys, visible, colors, derived.
var resolved := {}
var _meshes := {}  # mesh name -> MeshInstance3D
var _mats := {}  # material name -> this character's own StandardMaterial3D
var _sockets := {}  # bone name -> BoneAttachment3D
var _app := {}
var _crew := Color.WHITE
var _masked := false
var _mask: MeshInstance3D
var _mask_box := AABB()  # the mask model's bounds in its own space, before the fit
var _teeth_bone := -1
var _key_index := {}  # "mesh:key" -> blend shape index (-1: none)
var _mask_face_plate := false
var _mask_whole := false  # a generated mask model: a whole head, so the head hides under it


# --- Pure: a saved appearance -> what the rig needs -----------------------------------

## A complete appearance from any dictionary: unknown option ids fall back to the
## default, sliders are clamped to their bounds, bad colours are replaced.
static func sanitize(app: Dictionary) -> Dictionary:
	var spec: Dictionary = ToonKitSpec.DATA
	var d: Dictionary = spec["default"]["options"]
	var oin: Dictionary = app.get("options", {}) if app.get("options") is Dictionary else {}
	var out := {"version": 1, "id": str(app.get("id", "custom")), "name": str(app.get("name", "")),
		"options": {}, "sliders": {}, "colors": {}}
	for k: String in d:
		var v: Variant = oin.get(k, d[k])
		if k == "accessories":
			var acc: Array = []
			for a: String in spec.options.accessories:
				if v is Array and a in v:
					acc.append(a)
			out.options[k] = acc
		elif k == "mask":
			out.options[k] = v if v is String else ""
		else:
			out.options[k] = v if v is String and spec.options[k].has(v) else d[k]
	for item in [["top", TOP_STYLES], ["trousers", TROUSER_STYLES]]:
		var choice = oin.get(item[0])
		out.options[item[0]] = choice if choice in item[1] else item[1][0]
	var sliders_in: Dictionary = app.get("sliders", {}) if app.get("sliders") is Dictionary else {}
	for k: String in spec.sliders:
		var lim: Array = spec.sliders[k]
		var v: Variant = sliders_in.get(k, lim[2])
		out.sliders[k] = clampf(float(v), lim[0], lim[1]) if (v is float or v is int) else float(lim[2])
	var cin: Dictionary = app.get("colors", {}) if app.get("colors") is Dictionary else {}
	for k: String in spec.colors:
		var v: Variant = cin.get(k, spec.colors[k])
		var ok: bool = v is String and ((v as String).length() == 7 and (v as String).begins_with("#")
			and (v as String).substr(1).is_valid_hex_number() or (k == "nose" and v == ""))
		out.colors[k] = v if ok else spec.colors[k]
	return out


static func _bone(pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> Dictionary:
	return {"pos": pos, "rot": rot, "scale": scl}


static func _torso_r(t: Dictionary, x: float) -> float:
	return t.R * pow(1.0 - pow(absf(x), t.p), 1.0 / t.p) * (1.0 - t.pear * x)


static func _ring(tp: float, v: float) -> float:
	return sqrt(maxf(1.0 - v * v, 1e-6)) * (1.0 - tp * v)


## A point on the head's surface and its normal: xo metres off centre, at height v (-1..1).
static func _surf(r: Vector3, tp: float, xo: float, v: float) -> Array:
	var f := _ring(tp, v)
	var a := asin(clampf(xo / (r.x * f), -0.98, 0.98))
	var p := Vector3(r.x * f * sin(a), r.y * v, -r.z * f * cos(a))
	return [p, Vector3(p.x / (r.x * r.x), p.y / (r.y * r.y), p.z / (r.z * r.z)).normalized()]


static func _pitch(n: Vector3) -> float:
	return asin(clampf(n.y, -1.0, 1.0))


static func _hat_over(eye_u: Array, t: float, rim: float) -> float:
	var worst := -INF
	for e: Array in eye_u:
		var cu: Vector3 = e[0]
		worst = maxf(worst, cu.y * cos(t) - cu.z * sin(t) + float(e[1]))
	return worst - rim


## Appearance -> identity bone poses (local to the parent), visible meshes, identity
## shape keys and colours. `masked` hides the face and whatever sits on the head; it
## is a toggle, not part of the saved appearance.
static func resolve(app: Dictionary, masked := false) -> Dictionary:
	var a := sanitize(app)
	var o: Dictionary = a.options
	var s: Dictionary = a.sliders
	var b: Dictionary = ToonKitSpec.DATA.base
	var opts: Dictionary = ToonKitSpec.DATA.options
	var bones := {}
	var keys := {}
	var vis: Array[String] = []
	# Torso, belt, mitts, feet.
	var t: Dictionary = opts.torso[o.torso]
	var h: float = t.y1 - t.y0
	var yc: float = (t.y0 + t.y1) / 2.0
	var zr: float = b.zr
	bones["torso_id"] = _bone(Vector3(0, yc, 0))
	var rb := _torso_r(t, b.belt_t)
	var by: float = b.belt_t * h / 2.0
	var k: float = rb / b.belt_r
	var ks := clampf(k, 0.8, 1.25)
	bones["belt_id"] = _bone(Vector3(0, by, 0), Vector3.ZERO, Vector3(k, 1, k))
	bones["socket_buckle"] = _bone(Vector3(0, by, -(rb * zr + 0.016)), Vector3.ZERO, Vector3.ONE * ks)
	var ct := 0.40
	var ca := 0.38
	var rc := _torso_r(t, ct)
	var slope := (_torso_r(t, ct + 0.01) - _torso_r(t, ct - 0.01)) / (0.01 * h)
	bones["socket_chest"] = _bone(Vector3(rc * sin(ca), ct * h / 2.0, -rc * zr * cos(ca) - 0.004),
		Vector3(atan(-slope), -ca, 0), Vector3.ONE * ks)
	var m: Dictionary = opts.mitts[o.mitts]
	var my: float = t.y0 + 0.47 * h
	var rm := _torso_r(t, (my - yc) / (h / 2.0))
	var mx: float = rm + 1.2 * m.r + 0.04
	var reach: float = (rm * zr + m.r) / b.reach0
	var fx := 0.18 * clampf(t.R / 0.38, 0.8, 1.2)
	for side: Array in SIDES:
		var sd: String = side[0]
		var sg: float = side[1]
		bones["socket_hip_" + sd] = _bone(Vector3(sg * (rb + 0.012), by - 0.02, 0), Vector3.ZERO, Vector3.ONE * ks)
		bones["mitt_%s_id" % sd] = _bone(Vector3(sg * mx, my, 0), Vector3.ZERO, Vector3.ONE * reach)
		bones["mitt_%s_fit_id" % sd] = _bone(Vector3.ZERO, Vector3.ZERO, Vector3.ONE / reach)
		bones["socket_tool_" + sd] = _bone(Vector3(0, 0, -1.15 * m.r))
		bones["foot_%s_id" % sd] = _bone(Vector3(sg * fx, 0.07, 0))
	# Head.
	var hd: Dictionary = opts.head[o.head]
	var hs: float = s.head_size
	var r := Vector3(hd.rx * hs * s.head_width, hd.ry * hs * s.head_height, hd.rz * hs)
	var tp: float = hd.taper
	var hy: float = t.y1 + r.y - b.head_sink * hs
	bones["head_id"] = _bone(Vector3(0, hy, 0))
	bones["head_shape_id"] = _bone(Vector3.ZERO, Vector3.ZERO, Vector3(r.x / hd.rx, r.y / hd.ry, r.z / hd.rz))
	# Eyes, lids, pupils, brows.
	var hat: Dictionary = opts.headwear[o.headwear]
	var tilt: float = deg_to_rad(22.0) * s.headwear_tilt
	var eye_u: Array = []
	var eye_r: Array = []
	var brow_u := {}
	for side: Array in SIDES:
		var sd: String = side[0]
		var sg: float = side[1]
		var asym: float = s.eye_asymmetry * -sg
		var er: float = s.eye_size * (1.0 + 0.3 * asym)
		var v := clampf(s.eye_height + 0.07 * asym, -0.3, 0.7)
		var pn := _surf(r, tp, sg * s.eye_spacing * r.x, v)
		var c: Vector3 = pn[0] + pn[1] * (er * (s.eye_bulge - 0.55))
		eye_r.append(er)
		bones["eye_%s_id" % sd] = _bone(c, Vector3.ZERO, Vector3.ONE * (er / b.eye_r))
		bones["lid_up_%s_id" % sd] = _bone(Vector3.ZERO, Vector3(-deg_to_rad(60.0) * s.lid_droop, 0, 0))
		bones["pupil_%s_id" % sd] = _bone(Vector3.ZERO,
			Vector3(deg_to_rad(12.0) * s.eye_align_y * -sg, deg_to_rad(15.0) * s.eye_align_x * -sg, 0))
		bones["socket_eye_" + sd] = _bone(Vector3(c.x, c.y, c.z - 0.55 * er), Vector3.ZERO, Vector3.ONE * (er / b.eye_r))
		var bv := clampf(v + (er * 0.95 + (0.02 + 0.05 * s.brow_height) * hs) / r.y, -0.2, 0.92)
		var bn := _surf(r, tp, sg * s.eye_spacing * r.x, bv)
		var nb: Vector3 = bn[1]
		bones["brow_%s_id" % sd] = _bone(bn[0] + nb * 0.012,
			Vector3(_pitch(nb), atan2(-nb.x, -nb.z), deg_to_rad(25.0) * s.brow_tilt * sg), Vector3.ONE * hs)
		brow_u[sd] = Vector3(bn[0].x / r.x, bn[0].y / r.y, bn[0].z / r.z)
		eye_u.append([Vector3(c.x / r.x, c.y / r.y, c.z / r.z), er / minf(r.x, minf(r.y, r.z))])
		keys["pupil_" + sd] = {"id_pupil_small": maxf(-s.pupil_size, 0.0), "id_pupil_big": maxf(s.pupil_size, 0.0)}
	# Headwear rule: the rim never cuts through an eyeball. The hat tips back until
	# its rim plane clears both eyes (to -35 degrees), then rides a little higher.
	while _hat_over(eye_u, tilt, hat.rim) > 0.0 and tilt > deg_to_rad(-35.0):
		tilt -= deg_to_rad(2.0)
	var hat_n := Vector3(0, cos(tilt), -sin(tilt))
	var hat_raise := clampf(_hat_over(eye_u, tilt, hat.rim), 0.0, 0.3)
	# Nose, mouth, teeth.
	var ev: float = s.eye_height
	var nv := clampf(ev - 0.30, -0.6, 0.3)
	var nose := _surf(r, tp, 0.0, nv)
	bones["nose_id"] = _bone(nose[0], Vector3(_pitch(nose[1]), 0, 0), Vector3.ONE * (hs * s.nose_size))
	var mv: float = s.mouth_height
	var mo := _surf(r, tp, 0.0, mv)
	var mp := _pitch(mo[1])
	var rest_open: float = opts.mouth_shape[o.mouth_shape].open
	var sm := minf(hs, (mv + 0.92) * r.y / (b.mouth_h + rest_open + b.mouth_open))
	var sx := minf(s.mouth_width * sm, 0.8 * r.x * _ring(tp, mv) / b.mouth_hw)
	var mpos: Vector3 = mo[0] + mo[1] * 0.006
	bones["mouth_id"] = _bone(mpos, Vector3(mp, 0, 0), Vector3(sx, sm, sm))
	var wrap := sx * sx / (sm * (r.x * r.x * _ring(tp, mv) / r.z))
	keys["mouth"] = {
		"id_mouth_wrap_tight": clampf((wrap - b.wrap_c0) / (b.wrap_c1 - b.wrap_c0), 0.0, 1.0),
		"id_mouth_wrap_flat": clampf((b.wrap_c0 - wrap) / b.wrap_c0, 0.0, 1.0),
		"id_mouth_curve_up": maxf(s.mouth_curve, 0.0), "id_mouth_curve_down": maxf(-s.mouth_curve, 0.0),
		"id_mouth_oval": 1.0 if o.mouth_shape == "oval" else 0.0,
		"id_mouth_pout": 1.0 if o.mouth_shape == "pout" else 0.0,
	}
	bones["teeth_id"] = _bone(mpos + Vector3(0, 0.004 * sm, -0.003 * sm).rotated(Vector3.RIGHT, mp),
		Vector3(mp, 0, 0), Vector3.ONE * sm)
	var lip := _surf(r, tp, 0.0, (nv + mv) / 2.0)
	bones["socket_lip"] = _bone(lip[0] + lip[1] * 0.008, Vector3(_pitch(lip[1]), 0, 0), Vector3.ONE * hs)
	# Sockets on the head, headwear, mask.
	bones["socket_face"] = _bone(Vector3(0, r.y * ev, -r.z * _ring(tp, ev) - 0.01), Vector3.ZERO, Vector3.ONE * hs)
	bones["socket_head_top"] = _bone(Vector3(0, r.y, 0), Vector3.ZERO,
		Vector3(r.x / 0.3 * (1.0 - tp), (r.x + r.z) / 0.6, r.z / 0.3))
	bones["headwear_fit_id"] = _bone(Vector3.ZERO, Vector3.ZERO, r / 0.3)
	bones["socket_headwear"] = _bone(hat_n * (hat_raise * 0.3), Vector3(-tilt, 0, 0))
	var mk := (r.x + r.z) / 0.6
	var mo3: Array = b.mask_offset
	bones["socket_mask"] = _bone(Vector3(mo3[0], mo3[1], mo3[2]) * mk, Vector3.ZERO, Vector3.ONE * (b.mask_scale * mk))
	# What shows.
	var face := not masked
	var bare: bool = o.headwear == "bare"
	vis.append_array(["torso__" + o.torso, "head__" + o.head, "belt__" + o.belt_strap, "buckle__" + o.belt_buckle])
	for side: Array in SIDES:
		var sd: String = side[0]
		vis.append_array(["mitt__%s_%s" % [o.mitts, sd], "shoe__%s_%s" % [o.shoes, sd]])
		if face:
			vis.append_array(["eye_" + sd, "pupil_" + sd, "lid_up_" + sd, "lid_low_" + sd])
			var under_hat: bool = (not bare) and (brow_u[sd] as Vector3).dot(hat_n) > hat.rim + hat_raise - 0.02
			if o.brows != "none" and not under_hat:
				var bname := "brow__%s_%s" % [o.brows, sd]
				vis.append(bname)
				keys[bname] = {"id_brow_thick": s.brow_thickness}
	if face:
		vis.append("mouth")
		if o.nose != "none":
			vis.append("nose__" + o.nose)
		if o.teeth != "none":
			vis.append("teeth__" + o.teeth)
		if not bare:
			vis.append("headwear__" + o.headwear)
		if (bare or hat.get("hair", 0)) and o.hair != "none":  # a sweatband leaves the hair out (#443)
			vis.append("hair__" + o.hair)
	for acc: String in o.accessories:
		if face or not opts.accessories[acc].get("face", 0):  # a mask hides what the face or head wears
			vis.append("acc__" + acc)
	var colors := {}
	for ck: String in a.colors:
		if ck != "nose":
			colors[ck] = Color.html(a.colors[ck])
	var skin: Color = colors.skin
	colors["nose"] = Color.html(a.colors.nose) if a.colors.nose != "" else skin.lerp(Color.html("#e8703a"), 0.4)
	colors["lids"] = skin
	var dc: Dictionary = ToonKitSpec.DATA.derived_colors
	for mat: String in dc:
		var amt: float = dc[mat][1]
		colors[mat] = (colors[dc[mat][0]] as Color).lerp(Color.WHITE if amt > 0.0 else Color.BLACK, absf(amt))
	var tth: Dictionary = opts.teeth[o.teeth]
	var derived := {"teeth_rest_open": rest_open, "teeth_h": tth.h, "teeth_always": tth.always, "hat_raise": hat_raise,
		"hat_tilt": rad_to_deg(tilt), "top": hy + r.y, "head_y": hy, "belt_y": yc + by, "head_r": r, "taper": tp,
		"reach": reach, "eye_r": eye_r, "masked": masked}
	return {"appearance": a, "bones": bones, "keys": keys, "visible": vis, "colors": colors, "derived": derived}


# --- The character ----------------------------------------------------------------------

## A character from the kit, or null when the model isn't there (a Git LFS pointer).
static func create() -> ToonKit:
	if not ResourceLoader.exists(SCENE_PATH):
		return null
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		return null
	var kit := ToonKit.new()
	kit.name = "ToonKit"
	var model := packed.instantiate()
	model.name = "Model"
	kit.add_child(model)
	kit._setup(model)
	return kit


func _setup(model: Node) -> void:
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	for mi: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		var mesh_id := String(mi.name).trim_prefix("m_")
		_meshes[mesh_id] = mi  # the GLB prefixes meshes: bones own the plain names
		for small: String in NO_SHADOW:
			if mesh_id.begins_with(small):  # a face part's shadow is lost in the head's (#423: draw calls)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
			var mname := src.resource_name
			if not _mats.has(mname):
				_mats[mname] = src.duplicate()
			mi.set_surface_override_material(i, _mats[mname])
	var clips: Dictionary = ToonKitSpec.DATA.clips
	for clip: String in clips:
		if not anim.has_animation(clip):
			continue
		var an := anim.get_animation(clip)
		if clips[clip].loop:
			an.loop_mode = Animation.LOOP_LINEAR
		# glTF animates all of a mesh's shape keys together, so a clip that opens the
		# mouth also carries the identity keys (at 0). Drop those tracks: identity
		# is never animated. The animations are shared, so this happens once.
		for ti in range(an.get_track_count() - 1, -1, -1):
			if an.track_get_type(ti) == Animation.TYPE_BLEND_SHAPE and String(an.track_get_path(ti)).get_slice(":", 1).begins_with("id_"):
				an.remove_track(ti)
	if _limb_mesh == null:
		_limb_mesh = SphereMesh.new()
		_limb_mesh.radial_segments = 12
		_limb_mesh.rings = 6
		var fabric := StandardMaterial3D.new()
		fabric.vertex_color_use_as_albedo = true
		fabric.roughness = 0.88
		_limb_mesh.material = fabric
	_limbs.transform_format = MultiMesh.TRANSFORM_3D
	_limbs.use_colors = true
	_limbs.mesh = _limb_mesh
	_limbs.instance_count = 4
	var limbs_instance := MultiMeshInstance3D.new()
	limbs_instance.multimesh = _limbs
	skeleton.add_child(limbs_instance)
	for joint in ["torso", "mitt_l", "mitt_r", "foot_l", "foot_r"]:
		_limb_bones.append(skeleton.find_bone(joint))
	apply({}, _crew)


## Puts a saved appearance on the rig. `crew` is the player's own colour (the belt).
func apply(app: Dictionary, crew: Color, masked := false) -> void:
	_app = app
	_crew = crew
	_masked = masked
	resolved = resolve(app, masked)
	if _garment == null:
		_garment = MeshInstance3D.new()
		socket("torso").add_child(_garment)
		_garment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_garment.mesh = preload("res://scripts/gameplay/toon_wardrobe.gd").garment(resolved.appearance.options.torso, wardrobe_role, resolved.appearance.options.top, resolved.appearance.options.trousers)
	for bname: String in resolved.bones:
		var i := skeleton.find_bone(bname)
		var tr: Dictionary = resolved.bones[bname]
		skeleton.set_bone_pose_position(i, tr.pos)
		skeleton.set_bone_pose_rotation(i, Quaternion.from_euler(tr.rot))
		skeleton.set_bone_pose_scale(i, tr.scale)
	if _ears.is_empty():
		if _ear_mesh == null:
			_ear_mesh = SphereMesh.new()
			_ear_mesh.radial_segments = 12
			_ear_mesh.rings = 6
		for side in SIDES:
			var ear := MeshInstance3D.new()
			ear.mesh = _ear_mesh
			ear.material_override = _mats.get("skin")
			ear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			socket("head_shape_id").add_child(ear)
			_ears.append(ear)
	var head_cut: Dictionary = ToonKitSpec.DATA.options.head[resolved.appearance.options.head]
	for side in _ears.size():
		var sign_x := -1.0 if side == 0 else 1.0
		var ear := _ears[side]
		ear.position = Vector3(sign_x * head_cut.rx * 0.97, -0.025, 0.008)
		ear.scale = Vector3(0.115, 0.145, 0.084)
		ear.rotation.z = -sign_x * 0.16
		ear.visible = not masked or _mask_face_plate
	if _baseball_cap == null:
		_baseball_cap = MeshInstance3D.new()
		_baseball_cap.mesh = preload("res://scripts/gameplay/toon_wardrobe.gd").baseball_cap()
		socket("socket_headwear").add_child(_baseball_cap)
	_baseball_cap.visible = not masked and resolved.appearance.options.headwear == "parcel_cap"
	_baseball_cap.material_override = _mats.get("headwear")
	var head_under_mask := masked and _mask_whole and not _mask_face_plate and _mask != null
	var show_hair: bool = masked and _mask_face_plate and resolved.appearance.options.headwear == "bare"
	for mname: String in _meshes:
		var fitted_hair: bool = show_hair and mname == "hair__" + resolved.appearance.options.hair
		var visible_part: bool = mname in resolved.visible and not (head_under_mask and mname.begins_with("head__"))
		(_meshes[mname] as MeshInstance3D).visible = fitted_hair or (visible_part and mname != "headwear__parcel_cap")
	for mname: String in resolved.keys:
		for key: String in resolved.keys[mname]:
			set_key(mname, key, resolved.keys[mname][key])
	for mat: String in resolved.colors:
		if _mats.has(mat):
			(_mats[mat] as StandardMaterial3D).albedo_color = resolved.colors[mat]
	var trousers: Color = preload("res://scripts/gameplay/toon_wardrobe.gd").TROUSER_COLORS[resolved.appearance.options.trousers]
	for i in 4:
		var tint: Color = resolved.colors.body if i < 2 else trousers
		_limbs.set_instance_color(i, tint.srgb_to_linear())
	if _mats.has("crew_stripe"):
		(_mats["crew_stripe"] as StandardMaterial3D).albedo_color = crew
	if _mask != null:
		_mask.visible = masked
		_fit_mask()
	_update_teeth()


## Mask on or off: only what shows changes, the saved face stays as it was.
func set_masked(on: bool, mask_look := {}) -> void:
	if on and not mask_look.is_empty() and (_mask == null or _mask_look != mask_look):
		_mask_look = mask_look.duplicate(true)
		if _mask == null:
			_mask = MeshInstance3D.new()
			_mask.name = "Mask"
			socket("socket_mask").add_child(_mask)
		for c in _mask.get_children():
			_mask.remove_child(c)
			c.queue_free()
		_mask.transform = Transform3D.IDENTITY
		_mask_whole = MaskModels.apply(_mask, mask_look)  # the generated model, else the game's shapes
		_mask_face_plate = _mask_whole and mask_look.has("design")
		if not _mask_whole:
			load("res://scripts/gameplay/player.gd").apply_mask_look(_mask, mask_look)
		elif not _mask_face_plate:
			close_mask_back(_mask)
		_mask_box = ItemModels.bounds(_mask)
		if _mask.mesh != null:
			_mask_box = _mask.mesh.get_aabb() if _mask_box.size == Vector3.ZERO else _mask_box.merge(_mask.mesh.get_aabb())
	apply(_app, _crew, on)


## Some generated masks are open at the back. With the head hidden under the mask
## you'd see into it from behind, so its inside is drawn too (#423): no back face
## culling, on this mask's own copy of the material.
static func close_mask_back(mask: Node) -> void:
	for mi: MeshInstance3D in mask.find_children("*", "MeshInstance3D", true, false):
		var mat := mi.material_override as BaseMaterial3D
		if mat != null and mat.cull_mode != BaseMaterial3D.CULL_DISABLED:
			mat = mat.duplicate() as BaseMaterial3D
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.material_override = mat


## Where a mask with bounds `box` (its own space) goes on a head with radii `r`, in
## the head bone's space (#423): as wide and as deep as the head (a wide head gets
## a wide mask, but never more than MASK_SQUASH out of the mask's own shape), at
## least as tall and stretched upward a little for a tall head; its chin on the
## head's, its back at the back of the head, and anything longer (a snout, a
## visor, a crown) sticking out in front or on top. `taper` (the head option's)
## widens an egg's jaw, so it counts too. Pure.
static func mask_fit(head_r: Vector3, box: AABB, taper := 0.0) -> Transform3D:
	var widest := 1.0 + absf(taper) * 0.6  # the ring at v = -0.6 (an egg's jaw)
	var r := Vector3(head_r.x * widest, head_r.y, head_r.z * widest)
	var sz := box.size.max(Vector3.ONE * 0.001)
	var need := Vector3(2.0 * r.x * MASK_MARGIN.x / sz.x, 2.0 * r.y * MASK_MARGIN.y / sz.y, 2.0 * r.z * MASK_MARGIN.z / sz.z)
	var kx := maxf(need.x, need.z / MASK_SQUASH)
	var kz := maxf(need.z, need.x / MASK_SQUASH)
	var k := Vector3(kx, clampf(need.y, minf(kx, kz), maxf(kx, kz) * MASK_STRETCH_Y), kz)
	var pos := Vector3(-box.get_center().x * k.x,
		-r.y * MASK_MARGIN.y - box.position.y * k.y,
		r.z * MASK_MARGIN.z - box.end.z * k.z)
	return Transform3D(Basis.from_scale(k), pos)


## The character's highest point standing at rest (m above its feet): the head or
## hat, or the mask's top while masked. Name labels go above it.
func top() -> float:
	if resolved.is_empty():
		return 1.75
	var d: Dictionary = resolved.derived
	var t: float = d.top
	if _masked and _mask != null and _mask_box.size != Vector3.ZERO:
		t = maxf(t, d.head_y + (_mask_in_head() * _mask_box).end.y)
	return t


## Puts the mask node on the head by mask_fit(), undoing socket_mask's own scale and offset.
func _fit_mask() -> void:
	if _mask == null or resolved.is_empty() or _mask_box.size == Vector3.ZERO:
		return
	var sock: Dictionary = resolved.bones["socket_mask"]
	var to_head := Transform3D(Basis.from_scale(sock.scale), sock.pos)
	_mask.transform = to_head.affine_inverse() * _mask_in_head()


func _mask_in_head() -> Transform3D:
	var d: Dictionary = resolved.derived
	if _mask_face_plate:
		var model := _mask.get_node("MaskModel") as Node3D
		var head_r: Vector3 = d.head_r
		var scale_to_head := Basis.from_scale(head_r / 0.30)
		var face_to_head := Transform3D(scale_to_head * Basis(Vector3.UP, PI), Vector3.ZERO)
		return face_to_head * model.transform.affine_inverse()
	return mask_fit(d.head_r, _mask_box, d.taper)


## A node that follows a socket bone (socket_tool_l, socket_chest, socket_mask...).
func socket(bone: String) -> BoneAttachment3D:
	if not _sockets.has(bone):
		var at := BoneAttachment3D.new()
		at.name = bone
		skeleton.add_child(at)
		at.bone_name = bone
		_sockets[bone] = at
	return _sockets[bone]


func mesh(mname: String) -> MeshInstance3D:
	return _meshes.get(mname)


func set_key(mname: String, key: String, value: float) -> void:
	var mi: MeshInstance3D = _meshes.get(mname)
	if mi == null:
		return
	var id := mname + ":" + key
	var i: int = _key_index.get(id, -2)
	if i == -2:  # looked up once per mesh and key: the faces set them every frame
		i = mi.find_blend_shape_by_name(key)
		_key_index[id] = i
	if i >= 0:
		mi.set_blend_shape_value(i, value)


func get_key(mname: String, key: String) -> float:
	var mi: MeshInstance3D = _meshes.get(mname)
	var i := mi.find_blend_shape_by_name(key) if mi != null else -1
	return mi.get_blend_shape_value(i) if i >= 0 else 0.0


func play(clip: String) -> void:
	anim.play(clip)


## Clears the performance layer: every performance bone back to rest and every
## mouth_* / mitt_* key to 0. The saved appearance is what is left.
func neutral() -> void:
	anim.stop()
	for bname: String in ToonKitSpec.DATA.bones.performance:
		var i := skeleton.find_bone(bname)
		skeleton.set_bone_pose_position(i, skeleton.get_bone_rest(i).origin)
		skeleton.set_bone_pose_rotation(i, Quaternion.IDENTITY)
		skeleton.set_bone_pose_scale(i, Vector3.ONE)
	for key: String in ToonKitSpec.DATA.shape_keys.mouth:
		set_key("mouth", key, 0.0)
	for mname: String in _meshes:
		if mname.begins_with("mitt__"):
			for key: String in ToonKitSpec.DATA.shape_keys.mitt:
				set_key(mname, key, 0.0)
	_update_teeth()


## Turns both pupils toward a point in world space, inside the limits that keep them
## on the eyeball. `offset_l` / `offset_r` add each eye's own (pitch, yaw) in radians.
func look_at_point(world: Vector3, offset_l := Vector2.ZERO, offset_r := Vector2.ZERO) -> void:
	var b: Dictionary = ToonKitSpec.DATA.base
	for side: Array in SIDES:
		var i := skeleton.find_bone("pupil_" + side[0])
		var eye := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.get_bone_parent(i))
		var d := (eye.affine_inverse() * world).normalized()
		var off: Vector2 = offset_l if side[0] == "l" else offset_r
		var pitch := clampf(asin(clampf(d.y, -1.0, 1.0)) + off.x, -deg_to_rad(b.gaze_pitch), deg_to_rad(b.gaze_pitch))
		var yaw := clampf(atan2(-d.x, -d.z) + off.y, -deg_to_rad(b.gaze_yaw), deg_to_rad(b.gaze_yaw))
		skeleton.set_bone_pose_rotation(i, Quaternion.from_euler(Vector3(pitch, yaw, 0)))


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		if not pose_from_body:
			pose_limbs()
		_update_teeth()


func pose_limbs() -> void:
	var sk := skeleton
	var cut: Dictionary = ToonKitSpec.DATA.options.torso[resolved.appearance.options.torso]
	var h: float = cut.y1 - cut.y0
	var chest := sk.get_bone_global_pose(_limb_bones[0])
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var arm := i < 2
		var anchor := Vector3(side * cut.R * 0.79, h * 0.18, 0) if arm else Vector3(side * cut.R * 0.41, -h * 0.36, 0)
		var start := chest * anchor
		var end := sk.get_bone_global_pose(_limb_bones[i + 1]).origin
		var length := start.distance_to(end)
		var direction := (end - start) / maxf(length, 0.0001)
		var turn := Basis(Quaternion(Vector3.UP, direction)) if length > 0.0001 else Basis.IDENTITY
		var width := 0.135 if arm else 0.15
		var scale_local := Basis.from_scale(Vector3(width, length + 0.032, width))
		_limbs.set_instance_transform(i, Transform3D(turn * scale_local, (start + end) * 0.5))


## The one derived channel: upper teeth hang from a fixed root and show as far as the
## mouth is open (buck teeth always show). Clips carry no track for it.
func _update_teeth() -> void:
	if resolved.is_empty():
		return
	var d: Dictionary = resolved.derived
	var open: float = d.teeth_rest_open + ToonKitSpec.DATA.base.mouth_open * get_key("mouth", "mouth_open")
	var sy := maxf(float(d.teeth_always), clampf(open / maxf(d.teeth_h, 0.001), 0.0, 1.0))
	if _teeth_bone < 0:
		_teeth_bone = skeleton.find_bone("teeth")
	skeleton.set_bone_pose_scale(_teeth_bone, Vector3(1, sy, 1))
