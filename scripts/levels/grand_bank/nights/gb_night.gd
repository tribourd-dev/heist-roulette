class_name GBNight
extends BankNight
## A bank night on the Grand Bank (stage 6, #356; spec section 6, "Bank
## nights"): BankNight with the Head Office's helpers. The eight are
## GBNightArmouredCar, GBNightFireDrill, GBNightFoundersDay, GBNightNightShift,
## GBNightAudit, GBNightMailDay, GBNightPresidentIn and GBNightPestControl.
## Each reuses people the level already has (the NPC budget: 30), moving them
## rather than adding any.


func gb() -> GrandBankLevel:
	return level as GrandBankLevel


## `n` on duty, or null. Null too with no level: Play again during the ride
## cleans the night up before the target is built (#569).
func guard_named(n: String) -> Node3D:
	if not is_instance_valid(level):
		return null
	for g in level.guards:
		if is_instance_valid(g) and str(g.name) == n:
			return g
	return null


func civilian_named(n: String) -> Node3D:
	if not is_instance_valid(level):
		return null
	for c in level.civilians:
		if is_instance_valid(c) and str(c.name) == n:
			return c
	return null


## Host or build: guard `g` walks `route` (unmirrored) from now on; returns his old one.
func repost(g: Node3D, route: Array, move := false) -> Array[Vector3]:
	var old: Array[Vector3] = []
	old.assign(g.waypoints)
	var pts: Array[Vector3] = []
	for p: Vector3 in route:
		pts.append(m(p))
	g.waypoints = pts
	g._wp = 0
	if move:
		g.position = pts[0]
		g.net_position = pts[0]
		g._home = pts[0]
	return old


## Host: a guard's own route back (as repost() returned it, already mirrored).
func restore(g: Node3D, route: Array[Vector3]) -> void:
	if is_instance_valid(g) and not route.is_empty():
		g.waypoints = route
		g._wp = 0


## Is any free player inside `box` (level space)? Host.
func player_in(box: AABB) -> bool:
	for p in heist().get_free_players():
		if box.has_point(p.global_position + Vector3(0, 0.5, 0)):
			return true
	return false


## An unmirrored box in level space (mirrored with the layout).
func mbox(box: AABB) -> AABB:
	if level.mirrored:
		box.position.x = -(box.position.x + box.size.x)
	return box


## A solid placeholder box under the navmesh region (unmirrored centre).
func solid(n: String, center: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var b := level._box(level._nav, n, center, size, color)
	b.set_meta("no_batch", true)
	return b


## A noise this night covers ({} = none): GrandBankLevel.masks_noise asks.
func masks_noise(_point: Vector3, _radius: float) -> bool:
	return false
