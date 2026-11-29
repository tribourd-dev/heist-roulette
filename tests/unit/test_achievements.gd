extends GutTest
## Steam achievements (#90): the earning rules, the host's per-peer counters,
## and unlocking through SteamService against FakeSteam.

const AchievementsScript := preload("res://scripts/gameplay/achievements.gd")
const SteamServiceScript := preload("res://scripts/autoload/steam_service.gd")
const FakeSteam := preload("res://tests/unit/fake_steam.gd")


func _crew_win(over := {}) -> Dictionary:
	var f := {"role": "crew", "won": true, "alarm": true, "time_left": 40.0, "stats": {}, "rank_after": 1,
		"owned_count": Profile.STARTERS.size()}
	f.merge(over, true)
	return f


func test_list_has_15_to_25_with_names() -> void:
	assert_between(AchievementsScript.LIST.size(), 15, 25)
	for id: String in AchievementsScript.LIST:
		assert_eq(id, id.to_upper(), "Steam API names are upper case")
		assert_eq(AchievementsScript.LIST[id].size(), 2, id)


func test_every_listed_achievement_can_be_earned() -> void:
	# One heist that satisfies everything at once, per role.
	var crew := _crew_win({"alarm": false, "all_crew_escaped": true, "freed": true, "difficulty": "hard",
		"bags_secured": 5, "took_bag": true, "tied": 3, "drilled": true, "cameras_off": true,
		"targets_escaped": ["a"], "all_targets": ["a"], "objective_done": true, "objective_type": "loyal",
		"stats": {"escapes": 25, "objectives_done": 25, "saboteur_wins": 10}, "rank_after": 10,
		"owned_count": Profile.STARTERS.size() + 1})
	var got: Array[String] = AchievementsScript.earned(crew)
	got.append_array(AchievementsScript.earned(_crew_win({"time_left": 5.0, "objective_done": true, "objective_type": "chaos"})))
	got.append_array(AchievementsScript.earned(_crew_win({"alarm": true, "assault": true})))  # an escape during the police assault (#226)
	got.append_array(AchievementsScript.earned({"role": "saboteur", "won": true, "bags_secured": 1}))
	got.append_array(AchievementsScript.earned({"role": "saboteur", "won": false}))
	for id: String in AchievementsScript.LIST:
		assert_true(id in got, "%s is reachable" % id)


func test_ghost_needs_no_alarm_and_photo_finish_needs_one() -> void:
	assert_true("GHOST" in AchievementsScript.earned(_crew_win({"alarm": false})))
	assert_false("GHOST" in AchievementsScript.earned(_crew_win({"alarm": true})))
	assert_false("PHOTO_FINISH" in AchievementsScript.earned(_crew_win({"alarm": false, "time_left": 3.0})))
	assert_true("PHOTO_FINISH" in AchievementsScript.earned(_crew_win({"alarm": true, "time_left": 3.0})))


func test_crew_achievements_need_a_crew_win() -> void:
	var lost := AchievementsScript.earned(_crew_win({"won": false, "alarm": false, "difficulty": "hard"}))
	for id in ["FIRST_SCORE", "GHOST", "HARD_BOILED"]:
		assert_false(id in lost, id)
	var sab := AchievementsScript.earned({"role": "saboteur", "won": true})
	assert_false("FIRST_SCORE" in sab, "the saboteur winning isn't a crew escape")
	assert_true("INSIDE_JOB" in sab)


func test_objective_type_picks_loyal_or_chaos() -> void:
	assert_true("MODEL_EMPLOYEE" in AchievementsScript.earned(_crew_win({"objective_done": true, "objective_type": "loyal"})))
	assert_false("AGENT_OF_CHAOS" in AchievementsScript.earned(_crew_win({"objective_done": true, "objective_type": "loyal"})))
	assert_false("MODEL_EMPLOYEE" in AchievementsScript.earned(_crew_win({"objective_done": false, "objective_type": "loyal"})))


func test_host_counts_events_per_peer() -> void:
	var counts := {}
	for i in 5:
		AchievementsScript.count_event(counts, "bag_secured", {"by": 7})
	AchievementsScript.count_event(counts, "hostage_tied", {"by": 7})
	AchievementsScript.count_event(counts, "freed", {"id": 9, "by": 7})
	AchievementsScript.count_event(counts, "vault_cracked", {"by": 9})
	AchievementsScript.count_event(counts, "door_picked", {"by": 9})
	var f7 := AchievementsScript.facts_for(7, counts, {"alarm": true})
	var f9 := AchievementsScript.facts_for(9, counts, {"alarm": true})
	assert_eq(f7.bags_secured, 5)
	assert_eq(f7.tied, 1)
	assert_false(f7.freed)
	assert_true(f9.freed, "freed counts for the one who was freed")
	assert_true(f9.drilled)
	assert_true(f7.alarm, "shared facts merged in")
	assert_false(f7.has("role"), "facts never carry roles")


func test_unlock_goes_to_steam_and_stores() -> void:
	var svc = SteamServiceScript.new()
	add_child_autofree(svc)
	var fake = FakeSteam.new(FakeSteam.Hub.new(), 11, "Alice")
	svc.use_steam(fake)
	assert_true(svc.unlock_achievement("FIRST_SCORE"))
	assert_true(fake.achievements.get("FIRST_SCORE", false))
	assert_eq(fake.store_calls, 1)
	fake.known_achievements = ["FIRST_SCORE"]
	assert_false(svc.unlock_achievement("NOT_CONFIGURED"), "unknown to Steamworks (e.g. app 480)")
	assert_eq(svc.sync_achievements(["FIRST_SCORE", "NOT_CONFIGURED"]), 1)


func test_no_steam_is_harmless() -> void:
	var svc = SteamServiceScript.new()
	add_child_autofree(svc)
	svc.use_steam(null)
	assert_false(svc.unlock_achievement("FIRST_SCORE"))
	assert_eq(svc.sync_achievements(["FIRST_SCORE"]), 0)
