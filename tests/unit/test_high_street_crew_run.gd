extends GutTest
## The High Street crew run's pure parts (#624): the walk into and out of the
## rooms under the café freezer's hatch (#823: the ladder, the wine cellar, the
## coal workings, the crawl-only tunnel; #830: on down the mine under the vault,
## and up through its floor once it's through) goes by the freezer and the
## workings' mouth, mirrored too; the clock; every target on the launch board
## deals the saboteur tasks; and the careful walker (#621) is shared, with High
## Street's guards skipping its crew.

const Crew := preload("res://scripts/levels/high_street/dev_hs_crew_run.gd")


func _at(lvl: Level, code: String) -> Vector3:
	return lvl.to_global(lvl._m(HSRoomRoles.centre(code)))


func test_under_the_vault_is_reached_down_the_freezer_hatch_and_the_mine() -> void:
	var lvl := Level.new()
	add_child_autofree(lvl)
	for mirrored: bool in [false, true]:
		lvl.mirrored = mirrored
		var mouth := lvl.to_global(lvl._m(Vector3(Crew.HATCH.x, Storey.y(-1), Crew.HATCH.y)))
		var freezer := lvl.to_global(lvl._m(Crew.CHAIN[0]))
		var cak := _at(lvl, "CAK")
		var uvl := _at(lvl, "UVL")
		var into := Crew.tunnel_legs(lvl, cak, uvl)
		assert_eq(into.head, [freezer] as Array[Vector3], "mirrored=%s: walk to the freezer's hatch first" % mirrored)
		assert_true((into.tail as Array).is_empty())
		var tun: Array = into.tunnel
		assert_true(mouth in tun, "mirrored=%s: through the workings' mouth" % mirrored)
		assert_eq(tun[tun.size() - 1], uvl, "ends under the vault")
		var landing := lvl.to_global(lvl._m(Crew.CHAIN[Crew.CHAIN_AT.INC]))
		assert_true(landing in tun, "down the first incline to the landing gallery")
		var out := Crew.tunnel_legs(lvl, uvl, cak)
		assert_true((out.head as Array).is_empty())
		assert_eq(out.tail, [freezer] as Array[Vector3], "mirrored=%s: back up by the freezer's hatch" % mirrored)
		assert_true(mouth in (out.tunnel as Array))
		var last_y := Storey.y(-1)
		for p: Vector3 in tun.slice(1):
			assert_lte(p.y, last_y + 0.01, "under the hatch, always on down: never back up on the way in")
			last_y = p.y
		var within := Crew.tunnel_legs(lvl, _at(lvl, "TUN"), uvl)
		assert_true((within.head as Array).is_empty() and (within.tail as Array).is_empty(), "tunnel to the chamber: no hatch")
		assert_false(mouth in (within.tunnel as Array), "tunnel to the chamber: along the tunnel, not back to its mouth")
		var cellar := Crew.tunnel_legs(lvl, _at(lvl, "CEL"), uvl)
		assert_true((cellar.head as Array).is_empty(), "from the wine cellar: already below")
		assert_true(mouth in (cellar.tunnel as Array), "the cellar to the chamber: through the workings")
		assert_true(Crew.tunnel_legs(lvl, _at(lvl, "HAL"), cak).is_empty(), "elsewhere: the navmesh")
		# The vault: by the navmesh until its floor is through, then up the rope ladder from the crates.
		var vlt := _at(lvl, "VLT")
		assert_true(Crew.tunnel_legs(lvl, uvl, vlt).tail.size() == 1, "shut: no way up, out by the hatch")
		var up := Crew.tunnel_legs(lvl, uvl, vlt, true)
		assert_true((up.tail as Array).is_empty(), "through: straight up")
		var crates := lvl.to_global(lvl._m(Crew.CHAIN[Crew.PLATFORM_I]))
		assert_true(crates in (up.tunnel as Array), "up the crates to the rope ladder")
		assert_true(Crew.tunnel_legs(lvl, vlt, vlt + Vector3(1, 0, 0), true).is_empty(), "about the vault: the navmesh")


func test_the_mouth_is_the_workings_tunnel_link() -> void:
	# #863: the mouth is the haulage road's turn in the workings, a few steps short of the link into the squeeze
	var found := false
	for l: Array in HSRooms.DOORS:
		if l[1] == "MIN" and l[2] == "TUN":
			found = (l[3] as Vector2).distance_to(Crew.HATCH) < 4.0
	assert_true(found, "Crew.HATCH is by HSRooms' MIN-TUN link")
	assert_eq(HSRooms.room_at(-1, Crew.HATCH.x, Crew.HATCH.y), "MIN", "in the workings")
	assert_eq(Crew.CHAIN[Crew.TUNNEL_I - 1], Vector3(Crew.HATCH.x, Storey.y(-1), Crew.HATCH.y), "on the way down")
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
