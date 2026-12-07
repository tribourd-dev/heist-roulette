extends GutTest
## Tying someone up: the knot (#635, spec #627). Over, under, through in a
## seeded order while the slack fills; a wrong move adds a third (Easier: a
## sixth, and the slack fills over 7 s, not 4); a full bar slips. The panel
## with the mouse (flicks, the view held still), the arrows and the stick; the
## host's wait covers Easier.


func _seq_ok(s: Dictionary) -> Dictionary:
	for m: String in s.seq:
		s = PuzzleKnot.flick(s, m)
	return s


func test_seeded_order_of_the_three_moves() -> void:
	assert_eq(PuzzleKnot.make("knot:Teller", 3), PuzzleKnot.make("knot:Teller", 3))
	var orders := {}
	for i in 60:
		var s := PuzzleKnot.make("knot:Teller", i)
		var seq: Array = s.seq
		assert_eq(seq.size(), 3)
		for m in PuzzleKnot.MOVES:
			assert_has(seq, m)
		orders[str(seq)] = true
	assert_gt(orders.size(), 3, "the order varies with the night")
	var differ := false
	for i in 20:
		if PuzzleKnot.make("knot:Teller", i).seq != PuzzleKnot.make("knot:Guard1", i).seq:
			differ = true
	assert_true(differ, "and with who's tied")


func test_the_right_moves_tie_it() -> void:
	var s := PuzzleKnot.make("knot:A", 1)
	s = PuzzleKnot.flick(s, s.seq[0])
	assert_eq(s.last, "ok")
	s = PuzzleKnot.flick(s, s.seq[1])
	s = PuzzleKnot.flick(s, s.seq[2])
	assert_eq(s.last, "tight")
	assert_true(PuzzleKnot.tight(s) and PuzzleKnot.over(s) and not PuzzleKnot.slipped(s))
	assert_eq(PuzzleKnot.flick(s, "over").last, "", "done: nothing more")
	assert_eq(PuzzleKnot.tick(s, 10.0).last, "", "a tied knot doesn't slip")


func test_a_wrong_move_adds_a_third_three_slip() -> void:
	var s := PuzzleKnot.make("knot:A", 1)
	var wrong: String = s.seq[1]
	s = PuzzleKnot.flick(s, wrong)
	assert_eq(s.last, "wrong")
	assert_almost_eq(float(s.slack), 1.0 / 3.0, 0.001)
	assert_eq(int(s.done), 0, "no progress from a wrong move")
	s = PuzzleKnot.flick(s, wrong)
	s = PuzzleKnot.flick(s, wrong)
	assert_eq(s.last, "slip")
	assert_true(PuzzleKnot.slipped(s))
	assert_eq(PuzzleKnot.flick(s, s.seq[0]).last, "", "slipped: over")


func test_the_slack_fills_by_itself() -> void:
	var s := PuzzleKnot.make("knot:A", 1)
	for i in int(PuzzleKnot.FILL * 10.0) - 1:
		s = PuzzleKnot.tick(s, 0.1)
	assert_false(PuzzleKnot.slipped(s), "just under 4 s: still holding")
	s = PuzzleKnot.tick(s, 0.2)
	assert_eq(s.last, "slip")


func test_easier_fills_slower_and_forgives_more() -> void:
	var s := PuzzleKnot.make("knot:A", 1)
	s = PuzzleKnot.tick(s, PuzzleKnot.FILL + 0.5, true)
	assert_false(PuzzleKnot.slipped(s), "Easier: more than 4 s")
	var w := PuzzleKnot.flick(PuzzleKnot.make("knot:A", 1), str(PuzzleKnot.make("knot:A", 1).seq[2]), true)
	assert_almost_eq(float(w.slack), 1.0 / 6.0, 0.001)
	assert_gte(SkillChecks.ROPE_WAIT, PuzzleKnot.EASY_FILL, "the host waits longer than Easier's slack takes")
	assert_eq(SkillChecks.KNOT_WAIT, 4.0, "the safe by ear's click keeps its own wait")


func test_unhurried_moves_tie_it_with_time_to_spare() -> void:
	# A second to read it, a mistake, then a move every 0.4 s still ties it.
	var s := PuzzleKnot.make("knot:A", 5)
	s = PuzzleKnot.tick(s, 1.0)
	s = PuzzleKnot.flick(s, str(s.seq[2]))  # wrong
	for m: String in s.seq:
		s = PuzzleKnot.tick(s, 0.4)
		s = PuzzleKnot.flick(s, m)
	assert_true(PuzzleKnot.tight(s), "slack %.2f" % float(s.slack))


func test_flicks_read_as_moves() -> void:
	assert_eq(PuzzleKnot.move_of(Vector2(3, -50)), "over")
	assert_eq(PuzzleKnot.move_of(Vector2(-4, 60)), "under")
	assert_eq(PuzzleKnot.move_of(Vector2(55, 10)), "through")
	assert_eq(PuzzleKnot.move_of(Vector2(-55, 10)), "", "back to the left: the mouse coming home")
	for m in PuzzleKnot.MOVES:
		assert_eq(PuzzleKnot.move_of(PuzzleKnot.vector_of(m) * 50.0), m)


# --- The panel ----------------------------------------------------------------------

func _panel(easy := false) -> KnotPanel:
	var p := KnotPanel.new()
	add_child_autofree(p)
	p.open(PuzzleKnot.make("knot:A", 2), easy)
	p._rest = 0.0  # past the opening's settle
	return p


func _swipe(p: KnotPanel, v: Vector2) -> void:
	for k in 3:
		var m := InputEventMouseMotion.new()
		m.relative = v / 3.0
		p._input(m)


func test_mouse_flicks_tie_it() -> void:
	var p := _panel()
	for m: String in p.state.seq:
		_swipe(p, PuzzleKnot.vector_of(m) * (PuzzleKnot.FLICK_PX + 5.0))
		p._rest = 0.0  # time passes between swipes
		p._back = 0.0
	assert_eq(p.result(), "tight")


func test_the_hand_coming_back_is_no_move() -> void:
	var p := _panel()
	var first: String = p.state.seq[0]
	_swipe(p, PuzzleKnot.vector_of(first) * (PuzzleKnot.FLICK_PX + 5.0))
	p._rest = 0.0
	_swipe(p, -PuzzleKnot.vector_of(first) * (PuzzleKnot.FLICK_PX + 20.0))  # straight back
	assert_eq([int(p.state.done), int(p.state.mistakes)], [1, 0], "the return stroke isn't the opposite move")


func test_aim_settling_as_it_opens_is_no_move() -> void:
	var p := KnotPanel.new()
	add_child_autofree(p)
	p.open(PuzzleKnot.make("knot:A", 2), false)
	_swipe(p, Vector2(0, -80))
	assert_eq([int(p.state.done), int(p.state.mistakes)], [0, 0])


func test_one_swipe_is_one_move_and_jitter_is_none() -> void:
	var p := _panel()
	_swipe(p, PuzzleKnot.vector_of(str(p.state.seq[0])) * (PuzzleKnot.FLICK_PX * 2.5))
	assert_eq(int(p.state.done), 1, "a long swipe is still one move")
	assert_eq(int(p.state.mistakes), 0)
	p._rest = 0.0
	for k in 20:  # small wobbles, each followed by a pause
		_swipe(p, Vector2(4, -3))
		p._acc = Vector2.ZERO
	assert_eq([int(p.state.done), int(p.state.mistakes)], [1, 0], "a hand resting on the mouse does nothing")


func test_arrow_keys_and_the_stick() -> void:
	var p := _panel()
	var acts := {"over": "ui_up", "under": "ui_down", "through": "ui_right"}
	var first: String = p.state.seq[0]
	var ev := InputEventAction.new()
	ev.action = acts[first]
	ev.pressed = true
	p._input(ev)
	assert_eq(int(p.state.done), 1, "an arrow key")
	var second: String = p.state.seq[1]
	var j := InputEventJoypadMotion.new()
	var v := PuzzleKnot.vector_of(second)
	j.axis = JOY_AXIS_LEFT_Y if v.x == 0.0 else JOY_AXIS_LEFT_X
	j.axis_value = v.y if v.x == 0.0 else v.x
	p._input(j)
	assert_eq(int(p.state.done), 2, "the stick")
	p._input(j)
	assert_eq(int(p.state.done), 2, "held over: still one")


func test_a_closed_panel_takes_nothing() -> void:
	var p := _panel()
	p.close()
	p.play(str(p.state.seq[0]))
	assert_eq(int(p.state.done), 0)
	assert_false(p.is_open())


## Review (#638): "Hold instead" ties the knot with a longer hold, no flicks,
## well inside the host's wait.
func test_hold_instead_ties_it_by_holding() -> void:
	var t := 0.0
	for i in 60:
		t = PuzzleKnot.hold_step(t, i % 2 == 0, 0.05)
	assert_almost_eq(t, 1.5, 0.001, "only while E is held")
	assert_lt(PuzzleKnot.HOLD_INSTEAD + 1.0, SkillChecks.ROPE_WAIT, "time to spare for lag")
	assert_gt(PuzzleKnot.HOLD_INSTEAD, PuzzleKnot.FILL * 0.5, "not a shortcut")
	var src: String = load("res://scripts/gameplay/player.gd").source_code
	assert_string_contains(src, "_rope_hold(st)")
