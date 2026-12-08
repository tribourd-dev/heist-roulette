extends GutTest
## The Prosperous & Unassailable Bank (the small bank, formerly "First National Bank") as the multi-storey reference map (#259 rev. 2): a
## basement, the street-level bank, an executive floor over a mezzanine, and
## the roof. Each floor has its floor, its casing rules and its NPC budget;
## floors link in two or more places (guards can follow); the ways in and the
## jobs spread over the storeys; seed 0 is the reference layout and other seeds
## vary it.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const DOWN := BankLevel.DOWN
const UP := BankLevel.UP
const TOP := BankLevel.TOP


func _build(layout_seed: int, difficulty := "") -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	if difficulty != "":
		h.difficulty = difficulty
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("bank")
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


func test_four_storeys_each_have_a_floor() -> void:
	var lvl := _build(0)
	await wait_physics_frames(2)
	var spots := {"the boiler room": Vector3(16, DOWN, -21), "the service corridor": Vector3(8, DOWN, -12),
		"the deposit annex": Vector3(8, DOWN, -16), "the hall": Vector3(0, 0, -3),
		"the mezzanine's east wing": Vector3(12, UP, -5), "the manager's office": Vector3(7, UP, -16.5),
		"the roof": Vector3(8, TOP, -12), "the alley stairs' top landing": Vector3(16.5, TOP, -19.5)}
	for what: String in spots:
		var p: Vector3 = spots[what]
		assert_almost_eq(_floor_under(lvl, p), p.y, 0.05, what)
	assert_lt(_floor_under(lvl, Vector3(0, UP, -4)), UP - 1.0, "the atrium is open to the hall")
	assert_lt(_floor_under(lvl, Vector3(11, UP, -11)), UP - 1.0, "the light-well drops to the antechamber")
	assert_almost_eq(lvl.lowest_floor(), DOWN, 0.01, "the basement is the lowest floor")
	_free(lvl)


func test_casing_areas_on_every_floor() -> void:
	var lvl := _build(0)
	assert_false(lvl.is_restricted(Vector3(0, 0, -3)), "the hall is public")
	assert_false(lvl.is_restricted(Vector3(12, UP, -5)), "so is the mezzanine")
	assert_false(lvl.is_restricted(Vector3(-13.8, UP, -8.8)), "even over the janitor's closet")
	assert_true(lvl.is_restricted(Vector3(-13.8, 0, -8.8)), "the closet itself isn't")
	assert_true(lvl.is_restricted(Vector3(0.45, UP, -12)), "the offices behind the staff door")
	assert_true(lvl.is_restricted(Vector3(12, UP + 1.2, -21.35)), "even standing on the manager's safe")
	assert_true(lvl.is_restricted(Vector3(BankLevel.ROOF_FLIGHT_X, 5.5, -16.6)), "and half-way up the roof flight")
	assert_true(lvl.is_restricted(Vector3(8, DOWN, -12)), "the basement")
	assert_true(lvl.is_restricted(Vector3(6, TOP, -12)), "the roof")
	assert_true(lvl.is_restricted(Vector3(16.5, TOP, -19.5)), "the alley stairs' top")
	_free(lvl)


func test_npcs_stay_within_budget() -> void:
	# At most 14 NPCs, even on Hard with the extra guard and a variant's alley or
	# basement guard. (12 when bodies were rigged at ~14k triangles each; the
	# lobby's concierge and janitor (#383) came with the cartoon bodies, #333.)
	var most := 0
	for s in range(0, 16):
		var lvl := _build(s, "hard")
		var n: int = lvl.guards.size() + lvl.civilians.size() + (1 if lvl.keyholder != null else 0)
		most = maxi(most, n)
		assert_lte(n, 14, "seed %d: %d NPCs" % [s, n])
		_free(lvl)
	assert_eq(most, 14, "the budget is used, not exceeded")


func test_seed_zero_is_the_reference_layout() -> void:
	var lvl := _build(0)
	var bank := lvl as BankLevel
	assert_eq(bank.skylight_at, Vector3(-10.5, UP, -16), "the skylight over the records room")
	assert_false(lvl.obstacles.has("exec_door"), "the staff door upstairs stands open")
	assert_true(lvl.obstacles.has("roof_door"), "the roof door is locked")
	assert_null(lvl.find_child("GuardAlley", false, false))
	assert_null(lvl.find_child("GuardBasement", false, false))
	var upper: Node3D = lvl.find_child("GuardUpper", false, false)
	assert_almost_eq(upper.position.y, UP, 0.01, "a guard patrols the executive floor")
	assert_lt(upper.position.z, -10.0, "in the offices, not on the mezzanine")
	_free(lvl)


func test_layouts_vary_the_floors() -> void:
	var skylights := {}
	var exec := {}
	var roof_door := {}
	var back := {}
	var upper := {}
	for s in range(1, 25):
		var lvl := _build(s)
		skylights[(lvl as BankLevel).skylight_at] = true
		exec[lvl.obstacles.has("exec_door")] = true
		roof_door[lvl.obstacles.has("roof_door")] = true
		var g := "basement" if lvl.find_child("GuardBasement", false, false) else ("alley" if lvl.find_child("GuardAlley", false, false) else "none")
		back[g] = true
		upper[lvl.find_child("GuardUpper", false, false).position.z < -10.0] = true
		_free(lvl)
	assert_eq(skylights.size(), 2, "the skylight opens over the records room or the manager's office")
	assert_eq(exec.size(), 2, "the staff door is open or locked")
	assert_eq(roof_door.size(), 2, "the roof door is locked or propped open")
	assert_eq(back.size(), 3, "no back guard, one in the alley, or one in the basement")
	assert_eq(upper.size(), 2, "the upstairs guard walks the offices or the mezzanine")


func test_ways_in_and_jobs_span_the_storeys() -> void:
	var lvl: Level = Levels.create("bank")
	var storeys := {}
	for a in lvl.approaches():
		for item in a.path:
			storeys[Storey.of(ApproachCheck.point_of(item).y)] = true
	assert_eq(storeys.keys().size(), 4, "the ways in use the basement, the street level, upstairs and the roof")
	var job_floors := {}
	for j in lvl.jobs():
		job_floors[Storey.of(j.pos.y - 0.3)] = true
	assert_gte(job_floors.size(), 3, "the job is spread over the floors")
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


## The first layout seed from `from` whose options match `want` ({name: [count, option]}).
func _seed_with(want: Dictionary, from := 2) -> int:
	var probe := BankLevel.new()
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


func test_floors_link_in_two_places() -> void:
	# Guards can reach every floor from the street; take one link away and
	# there's still another (loops, not corridors). On a layout where every
	# door on the second routes stands open (the navmesh ignores doors).
	var s := _seed_with({"exec": [2, 0], "roof_door": [3, 2]})
	var lvl := _build(s)
	assert_false(lvl.obstacles.has("roof_door") or lvl.obstacles.has("exec_door"), "seed %d: no doors on the way" % s)
	assert_true(await _rebaked(lvl), "the navmesh is up")
	var street := Vector3(0, 0, 3)
	var targets := {"basement": lvl._m(Vector3(8, DOWN, -12)), "upstairs": lvl._m(Vector3(5, UP, -12.6)), "roof": lvl._m(Vector3(6, TOP, -10))}
	for what: String in targets:
		assert_true(_walks(lvl, street, targets[what]), "a guard reaches the %s" % what)
	for pair in [["StaffStairsDown", "basement"], ["GrandStairs", "upstairs"], ["StaffStairsUp", "upstairs"], ["AlleyStairs2", "roof"]]:
		var stairs: Node = lvl.find_child(pair[0], true, false)
		stairs.get_parent().remove_child(stairs)
		lvl._nav.bake_navigation_mesh(false)
		assert_true(await _rebaked(lvl), "rebaked without %s" % pair[0])
		assert_true(_walks(lvl, street, targets[pair[1]]), "without %s, still a way to the %s" % [pair[0], pair[1]])
		lvl._nav.add_child(stairs)
		lvl._nav.bake_navigation_mesh(false)
		await _rebaked(lvl)
	_free(lvl)


func test_the_hatch_comes_up_inside_the_vault() -> void:
	var lvl := _build(0)
	var plug: Node3D = lvl.obstacles["vault_floor"]
	assert_true(plug is ChargePlug, "a concrete plug the thermal charge shifts")
	assert_almost_eq(plug.global_position.y, DOWN + Level.WALL_H / 2.0, 0.01, "in the basement")
	var top: Vector3 = ApproachCheck.point_of(lvl.approaches().filter(func(a): return a.id == "utility")[0].path.back())
	assert_true(top.x > 3 and top.x < 13 and top.z > -22 and top.z < -14 and absf(top.y) < 0.1,
		"the utility way in ends in the vault (%s), not at its door" % top)
	_free(lvl)


func test_every_variant_of_the_ways_in_is_walkable() -> void:
	# approaches() follows the layout: the skylight over the manager's office,
	# the locked staff door. Both, plain and mirrored.
	for from in [2, 3]:
		var s: int = from
		while true:
			s = _seed_with({"skylight": [2, 1], "exec": [2, 1]}, s)
			if s % 2 == from % 2:
				break
			s += 1
		var lvl := _build(s)
		assert_eq((lvl as BankLevel).skylight_at.x, 12.0, "seed %d: over the manager's office" % s)
		await wait_physics_frames(2)
		for a in lvl.approaches():
			if a.id == "mezzanine":
				assert_has(a.gates, "exec_door", "the locked staff door is a gate")
			ApproachCheck.open_gates(lvl, a, true)
			await wait_physics_frames(1)
			assert_eq(ApproachCheck.blocked_leg(lvl, a), -1, "seed %d: %s" % [s, a.id])
			ApproachCheck.open_gates(lvl, a, false)
			await wait_physics_frames(1)
		_free(lvl)
		await wait_physics_frames(2)


func test_blowing_the_vault_floor_opens_the_vault() -> void:
	var lvl := _build(0)
	assert_false(lvl.heist.vault_open)
	lvl.heist.heist_event.emit("wall_drilled", {"by": 1, "wall": "cafe_wall"})
	assert_false(lvl.heist.vault_open, "not the cafe's wall")
	lvl.heist.heist_event.emit("plug_blown", {"by": 1, "wall": "vault_floor"})
	assert_true(lvl.heist.vault_open, "in through the floor: the door opens from inside")
	_free(lvl)


func test_the_office_door_alcove_hides_the_picker_from_the_hall() -> void:
	# #384: whoever picks the office door stands in its alcove. A guard walking
	# the hall's patrol line (z -8.6) or cutting its corners (z -8, -7.5) only
	# sees in from about straight in front (1.5 to 2.5 m either side), not from down the hall.
	var lvl := _build(0)
	await wait_physics_frames(2)
	var picker := Vector3(-8, 1.2, -10.35)  # standing: the higher, easier target
	var space := lvl.get_world_3d().direct_space_state
	var seen: Array[String] = []
	for line in [[-8.6, -6.4, -9.6], [-8.0, -5.9, -10.1], [-7.5, -5.5, -10.5]]:
		var x := -12.0
		while x <= 12.0:
			if x >= line[1] or x <= line[2]:
				var eye := Vector3(x, 1.6, line[0])
				var q := PhysicsRayQueryParameters3D.create(eye, picker, DoorSwing.SIGHT_MASK)
				if space.intersect_ray(q).is_empty():
					seen.append("(%.1f, %.1f)" % [x, line[0]])
			x += 0.1
	assert_eq(", ".join(seen), "", "the picker is out of sight from down the hall")
	_free(lvl)


func test_the_office_door_recess_is_public_up_to_the_door() -> void:
	# #384: the recess is the hall's side of the door, so an unmasked customer
	# stepping up to it isn't trespassing; the office behind it is staff only.
	var lvl := _build(0)
	assert_false(lvl.is_restricted(Vector3(-8, 0.5, -10.5)), "in the recess, in front of the door")
	assert_true(lvl.is_restricted(Vector3(-8, 0.5, -11.5)), "behind the door, in the office")
	assert_true(lvl.is_restricted(Vector3(-11, 0.5, -10.5)), "the office beside the recess")
	_free(lvl)


func test_the_lobby_staff_dont_watch_the_front_door() -> void:
	# #843: the concierge and the janitor (#383) never look away, and every way in
	# on foot comes through the front door, so neither may see the doorway, the
	# front wall's strip or a way up the hall's east side and round the counter
	# (a tool carried there is witnessed). The janitor still watches the
	# statue's plinth (the Founder's Statue encounter).
	var spots := {"the doorway": Vector3(-0.3, 1.2, 0.5), "just inside": Vector3(0, 1.2, -0.3),
		"the front wall west of the door": Vector3(-4.5, 1.2, 0.6), "the hall's east side": Vector3(0, 1.2, -3.5),
		"the counter's front": Vector3(-2, 1.2, -5.6), "the counter's west end": Vector3(-4.5, 1.2, -7.6)}
	for s in [0, 1]:
		var lvl := _build(s)
		await wait_physics_frames(2)
		var staff := {}
		for c in lvl.heist.get_civilians():
			if str(c.name) in ["Concierge", "Janitor"]:
				staff[str(c.name)] = c
		assert_eq(staff.size(), 2, "seed %d: both lobby posts are there" % s)
		for n in staff:
			for spot: String in spots:
				var p: Vector3 = spots[spot]
				assert_false(staff[n].can_see_point(lvl._m(p)), "seed %d: the %s can't see %s" % [s, n.to_lower(), spot])
		var plinth: Vector3 = lvl._m(FounderStatue.PLINTH_AT + Vector3(0, 1.2, 0))
		assert_true(staff.Janitor.can_see_point(plinth), "seed %d: the janitor watches the statue" % s)
		assert_false(staff.Concierge.can_see_point(plinth), "seed %d: the statue is behind the concierge" % s)
		_free(lvl)


func test_the_office_door_seals_its_recess() -> void:
	# No slit beside the shut door: slanted rays from the hall past its edges stay out.
	var lvl := _build(0)
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	var leaks: Array[String] = []
	for line in [[Vector3(-8.5, 1.2, -3), Vector3(-9.1, 1.2, -15)], [Vector3(-7.5, 1.2, -3), Vector3(-6.9, 1.2, -15)],
			[Vector3(-8.2, 1.2, -9.2), Vector3(-9.2, 1.2, -12.5)], [Vector3(-7.8, 1.2, -9.2), Vector3(-6.8, 1.2, -12.5)],
			[Vector3(-8.95, 1.2, -9.3), Vector3(-8.95, 1.2, -12.5)], [Vector3(-7.05, 1.2, -9.3), Vector3(-7.05, 1.2, -12.5)]]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(line[0], line[1], DoorSwing.SIGHT_MASK)).is_empty():
			leaks.append("%s -> %s" % [line[0], line[1]])
	assert_eq(", ".join(leaks), "", "the shut door and its recess block every slanted ray")
	_free(lvl)


func test_the_office_door_swings_into_the_office() -> void:
	# Open, the panel lies in the office, not buried in the recess's wing wall.
	var lvl := _build(0)
	var door: Node3D = lvl.obstacles["office_door"]
	var size: Vector3 = ((door.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D).shape as BoxShape3D).size
	var open_mid: Vector3 = door.global_transform * DoorSwing.swing(size, DoorSwing.OPEN_ANGLE) * Vector3.ZERO
	assert_lt(open_mid.z, door.global_position.z - 0.5, "the open panel is in the office (%s)" % open_mid)
	_free(lvl)


func test_the_bank_has_loose_furniture_on_the_navmesh() -> void:
	# #414: chairs, cones and parcels to shove and throw, standing on walkable
	# floor and not in a wall, on the reference layout and the mirrored one.
	for s in [0, 1]:
		var lvl := _build(s)
		assert_true(await _rebaked(lvl), "seed %d: the navmesh is up" % s)
		var map: RID = lvl.get_world_3d().navigation_map
		var space := lvl.get_world_3d().direct_space_state
		var found := 0
		for it in lvl.prop_items:
			if not it is FurnitureItem:
				continue
			found += 1
			var size: Vector3 = it.body_size()
			var foot: Vector3 = it.global_position - Vector3(0, size.y / 2.0, 0)
			assert_almost_eq(_floor_under(lvl, it.global_position), foot.y, 0.05, "seed %d: %s stands on a floor" % [s, it.name])
			var nav := NavigationServer3D.map_get_closest_point(map, foot)
			assert_lt(Vector2(nav.x - foot.x, nav.z - foot.z).length(), 0.6, "seed %d: %s is by walkable floor (%s)" % [s, it.name, nav])
			assert_lt(absf(nav.y - foot.y), 0.5, "seed %d: %s on the navmesh's floor (it floats ~0.3 m over the floor)" % [s, it.name])
			var q := PhysicsShapeQueryParameters3D.new()
			var box := BoxShape3D.new()
			box.size = size - Vector3(0.06, 0.06, 0.06)
			q.shape = box
			q.transform = Transform3D(Basis.IDENTITY, it.global_position + Vector3(0, 0.04, 0))
			q.collision_mask = 1
			assert_eq(space.intersect_shape(q, 1).size(), 0, "seed %d: %s isn't inside a wall" % [s, it.name])
		assert_gte(found, 15, "seed %d: at least 15 pieces" % s)
		_free(lvl)


## #848: every civilian's spot and route point is on the navmesh (a point off it,
## say under the grand stair, leaves him walking into a wall after one trip).
func test_civilian_routes_are_on_the_navmesh() -> void:
	for layout_seed in [0, 1]:
		var lvl := _build(layout_seed)
		lvl.heist.start_heist()
		await wait_physics_frames(5)
		var map: RID = lvl._nav.get_navigation_map()
		for c: Civilian in lvl.heist.get_civilians():
			var spots: Array[Vector3] = [c.global_position]
			spots.append_array(c.wander)
			for p in spots:
				var near := NavigationServer3D.map_get_closest_point(map, p)
				var off := Vector2(near.x - p.x, near.z - p.z).length()
				assert_lt(off, 0.4, "seed %d: %s's point %s is on the navmesh (%.2f m off)" % [layout_seed, c.name, p, off])
		_free(lvl)
