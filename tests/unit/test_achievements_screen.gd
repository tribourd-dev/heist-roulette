extends GutTest
## The Achievements screen (#277): every achievement with its name, what to do,
## locked or unlocked, and progress for the counted ones, from the local profile
## (no Steam needed); this week's challenges under it; reachable from the main
## menu and the Locker.

const MainMenuScript := preload("res://scripts/ui/main_menu.gd")


func _profile() -> Dictionary:
	var d := {"achievements": ["FIRST_SCORE", "GHOST"], "xp": 0,
		"stats": {"escapes": 7, "saboteur_wins": 2, "objectives_done": 30},
		"achievement_progress": {"targets_escaped": ["bank", "jewelry"]}}
	return d


func test_every_achievement_has_a_row() -> void:
	var rows := AchievementsScreen.rows(_profile())
	assert_eq(rows.size(), Achievements.LIST.size())
	for r: Dictionary in rows:
		assert_ne(str(r.name), "")
		assert_ne(str(r.text), "")


func _row(id: String) -> Dictionary:
	for r: Dictionary in AchievementsScreen.rows(_profile()):
		if r.id == id:
			return r
	return {}


func test_locked_and_unlocked() -> void:
	assert_true(_row("GHOST").unlocked)
	assert_false(_row("HOT_EXIT").unlocked)


func test_progress_for_counted_ones() -> void:
	assert_eq(_row("CAREER_CRIMINAL").progress, "7/25")
	assert_eq(_row("MASTERMIND").progress, "2/10")
	assert_eq(_row("OVERACHIEVER").progress, "25/25", "capped at the target")
	assert_eq(_row("MADE_MAN").progress, "1/10", "rank 1 at 0 XP")
	assert_eq(_row("GHOST").progress, "", "a one-off has no counter")


func test_unlocked_count_line() -> void:
	assert_string_contains(AchievementsScreen.summary(_profile()), "2/%d" % Achievements.LIST.size())


func test_the_screen_lists_them_and_the_challenges() -> void:
	var s := AchievementsScreen.new()
	add_child_autofree(s)
	await wait_process_frames(1)
	var text := ""
	for l in s.find_children("*", "Label", true, false):
		text += (l as Label).text + "\n"
	assert_string_contains(text, "Career Criminal")
	assert_string_contains(text, "THIS WEEK'S CHALLENGES")


func test_main_menu_has_achievements_and_shows_the_challenges() -> void:
	var menu = MainMenuScript.new()
	add_child_autofree(menu)
	await wait_process_frames(1)
	var found := false
	var text := ""
	for b in menu.find_children("*", "Button", true, false):
		found = found or (b as Button).text == "Achievements"
	for l in menu.find_children("*", "Label", true, false):
		text += (l as Label).text + "\n"
	assert_true(found, "a menu button")
	assert_string_contains(text, "THIS WEEK'S CHALLENGES", "the menu shows this week's three")


func test_the_locker_has_achievements() -> void:
	var lk := Locker.new()
	add_child_autofree(lk)
	await wait_process_frames(1)
	var found := false
	for b in lk.find_children("*", "Button", true, false):
		found = found or (b as Button).text == "Achievements"
	assert_true(found)


func test_world_tour_counts_the_targets_on_offer() -> void:
	# The profile escaped from the bank and the jewellers: on the launch board (the
	# two banks, stage 6) that's one of the two on offer.
	var escaped := ["bank", "jewelry"].filter(func(t: String) -> bool: return t in Levels.available()).size()
	assert_eq(_row("WORLD_TOUR").progress, "%d/%d" % [escaped, Levels.available().size()])


func test_a_broken_save_doesnt_break_the_screen() -> void:
	var rows := AchievementsScreen.rows({"achievements": "oops", "achievement_progress": 5, "stats": []})
	assert_eq(rows.size(), Achievements.LIST.size())


func test_the_menu_list_refreshes() -> void:
	var menu = MainMenuScript.new()
	add_child_autofree(menu)
	await wait_process_frames(1)
	var label := menu.find_child("WeeklyChallenges", true, false) as Label
	label.text = "stale"
	Profile.changed.emit()
	assert_ne(label.text, "stale", "redrawn when the profile changes")
