class_name PhysBody
extends RigidBody3D
## The base for everything physical (spec docs/superpowers/specs/2026-12-03-ko-ragdoll-design.md):
## a knocked-out body's sack (LimpBody) now, loose objects (Part 2) later.
##
## Host-authoritative, simple and deterministic enough to survive the netcode:
## - The host simulates it with Jolt and publishes one transform (net_position,
##   net_quat) plus carried_by and asleep through a synchronizer.
## - Every other peer keeps it frozen and kinematic, placed from that synced
##   state (NetInterp for the position, a slerp for the rotation). Clients never
##   simulate it, so everyone sees it in the same place.
## - At rest for FREEZE_AFTER s it freezes (no jitter at rest) until pushed.
## - Carried (set_carried), every peer puts it on the carrier's back.
## - Held (hold / let_go): the host places it by hand (a body being dragged).
## - The host emits `impact` for a hard contact (thuds, noise, knock-downs).
##
## Collision: layer LAYER (64), mask world (1), props (16) and other physical
## bodies (64). Players and NPCs (2, 8) pass through it; sight rays don't see it.

const NetUtil := preload("res://scripts/net_util.gd")

const LAYER := 64
const MASK := 1 | 16 | 64
## Slower than this (m/s) counts as still.
const REST_SPEED := 0.3
## Still this long (s) counts as at rest.
const REST_TIME := 0.5
## At rest this long (s), it freezes until something pushes it.
const FREEZE_AFTER := 2.0
## Below this height it fell out of the world: it goes back where it last lay (or home).
const FLOOR_Y_MIN := -12.5
## A contact that changes its speed by more than this (m/s) is an impact.
const IMPACT_SPEED := 1.5
## At most one impact per this long (s): a landing is one thud, not one per tick.
const IMPACT_GAP := 0.25
## How fast a client's rotation catches up with the synced one (1/s).
const SLERP_RATE := 18.0
## Touching something and slower than this (m/s), settle_drag slows it down.
const SETTLE_BELOW := 1.0
## Rocking in place (#866): a box seesawing on an edge never gets slower than
## REST_SPEED, so it never slept (a jumped-off drill twitched on the floor for
## good). Staying within this distance (m) and turn (rad) of where it was counts
## as still too.
const JITTER_DIST := 0.05
const JITTER_ANGLE := 0.4

## A hard contact (host): `speed` is how much the contact changed its velocity.
signal impact(speed: float, at: Vector3)

## heist.gd (finds carriers by peer id); may be null in tests.
var heist: Node
## Where the level put it: the last resort for the bounds return.
var home := Vector3.ZERO
## Host: who threw it last (0 = nobody), for bonks.
var thrown_by := 0
## Part 2: a host-only body (false) adds no synchronizer.
var sync_self := true
## Rolling resistance (1/s) once it's down and slow (0: none, a ball rolls on).
var settle_drag := 4.0
## Rocking in place counts as still (#866). Off for a body something steers
## each tick (the gold cart pushed into a wall isn't at rest).
var jitter_rest := true

# Synced (host -> everyone)
var net_position := Vector3.ZERO
var net_quat := Quaternion.IDENTITY
## The peer carrying it on their back, or 0 (loose).
var carried_by := 0
## Frozen at rest (host), so clients can stop interpolating it.
var asleep := false

## Host: placed by hand (dragged), not simulated.
var held := false

var _still_t := 0.0  # host: seconds slower than REST_SPEED
var _last_vel := Vector3.ZERO  # host
var _anchor := Transform3D()  # host: where it was when it last moved more than a jitter
var _anchor_t := 0.0  # host: seconds within a jitter of _anchor
var _impact_cool := 0.0  # host
var _skip_impact := false  # host: the velocity change next tick is our own push
var _interp := NetInterp.new()  # clients
var _last_rest := Vector3.INF  # host: the last place it lay at rest (the bounds return)
var _sync: MultiplayerSynchronizer  # null when sync_self is false


func _init() -> void:
	collision_layer = LAYER
	collision_mask = MASK
	continuous_cd = true
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 4


func _ready() -> void:
	if home == Vector3.ZERO:
		home = global_position
	net_position = global_position
	net_quat = global_basis.get_rotation_quaternion()
	if sync_self:
		_sync = NetUtil.add_sync(self, [".:net_position", ".:net_quat", ".:carried_by", ".:asleep"], NetUtil.MOVE_EVERY)
		_sync.synchronized.connect(_on_synced)
	if not _is_host():
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true


func _is_host() -> bool:
	return not is_inside_tree() or multiplayer.is_server()


func _on_synced() -> void:
	if not _is_host():
		_interp.push(Time.get_ticks_msec() + Network.dev_net_delay_ms, net_position, 0.0)


# --- Host -----------------------------------------------------------------------------

## Host: an impulse (N·s; velocity × mass). Wakes it up if it was frozen at rest.
func push(impulse: Vector3) -> void:
	if carried_by != 0 or held or not impulse.is_finite():
		return
	if freeze:
		freeze = false
	asleep = false
	sleeping = false
	_still_t = 0.0
	restart_jitter_watch()  # and the jitter watch starts over
	_skip_impact = true
	# Straight onto the velocity, not apply_central_impulse(): a body spawned this
	# tick isn't in Jolt's space yet and would take the impulse at mass 1.
	linear_velocity += impulse / maxf(mass, 0.001)


## Host: at rest (still for REST_TIME, or frozen asleep).
func at_rest() -> bool:
	return freeze and not held and carried_by == 0 or _still_t >= REST_TIME


## The floor point under its centre (world, layer 1), or its centre if there's none.
func rest_point() -> Vector3:
	if not is_inside_tree():
		return global_position
	var from := global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else from


## 0 = loose (simulated again); otherwise frozen on that peer's back. Host: call
## it; the synced carried_by makes every peer place it.
func set_carried(peer: int) -> void:
	carried_by = peer
	thrown_by = 0
	asleep = false
	_still_t = 0.0
	restart_jitter_watch()  # and the jitter watch starts over
	if peer != 0:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
	elif _is_host():
		freeze = false
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO


## Host: placed by hand at `xf` (a body being dragged), frozen.
func hold(xf: Transform3D) -> void:
	if not held:
		held = true
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		asleep = false
		_still_t = 0.0
		restart_jitter_watch()  # and the jitter watch starts over
	global_transform = xf


## Host: back to the simulation after hold().
func let_go() -> void:
	if not held:
		return
	held = false
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_still_t = 0.0
	restart_jitter_watch()  # and the jitter watch starts over


## Is `now` within a jitter (JITTER_DIST, JITTER_ANGLE) of `anchor`? Pure.
static func within_jitter(anchor: Transform3D, now: Transform3D) -> bool:
	if anchor.origin.distance_to(now.origin) > JITTER_DIST:
		return false
	return anchor.basis.get_rotation_quaternion().angle_to(now.basis.get_rotation_quaternion()) <= JITTER_ANGLE


## Host: the jitter watch starts over from here (woken, pushed, let go).
func restart_jitter_watch() -> void:
	_anchor = global_transform
	_anchor_t = 0.0


## Pure: has it been at rest long enough to freeze?
static func is_asleep_after(rest_s: float) -> bool:
	return rest_s >= FREEZE_AFTER


## Where a carried body sits on `carrier`'s back. Kinds may override.
func carried_transform(carrier: Node3D) -> Transform3D:
	var yaw := Basis(Vector3.UP, carrier.global_rotation.y)
	return Transform3D(yaw, carrier.global_position + yaw.z * 0.35 + Vector3.UP * 1.3)


func _physics_process(delta: float) -> void:
	if not _is_host():
		return
	if carried_by != 0:
		var carrier: Node3D = heist.get_player(carried_by) if heist != null and heist.has_method("get_player") else null
		if carrier != null:
			global_transform = carried_transform(carrier)
		_publish()
		return
	if held:
		_publish()
		return
	_impact_cool = maxf(0.0, _impact_cool - delta)
	if global_position.y < FLOOR_Y_MIN:
		# Out of the world (through a floor, off the map): back where it last lay.
		freeze = false
		global_position = _last_rest if _last_rest != Vector3.INF else home
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		_still_t = 0.0
		restart_jitter_watch()  # and the jitter watch starts over
		_publish()
		return
	var v := linear_velocity
	if not freeze:
		var dv := (v - _last_vel).length()
		if _skip_impact:
			_skip_impact = false
		elif dv > IMPACT_SPEED and _impact_cool <= 0.0 and get_contact_count() > 0:
			_impact_cool = IMPACT_GAP
			impact.emit(dv, global_position)
		if settle_drag > 0.0 and v.length() < SETTLE_BELOW and get_contact_count() > 0:
			# Down and slowing: it stops instead of rolling on for ever.
			var k := exp(-settle_drag * delta)
			linear_velocity = Vector3(v.x * k, v.y, v.z * k)
			angular_velocity *= k
			v = linear_velocity
		if jitter_rest and within_jitter(_anchor, global_transform):
			_anchor_t += delta
		else:
			_anchor = global_transform
			_anchor_t = 0.0
		if v.length() < REST_SPEED and angular_velocity.length() < 1.0 or _anchor_t >= REST_TIME:
			_still_t += delta
		else:
			_still_t = 0.0
		if _still_t >= REST_TIME:
			_last_rest = global_position
		if is_asleep_after(_still_t):
			freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			freeze = true
			asleep = true
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
	_last_vel = linear_velocity
	_publish()


func _publish() -> void:
	net_position = global_position
	net_quat = global_basis.get_rotation_quaternion()
	NetUtil.pace(_sync, not asleep)  # frozen at rest: once a second


# --- Every other peer -------------------------------------------------------------------

func _process(delta: float) -> void:
	if _is_host():
		return
	if carried_by != 0:
		var carrier: Node3D = heist.get_player(carried_by) if heist != null and heist.has_method("get_player") else null
		if carrier != null:
			global_transform = carried_transform(carrier)
			return
	var s := _interp.sample(Time.get_ticks_msec())
	if not s.is_empty():
		global_position = s.pos
	var q := global_basis.get_rotation_quaternion().slerp(net_quat.normalized(), 1.0 - exp(-SLERP_RATE * delta))
	global_basis = Basis(q)
