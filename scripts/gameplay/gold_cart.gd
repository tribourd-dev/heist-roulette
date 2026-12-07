class_name GoldCart
extends "res://scripts/gameplay/loot_bag.gd"
## The two-person gold cart (#339; spec docs/superpowers/specs/2026-12-01-gold-cart-design.md).
## The bank vault's best loot sits on a heavy cart (CART_VALUE, counts towards
## the score line). Hold E on it to push it (you're its carrier, so securing it
## at the van works as for any loot): alone you crawl (CRAWL_SPEED). A second
## player holds E on it while it's pushed, "Grab the other side", and becomes
## the `helper`: then you both walk (PAIR_SPEED). Drift more than LURCH_DIST
## apart and you're steering apart: it lurches (a gold clatter, LURCH_SPEED for
## LURCH_TIME); past BREAK_DIST the helper loses their grip. It won't take
## stairs: it parks if the carrier ends up STAIRS_DROP above or below the
## floor it was grabbed on (the hand truck's rule). Never thrown, never in
## someone's arms.
##
## It rolls (#415, Part 2 of the physics spec): a 60 kg rigid body (ItemBody)
## the host steers toward where it should be (in front of its pusher, between
## the two with a helper), never faster than the pair's pace (speed_for); a
## lurch is a sideways shove. Let go, it rolls on and stops. It only collides
## with the world (walls, floors), with a narrower box than it looks, so loose
## bags and props never wedge it and it fits doorways. Walking into it parked
## doesn't move it (Shoves.HEAVY). A carrier who teleports takes it along.
##
## Host-authoritative (`helper` and `lurch_left` are synced); every peer draws
## it where the host has it (Carryable's net_pos and tumble). An interaction
## provider for the helper's E.

const NODE_NAME := "GoldCart"
const CART_VALUE := 4000
const CRAWL_SPEED := 1.1
const PAIR_SPEED := 3.6
const LURCH_SPEED := 0.6
const LURCH_DIST := 2.2
const BREAK_DIST := 3.2
const LURCH_TIME := 0.8
const LURCH_NOISE := 6.0
const STAIRS_DROP := 0.45
const GRAB_TIME := 0.6
const JOIN_TIME := 0.5
const JOIN_RANGE := 2.6
const JOIN_MAX_APART := 1.8  # from the carrier: under LURCH_DIST
## Rolled this far ahead of its pusher (alone) or of the pair's middle (m).
const AHEAD := 0.9
## The vault spot (bank coordinates, before mirroring): mid-room, between the
## bags, on the way to the door.
const VAULT_SPOT := Vector3(8.3, 0, -17.6)
const SIZE := Vector3(1.2, 0.8, 0.8)
## Its rigid body's box: narrower than it looks, so it fits a doorway.
const BODY_SIZE := Vector3(0.9, 0.8, 0.7)
const MASS := 60.0
## Steering: it heads for its spot at this many times the gap (1/s), and gets
## to that speed at most this fast (m/s²); it turns to its pusher's facing at
## this rate (1/s).
const STEER := 5.0
const ACCEL := 20.0
const TURN := 6.0
## Let go, it rolls on: this little friction and this much drag (1/s).
const ROLL_FRICTION := 0.08
const ROLL_DAMP := 0.6
## A carrier further than this (flat m) from it is stuck behind something: it parks.
const LEAVE_DIST := 3.5
## A carrier who moved further than this (m) in one tick teleported: it goes along.
const TELEPORT := 4.0

# Synced
var helper := 0
var lurch_left := 0.0

var _floor_y := 0.0  # the floor it stands on at home (its storey): it never leaves it
var _apart := false  # host: the pair are steering apart (one lurch until they come back)
var _last_ok := Vector3.ZERO  # host: where it last was with its carrier on its floor
var _carrier_was := Vector3.INF  # host: the carrier last tick (teleports)


## Adds the cart to `level` (the bank's vault).
static func add_to(level: Node) -> GoldCart:
	var cart := GoldCart.new()
	cart.name = NODE_NAME
	cart.heist = level.heist
	cart.kind = "gold_cart"
	cart.value = CART_VALUE
	cart.position = level._m(VAULT_SPOT + Vector3(0, SIZE.y / 2.0, 0))
	level.add_child(cart)
	level.bags.append(cart)
	return cart


## The cart of `heist`'s level, or null (only the bank has one).
static func of(heist: Node) -> GoldCart:
	var level = heist.get("level") if heist != null else null
	return level.get_node_or_null(NODE_NAME) as GoldCart if level != null and is_instance_valid(level) else null


## Is `peer` the helper on a cart in `heist`'s level? (heist.gd: speed, G.)
static func helping(heist: Node, peer: int) -> GoldCart:
	var c := of(heist)
	return c if c != null and peer != 0 and c.helper == peer and c.carried_by != 0 else null


# --- Pure rules (unit-tested) -------------------------------------------------------

static func speed_for(pair: bool, lurching: bool) -> float:
	if lurching:
		return LURCH_SPEED
	return PAIR_SPEED if pair else CRAWL_SPEED


static func lurches(dist: float) -> bool:
	return dist > LURCH_DIST


static func breaks(dist: float) -> bool:
	return dist > BREAK_DIST


## Where it rolls: AHEAD in front of the carrier at `a` facing `yaw` (forward
## is -z), or in front of the middle of the two with a helper at `b`.
static func place(a: Vector3, yaw: float, b) -> Vector3:
	var fwd := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	var base := a if b == null else (a + (b as Vector3)) / 2.0
	return Vector3(base.x, a.y, base.z) + fwd * AHEAD


# --- Loot ----------------------------------------------------------------------------

var unthrowable := true
## Not part of the score line (Heist.score_line skips bonus loot), but its money counts towards it.
var bonus := true


func reset() -> void:
	super.reset()
	helper = 0
	lurch_left = 0.0
	_apart = false
	_carrier_was = Vector3.INF
	rotation = Vector3.ZERO
	collision_layer = 4


## No duffel thud: it rolls (Loops' cart_roll) and lurches with its own clank (#444).
func impact_kind() -> String:
	return ""


func extra_sync() -> Array[String]:
	return super.extra_sync() + [".:helper", ".:lurch_left"]


func pickup_time() -> float:
	return GRAB_TIME


## It rolls in front of its pusher, not on their back (#415).
func carried_on_back() -> bool:
	return false


func body_mass() -> float:
	return MASS


func body_size() -> Vector3:
	return BODY_SIZE


## Bonus loot that stays on its storey (the stairs rule): no reach rule.
func needs_reach() -> bool:
	return false


## Host: a rolling body: upright (it never tips), the world only, little friction.
func _body_made(b: ItemBody) -> void:
	b.axis_lock_angular_x = true
	b.axis_lock_angular_z = true
	b.collision_mask = 1
	b.gravity_scale = 1.0
	b.linear_damp = ROLL_DAMP
	b.settle_drag = 3.0
	b.jitter_rest = false  # steered each tick: pushed into a wall it isn't at rest (#866 review)
	var mat := PhysicsMaterial.new()
	mat.friction = ROLL_FRICTION
	mat.bounce = 0.0
	b.physics_material_override = mat


func pickup_prompt() -> String:
	return tr("Push the gold cart ($%s)") % heist.money(value)


func describe() -> String:
	return tr("gold cart ($%s)") % heist.money(value)


## The carrier's speed (heist.carry_speed); the helper's is helper_speed().
func carry_speed(_normal: float) -> float:
	return speed_for(helper != 0, lurch_left > 0.0)


# --- The helper ------------------------------------------------------------------------

func _ready() -> void:
	super._ready()
	add_to_group("interaction_providers")
	add_to_group("gold_cart")
	_floor_y = global_position.y - SIZE.y / 2.0  # its storey: grabbing it again elsewhere doesn't move it
	_last_ok = global_position


func get_interaction(target: String, peer: int) -> Dictionary:
	if target != "item:" + name or not _can_join(peer):
		return {}
	return {"prompt": "Grab the other side", "time": JOIN_TIME}


func _can_join(peer: int) -> bool:
	if carried_by == 0 or helper != 0 or peer == carried_by or heist == null or not heist.is_active():
		return false
	if not heist.can_act(peer) or heist.carried_item(peer) != null:
		return false
	var p: Node3D = heist.get_player(peer)
	var c: Node3D = heist.get_player(carried_by)
	if p == null or c == null or p.global_position.distance_to(global_position) > JOIN_RANGE:
		return false
	# Close enough to the carrier not to lurch (or slip) the moment you take hold.
	return Vector2(p.global_position.x - c.global_position.x, p.global_position.z - c.global_position.z).length() <= JOIN_MAX_APART


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server() or target != "item:" + name:
		return
	var sender: int = heist._sender()
	if heist.hold_ok(sender, target, JOIN_TIME):
		join(sender)


## Host: `peer` grabs the other side. True if they did.
func join(peer: int) -> bool:
	if not multiplayer.is_server() or not _can_join(peer):
		return false
	helper = peer
	print("[cart] %d grabbed the other side (with %d)" % [peer, carried_by])
	heist.heist_event.emit("cart_joined", {"by": peer, "carrier": carried_by})
	return true


## Host: the helper lets go (G, caught, too far apart).
func release_helper(peer: int, why := "let go") -> void:  # i18n-ignore (log)
	if helper == 0 or peer != helper:
		return
	print("[cart] %d %s" % [peer, why])
	helper = 0
	lurch_left = 0.0
	_apart = false


# --- Host ------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if heist != null and multiplayer.is_server():
		host_step(delta)


## Host: one tick (public for tests).
func host_step(delta: float) -> void:
	lurch_left = maxf(0.0, lurch_left - delta)
	if carried_by == 0:
		if helper != 0:
			release_helper(helper, "let go (parked)")  # i18n-ignore (log)
		return
	var c: Node3D = heist.get_player(carried_by)
	if c == null:
		return
	if absf(c.global_position.y - _floor_y) > STAIRS_DROP:
		print("[cart] it won't take stairs: parked")  # i18n-ignore (log)
		heist.drop_item_of(carried_by, _last_ok)
		return
	_last_ok = global_position
	var h: Node3D = heist.get_player(helper) if helper != 0 else null
	if helper != 0 and (h == null or not heist.can_act(helper)):
		release_helper(helper, "let go (can't hold on)")  # i18n-ignore (log)
		h = null
	if not _steer(c, h, delta):
		return
	if helper == 0 or h == null:
		return
	var cp := _own_pos(c)
	var hp := _own_pos(h)
	var d := Vector2(cp.x - hp.x, cp.z - hp.z).length()
	if breaks(d):
		release_helper(helper, "lost their grip")  # i18n-ignore (log)
	elif not lurches(d):
		_apart = false
	elif not _apart:
		_apart = true
		lurch_left = LURCH_TIME
		print("[cart] it lurched (%.1f m apart)" % d)
		heist.make_noise(global_position, LURCH_NOISE)
		heist.heist_event.emit("cart_lurched", {"by": carried_by, "helper": helper})
		if body != null:
			# The lurch (#415): a shove sideways, toward the helper's side.
			var side := hp - cp
			side.y = 0.0
			if side.length() > 0.01:
				body.push(side.normalized() * LURCH_SPEED * body.mass)


## Host: steer the body toward its spot, at the pushers' pace at most. False
## if it parked (left behind: stuck on something).
func _steer(c: Node3D, h: Node3D, delta: float) -> bool:
	var b := _host_body()
	var cp := c.global_position
	var at := place(cp, c.global_rotation.y, h.global_position if h != null else null)
	var teleported := _carrier_was != Vector3.INF and cp.distance_to(_carrier_was) > TELEPORT
	_carrier_was = cp
	if b == null:
		return true
	if teleported:
		var to := Vector3(at.x, cp.y - 0.05 + SIZE.y / 2.0, at.z)
		global_position = to
		b.global_transform = Transform3D(Basis(Vector3.UP, c.global_rotation.y), to)
		b.linear_velocity = Vector3.ZERO
		_written = to
		return true
	var gap := Vector2(cp.x - global_position.x, cp.z - global_position.z).length()
	if gap > LEAVE_DIST:
		print("[cart] left behind (%.1f m): parked" % gap)  # i18n-ignore (log)
		heist.drop_item_of(carried_by)
		return false
	if b.freeze:
		b.wake()
	var cap := speed_for(helper != 0, lurch_left > 0.0)
	var want := Vector3(at.x - global_position.x, 0, at.z - global_position.z) * STEER
	if want.length() > cap:
		want = want.normalized() * cap
	var v := b.linear_velocity
	var flat := Vector3(v.x, 0, v.z).move_toward(want, ACCEL * delta)
	b.linear_velocity = Vector3(flat.x, v.y, flat.z)
	var yaw := b.global_rotation.y
	b.angular_velocity = Vector3(0, wrapf(c.global_rotation.y - yaw, -PI, PI) * TURN, 0)
	return true


## A player's own latest position (what they sent), not the host's delayed
## copy of a remote player: a pair walking side by side under lag isn't "apart".
static func _own_pos(p: Node3D) -> Vector3:
	var at = p.get("net_position")
	return at if at is Vector3 and at != Vector3.ZERO else p.global_position


# --- Every peer ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	super._process(delta)  # where the host has it, turned as it lies (#415)
	var me := multiplayer.get_unique_id()
	# The pushers' own aim passes through it (it sits right in front of them);
	# parked, everyone can aim at it again.
	collision_layer = 0 if carried_by != 0 and (carried_by == me or helper == me) else 4


func _build_visual() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.33, 0.3)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.75, 0.2)
	gold.metallic = 0.8
	gold.roughness = 0.3
	_part(Vector3(0, -0.1, 0), Vector3(SIZE.x, 0.12, SIZE.z), mat)  # the deck
	for x in [-0.45, 0.45]:
		for z in [-0.3, 0.3]:
			_part(Vector3(x, -0.32, z), Vector3(0.14, 0.14, 0.14), mat)  # wheels
	for i in 6:
		_part(Vector3(-0.4 + 0.27 * (i % 3), 0.05 + 0.12 * int(i / 3), -0.15 + 0.3 * (i % 2)), Vector3(0.24, 0.1, 0.12), gold)  # bars
	_part(Vector3(0, 0.2, SIZE.z / 2.0), Vector3(SIZE.x, 0.06, 0.06), mat)  # the push bar
	for c in get_children():  # the interact ray finds the whole cart, not a ball in its middle
		if c is CollisionShape3D:
			var box := BoxShape3D.new()
			box.size = SIZE
			c.shape = box


func _part(at: Vector3, size: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = at
	add_child(m)
