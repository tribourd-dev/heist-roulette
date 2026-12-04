extends Area3D
## Something a player can carry in their one free hand: a loot bag, or (M4) a
## tool. The host decides who carries it (carried_by = peer id, 0 for nobody).
## While carried, every peer draws it on the carrier's back.
##
## Loose, it's physical (#413, Part 2 of docs/superpowers/specs/2026-12-03-ko-ragdoll-design.md):
## - The host gives it an ItemBody (a host-only rigid body). Thrown (launch()),
##   dropped, shoved or knocked, Jolt simulates the body and the item follows
##   it: it flies, tumbles, bounces and comes to rest where physics puts it.
## - The host publishes where it is (net_pos) and how it lies (tumble); clients
##   interpolate the position (NetInterp) and slerp the tumble, so everyone
##   sees it in the same place. Only the meshes tumble: the pick-up sphere and
##   the "$" tag stay upright.
## - A throw that reaches a person bonks them (bonk.gd, #335) and drops.
## - It comes to rest out of reach (a shelf top, a gap): it goes to the nearest
##   walkable point (Reach), so a throw never soft-locks the heist.
## - Landing hard makes a noise by speed and mass (impact_radius), and a thud
##   everyone hears by what it is (impact_kind; Sfx.impact, #444). Shoved
##   along the floor it scrapes (`sliding`, synced; Loops plays the scrape).
## - At its level spot, or put somewhere by a rule (a reset, a lift, the van),
##   its body is parked: frozen, led by the item, until something moves it.
##
## The level (heist.gd) owns the rules: a player carries at most one item
## (carried_item), and pick up / drop / throw / take work on any item.
## Kinds extend this script and override the hooks at the bottom.

## Host: a throw of this just hit `who` (a guard, civilian or player; Bonk
## decided) at `speed` m/s; it weighs `mass` kg; `by` threw it from `from`.
## The hook for knock-downs (#416); Shoves.item_struck relays every item's.
signal struck(who: Node3D, speed: float, mass: float, by: int, from: Vector3)

const NetUtil := preload("res://scripts/net_util.gd")

## The old arc's gravity (m/s²); ItemBody falls at it too (dev runs aim with it).
const GRAVITY := 18.0
const REST_HEIGHT := 0.25  # centre height when lying on a surface
const PICKUP_TIME := 0.35
## A thrown thing faster than this (m/s) can bonk someone.
const BONK_SPEED := 3.0
## Thrown, it counts as in the air at most this long (s), then as landed where it is.
const MAX_FLIGHT := 6.0
## A throw spins it end over end at this rate (rad/s): it tumbles.
const THROW_SPIN := 7.0
## Impact noise: contacts faster than NOISE_SPEED (m/s) make a noise of
## speed × sqrt(mass) × NOISE_K metres, clamped to NOISE_MIN..NOISE_MAX.
const NOISE_SPEED := 3.0
const NOISE_K := 0.6
const NOISE_MIN := 2.0
const NOISE_MAX := 10.0
## How fast a client's tumble catches up with the synced one (1/s).
const SLERP_RATE := 14.0
## Sliding (#444): on the floor and moving along it at least this fast (m/s),
## and up or down no faster than SLIDE_MAX_VY.
const SLIDE_SPEED := 0.7
const SLIDE_MAX_VY := 0.5
## Once sliding it stays so this long (s) after the slide stops: a short bump
## still scrapes audibly (QA).
const SLIDE_HOLD := 0.4
## Just let go of (G, a knock-out): its landing makes no thud for this long
## (ms), the drop already has its sound (bag_dropped).
const DROP_HUSH_MS := 700

var heist   # heist.gd, set by the level builder
var home := Vector3.ZERO

# Synced
var carried_by := 0
## Thrown and not at rest yet. Can't be picked up until it lands.
var flying := false
## Where the host has it (clients interpolate it), and how it lies.
var net_pos := Vector3.ZERO
var tumble := Quaternion.IDENTITY
## Host-decided: being shoved along the floor (the scrape loop, #444).
var sliding := false
## How it stands where the level put it (furniture is turned; Play again turns it back).
var home_tumble := Quaternion.IDENTITY

## Host: its rigid body (null on clients, and for kinds that aren't physical).
var body: ItemBody
## Host: who threw it last (0 = dropped or never thrown).
var thrown_by := 0
## Host: the last player who moved it (threw, carried, shoved, bumped it), for the noise rule.
var last_touch := 0
## Host: this flight already bonked someone (one person per throw).
var _bonked := false
var _flight_t := 0.0  # host: seconds in the air
var _written := Vector3.INF  # host: where the body last put it (anything else moved it by hand)
var _phys_carried := false  # host
var _settle_pending := false  # host: it moved since it last came to rest
var _last_body_pos := Vector3.ZERO  # host: the body last tick (the bonk's swept segment)
var _hush_until_ms := -1  # host: no landing thud before this (just let go of)
var _touched := false  # host: thrown, it has touched something since (a skid scrapes)
var _slide_left := 0.0  # host: seconds `sliding` stays on (SLIDE_HOLD)

var _interp := NetInterp.new()  # clients
var _sync: MultiplayerSynchronizer
var _last_push := Vector3.INF  # clients: the last synced position pushed
var _last_change_ms := -100000.0  # clients: when the synced position last changed
var _shown_tumble := Quaternion.IDENTITY  # every peer: what the meshes show
var _tumble_nodes: Array = []  # [node, its upright transform]
var _tumble_count := -1


func _ready() -> void:
	home = position
	home_tumble = tumble
	net_pos = position
	collision_layer = 4  # "interactables": found by the player's interact ray
	collision_mask = 0
	monitoring = false
	set_meta("interact_id", "item:" + name)

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.4
	shape.shape = sphere
	add_child(shape)
	add_to_group("loose_items")  # Loops: the statue's wobble, the cart's roll, scrapes (#444)

	_build_visual()
	var props: Array[String] = [".:position", ".:carried_by", ".:flying"]
	if physical():
		props = [".:net_pos", ".:tumble", ".:carried_by", ".:flying", ".:sliding"]
	props.append_array(extra_sync())
	_sync = NetUtil.add_sync(self, props, NetUtil.MOVE_EVERY)
	if physical():  # almost never changes: sent only when it does (QA, #444)
		_sync.replication_config.property_set_replication_mode(NodePath(".:sliding"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := _sync
	if physical():
		sync.synchronized.connect(_on_synced)


## Back where the level put it, not carried, not flying.
func reset() -> void:
	thrown_by = 0
	last_touch = 0
	carried_by = 0
	flying = false
	sliding = false
	_slide_left = 0.0
	position = home
	net_pos = home
	tumble = home_tumble
	_phys_carried = false
	_settle_pending = false
	if body != null and is_instance_valid(body):
		body.collision_layer = PhysBody.LAYER
		body.park()
		body.global_transform = Transform3D(Basis(tumble), global_position if is_inside_tree() else position)
		_written = body.global_position


## Host: send it flying from `from` with `velocity`. `by` = the player who
## threw it (Q), 0 when nobody did (a bucking drill, a blast): only a throw
## bonks people (Bonk).
func launch(from: Vector3, velocity: Vector3, by := 0) -> void:
	carried_by = 0
	thrown_by = by
	if by != 0:
		last_touch = by
	_bonked = false
	_flight_t = 0.0
	_touched = false
	var b := _host_body()
	if b == null:
		# Not physical (the Founder's Statue): it just comes down where it is.
		global_position = from
		flying = false
		return
	from = _clear_start(from, velocity)
	global_position = from
	flying = true
	_phys_carried = false
	b.collision_layer = PhysBody.LAYER
	b.global_transform = Transform3D(Basis(tumble), from)
	b.wake()
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO
	b.thrown_by = by
	b.push(velocity * b.mass)
	var flat := Vector3(velocity.x, 0, velocity.z)
	if flat.length() > 0.1:
		b.angular_velocity = Vector3.UP.cross(flat.normalized()) * THROW_SPIN  # end over end, forwards
	_written = from
	_last_body_pos = from
	_settle_pending = true


## Can someone pick this up right now (ignoring who's asking)?
func is_pickable() -> bool:
	return carried_by == 0 and not flying


## Pure: the noise (m) of an impact `speed` m/s hard of something `mass` kg; 0 = none.
static func impact_radius(speed: float, mass: float) -> float:
	if speed < NOISE_SPEED:
		return 0.0
	return clampf(speed * sqrt(maxf(mass, 0.0)) * NOISE_K, NOISE_MIN, NOISE_MAX)


# --- Hooks for each kind -------------------------------------------------------

## The "Hold E — ..." text for picking it up.
func pickup_prompt() -> String:
	return tr("Pick up")


## How long E is held to pick it up (the Founder's Statue takes a real heave).
func pickup_time() -> float:
	return PICKUP_TIME


## How it reads in "Take their ..." prompts.
func describe() -> String:
	return "item"


## Extra synced properties, e.g. [".:secured"].
func extra_sync() -> Array[String]:
	return []


## Add meshes/labels as children.
func _build_visual() -> void:
	pass


## Has a rigid body when loose (false: the old rules, e.g. the Founder's Statue).
func physical() -> bool:
	return true


## Carried on the carrier's back (false: it stays a body, e.g. the rolling gold cart).
func carried_on_back() -> bool:
	return true


## Goes to the nearest walkable point if it comes to rest out of reach (loot, job items, tools).
func needs_reach() -> bool:
	return true


## Walking into it shoves it even at its level spot (furniture); otherwise only once it's loose.
func shove_at_home() -> bool:
	return false


## Which thud it makes landing hard (#444): "soft" (a tool, a cone, anything
## up to ItemBody.MASS_LIGHT), "bag", "wood" (a knocked prop), or "" for none
## (the gold cart, the statue: they have their own sounds).
func impact_kind() -> String:
	return impact_kind_for(self)


## Pure (on a node's tool_id / prop / mass): the default impact_kind.
static func impact_kind_for(it: Node) -> String:
	if it.get("tool_id") != null:
		return "soft"
	if it.get("prop") != null:
		return "wood"
	return "soft" if ItemBody.mass_for(it) <= ItemBody.MASS_LIGHT else "bag"


## Pure: sliding along the floor at velocity `v` with something under it.
static func is_sliding(v: Vector3, touching: bool) -> bool:
	return touching and Vector2(v.x, v.z).length() >= SLIDE_SPEED and absf(v.y) <= SLIDE_MAX_VY


## Its mass (kg) for ItemBody; 0 = by kind (ItemBody.mass_for).
func body_mass() -> float:
	return 0.0


## Its box (m) for ItemBody; ZERO = from the model's bounds.
func body_size() -> Vector3:
	return Vector3.ZERO


## Host: its body was just made (a kind tunes it: the gold cart's axis locks).
func _body_made(_b: ItemBody) -> void:
	pass


## Host: it just came down after a throw (consumables go off here).
func _on_landed() -> void:
	pass


## Host: put it down at `pos` as if a throw just landed there (dev runs, tests).
func _land(pos: Vector3) -> void:
	global_position = pos
	flying = false
	_on_landed()


# --- Host: the body ---------------------------------------------------------------

func _is_host() -> bool:
	return not is_inside_tree() or multiplayer.is_server()


## Host: its body, made the first time it's needed (on clients: none).
func _host_body() -> ItemBody:
	if not physical() or not is_inside_tree() or not multiplayer.is_server():
		return null
	if body == null or not is_instance_valid(body):
		body = ItemBody.make(self)
		body.impact.connect(_on_impact)
		_body_made(body)
		_written = global_position
	return body


## Can a shove move it now? (Shoves, host.)
func shoveable() -> bool:
	if body == null or carried_by != 0 or not is_instance_valid(body):
		return false
	return not body.parked or shove_at_home()


## A throw starting inside a wall (the thrower facing it) starts in front of it instead.
func _clear_start(from: Vector3, velocity: Vector3) -> Vector3:
	var flat := Vector3(velocity.x, 0, velocity.z)
	if flat.length() < 0.01 or not is_inside_tree():
		return from
	var dir := flat.normalized()
	var back := from - dir * 0.6
	var q := PhysicsRayQueryParameters3D.create(back, from, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return from
	return (hit.position as Vector3) - dir * 0.3 + (hit.normal as Vector3) * 0.05


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	var b := _host_body()
	if b == null:
		return
	_host_step(b, delta)
	net_pos = global_position
	# Lying still: its flags (secured, charges) at the state rate, not 30 a second.
	NetUtil.pace(_sync, carried_by != 0 or flying or not b.asleep, NetUtil.STATE_EVERY)


func _host_step(b: ItemBody, delta: float) -> void:
	if carried_by != 0 and carried_on_back():
		if not _phys_carried:
			_phys_carried = true
			b.park()
			b.collision_layer = 0  # on someone's back: it bumps into nothing
			tumble = Quaternion.IDENTITY
			last_touch = carried_by
		sliding = false
		_slide_left = 0.0
		b.global_position = global_position
		_written = global_position
		return
	if _phys_carried:
		# Just let go where a rule put it (G, a knock-out, a disconnect): it settles there.
		_phys_carried = false
		_hush_until_ms = Time.get_ticks_msec() + DROP_HUSH_MS
		b.collision_layer = PhysBody.LAYER
		b.global_transform = Transform3D(Basis.IDENTITY, global_position)
		b.wake()
		_written = global_position
		_last_body_pos = global_position
		_settle_pending = true
		return
	if global_position.distance_squared_to(_written) > 0.000001:
		# Put somewhere by a rule (a reset, a lift, a conveyor, the van): the body follows, parked.
		b.global_transform = Transform3D(Basis(tumble), global_position)
		if not b.parked:
			b.park()
		flying = false
		sliding = false
		_slide_left = 0.0
		_written = global_position
		_settle_pending = false
		return
	if b.freeze:
		sliding = false
		_slide_left = 0.0
		return  # parked or asleep: nothing moves
	var now := b.global_position
	global_position = now
	tumble = b.global_basis.get_rotation_quaternion()
	_written = now
	var v := b.linear_velocity
	var touching := b.get_contact_count() > 0
	if touching:
		_touched = true
	if (not flying or _touched) and impact_kind() != "" and is_sliding(v, touching):
		_slide_left = SLIDE_HOLD
	else:
		_slide_left = maxf(0.0, _slide_left - delta)
	sliding = _slide_left > 0.0
	if v.length() > PhysBody.REST_SPEED:
		_settle_pending = true
	if thrown_by != 0 and not _bonked and v.length() > BONK_SPEED and heist != null \
			and heist.has_method("thrown_hit") and heist.thrown_hit(self, _last_body_pos, now):
		# Bonk (#335): it hit someone on the way. It stops dead on them and drops.
		_bonked = true
		var bonk = heist.get("_bonk")
		var who: Node3D = bonk.get("last_victim") if bonk != null else null
		struck.emit(who, v.length(), b.mass, thrown_by, _last_body_pos)
		var relay := get_tree().get_first_node_in_group("shoves")
		if relay != null and relay.has_signal("item_struck"):
			relay.item_struck.emit(self, who, v.length(), b.mass, thrown_by, _last_body_pos)
		b.linear_velocity = Vector3(0.0, minf(v.y, 0.0), 0.0)
		b.angular_velocity *= 0.3
	_last_body_pos = now
	if flying:
		_flight_t += delta
	var resting := b.at_rest()
	if resting and _settle_pending:
		_settle_pending = false
		_settled(b)
	if flying and (resting or _flight_t >= MAX_FLIGHT):
		flying = false
		_on_landed()


## Host: it came to rest. Out of reach, it goes to the nearest walkable point.
func _settled(b: ItemBody) -> void:
	if not needs_reach() or heist == null or heist.get("level") == null:
		return
	var rest := b.rest_point()
	var to := Reach.target(heist.level, rest)
	if to == rest:
		return
	var at := to + Vector3.UP * REST_HEIGHT
	print("[loose] %s out of reach at (%.1f, %.1f, %.1f): moved to (%.1f, %.1f, %.1f)" % [name, rest.x, rest.y, rest.z, at.x, at.y, at.z])
	tumble = Quaternion.IDENTITY
	global_position = at
	b.global_transform = Transform3D(Basis.IDENTITY, at)
	b.park()
	_written = at
	var vfx = heist.get_node_or_null("Vfx")
	if vfx != null and vfx.has_method("spawn") and multiplayer.has_multiplayer_peer():
		vfx.spawn.rpc("smoke_puff", at, "")


## Host: the body hit something hard: a noise by speed and mass, unless a
## customer moved it last (like their footsteps, nobody's business).
func _on_impact(speed: float, at: Vector3) -> void:
	_thud(speed, at)
	if heist == null or not heist.has_method("make_noise") or body == null:
		return
	if heist.has_method("is_active") and not heist.is_active():
		return
	var r := impact_radius(speed, body.mass)
	if r <= 0.0 or _quiet():
		return
	heist.make_noise(at, r, false)  # walls muffle it


## Host: the thud everyone hears (#444), unless it was just let go of (the
## drop has its own) or it makes none. Soft under NOISE_SPEED.
func _thud(speed: float, at: Vector3) -> void:
	var kind := impact_kind()
	if kind == "" or Time.get_ticks_msec() < _hush_until_ms or not is_inside_tree():
		return
	var sfx := get_tree().get_first_node_in_group("sfx")
	if sfx != null and sfx.has_method("impact"):
		sfx.impact(kind, at, speed < NOISE_SPEED)


func _quiet() -> bool:
	if last_touch == 0 or heist == null or not heist.has_method("get_player"):
		return false
	var p = heist.get_player(last_touch)
	return p != null and heist.has_method("spot_factor") and float(heist.spot_factor(p)) < 1.0


# --- Every peer -----------------------------------------------------------------------

func _on_synced() -> void:
	if multiplayer.is_server():
		return
	var now := float(Time.get_ticks_msec())
	if net_pos != _last_push or now - _last_change_ms < NetInterp.DELAY_MS * 2.0:
		if net_pos != _last_push:
			_last_change_ms = now
		_last_push = net_pos
		_interp.push(now + Network.dev_net_delay_ms, net_pos, 0.0)


func _process(delta: float) -> void:
	if carried_by != 0 and heist != null and carried_on_back():
		var carrier: Node3D = heist.get_player(carried_by)
		if carrier:
			global_position = carrier.global_position + carrier.global_basis.z * 0.45 + Vector3.UP * 1.0
		_show_tumble(Quaternion.IDENTITY)
		return
	if not physical():
		return
	if multiplayer.is_server():
		_show_tumble(tumble)
		return
	# A client: where the host has it, a moment behind (smooth), and how it lies.
	if float(Time.get_ticks_msec()) - _last_change_ms < NetInterp.DELAY_MS * 3.0 + float(Network.dev_net_delay_ms):
		var s := _interp.sample(Time.get_ticks_msec())
		if not s.is_empty():
			global_position = s.pos
	elif _last_push != Vector3.INF and global_position != _last_push:
		global_position = _last_push
	_show_tumble(_shown_tumble.slerp(tumble.normalized(), 1.0 - exp(-SLERP_RATE * delta)))


## How it lies as drawn on this peer (props follow it).
func shown_tumble() -> Quaternion:
	return _shown_tumble


## Turn the meshes (not the pick-up sphere, tags or body) to `q` about its centre.
func _show_tumble(q: Quaternion) -> void:
	if get_child_count() != _tumble_count:
		_collect_tumble_nodes()
	if q.is_equal_approx(_shown_tumble):
		return
	_shown_tumble = q
	var basis := Basis(q)
	for e: Array in _tumble_nodes:
		var n = e[0]
		if is_instance_valid(n):
			(n as Node3D).transform = Transform3D(basis, Vector3.ZERO) * (e[1] as Transform3D)


func _collect_tumble_nodes() -> void:
	var upright := Basis(_shown_tumble).inverse()
	_tumble_nodes.clear()
	for c in get_children():
		if not c is Node3D or c is Label3D or c is CollisionShape3D or c is CollisionObject3D:
			continue
		var n := c as Node3D
		_tumble_nodes.append([n, Transform3D(upright, Vector3.ZERO) * n.transform])
	_tumble_count = get_child_count()
