class_name Storey
extends RefCounted
## Storeys (big maps revision 2, #259): storey k has its floor at k × HEIGHT
## (0 = street level, negative = basements). Gameplay that used flat (x, z)
## distances asks these instead, so a guard upstairs can't catch, see or hear
## someone a floor below as if they stood side by side.

## Floor to floor: a 3.5 m wall plus a 0.2 m slab.
const HEIGHT := 3.7
## Two points this close in height are on the same floor (stairs and jumps
## included; a storey apart is 3.7 m).
const SAME_FLOOR := 1.8
## A sight cone's vertical limit: nobody sees straight up or down an atrium.
const MAX_LOOK_DEG := 50.0
## Noise reaching another floor carries this fraction of its radius, measured
## on the flat (so a door slammed a floor down is heard nearby, not across the map).
const THROUGH_FLOOR := 0.5


## The floor height of storey `k`. Pure.
static func y(k: int) -> float:
	return k * HEIGHT


## The storey a height is on. Pure.
static func of(height: float) -> int:
	return roundi(height / HEIGHT)


## On the same floor (within SAME_FLOOR in height)? Pure.
static func same(a: Vector3, b: Vector3) -> bool:
	return absf(a.y - b.y) < SAME_FLOOR


## Within `r` on the flat AND on the same floor: the old flat range checks. Pure.
static func near(a: Vector3, b: Vector3, r: float) -> bool:
	return same(a, b) and Vector2(a.x - b.x, a.z - b.z).length() <= r


## Is `to` within the vertical limit of a look from `from`? Only between floors:
## on your own floor (someone crouched at your feet) it's always in view. Pure.
static func in_vertical_view(from: Vector3, to: Vector3) -> bool:
	var d := to - from
	if absf(d.y) < SAME_FLOOR:
		return true
	var flat := Vector2(d.x, d.z).length()
	return rad_to_deg(atan2(absf(d.y), maxf(flat, 0.001))) <= MAX_LOOK_DEG


## Is `pos` (feet) inside `area` (a floor box, x/z) on that area's floor? A
## tall box (a restricted wing spanning storeys) uses its own height range. Pure.
static func in_area(area: AABB, pos: Vector3) -> bool:
	if area.size == Vector3.ZERO:
		return false
	if pos.x < area.position.x or pos.x > area.end.x or pos.z < area.position.z or pos.z > area.end.z:
		return false
	if area.size.y > 1.0:
		return pos.y >= area.position.y - 0.5 and pos.y <= area.end.y + 0.5
	return absf(pos.y - area.position.y) < SAME_FLOOR


## A noise's radius as heard at `listener`: full on its floor, muffled across floors. Pure.
static func heard_radius(source: Vector3, listener: Vector3, radius: float) -> float:
	return radius if same(source, listener) else radius * THROUGH_FLOOR


## Does `listener` hear a noise of `radius` at `source`? On its floor: within
## the radius. Another floor: within THROUGH_FLOOR of it on the flat. Pure.
static func hears(source: Vector3, listener: Vector3, radius: float) -> bool:
	if same(source, listener):
		return source.distance_to(listener) <= radius
	return Vector2(source.x - listener.x, source.z - listener.z).length() <= radius * THROUGH_FLOOR


## The floor an authored area box stands on. Tall boxes follow the levels'
## convention (from 1 m under the floor up); flat ones are their own height. Pure.
static func floor_of(area: AABB) -> float:
	if area.size.y > 1.0:
		return y(of(area.get_center().y - 1.0))
	return area.position.y


## NPCs (CharacterBody3D) who aren't walking (dragged, escorted, out cold) still
## settle onto the floor below them: a short move down that stops at the floor.
static func settle(body: CharacterBody3D, delta: float) -> void:
	if body.is_inside_tree() and body.can_process() and not body.is_on_floor():
		body.move_and_collide(Vector3(0, -8.0 * maxf(delta, 0.0), 0))
