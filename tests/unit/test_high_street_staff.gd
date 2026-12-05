extends GutTest
## High Street's staff and customers (#615): each at their post (the room the
## spec puts them in, on the navmesh, layouts 0 and 1 mirrored, every wander
## point reachable from the post); twelve customers; who leaves by which door
## in the alarm (the café's own door for the café, the front for the rest; the
## bank's staff stay).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const REACH := 0.6
## Where each one works (HSRooms codes).
const POSTS := {
	"Teller2": "TLR", "CashOfficer": "CSH", "BranchManager": "MGR", "DepositClerk": "DEP", "Barista": "CAF", "Cook": "CAK",
	"Customer1": "HAL", "Customer2": "HAL", "Customer3": "HAL", "Customer4": "HAL", "Customer5": "HAL",
	"Customer6": "LOA", "Customer7": "LOA", "Customer8": "CAF", "Customer9": "CAF", "Customer10": "CAF",
	"Customer11": "MEZ", "Customer12": "DEP",
}


func test_twelve_customers_and_the_staff_list() -> void:
	assert_eq(HSPopulation.CUSTOMERS.size(), 12, "twelve customers (the issue)")
	var roles: Array[String] = []
	for s: Dictionary in HSPopulation.STAFF:
		roles.append(s.role)
	for r in ["cashier", "cash officer", "branch manager", "barista", "chef"]:
		assert_true(r in roles, "%s on the staff" % r)


func test_each_at_their_post() -> void:
	for s: Dictionary in HSPopulation.STAFF + HSPopulation.CUSTOMERS:
		var want: String = POSTS[s.name]
		assert_eq(HSRooms.room_at(Storey.of(s.at.y), s.at.x, s.at.z), want, "%s at their post" % s.name)
		for w: Vector3 in s.wander:
			assert_eq(HSRooms.room_at(Storey.of(w.y), w.x, w.z), want, "%s wanders in their room" % s.name)


func test_who_leaves_by_which_door() -> void:
	assert_eq(HSPopulation.exit_for(Vector3(-28, 0, -6)), HSPopulation.CAFE_EXIT, "the café: its own door")
	assert_eq(HSPopulation.exit_for(Vector3(-12, 0, -4)), HSPopulation.EXIT, "the hall: the front")
	var heist = _build(1)
	var lvl: HighStreetLevel = heist.level
	var by_name := {}
	for c in lvl.civilians:
		by_name[str(c.name)] = c
	for n: String in POSTS:
		assert_true(by_name.has(n), "%s built" % n)
	assert_eq(lvl.civilians.filter(func(c: Node) -> bool: return str(c.name) == "DepositClerk").size(), 1, "one deposit clerk (HSLayers')")
	assert_true(by_name.Customer11.evacuates, "a customer upstairs leaves too")
	assert_false(by_name.BranchManager.evacuates, "the manager stays at his desk")
	for n in ["Teller2", "CashOfficer", "DepositClerk"]:
		assert_false(by_name[n].evacuates, "%s stays: the staff side's doors open for players only" % n)
	assert_true(by_name.Barista.evacuates, "the café's staff leave by the café's door")
	assert_true(by_name.Cook.evacuates)
	assert_almost_eq(by_name.Customer8.exit_point.x, 27.0, 0.01, "mirrored: the café's door on the other side")
	assert_eq(by_name.DepositClerk.role_name, "deposit clerk")
	await _free(heist)


func test_posts_on_the_navmesh() -> void:
	for s in [0, 1]:
		var heist = _build(s)
		var lvl: HighStreetLevel = heist.level
		var map: RID = await NavSettle.own_map(lvl)
		var probe := lvl.to_global(lvl._m(Vector3(-10, 0, 12)))
		for i in 300:
			if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, probe).distance_to(probe) < 1.0:
				break
			await get_tree().physics_frame
		for p: Dictionary in HSPopulation.STAFF + HSPopulation.CUSTOMERS:
			var a := lvl.to_global(lvl._m(p.at))
			var q := NavigationServer3D.map_get_closest_point(map, a)
			assert_lt(q.distance_to(a), REACH, "seed %d %s: post on the navmesh (nearest %s)" % [s, p.name, q])
			var exit := lvl.to_global(lvl._m(HSPopulation.exit_for(p.at)))
			for b: Vector3 in p.wander + ([HSPopulation.exit_for(p.at)] if not p in HSPopulation.STAFF or HSPopulation.exit_for(p.at) == HSPopulation.CAFE_EXIT else []):
				var bg := lvl.to_global(lvl._m(b))
				var path := NavigationServer3D.map_get_path(map, a, bg, true)
				var end: Vector3 = path[-1] if path.size() > 0 else a
				assert_lt(end.distance_to(bg), REACH, "seed %d %s: %s reachable (ends at %s)" % [s, p.name, "the door" if bg == exit else "the wander", end])
		await _free(heist)
		NavigationServer3D.free_rid(map)


func _build(layout_seed: int):
	var heist = HeistScript.new()
	heist.layout_seed = layout_seed
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist._swap_level("high_street")
	return heist


func _free(heist) -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)
