extends GutTest
## Weekly challenges (#277): a data list of at least 12, three active a week
## (the same for everyone, from the week number), each with a completion rule
## over the heist's facts (the ones Achievements gathers) and a reward.

const C := preload("res://scripts/gameplay/challenges.gd")


func test_enough_challenges_each_well_formed() -> void:
	assert_gte(C.LIST.size(), 12)
	for id: String in C.LIST:
		var d: Dictionary = C.LIST[id]
		assert_ne(str(d.get("name", "")), "", id)
		assert_ne(str(d.get("text", "")), "", id)
		assert_between(int(d.get("cash", 0)), 1000, 3000, "%s cash" % id)
		assert_between(int(d.get("xp", 0)), 100, 300, "%s xp" % id)


func test_weeks_start_on_monday() -> void:
	# 2026-11-30 is a Monday, 2026-11-29 a Sunday (UTC).
	var mon := int(Time.get_unix_time_from_datetime_string("2026-11-30T00:00:00"))
	var sun := int(Time.get_unix_time_from_datetime_string("2026-11-29T23:59:59"))
	var next_sun := int(Time.get_unix_time_from_datetime_string("2026-12-06T23:59:59"))
	assert_eq(C.week_of(mon), C.week_of(next_sun), "Monday to Sunday is one week")
	assert_eq(C.week_of(sun) + 1, C.week_of(mon), "a new week on Monday")


func test_three_distinct_active_and_the_same_for_everyone() -> void:
	for w in [2900, 2901, 2902, 3000]:
		var a := C.active_for(w)
		assert_eq(a.size(), 3)
		assert_ne(a[0], a[1])
		assert_ne(a[1], a[2])
		assert_ne(a[0], a[2])
		assert_eq(a, C.active_for(w), "deterministic")
		for id in a:
			assert_true(C.LIST.has(id))


func test_the_set_rotates() -> void:
	var seen := {}
	for w in range(2900, 2930):
		for id in C.active_for(w):
			seen[id] = true
	assert_gt(seen.size(), 10, "over 30 weeks most challenges come round")
	assert_ne(C.active_for(2900), C.active_for(2901))


func test_a_forced_challenge_is_active() -> void:
	var a := C.active_for(2900, "bonk_bonk")
	assert_true("bonk_bonk" in a)
	assert_eq(a.size(), 3)


## A crew win with nothing else going on.
func _win(extra := {}) -> Dictionary:
	var f := {"role": "crew", "won": true, "alarm": false, "assault": false, "difficulty": "normal",
		"bags_secured": 0, "tied": 0, "took_bag": false, "drilled": false, "cameras_off": false,
		"takedowns": 0, "punch_kos": 0, "released": 0, "all_crew_escaped": false, "time_left": 60.0,
		"objective_done": false}
	f.merge(extra, true)
	return f


func test_each_rule() -> void:
	var cases := {
		"ghost_run": [_win(), _win({"alarm": true})],
		"hard_boiled": [_win({"difficulty": "hard"}), _win()],
		"crowd_control": [_win({"tied": 3, "won": false}), _win({"tied": 2})],
		"heavy_lifter": [_win({"bags_secured": 3}), _win({"bags_secured": 2})],
		"clean_hands": [_win(), _win({"takedowns": 1})],
		"hot_exit": [_win({"assault": true, "alarm": true}), _win({"alarm": true})],
		"photo_finish": [_win({"alarm": true, "time_left": 5.0}), _win({"alarm": true, "time_left": 20.0})],
		"lights_out": [_win({"cameras_off": true}), _win()],
		"safecracker": [_win({"drilled": true}), _win({"drilled": true, "won": false})],
		"inside_job": [{"role": "saboteur", "won": true}, {"role": "saboteur", "won": false}],
		"model_employee": [_win({"objective_done": true, "won": false}), _win()],
		"all_aboard": [_win({"all_crew_escaped": true}), _win()],
		"pass_it_on": [_win({"took_bag": true, "won": false}), _win()],
		"bonk_bonk": [_win({"punch_kos": 2, "won": false}), _win({"punch_kos": 1})],
		"negotiator": [_win({"released": 1, "won": false}), _win()],
	}
	for id: String in cases:
		assert_true(C.LIST.has(id), id)
		assert_true(C.met(id, cases[id][0]), "%s: met" % id)
		assert_false(C.met(id, cases[id][1]), "%s: not met" % id)
	for id: String in C.LIST:
		assert_true(cases.has(id), "%s has a rule test" % id)


func test_clean_hands_needs_no_punch_knock_outs_either() -> void:
	assert_false(C.met("clean_hands", _win({"punch_kos": 1})))


func test_newly_done_only_counts_active_and_not_yet_done() -> void:
	var f := _win({"tied": 3, "bags_secured": 3})
	var got := C.newly_done(f, ["crowd_control", "heavy_lifter", "ghost_run"], ["heavy_lifter"])
	assert_eq(got, ["crowd_control", "ghost_run"] as Array[String], "heavy lifter was done already this week")


func test_reward_line() -> void:
	var line := C.done_line("ghost_run")
	assert_string_contains(line, C.LIST.ghost_run.name)
	assert_string_contains(line, "$")
	assert_string_contains(line, "XP")


# --- The profile (v2), the facts, the results line, the dev flag ---

const ProfileScript := preload("res://scripts/autoload/profile.gd")


func test_a_v1_save_migrates_to_v2_with_no_challenges_done() -> void:
	var v1 := {"version": 1, "name": "Ace", "xp": 1200, "cash": 5400, "owned": ["mask_plain"],
		"equipped": {"mask": "mask_plain"}, "stats": {"heists": 4}, "achievements": ["FIRST_SCORE"],
		"something_newer": 7}
	var m := ProfileScript.migrate(v1)
	assert_eq(m.version, 2)
	assert_eq(m.challenges, {"week": -1, "done": []}, "nothing done yet")
	assert_eq(m.xp, 1200, "nothing lost")
	assert_eq(m.cash, 5400)
	assert_eq(m.achievements, ["FIRST_SCORE"])
	assert_eq(m.something_newer, 7, "unknown keys survive")


func test_a_broken_challenges_entry_loads_as_fresh() -> void:
	var m := ProfileScript.migrate({"version": 2, "challenges": "nonsense"})
	assert_eq(m.challenges, {"week": -1, "done": []})
	m = ProfileScript.migrate({"version": 2, "challenges": {"week": "x", "done": 5}})
	assert_eq(m.challenges, {"week": -1, "done": []})


func test_done_resets_on_a_new_week() -> void:
	var d := {"challenges": {"week": 10, "done": ["ghost_run"]}}
	assert_eq(ProfileScript.challenges_done_in(d, 10), ["ghost_run"])
	assert_eq(ProfileScript.challenges_done_in(d, 11), [], "last week's don't count")


func test_completing_pays_once_a_week() -> void:
	var d := ProfileScript.fresh()
	assert_true(ProfileScript.record_challenge(d, "ghost_run", 12))
	assert_eq(d.cash, C.LIST.ghost_run.cash)
	assert_eq(d.xp, C.LIST.ghost_run.xp)
	assert_false(ProfileScript.record_challenge(d, "ghost_run", 12), "once a week")
	assert_eq(d.cash, C.LIST.ghost_run.cash, "paid once")
	assert_true(ProfileScript.record_challenge(d, "ghost_run", 13), "again next week")


func test_new_facts_counted() -> void:
	var counts := {}
	Achievements.count_event(counts, "takedown", {"by": 5, "target": "guard:G", "silent": true})
	Achievements.count_event(counts, "punched", {"by": 5, "target": "civ:C", "kind": "civilian", "result": "ko"})
	Achievements.count_event(counts, "punched", {"by": 5, "target": "", "kind": "whiff", "result": "none"})
	Achievements.count_event(counts, "hostage_released", {"by": 5, "civilian": "C"})
	var f := Achievements.facts_for(5, counts, {})
	assert_eq(f.takedowns, 1, "a punch knock-out also sends a takedown event; counted once as a takedown")
	assert_eq(f.punch_kos, 1, "a whiff isn't a knock-out")
	assert_eq(f.released, 1)


func test_results_lines_for_unlocks() -> void:
	var lines := ResultsScreen.format_unlocks(["GHOST"] as Array[String], ["ghost_run"] as Array[String])
	assert_eq(lines.size(), 3, "a heading, the achievement, the challenge")
	assert_string_contains(lines[1], "Ghost")
	assert_string_contains(lines[2], "Challenge complete")
	assert_eq(ResultsScreen.format_unlocks([] as Array[String], [] as Array[String]).size(), 0)


func test_parse_dev_challenge() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray(["--challenge=ghost_run"])).challenge, "ghost_run")
	assert_eq(Network.parse_dev_args(PackedStringArray([])).challenge, "")


# --- Review fixes ---

func test_no_challenges_in_the_tutorial_or_the_practice_warehouse() -> void:
	assert_false(C.counts_here({"level": "training"}), "the warehouse is practice")
	assert_false(C.counts_here({"level": "bank", "tutorial": true}))
	assert_true(C.counts_here({"level": "bank"}))


func test_challenge_names_differ_from_achievement_names() -> void:
	var ach := {}
	for id: String in Achievements.LIST:
		ach[Achievements.LIST[id][0]] = true
	for id: String in C.LIST:
		assert_false(ach.has(C.LIST[id].name), "%s: its own name, not an achievement's" % id)


func test_clean_hands_counts_every_knock_out() -> void:
	var counts := {}
	Achievements.count_event(counts, "tased", {"by": 5, "target": "guard:G"})
	Achievements.count_event(counts, "civilian_bonked", {"by": 5, "civilian": "C", "what": "bag"})
	var f := Achievements.facts_for(5, counts, {})
	assert_eq(f.knockouts, 2)
	assert_false(C.met("clean_hands", _win({"knockouts": 1})), "a taser or a thrown bag isn't clean")


func test_punching_teammates_doesnt_count_for_bonk_bonk() -> void:
	var counts := {}
	Achievements.count_event(counts, "punched", {"by": 5, "target": "player:6", "kind": "crew", "result": "ko"})
	assert_eq(Achievements.facts_for(5, counts, {}).punch_kos, 0, "no farming on friends")


func test_a_newer_save_and_a_float_week_load() -> void:
	var m := ProfileScript.migrate({"version": 3, "challenges": {"week": 2900.0, "done": ["ghost_run"], "streak": 4}})
	assert_eq(m.version, 3, "a newer save keeps its version")
	assert_eq(m.challenges.week, 2900)
	assert_eq(m.challenges.done, ["ghost_run"])
	assert_eq(m.challenges.get("streak"), 4, "keys a newer version added inside survive")


func test_record_keeps_extra_keys() -> void:
	var d := ProfileScript.fresh()
	d.challenges["streak"] = 2
	ProfileScript.record_challenge(d, "ghost_run", 5)
	assert_eq(d.challenges.get("streak"), 2)


func test_broken_achievement_entries_are_repaired() -> void:
	var m := ProfileScript.migrate({"version": 2, "achievements": "oops", "achievement_progress": 3})
	assert_eq(m.achievements, [])
	assert_eq(m.achievement_progress, {})


func test_the_payout_shows_the_bonus() -> void:
	var p := {"cash_total": 5000, "xp_total": 400, "rank_before": 1, "rank_after": 1, "xp": 100, "total": 1000, "lines": []}
	var q := ResultsScreen.with_bonus(p, 2000, 300)
	assert_eq(q.cash_total, 7000, "the bank line counts the challenge money")
	assert_eq(q.xp_total, 700)
	assert_eq(q.rank_after, Progression.rank_for(700))
