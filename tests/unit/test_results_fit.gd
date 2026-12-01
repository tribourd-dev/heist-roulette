extends GutTest
## The results screen always fits the window: a long body (a big payout, a
## large interface size) scrolls, and the title and buttons stay on screen.

var rs: ResultsScreen


func before_each() -> void:
	rs = preload("res://scenes/ui/results_screen.tscn").instantiate()
	add_child_autofree(rs)
	await wait_physics_frames(1)


func _fill(lines: int) -> void:
	var players := []
	for i in 4:
		players.append({"id": i + 1, "name": "Player %d" % (i + 1), "status": I18n.pack("escaped")})
	var payout := []
	for i in lines:
		payout.append(["Line %d" % i, 100])
	rs.set_payout({"lines": payout, "total": 100 * lines, "xp": 10, "rank_before": 1, "rank_after": 1, "xp_total": 10, "cash_total": 1000})
	rs.show_result(true, true)
	rs.update_body(I18n.pack("Clean getaway! The crew escaped with $%s.", ["7,500"]), players)
	await wait_process_frames(4)


func test_a_huge_body_still_fits_and_scrolls() -> void:
	await _fill(90)
	var screen: Rect2 = rs.get_viewport_rect()
	var box: Control = rs.body_box()
	assert_true(screen.encloses(box.get_global_rect()), "box %s inside %s" % [box.get_global_rect(), screen])
	assert_true(rs.body_scroll().get_v_scroll_bar().visible, "the body scrolls")


func test_a_short_body_doesnt_scroll() -> void:
	await _fill(1)
	assert_false(rs.body_scroll().get_v_scroll_bar().visible)
	assert_true(rs.get_viewport_rect().encloses(rs.body_box().get_global_rect()))


func test_captions_at_the_top_never_cover_the_title() -> void:
	var cap := Captions.new()
	add_child_autofree(cap)
	cap.dock_top(true)
	for i in Captions.MAX_LINES:
		cap.add_line("[Police sirens all around %d]" % i)  # distinct: the same line would merge
	await _fill(90)  # a body long enough to push the title as high as it goes
	assert_eq(cap.line_texts().size(), Captions.MAX_LINES_TOP, "docked over the results: two lines at most")
	var title: Control = rs.body_box().get_child(0)
	assert_lte(cap.get_global_rect().end.y, title.get_global_rect().position.y,
		"captions %s above the title %s" % [cap.get_global_rect(), title.get_global_rect()])


func _key(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


func test_gamepad_and_keys_can_scroll_a_long_body() -> void:
	await _fill(90)
	var s := rs.body_scroll()
	assert_eq(s.focus_mode, Control.FOCUS_ALL, "in the focus chain when it scrolls")
	s.gui_input.emit(_key("ui_down"))
	assert_gt(s.scroll_vertical, 0, "down scrolls")
	s.gui_input.emit(_key("ui_up"))
	assert_eq(s.scroll_vertical, 0, "up scrolls back")


func test_a_short_body_is_not_a_focus_stop() -> void:
	await _fill(1)
	assert_eq(rs.body_scroll().focus_mode, Control.FOCUS_NONE)


# --- First impression: a typical result fits without scrolling ---------------

## A full crew's reveal with objectives and a typical payout, at `size`.
## `long_names`: Steam-length names (32 characters), standing in for longer
## translations too (German and French lines run about a third longer).
func _typical_at(size: Vector2i, long_names := false) -> ResultsScreen:
	var vp := SubViewport.new()
	vp.size = size
	add_child_autofree(vp)
	var r: ResultsScreen = preload("res://scenes/ui/results_screen.tscn").instantiate()
	vp.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var players := []
	for i in 4:
		var who := ("The Extremely Sneaky Player %d" % (i + 1)).rpad(32, "x") if long_names else "Player %d" % (i + 1)
		players.append({"id": i + 1, "name": who, "status": I18n.pack("escaped")})
	r.set_reveal({"winner": "crew", "saboteur": 4,
		"objectives": {1: "jewel_runner", 2: "ghost", 3: "vault_cracker"}, "completed": {1: true, 2: false, 3: true}})
	r.set_payout({"lines": [["Your cut (the job wasn't done: half)", 1000], ["Heist finished", 500], ["Clean run", 250]],
		"total": 1750, "xp": 400, "rank_before": 1, "rank_after": 2, "xp_total": 900, "cash_total": 12500})
	r.show_result(true, true)
	var text := "%s\n%s\n%s" % [I18n.pack("Clean getaway! The crew escaped with $%s.", ["7,500"]),
		I18n.pack("Difficulty: %s", ["Normal"]), I18n.pack("The job: %s", ["The tiara ✗"])]
	r.update_body(text, players)
	await wait_process_frames(4)
	return r


func test_a_typical_result_fits_without_scrolling() -> void:
	# 1280x720 and 1920x1080 at UI scale 1, and 1280x720 at UI scale 1.5 (853x480 of layout).
	for s in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(853, 480)]:
		var r := await _typical_at(s)
		assert_false(r.body_scroll().get_v_scroll_bar().visible, "%s: no scroll bar" % s)
		assert_true(Rect2(Vector2.ZERO, Vector2(s)).encloses(r.body_box().get_global_rect()),
			"%s: %s on screen" % [s, r.body_box().get_global_rect()])
		var cols := r.columns()
		assert_false((cols[0].text + cols[1].text).contains("Layout"), "%s: no layout seed for players" % s)
		assert_string_contains(cols[1].text, "Bank: $12,500", "%s: the payout column" % s)


func test_the_reveal_and_payout_sit_side_by_side() -> void:
	var r := await _typical_at(Vector2i(1280, 720))
	var cols := r.columns()
	assert_string_contains(cols[0].text, "Crack the vault yourself.")
	assert_string_starts_with(cols[1].text, "Clean getaway!")
	assert_lt(cols[0].get_global_rect().end.x, cols[1].get_global_rect().position.x + 0.5, "reveal left, payout right")


func test_long_names_still_fit_at_ui_scale_one_and_a_half() -> void:
	var r := await _typical_at(Vector2i(853, 480), true)
	assert_false(r.body_scroll().get_v_scroll_bar().visible, "no scroll bar with long names")
	assert_true(Rect2(0, 0, 853, 480).encloses(r.body_box().get_global_rect()))



# --- The blooper reel and crew awards ----------------------------------------

## A reveal's reel: five full-length lines and an award for each of the four.
func _reel() -> Dictionary:
	var lines := PackedStringArray()
	for i in BlooperReel.MAX_LINES:
		lines.append(I18n.pack("%s got cuffed %s times and freed %s times.", ["Sneaky Play…", 10 + i, 12]).rpad(BlooperReel.LINE_MAX + 4, "!"))
	return {"lines": lines, "awards": {1: "Suspiciously Helpful", 2: "Extra Pair of Hands", 3: "Along for the Ride", 4: "Butterfingers"}}


func _typical_with_reel(size: Vector2i, long_names := false) -> ResultsScreen:
	var r := await _typical_at(size, long_names)
	var reveal := {"winner": "crew", "saboteur": 4, "reel": _reel(),
		"objectives": {1: "jewel_runner", 2: "ghost", 3: "vault_cracker"}, "completed": {1: true, 2: false, 3: true}}
	r.set_reveal(reveal)
	var players := []
	for i in 4:
		var who := ("The Extremely Sneaky Player %d" % (i + 1)).rpad(32, "x") if long_names else "Player %d" % (i + 1)
		players.append({"id": i + 1, "name": who, "status": I18n.pack("escaped")})
	r.update_body("%s\n%s\n%s" % [I18n.pack("Clean getaway! The crew escaped with $%s.", ["7,500"]),
		I18n.pack("Difficulty: %s", ["Normal"]), I18n.pack("The job: %s", ["The tiara ✗"])], players)
	await wait_process_frames(4)
	return r


func test_a_result_with_the_reel_and_awards_fits_without_scrolling() -> void:
	for s in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(853, 480)]:
		var r := await _typical_with_reel(s)
		assert_false(r.body_scroll().get_v_scroll_bar().visible, "%s: no scroll bar" % s)
		assert_true(Rect2(Vector2.ZERO, Vector2(s)).encloses(r.body_box().get_global_rect()),
			"%s: %s on screen" % [s, r.body_box().get_global_rect()])
		assert_gte(r.reel_labels().size(), ResultsScreen.REEL_MIN, "%s: at least three reel lines" % s)
		assert_string_contains(r.columns()[0].text, "Player 1 “Suspiciously Helpful” — escaped", "%s: the award by the name" % s)
		var screen := Rect2(Vector2.ZERO, Vector2(s))
		for l in r.reel_labels():
			assert_true(screen.encloses(l.get_global_rect()), "%s: reel line %s on screen" % [s, l.get_global_rect()])
		assert_lt(r.columns()[0].get_global_rect().end.y, r.reel_labels()[0].get_global_rect().position.y + 0.5,
			"%s: the reel sits under the crew" % s)


func test_the_whole_reel_shows_at_720p_and_1080p() -> void:
	for s in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var r := await _typical_with_reel(s)
		assert_eq(r.reel_labels().size(), BlooperReel.MAX_LINES, "%s: all five lines" % s)


func test_the_reel_with_long_names_fits_at_ui_scale_one_and_a_half() -> void:
	var r := await _typical_with_reel(Vector2i(853, 480), true)
	assert_true(Rect2(0, 0, 853, 480).encloses(r.body_box().get_global_rect()), "title and buttons stay on screen")
	# 32-character names, the longest awards and the reel at UI scale 1.5 is the
	# one case that may scroll (by under a line); the reel is still all on show.
	assert_true(r.body_scroll().get_global_rect().encloses(r.reel_labels()[0].get_global_rect()), "the reel's first line shows without scrolling")
	assert_gte(r.reel_labels().size(), ResultsScreen.REEL_MIN)


func test_reel_lines_appear_one_by_one_and_can_be_skipped() -> void:
	var r := await _typical_with_reel(Vector2i(1280, 720))
	var labels := r.reel_labels()
	assert_lt(r.reel_shown(), labels.size(), "not all at once")
	var places := []
	for l in labels:
		places.append(l.get_global_rect())
	await wait_seconds(ResultsScreen.REEL_DELAY + ResultsScreen.REEL_STEP * 1.5)
	assert_between(r.reel_shown(), 1, labels.size() - 1, "some lines in, some to come")
	assert_gt(labels[0].modulate.a, 0.0, "the first line shows")
	assert_eq(labels[labels.size() - 1].modulate.a, 0.0, "the last one doesn't yet")
	r.skip_reel()
	assert_eq(r.reel_shown(), labels.size(), "a skip shows the rest")
	assert_eq(labels[labels.size() - 1].modulate.a, 1.0)
	await wait_process_frames(2)
	for i in labels.size():
		assert_eq(labels[i].get_global_rect(), places[i], "line %d never moved" % i)


func test_play_again_works_while_the_reel_runs() -> void:
	rs.set_reveal({"winner": "crew", "saboteur": -1, "objectives": {}, "reel": _reel()})
	await _fill(1)
	watch_signals(rs)
	assert_lt(rs.reel_shown(), BlooperReel.MAX_LINES, "the reel is still running")
	var play: Button = rs.find_children("", "Button", true, false)[0]
	assert_true(play.visible and not play.disabled)
	play.pressed.emit()
	assert_signal_emitted(rs, "play_again_pressed")


func test_a_new_heist_clears_the_reel() -> void:
	rs.set_reveal({"winner": "crew", "saboteur": -1, "objectives": {}, "reel": _reel()})
	await _fill(1)
	assert_eq(rs.reel_labels().size(), BlooperReel.MAX_LINES)
	rs.clear_reveal()
	await wait_process_frames(2)
	assert_eq(rs.reel_labels().size(), 0)
