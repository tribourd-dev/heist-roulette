extends GutTest
## The High Street crew run's pure parts (#624): the walk into and out of the
## rooms under the café freezer's hatch (#823: the ladder, the wine cellar, the
## coal workings, the crawl-only tunnel) goes by the freezer and the workings'
## mouth, mirrored too; the clock; every target on the launch board deals the
## saboteur tasks; and the careful walker (#621) is shared, with High Street's
## guards skipping its crew.

const Crew := preload("res://scripts/levels/high_street/dev_hs_crew_run.gd")


func _at(lvl: Level, code: String) -> Vector3:
	return lvl.to_global(lvl._m(HSRoomRoles.centre(code)))


func test_the_coal_store_is_reached_down_the_freezer_hatch() -> void:
	var lvl := Level.new()
	add_child_autofree(lvl)
	for mirrored: bool in [false, true]:
		lvl.mirrored = mirrored
		var mouth := lvl.to_global(lvl._m(Vector3(Crew.HATCH.x, Storey.y(-1), Crew.HATCH.y)))
		var freezer := lvl.to_global(lvl._m(Crew.CHAIN[0]))
		var cak := _at(lvl, "CAK")
		var cst := _at(lvl, "CST")
		var into := Crew.tunnel_legs(lvl, cak, cst)
		assert_eq(into.head, [freezer] as Array[Vector3], "mirrored=%s: walk to the freezer's hatch first" % mirrored)
		assert_true((into.tail as Array).is_empty())
		var tun: Array = into.tunnel
		assert_true(mouth in tun, "mirrored=%s: through the workings' mouth" % mirrored)
		assert_eq(tun[tun.size() - 1], cst, "ends in the coal store")
		var out := Crew.tunnel_legs(lvl, cst, cak)
		assert_true((out.head as Array).is_empty())
		assert_eq(out.tail, [freezer] as Array[Vector3], "mirrored=%s: back up by the freezer's hatch" % mirrored)
		assert_true(mouth in (out.tunnel as Array))
		for p: Vector3 in tun.slice(1):
			assert_almost_eq(p.y, Storey.y(-1), 0.01, "under the hatch: on B1")
		var within := Crew.tunnel_legs(lvl, _at(lvl, "TUN"), cst)
		assert_true((within.head as Array).is_empty() and (within.tail as Array).is_empty(), "tunnel to store: no hatch")
		assert_false(mouth in (within.tunnel as Array), "tunnel to store: along the tunnel, not back to its mouth")
		var cellar := Crew.tunnel_legs(lvl, _at(lvl, "CEL"), cst)
		assert_true((cellar.head as Array).is_empty(), "from the wine cellar: already below")
		assert_true(mouth in (cellar.tunnel as Array), "the cellar to the store: through the workings")
		assert_true(Crew.tunnel_legs(lvl, _at(lvl, "HAL"), cak).is_empty(), "elsewhere: the navmesh")


func test_the_mouth_is_the_workings_tunnel_link() -> void:
	var found := false
	for l: Array in HSRooms.DOORS:
		if l[1] == "MIN" and l[2] == "TUN":
			found = l[3] == Crew.HATCH
	assert_true(found, "Crew.HATCH matches HSRooms' MIN-TUN link")
	for code: String in Crew.CRAWL_ROOMS:
		assert_false(HSRooms.room(code).is_empty(), code)
		assert_true(Crew.CHAIN_AT.has(code), "%s joins the chain" % code)
	assert_eq(Crew.CHAIN[0], Vector3(HSCafeBack.HATCH.get_center().x, 0, -23.5), "the chain starts by the freezer's hatch")


func test_the_clock() -> void:
	assert_eq(Crew.clock(0.0), "0:00")
	assert_eq(Crew.clock(125.4), "2:05")
	assert_eq(Crew.clock(3600.0), "60:00")


func test_every_launch_target_deals_saboteur_tasks() -> void:
	for id: String in Levels.LAUNCH:
		assert_gte(SabotageTasks.for_level(id).size(), SabotageTasks.SHOWN, "%s: enough tasks to deal" % id)
		assert_eq(SabotageTasks.pick(id, 3).size(), SabotageTasks.SHOWN, id)
	assert_true(SabotageTasks.for_level("nowhere").is_empty(), "an unknown level: none")


## The timed run's bots keep out of sight by their own rules (#621): High
## Street's guards skip them as the Grand Bank's do; everyone else is seen.
func test_guards_skip_only_the_dev_runs_crew() -> void:
	var lvl := HighStreetLevel.new()
	var p := Node3D.new()
	assert_eq(lvl.spot_reach(p), 1.0, "a player")
	p.set_meta("dev_unseen", true)
	assert_eq(lvl.spot_reach(p), 0.0, "the dev run's crew")
	p.free()
	lvl.free()


func test_the_careful_walker_is_shared() -> void:
	var gb: String = (load("res://scripts/levels/grand_bank/dev_grand_run.gd") as GDScript).source_code
	var hs: String = (load("res://scripts/levels/high_street/dev_hs_crew_run.gd") as GDScript).source_code
	assert_true(gb.contains("DevCarefulCrew.new()") and hs.contains("DevCarefulCrew.new()"), "both runs walk with DevCarefulCrew")
	assert_false(gb.contains("func _ambush("), "no second copy left in the Grand Bank's run")
