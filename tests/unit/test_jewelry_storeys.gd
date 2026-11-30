extends GutTest
## Lumière Jewellers as a big map (#259 rev. 2): a basement strongroom, the
## shop, the upstairs workshop and manager's office, the roof, and the tailor's
## next door. Each floor has its floor, casing rules and patrols; floors link
## in two or more places (guards can follow); six ways in over four storeys;
## seed 0 is the reference layout and other seeds vary the Star's case, the
## strongroom's lock, the third guard's post and which staff stair is locked.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const DOWN := JewelryLevel.DOWN
const UP := JewelryLevel.UP
const TOP := JewelryLevel.TOP


func _build(layout_seed: int, difficulty := "") -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	if difficulty != "":
		h.difficulty = difficulty
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("jewelry")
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
	var probe := JewelryLevel.new()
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
	var spots := {"the cellar hall": Vector3(-4, DOWN, -18.5), "the passage under the lane": Vector3(-2, DOWN, -26),
		"the strongroom": Vector3(7, DOWN, -17), "the showroom": Vector3(0, 0, -9), "the back hall": Vector3(-5, 0, -19.5),
		"the tailor's shop": Vector3(-16, 0, -8), "the workshop": Vector3(0, UP, -10), "the manager's office": Vector3(4, UP, -17),
		"the stock landing": Vector3(-5, UP, -16), "the tailor's flat": Vector3(-16, UP, -12), "the roof": Vector3(-4, TOP, -10),
		"the tailor's roof": Vector3(-16, TOP, -8), "the fire escape's landing": Vector3(14, UP, -10.5),
		"its top landing": Vector3(13, TOP, -19.5)}
	for what: String in spots:
		var p: Vector3 = spots[what]
		assert_almost_eq(_floor_under(lvl, p), p.y, 0.05, what)
	assert_lt(_floor_under(lvl, Vector3(-5, UP, -4.95)), UP - 1.0, "the front stairs come up through a hole")
	assert_lt(_floor_under(lvl, Vector3(-11.0, TOP, -9.0)), TOP - 1.0, "the tailor's stair head is open")
	assert_almost_eq(_floor_under(lvl, Vector3(1.0, TOP, -17.0)), TOP, 0.05, "the roof hatch, shut, is walked over")
	assert_almost_eq(lvl.lowest_floor(), DOWN, 0.01, "the basement is the lowest floor")
	_free(lvl)


func test_casing_areas_on_every_floor() -> void:
	var lvl := _build(0)
	assert_false(lvl.is_restricted(Vector3(0, 0, -8)), "the showroom is public")
	assert_false(lvl.is_restricted(Vector3(-16, 0, -8)), "so is the tailor's shop")
	assert_false(lvl.is_restricted(Vector3(13, 0, -12)), "and the side street")
	assert_false(lvl.is_restricted(Vector3(-6, 0.8, -4.95)), "the foot of the front stairs")
	assert_true(lvl.is_restricted(Vector3(-4, 2.6, -4.95)), "but not their top half")
	assert_true(lvl.is_restricted(Vector3(-5, 0, -15)), "the stock room")
	assert_true(lvl.is_restricted(Vector3(-16, 0, -15)), "the tailor's back room")
	assert_true(lvl.is_restricted(Vector3(-5, 0, -20)), "the back hall")
	assert_true(lvl.is_restricted(Vector3(0, UP, -9)), "the workshop")
	assert_true(lvl.is_restricted(Vector3(6.5, UP + 0.8, -15.5)), "even standing on the manager's desk")
	assert_true(lvl.is_restricted(Vector3(-16, UP, -10)), "the tailor's flat")
	assert_true(lvl.is_restricted(Vector3(7, DOWN, -17)), "the basement")
	assert_true(lvl.is_restricted(Vector3(0, TOP, -10)), "the roof")
	assert_true(lvl.is_restricted(Vector3(14, UP, -10.5)), "the fire escape above the street")
	assert_true(lvl.is_restricted(Vector3(0, 0, -25)), "the rear lane")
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
	var j := lvl as JewelryLevel
	assert_eq(j.star_case(), 1, "the Star in the case by the back door")
	assert_true(lvl.obstacles["strongroom"] is ChainedGate, "a chained grille on the strongroom")
	assert_true(lvl.obstacles.has("landing_door"), "the back stairs are locked at the top")
	assert_false(lvl.obstacles.has("workshop_door"), "the front stairs are open")
	assert_not_null(lvl.find_child("GuardBasement", false, false), "the third guard walks the basement")
	for id in ["roof_hatch", "cellar_hatch"]:
		assert_true(lvl.obstacles[id] is Hatch, id)
	assert_true(lvl.obstacles["tailor_wall"] is DrillWall)
	assert_true(lvl.obstacles["manager_door"] is KeycardDoor)
	assert_true(lvl.obstacles["lane_door"] is KeycardDoor)
	_free(lvl)


func test_layouts_vary() -> void:
	var star := {}
	var lock := {}
	var stair := {}
	var post := {}
	for s in range(2, 30, 2):  # even seeds: an odd one is its neighbour mirrored
		var lvl := _build(s)
		star[(lvl as JewelryLevel).star_case()] = true
		lock[lvl.obstacles["strongroom"].get_script()] = true
		stair[lvl.obstacles.has("landing_door")] = true
		assert_ne(lvl.obstacles.has("landing_door"), lvl.obstacles.has("workshop_door"), "seed %d: one staff stair locked" % s)
		for n in ["GuardBasement", "GuardRoof", "GuardLane"]:
			if lvl.find_child(n, false, false):
				post[n] = true
		_free(lvl)
	assert_eq(star.size(), 3, "the Star moves between three cases")
	assert_eq(lock.size(), 3, "a grille, a badge door or a wall to drill")
	assert_eq(stair.size(), 2, "the back or the front stairs locked")
	assert_eq(post.size(), 3, "the third guard in the basement, on the roof or in the lane")


func test_the_star_follows_its_case() -> void:
	for want in 3:
		var s := _seed_with({"star": [3, want]})
		var lvl: JewelryLevel = Levels.create("jewelry")
		lvl.built_seed = s
		var star: Dictionary = lvl.jobs().filter(func(j): return j.id == "star")[0]
		assert_eq(star.case, "case:%d" % lvl.star_case(), "seed %d" % s)
		var spot: Vector3 = JewelryLevel.CASE_SPOTS[lvl.star_case()]
		assert_almost_eq(star.pos.z, spot.z + 0.9, 0.01)
		lvl.free()


func test_ways_in_and_jobs_span_the_storeys() -> void:
	var lvl: Level = Levels.create("jewelry")
	var storeys := {}
	var kinds := {}
	for a in lvl.approaches():
		kinds[a.kind] = true
		for item in a.path:
			storeys[Storey.of(ApproachCheck.point_of(item).y)] = true
	assert_gte(lvl.approaches().size(), 4, "at least four ways in")
	assert_eq(storeys.keys().size(), 4, "the ways in use the basement, the street level, upstairs and the roof")
	assert_eq(kinds.size(), 3, "quiet, social and loud")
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


func test_floors_link_in_two_places() -> void:
	# Guards reach every floor from the street; take one link away and there's
	# still another (loops, not corridors). On seed 0 (a grille on the
	# strongroom) and on a time-lock night (its door shut for good: like any
	# shut door it isn't baked into the navmesh).
	for s in [0, _seed_with({"strongroom": [3, 2]})]:
		await _check_links(s)


func _check_links(layout_seed: int) -> void:
	var lvl := _build(layout_seed)
	assert_true(await _rebaked(lvl), "the navmesh is up")
	var street := Vector3(0, 0, 3)
	var targets := {"basement": lvl._m(Vector3(-4, DOWN, -18.5)), "upstairs": lvl._m(Vector3(0, UP, -10)),
		"roof": lvl._m(Vector3(-4, TOP, -10))}
	for what: String in targets:
		assert_true(_walks(lvl, street, targets[what]), "a guard reaches the %s" % what)
	for pair in [["BackStairsDown", "basement"], ["FrontStairs", "upstairs"], ["BackStairsUp", "upstairs"],
			["FireStairs2", "roof"], ["TerraceStairs", "roof"]]:
		var stairs: Node = lvl.find_child(pair[0], true, false)
		stairs.get_parent().remove_child(stairs)
		lvl._nav.bake_navigation_mesh(false)
		assert_true(await _rebaked(lvl), "rebaked without %s" % pair[0])
		assert_true(_walks(lvl, street, targets[pair[1]]), "seed %d: without %s, still a way to the %s" % [layout_seed, pair[0], pair[1]])
		lvl._nav.add_child(stairs)
		lvl._nav.bake_navigation_mesh(false)
		await _rebaked(lvl)
	_free(lvl)


func test_hatches_are_not_guard_paths() -> void:
	# A guard never paths up through a shut lid: the roof hatch's stair and the
	# cellar steps are kept off the navmesh at the top.
	var lvl := _build(0)
	assert_true(await _rebaked(lvl), "the navmesh is up")
	var map: RID = lvl.get_world_3d().navigation_map
	for p in [Vector3(1.0, TOP - 0.4, -17.6), Vector3(5.5, -0.4, -25.5)]:
		var q := NavigationServer3D.map_get_closest_point(map, lvl._m(p))
		assert_gt(q.distance_to(lvl._m(p)), 0.3, "no navmesh on the stairs under the hatch at %s" % p)
	_free(lvl)


func test_every_variant_of_the_ways_in_is_walkable() -> void:
	# approaches() follows the layout: the strongroom's lock (a drilled wall
	# moves the way in) and which staff stair is locked. Plain and mirrored.
	for want in [{"strongroom": [3, 1], "stair": [2, 1]}, {"strongroom": [3, 2], "stair": [2, 0]}, {"strongroom": [3, 2], "stair": [2, 1]}]:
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
				# Every gate counts: shut just that one and the way in is blocked.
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
	# The third guard's posts beyond seed 0's basement: the roof and the lane.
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
		_free(lvl)
		await wait_physics_frames(2)


func test_the_hatches() -> void:
	var lvl := _build(0)
	var hatch: Hatch = lvl.obstacles["roof_hatch"]
	assert_almost_eq(hatch.global_position.y, TOP - 0.06, 0.01, "flush with the roof")
	var h: Node = lvl.heist
	h.reset_state()
	h.start_heist()
	var me := Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	h.players_root.add_child(me)
	var id := multiplayer.get_unique_id()
	for t in h.get_tools():
		t.carried_by = id if t.tool_id == "bolt_cutters" else 0
	var vfx: Vfx = h.get_node("Vfx")
	# From above (the roof), and from below (standing on the stairs under each lid).
	for case in [["roof_hatch", Vector3(1.0, TOP, -19.0)], ["cellar_hatch", Vector3(5.5, -1.9, -25.5)],
			["roof_hatch", Vector3(1.0, TOP - 1.95, -17.4)]]:
		var o: Hatch = lvl.obstacles[case[0]]
		o.open = false
		me.global_position = lvl._m(case[1])
		assert_eq(o.get_interaction(case[0], id).get("prompt", ""), "Cut the hatch's padlock", case[0])
		watch_signals(h)
		o.request_interact(case[0])
		assert_true(o.open, "%s opens from %s" % [case[0], case[1]])
		assert_signal_emitted_with_parameters(h, "heist_event", ["gate_cut", {"by": id, "gate": case[0]}])
		assert_eq(vfx.resolve("gate_cut", {"by": id, "gate": case[0]}).pos, o.global_position, "the effect plays at the %s" % case[0])
	me.global_position = lvl._m(Vector3(1.0, UP, -14.0))  # on the office floor, not at the lid
	lvl.obstacles["roof_hatch"].open = false
	lvl.obstacles["roof_hatch"].request_interact("roof_hatch")
	assert_false(lvl.obstacles["roof_hatch"].open, "not from across the room below")
	# The lid lifts round its -z edge: the far edge goes up, the hinge stays.
	var size := Vector3(1.4, 0.12, 2.9)
	var xf := Hatch.lift(size, deg_to_rad(90))
	assert_gt((xf * Vector3(0, 0, size.z / 2.0)).y, 1.0, "the far edge stands up")
	assert_almost_eq((xf * Vector3(0, size.y / 2.0, -size.z / 2.0)), Vector3(0, size.y / 2.0, -size.z / 2.0), Vector3.ONE * 0.001, "the hinge stays put")
	_free(lvl)


func test_the_safe_keeps_its_one_door() -> void:
	# The private stairs pass behind the back office without a door into it: the
	# office door stays the only way to the safe (and the strongroom's lock or
	# the manager's office the only ways to the strongroom).
	var lvl := _build(0)
	await wait_physics_frames(2)
	var walk := {"id": "private landing into the back office", "gates": [],
		"path": [Vector3(3.6, 0, -19.1), Vector3(5.4, 0, -19.1), Vector3(5.4, 0, -15.8)]}
	assert_gt(ApproachCheck.blocked_leg(lvl, walk), 0, "a wall between the private stairs and the safe")
	assert_false(lvl.civilians.filter(func(c): return c.name == "Tailor")[0].staff, "the tailor has no badge to clone")
	_free(lvl)


func test_the_strongroom_holds_the_best_pieces() -> void:
	var lvl := _build(0)
	var best := 0
	for b in lvl.bags:
		if b.name.begins_with("Strong"):
			assert_true(b.light, "%s: jewelry, light" % b.name)
			assert_lt(b.position.y, -1.0, "%s: in the basement" % b.name)
			best = maxi(best, b.value)
	assert_gt(best, JewelryLevel.SAFE_VALUE, "the strongroom's best beats the safe's bags")
	_free(lvl)
