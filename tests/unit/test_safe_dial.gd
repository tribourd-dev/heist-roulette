extends GutTest
## The safe by ear's dial by hand (#637, spec #627): a listener who turns it by
## hand only gets the dial turning while they report turning it, the tumbler's
## own way (right, left, right); the host still times the turn and the click.
## Scripted actors never say so and the dial turns itself for them. The panel:
## mouse or right stick, reports a few times a second, a spike on the waveform
## at the click, a mess when masked.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const DT := 1.0 / 60.0


class FakePlayer extends Node3D:
	var gait := 0

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: FakePlayer
var ear: SafeEar
var safe: Safe


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.start_heist()
	for g in heist.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	ear = heist.get_safe_ear()
	safe = heist.level.obstacles["safe"]
	me.global_position = safe.global_position + Vector3(0, -0.5, 1.3)
	safe.request_action_start("listen:safe", 0)


func _id() -> int:
	return me.name.to_int()


## `seconds` of host ticks, reporting a turn `dir` every 0.1 s (0: none).
func _run(seconds: float, dir := 0) -> void:
	var t := 0.0
	var since := 1.0
	while t < seconds:
		since += DT
		if dir != 0 and since >= 0.1:
			since = 0.0
			ear.turn(_id(), dir)
		ear.host_step(DT)
		t += DT


func _phase() -> String:
	return ear.safes.get("safe", {}).get("phase", "")


func test_by_hand_a_still_hand_turns_nothing() -> void:
	safe.request_dial_by_hand()
	_run(SafeEar.TURN_TIME + 1.0)
	assert_eq(_phase(), "turn")
	assert_eq(float(ear.safes.safe.t), 0.0)
	assert_true(bool(ear.safes.safe.hand))


func test_turning_the_right_way_turns_it_no_faster_than_real_time() -> void:
	safe.request_dial_by_hand()
	_run(SafeEar.TURN_TIME - 0.2, 1)
	assert_eq(_phase(), "turn", "never faster than the turn's own time")
	_run(0.3, 1)
	assert_eq(_phase(), "click")
	assert_eq(ear.hold_status(_id()).knot, "safe:0")


func test_each_tumbler_the_other_way() -> void:
	safe.request_dial_by_hand()
	assert_eq([SafeEar.dial_dir(0), SafeEar.dial_dir(1), SafeEar.dial_dir(2)], [1, -1, 1])
	_run(SafeEar.TURN_TIME + 0.1, 1)
	safe.request_knot(true)
	assert_eq(int(ear.safes.safe.set), 1)
	assert_eq(int(ear.hold_status(_id()).dial), -1)
	assert_string_contains(str(ear.hold_status(_id()).prompt), "left")
	_run(SafeEar.TURN_TIME + 0.5, 1)
	assert_eq(float(ear.safes.safe.t), 0.0, "the wrong way turns nothing")
	_run(SafeEar.TURN_TIME + 0.1, -1)
	assert_eq(_phase(), "click")


func test_the_dial_coasts_only_a_moment() -> void:
	safe.request_dial_by_hand()
	_run(0.5, 1)
	var at := float(ear._state.safe.t)
	_run(SafeEar.TURN_GRACE + 0.5)
	assert_lte(float(ear._state.safe.t) - at, SafeEar.TURN_GRACE + 0.05, "it stops when the hand does")


func test_scripted_listeners_keep_the_dial_turning_itself() -> void:
	_run(SafeEar.TURN_TIME + 0.05)
	assert_eq(_phase(), "click", "no by_hand: as before")
	assert_false(bool(ear.safes.safe.hand))


func test_a_fresh_listen_forgets_by_hand() -> void:
	safe.request_dial_by_hand()
	safe.request_action_end()
	safe.request_action_start("listen:safe", 0)
	assert_false(bool(ear.safes.safe.hand), "each listen says it again")


func test_noise_still_masks_it() -> void:
	safe.request_dial_by_hand()
	_run(1.0, 1)
	ear.on_noise(safe.global_position, 8.0)
	assert_true(bool(ear.safes.safe.masked))
	assert_true(ear.hold_status(_id()).masked)


func test_only_the_listener_turns_it() -> void:
	safe.request_dial_by_hand()
	_run(0.5)
	ear.turn(999, 1)
	ear.host_step(DT)
	assert_eq(float(ear._state.safe.t), 0.0)


# --- The panel ---------------------------------------------------------------------

class FakeSafe extends Node:
	var turns: Array = []
	var by_hand := 0

	@rpc("any_peer", "call_local", "reliable")
	func request_dial_by_hand() -> void:
		by_hand += 1

	@rpc("any_peer", "call_local", "reliable")
	func request_dial_turn(dir: int) -> void:
		turns.append(dir)


func _panel() -> Array:
	var fake := FakeSafe.new()
	add_child_autofree(fake)
	var p := SafeDialPanel.new()
	add_child_autofree(p)
	p.open(fake)
	return [p, fake]


func test_the_panel_says_by_hand_and_reports_turning_its_way() -> void:
	var pf := _panel()
	var p: SafeDialPanel = pf[0]
	var fake: FakeSafe = pf[1]
	assert_eq(fake.by_hand, 1, "opening says the dial turns by hand")
	p.update({"dial": -1})
	for i in 10:
		p.move(10.0)  # the wrong way
		p._process(0.05)
	assert_eq(fake.turns, [], "the wrong way reports nothing")
	for i in 10:
		p.move(-10.0)
		p._process(0.05)
	assert_gte(fake.turns.size(), 4, "a few times a second")
	assert_true(fake.turns.all(func(d: int) -> bool: return d == -1))
	fake.turns.clear()
	for i in 10:
		p._process(0.05)
	assert_eq(fake.turns, [], "a still hand reports nothing")
	p.update({"dial": -1, "knot": "safe:0"})
	for i in 10:
		p.move(-10.0)
		p._process(0.05)
	assert_eq(fake.turns, [], "at the click: press, don't turn")


func test_mouse_motion_turns_the_dial_not_the_view() -> void:
	var pf := _panel()
	var p: SafeDialPanel = pf[0]
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(30, 5)
	var was := p._rot
	p._input(m)
	assert_ne(p._rot, was)


func test_the_waveform_spikes_at_the_click() -> void:
	var p := SafeDialPanel.new()
	add_child_autofree(p)
	p._open = true
	p.update({"dial": 1})
	for i in 10:
		p._process(0.016)
	var quiet := 0.0
	for v in p._wave:
		quiet = maxf(quiet, absf(v))
	p.update({"dial": 1, "knot": "safe:0"})
	for i in 4:
		p._process(0.016)
	var loud := 0.0
	for v in p._wave:
		loud = maxf(loud, absf(v))
	assert_lt(quiet, 0.1)
	assert_gt(loud, 0.7, "the click shows")
	assert_true(p.clicking)


func test_a_wiggle_reports_nothing() -> void:
	var pf := _panel()
	var p: SafeDialPanel = pf[0]
	var fake: FakeSafe = pf[1]
	p.update({"dial": 1})
	for i in 20:
		p.move(30.0 if i % 2 == 0 else -30.0)  # shaking the mouse left and right
		p.move(-30.0 if i % 2 == 0 else 30.0)
		p._process(0.05)
	assert_eq(fake.turns, [], "the arrow's way, not any way")


func test_hold_instead_leaves_the_dial_to_itself() -> void:
	var was = Settings.get_value("puzzle_hold_instead")
	Settings.set_value("puzzle_hold_instead", true)
	assert_false(SafeDialPanel.wanted(), "Hold instead: no dial by hand")
	Settings.set_value("puzzle_hold_instead", false)
	assert_true(SafeDialPanel.wanted())
	Settings.set_value("puzzle_hold_instead", was)
