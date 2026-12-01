class_name ApproachCheck
extends RefCounted
## Proves a level's ways in (#259, Level.approaches()): every leg of an
## approach's path is a straight line a player's capsule can sweep along
## (crouched in vents) without hitting the world, once the approach's gates are
## open. Players move by physics, not the navmesh (guards can't use vents,
## drops or skylights at all), so this is a physics check.
##
## Used by tests/unit/test_map_approaches.gd and --dev-route-run. The caller
## opens the gates (open_gates) and waits a physics frame before checking.

## Just under the player's 0.4: a gap the sweep passes, the player passes.
const RADIUS := 0.38
## Floor must be this close under every sample along a leg (not on a "drop" leg).
const FLOOR_GAP := 0.35
const FLOOR_STEP := 0.5
const STAND := 1.7
const CROUCH := 0.95
## Sweep this high off the floor, so the floor itself isn't a hit (less when
## crouched: 0.05 + 0.95 = 1.0, a crouched player's height, under a 1.05 m duct lid).
const LIFT := 0.12
const CROUCH_LIFT := 0.05


## The point of path item `item` ([Vector3, "crouch"] or Vector3), unmirrored.
static func point_of(item) -> Vector3:
	return item[0] if item is Array else item


static func is_crouch(item) -> bool:
	return item is Array and item.size() > 1 and item[1] == "crouch"


## A point you reach by stepping into air (over a skylight, then down through it):
## the leg to it needs clearance, not floor.
static func is_drop(item) -> bool:
	return item is Array and item.size() > 1 and item[1] == "drop"


## A point on a ladder (the Grand Bank's shafts and roof ladders, Ladder): the
## leg to it climbs, so it needs clearance, not floor, like a drop.
static func is_climb(item) -> bool:
	return item is Array and item.size() > 1 and item[1] == "climb"


## Open `approach`'s gates (or close them again), as the heist would.
static func open_gates(level: Level, approach: Dictionary, now_open := true) -> Array[String]:
	var missing: Array[String] = []
	# `layers` (the Grand Bank, stage 2): the vault's layers every way in passes.
	for id: String in approach.get("gates", []) + approach.get("layers", []):
		var o = level.obstacles.get(id)
		if o == null:
			missing.append(id)
			continue
		if o.get("open") != null:
			o.open = now_open
		# The vault and office doors are heist.gd's (vault_open, office_door_open),
		# which sets their collision every frame.
		var flag := id + "_open"
		if level.heist != null and level.heist.get(flag) != null:
			level.heist.set(flag, now_open)
		o.collision_layer = 0 if now_open else 1
	return missing


## Index of the first leg that's blocked (leg i runs from point i-1 to point i),
## or -1 when the whole path is clear. Gates must already be open.
static func blocked_leg(level: Level, approach: Dictionary) -> int:
	var path: Array = approach.get("path", [])
	var space := level.get_world_3d().direct_space_state
	for i in range(1, path.size()):
		var crouch := is_crouch(path[i - 1]) or is_crouch(path[i])
		var a := level._m(point_of(path[i - 1]))
		var b := level._m(point_of(path[i]))
		if not leg_clear(space, a, b, crouch):
			return i
		if not is_drop(path[i]) and not is_climb(path[i]) and not leg_floored(space, a, b):
			return i
	return -1


## Is there floor (or a ramp) under the whole leg from `a` to `b`? Sampled.
static func leg_floored(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / FLOOR_STEP))
	for k in steps + 1:
		var p := a.lerp(b, float(k) / steps)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.4, 0), p - Vector3(0, FLOOR_GAP, 0), 1)
		if space.intersect_ray(q).is_empty():
			return false
	return true


## Can a capsule (crouched or standing) sweep from floor point `a` to `b`?
static func leg_clear(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, crouch: bool) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS
	shape.height = CROUCH if crouch else STAND
	var lift := Vector3(0, shape.height / 2.0 + (CROUCH_LIFT if crouch else LIFT), 0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	q.transform = Transform3D(Basis.IDENTITY, a + lift)
	if not space.intersect_shape(q, 1).is_empty():
		return false  # starts inside something
	q.motion = b - a
	var hit := space.cast_motion(q)
	return hit.size() == 2 and hit[0] >= 0.999
