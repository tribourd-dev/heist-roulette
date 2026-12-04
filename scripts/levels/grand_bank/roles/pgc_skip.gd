class_name GBPgcSkip
extends RefCounted
## PGC, Pigeon Court's bag drop (vault routes #496; spec section 3c): a loot
## route out from storeys 1 and 2. A bag thrown or dropped down the court from
## the balconies is caught before it hits the court floor (an old coal chute
## under the court, the story goes) and comes to rest in a skip in the lane, 4 m
## from the van's back door: no thump on the court floor, nothing for a guard to
## hear. (A hard throw across the 4 m well still hits the far wall on its way down;
## letting go over the parapet is the quiet way.)
## A bag dropped straight into the skip from the street lands softly too (it's
## full of old curtains). From the skip it's a short carry to the van.
##
## Misses: a bag that lands on a balcony, or rolls in the court at walking pace
## (a player standing in the court putting it down), is left alone; the
## court's floor and both balconies are on the navmesh, and Carryable's own
## Reach rule moves anything that comes to rest out of reach.
##
## Host-authoritative: the chute watches the heist's bags on the host and puts
## a caught bag in the skip by a rule (Carryable parks its body there and syncs
## its place). Every point here is unmirrored (Level._m mirrors).

## The skip's centre on the lane's ground, about 4 m from the van's back door.
const SKIP := Vector3(-3.6, 0.0, 6.4)
## Its inside (the plan's AABB): 2 m along the lane, 1 m deep, 1.2 m across.
const SKIP_SIZE := Vector3(2.0, 1.0, 1.2)
const WALL := 0.08
const FLOOR := 0.1
## The open well of the court under the balconies (unmirrored x, z; storey 0).
const COURT := Rect2(-18.0, -24.0, 4.0, 6.0)
## A falling bag below this height in the court is caught (the storey-1 balcony is at 3.7).
const CATCH_TOP := 2.4
## Only bags falling faster than this (m/s) are caught: a bag put down in the
## court by someone standing there stays where it is.
const FALL_SPEED := 3.0
## Where bags lie in the skip, in turn (offsets from SKIP, on its floor).
const SLOTS: Array[Vector3] = [Vector3(-0.55, 0, -0.25), Vector3(0.0, 0, -0.25), Vector3(0.55, 0, -0.25),
	Vector3(-0.55, 0, 0.25), Vector3(0.0, 0, 0.25), Vector3(0.55, 0, 0.25)]
## A bag's centre over a surface it lies on (carryable.gd's REST_HEIGHT).
const REST_HEIGHT := 0.25
const C_SKIP := Color(0.85, 0.62, 0.1)
const C_INSIDE := Color(0.3, 0.26, 0.22)


static func build(lvl: GrandBankLevel) -> void:
	var half := SKIP_SIZE / 2.0
	var h := SKIP_SIZE.y
	lvl._box(lvl, "PgcSkipFloor", SKIP + Vector3(0, FLOOR / 2.0, 0), Vector3(SKIP_SIZE.x, FLOOR, SKIP_SIZE.z), C_INSIDE)
	for s in [-1.0, 1.0]:
		lvl._box(lvl, "PgcSkipEnd", SKIP + Vector3(s * (half.x + WALL / 2.0), h / 2.0, 0),
			Vector3(WALL, h, SKIP_SIZE.z + WALL * 2.0), C_SKIP)
		lvl._box(lvl, "PgcSkipSide", SKIP + Vector3(0, h / 2.0, s * (half.z + WALL / 2.0)),
			Vector3(SKIP_SIZE.x, h, WALL), C_SKIP)
	var chute := Chute.new()
	chute.name = "PgcChute"
	chute.lvl = lvl
	lvl.add_child(chute, true)


## The skip's inside as an AABB in this layout (for the tests and the chute).
static func skip_box(lvl: Level) -> AABB:
	var c := lvl._m(SKIP)
	return AABB(c - Vector3(SKIP_SIZE.x / 2.0, 0.0, SKIP_SIZE.z / 2.0), SKIP_SIZE)


## Pure: is a loose bag at `p` (unmirrored) falling at `vy` m/s one the chute catches?
static func catches(p: Vector3, vy: float) -> bool:
	return COURT.has_point(Vector2(p.x, p.z)) and p.y < CATCH_TOP and vy < -FALL_SPEED


## Pure: is a loose bag at `p` (unmirrored) falling at `vy` m/s dropping into the skip?
static func drops_in_skip(p: Vector3, vy: float) -> bool:
	var inside := AABB(SKIP - Vector3(SKIP_SIZE.x / 2.0, 0.0, SKIP_SIZE.z / 2.0), SKIP_SIZE + Vector3(0, 0.6, 0))
	return inside.has_point(p) and vy < -FALL_SPEED * 0.5


## The host's watch over the heist's loose bags.
class Chute extends Node:
	var lvl: GrandBankLevel
	var _n := 0

	func _physics_process(_delta: float) -> void:
		if not multiplayer.is_server() or lvl == null or lvl.heist == null:
			return
		for bag in lvl.heist.get_bags():
			if not is_instance_valid(bag) or bag.carried_by != 0 or bag.body == null or bag.body.parked:
				continue
			var p := lvl._m(bag.global_position)  # unmirrored (the flip is its own inverse)
			var vy: float = bag.body.linear_velocity.y
			if GBPgcSkip.catches(p, vy) or GBPgcSkip.drops_in_skip(p, vy):
				put_in_skip(bag)

	## Host: `bag` comes to rest in the skip, quietly (a rule puts it there:
	## its body is parked, so it never lands with a thump).
	func put_in_skip(bag) -> void:
		var at := lvl._m(GBPgcSkip.SKIP + GBPgcSkip.SLOTS[_n % GBPgcSkip.SLOTS.size()]
			+ Vector3(0, GBPgcSkip.FLOOR + GBPgcSkip.REST_HEIGHT, 0))
		_n += 1
		bag.tumble = Quaternion.IDENTITY
		bag.global_position = at
		bag.flying = false
		print("[pgc] %s down Pigeon Court: in the skip at (%.1f, %.1f, %.1f)" % [bag.name, at.x, at.y, at.z])
