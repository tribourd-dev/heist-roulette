extends GutTest
## The jammer: tune the wave (#636, spec #627). Two knobs, speed and height,
## seeded near the camera's; within tolerance for 0.5 s jams it; no match in
## 4 s (Easier: 7 s, a wider tolerance) is a feedback whine: a 3 m noise and 15 s
## more recharge. The host opens it at the camera's range, not an arm's, and
## refuses a forged instant solve.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const JammerScript := preload("res://scripts/gameplay/jammer.gd")
const CLIENT := 5


class FakePlayer extends Node3D:
	var public_profile := {}
	var puzzle_free := true
	var _heist: Node

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


func _tuned(s: Dictionary) -> Dictionary:
	for k in PuzzleWave.KNOBS:
		s = PuzzleWave.turn(s, k, float(s.want[k]))
	return s


# --- The rules ------------------------------------------------------------------

func test_seeded_per_camera_and_night() -> void:
	assert_eq(PuzzleWave.make("camera:Cam1", 3), PuzzleWave.make("camera:Cam1", 3))
	var differ := 0
	for i in 20:
		if PuzzleWave.make("camera:Cam1", i).want != PuzzleWave.make("camera:Cam2", i).want:
			differ += 1
	assert_gt(differ, 15, "another camera, another wave")


func test_the_knobs_start_near_but_not_on_it() -> void:
	for i in 200:
		var s := PuzzleWave.make("camera:Cam%d" % (i % 7), i)
		for k in PuzzleWave.KNOBS:
			var off := absf(float(s.knob[k]) - float(s.want[k]))
			assert_between(float(s.knob[k]), 0.0, 1.0, "on the dial")
			assert_between(off, PuzzleWave.START_MIN - 0.0001, PuzzleWave.START_MAX + 0.0001, "near the answer")
		assert_false(PuzzleWave.matched(s, true), "never matched from the start, even on Easier")


func test_a_held_match_jams_it() -> void:
	var s := _tuned(PuzzleWave.make("camera:Cam1", 1))
	assert_true(PuzzleWave.matched(s))
	assert_almost_eq(PuzzleWave.closeness(s), 1.0, 0.001)
	s = PuzzleWave.tick(s, 0.3)
	assert_false(PuzzleWave.solved(s), "held 0.3 s: not yet")
	s = PuzzleWave.tick(s, 0.25)
	assert_eq(s.last, "jammed")
	assert_true(PuzzleWave.solved(s) and PuzzleWave.over(s))
	assert_eq(PuzzleWave.steps(s), 1)
	assert_eq(PuzzleWave.turn(s, "speed", 0.0).knob, s.knob, "done: the knobs are still")


func test_slipping_off_starts_the_hold_again() -> void:
	var s := _tuned(PuzzleWave.make("camera:Cam1", 1))
	s = PuzzleWave.tick(s, 0.4)
	s = PuzzleWave.turn(s, "height", float(s.want.height) + 0.2)
	s = PuzzleWave.tick(s, 0.1)
	assert_eq(float(s.held), 0.0)
	s = _tuned(s)
	s = PuzzleWave.tick(s, 0.3)
	assert_false(PuzzleWave.solved(s), "the 0.5 s is in a row")


func test_within_tolerance_on_both_knobs() -> void:
	var s := _tuned(PuzzleWave.make("camera:Cam1", 1))
	s = PuzzleWave.turn(s, "speed", float(s.want.speed) + PuzzleWave.TOL * 0.9)
	assert_true(PuzzleWave.matched(s))
	s = PuzzleWave.turn(s, "speed", float(s.want.speed) + PuzzleWave.TOL * 1.5)
	assert_false(PuzzleWave.matched(s), "one knob off is no match")
	assert_true(PuzzleWave.matched(s, true), "Easier's wider tolerance takes it")
	assert_gt(PuzzleWave.EASY_TOL, PuzzleWave.TOL)


func test_no_match_in_4_s_whines() -> void:
	var s := PuzzleWave.make("camera:Cam1", 1)
	for i in 39:
		s = PuzzleWave.tick(s, 0.1)
	assert_false(PuzzleWave.over(s), "3.9 s: still time")
	assert_almost_eq(PuzzleWave.time_left(s), 0.1, 0.01)
	s = PuzzleWave.tick(s, 0.15)
	assert_eq(s.last, "whine")
	assert_true(PuzzleWave.over(s) and not PuzzleWave.solved(s))
	assert_eq(PuzzleWave.tick(s, 1.0).last, "", "one whine")
	var e := PuzzleWave.tick(PuzzleWave.make("camera:Cam1", 1), PuzzleWave.WINDOW + 0.5, true)
	assert_false(PuzzleWave.over(e), "Easier: 7 s")
	assert_eq(PuzzleWave.EASY_WINDOW, 7.0)


func test_a_match_held_at_the_last_moment_still_counts() -> void:
	var s := PuzzleWave.make("camera:Cam1", 1)
	s = PuzzleWave.tick(s, PuzzleWave.WINDOW - 0.2)
	s = _tuned(s)
	for i in 40:  # frame by frame through the end of the window
		s = PuzzleWave.tick(s, 1.0 / 60.0)
	assert_true(PuzzleWave.solved(s), "matched 0.2 s before the whine, held through it")
	assert_false(bool(s.whined))
	var lost := PuzzleWave.tick(_tuned(PuzzleWave.tick(PuzzleWave.make("camera:Cam1", 1), PuzzleWave.WINDOW - 0.2)), 0.3)
	lost = PuzzleWave.turn(lost, "speed", float(lost.want.speed) + 0.2)
	assert_eq(PuzzleWave.tick(lost, 0.02).last, "whine", "lost after the time ran out: the whine")


func test_the_waves_line_up_only_when_tuned() -> void:
	var s := _tuned(PuzzleWave.make("camera:Cam1", 1))
	for x in [0.1, 0.5, 0.9]:
		assert_almost_eq(PuzzleWave.wave_y(s.knob.speed, s.knob.height, x, 2.0), PuzzleWave.wave_y(s.want.speed, s.want.height, x, 2.0), 0.0001)
	var far := 0.0
	for x in [0.1, 0.3, 0.5, 0.7, 0.9]:
		far = maxf(far, absf(PuzzleWave.wave_y(0.2, 0.5, x, 2.0) - PuzzleWave.wave_y(0.45, 0.5, x, 2.0)))
	assert_gt(far, 0.3, "a wrong speed is plain to see")


# --- The view ---------------------------------------------------------------------

func _view(easy := false) -> WaveView:
	var v := WaveView.new()
	v.setup(PuzzleWave.make("camera:Cam1", 4), easy)
	v.size = Vector2(400, 300)
	add_child_autofree(v)
	return v


func _drag(v: WaveView, k: String, dx: float) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = v.knob_center(k)
	v._gui_input(down)
	var m := InputEventMouseMotion.new()
	m.position = v.knob_center(k) + Vector2(dx, 0)
	m.relative = Vector2(dx, 0)
	v._gui_input(m)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = m.position
	v._gui_input(up)


func test_dragging_the_knobs_tunes_it() -> void:
	var v := _view()
	for k in PuzzleWave.KNOBS:
		_drag(v, k, (float(v.state.want[k]) - float(v.state.knob[k])) * WaveView.KNOB_TRAVEL)
	assert_true(PuzzleWave.matched(v.state))
	v._process(0.3)
	v._process(0.3)
	assert_true(PuzzleWave.solved(v.state))


func test_up_turns_it_up_and_the_wheel_notches() -> void:
	var v := _view()
	var was := float(v.state.knob.height)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = v.knob_center("height")
	v._gui_input(down)
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(0, -22)
	v._gui_input(m)
	assert_almost_eq(float(v.state.knob.height), clampf(was + 0.1, 0.0, 1.0), 0.001, "dragging up turns it up")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = v.knob_center("speed")
	var sp := float(v.state.knob.speed)
	v._gui_input(wheel)
	assert_almost_eq(float(v.state.knob.speed), clampf(sp - WaveView.WHEEL_STEP, 0.0, 1.0), 0.001)
	var away := InputEventMouseMotion.new()
	away.relative = Vector2(500, 0)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	v._gui_input(up)
	v._gui_input(away)
	assert_almost_eq(float(v.state.knob.speed), clampf(sp - WaveView.WHEEL_STEP, 0.0, 1.0), 0.001, "let go: moving turns nothing")


func test_the_pad_tunes_it() -> void:
	var v := _view(true)
	var want: Dictionary = v.state.want
	# The D-pad, a notch at a time.
	var guard := 0
	while absf(float(v.state.knob.speed) - float(want.speed)) > PuzzleWave.EASY_TOL * 0.5 and guard < 60:
		v.pad_move(Vector2i(1 if float(v.state.knob.speed) < float(want.speed) else -1, 0))
		guard += 1
	# The stick, held, for the height.
	guard = 0
	while absf(float(v.state.knob.height) - float(want.height)) > PuzzleWave.EASY_TOL * 0.5 and guard < 200:
		v.pad_stick(Vector2(0, -0.5 if float(v.state.knob.height) < float(want.height) else 0.5))
		v._process(0.02)
		guard += 1
	v.pad_stick(Vector2.ZERO)
	assert_true(PuzzleWave.matched(v.state, true), "%s vs %s" % [v.state.knob, want])
	for i in 10:
		v._process(0.06)
	assert_true(PuzzleWave.solved(v.state))


func test_the_view_whines_once() -> void:
	var v := _view()
	var heard: Array = []
	v.mistake.connect(func(k: String) -> void: heard.append(k))
	for i in 50:
		v._process(0.1)
	assert_eq(heard, ["whine"])


func test_a_guards_warning_holds_the_clock() -> void:
	var v := _view()
	v.paused = true
	for i in 60:
		v._process(0.1)
	assert_eq(float(v.state.t), 0.0, "frozen for a guard: no whine")
	v.paused = false
	v._process(0.1)
	assert_almost_eq(float(v.state.t), 0.1, 0.001)


func test_the_stick_turns_one_knob_at_a_time() -> void:
	var v := _view()
	var sp := float(v.state.knob.speed)
	v.pad_stick(Vector2(0.25, -0.9))  # up, with a little drift sideways
	v._process(0.5)
	assert_eq(float(v.state.knob.speed), sp, "the drift turns nothing")
	assert_ne(float(v.state.knob.height), float(PuzzleWave.make("camera:Cam1", 4).knob.height))


func test_the_arrow_keys_turn_the_knobs_not_close_it() -> void:
	var panel := PuzzlePanel.new()
	add_child_autofree(panel)
	panel._open = true
	panel._view = _view()
	var was := float(panel._view.state.knob.speed)
	var ev := InputEventKey.new()
	ev.keycode = KEY_RIGHT
	ev.physical_keycode = KEY_RIGHT
	ev.pressed = true
	panel._input(ev)
	assert_true(panel.is_open(), "an arrow isn't a step away")
	assert_almost_eq(float(panel._view.state.knob.speed), clampf(was + WaveView.PAD_STEP, 0.0, 1.0), 0.001)
	panel._open = false


func test_locked_knobs_dont_turn() -> void:
	var v := _view()
	v.locked = true
	var was: Dictionary = v.state.knob.duplicate()
	v.pad_move(Vector2i(1, 1))
	assert_eq(v.state.knob, was)


func test_stepping_away_buys_little_time() -> void:
	var s := PuzzleWave.tick(PuzzleWave.make("camera:Cam1", 1), 3.9)
	var kept := {"state": s, "puzzle": "wave", "closed_ms": 1000}
	var back := PuzzlePanel.kept_state(kept, "wave", 1000 + 10000)
	assert_eq(back.knob, s.knob, "the knobs where you left them")
	assert_almost_eq(float(back.t), 3.9 - 10.0 * PuzzleWave.REST_RATE, 0.01, "10 s away: 2 s back, not a fresh 4")
	assert_gt(PuzzleWave.WINDOW / PuzzleWave.REST_RATE, PuzzleWave.WHINE_RECHARGE, "a whole fresh try takes longer than a whine's recharge")
	assert_eq(float(PuzzlePanel.kept_state(kept, "wave", 1000 + 60000).t), 0.0)
	var whined := PuzzleWave.tick(s, PuzzleWave.WINDOW)
	var again := PuzzlePanel.kept_state({"state": whined, "puzzle": "wave", "closed_ms": 1000}, "wave", 1500)
	assert_false(PuzzleWave.over(again), "back at once: open again...")
	assert_eq(PuzzleWave.tick(again, 0.016).last, "whine", "...at the brink: a refused whine comes straight back (#638 review)")
	assert_eq(PuzzlePanel.kept_state({"state": whined, "puzzle": "wave", "closed_ms": 1000}, "wave", 1000 + 16000), {},
		"whined and recharged since: a fresh try")


# --- The host, with the bank's cameras ----------------------------------------------

var heist
var jammer
var client: FakePlayer
var puzzles: PuzzleHost
var item
var cam: Node3D
var noises: Array = []
var events: Array = []


func _host() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	jammer = JammerScript.new()
	jammer.heist = heist
	add_child_autofree(jammer)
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
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	cam = get_tree().get_nodes_in_group("security_cameras")[0]
	for t in heist.get_tools():
		if t.tool_id == "jammer":
			item = t
	item.carried_by = CLIENT
	_stand(6.0)
	puzzles = heist.get_puzzles()
	noises = []
	events = []
	heist.heist_event.connect(func(kind: String, _d: Dictionary) -> void: events.append(kind))
	heist.noise_made.connect(func(_p: Vector3, r: float, _w: bool) -> void: noises.append(r))


## The client `dist` m (flat) in front of the camera, on the floor.
func _stand(dist: float) -> void:
	var head: Node3D = cam.get_node("Head")
	var fwd := -head.global_basis.z
	fwd.y = 0.0
	client.global_position = head.global_position + fwd.normalized() * dist - Vector3(0, head.global_position.y - 0.0, 0)


func _target() -> String:
	return "camera:" + str(cam.name)


func test_the_jammer_offers_the_wave() -> void:
	_host()
	var offer: Dictionary = jammer.get_interaction(_target(), CLIENT)
	assert_eq(offer.get("puzzle"), "wave")
	assert_almost_eq(float(ToolPuzzles.as_hold(offer).time), 3.0, 0.001, "Hold instead: longer than tuning, as it has no whine")
	assert_almost_eq(ToolPuzzles.hold_time(offer, true), 3.0, 0.001, "and the host times that")
	assert_eq(PuzzlePanel.make_state("wave", _target(), 3), PuzzleWave.make(_target(), 3))
	var view := PuzzlePanel.make_view("wave")
	assert_true(view is WaveView)
	view.free()
	assert_true(ToolPuzzles.HELP.has("wave"))


func test_opened_at_the_cameras_range_not_an_arms() -> void:
	_host()
	assert_true(puzzles.open_for(CLIENT, _target()), "6 m from a camera 3 m up")
	assert_eq(puzzles.working[CLIENT].pos, cam.get_node("Head").global_position, "the worker's mark is at the camera")
	puzzles.close_for(CLIENT, _target())
	_stand(Jammer.RANGE + Jammer.HOST_RANGE_SLACK + 1.0)
	assert_false(puzzles.open_for(CLIENT, _target()), "too far")
	_stand(2.0)
	client.global_position.y -= 12.0  # the storey below, right under it
	assert_false(puzzles.open_for(CLIENT, _target()), "not through the floor")
	_stand(4.0)
	item.carried_by = 0
	assert_false(puzzles.open_for(CLIENT, _target()), "no jammer in hand")


func test_a_forged_instant_jam_is_refused() -> void:
	_host()
	var offer: Dictionary = jammer.get_interaction(_target(), CLIENT)
	assert_false(heist.interact_ok(CLIENT, _target(), offer), "never opened")
	assert_true(puzzles.open_for(CLIENT, _target()))
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - 0.2
	assert_false(heist.interact_ok(CLIENT, _target(), offer), "too quick")
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - ToolPuzzles.MIN.wave
	assert_true(heist.interact_ok(CLIENT, _target(), offer), "at the minimum it works")


func test_the_whine_is_a_noise_and_more_recharge() -> void:
	_host()
	assert_true(puzzles.open_for(CLIENT, _target()))
	assert_true(puzzles.mistake_for(CLIENT, _target(), "whine"))
	assert_has(events, "jammer_whine")
	assert_eq(noises, [PuzzleWave.WHINE_NOISE])
	assert_eq(float(item.recharge_left), PuzzleWave.WHINE_RECHARGE)
	assert_false(cam.is_jammed())
	assert_false(heist.is_alarm())
	var offer: Dictionary = jammer.get_interaction(_target(), CLIENT)
	assert_true(offer.get("info_only", false), "recharging: the screen closes, try again on the next charge")
	puzzles._mistakes.clear()
	assert_false(puzzles.mistake_for(CLIENT, _target(), "whine"), "no second whine from a recharging jammer")
	assert_eq(noises.size(), 1)


func test_other_fumbles_cost_nothing() -> void:
	_host()
	assert_true(puzzles.open_for(CLIENT, _target()))
	puzzles.mistake_for(CLIENT, _target(), "spark")
	assert_eq([noises, float(item.recharge_left)], [[], 0.0])
