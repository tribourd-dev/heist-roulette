extends GutTest
## Building the target at the brake (#555): the rules for when a peer holds the
## full target, the host's wait at the black, the build keys with their stage,
## and that the ride's van-only level answers what the van shows (the brief, the
## job's line, the Grand Bank's routes, the planning board) as the full target
## does.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## A ride's level is a street and a van: well under this (ms) on any machine.
const RIDE_BUILD_MAX_MS := 50.0

var heist


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	heist.players_root = Node3D.new()
	add_child(heist.players_root)


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func test_who_holds_the_full_target() -> void:
	assert_false(TargetLoad.wants_full_for(true, true, true, false), "riding, online, before the black: the van only")
	assert_true(TargetLoad.wants_full_for(true, true, true, true), "at the black with the card drawn, or arrived")
	assert_true(TargetLoad.wants_full_for(true, true, false, false), "past STAGING (a mid-heist joiner)")
	assert_true(TargetLoad.wants_full_for(false, true, true, false), "no ride (the tutorial, --one-more-thing)")
	assert_true(TargetLoad.wants_full_for(true, false, true, false), "offline (tests, the menu)")


func test_the_host_waits_for_the_crew_at_the_black() -> void:
	assert_false(TargetLoad.may_arrive(false, 0, 0.0), "not before its own target is built")
	assert_true(TargetLoad.may_arrive(true, 0, 0.0), "built, and the crew has acked")
	assert_false(TargetLoad.may_arrive(true, 1, 3.0), "a player still building")
	assert_true(TargetLoad.may_arrive(true, 1, TargetLoad.LOAD_WAIT), "not forever: a slow client catches up like a late joiner")


func test_build_keys_know_the_stage() -> void:
	var key: String = HeistScript.build_key("bank", 4, "normal")
	assert_eq(HeistScript.stage_key(key, true), key, "the full target's key is the old one")
	assert_ne(HeistScript.stage_key(key, false), key, "the van-only level's is its own: its ack never shows the target's syncs")


func test_offline_builds_the_full_target_as_before() -> void:
	heist._swap_level("bank")
	assert_true(heist.level.full, "offline, as every other test expects")
	assert_eq(heist._current_build(), HeistScript.build_key("bank", heist.layout_seed, heist.difficulty))


func test_the_ride_level_is_quick_and_holds_only_the_van() -> void:
	for id: String in Levels.ORDER:
		heist._swap_level(id, heist.Build.RIDE)
		var lvl: Level = heist.level
		assert_false(lvl.full, id)
		assert_lt(lvl.build_ms, RIDE_BUILD_MAX_MS, "%s: the ride's level in %.1f ms" % [id, lvl.build_ms])
		assert_not_null(lvl.van_door, "%s: the van's door" % id)
		assert_eq(lvl.guards.size(), 0, "%s: no guards" % id)
		assert_eq(lvl.bags.size(), 0, "%s: no loot (nor the job's item)" % id)
		assert_ne(heist._current_build(), HeistScript.build_key(id, heist.layout_seed, heist.difficulty), "%s: its own build key" % id)
		gut.p("%s ride build: %.1f ms" % [id, lvl.build_ms])


## The van shows the same thing either way: the brief (but the score line, which
## comes from the loot), the job's line and the Grand Bank's routes.
func test_the_van_shows_the_same_brief_on_the_ride() -> void:
	for id: String in Levels.ORDER:
		for s: int in [0, 23548]:
			heist.layout_seed = s
			heist._swap_level(id, heist.Build.FULL)
			var full_brief: Array = _without_score_line(heist.brief())
			var full_job: String = heist.job_brief_line()
			var full_routes := str(heist.level.vault_routes()) if heist.level.has_method("vault_routes") else ""
			heist._swap_level(id, heist.Build.RIDE)
			assert_eq(str(_without_score_line(heist.brief())), str(full_brief), "%s seed %d: the brief" % [id, s])
			assert_eq(heist.job_brief_line(), full_job, "%s seed %d: the job's line" % [id, s])
			if full_routes != "":
				assert_eq(str(heist.level.vault_routes()), full_routes, "%s seed %d: the route board's routes" % [id, s])
	heist.layout_seed = 0


## The planning board's table (Planning.NO_OFFICE_DOOR) matches what the targets build.
func test_the_planning_table_matches_the_targets() -> void:
	for id: String in Levels.ORDER:
		heist._swap_level(id, heist.Build.FULL)
		assert_eq(heist.level.obstacles.has("office_door"), not id in Planning.NO_OFFICE_DOOR, "%s: an office door" % id)
		assert_not_null(heist.get_pay_phone(), "%s: a pay phone" % id)
		assert_not_null(heist.get_tape_recorder(), "%s: a tape recorder" % id)
		var planning: Planning = heist.get_node("Planning")
		var on_full := [planning.available("inside_man"), planning.available("phone_tap"), planning.available("cleaner")]
		heist._swap_level(id, heist.Build.RIDE)
		var on_ride := [planning.available("inside_man"), planning.available("phone_tap"), planning.available("cleaner")]
		assert_eq(on_ride, on_full, "%s: the same hires on the ride" % id)


## The score line comes from the loot: unknown on the first ride, then kept
## from the last full build of that layout.
func test_the_ride_keeps_the_score_line_of_the_last_build() -> void:
	heist.layout_seed = 4
	heist._score_lines.clear()
	heist._swap_level("bank", heist.Build.RIDE)
	assert_eq(heist.score_line(), 0, "never built: no loot to count")
	assert_true(heist._score_line_on_arrival(), "the brief says it's sized up on arrival")
	heist._swap_level("bank", heist.Build.FULL)
	var line: int = heist.score_line()
	assert_gt(line, 0)
	heist._swap_level("bank", heist.Build.RIDE)
	assert_eq(heist.score_line(), line, "the same layout's line on the next ride")
	assert_false(heist._score_line_on_arrival())
	heist.layout_seed = 0


func test_the_job_waits_for_the_full_target() -> void:
	heist._swap_level("bank", heist.Build.RIDE)
	assert_ne(heist.job_brief_line(), "", "the brief names the job")
	assert_null(heist.level.get_node_or_null("JobItem"), "but nothing is placed in the van-only level")
	heist._swap_level("bank", heist.Build.FULL)
	if heist.get_node("Job").current.kind == "item":
		assert_not_null(heist.level.get_node_or_null("JobItem"), "the full build places it")


## start_heist without the brake (--start-heist, dev runs) builds the target first.
func test_start_heist_builds_the_target_first() -> void:
	heist._swap_level("bank", heist.Build.RIDE)
	heist.reset_state()
	heist.start_heist()
	assert_true(heist.level.full, "built before CASING")
	assert_gt(heist.level.guards.size(), 0, "with its guards")
	heist.reset_state()


## A target with no job (High Street, #624 review) says so in its score line.
func test_the_score_line_names_the_job_only_where_there_is_one() -> void:
	for id: String in ["bank", "high_street"]:
		heist._swap_level(id, heist.Build.FULL)
		var line := ""
		for l in heist.brief():
			if I18n.show(l).contains("SCORE LINE"):
				line = I18n.show(l)
		assert_ne(line, "", "%s: a score line" % id)
		assert_eq(line.contains("the job"), not heist.level.jobs().is_empty(), "%s: %s" % [id, line])
	heist._swap_level("bank", heist.Build.FULL)


func _without_score_line(lines: Array) -> Array:
	return lines.filter(func(l) -> bool: return not str(l).contains("SCORE LINE"))


## The same target rebuilt (the brake's swap) paints its new van too (review of #555).
func test_a_rebuilt_target_paints_its_van() -> void:
	heist._swap_level("bank", heist.Build.FULL)
	heist._process(0.016)
	assert_ne(heist._painted, "", "painted")
	heist._swap_level("bank", heist.Build.FULL)
	assert_eq(heist._painted, "", "a new level: painted again on the next frame")
	heist._process(0.016)
	assert_eq(heist._painted, heist.van_paint + heist.level_id)
