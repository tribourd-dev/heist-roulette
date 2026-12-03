class_name FpHands
extends Node3D
## First-person hands (#69, cartoon mitts since #332, the toon kit's own mitt
## since #423; balls of primitives with `--bean-bodies`): two mitts, holding what you carry in your own view
## (HeldView), or both low in view with empty hands, ready to punch (punch()).
##
## The grips are worked out once per item from its bounding box in the view
## (bottom right for one hand; both sides for big tools; the top for bags; the
## handle and, aimed, a supporting hand for guns) and stored in the item holder's
## own space, so whatever moves the item (raise, sway, bob, kick, aim, the use
## jiggle, a drop or a throw) moves the hands with it.

## A mitt's radius (metres in camera space), whatever the item's size.
const MITT_R := 0.023
## Empty hands (#332): where the mitts rest, in this node's space (the held
## view sits in the lower right; the left mitt mirrors across the centre).
const IDLE_R := Vector3(0.0, 0.03, 0.0)
const IDLE_L := Vector3(-0.28, 0.03, 0.0)
## A jab: how far forward and up the mitt goes at full reach.
const JAB := Vector3(-0.06, 0.06, -0.2)
## Items held in both hands.
const TWO_HANDED: Array[String] = ["drill", "bolt_cutters", "spreader", "laptop", "glass_cutter"]
## Carried by the handles on top, both hands.
const BAGS: Array[String] = ["bag", "bag_light", "crate", "cash_box"]
## Weapons: one hand on the grip; the other joins it once aiming is past this.
const SUPPORT_AT := 0.5
## Flat or small items whose default grip hides the hand behind them: grips
## (fractions of the item's box: x right, y up, z toward the camera) nearer the
## camera-facing side.
const GRIPS := {
	"emp": Vector3(0.55, 0.3, 0.9),
	"smoke": Vector3(0.6, 0.3, 0.9),
	"lockpicks": Vector3(0.62, 0.3, 0.9),
	"keycard_cloner": Vector3(0.7, 0.3, 0.85),
	"jammer": Vector3(0.7, 0.3, 0.85),
}

var right: Node3D
var left: Node3D
var _holder: Node3D
var _grip_r := Transform3D.IDENTITY  # in the holder's space
var _grip_l := Transform3D.IDENTITY
var _two := false
var _weapon := false
var _size_r := Vector3.ONE  # each mitt's own size (the left one mirrored)
var _size_l := Vector3.ONE
var _mat := StandardMaterial3D.new()
var _punch_t := -1.0  # seconds into a jab; < 0 = none
var _punch_right := true
## The kit's mitt meshes by option id (#423), loaded once; {} = no kit (bean look).
static var _kit_mitts := {}


func _ready() -> void:
	name = "FpHands"
	_mat.albedo_color = Color(0.95, 0.95, 0.92)
	_mat.roughness = 0.6
	right = _glove(false)
	left = _glove(true)
	hide_all()


## A mitt (the left one mirrored on x, so it reads as a left hand).
func _glove(mirror: bool) -> Node3D:
	var holder := Node3D.new()
	holder.name = "LeftGlove" if mirror else "RightGlove"  # i18n-ignore (node names)
	var kit_mesh := kit_mitt(_mitt_option())
	if kit_mesh != null:
		_add_kit_mitt(holder, kit_mesh)
	else:
		_add_ball_mitt(holder)
	var size := Vector3(-1.0 if mirror else 1.0, 1.0, 1.0)
	holder.scale = size
	if mirror:
		_size_l = size
	else:
		_size_r = size
	add_child(holder)
	return holder


## The old mitt: a ball and a thumb (`--bean-bodies`, or no kit model).
func _add_ball_mitt(holder: Node3D) -> void:
	var ball := SphereMesh.new()
	ball.radius = MITT_R
	ball.height = MITT_R * 1.8
	var mi := MeshInstance3D.new()
	mi.name = "Mitt"  # i18n-ignore (node name)
	mi.mesh = ball
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	var thumb := SphereMesh.new()
	thumb.radius = MITT_R * 0.42
	thumb.height = MITT_R * 0.84
	var th := MeshInstance3D.new()
	th.name = "Thumb"  # i18n-ignore (node name)
	th.mesh = thumb
	th.material_override = _mat
	th.position = Vector3(-MITT_R * 0.8, MITT_R * 0.3, -MITT_R * 0.4)  # toward the middle of the view
	holder.add_child(th)


## The toon kit's own right mitt (#423), closed, centred and shrunk to MITT_R.
## The left glove is the same mesh mirrored by its holder.
func _add_kit_mitt(holder: Node3D, m: Mesh) -> void:
	var box := m.get_aabb()
	var k := MITT_R / maxf(box.size.x * 0.5, 0.001)
	var mi := MeshInstance3D.new()
	mi.name = "Mitt"  # i18n-ignore (node name)
	mi.mesh = m
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * k
	mi.position = -box.get_center() * k
	holder.add_child(mi)
	var grip := mi.find_blend_shape_by_name("mitt_grip")
	if grip >= 0:
		mi.set_blend_shape_value(grip, 1.0)  # a closed fist: on a handle, or ready to punch


## The mitt option the player saved on the Character screen (the kit's default otherwise).
static func _mitt_option() -> String:
	var prof: Node = Engine.get_main_loop().root.get_node_or_null("Profile") if Engine.get_main_loop() is SceneTree else null
	var d: Dictionary = prof.get("data") if prof != null and prof.get("data") is Dictionary else {}
	return CharacterScreen.saved_look(d).options.mitts


## The kit's right mitt mesh for an option id, or null (`--bean-bodies`, no model).
static func kit_mitt(option: String) -> Mesh:
	if not ToonKitSkin.enabled:
		return null
	if _kit_mitts.is_empty():
		if not ResourceLoader.exists(ToonKit.SCENE_PATH):
			return null
		var packed := load(ToonKit.SCENE_PATH) as PackedScene
		if packed == null:
			return null
		var model := packed.instantiate()
		for mi: MeshInstance3D in model.find_children("m_mitt__*_r", "MeshInstance3D", true, false):
			_kit_mitts[String(mi.name).trim_prefix("m_mitt__").trim_suffix("_r")] = mi.mesh
		model.free()
	return _kit_mitts.get(option, _kit_mitts.get("round"))


## The mitts' colour (the outfit, lightened, like the cartoon body's).
func set_color(c: Color) -> void:
	_mat.albedo_color = c


## Throws a jab with the right (or left) mitt: PUNCH_TIME, empty hands only.
func punch(is_right := true) -> void:
	_punch_t = 0.0
	_punch_right = is_right


func has_gloves() -> bool:
	return right != null and left != null


func hide_all() -> void:
	_holder = null
	if right != null:
		right.visible = false
	if left != null:
		left.visible = false


## Hold `model` (inside `holder`, a child of the same parent as us) as item `id`.
func hold(holder: Node3D, model: Node3D, id: String, weapon: bool) -> void:
	if not has_gloves():
		return
	_holder = holder
	_weapon = weapon
	var box := view_box(holder, model)
	var grips := grips_for(id, weapon, box)
	_two = grips.size() > 1
	var to_holder := holder.transform.affine_inverse()
	_grip_r = to_holder * grips[0]
	_grip_l = to_holder * grips[1] if _two else Transform3D.IDENTITY
	right.visible = true
	left.visible = _two and not weapon
	follow(0.0)


## Every frame: stay on the grips. `aim` (0..1) brings the support hand to a gun.
## With empty hands both mitts rest low, and a jab plays (#332).
func follow(aim: float, delta := 0.0) -> void:
	if not has_gloves():
		return
	if _holder == null or not is_instance_valid(_holder):
		_follow_empty(delta)
		return
	_punch_t = -1.0
	right.transform = _keep_size(_holder.transform * _grip_r, _size_r)
	if _two:
		left.transform = _keep_size(_holder.transform * _grip_l, _size_l)
		if _weapon:
			left.visible = aim > SUPPORT_AT


func _follow_empty(delta: float) -> void:
	right.visible = true
	left.visible = true
	var reach := 0.0
	if _punch_t >= 0.0:
		_punch_t += delta
		reach = ToonBody._punch_reach(_punch_t)
		if _punch_t >= ToonBody.PUNCH_TIME:
			_punch_t = -1.0
	var jab := JAB * reach
	var r_off := jab if _punch_right else Vector3.ZERO
	var l_off := Vector3(-jab.x, jab.y, jab.z) if not _punch_right else Vector3.ZERO
	right.transform = Transform3D(Basis.from_scale(_size_r), IDLE_R + r_off)
	left.transform = Transform3D(Basis.from_scale(_size_l), IDLE_L + l_off)


## The holder's scale (tiny for big items) would shrink the glove: put the glove's
## own size back, keeping the position and the turn.
static func _keep_size(t: Transform3D, size: Vector3) -> Transform3D:
	return Transform3D(t.basis.orthonormalized() * Basis.from_scale(size), t.origin)


## The item's bounding box in the view's space (the holder's parent).
static func view_box(holder: Node3D, model: Node3D) -> AABB:
	var b := ItemModels.bounds(model)
	var t := holder.transform * model.transform
	var box := AABB(t * b.position, Vector3.ZERO)
	for i in 8:
		box = box.expand(t * b.get_endpoint(i))
	return box


## The grip transforms (in the view's space) for an item: [right] or [right, left].
## A glove's own axes: fingers up (+Y), knuckles facing +Z; the wrist (-Y) points
## back down toward the bottom corner of the screen it comes from. Pure.
static func grips_for(id: String, weapon: bool, box: AABB) -> Array[Transform3D]:
	var p := func(fx: float, fy: float, fz: float) -> Vector3:
		return box.position + box.size * Vector3(fx, fy, fz)
	var out: Array[Transform3D] = []
	if weapon:
		out.append(Transform3D(_hand_basis(true, 0.15), p.call(0.55, 0.15, 0.8)))
		out.append(Transform3D(_hand_basis(false, 0.15), p.call(0.3, 0.05, 0.7)))
	elif id in BAGS:
		out.append(Transform3D(_hand_basis(true, 0.6), p.call(0.72, 0.85, 0.55)))
		out.append(Transform3D(_hand_basis(false, 0.6), p.call(0.28, 0.85, 0.55)))
	elif id in TWO_HANDED:
		# The item's bottom is often below the screen edge: grip a little higher.
		out.append(Transform3D(_hand_basis(true, 0.3), p.call(0.8, 0.32, 0.7)))
		out.append(Transform3D(_hand_basis(false, 0.3), p.call(0.18, 0.38, 0.6)))
	else:
		var g: Vector3 = GRIPS.get(id, Vector3(0.75, 0.32, 0.75))
		out.append(Transform3D(_hand_basis(true, 0.3), p.call(g.x, g.y, g.z)))
	return out


## A glove's basis: the wrist toward the bottom corner on its side (right or
## left), knuckles turned in toward the item; `lift` tips the fingers forward.
static func _hand_basis(is_right: bool, lift: float) -> Basis:
	var side := 1.0 if is_right else -1.0
	var up := Vector3(-0.35 * side, 1.0, -lift).normalized()  # fingers: up, in, forward
	var fwd := Vector3(-side, 0.0, -0.5).normalized()  # knuckles: in toward the item
	var x := up.cross(fwd).normalized()
	fwd = x.cross(up).normalized()
	return Basis(x, up, fwd)
