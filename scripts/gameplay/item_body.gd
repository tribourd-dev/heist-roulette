class_name ItemBody
extends PhysBody
## The rigid body behind a loose carryable (Part 2 of the physics spec,
## docs/superpowers/specs/2026-12-03-ko-ragdoll-design.md, #413).
##
## Host-only: the host gives each Carryable one (Carryable._ensure_body) as a
## top-level child, and the item syncs its own transform (net_pos, tumble), so
## this never syncs itself (sync_self = false) and clients never have one.
##
## Who leads (Carryable._host_step):
## - Parked (at its level spot, or placed there by a rule: a lift, a conveyor,
##   the van): frozen static, it follows the item and isn't simulated, so
##   shelves and racks don't need exact collision and a bag put under the floor
##   stays there.
## - Awake (thrown, dropped, shoved, knocked): Jolt simulates it and the item
##   follows it. Once it's been at rest a while it freezes again (PhysBody).
## - Carried: parked, with no collision (on the carrier's back).
##
## Its mass and box come from the item's kind (mass_for, shape_for).

## The old hand-rolled arc fell at 18 m/s²: thrown things keep that arc
## (THROW_SPEED and THROW_LIFT were tuned for it).
const ITEM_GRAVITY := 18.0
const FALLBACK_SIZE := Vector3(0.5, 0.35, 0.35)
const MIN_SIDE := 0.12
const MAX_SIDE := 1.6

## Masses (kg) by kind (the plan's table).
const MASS_BAG := 6.0
const MASS_LIGHT := 3.0
const MASS_TOOL := 2.0
const MASS_PROP := 4.0
const MASS_CART := 60.0
## Moving faster than this (m/s) into a frozen loose thing (a chair at rest, a
## cone) knocks it: frozen bodies are static and wouldn't feel the hit.
const KNOCK_SPEED := 1.5

## Its Carryable.
var item: Area3D
## Frozen and led by the item (see above).
var parked := true
## Half its widest flat side (m): how close a player's capsule comes before shoving it.
var flat_radius := 0.25


func _init() -> void:
	super._init()
	sync_self = false
	gravity_scale = ITEM_GRAVITY / float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var mat := PhysicsMaterial.new()
	mat.friction = 0.8
	mat.bounce = 0.1
	physics_material_override = mat
	# Boxes stop by friction; the rolling resistance (made for a body's capsule)
	# would also damp a toppling bin's spin and stand it back up.
	settle_drag = 0.0
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true


## Host: a body for `it`, added as its top-level child, parked where it is.
static func make(it: Area3D) -> ItemBody:
	var b := ItemBody.new()
	b.name = "Body"
	b.item = it
	b.heist = it.get("heist")
	b.mass = mass_for(it)
	b.top_level = true
	var bounds := bounds_for(it)
	var shape := CollisionShape3D.new()
	shape.shape = shape_for(it)
	var size: Vector3 = (shape.shape as BoxShape3D).size
	b.flat_radius = maxf(size.x, size.z) / 2.0
	shape.position = bounds.get_center() if bounds.size != Vector3.ZERO else Vector3.ZERO
	b.add_child(shape)
	it.add_child(b)
	var q = it.get("tumble")
	var lie := Basis(q) if q is Quaternion else Basis.IDENTITY  # turned furniture stands turned
	b.global_transform = Transform3D(lie, it.global_position) if it.is_inside_tree() \
			else Transform3D(lie, it.position)
	b.home = b.global_position
	b.park()
	return b


## The mass (kg) of `it`, by its kind: the item may say (body_mass), else bags,
## light bags and tools by the plan's table.
static func mass_for(it: Node) -> float:
	if it == null:
		return MASS_BAG
	if it.has_method("body_mass"):
		var m: float = it.body_mass()
		if m > 0.0:
			return m
	if it.get("tool_id") != null:
		return MASS_TOOL
	if it.get("prop") != null:
		return MASS_PROP
	if it.get("light") == true or it.get("kind") == "drawer":
		return MASS_LIGHT
	return MASS_BAG


## Its box in the item's own space: the item may say (body_size), else the
## bounds of its meshes, else FALLBACK_SIZE (centred on the item).
static func bounds_for(it: Node) -> AABB:
	if it == null or not it is Node3D:
		return AABB(-FALLBACK_SIZE / 2.0, FALLBACK_SIZE)
	if it.has_method("body_size"):
		var s: Vector3 = it.body_size()
		if s != Vector3.ZERO:
			return AABB(-s / 2.0, s)
	var box := ItemModels.bounds(it as Node3D)
	if box.size == Vector3.ZERO:
		return AABB(-FALLBACK_SIZE / 2.0, FALLBACK_SIZE)
	return box


static func shape_for(it: Node) -> Shape3D:
	var box := BoxShape3D.new()
	var s := bounds_for(it).size
	box.size = Vector3(clampf(s.x, MIN_SIDE, MAX_SIDE), clampf(s.y, MIN_SIDE, MAX_SIDE), clampf(s.z, MIN_SIDE, MAX_SIDE))
	return box


## Host: frozen in place and led by the item.
func park() -> void:
	parked = true
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	asleep = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_still_t = 0.0
	restart_jitter_watch()


## Host: back to the simulation (no push).
func wake() -> void:
	parked = false
	asleep = false
	freeze = false
	sleeping = false
	_still_t = 0.0
	restart_jitter_watch()  # not still from the first tick on what it had when it froze (#866 review)


func push(impulse: Vector3) -> void:
	if not impulse.is_finite():
		return
	parked = false
	super.push(impulse)


## Frozen (parked, or asleep after resting): the item leads.
func is_frozen() -> bool:
	return freeze


func _physics_process(delta: float) -> void:
	if parked:
		return  # led by the item: no bounds return, no rest timer
	super._physics_process(delta)
	if not freeze and linear_velocity.length_squared() > KNOCK_SPEED * KNOCK_SPEED:
		_knock_frozen()


## Host: a frozen loose thing this one runs into gets knocked along.
func _knock_frozen() -> void:
	for c in get_colliding_bodies():
		var other := c as ItemBody
		if other == null or not other.freeze or other.item == null or not is_instance_valid(other.item):
			continue
		if not other.item.has_method("shoveable") or not other.item.shoveable():
			continue
		var share := clampf(mass / maxf(other.mass, 0.1), 0.2, 1.0) * 0.6
		other.push(linear_velocity * share * other.mass)
		if item != null and "last_touch" in item and "last_touch" in other.item:
			other.item.last_touch = item.last_touch
