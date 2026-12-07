extends GutTest
## Lockpicks: push the springy pins (#629, spec #627): seeded locks, one binding
## pin at a time, set inside the band, a *boing* past it pops the last set pin;
## the view's mouse and trigger mapping; and the host at the bank's office door
## (the minimum, no noise, a lemon set snapping on the third boing).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const CLIENT := 5


class FakePlayer extends Node3D:
	var public_profile := {}
	var puzzle_free := true
	var _heist: Node

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


## Push the binding pin to its height and let go: one pin set.
func _set_next(s: Dictionary) -> Dictionary:
	var pin := PuzzlePins.binding(s)
	s = PuzzlePins.push(s, pin, float(s.heights[pin]))
	return PuzzlePins.release(s, pin)


# --- The rules ------------------------------------------------------------------

func test_same_seed_same_lock() -> void:
	var a := PuzzlePins.make("office_door", 7)
	var b := PuzzlePins.make("office_door", 7)
	assert_eq([a.heights, a.order], [b.heights, b.order])


func test_doors_and_nights_differ() -> void:
	var differ := 0
	for seed in range(1, 21):
		if PuzzlePins.make("office_door", seed).heights != PuzzlePins.make("gb_staff_1", seed).heights:
			differ += 1
	assert_eq(differ, 20, "two doors on one night are different locks")
	var orders := {}
	for seed in range(1, 41):
		orders[str(PuzzlePins.make("office_door", seed).order)] = true
	assert_gt(orders.size(), 3, "the binding order changes night to night")


func test_heights_are_inside_the_travel_and_apart() -> void:
	for seed in 200:
		var s := PuzzlePins.make("office_door", seed)
		for h: float in s.heights:
			assert_between(h, PuzzlePins.LOW, PuzzlePins.HIGH)
		# Overshooting must stay possible: the band's top is below the top of the travel.
		for h: float in s.heights:
			assert_lt(h + PuzzlePins.EASY_BAND, 1.0)


func test_a_solver_solves_200_locks() -> void:
	for seed in 200:
		var s := PuzzlePins.make("door_%d" % seed, seed)
		for k in PuzzlePins.PINS:
			s = _set_next(s)
		assert_true(PuzzlePins.solved(s), "seed %d" % seed)
		assert_eq(int(s.mistakes), 0)


func test_only_the_binding_pin_moves() -> void:
	var s := PuzzlePins.make("office_door", 3)
	var bind := PuzzlePins.binding(s)
	var loose := (bind + 1) % PuzzlePins.PINS
	s = PuzzlePins.push(s, loose, float(s.heights[loose]))
	assert_eq(s.last, "floppy")
	assert_eq(float(s.lift[loose]), 0.0)
	s = PuzzlePins.release(s, loose)
	assert_eq(PuzzlePins.steps(s), 0, "a loose pin never sets")
	assert_eq(int(s.mistakes), 0, "and isn't a mistake")


func test_let_go_in_the_band_sets_it() -> void:
	var s := PuzzlePins.make("office_door", 3)
	var pin := PuzzlePins.binding(s)
	s = PuzzlePins.push(s, pin, float(s.heights[pin]) + PuzzlePins.BAND * 0.9)
	assert_eq(s.last, "push")
	s = PuzzlePins.release(s, pin)
	assert_eq(s.last, "set")
	assert_true(s.set[pin])
	assert_ne(PuzzlePins.binding(s), pin, "the next pin binds")


func test_let_go_too_low_drops_back_harmlessly() -> void:
	var s := PuzzlePins.make("office_door", 3)
	var pin := PuzzlePins.binding(s)
	s = PuzzlePins.push(s, pin, float(s.heights[pin]) - PuzzlePins.BAND * 1.5)
	s = PuzzlePins.release(s, pin)
	assert_eq(s.last, "drop")
	assert_eq([PuzzlePins.steps(s), int(s.mistakes), float(s.lift[pin])], [0, 0, 0.0])


func test_too_far_boings_and_pops_the_last_set_pin() -> void:
	var s := PuzzlePins.make("office_door", 3)
	s = _set_next(s)
	s = _set_next(s)
	var second := PuzzlePins.last_set(s)
	var pin := PuzzlePins.binding(s)
	s = PuzzlePins.push(s, pin, float(s.heights[pin]) + PuzzlePins.BAND * 1.1)
	assert_eq(s.last, "boing")
	assert_eq(int(s.mistakes), 1)
	assert_eq(PuzzlePins.steps(s), 1, "one set pin popped out")
	assert_false(s.set[second], "the one set last")
	assert_eq(PuzzlePins.binding(s), second, "it binds again")
	assert_eq(float(s.lift[pin]), 0.0, "and the pushed one dropped")
	assert_eq(float(s.lift[second]), 0.0, "the popped one dropped back too")


func test_a_boing_with_nothing_set_costs_only_the_mistake() -> void:
	var s := PuzzlePins.make("office_door", 3)
	var pin := PuzzlePins.binding(s)
	s = PuzzlePins.push(s, pin, 1.0)
	assert_eq([s.last, int(s.mistakes), PuzzlePins.steps(s)], ["boing", 1, 0])


func test_easier_widens_the_band() -> void:
	var s := PuzzlePins.make("office_door", 3, true)
	var pin := PuzzlePins.binding(s)
	var off := (PuzzlePins.BAND + PuzzlePins.EASY_BAND) / 2.0
	s = PuzzlePins.push(s, pin, float(s.heights[pin]) + off)
	assert_eq(s.last, "push", "no boing inside the easier band")
	s = PuzzlePins.release(s, pin)
	assert_eq(s.last, "set")
	var hard := PuzzlePins.make("office_door", 3)
	hard = PuzzlePins.push(hard, pin, float(hard.heights[pin]) + off)
	assert_eq(hard.last, "boing", "the same push is too far without it")


func test_it_trembles_near_its_height_only() -> void:
	var s := PuzzlePins.make("office_door", 3)
	var pin := PuzzlePins.binding(s)
	assert_eq(PuzzlePins.tremble(s, pin), 0.0, "resting")
	s = PuzzlePins.push(s, pin, 0.05)
	assert_eq(PuzzlePins.tremble(s, pin), 0.0, "far below")
	s = PuzzlePins.push(s, pin, float(s.heights[pin]))
	assert_almost_eq(PuzzlePins.tremble(s, pin), 1.0, 0.001, "at its height")


func test_settle_drops_half_pushed_pins_and_keeps_set_ones() -> void:
	var s := _set_next(PuzzlePins.make("office_door", 3))
	var pin := PuzzlePins.binding(s)
	s = PuzzlePins.push(s, pin, 0.2)
	var kept := PuzzlePins.settle(s, true)
	assert_eq(float(kept.lift[pin]), 0.0)
	assert_eq(PuzzlePins.steps(kept), 1)
	assert_eq(float(kept.band), PuzzlePins.EASY_BAND)


# --- The view ---------------------------------------------------------------------

func _view(easy := false) -> PinsView:
	var v := PinsView.new()
	v.setup(PuzzlePins.make("office_door", 3, easy), easy)
	add_child_autofree(v)
	v.size = Vector2(400, 300)
	return v


func test_aiming_reaches_the_height_through_the_stiffness() -> void:
	var v := _view()
	for lift: float in [0.0, 0.3, 0.55, 0.8]:
		var raw := (v.grab_point(0).y - v.aim_y(0, lift)) / v.travel()
		assert_almost_eq(PinsView.stiff(raw), lift, 0.001)


func test_a_mouse_push_sets_and_too_far_boings() -> void:
	var v := _view()
	var boings := []
	v.mistake.connect(func(k: String) -> void: boings.append(k))
	var pin := PuzzlePins.binding(v.state)
	v.begin(pin, v.grab_point(pin).y)
	v.push_to(float(v.state.heights[pin]))
	v.let_go()
	assert_eq(PuzzlePins.steps(v.state), 1)
	pin = PuzzlePins.binding(v.state)
	v.begin(pin, v.grab_point(pin).y)
	v.push_to(1.0)
	assert_eq(boings, ["boing"])
	assert_eq(PuzzlePins.steps(v.state), 0)


func test_the_trigger_pushes_and_easing_off_lets_go() -> void:
	var v := _view()
	var pin := PuzzlePins.binding(v.state)
	v._pad_pin = pin
	var h := float(v.state.heights[pin])
	for f in 5:
		v.pad_axis(h * float(f + 1) / 5.0)
	assert_almost_eq(float(v.state.lift[pin]), h, 0.001)
	v.pad_axis(h - PinsView.TRIGGER_EASE - 0.01)  # eased off: let go at the deepest pull
	assert_true(v.state.set[pin])
	v.pad_axis(0.5)
	assert_eq(PuzzlePins.steps(v.state), 1, "still held down: nothing more until it comes back")
	v.pad_axis(0.0)
	v._pad_pin = PuzzlePins.binding(v.state)
	v.pad_axis(0.3)
	assert_gt(float(v.state.lift[v._pad_pin]), 0.0, "back up: the next pull pushes")


func test_a_trigger_held_through_the_lock_doesnt_boing_again() -> void:
	var v := _view()
	var boings := []
	v.mistake.connect(func(k: String) -> void: boings.append(k))
	v._pad_pin = PuzzlePins.binding(v.state)
	v.pad_axis(1.0)  # over-pulled: boing
	assert_eq(boings.size(), 1)
	v.locked = true
	v.pad_axis(0.98)  # still held while the panel waits
	v.locked = false
	v.pad_axis(0.9)  # easing off after the wait
	v.pad_axis(0.5)
	assert_eq(boings.size(), 1, "no second boing until the trigger comes back")
	v.pad_axis(0.0)
	v.pad_axis(0.2)
	assert_gt(float(v.state.lift[v._pad_pin]), 0.0, "a fresh pull pushes again")


func test_locked_view_takes_nothing() -> void:
	var v := _view()
	v.locked = true
	var pin := PuzzlePins.binding(v.state)
	v.begin(pin, 0.0)
	v.push_to(0.5)
	assert_eq(float(v.state.lift[pin]), 0.0)


# --- The host, at the bank's office door -------------------------------------------

var heist
var client: FakePlayer
var puzzles: PuzzleHost
var boings := 0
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
	client.global_position = heist.target_position("office_door") + Vector3(0, -1.0, 1.2)
	client.global_position.y = 0.0
	for t in heist.get_tools():
		t.carried_by = CLIENT if t.tool_id == "lockpicks" else 0
	puzzles = heist.get_puzzles()
	boings = 0
	noises = []
	heist.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "pin_boing":
			boings += 1)
	heist.noise_made.connect(func(_p: Vector3, r: float, _w: bool) -> void: noises.append(r))


func _offer() -> Dictionary:
	return heist.get_interaction("office_door", CLIENT)


func _age(ago: float) -> void:
	puzzles._open[CLIENT].t = Time.get_ticks_msec() / 1000.0 - ago


func test_the_office_door_offers_the_pins() -> void:
	_host()
	assert_eq(_offer().get("puzzle"), "pins")
	assert_false(_offer().has("beat"), "no gold gauge any more")
	for t in heist.get_tools():
		t.carried_by = 0
	assert_false(ToolPuzzles.is_puzzle(_offer()), "without lockpicks: break it, a plain hold")


func test_a_forged_instant_pick_is_refused() -> void:
	_host()
	assert_true(puzzles.open_for(CLIENT, "office_door"))
	_age(0.1)
	assert_false(heist.interact_ok(CLIENT, "office_door", _offer()))
	_age(ToolPuzzles.MIN.pins)
	assert_true(heist.interact_ok(CLIENT, "office_door", _offer()), "at the minimum it opens")


func test_a_boing_makes_no_noise() -> void:
	_host()
	puzzles.open_for(CLIENT, "office_door")
	assert_true(puzzles.mistake_for(CLIENT, "office_door", "boing"))
	assert_eq(boings, 1)
	assert_eq(noises, [], "pins are quiet, even pushed too far")
	assert_false(heist.is_alarm())


func test_boings_snap_a_lemon_set_on_the_third() -> void:
	_host()
	var lt: LemonTools = heist.get_lemons()
	Network.dev_lemon = "lockpicks"
	lt.choose()
	Network.dev_lemon = ""
	if lt.lemon != "lockpicks":
		pending("no office door on this layout: lemon lockpicks not chosen")
		return
	for t in heist.get_tools():
		t.carried_by = CLIENT if t.tool_id == "lockpicks" else 0
	var snapped := []
	heist.heist_event.connect(func(k: String, _d: Dictionary) -> void:
		if k == "lemon_snapped":
			snapped.append(k))
	puzzles.open_for(CLIENT, "office_door")
	for i in 3:
		puzzles._mistakes.erase(CLIENT)  # past the rate limit: one a second is a player's pace
		puzzles.mistake_for(CLIENT, "office_door", "boing")
	assert_eq(snapped.size(), 1)
	assert_eq(heist.carried_tool(CLIENT), "", "snapped out of their hands")


## Review (#638): "Hold instead" has no pins to overshoot; each try with a
## lemon set slips one, and the third snaps them.
func test_hold_instead_tries_snap_a_lemon_set_on_the_third() -> void:
	_host()
	var lt: LemonTools = heist.get_lemons()
	Network.dev_lemon = "lockpicks"
	lt.choose()
	Network.dev_lemon = ""
	if lt.lemon != "lockpicks":
		pending("no office door on this layout: lemon lockpicks not chosen")
		return
	for t in heist.get_tools():
		t.carried_by = CLIENT if t.tool_id == "lockpicks" else 0
	client.public_profile = {"hold_instead": true}
	var snapped := []
	heist.heist_event.connect(func(k: String, _d: Dictionary) -> void:
		if k == "lemon_snapped":
			snapped.append(k))
	for i in 2:
		lt.on_hold_start(CLIENT, "office_door")
	assert_eq(snapped.size(), 0, "two tries: not yet")
	lt.on_hold_start(CLIENT, "office_door")
	assert_eq(snapped.size(), 1, "the third snaps them")
	client.public_profile = {}


func test_hold_instead_is_the_plain_hold_without_pins() -> void:
	_host()
	var held := ToolPuzzles.as_hold(_offer())
	assert_false(held.has("pins") or held.has("beat") or held.has("puzzle"), "no gauge, no puzzle")
	assert_almost_eq(float(held.time), HeistScript.DOOR_PICK_TIME * ToolPuzzles.HOLD_INSTEAD, 0.001)
	client.public_profile = {"hold_instead": true}
	var now := Time.get_ticks_msec() / 1000.0
	heist._hold_starts[CLIENT] = {"target": "office_door", "t": now - HeistScript.DOOR_PICK_TIME, "pos": client.global_position}
	assert_false(heist.interact_ok(CLIENT, "office_door", _offer()), "the old hold isn't enough: 1.5 x")
	heist._hold_starts[CLIENT] = {"target": "office_door", "t": now - HeistScript.DOOR_PICK_TIME * 1.5, "pos": client.global_position}
	assert_true(heist.interact_ok(CLIENT, "office_door", _offer()))


func test_the_grand_bank_doors_offer_the_pins_too() -> void:
	var src: String = load("res://scripts/levels/grand_bank/gb_door.gd").source_code
	assert_string_contains(src, '"puzzle": "pins"')
	assert_false('"beat": "pick"' in src, "no gold gauge on its doors")
