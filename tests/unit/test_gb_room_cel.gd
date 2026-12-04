extends GutTest
## The cafe cellar's barrel ramp (#500, vault routes plan "routes and tools",
## Task 5): a crouch-only crawl from the cellar's west wall down to the old
## tunnel, a quiet way into B2 that skips layers 1 and 2. It's walkable by a
## crouched player capsule on seeds 0, 1 (mirrored), 2 and 7; a standing one
## and the gold cart don't fit; every existing way in stays clear.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _build(layout_seed: int) -> GrandBankLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("grand_bank")
	return h.level as GrandBankLevel


func _free(lvl: Level) -> void:
	lvl.heist.get_parent().remove_child(lvl.heist)
	lvl.heist.free()
	await wait_physics_frames(2)


func _ramp_route() -> Dictionary:
	for r in GBRoutes.layer_routes():
		if r.id == "barrel_ramp":
			return r
	return {}


func test_ramp_is_a_layer_two_skip() -> void:
	var r := _ramp_route()
	assert_false(r.is_empty(), "layer_routes() has the barrel ramp")
	assert_eq(r.get("layer"), 2, "it answers layer 2 (the day gate) by skipping it")
	assert_eq(r.get("answer"), "physical")
	assert_true("barrel_hatch" in r.get("gates", []), "the hatch at its mouth is its gate")
	assert_true(GrandBankRooms.contains("CEL", -1, ApproachCheck.point_of(r.path[0])), "it starts in the cafe cellar")
	var crawl := 0.0
	var path: Array = r.path
	for i in range(1, path.size()):
		if ApproachCheck.is_crouch(path[i - 1]) and ApproachCheck.is_crouch(path[i]):
			crawl += ApproachCheck.point_of(path[i - 1]).distance_to(ApproachCheck.point_of(path[i]))
	assert_between(crawl, 12.0, 20.0, "spec: a crawl of about 14 m (%.1f m)" % crawl)
	var link := {}
	for l: Dictionary in GrandBankRooms.LINKS:
		if l.id == "barrel_ramp":
			link = l
	assert_eq(link.get("kind"), "crawl", "a crawl link joins the cellar (B1) and the tunnel (B2)")
	assert_eq(GrandBankRooms.room_at(-1, link.a[1], link.a[2]), "CEL")
	assert_eq(GrandBankRooms.room_at(-2, link.b[1], link.b[2]), "TUN")


func test_ramp_is_gentle() -> void:
	assert_lte(Level.stairs_deg(GBCelRamp.LOW, GBCelRamp.HIGH), 25.0, "a crawl you can shuffle up on all fours")


func _check_walkable(layout_seed: int) -> void:
	var lvl := _build(layout_seed)
	await wait_physics_frames(2)
	var r := _ramp_route()
	var missing := ApproachCheck.open_gates(lvl, r, true)
	assert_eq(missing, [] as Array[String], "seed %d: the ramp's gates exist" % layout_seed)
	await wait_physics_frames(2)
	var leg := ApproachCheck.blocked_leg(lvl, r)
	var at := "" if leg < 0 else " (blocked from %s to %s)" % [ApproachCheck.point_of(r.path[leg - 1]), ApproachCheck.point_of(r.path[leg])]
	assert_eq(leg, -1, "seed %d: cellar -> crawl -> tunnel -> lower lobby is walkable%s" % [layout_seed, at])
	ApproachCheck.open_gates(lvl, r, false)
	await wait_physics_frames(2)
	assert_gt(ApproachCheck.blocked_leg(lvl, r), 0, "seed %d: shut, the hatch blocks it" % layout_seed)
	await _free(lvl)


func test_crawl_walkable() -> void:
	for s in [0, 1, 2, 7]:
		await _check_walkable(s)


func test_crouch_only() -> void:
	var lvl := _build(0)
	await wait_physics_frames(2)
	ApproachCheck.open_gates(lvl, _ramp_route(), true)
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	var a := lvl._m(GBCelRamp.HIGH)
	var b := lvl._m(GBCelRamp.LOW)
	assert_true(ApproachCheck.leg_clear(space, a, b, true), "crouched: down the ramp")
	assert_false(ApproachCheck.leg_clear(space, a, b, false), "standing: the lid stops you")
	var mouth_in := lvl._m(GBCelRamp.MOUTH + Vector3(1.0, 0, 0))
	var mouth_out := lvl._m(GBCelRamp.MOUTH + Vector3(-1.0, 0, 0))
	assert_false(ApproachCheck.leg_clear(space, mouth_in, mouth_out, false), "standing: no walking into the mouth")
	# The rooms' walls close over each mouth (a crawl's gap, not a door).
	for m: Vector3 in [GBCelRamp.MOUTH, GBCelRamp.FOOT]:
		var q := PhysicsRayQueryParameters3D.create(lvl._m(m + Vector3(1.5, 1.5, 0)), lvl._m(m + Vector3(-0.5, 1.5, 0)), 1)
		var hit := space.intersect_ray(q)
		assert_false(hit.is_empty(), "a wall over the gap at %s" % m)
		if not hit.is_empty():
			assert_almost_eq(lvl._m(hit.position).x, m.x + Level.WALL_T / 2.0, 0.1, "in the room's own wall at %s" % m)
	await _free(lvl)


func test_no_cart() -> void:
	# The gold cart (a HandTruck: 0.7 x 1.3 x 0.6) doesn't fit the crawl from
	# either end; its pusher would have to crouch, and a crouching pusher lets go.
	var lvl := _build(0)
	await wait_physics_frames(2)
	ApproachCheck.open_gates(lvl, _ramp_route(), true)
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.7, 1.3, 0.6)
	for pair: Array in [[GBCelRamp.MOUTH + Vector3(1.0, 0, 0), GBCelRamp.MOUTH + Vector3(-1.2, 0, 0)],
			[GBCelRamp.FOOT + Vector3(1.5, 0, 0), GBCelRamp.FOOT + Vector3(-1.2, 0, 0)]]:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.collision_mask = 1
		q.transform = Transform3D(Basis.IDENTITY, lvl._m(pair[0]) + Vector3(0, 0.7, 0))
		q.motion = lvl._m(pair[1]) - lvl._m(pair[0])
		var hit := space.cast_motion(q)
		assert_lt(hit[0], 0.999, "the cart is stopped at %s" % pair[0])
	await _free(lvl)


func test_existing_routes_still_clear() -> void:
	# Seed 0 and 1 are test_grand_bank_routes'; seed 7 is a mirrored variant layout.
	var lvl := _build(7)
	await wait_physics_frames(2)
	for a in lvl.approaches():
		ApproachCheck.open_gates(lvl, a, true)
		await wait_physics_frames(1)
		var leg := ApproachCheck.blocked_leg(lvl, a)
		assert_eq(leg, -1, "seed 7: %s still walkable" % a.id)
		ApproachCheck.open_gates(lvl, a, false)
		await wait_physics_frames(1)
	await _free(lvl)


func test_each_end_sees_the_other() -> void:
	# District culling (GBDistricts): crawling down from the cellar, the tunnel
	# at the foot is drawn; climbing up from the tunnel, the cellar is.
	assert_true(GBDistricts.visible_from("-1:D3").has("-2:D13"), "the cellar sees the tunnel")
	assert_true(GBDistricts.visible_from("-2:D13").has("-1:D3"), "the tunnel sees the cellar")
