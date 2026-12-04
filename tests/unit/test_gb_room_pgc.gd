extends "res://tests/unit/gb_room_case.gd"
## PGC, Pigeon Court's bag drop (#496): bags thrown down the court from the
## storey-1 and storey-2 balconies come to rest in the lane's skip, quietly; the
## skip is by the van; a missed throw lands somewhere a player can reach.

## Where a throw leaves the hand (heist.gd: the head, 1.6 m up, and 0.6 m ahead)
## of someone at the storey-1 balcony's parapet (1.2 m high, at x -18.06)...
const BALCONY_1 := Vector3(-18.9, 3.7 + 1.6, -21.0)
## ...and at the storey-2 ledge over the court (no parapet there).
const BALCONY_2 := Vector3(-20.2, 7.4 + 1.6, -21.0)

## Leaning over the storey-1 parapet and letting go.
const DROP_1 := Vector3(-17.8, 3.7 + 1.4, -21.0)

var noises: Array = []


func before_each() -> void:
	super()
	noises.clear()
	if not heist.noise_made.is_connected(_on_noise):
		heist.noise_made.connect(_on_noise)


func _on_noise(point: Vector3, radius: float, _through: bool) -> void:
	noises.append([point, radius])


func _bag() -> Node3D:
	for b in heist.get_bags():
		if b.carried_by == 0:
			return b
	return null


## Throw `bag` from `from` (unmirrored) with `v` and wait until it lies still (or 4 s).
func _throw(bag: Node3D, from: Vector3, v: Vector3) -> void:
	bag.launch(lvl._m(from), Vector3(-v.x, v.y, v.z) if lvl.mirrored else v, id())
	for i in 240:
		await wait_physics_frames(1)
		if not bag.flying and bag.body != null and (bag.body.parked or bag.body.at_rest()):
			break


func test_bag_lands_in_skip() -> void:
	for from in [BALCONY_1, BALCONY_2]:
		var bag := _bag()
		assert_not_null(bag, "a loose bag to throw")
		await _throw(bag, from, Vector3(HeistScript.THROW_SPEED, HeistScript.THROW_LIFT, 0.0))  # a real throw, out over the well
		var box := GBPgcSkip.skip_box(lvl)
		assert_true(box.grow(0.01).has_point(bag.global_position), "%s: in the skip, at %s" % [from, bag.global_position])
		bag.reset()


func test_soft_landing() -> void:
	# Let go over the parapet (a hard throw across the 4 m well thumps the far
	# wall on its way down: that's the court's wall, not the skip).
	var bag := _bag()
	await _throw(bag, DROP_1, Vector3(1.0, 0.0, 0.0))
	assert_true(GBPgcSkip.skip_box(lvl).grow(0.01).has_point(bag.global_position))
	assert_eq(noises.size(), 0, "no thump in the court or the skip: %s" % [noises])
	# Straight into the skip from the street: soft too.
	noises.clear()
	var into := GBPgcSkip.SKIP + Vector3(0, 2.5, 0)
	await _throw(bag, into, Vector3(0, -1.0, 0))
	assert_true(GBPgcSkip.skip_box(lvl).grow(0.01).has_point(bag.global_position))
	assert_eq(noises.size(), 0, "a bag dropped into the skip is quiet")
	bag.reset()


func test_skip_near_van() -> void:
	assert_lt(GBPgcSkip.SKIP.distance_to(GBWaysIn.VAN), 4.5)
	var c := GBPgcSkip.skip_box(lvl).get_center()
	# The spec's "half secured" (a short carry to the van) against the issue's
	# 4.5 m from the van's spot: the carry is what's left between them.
	var zone: AABB = HeistScript.VAN_ZONE
	gut.p("skip centre to the green zone: %.2f m" % Vector2(c.x, c.z).distance_to(Vector2(clampf(c.x, zone.position.x, zone.end.x), clampf(c.z, zone.position.z, zone.end.z))))
	assert_false(zone.intersects(GBPgcSkip.skip_box(lvl)), "the skip isn't in the green zone")
	assert_lt(Vector2(c.x, c.z).distance_to(Vector2(lvl._m(GBWaysIn.VAN).x, lvl._m(GBWaysIn.VAN).z)), 4.5)


func test_missed_item_reachable() -> void:
	# Thrown along the balcony instead of over the well: it lands on the balcony.
	var bag := _bag()
	await _throw(bag, BALCONY_1, Vector3(0.0, HeistScript.THROW_LIFT, HeistScript.THROW_SPEED * 0.5))
	assert_false(GBPgcSkip.skip_box(lvl).grow(0.01).has_point(bag.global_position), "a miss isn't in the skip")
	var rest: Vector3 = bag.global_position - Vector3(0, 0.25, 0)
	assert_eq(Reach.target(lvl, rest), rest, "it lies where a player can reach it: %s" % rest)
	bag.reset()


func test_a_bag_put_down_in_the_court_stays_there() -> void:
	assert_false(GBPgcSkip.catches(Vector3(-16, 0.3, -21), -0.5, 5.3), "walking pace: not the chute's")
	assert_true(GBPgcSkip.catches(Vector3(-16, 1.5, -21), -8.0, 5.3), "falling from a balcony: caught")
	assert_false(GBPgcSkip.catches(Vector3(-16, 3.0, -21), -8.0, 5.3), "still above the catch")
	assert_false(GBPgcSkip.catches(Vector3(-10, 1.0, -21), -8.0, 5.3), "outside the court")
	assert_false(GBPgcSkip.catches(Vector3(-16, 1.0, -21), -8.0, 1.6), "thrown in from the ground floor: not caught")


func test_a_throw_from_the_ground_floor_isnt_a_shortcut() -> void:
	# Through the loans hall's door into the court, and from the court floor itself.
	for from in [Vector3(-19.4, 1.6, -21.0), Vector3(-17.5, 1.6, -21.0)]:
		var bag := _bag()
		await _throw(bag, from, Vector3(HeistScript.THROW_SPEED, HeistScript.THROW_LIFT, 0.0))
		assert_false(GBPgcSkip.skip_box(lvl).grow(0.01).has_point(bag.global_position), "%s: it stays in the court" % from)
		bag.reset()


func test_bags_in_the_skip_dont_share_a_slot_and_can_be_picked_up() -> void:
	var bags: Array = []
	for b in heist.get_bags():
		if b.carried_by == 0 and b.physical() and bags.size() < 8:
			bags.append(b)
	for b in bags:
		await _throw(b, DROP_1, Vector3(1.0, 0.0, 0.0))
	for i in bags.size():
		assert_true((GBPgcSkip.skip_box(lvl).grow(0.01).expand(GBPgcSkip.skip_box(lvl).get_center() + Vector3(0, 2.0, 0))).has_point(bags[i].global_position), "%d in the skip" % i)
		assert_true(bags[i].is_pickable(), "%d can be picked up" % i)
		for j in range(i + 1, bags.size()):
			assert_gt(bags[i].global_position.distance_to(bags[j].global_position), 0.3, "%d and %d apart" % [i, j])
	for b in bags:
		b.reset()


func test_not_before_the_heist() -> void:
	heist.reset_state()  # staging
	var bag := _bag()
	await _throw(bag, DROP_1, Vector3(1.0, 0.0, 0.0))
	assert_false(GBPgcSkip.skip_box(lvl).grow(0.01).has_point(bag.global_position), "the chute works during the heist")
	bag.reset()


func test_mirrored_placement() -> void:
	# A world of its own: two Grand Banks on one navigation map overlap (edge errors).
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.world_3d = World3D.new()
	add_child_autofree(vp)
	var h: Node = HeistScript.new()
	h.layout_seed = 1
	vp.add_child(h)
	h.players_root = Node3D.new()
	vp.add_child(h.players_root)
	h._swap_level("grand_bank")
	var m: GrandBankLevel = h.level
	assert_true(m.mirrored)
	for n in h.get_guards() + h.get_civilians():
		n.process_mode = Node.PROCESS_MODE_DISABLED
	var floor_node := m.get_node_or_null("PgcSkipFloor") as Node3D
	assert_not_null(floor_node, "the skip is built")
	if floor_node != null:
		assert_almost_eq(floor_node.global_position.x, -GBPgcSkip.SKIP.x, 0.01, "the skip is on the mirrored lane")
	assert_almost_eq(GBPgcSkip.skip_box(m).get_center().x, -GBPgcSkip.SKIP.x, 0.01)
	assert_not_null(m.get_node_or_null("PgcChute"), "the chute watches the mirrored court")
	# And it catches there: a drop over the mirrored parapet lands in the mirrored skip.
	h.start_heist()
	var bag: Node3D = null
	for b in h.get_bags():
		if b.carried_by == 0 and b.physical():
			bag = b
			break
	assert_not_null(bag)
	if bag == null:
		return
	bag.launch(m._m(DROP_1), Vector3(-1.0, 0.0, 0.0), 0)
	for i in 240:
		await wait_physics_frames(1)
		if not bag.flying and bag.body != null and (bag.body.parked or bag.body.at_rest()):
			break
	assert_true(GBPgcSkip.skip_box(m).grow(0.01).has_point(bag.global_position), "mirrored: in the skip at %s" % bag.global_position)
