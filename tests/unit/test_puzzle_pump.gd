extends GutTest
## The bolt cutters' pump (#632, spec #627): seeded cutters, a full squeeze
## bites, squeezing too fast squeaks and the bite slips, Easier timing, the
## speed rule at any frame rate, a scripted solver over 200 layouts (a sloppy
## one too), the practised time, the view with the mouse and the trigger, a
## half cut kept for 10 s, and the host at the jewellers' gate (the squeak's
## noise, never the alarm; the lemon cutters).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const CLIENT := 5
const DT := 1.0 / 60.0


class FakePlayer extends Node3D:
	var public_profile := {}
	var puzzle_free := true
	var _heist: Node

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


## Pump it like a practised hand: squeeze at `pace` of the normal limit past the
## bite point, open again fast to just under OPEN_AT, BITES times. `sloppy` is
## the chance a squeeze goes at `rush` times the limit. Returns the state and
## the seconds it took, or gives up after `limit_s`.
func _pump(s: Dictionary, pace: float, easy := false, dt := DT, sloppy := 0.0, rush := 2.0,
		r: RandomNumberGenerator = null, limit_s := 30.0) -> Dictionary:
	var t := 0.0
	var h := 0.0
	while not PuzzlePump.solved(s) and t < limit_s:
		var fast := r != null and r.randf() < sloppy
		var v := PuzzlePump.limit(s, false) * (rush if fast else pace)  # paced against the normal limit
		while h < 0.97 and t < limit_s:  # squeeze
			h = minf(0.97, h + v * dt)
			s = PuzzlePump.move(s, h, dt, easy)
			t += dt
			if s.last == "squeak":
				t += PuzzlePump.SQUEAK_LOCK
				break
			if PuzzlePump.solved(s) or (not s.armed and s.last == "bite"):
				break
		if PuzzlePump.solved(s):
			break
		while h > PuzzlePump.OPEN_AT - 0.05 and t < limit_s:  # open, quickly (free)
			h = maxf(0.0, h - 5.0 * dt)
			s = PuzzlePump.move(s, h, dt, easy)
			t += dt
	return {"state": s, "t": t}


# --- The rules ------------------------------------------------------------------

func test_same_seed_same_cutters_and_targets_differ() -> void:
	assert_eq(PuzzlePump.make("gate", 7), PuzzlePump.make("gate", 7))
	var differ := 0
	for night in 20:
		var a := PuzzlePump.make("gate", night)
		var b := PuzzlePump.make("hatch", night)
		if a.limit != b.limit or a.bite_at != b.bite_at:
			differ += 1
	assert_eq(differ, 20)


func test_four_steady_squeezes_cut_it() -> void:
	var r: Dictionary = _pump(PuzzlePump.make("gate", 1), 0.9)
	var s: Dictionary = r.state
	assert_true(PuzzlePump.solved(s))
	assert_eq(s.last, "cut")
	assert_eq(PuzzlePump.steps(s), 4)
	assert_eq(int(s.mistakes), 0, "smooth and steady is quiet")


func test_a_squeeze_bites_once_until_opened_again() -> void:
	var s := PuzzlePump.make("gate", 2)
	var h := 0.0
	while s.last != "bite":
		h += 0.01
		s = PuzzlePump.move(s, h, 0.1)
	assert_eq(PuzzlePump.steps(s), 1)
	for k in 3:  # wiggle near the top: no more bites
		s = PuzzlePump.move(s, 0.8, 0.5)
		s = PuzzlePump.move(s, 0.97, 0.5)
	assert_eq(PuzzlePump.steps(s), 1, "open them past the open mark first")
	s = PuzzlePump.move(s, 0.1, 0.1)
	assert_true(s.armed)


func test_too_fast_squeaks_and_the_bite_slips() -> void:
	var s: Dictionary = _pump(PuzzlePump.make("gate", 3), 0.9, false, DT, 0.0, 2.0, null, 1.2).state
	assert_gt(float(s.bite), 0.9)
	var before: float = s.bite
	s = PuzzlePump.let_go(s)
	var h := 0.0
	while s.last != "squeak" and h < 1.0:
		h += PuzzlePump.limit(s, false) * 2.5 * DT
		s = PuzzlePump.move(s, h, DT)
	assert_eq(s.last, "squeak")
	assert_almost_eq(float(s.bite), before - PuzzlePump.SLIP, 0.001, "the bite slips back half a step")
	assert_false(s.armed, "that squeeze is spoiled")
	assert_eq(int(s.mistakes), 1)
	s = PuzzlePump.move(s, 0.97, 1.0)
	assert_almost_eq(float(s.bite), before - PuzzlePump.SLIP, 0.001, "no bite until opened again")


func test_one_snap_shut_squeaks() -> void:
	var s := PuzzlePump.move(PuzzlePump.make("gate", 3), 1.0, DT)
	assert_eq(s.last, "squeak")
	assert_eq(float(s.bite), 0.0, "the bite never goes below none")


func test_easier_timing_raises_the_limit() -> void:
	var hard: Dictionary = _pump(PuzzlePump.make("gate", 4), 1.3, false, DT, 0.0, 2.0, null, 4.0).state
	var easy: Dictionary = _pump(PuzzlePump.make("gate", 4), 1.3, true, DT, 0.0, 2.0, null, 6.0).state
	assert_gt(int(hard.mistakes), 0, "30 % over the limit squeaks")
	assert_eq(int(easy.mistakes), 0, "made easier, it doesn't")
	assert_true(PuzzlePump.solved(easy))


func test_the_speed_rule_is_the_same_at_any_frame_rate() -> void:
	for fps in [8.0, 30.0, 60.0, 144.0, 1000.0]:
		var ok: Dictionary = _pump(PuzzlePump.make("gate", 5), 0.9, false, 1.0 / fps)
		assert_true(PuzzlePump.solved(ok.state), "%d fps at 90 %% of the limit: cut" % fps)
		assert_eq(int(ok.state.mistakes), 0, "%d fps: quiet" % fps)
		var rushed: Dictionary = _pump(PuzzlePump.make("gate", 5), 2.0, false, 1.0 / fps, 0.0, 2.0, null, 3.0)
		assert_gt(int(rushed.state.mistakes), 0, "%d fps at twice the limit: squeaks" % fps)


func test_pausing_then_yanking_in_the_rules_squeaks() -> void:
	var s := PuzzlePump.make("gate", 5)
	s = PuzzlePump.move(s, 0.25, 0.7)  # held part-open a while
	s = PuzzlePump.move(s, 0.95, 0.7)  # then one yank
	assert_eq(s.last, "squeak")


func test_a_frame_hitch_doesnt_squeak() -> void:
	var s := PuzzlePump.make("gate", 6)
	var v: float = PuzzlePump.limit(s, false) * 0.8
	var h := 0.0
	for i in 10:
		h += v * DT
		s = PuzzlePump.move(s, h, DT)
	h += v * 0.2  # one 0.2 s hitch (5 fps for a moment), the same pace
	s = PuzzlePump.move(s, h, 0.2)
	assert_ne(s.last, "squeak")


func test_always_solvable_200_layouts_even_sloppy() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 632
	var worst := 0.0
	for night in 200:
		var target: String = ["gate", "hatch", "bullion_cage"][night % 3]
		var neat: Dictionary = _pump(PuzzlePump.make(target, night), 0.9)
		assert_true(PuzzlePump.solved(neat.state), "%s night %d: steady" % [target, night])
		var sloppy: Dictionary = _pump(PuzzlePump.make(target, night), 0.9, false, DT, 0.3, 2.0, r)
		assert_true(PuzzlePump.solved(sloppy.state), "%s night %d: sloppy gets there" % [target, night])
		var easy: Dictionary = _pump(PuzzlePump.make(target, night), 1.4, true)
		assert_true(PuzzlePump.solved(easy.state), "%s night %d: Easier, 40 %% over the normal limit" % [target, night])
		worst = maxf(worst, float(sloppy.t))
	gut.p("sloppy pumper's worst: %.1f s" % worst)


func test_practised_time_is_in_the_band() -> void:
	var worst := 0.0
	var best := 99.0
	for night in 40:
		var t: float = 0.25 + float(_pump(PuzzlePump.make("gate", night), 0.9).t)  # 250 ms to start
		worst = maxf(worst, t)
		best = minf(best, t)
	gut.p("practised pump: %.2f-%.2f s" % [best, worst])
	assert_between(best, 2.0, 3.0, "spec: practised 2-3 s")
	assert_between(worst, 2.0, 3.0)
	assert_lt(worst, ChainedGate.CUT_TIME * 1.5, "within 1.5 times the hold it replaces")
	assert_gt(best, HoldGate.required(ToolPuzzles.MIN.pump) + 0.2, "the host's minimum never refuses a practised cut")


# --- The view -------------------------------------------------------------------

func _view(easy := false) -> PumpView:
	var v := PumpView.new()
	add_child_autofree(v)
	v.setup(PuzzlePump.make("gate", 9), easy)
	v.size = Vector2(360, 300)
	return v


func _button(v: PumpView, at: Vector2, pressed: bool) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = pressed
	b.position = at
	v._gui_input(b)


func _motion(v: PumpView, at: Vector2, dt: float) -> void:
	v._last_us = Time.get_ticks_usec() - int(dt * 1000000.0)
	var m := InputEventMouseMotion.new()
	m.position = at
	v._gui_input(m)


func test_the_view_squeezes_with_the_mouse() -> void:
	var v := _view()
	var g := v.grab_point()
	var speed: float = PuzzlePump.limit(v.state, false) * 0.85
	for k in PuzzlePump.BITES:
		_button(v, g, true)
		var h := 0.0
		while h < 0.97:
			h = minf(0.97, h + speed * DT)
			_motion(v, Vector2(g.x, v.y_for(h, g.y, 0.0)), DT)
		_button(v, g, false)
		v._process(DT)  # let go: they spring open
		assert_eq(float(v.state.handle), 0.0)
	assert_true(PuzzlePump.solved(v.state))


func test_a_squeak_in_the_view_is_a_mistake_and_a_locked_view_bites_nothing() -> void:
	var v := _view()
	var kinds: Array = []
	v.mistake.connect(func(k: String) -> void: kinds.append(k))
	var g := v.grab_point()
	_button(v, g, true)
	_motion(v, Vector2(g.x, v.y_for(1.0, g.y, 0.0)), DT)
	assert_eq(kinds, ["squeak"])
	_motion(v, g, 0.2)
	v.locked = true
	_motion(v, Vector2(g.x, v.y_for(0.97, g.y, 0.0)), 1.0)
	assert_eq(float(v.state.bite), 0.0, "held through the pause: no bite")


func test_holding_still_then_yanking_squeaks() -> void:
	var v := _view()
	var kinds: Array = []
	v.mistake.connect(func(k: String) -> void: kinds.append(k))
	var g := v.grab_point()
	_button(v, g, true)
	_motion(v, Vector2(g.x, v.y_for(0.9, g.y, 0.0)), 0.7)  # after 0.7 s held still: one yank to the bite
	assert_eq(kinds, ["squeak"], "not averaged over the idle time before it")


func test_a_squeeze_in_the_pause_after_a_squeak_doesnt_bite() -> void:
	var v := _view()
	var g := v.grab_point()
	_button(v, g, true)
	_motion(v, Vector2(g.x, v.y_for(1.0, g.y, 0.0)), DT)
	assert_eq(int(v.state.mistakes), 1)
	v.locked = true
	_motion(v, Vector2(g.x, v.y_for(0.05, g.y, 0.0)), 0.1)  # open and shut again inside the pause
	_motion(v, Vector2(g.x, v.y_for(0.97, g.y, 0.0)), 0.5)
	v.locked = false
	_motion(v, Vector2(g.x, v.y_for(0.98, g.y, 0.0)), 0.5)  # a nudge after it
	assert_eq(float(v.state.bite), 0.0, "open them again after the pause first")


func test_a_trigger_already_pulled_when_it_opens_doesnt_squeak() -> void:
	var v := _view()
	v._last_us = 0
	v.pad_axis(0.8)
	v._last_us = Time.get_ticks_usec() - int(DT * 1000000.0)
	v.pad_axis(0.82)
	assert_eq(int(v.state.mistakes), 0, "the first reading is where the handles are")
	assert_eq(float(v.state.bite), 0.0, "and not a squeeze")


func test_the_trigger_is_the_handles() -> void:
	var v := _view()
	var speed: float = PuzzlePump.limit(v.state, false) * 0.85
	for k in PuzzlePump.BITES:
		var h := 0.0
		while h < 0.97:
			h = minf(0.97, h + speed * DT)
			v._last_us = Time.get_ticks_usec() - int(DT * 1000000.0)
			v.pad_axis(h)
		v._last_us = Time.get_ticks_usec() - int(0.2 * 1000000.0)
		v.pad_axis(0.0)
	assert_true(PuzzlePump.solved(v.state), "pulled smoothly four times")
	assert_eq(int(v.state.mistakes), 0)


func test_a_half_cut_is_kept_for_ten_seconds() -> void:
	var half: Dictionary = _pump(PuzzlePump.make("gate", 2), 0.9, false, DT, 0.0, 2.0, null, 1.4).state
	assert_true(float(half.bite) >= 1.0 and not PuzzlePump.solved(half))
	var kept := {"state": half, "spent": 1.0, "closed_ms": 1000}
	assert_eq(PuzzlePanel.kept_state(kept, "pump", 1000 + 9000), half)
	assert_eq(PuzzlePanel.kept_state(kept, "pump", 1000 + 11000), {})


# --- The host, at the jewellers' chained gate ----------------------------------------

var heist
var client: FakePlayer
var puzzles: PuzzleHost
var squeaks := 0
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
	heist._swap_level("jewelry")
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids.erase(CLIENT)
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	var o: Node3D = heist.level.obstacles["gate"]
	client.global_position = Vector3(o.global_position.x, 0.1, o.global_position.z + 1.2)
	for t in heist.get_tools():
		t.carried_by = CLIENT if t.tool_id == "bolt_cutters" else 0
	puzzles = heist.get_puzzles()
	squeaks = 0
	noises = []
	heist.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "cutter_squeak":
			squeaks += 1)
	heist.noise_made.connect(func(_p: Vector3, r: float, _w: bool) -> void: noises.append(r))


func _gate() -> Node3D:
	return heist.level.obstacles["gate"]


func _offer() -> Dictionary:
	return _gate().get_interaction("gate", CLIENT)


func test_the_gate_offers_the_pump() -> void:
	_host()
	assert_eq(_offer().get("puzzle"), "pump")
	assert_eq(_offer().get("tool"), "bolt_cutters")
	assert_eq(float(_offer().time), ChainedGate.CUT_TIME)


func test_hatches_and_bullion_cages_offer_the_pump() -> void:
	for path in ["res://scripts/gameplay/obstacles/hatch.gd", "res://scripts/levels/grand_bank/bullion_cage.gd"]:
		var src: String = load(path).source_code
		assert_string_contains(src, '"puzzle": "pump"', path)
	assert_true(Hatch.new() is ChainedGate and BullionCage.new() is ChainedGate, "both squeak as a chained gate does")


func test_the_pay_phone_keeps_its_own_cut() -> void:
	var src: String = load("res://scripts/gameplay/obstacles/pay_phone.gd").source_code
	assert_false('"puzzle": "pump"' in src, "the phone's tangle is #633's")


func test_a_forged_instant_cut_is_refused() -> void:
	_host()
	assert_true(puzzles.open_for(CLIENT, "gate"))
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - 0.1
	assert_false(heist.interact_ok(CLIENT, "gate", _offer()), "too quick")
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - ToolPuzzles.MIN.pump
	assert_true(heist.interact_ok(CLIENT, "gate", _offer()), "at the minimum it works")


func test_a_squeak_is_a_small_noise_never_the_alarm() -> void:
	_host()
	puzzles.open_for(CLIENT, "gate")
	assert_true(puzzles.mistake_for(CLIENT, "gate", "squeak"))
	assert_eq(squeaks, 1)
	assert_eq(noises, [PuzzlePump.SQUEAK_NOISE])
	assert_lt(PuzzlePump.SQUEAK_NOISE, ChainedGate.NOISE_RADIUS, "quieter than forcing it")
	assert_false(heist.is_alarm())
	assert_false(_gate().open)
	client.global_position += Vector3(HoldGate.MOVE_LIMIT + 0.5, 0, 0)
	assert_false(puzzles.mistake_for(CLIENT, "gate", "squeak"), "not from across the yard")


func test_the_lemon_cutters_squeak_on_the_first_squeeze() -> void:
	_host()
	var lt: LemonTools = heist.get_lemons()
	lt.lemon = "bolt_cutters"
	puzzles.open_for(CLIENT, "gate")
	assert_eq(noises, [], "opening the pump: nothing yet")
	puzzles.step_for(CLIENT, "gate")
	assert_eq(noises, [LemonTools.SQUEAK_RADIUS], "the first squeeze: the lemon squeaks")
	puzzles.step_for(CLIENT, "gate")
	assert_eq(noises.size(), 1, "once an opening")
	puzzles.close_for(CLIENT, "gate")
	puzzles.open_for(CLIENT, "gate")
	assert_true(puzzles.mistake_for(CLIENT, "gate", "squeak"))
	assert_eq(noises, [LemonTools.SQUEAK_RADIUS, LemonTools.SQUEAK_RADIUS, PuzzlePump.SQUEAK_NOISE],
		"a squeak is a squeeze too: the lemon's, then the squeak's own")


func test_hold_instead_is_the_plain_hold() -> void:
	_host()
	var held := ToolPuzzles.as_hold(_offer())
	assert_false(held.has("puzzle"))
	assert_almost_eq(float(held.time), ChainedGate.CUT_TIME * ToolPuzzles.HOLD_INSTEAD, 0.001)
