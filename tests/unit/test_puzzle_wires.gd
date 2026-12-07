extends GutTest
## Wire matching (#628, spec #627): seeded layouts, always solvable, a wrong
## wire sparks, and the shared puzzle numbers (ToolPuzzles).


func _solve(s: Dictionary, sloppy: bool, r: RandomNumberGenerator) -> Dictionary:
	var moves := 0
	while not PuzzleWires.solved(s) and moves < 100:
		var loose: Array = range(s.pairs).filter(func(i: int) -> bool: return not s.linked[i])
		var stub: int = loose[0]
		var slot := PuzzleWires.partner_slot(s, stub)
		if sloppy and r.randf() < 0.5:
			slot = r.randi_range(0, s.pairs - 1)  # a guess: maybe right, maybe a spark
		s = PuzzleWires.connect_wire(s, stub, slot)
		moves += 1
	return s


func test_same_seed_same_layout() -> void:
	assert_eq(PuzzleWires.make("phone", 42).right, PuzzleWires.make("phone", 42).right)


func test_targets_and_nights_differ() -> void:
	var differ := 0
	for seed in range(1, 21):
		if PuzzleWires.make("phone", seed).right != PuzzleWires.make("phone_2", seed).right:
			differ += 1
	assert_gt(differ, 10, "two phones on one night are mostly wired differently")
	var nights := {}
	for seed in range(1, 21):
		nights[str(PuzzleWires.make("phone", seed).right)] = true
	assert_gt(nights.size(), 5, "the same phone changes night to night")


func test_never_straight_across() -> void:
	for seed in 200:
		assert_ne(PuzzleWires.make("phone", seed).right, [0, 1, 2, 3])


func test_a_solver_solves_200_layouts() -> void:
	for seed in 200:
		var s := _solve(PuzzleWires.make("phone", seed), false, null)
		assert_true(PuzzleWires.solved(s), "seed %d" % seed)
		assert_eq(int(s.mistakes), 0)


func test_a_sloppy_solver_still_solves_them() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var mistakes := 0
	for seed in 200:
		var s := _solve(PuzzleWires.make("phone", seed), true, r)
		assert_true(PuzzleWires.solved(s), "seed %d" % seed)
		mistakes += int(s.mistakes)
	assert_gt(mistakes, 0, "it did make mistakes")


func test_right_wire_clicks_in_and_stays() -> void:
	var s := PuzzleWires.make("phone", 3)
	var slot := PuzzleWires.partner_slot(s, 0)
	s = PuzzleWires.connect_wire(s, 0, slot)
	assert_eq(s.last, "ok")
	assert_eq(PuzzleWires.steps(s), 1)
	s = PuzzleWires.connect_wire(s, 0, slot)
	assert_eq(s.last, "", "already in: nothing happens")
	assert_eq(PuzzleWires.steps(s), 1)


func test_wrong_wire_sparks_and_springs_back() -> void:
	var s := PuzzleWires.make("phone", 3)
	var wrong := (PuzzleWires.partner_slot(s, 0) + 1) % PuzzleWires.PAIRS
	s = PuzzleWires.connect_wire(s, 0, wrong)
	assert_eq(s.last, "spark")
	assert_eq(int(s.mistakes), 1)
	assert_eq(PuzzleWires.steps(s), 0, "the wire springs back")


func test_a_taken_slot_does_nothing() -> void:
	var s := PuzzleWires.make("phone", 3)
	var slot := PuzzleWires.partner_slot(s, 1)
	s = PuzzleWires.connect_wire(s, 1, slot)
	s = PuzzleWires.connect_wire(s, 0, slot)
	assert_eq(s.last, "", "that partner's wire is already in: no spark")
	assert_eq(int(s.mistakes), 0)


func test_off_the_board_does_nothing() -> void:
	var s := PuzzleWires.make("phone", 3)
	assert_eq(PuzzleWires.connect_wire(s, -1, 0).last, "")
	assert_eq(PuzzleWires.connect_wire(s, 0, 9).last, "")


func test_ends_have_colour_and_shape() -> void:
	assert_gte(PuzzleWires.COLOURS.size(), PuzzleWires.PAIRS)
	assert_eq(PuzzleWires.SHAPES.size(), PuzzleWires.COLOURS.size(), "every colour has its own shape")


# --- ToolPuzzles: what every puzzle shares ------------------------------------------

func test_need_is_what_is_left_of_the_minimum() -> void:
	assert_almost_eq(ToolPuzzles.need("wires", 0.0), 2.5, 0.001)
	assert_almost_eq(ToolPuzzles.need("wires", 2.0), 0.5, 0.001, "open 2 s before: half a second to go")
	assert_almost_eq(ToolPuzzles.need("wires", 9.0), 0.0, 0.001)


func test_solve_ok_counts_time_open_with_slack_once() -> void:
	assert_false(ToolPuzzles.solve_ok("wires", 0.5))
	assert_true(ToolPuzzles.solve_ok("wires", 2.5))
	assert_true(ToolPuzzles.solve_ok("wires", HoldGate.required(2.5) + 0.01), "jitter slack")


func test_hold_time() -> void:
	var offer := PayPhone.repair_offer("cut")
	assert_eq(offer.puzzle, "wires")
	assert_almost_eq(ToolPuzzles.hold_time(offer, true), PayPhone.SPLICE_TIME * 1.5, 0.001, "Hold instead: 1.5 x the hold")
	assert_almost_eq(ToolPuzzles.hold_time(PayPhone.repair_offer("ripped"), true), PayPhone.REWIRE_TIME * 1.5, 0.001, "the rewire too (#633)")


func test_as_hold() -> void:
	var h := ToolPuzzles.as_hold(PayPhone.repair_offer("cut"))
	assert_false(h.has("puzzle"))
	assert_almost_eq(float(h.time), PayPhone.SPLICE_TIME * 1.5, 0.001)


func test_mistakes_are_rate_limited() -> void:
	var times := []
	assert_true(ToolPuzzles.mistake_ok(times, 10.0))
	assert_true(ToolPuzzles.mistake_ok(times, 10.1))
	assert_false(ToolPuzzles.mistake_ok(times, 10.2), "a third in a second: dropped")
	assert_true(ToolPuzzles.mistake_ok(times, 11.05), "a second later: fine")


func test_seen() -> void:
	assert_false(ToolPuzzles.seen({}, "wires"))
	assert_true(ToolPuzzles.seen({"puzzles_seen": ["wires"]}, "wires"))


func test_profile_migrates_puzzles_seen() -> void:
	assert_eq(Profile.migrate({"version": 1}).puzzles_seen, [])
	assert_eq(Profile.migrate({"version": 1, "puzzles_seen": "junk"}).puzzles_seen, [])
	assert_eq(Profile.migrate({"version": 1, "puzzles_seen": ["wires", 3]}).puzzles_seen, ["wires"])
