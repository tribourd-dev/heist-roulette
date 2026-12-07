extends GutTest
## The laptop's password (#630, spec #627): seeded passwords, lock-in and
## ruling out, a wrong guess's beep, a consistent guesser's worst case over
## every password, the view, the host at the bank's security panel, and the
## sticky note by it.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const CLIENT := 5


class FakePlayer extends Node3D:
	var public_profile := {}
	var puzzle_free := true
	var _heist: Node

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


func _all() -> Array:
	var out := []
	for a in 5:
		for b in 5:
			for c in 5:
				if a != b and b != c and a != c:
					out.append([a, b, c])
	return out


## Type `guess` into the free slots (locked ones stay).
func _type(s: Dictionary, guess: Array) -> Dictionary:
	for i in PuzzlePassword.LENGTH:
		if not s.locked[i]:
			s = PuzzlePassword.add(s, guess[i])
	return s


# --- The rules ------------------------------------------------------------------

func test_same_seed_same_password_three_different_symbols() -> void:
	for seed in 100:
		var pw := PuzzlePassword.password("panel", seed)
		assert_eq(pw, PuzzlePassword.password("panel", seed))
		assert_eq(pw.size(), 3)
		assert_true(pw[0] != pw[1] and pw[1] != pw[2] and pw[0] != pw[2], "no repeats: %s" % str(pw))


func test_terminals_and_nights_differ() -> void:
	var differ := 0
	for seed in range(1, 41):
		if PuzzlePassword.password("panel", seed) != PuzzlePassword.password("gb_checkpoint", seed):
			differ += 1
	assert_gt(differ, 30)
	var seen := {}
	for seed in 200:
		seen[str(PuzzlePassword.password("panel", seed))] = true
	assert_gt(seen.size(), 40, "most of the 60 passwords turn up")


func test_a_consistent_guesser_needs_at_most_4_guesses_for_every_password() -> void:
	var worst := 0
	var total := 0
	for pw: Array in _all():
		var s := PuzzlePassword.make("panel", 0)
		s.password = pw
		var n := 0
		while not PuzzlePassword.solved(s) and n < 10:
			var guess: Array = []
			for cand: Array in _all():
				var fits := true
				for g: Dictionary in s.guesses:
					if PuzzlePassword.feedback(g.entry, cand) != g.marks:
						fits = false
				if fits:
					guess = cand
					break
			s = _type(s, guess)
			n += 1
		assert_true(PuzzlePassword.solved(s), "solved %s" % str(pw))
		worst = maxi(worst, n)
		total += n
	gut.p("worst %d guesses, average %.2f over 60 passwords" % [worst, total / 60.0])
	assert_lte(worst, 4, "the spec's worst case")


func test_the_right_place_locks_in_and_stays() -> void:
	var s := PuzzlePassword.make("panel", 0)
	s.password = [0, 1, 2]
	s = _type(s, [0, 2, 3])
	assert_eq(s.last, "wrong")
	assert_eq(s.locked, [true, false, false])
	assert_eq(s.entry, [0, -1, -1], "the locked one stays for the next guess")
	assert_eq(s.out, [3], "ruled out")
	assert_eq(s.elsewhere, [2])
	assert_eq(PuzzlePassword.mark(s, 0), "right")
	assert_eq(PuzzlePassword.mark(s, 2), "elsewhere")
	assert_eq(PuzzlePassword.mark(s, 3), "out")
	assert_eq(PuzzlePassword.mark(s, 4), "")
	assert_eq(int(s.mistakes), 1)


func test_ruled_out_and_repeated_symbols_cant_be_picked() -> void:
	var s := PuzzlePassword.make("panel", 0)
	s.password = [0, 1, 2]
	s = _type(s, [3, 4, 0])
	assert_false(PuzzlePassword.can_pick(s, 3))
	s = PuzzlePassword.add(s, 3)
	assert_eq(s.last, "", "refused")
	s = PuzzlePassword.add(s, 0)
	s = PuzzlePassword.add(s, 0)
	assert_eq(s.last, "", "no repeats in a guess")


func test_right_guess_solves_and_then_takes_nothing() -> void:
	var s := PuzzlePassword.make("panel", 0)
	s.password = [4, 1, 3]
	s = _type(s, [4, 1, 3])
	assert_eq(s.last, "right")
	assert_true(PuzzlePassword.solved(s))
	assert_eq(int(s.mistakes), 0)
	assert_eq(PuzzlePassword.add(s, 0).last, "")


func test_taking_back_skips_locked_slots() -> void:
	var s := PuzzlePassword.make("panel", 0)
	s.password = [0, 1, 2]
	s = _type(s, [0, 3, 4])
	s = PuzzlePassword.add(s, 1)
	assert_eq(s.entry, [0, 1, -1])
	s = PuzzlePassword.back(s)
	assert_eq(s.entry, [0, -1, -1])
	s = PuzzlePassword.back(s)
	assert_eq(s.entry, [0, -1, -1], "the locked one doesn't come back out")
	assert_eq(PuzzlePassword.clear_slot(s, 0).last, "")


func test_words_name_the_password() -> void:
	var pw := PuzzlePassword.password("panel", 7)
	var w := PuzzlePassword.words("panel", 7)
	for i: int in pw:
		assert_string_contains(w, PuzzlePassword.NAMES[PuzzlePassword.SYMBOLS[i]])


func test_easier_timing_has_no_lockout() -> void:
	assert_eq(ToolPuzzles.lock_after("password", true), 0.0)
	assert_eq(ToolPuzzles.lock_after("password", false), PuzzlePassword.WRONG_LOCK)


# --- The view ---------------------------------------------------------------------

func _view() -> PasswordView:
	var v := PasswordView.new()
	var s := PuzzlePassword.make("panel", 0)
	s.password = [0, 1, 2]
	v.setup(s, false)
	add_child_autofree(v)
	v.size = Vector2(400, 300)
	return v


func test_a_wrong_guess_beeps_and_a_locked_view_takes_nothing() -> void:
	var v := _view()
	var beeps := []
	v.mistake.connect(func(k: String) -> void: beeps.append(k))
	for k in [3, 4, 0]:
		v.press_key(k)
	assert_eq(beeps, ["beep"])
	v.locked = true
	v.press_key(1)
	assert_eq(v.state.entry, [-1, -1, -1])


func test_the_pad_skips_ruled_out_keys() -> void:
	var v := _view()
	for k in [3, 4, 0]:
		v.press_key(k)
	v._pad_key = 2
	v.pad_move(Vector2i(1, 0))
	assert_eq(v._pad_key, 0, "3 and 4 are out")
	v.pad_pick()
	assert_eq(v.state.entry[0], 0)
	v.pad_back()
	assert_eq(v.state.entry[0], -1)


# --- The host, at the bank's security panel ----------------------------------------

var heist
var client: FakePlayer
var puzzles: PuzzleHost
var beeps := 0
var noises: Array = []


func _host() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	var me := FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	me._heist = heist
	heist.players_root.add_child(me)
	client = FakePlayer.new()
	client.name = str(CLIENT)
	heist.players_root.add_child(client)
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	var at: Vector3 = heist.target_position("panel")
	client.global_position = Vector3(at.x, 0.0, at.z + 1.2)
	for t in heist.get_tools():
		t.carried_by = CLIENT if t.tool_id == "laptop" else 0
	puzzles = heist.get_puzzles()
	beeps = 0
	noises = []
	heist.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "laptop_beep":
			beeps += 1)
	heist.noise_made.connect(func(_p: Vector3, r: float, _w: bool) -> void: noises.append(r))


func _offer() -> Dictionary:
	return heist.get_interaction("panel", CLIENT)


func _age(ago: float) -> void:
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - ago


func test_the_panel_offers_the_password() -> void:
	_host()
	assert_eq(_offer().get("puzzle"), "password")
	assert_false(_offer().has("beat"), "no handshake gauge any more")


func test_a_forged_instant_hack_is_refused() -> void:
	_host()
	assert_true(puzzles.open_for(CLIENT, "panel"))
	_age(0.1)
	assert_false(heist.interact_ok(CLIENT, "panel", _offer()))
	_age(ToolPuzzles.MIN.password)
	assert_true(heist.interact_ok(CLIENT, "panel", _offer()), "at the minimum (the note's pace) it works")


func test_a_solve_ends_everyone_elses_opening_there() -> void:
	_host()
	var other := FakePlayer.new()
	other.name = "6"
	heist.players_root.add_child(other)
	other.global_position = client.global_position + Vector3(0.4, 0, 0)
	assert_true(puzzles.open_for(CLIENT, "panel"))
	for t in heist.get_tools():  # one laptop: handed over while the first panel is open
		if t.tool_id == "laptop":
			t.carried_by = 6
	assert_true(puzzles.open_for(6, "panel"))
	for t in heist.get_tools():
		if t.tool_id == "laptop":
			t.carried_by = CLIENT
	puzzles._open[6].t = Time.get_ticks_msec() / 1000.0 - 5.0
	_age(ToolPuzzles.MIN.password)
	assert_true(heist.interact_ok(CLIENT, "panel", _offer()))
	assert_false(puzzles._open.has(6), "the other player's opening at the panel ends")
	assert_almost_eq(puzzles.spent(6, "panel"), 0.0, 0.01, "and their time there is gone")
	assert_false(heist.interact_ok(6, "panel", _offer()), "so their solve can't flip the cameras back")


func test_the_panel_forgets_a_solve_the_host_took_even_after_closing() -> void:
	var p := PuzzlePanel.new()
	autofree(p)
	p._progress["panel"] = {"state": {"locked": [true, true, true]}, "spent": 2.0}
	p.accepted("panel")
	assert_false(p._progress.has("panel"), "a kept solved state would send again on reopening")
	p._progress["panel"] = {"state": {}, "spent": 1.0}
	p.taken("panel")
	assert_false(p._progress.has("panel"), "someone else's solve: what we had is stale")


func test_a_beep_makes_no_noise() -> void:
	_host()
	puzzles.open_for(CLIENT, "panel")
	assert_true(puzzles.mistake_for(CLIENT, "panel", "beep"))
	assert_eq(beeps, 1)
	assert_eq(noises, [])
	assert_false(puzzles.mistake_for(CLIENT, "panel", "boing"), "only the password's own mistake")


func test_the_lemon_laptop_blue_screens_when_the_puzzle_opens() -> void:
	_host()
	var lt: LemonTools = heist.get_lemons()
	Network.dev_lemon = "laptop"
	lt.choose()
	Network.dev_lemon = ""
	if lt.lemon != "laptop":
		pending("no panel on this layout")
		return
	for t in heist.get_tools():
		t.carried_by = CLIENT if t.tool_id == "laptop" else 0
	puzzles.open_for(CLIENT, "panel")
	assert_true(lt.bluescreen, "opening the panel is the hold start that blues it")
	assert_false(ToolPuzzles.is_puzzle(_offer()), "smack it first: no puzzle on offer, the panel closes")


func test_hold_instead_is_the_plain_hold() -> void:
	_host()
	var held := ToolPuzzles.as_hold(_offer())
	assert_false(held.has("puzzle") or held.has("pins") or held.has("beat"))
	assert_almost_eq(float(held.time), HeistScript.PANEL_HACK_TIME * ToolPuzzles.HOLD_INSTEAD, 0.001)


func test_grand_bank_terminals_offer_the_password() -> void:
	var src: String = load("res://scripts/levels/grand_bank/gb_terminal.gd").source_code
	assert_string_contains(src, '"puzzle": "password"')
	assert_false('"beat": "hack"' in src)


# --- The sticky note ----------------------------------------------------------------

func test_the_bank_has_a_sticky_note_by_the_panel() -> void:
	_host()
	for i in 30:
		await get_tree().physics_frame
	var notes: StickyNotes = puzzles.sticky_notes
	var note: WorldSign = notes.notes.get("panel")
	assert_not_null(note, "a note by the panel")
	if note == null:
		return
	var at: Vector3 = heist.level.obstacles.panel.global_position
	var flat := Vector2(note.global_position.x - at.x, note.global_position.z - at.z).length()
	assert_lte(flat, StickyNotes.FAR + 0.3, "near the panel")
	assert_between(note.global_position.y, 1.0, 2.0, "at about head height")
	assert_string_contains(note.text, PuzzlePassword.words("panel", heist.layout_seed, TranslationServer.translate))


func test_a_new_night_rewrites_the_note() -> void:
	_host()
	for i in 30:
		await get_tree().physics_frame
	var first: WorldSign = puzzles.sticky_notes.notes.get("panel")
	heist.layout_seed += 2
	for i in 30:
		await get_tree().physics_frame
	var second: WorldSign = puzzles.sticky_notes.notes.get("panel")
	assert_not_null(second)
	assert_ne(first, second, "rebuilt")
	if second != null:
		assert_string_contains(second.text, PuzzlePassword.words("panel", heist.layout_seed, TranslationServer.translate))


func test_notes_only_where_the_spec_puts_them_first() -> void:
	assert_eq(StickyNotes.LEVELS, ["bank", "grand_bank"])
	assert_eq(StickyNotes.directions("panel", 3), StickyNotes.directions("panel", 3), "the same spot on every peer")
