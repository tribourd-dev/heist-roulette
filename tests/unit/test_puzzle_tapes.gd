extends GutTest
## The security tapes (#634, spec #627): a seeded shelf of 8 labelled tapes,
## tonight's among near misses and jokes; a wrong one is crossed off (a clip,
## no noise); Easier shows 5 with tonight's among them; the view with the
## mouse and the pad; the host at the bank's recorder.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const CLIENT := 5


class FakePlayer extends Node3D:
	var public_profile := {}
	var puzzle_free := true
	var _heist: Node

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


func _matches(s: Dictionary, i: int) -> bool:
	var t: Dictionary = s.tapes[i]
	return int(t.ch) == int(s.ch) and str(t.time) == str(s.time) and str(t.joke) == ""


# --- The rules ------------------------------------------------------------------

func test_same_seed_same_shelf_and_targets_differ() -> void:
	assert_eq(PuzzleTapes.make("tapes", 3), PuzzleTapes.make("tapes", 3))
	var differ := false
	for i in 20:
		var a := PuzzleTapes.make("tapes", i)
		var b := PuzzleTapes.make("tapes_2", i)
		if a.tapes != b.tapes or a.ch != b.ch or a.time != b.time:
			differ = true
	assert_true(differ)


func test_exactly_one_tape_matches_the_display_200_shelves() -> void:
	for n in 200:
		var s := PuzzleTapes.make("tapes", n)
		assert_eq((s.tapes as Array).size(), PuzzleTapes.TAPES)
		var hits := []
		for i in PuzzleTapes.TAPES:
			if _matches(s, i):
				hits.append(i)
		assert_eq(hits, [int(s.right)], "seed %d: tonight's tape is the only match" % n)
		var near := 0
		var jokes := 0
		for t: Dictionary in s.tapes:
			assert_between(int(t.ch), 1, PuzzleTapes.CHANNELS, "a channel (and so a symbol) on every label")
			if str(t.joke) != "":
				jokes += 1
			elif int(t.ch) == int(s.ch) or str(t.time) == str(s.time):
				near += 1
		assert_eq(near, 5, "near misses: the right channel or the right time (and tonight's)")
		assert_eq(jokes, 3)


func test_easier_shows_five_with_tonights_and_a_near_miss() -> void:
	for n in 100:
		var s := PuzzleTapes.make("tapes", n)
		var five := PuzzleTapes.shown(s, true)
		assert_eq(five.size(), PuzzleTapes.EASY_TAPES)
		assert_has(five, int(s.right))
		var near := 0
		for i in five:
			if int(i) != int(s.right) and str(s.tapes[i].joke) == "":
				near += 1
		assert_eq(near, 2, "seed %d: still a choice to make" % n)
		assert_eq(PuzzleTapes.shown(s, false), range(PuzzleTapes.TAPES))


func test_tonights_tape_ejects_and_a_wrong_one_is_crossed_off() -> void:
	var s := PuzzleTapes.make("tapes", 4)
	var wrong := (int(s.right) + 1) % PuzzleTapes.TAPES
	s = PuzzleTapes.eject(s, wrong)
	assert_eq(s.last, "wrong")
	assert_true(s.crossed[wrong])
	assert_eq(int(s.mistakes), 1)
	assert_false(PuzzleTapes.solved(s))
	assert_eq(PuzzleTapes.eject(s, wrong).last, "", "crossed off already")
	assert_eq(PuzzleTapes.eject(s, -1).last, "")
	assert_eq(PuzzleTapes.eject(s, PuzzleTapes.TAPES).last, "")
	s = PuzzleTapes.eject(s, int(s.right))
	assert_eq(s.last, "eject")
	assert_true(PuzzleTapes.solved(s))
	assert_eq(PuzzleTapes.steps(s), 1)
	assert_eq(PuzzleTapes.eject(s, wrong).last, "", "done: nothing more")


func test_always_solvable_by_trying_every_tape() -> void:
	for n in 100:
		var s := PuzzleTapes.make("tapes", n)
		for i in PuzzleTapes.TAPES:
			s = PuzzleTapes.eject(s, i)
			if PuzzleTapes.solved(s):
				break
		assert_true(PuzzleTapes.solved(s))
		assert_lte(int(s.mistakes), PuzzleTapes.TAPES - 1)


func test_the_framework_knows_it() -> void:
	assert_almost_eq(float(ToolPuzzles.MIN.tapes), 1.2, 0.001)
	assert_true(ToolPuzzles.HELP.has("tapes"))
	assert_almost_eq(ToolPuzzles.lock_after("tapes"), PuzzleTapes.WRONG_LOCK, 0.001)
	assert_almost_eq(ToolPuzzles.lock_after("tapes", true), PuzzleTapes.WRONG_LOCK, 0.001)
	assert_true(autofree(PuzzlePanel.make_view("tapes")) is TapesView)
	assert_eq(PuzzlePanel.make_state("tapes", "tapes", 3), PuzzleTapes.make("tapes", 3))


func test_labels_read_channel_and_time_or_joke() -> void:
	assert_eq(TapesView.label_lines({"ch": 3, "time": "22:00", "joke": ""}), ["CH 3", "22:00"])
	assert_eq(TapesView.label_lines({"ch": 2, "time": "", "joke": PuzzleTapes.DAVE_TEXT}), ["CH 2", "Dave's birthday"])


# --- The view -----------------------------------------------------------------------

func _view(easy := false) -> TapesView:
	var v := TapesView.new()
	v.setup(PuzzleTapes.make("tapes", 2), easy)
	v.size = Vector2(400, 300)
	add_child_autofree(v)
	return v


func _click(v: Control, at: Vector2) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	b.position = at
	v._gui_input(b)


func test_the_view_ejects_with_the_mouse() -> void:
	var v := _view()
	var kinds := []
	v.mistake.connect(func(k: String) -> void: kinds.append(k))
	var right := int(v.state.right)
	var wrong := (right + 1) % PuzzleTapes.TAPES
	for k in PuzzleTapes.TAPES:  # spines don't overlap and sit inside the view
		var rk := v.tape_rect(k)
		assert_true(Rect2(Vector2.ZERO, v.size).encloses(rk), "tape %d inside" % k)
		for j in range(k + 1, PuzzleTapes.TAPES):
			assert_false(rk.intersects(v.tape_rect(j)))
	_click(v, v.tape_center(wrong))
	assert_eq(kinds, ["wrong"])
	v.locked = true
	_click(v, v.tape_center(right))
	assert_false(PuzzleTapes.solved(v.state), "locked during the clip: nothing")
	v.locked = false
	_click(v, Vector2(5, 5))
	assert_false(PuzzleTapes.solved(v.state), "the recorder isn't a tape")
	_click(v, v.tape_center(right))
	assert_true(PuzzleTapes.solved(v.state))


func test_text_shrinks_to_fit_a_small_view() -> void:
	var font := ThemeDB.fallback_font
	var long := "Kanal 3 · 22:00 Uhr, wirklich"
	var fs := TapesView.fit_size(font, long, 110.0, 20)
	assert_lt(fs, 20)
	assert_true(fs == 9 or font.get_string_size(long, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= 110.0)
	assert_eq(TapesView.fit_size(font, "CH 3", 200.0, 14), 14, "short text keeps its size")


func test_easier_view_has_five_and_the_pad_walks_them() -> void:
	var v := _view(true)
	assert_eq(v.shown().size(), PuzzleTapes.EASY_TAPES)
	var hidden := -1
	for i in PuzzleTapes.TAPES:
		if not (i in v.shown()):
			hidden = i
	assert_eq(v.tape_center(hidden), Vector2.INF, "a tape not on the shelf can't be clicked")
	for k in v.shown().size():
		assert_true(Rect2(Vector2.ZERO, v.size).encloses(v.tape_rect(k)))
	var target := v.shown().find(int(v.state.right))
	for k in 10:
		v.pad_move(Vector2i(-1, 0))
	assert_eq(v._pad_k, 0, "stops at the first")
	for k in target:
		v.pad_move(Vector2i(1, 0))
	v.pad_pick()
	assert_true(PuzzleTapes.solved(v.state))


# --- The host, at the bank's recorder ----------------------------------------------

var heist
var client: FakePlayer
var puzzles: PuzzleHost
var noises: Array = []
var events: Array = []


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
	heist.unmasked_ids.erase(CLIENT)
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	client.global_position = _rec().global_position + Vector3(0, -0.5, 1.3)
	puzzles = heist.get_puzzles()
	noises = []
	events = []
	heist.heist_event.connect(func(kind: String, _d: Dictionary) -> void: events.append(kind))
	heist.noise_made.connect(func(_p: Vector3, r: float, _w: bool) -> void: noises.append(r))


func _rec() -> TapeRecorder:
	return heist.level.obstacles["tapes"]


func test_the_recorder_offers_the_shelf() -> void:
	_host()
	var offer: Dictionary = _rec().get_interaction("tapes", CLIENT)
	assert_eq(offer.get("puzzle"), "tapes")
	assert_false(offer.has("pins") or offer.has("beat"))
	var held := ToolPuzzles.as_hold(offer)
	assert_almost_eq(float(held.time), TapeRecorder.TAKE_TIME * ToolPuzzles.HOLD_INSTEAD, 0.001, "Hold instead")


func test_a_wrong_tape_is_no_noise_never_the_alarm() -> void:
	_host()
	assert_true(puzzles.open_for(CLIENT, "tapes"))
	assert_true(puzzles.mistake_for(CLIENT, "tapes", "wrong"))
	assert_has(events, "tape_wrong")
	assert_eq(noises, [], "a clip on the monitor, nothing a guard hears")
	assert_false(heist.is_alarm())
	assert_true(_rec().recording())
	client.global_position += Vector3(HoldGate.MOVE_LIMIT + 0.5, 0, 0)
	puzzles._mistakes.clear()
	assert_false(puzzles.mistake_for(CLIENT, "tapes", "wrong"), "not from across the room")


func test_a_forged_instant_take_is_refused() -> void:
	_host()
	var offer: Dictionary = _rec().get_interaction("tapes", CLIENT)
	assert_true(puzzles.open_for(CLIENT, "tapes"))
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - 0.2
	assert_false(heist.interact_ok(CLIENT, "tapes", offer), "too quick")
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - ToolPuzzles.MIN.tapes
	assert_true(heist.interact_ok(CLIENT, "tapes", offer), "at the minimum it works")
