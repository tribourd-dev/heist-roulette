extends GutTest
## The High Street crew run's pure parts (#624): the walk into and out of the
## crawl-only coal tunnel goes through the cellar's hatch, mirrored too; the
## clock; and every target on the launch board deals the saboteur tasks.

const Crew := preload("res://scripts/levels/high_street/dev_hs_crew_run.gd")


func _at(lvl: Level, code: String) -> Vector3:
	return lvl.to_global(lvl._m(HSRoomRoles.centre(code)))


func test_the_coal_store_is_reached_through_the_hatch() -> void:
	var lvl := Level.new()
	add_child_autofree(lvl)
	for mirrored: bool in [false, true]:
		lvl.mirrored = mirrored
		var hatch := lvl.to_global(lvl._m(Vector3(Crew.HATCH.x, Storey.y(-1), Crew.HATCH.y)))
		var cel := _at(lvl, "CEL")
		var cst := _at(lvl, "CST")
		var into := Crew.tunnel_legs(lvl, cel, cst)
		assert_eq((into.head as Array).size(), 1, "mirrored=%s: walk to the hatch first" % mirrored)
		assert_true((into.tail as Array).is_empty())
		var tun: Array = into.tunnel
		assert_true(hatch in tun, "mirrored=%s: through the hatch" % mirrored)
		assert_eq(tun[tun.size() - 1], cst, "ends in the coal store")
		var out := Crew.tunnel_legs(lvl, cst, cel)
		assert_true((out.head as Array).is_empty())
		assert_eq((out.tail as Array).size(), 1, "mirrored=%s: back out by the hatch" % mirrored)
		assert_true(hatch in (out.tunnel as Array))
		for p: Vector3 in tun:
			assert_almost_eq(p.y, Storey.y(-1), 0.01, "the crawl stays on B1")
		var within := Crew.tunnel_legs(lvl, _at(lvl, "TUN"), cst)
		assert_true((within.head as Array).is_empty() and (within.tail as Array).is_empty(), "tunnel to store: no hatch")
		assert_true(Crew.tunnel_legs(lvl, _at(lvl, "HAL"), cel).is_empty(), "elsewhere: the navmesh")


func test_the_hatch_is_the_cellar_tunnel_link() -> void:
	var found := false
	for l: Array in HSRooms.DOORS:
		if l[1] == "CEL" and l[2] == "TUN":
			found = l[3] == Crew.HATCH
	assert_true(found, "Crew.HATCH matches HSRooms' CEL-TUN link")
	for code: String in Crew.CRAWL_ROOMS:
		assert_false(HSRooms.room(code).is_empty(), code)


func test_the_clock() -> void:
	assert_eq(Crew.clock(0.0), "0:00")
	assert_eq(Crew.clock(125.4), "2:05")
	assert_eq(Crew.clock(3600.0), "60:00")


func test_every_launch_target_deals_saboteur_tasks() -> void:
	for id: String in Levels.LAUNCH:
		assert_gte(SabotageTasks.for_level(id).size(), SabotageTasks.SHOWN, "%s: enough tasks to deal" % id)
		assert_eq(SabotageTasks.pick(id, 3).size(), SabotageTasks.SHOWN, id)
	assert_true(SabotageTasks.for_level("nowhere").is_empty(), "an unknown level: none")
