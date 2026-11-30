extends GutTest
## The Golden Ace as a big map (#259 rev. 2): the basement (tunnel, reserve,
## valet garage), the casino and hotel, upstairs (the balcony round the atrium,
## the high-roller salon, the eye in the sky, the staff corridor, the terrace and
## the parking's upper deck) and the roof. Each floor has its floor, casing rules
## and patrols; floors link in two or more places (guards can follow); five ways
## in over three storeys; seed 0 is the reference layout and other seeds vary the
## skylight, the reserve's lock, the third guard's post, the guards' routes and
## the cage's bags.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const DOWN := CasinoLevel.DOWN
const UP := CasinoLevel.UP
const TOP := CasinoLevel.TOP


func _build(layout_seed: int, difficulty := "") -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	if difficulty != "":
		h.difficulty = difficulty
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("casino")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _free(lvl: Level) -> void:
	lvl.heist.get_parent().remove_child(lvl.heist)
	lvl.heist.free()


func _floor_under(lvl: Level, p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 3.0, 0), 1)
	var hit := lvl.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else -INF


## The first layout seed from `from` whose options match `want` ({name: [count, option]}).
func _seed_with(want: Dictionary, from := 2) -> int:
	var probe := CasinoLevel.new()
	var s := from
	while true:
		probe.built_seed = s
		var ok := true
		for n: String in want:
			ok = ok and probe.choice(n, want[n][0]) == want[n][1]
		if ok:
			break
		s += 1
	probe.free()
	return s


func test_four_storeys_each_have_a_floor() -> void:
	var lvl := _build(0)
	await wait_physics_frames(2)
	var spots := {"the service tunnel": Vector3(0, DOWN, -32), "the reserve": Vector3(8, DOWN, -27),
		"the valet garage": Vector3(28, DOWN, -30), "the gaming floor": Vector3(0, 0, -8), "the hotel lobby": Vector3(-23, 0, -5),
		"the kitchen": Vector3(-20, 0, -31), "the balcony": Vector3(-15, UP, -8), "the salon": Vector3(13, UP, -3),
		"the hotel corridor": Vector3(-21, UP, -10), "the eye in the sky": Vector3(-11, UP, -18), "the staff corridor": Vector3(-2, UP, -18),
		"the terrace": Vector3(9, UP, -22), "the upper deck": Vector3(27, UP, -16), "the roof": Vector3(-6, TOP, -2),
		"the helipad": Vector3(-23.5, TOP, -12), "the dome": Vector3(-12.85, TOP, -7), "the fire stair's landing": Vector3(18, TOP, -12.8)}
	for what: String in spots:
		var p: Vector3 = spots[what]
		assert_almost_eq(_floor_under(lvl, p), p.y, 0.05, what)
	assert_lt(_floor_under(lvl, Vector3(-4, UP, -7)), UP - 1.0, "the atrium is open over the gaming floor")
	assert_lt(_floor_under(lvl, Vector3(-27.6, UP, -6)), UP - 1.0, "the grand stairs come up through a hole")
	assert_lt(_floor_under(lvl, Vector3(13, UP, -13.15)), UP - 1.0, "the cashier's stair comes up into the salon")
	assert_lt(_floor_under(lvl, Vector3(-12, 0, -32.9)), -1.0, "the kitchen stairs go down through the floor")
	assert_lt(_floor_under(lvl, Vector3(30.4, 0, -12)), -1.0, "and the parking's ramp")
	assert_almost_eq(_floor_under(lvl, Vector3(15.2, UP, -20.8)), UP - 0.08 + 0.06, 0.05, "the skylight, shut, is glass over the hole")
	assert_almost_eq(lvl.lowest_floor(), DOWN, 0.01, "the basement is the lowest floor")
	_free(lvl)


func test_casing_areas_on_every_floor() -> void:
	var lvl := _build(0)
	assert_false(lvl.is_restricted(Vector3(0, 0, -8)), "the gaming floor is public")
	assert_false(lvl.is_restricted(Vector3(-23, 0, -8)), "so is the hotel lobby")
	assert_false(lvl.is_restricted(Vector3(-5, UP, -1.8)), "and the balcony")
	assert_false(lvl.is_restricted(Vector3(-21, UP, -8)), "and the hotel corridor")
	assert_false(lvl.is_restricted(Vector3(25, 0, -10)), "and the parking's street deck")
	assert_false(lvl.is_restricted(Vector3(-33, 0, -10)), "and the alley")
	assert_true(lvl.is_restricted(Vector3(12, 0, -10)), "the cage")
	assert_true(lvl.is_restricted(Vector3(9, 0, -18)), "the count room")
	assert_true(lvl.is_restricted(Vector3(-20, 0, -30)), "the kitchen")
	assert_true(lvl.is_restricted(Vector3(-20, 0, -20)), "behind reception")
	assert_true(lvl.is_restricted(Vector3(13, UP, -3)), "the salon")
	assert_true(lvl.is_restricted(Vector3(14.0, UP + 0.9, -7.3)), "even standing on its table")
	assert_true(lvl.is_restricted(Vector3(-11, UP, -18)), "the eye in the sky")
	assert_true(lvl.is_restricted(Vector3(9, UP, -22)), "the terrace")
	assert_true(lvl.is_restricted(Vector3(27, UP, -16)), "the upper deck")
	assert_true(lvl.is_restricted(Vector3(-6, TOP, -2)), "the roof")
	assert_true(lvl.is_restricted(Vector3(8, DOWN, -27)), "the basement")
	assert_true(lvl.is_restricted(Vector3(0, 0, -40)), "the rear lane")
	_free(lvl)


func test_npcs_stay_within_budget() -> void:
	# Rigged bodies cost ~14k triangles each: at most 12, even on Hard with the
	# extra guard and a third post.
	var most := 0
	for s in range(0, 12):
		var lvl := _build(s, "hard")
		var n: int = lvl.guards.size() + lvl.civilians.size() + (1 if lvl.keyholder != null else 0)
		most = maxi(most, n)
		assert_lte(n, 12, "seed %d: %d NPCs" % [s, n])
		_free(lvl)
	assert_eq(most, 12, "the budget is used, not exceeded")


func test_seed_zero_is_the_reference_layout() -> void:
	var lvl := _build(0)
	var c := lvl as CasinoLevel
	assert_eq(c.skylight_spot(), CasinoLevel.SKY_SPOTS[0], "the skylight between the lasers and the carts")
	assert_true(lvl.obstacles["reserve"] is KeycardDoor, "a badge door on the reserve")
	assert_not_null(lvl.find_child("GuardUpper", false, false), "the third guard walks upstairs")
	for id in ["salon_door", "garage_door", "service_door", "cage_door", "count_door"]:
		assert_true(lvl.obstacles[id] is KeycardDoor, id)
	assert_true(lvl.obstacles["kitchen_gate"] is ChainedGate)
	assert_true(lvl.obstacles["count_skylight"] is Skylight)
	# The ground floor as it always was (the dev runs and test_casino rely on it).
	assert_almost_eq(lvl.obstacles["count_door"].position, Vector3(5, 1.5, -14), Vector3.ONE * 0.01)
	assert_almost_eq(lvl.obstacles["cage_door"].position, Vector3(9, 1.5, -6), Vector3.ONE * 0.01)
	assert_almost_eq(lvl.obstacles["panel"].position, Vector3(-11.5, 1.3, -23.75), Vector3.ONE * 0.01)
	assert_almost_eq(lvl.keyholder.position, Vector3(2, 0, -7), Vector3.ONE * 0.01)
	_free(lvl)


func test_layouts_vary() -> void:
	var sky := {}
	var lock := {}
	var post := {}
	for s in range(2, 40, 2):  # even seeds: an odd one is its neighbour mirrored
		var lvl := _build(s)
		sky[(lvl as CasinoLevel).skylight_spot()] = true
		lock[lvl.obstacles["reserve"].get_script()] = true
		for n in ["GuardUpper", "GuardBasement", "GuardRoof"]:
			if lvl.find_child(n, false, false):
				post[n] = true
		_free(lvl)
	assert_eq(sky.size(), 2, "the skylight over the carts or by the door")
	assert_eq(lock.size(), 3, "a badge door, a wall to drill or a chained grille on the reserve")
	assert_eq(post.size(), 3, "the third guard upstairs, in the basement or on the roof")


func test_ways_in_and_jobs_span_the_storeys() -> void:
	var lvl: Level = Levels.create("casino")
	var storeys := {}
	var kinds := {}
	for a in lvl.approaches():
		kinds[a.kind] = true
		for item in a.path:
			storeys[Storey.of(ApproachCheck.point_of(item).y)] = true
	assert_gte(lvl.approaches().size(), 4, "at least four ways in")
	assert_eq(storeys.keys().size(), 3, "the ways in use the basement, the street level and upstairs")
	assert_eq(kinds.size(), 3, "quiet, social and loud")
	var job_floors := {}
	for j in lvl.jobs():
		job_floors[Storey.of(j.pos.y - 0.3)] = true
	assert_eq(job_floors.size(), 4, "the job is spread over all four floors")
	lvl.free()


## A guard's path from `from` to `to` on the navmesh: does it get there (same floor, close)?
func _walks(lvl: Level, from: Vector3, to: Vector3) -> bool:
	var map: RID = lvl.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, from), to, true)
	if path.is_empty():
		return false
	var end: Vector3 = path[path.size() - 1]
	return Vector2(end.x - to.x, end.z - to.z).length() < 1.0 and absf(end.y - to.y) < 1.0


func _rebaked(lvl: Level) -> bool:
	var map: RID = lvl.get_world_3d().navigation_map
	var it0 := NavigationServer3D.map_get_iteration_id(map)
	for i in 180:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > it0 and NavigationServer3D.map_get_closest_point(map, Vector3(0, 0, 3)).distance_to(Vector3(0, 0, 3)) < 1.0:
			return true
	return false


func test_floors_link_in_two_places() -> void:
	# Guards reach every floor from the street; take one link away and there's
	# still another (loops, not corridors).
	var lvl := _build(0)
	assert_true(await _rebaked(lvl), "the navmesh is up")
	var street := Vector3(0, 0, 3)
	var targets := {"basement": Vector3(0, DOWN, -31.5), "upstairs": Vector3(-2, UP, -18), "balcony": Vector3(-15, UP, -8),
		"terrace": Vector3(9, UP, -22), "roof": Vector3(-6, TOP, -12.5)}
	for what: String in targets:
		assert_true(_walks(lvl, street, targets[what]), "a guard reaches the %s" % what)
	for pair in [["KitchenStairs", "basement"], ["RampDown", "basement"], ["GrandStairs", "upstairs"], ["StaffStairs", "balcony"],
			["RampUp", "terrace"], ["RoofStairs", "roof"], ["FireStairs", "roof"]]:
		var stairs: Node = lvl.find_child(pair[0], true, false)
		stairs.get_parent().remove_child(stairs)
		lvl._nav.bake_navigation_mesh(false)
		assert_true(await _rebaked(lvl), "rebaked without %s" % pair[0])
		assert_true(_walks(lvl, street, targets[pair[1]]), "without %s, still a way to the %s" % [pair[0], pair[1]])
		lvl._nav.add_child(stairs)
		lvl._nav.bake_navigation_mesh(false)
		await _rebaked(lvl)
	_free(lvl)


func test_every_variant_of_the_ways_in_is_walkable() -> void:
	# approaches() follows the layout: the skylight's spot and the reserve's lock
	# (a drilled wall moves the way in). Plain and mirrored; every gate counts.
	for want in [{"skylight": [2, 1], "reserve": [3, 1]}, {"skylight": [2, 0], "reserve": [3, 2]}, {"skylight": [2, 1], "reserve": [3, 0]}]:
		for parity in [0, 1]:
			var s := _seed_with(want)
			s += 1 if parity == 1 and s % 2 == 0 else 0  # its mirrored twin
			var lvl := _build(s)
			await wait_physics_frames(2)
			for a in lvl.approaches():
				assert_eq(ApproachCheck.open_gates(lvl, a, true), [] as Array[String], "seed %d %s: its gates exist" % [s, a.id])
				await wait_physics_frames(1)
				var leg := ApproachCheck.blocked_leg(lvl, a)
				var at := "" if leg < 0 else " (%s -> %s)" % [ApproachCheck.point_of(a.path[leg - 1]), ApproachCheck.point_of(a.path[leg])]
				assert_eq(leg, -1, "seed %d %s: %s walkable%s" % [s, want, a.id, at])
				ApproachCheck.open_gates(lvl, a, false)
				await wait_physics_frames(1)
				# Shut just one gate and the way in is blocked.
				for g: String in a.gates:
					var others := {"gates": a.gates.filter(func(x: String) -> bool: return x != g)}
					ApproachCheck.open_gates(lvl, others, true)
					await wait_physics_frames(1)
					assert_gt(ApproachCheck.blocked_leg(lvl, a), 0, "seed %d: %s is shut by %s alone" % [s, a.id, g])
					ApproachCheck.open_gates(lvl, others, false)
					await wait_physics_frames(1)
			_free(lvl)
			await wait_physics_frames(2)


func test_every_guard_post_is_walkable() -> void:
	# The third guard's posts beyond seed 0's upstairs: the basement and the roof.
	for post in [1, 2]:
		var lvl := _build(_seed_with({"posts": [3, post]}))
		assert_true(await _rebaked(lvl), "the navmesh is up")
		var map: RID = lvl.get_world_3d().navigation_map
		for g in lvl.guards:
			var n: int = g.waypoints.size()
			for i in n:
				var a: Vector3 = g.waypoints[i]
				var b: Vector3 = g.waypoints[(i + 1) % n]
				var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, a), b, true)
				var end: Vector3 = path[path.size() - 1] if not path.is_empty() else Vector3.INF
				assert_lt(Vector2(end.x - b.x, end.z - b.z).length(), 1.25, "post %d: %s walks %s -> %s" % [post, g.name, a, b])
				assert_true(Storey.same(end, b), "post %d: %s ends on the right floor" % [post, g.name])
		_free(lvl)
		await wait_physics_frames(2)


func test_the_cage_has_two_ways_in_and_the_count_room_two() -> void:
	# The cage: its keycard door from the floor, or the salon's private stair. The
	# count room: its keycard door, or the skylight. Nothing else: no wall gap.
	var lvl := _build(0)
	await wait_physics_frames(2)
	for walk in [
			{"id": "floor into the cage beside its door", "path": [Vector3(7, 0, -9), Vector3(11, 0, -9)]},
			{"id": "the staff room into the count room", "path": [Vector3(-1, 0, -18), Vector3(3, 0, -18)]},
			{"id": "the yard into the count room", "path": [Vector3(9, 0, -26), Vector3(9, 0, -22)]},
			{"id": "the terrace into the salon", "path": [Vector3(13, UP, -16), Vector3(13, UP, -12)]},
			{"id": "the upper deck into the salon", "path": [Vector3(19.6, UP, -4.6), Vector3(15, UP, -4.6)]},
			{"id": "the balcony into the salon beside its door", "path": [Vector3(7.5, UP, -2.5), Vector3(10.5, UP, -2.5)]},
			{"id": "the lane into the kitchen beside its gate", "path": [Vector3(-23.5, 0, -35.5), Vector3(-23.5, 0, -32.5)]},
			{"id": "the lobby into the kitchen beside its door", "path": [Vector3(-22.5, 0, -22.5), Vector3(-22.5, 0, -25.5)]},
			{"id": "the garage into the tunnel beside its door", "path": [Vector3(18.5, DOWN, -30.4), Vector3(15.5, DOWN, -30.4)]},
			{"id": "the tunnel into the reserve beside its door", "path": [Vector3(5, DOWN, -31), Vector3(5, DOWN, -28)]}]:
		walk["gates"] = []
		assert_gt(ApproachCheck.blocked_leg(lvl, walk), 0, "no way: %s" % walk.id)
	_free(lvl)


func test_the_staff_stair() -> void:
	# A player walks up it from the staff room and out of the terrace door by its
	# head; a guard's short way between the two floors is the same stair.
	var lvl := _build(0)
	assert_true(await _rebaked(lvl), "the navmesh is up")
	var walk := {"gates": [], "path": [Vector3(0.1, 0, -14.8), CasinoLevel.STAFF_UP[0], CasinoLevel.STAFF_UP[1],
		Vector3(0.1, UP, -22.9), Vector3(2.5, UP, -22.9)]}
	assert_eq(ApproachCheck.blocked_leg(lvl, walk), -1, "up the staff stair and out on to the terrace")
	var map: RID = lvl.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, Vector3(-3, 0, -18)), Vector3(-3, UP, -18), true)
	var walked := 0.0
	for i in range(1, path.size()):
		walked += path[i - 1].distance_to(path[i])
	assert_true(_walks(lvl, Vector3(-3, 0, -18), Vector3(-3, UP, -18)), "a guard goes up from the staff room")
	assert_lt(walked, 20.0, "by the staff stair, not round by the hotel (%.1f m)" % walked)
	_free(lvl)


func test_floors_follow_the_mirror() -> void:
	# Each visual floor is drawn where its footstep box is, on a mirrored layout too.
	for s in [0, 1]:
		var lvl := _build(s)
		var meshes: Array[Vector3] = []
		for c in lvl.get_children():
			if c is MeshInstance3D:
				meshes.append((c as MeshInstance3D).position)
		for f: Array in lvl.floors:
			var box: AABB = f[0]
			var at := box.get_center()
			var found := meshes.any(func(p: Vector3) -> bool: return absf(p.x - at.x) < 0.01 and absf(p.z - at.z) < 0.01)
			assert_true(found, "seed %d: a floor drawn at its footstep box (%s)" % [s, at])
		_free(lvl)


func test_the_reserve_holds_the_heavy_cash() -> void:
	var lvl := _build(0)
	var n := 0
	for b in lvl.bags:
		if b.name.begins_with("Reserve"):
			assert_false(b.light, "%s: heavy" % b.name)
			assert_lt(b.position.y, -1.0, "%s: in the basement" % b.name)
			n += 1
	assert_eq(n, 3)
	_free(lvl)
