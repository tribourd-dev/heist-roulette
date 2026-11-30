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
	await _fill(40)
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
		cap.add_line("[Police sirens all around]")
	await _fill(40)  # a body long enough to push the title as high as it goes
	var title: Control = rs.body_box().get_child(0)
	assert_lte(cap.get_global_rect().end.y, title.get_global_rect().position.y,
		"captions %s above the title %s" % [cap.get_global_rect(), title.get_global_rect()])


func _key(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


func test_gamepad_and_keys_can_scroll_a_long_body() -> void:
	await _fill(40)
	var s := rs.body_scroll()
	assert_eq(s.focus_mode, Control.FOCUS_ALL, "in the focus chain when it scrolls")
	s.gui_input.emit(_key("ui_down"))
	assert_gt(s.scroll_vertical, 0, "down scrolls")
	s.gui_input.emit(_key("ui_up"))
	assert_eq(s.scroll_vertical, 0, "up scrolls back")


func test_a_short_body_is_not_a_focus_stop() -> void:
	await _fill(1)
	assert_eq(rs.body_scroll().focus_mode, Control.FOCUS_NONE)
