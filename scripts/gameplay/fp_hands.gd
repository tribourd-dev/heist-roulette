class_name FpHands
extends Node3D
## First-person hands (#69): two gloved fists holding what you carry in your own
## view (HeldView). One generated glove model (ItemModels "fp_glove", made in
## the local ComfyUI pipeline and snapped onto the palette), mirrored for the
## left hand. A rigged arm would need a modeller; gloves on the item's grip
## points keep the first-person view readable without one.
##
## The grips are worked out once per item from its bounding box in the view
## (bottom right for one hand; both sides for big tools; the top for bags; the
## handle and, aimed, a supporting hand for guns) and stored in the item holder's
## own space, so whatever moves the item (raise, sway, bob, kick, aim, the use
## jiggle, a drop or a throw) moves the hands with it.

const GLOVE_ID := "fp_glove"
## A glove's height on screen (metres in camera space), whatever the item's size.
const GLOVE_LEN := 0.06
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
var _size_r := Vector3.ONE  # each glove's own size (the left one mirrored)
var _size_l := Vector3.ONE


func _ready() -> void:
	name = "FpHands"
	right = _glove(false)
	left = _glove(true)
	hide_all()


## A glove, or (left) its mirror image: a negative scale on x. Godot flips the
## face winding of mirrored transforms itself, so the normal palette material is
## right for both (culling front faces would draw the left one inside out).
## Null without the model (headless is fine, an LFS pointer isn't): no hands.
func _glove(mirror: bool) -> Node3D:
	var g := ItemModels.make(GLOVE_ID)
	if g == null:
		return null
	g.name = "LeftGlove" if mirror else "RightGlove"
	ItemModels.set_shadows(g, false)
	var holder := Node3D.new()  # carries the pose; g inside is centred and sized
	holder.name = g.name
	g.name = "Model"
	var b := ItemModels.bounds(g)
	g.position = -b.get_center()
	var s := GLOVE_LEN / maxf(b.size.y, 0.001)
	var size := Vector3(-s if mirror else s, s, s)
	holder.scale = size
	if mirror:
		_size_l = size
	else:
		_size_r = size
	holder.add_child(g)
	add_child(holder)
	return holder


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
func follow(aim: float) -> void:
	if _holder == null or not has_gloves() or not is_instance_valid(_holder):
		return
	right.transform = _keep_size(_holder.transform * _grip_r, _size_r)
	if _two:
		left.transform = _keep_size(_holder.transform * _grip_l, _size_l)
		if _weapon:
			left.visible = aim > SUPPORT_AT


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
