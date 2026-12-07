extends GutTest
## The glass cutter's circle (#631, spec #627): seeded circles, tracing either
## way, rushing leaves gaps, the crack meter and its crack, Easier timing, a
## scripted solver over 200 layouts (a sloppy one too), the practised time,
## the view with mouse and pad, the panel keeping a half cut for 10 s, and the
## host at a display case (the crack's noise, never the alarm).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const CLIENT := 5
const DT := 1.0 / 60.0


class FakePlayer extends Node3D:
	var public_profile := {}
	var puzzle_free := true
	var _heist: Node

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


## Go round from where the circle's dots start, `dir` +1/-1, at `pace` of the
## wheel's top speed, off the line by up to `wobble` radii at random; `slip`
## is the chance a frame drifts out by `slip_off` radii. Returns the state and
## the seconds it took (pressing again after a crack), or gives up after `limit` s.
func _trace(s: Dictionary, dir: float, pace: float, easy := false, wobble := 0.0, slip := 0.0,
		slip_off := 0.0, limit := 60.0, r: RandomNumberGenerator = null, dt := DT) -> Dictionary:
	var a: float = s.start
	var t := 0.0
	s = PuzzleCircle.press(s, PuzzleCircle.point_at(s, a), easy)
	while not s.cut and t < limit:
		a += dir * PuzzleCircle.MAX_TURN * pace * dt
		var p := PuzzleCircle.point_at(s, a)
		var off := 0.0
		if r != null:
			off = r.randf_range(-wobble, wobble)
			if r.randf() < slip:
				off = slip_off
		p *= 1.0 + off
		s = PuzzleCircle.move(s, p, dt, easy)
		t += dt
		if s.last == "crack":
			t += 0.5  # the panel's lock
			s = PuzzleCircle.press(s, PuzzleCircle.point_at(s, a), easy)
	return {"state": s, "t": t}


# --- The rules ------------------------------------------------------------------

func test_same_seed_same_circle_and_targets_differ() -> void:
	assert_eq(PuzzleCircle.make("case:0", 7), PuzzleCircle.make("case:0", 7))
	var differ := 0
	for night in 20:
		var a := PuzzleCircle.make("case:0", night)
		var b := PuzzleCircle.make("case:1", night)
		if a.radius != b.radius or a.lobes != b.lobes or a.start != b.start:
			differ += 1
	assert_eq(differ, 20, "two cases on the same night get different circles")


func test_tracing_either_way_cuts_it_and_the_cup_pops_it() -> void:
	for dir in [1.0, -1.0]:
		var s: Dictionary = _trace(PuzzleCircle.make("case:2", 3), dir, 0.9).state
		assert_true(s.cut, "round the circle (%+.0f)" % dir)
		assert_false(PuzzleCircle.solved(s), "not until the disc is out")
		assert_eq(PuzzleCircle.steps(s), 4)
		s = PuzzleCircle.pop(s)
		assert_eq(s.last, "pop")
		assert_true(PuzzleCircle.solved(s))
		assert_eq(PuzzleCircle.steps(s), 5)


func test_the_cup_does_nothing_before_the_circle_is_cut() -> void:
	var s := PuzzleCircle.make("case:0", 1)
	s = PuzzleCircle.pop(s)
	assert_eq(s.last, "")
	assert_false(PuzzleCircle.solved(s))


func test_rushing_skips() -> void:
	var r: Dictionary = _trace(PuzzleCircle.make("case:0", 4), 1.0, 1.5, false, 0.0, 0.0, 0.0, 3.0)
	assert_false(r.state.cut, "round faster than the wheel bites: it skips")
	assert_lt(PuzzleCircle.coverage(r.state), 0.15, "only the first moment, before it got going")
	assert_eq(r.state.last, "skip")
	var slow := PuzzleCircle.move(r.state, PuzzleCircle.point_at(r.state, (r.state.at as Vector2).angle() + 0.02), 0.2)
	slow = PuzzleCircle.move(slow, PuzzleCircle.point_at(slow, (slow.at as Vector2).angle() + 0.02), 0.2)
	assert_eq(slow.last, "score", "slow down and it bites again")


func test_the_speed_rule_is_the_same_at_any_frame_rate() -> void:
	for fps in [8.0, 30.0, 60.0, 144.0, 1000.0]:
		var ok: Dictionary = _trace(PuzzleCircle.make("case:0", 4), 1.0, 0.9, false, 0.0, 0.0, 0.0, 10.0, null, 1.0 / fps)
		assert_true(ok.state.cut, "%d fps at 90 %% of top speed: cut" % fps)
		assert_between(float(ok.t), 2.7, 3.3, "%d fps: about the same time" % fps)
		var rushed: Dictionary = _trace(PuzzleCircle.make("case:0", 4), 1.0, 3.0, false, 0.0, 0.0, 0.0, 3.0, null, 1.0 / fps)
		assert_false(rushed.state.cut, "%d fps at 3 times top speed: it skips" % fps)


func test_a_frame_hitch_doesnt_skip() -> void:
	var s := PuzzleCircle.make("case:0", 4)
	var a: float = s.start
	s = PuzzleCircle.press(s, PuzzleCircle.point_at(s, a))
	for i in 30:
		a += PuzzleCircle.MAX_TURN * 0.9 * DT
		s = PuzzleCircle.move(s, PuzzleCircle.point_at(s, a), DT)
	a += PuzzleCircle.MAX_TURN * 0.9 * 0.3  # a 0.3 s hitch: one move, the same pace
	s = PuzzleCircle.move(s, PuzzleCircle.point_at(s, a), 0.3)
	assert_eq(s.last, "score", "the pace was right all along")


func test_flicking_in_short_strokes_doesnt_beat_the_speed() -> void:
	var s := PuzzleCircle.make("case:0", 4)
	var a: float = s.start
	var t := 0.0
	while t < 1.2:  # press, one quick 0.5 rad flick in 2 frames, lift, again
		s = PuzzleCircle.press(s, PuzzleCircle.point_at(s, a), false, DT)
		for k in 2:
			a += 0.25
			s = PuzzleCircle.move(s, PuzzleCircle.point_at(s, a), DT)
		s = PuzzleCircle.release(s)
		t += 3.0 * DT
	assert_lt(PuzzleCircle.coverage(s), 0.25, "round in 1.2 s of flicks: mostly skipped")


func test_a_jump_scores_nothing() -> void:
	var s := PuzzleCircle.make("case:0", 4)
	s = PuzzleCircle.press(s, PuzzleCircle.point_at(s, 0.0))
	s = PuzzleCircle.move(s, PuzzleCircle.point_at(s, PI), 1.0)
	assert_eq(PuzzleCircle.coverage(s), 0.0, "across the glass in one go: not a cut")


func test_pressing_away_from_the_line_does_nothing() -> void:
	var s := PuzzleCircle.make("case:0", 4)
	s = PuzzleCircle.press(s, Vector2.ZERO)
	assert_false(s.down)
	s = PuzzleCircle.move(s, Vector2(0.1, 0), 0.5)
	assert_eq(s.crack, 0.0, "the wheel isn't down: no scratch")


func test_off_the_line_fills_the_meter_and_a_full_meter_cracks() -> void:
	var s: Dictionary = _trace(PuzzleCircle.make("case:0", 5), 1.0, 0.9, false, 0.0, 0.0, 0.0, 1.0).state
	assert_gt(PuzzleCircle.coverage(s), 0.2)
	var a: float = (s.at as Vector2).angle()
	var out := PuzzleCircle.point_at(s, a) * (1.0 + PuzzleCircle.TOL * 2.0)
	s = PuzzleCircle.move(s, out, 0.1)
	assert_eq(s.last, "off")
	assert_almost_eq(float(s.crack), PuzzleCircle.FILL * 0.1, 0.001)
	var hitch := PuzzleCircle.move(s, out, 2.0)
	assert_almost_eq(float(hitch.crack), PuzzleCircle.FILL * 0.2, 0.001, "a frame hitch fills it no more than a tenth of a second does")
	assert_eq((s.scratches as Array).size(), 1, "a scratch where it went")
	for i in 10:
		s = PuzzleCircle.move(s, out, 0.1)
		if s.last == "crack":
			break
	assert_eq(s.last, "crack")
	assert_eq(PuzzleCircle.coverage(s), 0.0, "the cut so far is lost")
	assert_eq(s.crack, 0.0, "the meter empties")
	assert_false(s.down, "the wheel comes off")
	assert_eq(s.mistakes, 1)


func test_back_on_the_line_the_meter_drains() -> void:
	var s := PuzzleCircle.make("case:0", 5)
	s = PuzzleCircle.press(s, PuzzleCircle.point_at(s, 0.0))
	s = PuzzleCircle.move(s, PuzzleCircle.point_at(s, 0.0) * 1.3, 0.1)
	var full: float = s.crack
	s = PuzzleCircle.move(s, PuzzleCircle.point_at(s, 0.01), 0.1)
	assert_almost_eq(float(s.crack), full - PuzzleCircle.DRAIN * 0.1, 0.001)


func test_easier_timing_widens_the_line_and_slows_the_meter() -> void:
	var s := PuzzleCircle.make("case:0", 6)
	var p := PuzzleCircle.point_at(s, 1.0) * (1.0 + PuzzleCircle.TOL * 1.5)
	s = PuzzleCircle.press(s, PuzzleCircle.point_at(s, 1.0), true)
	var e := PuzzleCircle.move(s, p, 0.1, true)
	assert_eq(e.crack, 0.0, "1.5 tolerances out is still on the line, made easier")
	var h := PuzzleCircle.move(PuzzleCircle.press(s, PuzzleCircle.point_at(s, 1.0)), p * 1.2, 0.1)
	var he := PuzzleCircle.move(s, p * 1.2, 0.1, true)
	assert_almost_eq(float(he.crack), float(h.crack) / 2.0, 0.001, "and the meter fills half as fast")


func test_always_solvable_200_layouts_even_sloppy() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 631
	var worst := 0.0
	for night in 200:
		var target := "case:%d" % (night % 7)
		var neat: Dictionary = _trace(PuzzleCircle.make(target, night), 1.0 if night % 2 else -1.0, 0.95, false, PuzzleCircle.TOL * 0.6, 0.0, 0.0, 60.0, r)
		assert_true(neat.state.cut, "%s night %d: a steady hand" % [target, night])
		var sloppy: Dictionary = _trace(PuzzleCircle.make(target, night), 1.0, 0.95, false, PuzzleCircle.TOL * 0.6, 0.12,
			PuzzleCircle.TOL * 3.0, 60.0, r)
		assert_true(sloppy.state.cut, "%s night %d: a sloppy one gets there too" % [target, night])
		var easy: Dictionary = _trace(PuzzleCircle.make(target, night), 1.0, 0.95, true, PuzzleCircle.TOL * 1.2, 0.0, 0.0, 60.0, r)
		assert_true(easy.state.cut, "%s night %d: Easier, twice the error" % [target, night])
		worst = maxf(worst, float(sloppy.t))
	gut.p("sloppy solver's worst: %.1f s" % worst)


func test_practised_time_is_in_the_band() -> void:
	# 250 ms to find the line, round at 95 % of the wheel's top speed, 250 ms to
	# reach the cup and click it.
	var worst := 0.0
	var best := 99.0
	for night in 40:
		var r: Dictionary = _trace(PuzzleCircle.make("case:0", night), 1.0, 0.95)
		var t: float = 0.25 + float(r.t) + 0.25
		worst = maxf(worst, t)
		best = minf(best, t)
	gut.p("practised circle: %.2f-%.2f s" % [best, worst])
	assert_between(best, 3.0, 4.0, "spec: practised 3-4 s")
	assert_between(worst, 3.0, 4.0)
	assert_lt(worst, DisplayCase.CUT_TIME * 1.5, "within 1.5 times the hold it replaces")
	assert_gt(best, HoldGate.required(ToolPuzzles.MIN.circle) + 0.3, "the host's minimum never refuses a practised cut")


# --- The view -------------------------------------------------------------------

func _view(easy := false) -> CircleView:
	var v := CircleView.new()
	add_child_autofree(v)
	v.setup(PuzzleCircle.make("case:0", 9), easy)
	v.size = Vector2(360, 300)
	return v


func _mouse(v: CircleView, at: Vector2, pressed = null) -> void:
	if pressed == null:
		var m := InputEventMouseMotion.new()
		m.position = at
		v._gui_input(m)
	else:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = pressed
		b.position = at
		v._gui_input(b)


func test_the_view_cuts_with_the_mouse_and_pops_the_cup() -> void:
	var v := _view()
	var a: float = v.state.start
	_mouse(v, v.to_px(PuzzleCircle.point_at(v.state, a)), true)
	assert_true(v.state.down)
	for i in 400:
		a += PuzzleCircle.MAX_TURN * 0.9 * DT
		v._last_us = Time.get_ticks_usec() - int(DT * 1000000.0)  # a frame between moves
		_mouse(v, v.to_px(PuzzleCircle.point_at(v.state, a)))
		if v.state.cut:
			break
	assert_true(v.state.cut)
	_mouse(v, v.cup_pos(), false)
	_mouse(v, v.cup_pos(), true)
	assert_true(PuzzleCircle.solved(v.state))


func test_a_crack_in_the_view_is_a_mistake_and_a_locked_view_cuts_nothing() -> void:
	var v := _view()
	var kinds: Array = []
	v.mistake.connect(func(k: String) -> void: kinds.append(k))
	var a: float = v.state.start
	_mouse(v, v.to_px(PuzzleCircle.point_at(v.state, a)), true)
	for i in 10:
		v._last_us = Time.get_ticks_usec() - 100000
		_mouse(v, v.to_px(Vector2.ZERO + Vector2(0.2, 0.1)))
	assert_eq(kinds, ["crack"])
	v.locked = true
	_mouse(v, v.to_px(PuzzleCircle.point_at(v.state, a)), true)
	assert_false(v.state.down, "locked after a crack: the wheel stays up")


func test_a_held_button_cuts_again_when_the_lock_ends() -> void:
	var v := _view()
	var a: float = v.state.start
	_mouse(v, v.to_px(PuzzleCircle.point_at(v.state, a)), true)
	for i in 10:
		v._last_us = Time.get_ticks_usec() - 100000
		_mouse(v, v.to_px(Vector2(0.2, 0.1)))
	assert_eq(int(v.state.mistakes), 1, "cracked")
	v.locked = true
	_mouse(v, v.to_px(PuzzleCircle.point_at(v.state, a)))  # back on the line, the button still held
	v._process(DT)
	assert_false(v.state.down, "locked: still up")
	v.locked = false
	v._process(DT)
	assert_true(v.state.down, "the lock over: the wheel goes back down by itself")


func test_a_pad_thumb_easing_off_the_rim_stays_on_the_line() -> void:
	var v := _view()
	for len in [0.65, 0.8, 1.0]:
		v.pad_stick(Vector2(0.0, -len))
		var p: Vector2 = v._stick_point()
		assert_lt(PuzzleCircle.off_line(v.state, p), 0.001, "stick at %.2f: on the line" % len)


func test_the_pad_stick_goes_round_and_the_trigger_holds_the_wheel() -> void:
	var v := _view()
	var a: float = v.state.start
	v.pad_stick(Vector2(cos(a), sin(a)))
	v.pad_axis(1.0)
	assert_true(v.state.down, "the trigger puts the wheel down where the stick points")
	for i in 400:
		a += PuzzleCircle.MAX_TURN * 0.9 * DT
		v.pad_stick(Vector2(cos(a), sin(a)))
		v._last_us = Time.get_ticks_usec() - int(DT * 1000000.0)
		v._process(DT)
		if v.state.cut:
			break
	assert_true(v.state.cut, "round with the stick")
	v.pad_axis(0.0)
	v.pad_pick()
	assert_true(PuzzleCircle.solved(v.state), "A pops the disc")


# --- The panel: a half cut is kept for 10 s ------------------------------------------

func test_a_half_cut_is_kept_for_ten_seconds_then_starts_fresh() -> void:
	var half: Dictionary = _trace(PuzzleCircle.make("case:0", 2), 1.0, 0.9, false, 0.0, 0.0, 0.0, 1.0).state
	var kept := {"state": half, "spent": 1.0, "closed_ms": 1000}
	assert_eq(PuzzlePanel.kept_state(kept, "circle", 1000 + 9000), half, "9 s later: the cut is still there")
	assert_eq(PuzzlePanel.kept_state(kept, "circle", 1000 + 11000), {}, "11 s later: start again")
	assert_eq(PuzzlePanel.kept_state({"state": {"a": 1}, "closed_ms": 0}, "wires", 99999), {"a": 1}, "discrete steps stay")


# --- The host, at a display case in the jewelry store --------------------------------

var heist
var client: FakePlayer
var puzzles: PuzzleHost
var cracks := 0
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
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	heist.unmasked_ids.erase(CLIENT)  # masked up: the case is for robbers
	var o: Node3D = heist.level.obstacles["case:0"]
	client.global_position = Vector3(o.global_position.x, 0.1, o.global_position.z + 1.2)
	for t in heist.get_tools():
		t.carried_by = CLIENT if t.tool_id == "glass_cutter" else 0
	puzzles = heist.get_puzzles()
	cracks = 0
	noises = []
	heist.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "glass_crack":
			cracks += 1)
	heist.noise_made.connect(func(_p: Vector3, r: float, _w: bool) -> void: noises.append(r))


func _offer() -> Dictionary:
	return heist.level.obstacles["case:0"].get_interaction("case:0", CLIENT)


func test_the_case_offers_the_circle() -> void:
	_host()
	assert_eq(_offer().get("puzzle"), "circle")
	assert_eq(_offer().get("tool"), "glass_cutter")
	assert_eq(float(_offer().time), DisplayCase.CUT_TIME, "the hold it replaces, for Hold instead")


func test_skylights_and_glass_doors_offer_the_circle() -> void:
	for path in ["res://scripts/gameplay/obstacles/skylight.gd", "res://scripts/gameplay/obstacles/glass_door.gd"]:
		var src: String = load(path).source_code
		assert_string_contains(src, '"puzzle": "circle"', path)
		assert_string_contains(src, "func _noise_at", path)


func test_a_forged_instant_cut_is_refused_and_a_real_one_opens_it_quietly() -> void:
	_host()
	assert_true(puzzles.open_for(CLIENT, "case:0"))
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - 0.1
	assert_false(heist.interact_ok(CLIENT, "case:0", _offer()), "too quick")
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - ToolPuzzles.MIN.circle
	assert_true(heist.interact_ok(CLIENT, "case:0", _offer()), "at the minimum it works")


func test_a_crack_is_loud_but_never_smashes_the_case_or_trips_the_alarm() -> void:
	_host()
	puzzles.open_for(CLIENT, "case:0")
	assert_true(puzzles.mistake_for(CLIENT, "case:0", "crack"))
	assert_eq(cracks, 1)
	assert_eq(noises, [PuzzleCircle.CRACK_NOISE])
	assert_false(heist.is_alarm(), "never the case's alarm")
	assert_false(heist.level.obstacles["case:0"].open, "the glass holds")


func test_no_cracks_from_across_the_room_or_without_the_cutter() -> void:
	_host()
	puzzles.open_for(CLIENT, "case:0")
	client.global_position += Vector3(HoldGate.MOVE_LIMIT + 0.5, 0, 0)
	assert_false(puzzles.mistake_for(CLIENT, "case:0", "crack"), "walked off with it open: no noise on demand")
	client.global_position -= Vector3(HoldGate.MOVE_LIMIT + 0.5, 0, 0)
	for t in heist.get_tools():
		t.carried_by = 0
	assert_false(puzzles.mistake_for(CLIENT, "case:0", "crack"), "the cutter dropped: the case offers a smash, not the circle")
	assert_eq(noises, [])


class FakeHeist extends Node:
	signal heist_event(kind: String, data: Dictionary)
	var noises: Array = []

	func make_noise(at: Vector3, radius: float, _w := false) -> void:
		noises.append([at, radius])


func test_a_skylights_crack_is_heard_below_a_glass_doors_at_the_door() -> void:
	for glass in [Skylight.new(), GlassDoor.new()]:
		var fh := FakeHeist.new()
		add_child_autofree(fh)
		glass.heist = fh
		add_child_autofree(glass)
		glass.global_position = Vector3(2, Level.ROOF_Y, 3)
		glass.puzzle_mistake(CLIENT, "circle", "crack")
		var below := glass is GlassDoor
		assert_eq(fh.noises.size(), 1)
		assert_eq(float(fh.noises[0][1]), PuzzleCircle.CRACK_NOISE)
		assert_almost_eq((fh.noises[0][0] as Vector3).y, Level.ROOF_Y if below else 0.0, 0.01,
			"a glass door: at the door; a skylight: in the room below")
		assert_false(glass.open, "the pane holds")


func test_hold_instead_is_the_plain_hold() -> void:
	_host()
	var held := ToolPuzzles.as_hold(_offer())
	assert_false(held.has("puzzle"))
	assert_almost_eq(float(held.time), DisplayCase.CUT_TIME * ToolPuzzles.HOLD_INSTEAD, 0.001)
