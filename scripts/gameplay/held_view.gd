class_name HeldView
extends Node3D
## What you carry, drawn small in the lower right of your own first-person view
## (#262, a first step towards #69: a static pose, no hands yet). Lives under the
## local player's camera only; other players see the item itself (carryable.gd).
##
## Kept inside the player's capsule (closer than its 0.4 m radius) so it never
## pokes through a wall, and away from the screen centre so it never covers the
## crosshair or the interaction prompt. That's why there's no second camera or
## render layer: nothing can come between the eye and the item.
##
## Weapons (#267) are a little bigger, point forward, and aim down sights: with
## `aiming` set they move to the centre with the sight on the crosshair (still
## inside the capsule). They sway behind your turns, bob with your steps, and
## kick() on a shot. The maths is static so tests can check it without a scene.
##
## Hands (#69): FpHands puts gloved fists on the item's grips. Using something
## (holding E: `using`) jiggles the item and the hands; dropping lowers them out
## of view and throwing flicks them forward instead of the item just vanishing.

## Where the item sits at the default FOV, in camera space (metres): right,
## down, forward. At other FOVs it keeps its place on screen at the same distance.
const OFFSET := Vector3(0.14, -0.13, -0.22)
const BASE_FOV := 80.0
## The item's longest side is shown at this size (metres), whatever its real size.
const SIZE := 0.13
## A little turn so it doesn't face the camera flat-on: yaw, pitch (degrees).
const TURN := Vector3(-12.0, -35.0, 0.0)
## Per-item turns where the model's long side would point at the camera.
const ITEM_TURN := {"lockpicks": Vector3(50.0, -35.0, 0.0), "glass_cutter": Vector3(-12.0, 145.0, 0.0), "emp": Vector3(40.0, -35.0, 0.0)}
## Seconds to raise a newly picked-up item into view.
const RAISE_TIME := 0.18

# --- Weapons (#267) ----------------------------------------------------------------
const WEAPONS: Array[String] = ["pistol", "taser"]
const WEAPON_SIZE := 0.16
## At rest: lower right, pointing forward and a touch inwards (pitch, yaw, roll).
const WEAPON_OFFSET := Vector3(0.13, -0.12, -0.26)
const WEAPON_TURN := Vector3(2.0, 5.0, 0.0)
## Aimed: centred, the sight just under the crosshair, still inside the capsule.
const AIM_OFFSET := Vector3(0.0, -0.07, -0.34)
const AIM_TURN := Vector3(0.0, 0.0, 0.0)
## Seconds to raise the sights (and to lower them).
const AIM_TIME := 0.12
## Sway: metres of lag per radian turned, its cap, and how fast it settles.
const SWAY := 0.05
const SWAY_MAX := 0.025
const SWAY_RETURN := 10.0
## Step bob (metres at walking speed), smaller while aiming.
const BOB := 0.006
const BOB_AIMED := 0.0015
## Kick on a shot: metres back, degrees up, and how fast it recovers (1/s).
const KICK_BACK := 0.045
const KICK_UP := 14.0
const KICK_RECOVER := 14.0

## Seconds the hands take to drop or throw an item out of view.
const RELEASE_TIME := 0.18
## The use jiggle: metres of shake while holding E on something.
const USE_SHAKE := 0.004
## The release motions: a drop sinks out of view; a throw pushes a little and
## flicks forward (degrees), staying inside the capsule.
const DROP_MOVE := Vector3(0.0, -0.16, 0.02)
const THROW_MOVE := Vector3(0.0, 0.02, -0.06)
const THROW_TURN := 35.0

var heist: Node
var peer := 0
## Set by the player each frame: holding E on something (the hold gauge runs).
var using := false
var hands: FpHands
var _use_t := 0.0
var _item_ref: WeakRef = null  # what we last held: was it dropped or thrown?
## Set by the player each frame: aiming down sights, and how fast we're moving.
var aiming := false
var speed := 0.0
var _shown := ""  # model id on screen, "" for none
var _model: Node3D
var _raise := 1.0
var _aim := 0.0  # 0 at rest .. 1 on the sights (eased)
var _sway := Vector2.ZERO
var _kick := 0.0
var _phase := 0.0
var _rest := OFFSET


func _ready() -> void:
	name = "HeldView"
	position = OFFSET
	hands = FpHands.new()
	add_child(hands)


## OFFSET moved for a camera of vertical `fov`: the same distance, the angles
## off the view centre scaled with the FOV (so it stays in the lower right corner).
static func offset_for(fov: float, base := OFFSET) -> Vector3:
	var k := fov / BASE_FOV
	var ax := atan2(base.x, -base.z) * k
	var ay := atan2(-base.y, -base.z) * k
	return Vector3(tan(ax), -tan(ay), -1.0).normalized() * base.length()


## Pure: the aim blend after `delta` seconds, moving toward 1 (aiming) or 0.
static func aim_step(current: float, aiming_now: bool, delta: float) -> float:
	return move_toward(current, 1.0 if aiming_now else 0.0, delta / AIM_TIME)


## Pure: smoothstep of the aim blend, so the gun eases on and off the sights.
static func ease_aim(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Pure: where a weapon sits for aim blend `a` at rest offset `rest`, with
## sway (metres, x/y), a bob and a kick (0..1).
static func weapon_position(rest: Vector3, a: float, sway: Vector2, bob: Vector2, kick: float) -> Vector3:
	var p := rest.lerp(AIM_OFFSET, ease_aim(a))
	return p + Vector3(sway.x + bob.x, sway.y + bob.y, KICK_BACK * kick)


## Pure: the sway after a turn of `look` radians (yaw, pitch) and `delta` seconds:
## it lags against the turn, is capped, and settles back to the centre.
static func sway_step(sway: Vector2, look: Vector2, delta: float, motion: float) -> Vector2:
	var s := sway + Vector2(-look.x, look.y) * SWAY * motion
	s = s.limit_length(SWAY_MAX)
	return s.lerp(Vector2.ZERO, clampf(SWAY_RETURN * delta, 0.0, 1.0))


## Pure: the kick after `delta` seconds (exponential recovery to 0).
static func kick_step(kick: float, delta: float) -> float:
	return kick * exp(-KICK_RECOVER * delta) if kick > 0.002 else 0.0


## A turn of `d` radians (yaw, pitch) this frame: the gun lags behind it.
func add_look(d: Vector2) -> void:
	_sway = sway_step(_sway, d, 0.0, _motion())


## A shot or a tase: the gun jumps up and back.
func kick() -> void:
	_kick = 1.0


func aim_amount() -> float:
	return _aim


func kick_amount() -> float:
	return _kick


func is_weapon() -> bool:
	return _shown in WEAPONS


func _motion() -> float:
	return clampf(float(Settings.get_value("camera_motion")), 0.0, 1.0)


func _process(delta: float) -> void:
	if heist == null:
		heist = get_tree().get_first_node_in_group("heist")
	var id := held_model_id()
	if id != _shown:
		var item = heist.carried_item(peer) if id != "" else null
		_release(_thrown())
		_show(id, item.model_material() if item != null and item.has_method("model_material") else null)
		_item_ref = weakref(item) if item != null else null
	_use_t = _use_t + delta if using and _model != null else 0.0
	var cam := get_parent() as Camera3D
	var weapon := is_weapon()
	var base := WEAPON_OFFSET if weapon else OFFSET
	_rest = offset_for(cam.fov, base) if cam != null else base
	if _model != null and _raise < 1.0:
		_raise = minf(1.0, _raise + delta / RAISE_TIME)
	var drop := Vector3(0.0, -0.12 * (1.0 - _raise) * (1.0 - _raise), 0.0) + use_shake(_use_t)
	if not weapon:
		_aim = 0.0
		position = _rest + drop
		hands.follow(0.0, delta)
		return
	_aim = aim_step(_aim, aiming, delta)
	_sway = sway_step(_sway, Vector2.ZERO, delta, _motion())
	_kick = kick_step(_kick, delta)
	_phase = fmod(_phase + speed * 1.4 * delta, TAU * 2.0)
	var amp := lerpf(BOB, BOB_AIMED, _aim) * clampf(speed / 4.5, 0.0, 1.5) * _motion()
	var bob := Vector2(cos(_phase * 0.5) * amp, -absf(sin(_phase)) * amp)
	position = weapon_position(_rest, _aim, _sway, bob, _kick) + drop
	var turn := WEAPON_TURN.lerp(AIM_TURN, ease_aim(_aim)) + Vector3(KICK_UP * _kick, 0.0, 0.0)
	_model.rotation_degrees = turn
	hands.follow(_aim, delta)


## The model id (ItemModels.FILES key) of what `peer` carries, or "" for nothing
## or an item without a model.
func held_model_id() -> String:
	if heist == null or peer == 0 or not heist.has_method("carried_item"):
		return ""
	var item = heist.carried_item(peer)
	if item == null:
		return ""
	var id: String = item.model_id() if item.has_method("model_id") else str(item.get("tool_id"))
	return id if ItemModels.has_model(id) else ""


func shown() -> String:
	return _shown


func _show(id: String, material: Material = null) -> void:
	if _model != null:
		_model.queue_free()
		_model = null
	hands.hide_all()
	_shown = id
	_aim = 0.0
	_kick = 0.0
	if id == "":
		return
	var holder := Node3D.new()
	var model := ItemModels.make(id, material)
	if model == null:
		_shown = ""
		holder.free()
		return
	holder.add_child(model)
	ItemModels.set_shadows(model, false)
	var box := ItemModels.bounds(model)
	model.position = -box.get_center()
	var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	var size := WEAPON_SIZE if id in WEAPONS else SIZE
	holder.scale = Vector3.ONE * (size / maxf(longest, 0.01))
	var t: Vector3 = WEAPON_TURN if id in WEAPONS else ITEM_TURN.get(id, TURN)
	holder.rotation_degrees = Vector3(t.x, t.y, t.z)
	add_child(holder)
	_model = holder
	_raise = 0.0
	hands.hold(holder, model, id, id in WEAPONS)


## Pure: the use jiggle `t` seconds into holding E (zero when not using).
static func use_shake(t: float) -> Vector3:
	if t <= 0.0:
		return Vector3.ZERO
	return Vector3(sin(t * 41.0), cos(t * 33.0) * 0.6, sin(t * 27.0) * 0.8) * USE_SHAKE


## Was what we held just thrown (not dropped)? Straight from "carried by us" to
## "flying" can only be our throw (launch() sets both at once); `flying` is
## synced, `thrown_by` is host-only, so this works on clients too.
func _thrown() -> bool:
	var item = _item_ref.get_ref() if _item_ref != null else null
	return item != null and bool(item.get("flying"))


## Lose the item with a motion instead of a cut: a copy of the item and the hands
## drops out of view, or flicks forward for a throw, then goes.
func _release(thrown: bool) -> void:
	if _model == null or not hands.has_gloves():
		return
	var ghost := Node3D.new()
	ghost.name = "Release"
	ghost.transform = transform
	get_parent().add_child(ghost)
	for n: Node3D in [_model, hands.right, hands.left]:
		if n.visible:
			var copy := n.duplicate() as Node3D
			ghost.add_child(copy)
	var tw := ghost.create_tween()
	if thrown:
		# A short push and a forward flick (a turn, not a long move): it stays
		# inside the capsule and off the crosshair.
		tw.set_parallel(true)
		tw.tween_property(ghost, "position", ghost.position + THROW_MOVE, RELEASE_TIME).set_ease(Tween.EASE_OUT)
		tw.tween_property(ghost, "rotation_degrees", Vector3(-THROW_TURN, 0.0, 0.0), RELEASE_TIME)
		tw.set_parallel(false)
	else:
		tw.tween_property(ghost, "position", ghost.position + DROP_MOVE, RELEASE_TIME).set_ease(Tween.EASE_IN)
	tw.tween_callback(ghost.queue_free)
