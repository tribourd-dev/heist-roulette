extends GutTest
## The drill's jam (#637, spec #627): rock it free. Three full swings, side to
## side (Easier: two); a swing quicker than 0.15 s clanks (a 6 m noise at the
## lock) and loosens nothing (Easier: no clank). The jammed truck lock offers it;
## the host refuses a forged instant re-engage.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const CLIENT := 5


class FakePlayer extends Node3D:
	var public_profile := {}
	var puzzle_free := true
	var _heist: Node

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


## Swing to each end in turn, `stroke` s apart, from `t0`.
func _rock(s: Dictionary, ends: Array, stroke: float, easy := false, t0 := 0.0) -> Dictionary:
	var t := t0
	for e in ends:
		t += stroke
		s = PuzzleRock.swing_to(s, float(e), t, easy)
	return s


# --- The rules ------------------------------------------------------------------

func test_seeded_lean() -> void:
	assert_eq(PuzzleRock.make("truck:A", 3), PuzzleRock.make("truck:A", 3))
	var leans := {}
	for i in 20:
		leans[PuzzleRock.make("truck:A", i).pos] = true
	assert_eq(leans.size(), 2, "it leans one way or the other")


func test_three_full_swings_free_it() -> void:
	var s := PuzzleRock.make("truck:A", 1)
	s = _rock(s, [-1.0], 0.3)
	assert_eq(PuzzleRock.steps(s), 0, "reaching the first end starts a swing")
	s = _rock(s, [1.0], 0.3, false, 0.3)
	assert_eq([s.last, PuzzleRock.steps(s)], ["notch", 1])
	s = _rock(s, [0.0, 1.0], 0.2, false, 0.6)
	assert_eq(PuzzleRock.steps(s), 1, "back to the same end: not a swing")
	s = _rock(s, [-1.0, 1.0], 0.3, false, 1.0)
	assert_eq(s.last, "free")
	assert_true(PuzzleRock.solved(s))
	assert_eq(PuzzleRock.swing_to(s, -1.0, 9.0).swings, s.swings, "free: nothing more")


func test_half_swings_count_nothing() -> void:
	var s := _rock(PuzzleRock.make("truck:A", 1), [-1.0], 0.3)
	for i in 10:
		s = _rock(s, [0.5, -1.0], 0.3, false, 1.0 + i)
	assert_eq(PuzzleRock.steps(s), 0, "a swing goes from one end to the other")


func test_a_hard_swing_clanks_and_loosens_nothing() -> void:
	var s := _rock(PuzzleRock.make("truck:A", 1), [-1.0], 0.3)
	s = PuzzleRock.swing_to(s, 1.0, 0.3 + 0.08)
	assert_eq(s.last, "clank")
	assert_eq([PuzzleRock.steps(s), int(s.clanks)], [0, 1])
	s = PuzzleRock.swing_to(s, -1.0, 0.3 + 0.08 + 0.3)
	assert_eq(s.last, "notch", "a steady swing from there counts")


func test_resting_at_an_end_times_the_swing_from_leaving_it() -> void:
	var s := _rock(PuzzleRock.make("truck:A", 1), [-1.0], 0.3)
	for i in 10:
		s = PuzzleRock.swing_to(s, -0.95, 0.3 + i * 0.1)  # held at the end a second
	s = PuzzleRock.swing_to(s, 1.0, 1.2 + 0.05)  # then flung across in 0.05 s
	assert_eq(s.last, "clank", "a long rest doesn't make a flick gentle")


func test_easier_two_swings_no_clank() -> void:
	var s := PuzzleRock.with_easy(PuzzleRock.make("truck:A", 1), true)
	s = _rock(s, [-1.0, 1.0, -1.0], 0.05, true)
	assert_eq(int(s.clanks), 0, "no clank on Easier")
	assert_true(PuzzleRock.solved(s), "two swings free it")
	assert_eq(PuzzleRock.need(true), 2)
	assert_false(PuzzleRock.solved(_rock(PuzzleRock.make("truck:A", 1), [-1.0, 1.0, -1.0], 0.3)), "three on normal")


# --- The view ---------------------------------------------------------------------

func _view(easy := false) -> RockView:
	var v := RockView.new()
	v.setup(PuzzleRock.make("truck:A", 4), easy)
	v.size = Vector2(400, 300)
	add_child_autofree(v)
	return v


func _drag(v: RockView, dx: float, steps: int) -> void:
	for i in steps:
		var m := InputEventMouseMotion.new()
		m.relative = Vector2(dx / steps, 0)
		v._gui_input(m)
		v._process(0.03)


func _button(v: RockView, down: bool) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = down
	v._gui_input(b)


func test_dragging_rocks_it_free() -> void:
	var v := _view()
	_drag(v, -RockView.SWING_PX, 8)
	assert_eq(float(v.state.pos), float(PuzzleRock.make("truck:A", 4).pos), "no button: no swing")
	_button(v, true)
	_drag(v, -RockView.SWING_PX, 8)
	for i in 3:
		_drag(v, RockView.SWING_PX * (1 if i % 2 == 0 else -1), 8)
	assert_true(PuzzleRock.solved(v.state), "%s" % v.state)
	assert_eq(int(v.state.clanks), 0)


func test_a_flick_clanks_and_tells_the_host() -> void:
	var v := _view()
	var heard: Array = []
	v.mistake.connect(func(k: String) -> void: heard.append(k))
	_button(v, true)
	_drag(v, -RockView.SWING_PX, 8)
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(RockView.SWING_PX * 1.2, 0)
	v._gui_input(m)
	assert_eq(heard, ["clank"])
	assert_eq(PuzzleRock.steps(v.state), 0)


func test_the_pad_rocks_it_and_never_clanks() -> void:
	var v := _view()
	for i in 4:
		v.pad_stick(Vector2(-1.0 if i % 2 == 0 else 1.0, 0.1))
		for f in 30:
			v._process(1.0 / 60.0)
	v.pad_stick(Vector2.ZERO)
	assert_true(PuzzleRock.solved(v.state))
	assert_eq(int(v.state.clanks), 0, "the pad's pace is never too hard")
	var w := _view()
	for i in 4:
		w.pad_move(Vector2i(-1 if i % 2 == 0 else 1, 0))
		for f in 30:
			w._process(1.0 / 60.0)
	assert_true(PuzzleRock.solved(w.state), "the D-pad and arrows too")


func test_reopened_mid_swing_a_slow_swing_doesnt_clank() -> void:
	var v := _view()
	_button(v, true)
	_drag(v, -RockView.SWING_PX, 8)
	for i in 300:
		v._process(0.03)  # 9 s on the first view's clock
	_drag(v, RockView.SWING_PX * 0.5, 4)  # half way back, then Esc
	var kept: Dictionary = v.state
	var again := RockView.new()
	again.setup(kept, false)
	again.size = Vector2(400, 300)
	add_child_autofree(again)
	_button(again, true)
	_drag(again, RockView.SWING_PX * 0.6, 8)
	assert_eq([int(again.state.clanks), PuzzleRock.steps(again.state)], [0, 1], "a fresh clock: the swing counts")


func test_once_free_the_view_takes_no_more() -> void:
	var v := _view()
	_button(v, true)
	_drag(v, -RockView.SWING_PX, 8)
	for i in 3:
		_drag(v, RockView.SWING_PX * (1 if i % 2 == 0 else -1), 8)
	var heard: Array = []
	v.mistake.connect(func(k: String) -> void: heard.append(k))
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(RockView.SWING_PX * 1.2, 0)
	v._gui_input(m)
	assert_eq([heard, PuzzleRock.steps(v.state)], [[], 3])


func test_locked_it_doesnt_swing() -> void:
	var v := _view()
	v.locked = true
	v.swing(-1.0)
	assert_eq(float(v.state.pos), float(PuzzleRock.make("truck:A", 4).pos))


# --- The host, at the Depot's trucks ----------------------------------------------

var heist
var client: FakePlayer
var puzzles: PuzzleHost
var truck: ArmoredTruck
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
	heist._swap_level("depot")
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	truck = heist.level.obstacles["truck:" + DepotLevel.TRUCK_NAMES[0]]
	for t in heist.get_tools():
		if t.tool_id == "drill":
			t.carried_by = CLIENT
	client.global_position = Vector3(truck.global_position.x, 0.1, truck.global_position.z + 1.2)
	var skill = heist.get_skill_checks()
	var d: Dictionary = skill.drills.duplicate(true)
	d[truck.interact_id] = {"jam_at": 0.5, "state": "jammed", "left": SkillChecks.JAM_WINDOW, "late": false, "since": 0.0}
	skill.drills = d
	puzzles = heist.get_puzzles()
	noises = []
	events = []
	heist.heist_event.connect(func(kind: String, _d: Dictionary) -> void: events.append(kind))
	heist.noise_made.connect(func(_p: Vector3, r: float, _w: bool) -> void: noises.append(r))


func test_a_jammed_lock_offers_the_rock() -> void:
	_host()
	var offer: Dictionary = truck.get_interaction(truck.interact_id, CLIENT)
	assert_eq(offer.get("puzzle"), "rock")
	assert_string_contains(str(offer.prompt), "Rock it free")
	assert_almost_eq(float(ToolPuzzles.as_hold(offer).time), SkillChecks.RE_ENGAGE_TIME * ToolPuzzles.HOLD_INSTEAD, 0.001, "Hold instead")
	assert_eq(PuzzlePanel.make_state("rock", truck.interact_id, 3), PuzzleRock.make(truck.interact_id, 3))
	var view := PuzzlePanel.make_view("rock")
	assert_true(view is RockView)
	view.free()
	assert_true(ToolPuzzles.HELP.has("rock"))
	var skill = heist.get_skill_checks()
	var d: Dictionary = skill.drills.duplicate(true)
	d[truck.interact_id].state = "fresh"
	skill.drills = d
	assert_false(truck.get_interaction(truck.interact_id, CLIENT).has("puzzle"), "drilling itself stays the drill's hold")


func test_a_clank_is_a_noise_the_bit_stays_stuck() -> void:
	_host()
	assert_true(puzzles.open_for(CLIENT, truck.interact_id))
	assert_true(puzzles.mistake_for(CLIENT, truck.interact_id, "clank"))
	assert_has(events, "drill_clank")
	assert_eq(noises, [PuzzleRock.CLANK_NOISE])
	assert_true(heist.get_skill_checks().is_jammed(truck.interact_id))
	assert_false(truck.open)


func test_clanks_at_most_once_a_second() -> void:
	_host()
	assert_true(puzzles.open_for(CLIENT, truck.interact_id))
	truck.puzzle_mistake(CLIENT, "rock", "clank")
	truck.puzzle_mistake(CLIENT, "rock", "clank")
	assert_eq(noises, [PuzzleRock.CLANK_NOISE], "no guard lure on demand")


func test_rocked_free_in_a_few_seconds_is_not_late() -> void:
	_host()
	var skill = heist.get_skill_checks()
	for i in int(4.5 * 60):  # walk up, open, three swings, a clank: 4.5 s
		skill._physics_process(1.0 / 60.0)
	assert_false(skill.drill_use(truck.interact_id, CLIENT, ArmoredTruck.DRILL_TIME))
	assert_false(bool(skill.drills[truck.interact_id].late), "a puzzle's worth of time is inside the window")
	assert_gte(SkillChecks.JAM_WINDOW, 8.0)


func test_a_forged_instant_rock_is_refused() -> void:
	_host()
	var offer: Dictionary = truck.get_interaction(truck.interact_id, CLIENT)
	assert_true(puzzles.open_for(CLIENT, truck.interact_id))
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - 0.2
	assert_false(heist.interact_ok(CLIENT, truck.interact_id, offer), "too quick")
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - ToolPuzzles.MIN.rock
	assert_true(heist.interact_ok(CLIENT, truck.interact_id, offer), "at the minimum it works")
