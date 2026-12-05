extends GutTest
## The job board's picker: the host presses E and picks the target from a list
## (JobPicker, JobListings) instead of cycling, one rebuild per pick; only the
## host, only at staging, synced exactly like set_level.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func before_each() -> void:
	Levels.all_levels = true  # picking between targets: the full roster (the launch board is just the bank)


func after_each() -> void:
	Demo.forced = false
	Levels.all_levels = false


func test_launch_board_lists_both_banks() -> void:
	Levels.all_levels = false
	var ids: Array[String] = []
	for e in JobListings.entries("bank"):
		ids.append(e.id)
	assert_eq(ids, ["grand_bank", "high_street", "bank"] as Array[String], "the launch job board (Levels.LAUNCH): the Head Office headline, High Street, then the Branch Office")


func _heist() -> Node:
	var heist = HeistScript.new()
	add_child_autofree(heist)
	return heist


func _picker() -> JobPicker:
	var p := JobPicker.new()
	add_child_autofree(p)
	return p


# --- Listings -------------------------------------------------------------------

func test_every_target_has_a_listing() -> void:
	for id in Levels.ALL:
		assert_true(JobListings.LISTINGS.has(id), "%s has a pitch and storeys" % id)
		var e := JobListings.entry(id, "bank")
		assert_eq(e.id, id)
		assert_ne(e.name, "", id)
		assert_ne(e.pitch, "", id)
		assert_between(e.storeys, 1, 6, id)
	assert_eq(JobListings.entry("bank", "bank").current, true)
	assert_eq(JobListings.entry("jewelry", "bank").current, false)


func test_ways_in_come_from_the_level() -> void:
	var lvl := Levels.create("bank")
	assert_eq(JobListings.entry("bank", "").ways_in, lvl.approaches().size())
	assert_gt(JobListings.entry("bank", "").ways_in, 1, "the bank has several ways in (#259)")
	lvl.free()


func test_entries_follow_the_board() -> void:
	var ids: Array[String] = []
	for e in JobListings.entries("casino"):
		ids.append(e.id)
	assert_eq(ids, Levels.available())
	assert_eq(JobPicker.current_index(JobListings.entries("casino")), Levels.available().find("casino"))
	assert_eq(JobPicker.current_index(JobListings.entries("training")), -1, "the warehouse isn't on the board")


func test_demo_lists_only_the_bank() -> void:
	Demo.forced = true
	var ids: Array[String] = []
	for e in JobListings.entries("bank"):
		ids.append(e.id)
	assert_eq(ids, ["bank"] as Array[String])


func test_cleared_targets_come_from_the_profile() -> void:
	assert_eq(JobListings.cleared_from({}), [], "a fresh profile has cleared nothing")
	assert_eq(JobListings.cleared_from({"achievement_progress": {"targets_escaped": ["bank", "museum"]}}), ["bank", "museum"])
	assert_eq(JobListings.cleared_from({"achievement_progress": "junk"}), [], "a damaged save doesn't crash the board")
	var e := JobListings.entries("bank", ["museum"])
	for x in e:
		assert_eq(x.cleared, x.id == "museum", x.id)
	var p := _picker()
	p.open(e, "Normal")
	assert_not_null(p.card("museum").get_node_or_null("Cleared"), "shown in words on the card")
	assert_null(p.card("bank").get_node_or_null("Cleared"))


func test_facts_line() -> void:
	assert_eq(JobListings.facts(4, 7), "4 storeys · 7 ways in")
	assert_eq(JobListings.facts(1, 0), "One storey", "no ways in listed: no count")
	assert_eq(JobListings.facts(5, 1), "5 storeys · one way in")


# --- The panel ------------------------------------------------------------------

func test_layout_rules() -> void:
	assert_eq(JobPicker.columns_for(950), 2)
	assert_eq(JobPicker.columns_for(700), 1, "narrow (UI scale 1.5 at 720p): one column")
	assert_eq(JobPicker.panel_size(Vector2(1920, 1080)), JobPicker.MAX_SIZE)
	var small := JobPicker.panel_size(Vector2(853, 480))
	assert_true(small.x <= 853 - 2 * JobPicker.EDGE and small.y <= 480 - 2 * JobPicker.EDGE, "fits the screen")


func test_open_lists_marks_and_focuses_the_current_target() -> void:
	var p := _picker()
	p.open(JobListings.entries("depot"), "Normal")
	assert_true(p.visible)
	assert_eq(p.ids(), Levels.available())
	await wait_process_frames(2)
	assert_eq(p.focused_id(), "depot", "focus starts on the loaded job")
	assert_not_null(p.card("depot").get_node_or_null("Tag"), "the current job is marked in words")
	assert_null(p.card("bank").get_node_or_null("Tag"))
	for id in Levels.available():
		var c := p.card(id)
		var name_l := c.get_node("Name") as Label
		var facts := c.get_node("Facts") as Label
		assert_true(name_l.text != "" and facts.text != "", id)
		assert_true(facts.position.y + facts.size.y <= c.custom_minimum_size.y, "%s's lines fit its card" % id)
		# The banks' long names (stage 6, K45): wrapped in full, never cut short.
		assert_eq(name_l.text_overrun_behavior, TextServer.OVERRUN_NO_TRIMMING, "%s: its name isn't trimmed" % id)
		assert_ne(name_l.autowrap_mode, TextServer.AUTOWRAP_OFF, "%s: its name wraps" % id)
		assert_lte(name_l.position.y + name_l.size.y, facts.position.y, "%s: the name's lines sit above the rest" % id)


func test_pick_emits_and_closes() -> void:
	var p := _picker()
	watch_signals(p)
	p.open(JobListings.entries("bank"), "Normal")
	p.card("museum").pressed.emit()
	assert_signal_emitted_with_parameters(p, "picked", ["museum"])
	assert_signal_emitted(p, "closed")
	assert_false(p.visible)


func test_cancel_closes_without_a_pick() -> void:
	var p := _picker()
	watch_signals(p)
	p.open(JobListings.entries("bank"), "Normal")
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	p._input(ev)
	assert_false(p.visible)
	assert_signal_emitted(p, "closed")
	assert_signal_not_emitted(p, "picked")


func test_reopen_rebuilds_cards() -> void:
	var p := _picker()
	p.open(JobListings.entries("bank"), "Normal")
	p.close()
	p.open(JobListings.entries("jewelry"), "Hard")
	await wait_process_frames(1)
	assert_eq(p._grid.get_child_count(), Levels.available().size(), "the old cards are gone")
	assert_not_null(p.card("jewelry").get_node_or_null("Tag"))


# --- Host-only rule and sync ----------------------------------------------------------

func test_only_the_host_at_staging_may_pick() -> void:
	assert_true(HeistScript.job_pick_ok(1, 1, true, "jewelry", "bank"))
	assert_false(HeistScript.job_pick_ok(2, 1, true, "jewelry", "bank"), "a client can't")
	assert_false(HeistScript.job_pick_ok(1, 1, false, "jewelry", "bank"), "not mid-heist")
	assert_false(HeistScript.job_pick_ok(1, 1, true, "bank", "bank"), "the loaded job again: no rebuild")
	assert_false(HeistScript.job_pick_ok(1, 1, true, "training", "bank"), "not on the board")
	assert_false(HeistScript.job_pick_ok(1, 1, true, "nope", "bank"))
	Demo.forced = true
	assert_false(HeistScript.job_pick_ok(1, 1, true, "jewelry", "bank"), "the demo is bank only")


func test_never_out_of_the_tutorial_warehouse() -> void:
	assert_false(HeistScript.job_pick_ok(1, 1, true, "bank", "training"), "training isn't on the board")
	var heist := _heist()
	heist.set_level("training")
	assert_eq(heist.get_interaction("job_board", 1), {}, "no picker in the warehouse")
	assert_false("picks the job" in (heist.get_node("JobLabel") as Label3D).text)
	heist.request_job("bank")
	assert_eq(heist.level_id, "training")


func test_instant_offers_need_a_fresh_press() -> void:
	var PlayerScript := preload("res://scripts/gameplay/player.gd")
	assert_false(PlayerScript.hold_fires(0.0, 0.0, false), "E up: nothing")
	assert_false(PlayerScript.hold_fires(0.2, 0.0, false), "E held while turning onto the board: nothing")
	assert_true(PlayerScript.hold_fires(0.0, 0.0, true), "a fresh press opens it")
	assert_false(PlayerScript.hold_fires(0.4, 0.5, true), "holds still take their time")
	assert_true(PlayerScript.hold_fires(0.5, 0.5, false))


func test_demo_says_more_jobs_exist() -> void:
	Demo.forced = true
	var p := _picker()
	p.open(JobListings.entries("bank"), "Normal")
	assert_eq(p.ids(), ["bank"] as Array[String])
	assert_string_contains(p._subtitle.text, "full game")


func test_board_prompts() -> void:
	var heist := _heist()
	assert_eq(heist.get_interaction("job_board", 1), {"prompt": "Pick the job", "time": 0.0})
	var crew: Dictionary = heist.get_interaction("job_board", 2)
	assert_eq(crew.prompt, "The host picks the job")
	assert_true(crew.info_only, "read-only for the crew")
	heist.start_heist()
	assert_eq(heist.get_interaction("job_board", 1), {}, "nothing to pick once the job's on")


func test_request_job_switches_once_and_syncs_like_set_level() -> void:
	var heist := _heist()
	var before: Level = heist.level
	heist.request_job("bank")
	assert_eq(heist.level, before, "the loaded job: no rebuild")
	heist.request_job("marina")
	assert_eq(heist.level_id, "marina", "straight there, one rebuild")
	assert_ne(heist.level, before)
	assert_eq(heist._current_build(), HeistScript.build_key("marina", heist.layout_seed, heist.difficulty),
		"clients ack the new build key (session check C)")
	for sync in heist._level_syncs():
		assert_false(sync.public_visibility, "hidden from each client until it re-acks")
	heist.start_heist()
	heist.request_job("bank")
	assert_eq(heist.level_id, "marina", "no switching mid-heist")
