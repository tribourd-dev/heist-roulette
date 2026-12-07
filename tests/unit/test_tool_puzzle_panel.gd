extends GutTest
## The tool puzzle panel and its host checks (#628, spec #627): opening starts
## a HoldGate hold, the solve needs the puzzle's minimum (scaled by the steps
## the host accepted), mistakes need an open puzzle and are rate-limited, and
## the panel closes on the spec's list while keeping discrete progress.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const CLIENT := 5


class FakePlayer extends Node3D:
	var public_profile := {}
	var puzzle_free := true
	var _heist: Node

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: FakePlayer
var client: FakePlayer
var phone: PayPhone
var puzzles: PuzzleHost
var sparks := 0
var noises: Array = []


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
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
	phone = heist.get_pay_phone()
	me.global_position = phone.global_position + Vector3(-1, -1.2, 0)
	client.global_position = phone.global_position + Vector3(-1, -1.2, 0.5)
	puzzles = heist.get_puzzles()
	sparks = 0
	noises = []
	heist.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "wire_spark":
			sparks += 1)
	heist.noise_made.connect(func(_p: Vector3, r: float, _w: bool) -> void: noises.append(r))
	_cut_phone()


func _cut_phone() -> void:
	phone.open = true
	phone.how = "cut"


## Pretend the client's current opening began `ago` seconds back.
func _age(ago: float) -> void:
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - ago


func _offer() -> Dictionary:
	return phone.get_interaction("phone", CLIENT)


func test_a_cut_phone_offers_the_wires() -> void:
	assert_eq(_offer().get("puzzle"), "wires")
	assert_true(ToolPuzzles.is_puzzle(_offer()))


func test_opening_shows_the_worker() -> void:
	assert_true(puzzles.open_for(CLIENT, "phone"))
	assert_true(puzzles.working.has(CLIENT), "everyone sees who's working where")
	assert_eq(puzzles.working[CLIENT].target, "phone")


func test_no_puzzle_no_opening() -> void:
	phone.open = false  # it works: nothing to splice
	assert_false(puzzles.open_for(CLIENT, "phone"))
	_cut_phone()
	client.global_position += Vector3(10, 0, 0)
	assert_false(puzzles.open_for(CLIENT, "phone"), "out of reach")


func test_a_forged_instant_solve_is_refused() -> void:
	puzzles.open_for(CLIENT, "phone")
	_age(0.1)
	assert_false(heist.interact_ok(CLIENT, "phone", _offer()))


func test_a_plain_hold_start_is_not_a_puzzle_opening() -> void:
	heist._hold_starts[CLIENT] = {"target": "phone", "t": Time.get_ticks_msec() / 1000.0 - 10.0, "pos": client.global_position}
	assert_false(heist.interact_ok(CLIENT, "phone", _offer()), "skipping the panel doesn't skip the puzzle's minimum")


func test_a_solve_at_the_minimum_is_accepted() -> void:
	puzzles.open_for(CLIENT, "phone")
	_age(ToolPuzzles.MIN.wires)
	assert_true(heist.interact_ok(CLIENT, "phone", _offer()))
	assert_false(puzzles.working.has(CLIENT), "solved: no longer working there")
	assert_almost_eq(puzzles.spent(CLIENT, "phone"), 0.0, 0.01, "its time is used up")


func test_a_slow_solve_is_accepted() -> void:
	puzzles.open_for(CLIENT, "phone")
	_age(90.0)  # a long think, a long guard warning: no age limit
	assert_true(heist.interact_ok(CLIENT, "phone", _offer()))


func test_a_solve_without_opening_is_refused() -> void:
	assert_false(heist.interact_ok(CLIENT, "phone", _offer()))


func test_a_solve_after_walking_off_is_refused() -> void:
	puzzles.open_for(CLIENT, "phone")
	_age(ToolPuzzles.MIN.wires)
	client.global_position += Vector3(HoldGate.MOVE_LIMIT + 0.3, 0, 0)
	assert_false(heist.interact_ok(CLIENT, "phone", _offer()))


func test_the_solve_splices_the_line() -> void:
	puzzles.open_for(CLIENT, "phone")
	_age(ToolPuzzles.MIN.wires)
	heist.interact_ok(CLIENT, "phone", _offer())  # what request_interact checks first
	phone._use(CLIENT)
	assert_true(phone.works())
	assert_eq(phone.repaired, "spliced")


func test_time_open_adds_up_over_reopenings() -> void:
	puzzles.open_for(CLIENT, "phone")
	_age(2.0)
	puzzles.close_for(CLIENT, "phone")  # 3 wires in, W pressed
	puzzles.open_for(CLIENT, "phone")
	_age(0.5)
	assert_almost_eq(puzzles.spent(CLIENT, "phone"), 2.5, 0.05)
	assert_true(heist.interact_ok(CLIENT, "phone", _offer()), "a fast player who reopened isn't refused")


func test_reopening_in_chunks_is_no_faster() -> void:
	for i in 6:  # open, a moment, close, again: the slack comes once, in the total
		puzzles.open_for(CLIENT, "phone")
		_age(0.3)
		puzzles.close_for(CLIENT, "phone")
	puzzles.open_for(CLIENT, "phone")
	assert_false(heist.interact_ok(CLIENT, "phone", _offer()), "1.8 s in chunks is still short of the minimum")
	_age(0.1)
	assert_true(heist.interact_ok(CLIENT, "phone", _offer()))


func test_steps_reports_are_never_progress() -> void:
	puzzles.open_for(CLIENT, "phone")
	puzzles.request_step("phone", 99)  # (the host's own sender here: only a tick)
	assert_false(heist.interact_ok(CLIENT, "phone", _offer()))


func test_a_spark_makes_a_small_noise_never_the_alarm() -> void:
	puzzles.open_for(CLIENT, "phone")
	assert_true(puzzles.mistake_for(CLIENT, "phone", "spark"))
	assert_eq(sparks, 1)
	assert_eq(noises, [PuzzleWires.SPARK_NOISE])
	assert_false(heist.is_alarm())
	assert_false(phone.works(), "still cut")


func test_mistakes_need_an_open_puzzle_there() -> void:
	assert_false(puzzles.mistake_for(CLIENT, "phone", "spark"), "nothing open")
	assert_eq(sparks, 0)


func test_mistakes_are_capped_at_two_a_second() -> void:
	puzzles.open_for(CLIENT, "phone")
	assert_true(puzzles.mistake_for(CLIENT, "phone", "spark"))
	assert_true(puzzles.mistake_for(CLIENT, "phone", "spark"))
	assert_false(puzzles.mistake_for(CLIENT, "phone", "spark"))
	assert_eq(sparks, 2)


func test_hold_instead_is_the_slower_hold() -> void:
	client.public_profile = {"hold_instead": true}
	var now := Time.get_ticks_msec() / 1000.0
	heist._hold_starts[CLIENT] = {"target": "phone", "t": now - PayPhone.SPLICE_TIME, "pos": client.global_position}
	assert_false(heist.interact_ok(CLIENT, "phone", _offer()), "the old hold isn't enough: 1.5 x")
	heist._hold_starts[CLIENT] = {"target": "phone", "t": now - PayPhone.SPLICE_TIME * 1.5, "pos": client.global_position}
	assert_true(heist.interact_ok(CLIENT, "phone", _offer()))


func test_scripted_actors_are_exempt() -> void:
	assert_true(heist.interact_ok(multiplayer.get_unique_id(), "phone", _offer()), "the host (and bots) act at once")


func test_play_again_forgets_progress() -> void:
	puzzles.open_for(CLIENT, "phone")
	_age(2.0)
	puzzles.close_for(CLIENT, "phone")
	heist.reset_state()
	assert_almost_eq(puzzles.spent(CLIENT, "phone"), 0.0, 0.01)
	assert_true(puzzles.working.is_empty())


func test_a_closed_panel_clears_the_worker_mark() -> void:
	puzzles.open_for(CLIENT, "phone")
	puzzles.close_for(CLIENT, "phone")
	assert_false(puzzles.working.has(CLIENT))


func test_close_reasons() -> void:
	assert_eq(PuzzlePanel.close_reason(true, false, false, true, 0.0), "")
	assert_eq(PuzzlePanel.close_reason(false, false, false, true, 0.0), "caught", "grabbed, tied, cuffed, knocked, tased")
	assert_eq(PuzzlePanel.close_reason(true, true, false, true, 0.0), "alarm")
	assert_eq(PuzzlePanel.close_reason(true, true, true, true, 0.0), "", "after the alarm: open again at once")
	assert_eq(PuzzlePanel.close_reason(true, false, false, false, 0.0), "gone", "spliced by someone else")
	assert_eq(PuzzlePanel.close_reason(true, false, false, true, HoldGate.MOVE_LIMIT + 0.1), "moved")


# --- The panel itself (the host's own player: no network) ----------------------------

func _panel() -> PuzzlePanel:
	var p := PuzzlePanel.new()
	p.player = me
	me.add_child(p)
	return p


func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var p: PuzzlePanel = me.get_node("PuzzlePanel") if me.has_node("PuzzlePanel") else null
	if p != null:
		p._input(ev)


func test_panel_opens_and_esc_closes_keeping_progress() -> void:
	var p := _panel()
	p.name = "PuzzlePanel"
	p.open(phone, "phone", phone.get_interaction("phone", me.name.to_int()), heist.layout_seed)
	assert_true(p.is_open())
	assert_true(puzzles.working.has(me.name.to_int()), "the host knows")
	var v: WiresView = p.view()
	v.try_connect(0, PuzzleWires.partner_slot(v.state, 0))
	_press("ui_cancel")
	assert_false(p.is_open())
	assert_eq(p.last_close, "esc")
	assert_eq(PuzzleWires.steps(p.progress("phone")), 1, "the wire stays in")
	assert_false(puzzles.working.has(me.name.to_int()))


func test_panel_closes_when_caught_or_the_line_is_fixed() -> void:
	var p := _panel()
	p.open(phone, "phone", phone.get_interaction("phone", me.name.to_int()), heist.layout_seed)
	me.puzzle_free = false
	p._process(0.016)
	assert_eq(p.last_close, "caught")
	me.puzzle_free = true
	p.open(phone, "phone", phone.get_interaction("phone", me.name.to_int()), heist.layout_seed)
	phone.open = false  # someone else spliced it
	p._process(0.016)
	assert_eq(p.last_close, "gone")


func test_panel_solves_after_the_minimum() -> void:
	var p := _panel()
	p.open(phone, "phone", phone.get_interaction("phone", me.name.to_int()), heist.layout_seed)
	var v: WiresView = p.view()
	for i in PuzzleWires.PAIRS:
		v.try_connect(i, PuzzleWires.partner_slot(v.state, i))
	p._process(0.1)
	assert_true(p.is_open() and not phone.works(), "solved, but the minimum hasn't passed: still working")
	p._process(ToolPuzzles.MIN.wires)
	assert_true(phone.works(), "the solve was sent and spliced it")
	p._process(0.016)
	assert_eq(p.last_close, "solved", "closed once the phone stopped offering the puzzle")
	assert_true(p.progress("phone").is_empty())


func test_reopening_waits_only_for_what_is_left() -> void:
	var p := _panel()
	p.open(phone, "phone", phone.get_interaction("phone", me.name.to_int()), heist.layout_seed)
	p._process(2.0)
	p.close("move")
	p.open(phone, "phone", phone.get_interaction("phone", me.name.to_int()), heist.layout_seed)
	assert_almost_eq(p._need, ToolPuzzles.MIN.wires - 2.0, 0.05)
	p.close("esc")


func test_a_refused_opening_closes_and_keeps_progress() -> void:
	var p := _panel()
	p.open(phone, "phone", phone.get_interaction("phone", me.name.to_int()), heist.layout_seed)
	var v: WiresView = p.view()
	v.try_connect(0, PuzzleWires.partner_slot(v.state, 0))
	p.refused("phone")
	assert_eq(p.last_close, "refused")
	assert_eq(PuzzleWires.steps(p.progress("phone")), 1)


func test_the_mouse_stays_free_when_the_heist_ends() -> void:
	var p := _panel()
	Network.dev_virtual_capture = true
	p.open(phone, "phone", phone.get_interaction("phone", me.name.to_int()), heist.layout_seed)
	assert_false(Network.dev_virtual_capture, "freed while open")
	heist.state = HeistScript.State.ESCAPED
	p._process(0.016)
	assert_eq(p.last_close, "gone")
	assert_false(Network.dev_virtual_capture, "the results screen keeps the mouse")
	heist.state = HeistScript.State.CASING
	p.open(phone, "phone", phone.get_interaction("phone", me.name.to_int()), heist.layout_seed)
	p.close("paused")
	assert_false(Network.dev_virtual_capture, "nor does the pause menu lose it")
	Network.dev_virtual_capture = true  # playing again
	p.open(phone, "phone", phone.get_interaction("phone", me.name.to_int()), heist.layout_seed)
	p.close("esc")
	assert_true(Network.dev_virtual_capture, "Esc: back to playing")
	Network.dev_virtual_capture = false


func test_a_spark_in_the_panel_reaches_the_host() -> void:
	var p := _panel()
	p.open(phone, "phone", phone.get_interaction("phone", me.name.to_int()), heist.layout_seed)
	var v: WiresView = p.view()
	v.try_connect(0, (PuzzleWires.partner_slot(v.state, 0) + 1) % PuzzleWires.PAIRS)
	assert_eq(sparks, 1)
	assert_true(v.locked or p._lock > 0.0, "the wire springs back: a moment's lock")


func test_progress_is_forgotten_on_a_new_night() -> void:
	var p := _panel()
	p.open(phone, "phone", phone.get_interaction("phone", me.name.to_int()), heist.layout_seed)
	var v: WiresView = p.view()
	v.try_connect(0, PuzzleWires.partner_slot(v.state, 0))
	p.close("esc")
	p.open(phone, "phone", phone.get_interaction("phone", me.name.to_int()), heist.layout_seed + 1)
	assert_eq(PuzzleWires.steps(p.view().state), 0)
	p.close("esc")


# --- Cross-puzzle review (#638) ------------------------------------------------------

func test_reopening_is_no_way_round_the_mistake_cap() -> void:
	puzzles.open_for(CLIENT, "phone")
	puzzles.mistake_for(CLIENT, "phone", "spark")
	puzzles.mistake_for(CLIENT, "phone", "spark")
	puzzles.close_for(CLIENT, "phone")
	puzzles.open_for(CLIENT, "phone")
	assert_false(puzzles.mistake_for(CLIENT, "phone", "spark"), "still two a second")
	assert_eq(sparks, 2)


func test_a_caught_player_cant_open_or_solve() -> void:
	assert_true(puzzles.open_for(CLIENT, "phone"))
	_age(PayPhone.SPLICE_TIME + 1.0)
	heist.cuffed_ids.append(CLIENT)
	assert_false(puzzles.solve_ok(CLIENT, "phone"), "cuffed: no solve, even with the time in")
	assert_false(puzzles.open_for(CLIENT, "phone"), "nor a new opening")
	heist.cuffed_ids = PackedInt32Array()


func test_the_host_drops_openings_gone_stale() -> void:
	assert_true(puzzles.open_for(CLIENT, "phone"))
	puzzles._sweep()
	assert_true(puzzles.working.has(CLIENT), "still there to splice: kept")
	phone.open = false  # someone else mended it
	puzzles._sweep()
	assert_false(puzzles.working.has(CLIENT), "no mark bobbing at a mended phone")
	assert_true(puzzles._open.is_empty())
	_cut_phone()
	assert_true(puzzles.open_for(CLIENT, "phone"))
	heist.cuffed_ids.append(CLIENT)
	puzzles._sweep()
	assert_false(puzzles.working.has(CLIENT), "caught: the opening ends")
	heist.cuffed_ids = PackedInt32Array()
