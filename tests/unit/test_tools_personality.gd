extends GutTest
## Tools with personality (the bank): the drill's heat meter and jump-off on
## the vault door and the cafe wall (DrillHeat), the manager's safe cracked by
## ear and spoiled by noise (SafeEar), and the vault's floor plug that only the
## thermal charge shifts, with a fuse that can fizzle (ChargePlug). The host
## decides all of it.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const DH := preload("res://scripts/gameplay/drill_heat.gd")
const DT := 1.0 / 60.0
const MATE := 77  # a second crew member (a client)


class FakePlayer extends Node3D:
	var gait := 0

	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: FakePlayer
var mate: FakePlayer
var heat: DrillHeat
var ear: SafeEar


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	mate = FakePlayer.new()
	mate.name = str(MATE)
	heist.players_root.add_child(mate)
	mate.global_position = Vector3(0, 0.1, 6)
	heist.reset_state()
	heist.start_heist()
	for g in heist.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	heat = heist.get_drill_heat()
	ear = heist.get_safe_ear()


func _id() -> int:
	return me.name.to_int()


func _tool(id: String):
	for t in heist.get_tools():
		if t.tool_id == id:
			return t
	return null


func _give(peer: int, tool_id: String) -> void:
	for t in heist.get_tools():
		if t.carried_by == peer:
			t.carried_by = 0
	if tool_id != "":
		_tool(tool_id).carried_by = peer
		_tool(tool_id).flying = false


func _obstacle(id: String) -> Node3D:
	return heist.level.obstacles[id]


func _stand(p: Node3D, id: String, off := Vector3(0, 0, 1.2)) -> void:
	var o := _obstacle(id)
	p.global_position = Vector3(o.global_position.x, o.global_position.y - 1.4, o.global_position.z) + off


func _at_vault(p: Node3D) -> void:
	p.global_position = Vector3(8, 0.1, -12.8)


func _run(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		heat.host_step(DT)
		t += DT


func _job() -> Dictionary:
	return heat.jobs.get("vault", {})


# --- The heat meter (pure) ------------------------------------------------------------

func test_heat_builds_while_drilling_and_cools_when_eased_off() -> void:
	var r := DH.step(0.0, 0.0, 0.0, true, false, 1.0)
	assert_almost_eq(r.h, DH.HEAT_RATE, 0.001)
	assert_almost_eq(r.p, 1.0, 0.001, "and the job moves on")
	var cooled := DH.step(r.p, r.h, 0.0, false, false, 0.1)
	assert_lt(cooled.h, r.h, "easing off cools it")
	assert_eq(cooled.p, r.p, "and keeps the progress")
	assert_eq(DH.step(1.0, 0.05, 0.0, false, false, 1.0).h, 0.0, "never below cold")
	assert_eq(DH.step(1.0, 0.99, 0.0, true, false, 1.0).h, 1.0, "nor past the top")


func test_a_brace_halves_the_heat() -> void:
	var alone := DH.step(0.0, 0.0, 0.0, true, false, 1.0)
	var braced := DH.step(0.0, 0.0, 0.0, true, true, 1.0)
	assert_almost_eq(braced.h, alone.h * DH.BRACE_FACTOR, 0.001)
	assert_eq(braced.p, alone.p, "it drills as fast")


func test_it_jumps_off_after_too_long_in_the_red() -> void:
	var s := {"p": 0.0, "h": 0.0, "red_t": 0.0}
	var t := 0.0
	var jumped_at := -1.0
	while t < 10.0 and jumped_at < 0.0:
		var r := DH.step(s.p, s.h, s.red_t, true, false, DT)
		s = r
		t += DT
		if r.jumped:
			jumped_at = t
	assert_almost_eq(jumped_at, DH.RED / DH.HEAT_RATE + DH.RED_LIMIT, 0.1, "the red, then RED_LIMIT in it")
	assert_almost_eq(s.p, jumped_at - DH.JUMP_PENALTY, 0.05, "progress kept, less the penalty")
	assert_gt(s.p, 0.0)


func test_easing_off_in_the_red_resets_the_countdown() -> void:
	var r := DH.step(1.0, 0.9, DH.RED_LIMIT - 0.2, false, false, 1.0)
	assert_eq(r.red_t, 0.0)
	assert_false(r.jumped)
	assert_false(DH.step(1.0, 0.5, 0.0, true, false, DT).jumped, "below the red it never jumps")


func test_careful_is_about_nine_seconds_and_careless_fourteen_or_more() -> void:
	var careful := DH.time_for(2.0, 0.6, 3.0)
	assert_between(careful, 8.0, 10.0, "holding 2 s, resting 0.6 s: %.1f s" % careful)
	var careless := DH.time_for(99.0, 0.0, 3.0)
	assert_gte(careless, 14.0, "holding E through it, 3 s to fetch the drill each time: %.1f s" % careless)
	assert_lt(DH.time_for(99.0, 0.0, 3.0, true), careless, "a brace helps even the careless")


# --- The vault door (host) ------------------------------------------------------------

func test_the_vault_offers_the_heat_drill() -> void:
	_at_vault(me)
	assert_true(heist.get_interaction("vault", _id()).get("info_only", false), "no drill: just says what it needs")
	_give(_id(), "drill")
	var o: Dictionary = heist.get_interaction("vault", _id())
	assert_eq(o.hold_action, "drill:vault")
	assert_eq(o.tool, "drill")
	assert_true(o.has("hint"), "the prompt warns about the heat")


func test_drilling_runs_on_the_host_and_keeps_progress_when_released() -> void:
	_at_vault(me)
	_give(_id(), "drill")
	heist.request_action_start("drill:vault", 0)
	assert_eq(_job().by, _id())
	_run(2.0)
	assert_almost_eq(_job().p, 2.0, 0.1)
	assert_almost_eq(_job().h, 2.0 * DH.HEAT_RATE, 0.03)
	assert_eq(heat.hold_status(_id()).tool, "drill", "the HUD gets the bar, the meter and the drill's loop")
	assert_true(heat.hold_status(_id()).gauge.hot)
	heist.request_action_end()
	_run(1.0)
	assert_eq(_job().by, 0)
	assert_almost_eq(_job().p, 2.0, 0.1, "progress kept")
	assert_lt(_job().h, 0.05, "cooled")
	assert_eq(heat.hold_status(_id()), {})
	assert_false(heist.vault_open)


func test_held_in_the_red_it_jumps_off_and_the_job_keeps_its_progress() -> void:
	_at_vault(me)
	_give(_id(), "drill")
	watch_signals(heist)
	heist.request_action_start("drill:vault", 0)
	_run(DH.RED / DH.HEAT_RATE + DH.RED_LIMIT + 0.2)
	var drill = _tool("drill")
	assert_eq(drill.carried_by, 0, "out of their hands")
	assert_true(drill.flying, "and off across the floor")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["drill_jumped", {"by": _id(), "target": "vault"}])
	assert_eq(_job().by, 0)
	var kept: float = _job().p
	assert_almost_eq(kept, DH.RED / DH.HEAT_RATE + DH.RED_LIMIT - DH.JUMP_PENALTY, 0.15, "kept, minus the penalty")
	assert_false(heist.vault_open)
	# Without the drill there's nothing to hold; pick it up and finish the job.
	heist.request_action_start("drill:vault", 0)
	assert_eq(_job().by, 0)
	_give(_id(), "drill")
	heist.request_action_start("drill:vault", 0)
	_run(1.0)
	assert_almost_eq(_job().p, kept + 1.0, 0.1, "carries on from where it was")
	heist.request_action_end()
	_run(1.5)
	heist.request_action_start("drill:vault", 0)
	_run(DH.WORK - kept - 1.0 + 0.2)
	assert_true(heist.vault_open, "through")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["vault_cracked", {"by": _id()}])


func test_a_teammate_braces_the_drill() -> void:
	_at_vault(me)
	_at_vault(mate)
	_give(_id(), "drill")
	assert_true(heist.get_interaction("vault", MATE).get("info_only", false), "nobody drilling: nothing to brace")
	heist.request_action_start("drill:vault", 0)
	assert_eq(heist.get_interaction("vault", MATE).hold_action, "brace:vault")
	heat.start(MATE, "brace:vault")
	assert_eq(_job().brace, MATE)
	_run(2.0)
	assert_almost_eq(_job().h, 2.0 * DH.HEAT_RATE * DH.BRACE_FACTOR, 0.03, "it heats slower")
	assert_string_contains(heat.hold_status(MATE).prompt, "Bracing")
	mate.global_position = Vector3(0, 0.1, 6)  # wanders off
	_run(0.1)
	assert_eq(_job().brace, 0)
	heist.request_action_end()
	heat.start(MATE, "brace:vault")
	assert_eq(_job().brace, 0, "no driller, no brace")


func test_a_bucking_drill_is_louder() -> void:
	var heard: Array = []
	heist.noise_made.connect(func(_at: Vector3, r: float, _walls: bool) -> void: heard.append(r))
	_at_vault(me)
	_give(_id(), "drill")
	heist.request_action_start("drill:vault", 0)
	_run(1.0)
	assert_eq(heard.max(), DH.HUM_RADIUS, "a hum up close")
	_run(DH.RED / DH.HEAT_RATE)
	assert_has(heard, DH.RED_RADIUS, "bucking: heard from further")


func test_clients_cant_fake_the_drilling() -> void:
	_at_vault(me)
	_give(_id(), "drill")
	heist.request_interact("vault")
	assert_false(heist.vault_open, "a finished-hold request opens nothing: only the host's own tick does")
	_give(_id(), "")
	_give(MATE, "drill")
	heat.start(MATE, "drill:vault")
	assert_true(_job().is_empty(), "too far from the door")
	_at_vault(mate)
	_give(MATE, "laptop")
	heat.start(MATE, "drill:vault")
	assert_true(_job().is_empty(), "no drill in hand")
	heat.start(MATE, "drill:cafe_wall")
	assert_true(heat.jobs.is_empty(), "not at that wall either")
	_give(MATE, "drill")
	heat.start(MATE, "drill:vault")
	assert_eq(_job().by, MATE)
	mate.global_position = Vector3(0, 0.1, 6)  # says it's drilling, stands at the van
	_run(1.0)
	assert_eq(_job().by, 0, "the host stops a hold nobody is there for")
	assert_lt(_job().p, 0.1)
	assert_false(heat.finish_scripted("vault", MATE), "and the scripted shortcut is for dev runs and bots")


func test_dev_runs_and_bots_drill_straight_through() -> void:
	_at_vault(me)
	_give(_id(), "drill")
	Network.dev_tools_run = true
	heist.request_interact("vault")
	Network.dev_tools_run = false
	assert_true(heist.vault_open)


func test_only_trucks_jam_now() -> void:
	heist.layout_seed = 4821
	assert_eq(heist.drill_targets(), [] as Array[String], "the bank: the vault has the heat meter, the safe isn't drilled")


# --- The cafe wall --------------------------------------------------------------------

func test_the_cafe_wall_is_the_drills_honest_job() -> void:
	var wall := _obstacle("cafe_wall")
	_stand(me, "cafe_wall", Vector3(-1.2, 0, 0))
	assert_true(wall.get_interaction("cafe_wall", _id()).get("info_only", false))
	_give(_id(), "drill")
	assert_eq(wall.get_interaction("cafe_wall", _id()).hold_action, "drill:cafe_wall")
	wall.request_interact("cafe_wall")
	assert_false(wall.open, "not by a plain request")
	watch_signals(heist)
	wall.request_action_start("drill:cafe_wall", 0)
	_run(2.0)
	assert_almost_eq(heat.jobs.cafe_wall.h, 2.0 * DH.HEAT_RATE, 0.03, "the same heat meter")
	wall.request_action_end()
	_run(1.5)
	wall.request_action_start("drill:cafe_wall", 0)
	_run(2.5)
	wall.request_action_end()
	_run(1.5)
	wall.request_action_start("drill:cafe_wall", 0)
	_run(DH.WORK - 4.5 + 0.2)
	assert_true(wall.open)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["wall_drilled", {"by": _id(), "wall": "cafe_wall"}])


# --- The manager's safe ---------------------------------------------------------------

func _listen() -> Safe:
	var safe: Safe = _obstacle("safe")
	me.global_position = safe.global_position + Vector3(0, -0.5, 1.3)
	safe.request_action_start("listen:safe", 0)
	return safe


func _ear_run(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		ear.host_step(DT)
		t += DT


func _phase() -> String:
	return ear.safes.get("safe", {}).get("phase", "")


func test_the_drill_cant_open_the_safe() -> void:
	var safe: Safe = _obstacle("safe")
	me.global_position = safe.global_position + Vector3(0, -0.5, 1.3)
	_give(_id(), "drill")
	var o: Dictionary = safe.get_interaction("safe", _id())
	assert_eq(o.hint, "Too thick to drill. Listen to it.")
	assert_eq(o.hold_action, "listen:safe", "what it does offer is the dial")
	assert_false(o.has("tool"))
	safe.request_interact("safe")
	assert_false(safe.open, "a finished hold with the drill opens nothing")
	assert_true(heat.offer("safe", _id()).is_empty(), "and it isn't a drill job")
	heat.start(_id(), "drill:safe")
	assert_true(heat.jobs.is_empty())


func test_three_clicks_in_a_quiet_room_open_it() -> void:
	var safe := _listen()
	watch_signals(heist)
	assert_eq(ear.safes.safe.by, _id())
	var t := 0.0
	for i in SafeEar.TUMBLERS:
		assert_eq(_phase(), "turn")
		assert_false(ear.hold_status(_id()).has("knot"))
		_ear_run(SafeEar.TURN_TIME + 0.05)
		assert_eq(_phase(), "click", "tumbler %d" % (i + 1))
		assert_eq(ear.hold_status(_id()).knot, "safe:%d" % i, "the gauge is up, a fresh one per tumbler")
		safe.request_knot(true)
		t += SafeEar.TURN_TIME + 0.05
	assert_true(safe.open)
	assert_between(t, 4.0, 10.0, "about 6-10 s with the presses")
	assert_true(safe.locked_bags.all(func(b) -> bool: return not b.locked), "the loot is free")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["safe_cracked", {"by": _id()}])
	assert_signal_emit_count(heist, "heist_event", SafeEar.TUMBLERS + 1)  # three clicks and the crack


func test_a_missed_press_costs_that_tumbler_only() -> void:
	var safe := _listen()
	_ear_run(SafeEar.TURN_TIME + 0.05)
	safe.request_knot(true)
	_ear_run(SafeEar.TURN_TIME + 0.05)
	safe.request_knot(false)
	assert_eq(ear.safes.safe.set, 1, "the first stays caught")
	assert_eq(_phase(), "turn", "turn it again")
	safe.request_action_end()
	assert_eq(ear.safes.safe.by, 0)
	assert_eq(ear.safes.safe.set, 1, "and it stays caught when you let go")


func test_noise_nearby_masks_the_click() -> void:
	var safe := _listen()
	watch_signals(heist)
	_ear_run(SafeEar.TURN_TIME + 0.05)
	assert_eq(_phase(), "click")
	heist.make_noise(safe.global_position + Vector3(-3, 0, 3), 9.0)  # a prop goes over
	assert_eq(_phase(), "turn", "missed it")
	assert_true(ear.safes.safe.masked)
	assert_string_contains(ear.hold_status(_id()).prompt, "Too noisy")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["safe_click_masked", {"by": _id(), "safe": "safe"}])
	safe.request_knot(true)
	assert_eq(ear.safes.safe.set, 0, "nothing to catch")
	_ear_run(SafeEar.MASK_TIME * 0.5)
	assert_eq(ear.safes.safe.t, 0.0, "the dial doesn't turn while it rings")
	_ear_run(SafeEar.MASK_TIME * 0.5 + SafeEar.TURN_TIME + 0.1)
	assert_eq(_phase(), "click", "quiet again: back to it")


func test_far_or_faint_noise_doesnt() -> void:
	var safe := _listen()
	_ear_run(SafeEar.TURN_TIME + 0.05)
	heist.make_noise(safe.global_position + Vector3(-SafeEar.NOISE_RANGE - 2.0, 0, 0), 9.0)
	assert_eq(_phase(), "click", "too far off")
	heist.make_noise(safe.global_position + Vector3(-2, 0, 2), Footsteps.WALK_RADIUS)
	assert_eq(_phase(), "click", "a walk is quiet enough")
	heist.make_noise(Vector3(safe.global_position.x, 0.0, safe.global_position.z + 12.0), 9.0)
	assert_eq(_phase(), "click", "downstairs and away")


func test_a_sprinting_teammate_or_a_thrown_bag_masks_it() -> void:
	var safe := _listen()
	mate.global_position = safe.global_position + Vector3(-3, -0.5, 2)
	mate.gait = Footsteps.GAIT_WALK
	_ear_run(SafeEar.TURN_TIME + 0.05)
	assert_eq(_phase(), "click", "tiptoeing is fine")
	mate.gait = Footsteps.GAIT_SPRINT
	_ear_run(DT)
	assert_true(ear.safes.safe.masked, "sprinting isn't")
	mate.gait = Footsteps.GAIT_STILL
	_ear_run(SafeEar.MASK_TIME + SafeEar.TURN_TIME + 0.1)
	assert_eq(_phase(), "click")
	var laptop = _tool("laptop")
	laptop.global_position = safe.global_position + Vector3(-2, 0, 2)
	laptop.flying = true
	_ear_run(DT)
	assert_eq(_phase(), "click", "still in the air")
	laptop.flying = false
	_ear_run(DT)
	assert_true(ear.safes.safe.masked, "it landed")


func test_clients_cant_fake_the_clicks() -> void:
	var safe := _listen()
	ear.press(_id(), true)
	assert_eq(ear.safes.safe.set, 0, "no click before the dial has turned")
	_ear_run(SafeEar.TURN_TIME + 0.05)
	ear.press(MATE, true)
	assert_eq(ear.safes.safe.set, 0, "not the listener")
	assert_true(safe.get_interaction("safe", MATE).get("info_only", false), "one ear at a time")
	ear.start(MATE, "listen:safe")
	assert_eq(ear.safes.safe.by, _id(), "from the van, the mate listens to nothing")
	me.global_position = Vector3(0, 0.1, 6)  # the listener walks off
	_ear_run(DT)
	assert_eq(ear.safes.safe.by, 0)
	ear.press(_id(), true)
	assert_eq(ear.safes.safe.set, 0)
	assert_false(safe.open)


func test_the_keyholder_still_opens_it() -> void:
	var safe := _listen()
	_ear_run(0.5)
	safe.open_by_keyholder(_id())
	assert_true(safe.open)
	_ear_run(DT)
	assert_true(ear.safes.is_empty(), "nothing left to listen to")


# --- The vault's floor plug -----------------------------------------------------------

func _seed_where_fuse(fizzles: bool) -> int:
	for s in range(0, 400, 2):
		if ChargePlug.will_fizzle(s, "vault_floor") == fizzles:
			return s
	return -1


func _plug_run(plug: ChargePlug, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		plug._physics_process(DT)
		t += DT


func _at_plug() -> ChargePlug:
	var plug: ChargePlug = _obstacle("vault_floor")
	me.global_position = plug.global_position + Vector3(0, -Level.WALL_H / 2.0 + 0.1, 1.2)
	return plug


func test_the_plug_is_charge_only() -> void:
	var plug := _at_plug()
	assert_true(plug.get_interaction("vault_floor", _id()).get("info_only", false))
	_give(_id(), "drill")
	var o: Dictionary = plug.get_interaction("vault_floor", _id())
	assert_true(o.get("info_only", false), "the drill is no use")
	assert_string_contains(o.prompt, "thermal charge")
	plug.request_interact("vault_floor")
	assert_eq(plug.fuse_left, 0.0)
	assert_true(heat.offer("vault_floor", _id()).is_empty(), "not a drill job")
	_give(_id(), "thermal_charge")
	assert_eq(plug.get_interaction("vault_floor", _id()).time, ChargePlug.PLACE_TIME)


func test_the_fuse_burns_down_to_a_bang_that_opens_the_vault() -> void:
	heist.layout_seed = _seed_where_fuse(false)
	var plug := _at_plug()
	_give(_id(), "thermal_charge")
	_give(MATE, "laptop")
	mate.global_position = me.global_position + Vector3(1.0, 0, 0.5)  # didn't back off
	watch_signals(heist)
	plug.request_interact("vault_floor")
	assert_eq(plug.fuse_left, ChargePlug.FUSE_TIME)
	assert_true(plug.is_burning())
	assert_true(plug.get_interaction("vault_floor", _id()).get("info_only", false), "nothing to do but back off")
	me.global_position += Vector3(8, 0, 0)  # the one who lit it does
	_plug_run(plug, ChargePlug.FUSE_TIME - 0.2)
	assert_false(plug.open)
	_plug_run(plug, 0.4)
	assert_true(plug.open)
	assert_true(heist.vault_open, "in through the floor")
	assert_signal_emitted_with_parameters(heist, "heist_event",
		["plug_blown", {"by": _id(), "wall": "vault_floor", "spot": "VaultFloorPlug"}])
	assert_eq(_tool("laptop").carried_by, 0, "blown out of the hands of whoever stood too close")
	assert_true(_tool("laptop").flying)
	assert_eq(_tool("thermal_charge").carried_by, _id(), "not of who backed off")


func test_a_fizzled_fuse_is_relit_once() -> void:
	heist.layout_seed = _seed_where_fuse(true)
	assert_gt(heist.layout_seed, -1, "some layouts fizzle")
	var plug := _at_plug()
	_give(_id(), "thermal_charge")
	watch_signals(heist)
	plug.request_interact("vault_floor")
	_plug_run(plug, ChargePlug.FUSE_TIME)
	assert_true(plug.fizzled, "it went out halfway")
	assert_false(plug.is_burning())
	assert_false(plug.open)
	var left := plug.fuse_left
	assert_almost_eq(left, ChargePlug.FUSE_TIME * ChargePlug.FIZZLE_AT, 0.05)
	_plug_run(plug, 3.0)
	assert_eq(plug.fuse_left, left, "and stays out")
	_give(_id(), "")  # anyone can relight it, empty-handed
	var o: Dictionary = plug.get_interaction("vault_floor", _id())
	assert_eq(o.prompt, "Relight the fuse")
	assert_eq(o.time, ChargePlug.RELIGHT_TIME)
	plug.request_interact("vault_floor")
	assert_false(plug.fizzled)
	assert_signal_emitted(heist, "heist_event")
	_plug_run(plug, left + 0.2)
	assert_true(plug.open, "no second fizzle")
	assert_true(heist.vault_open)


func test_fizzles_follow_the_layout() -> void:
	var some := 0
	for s in 200:
		if ChargePlug.will_fizzle(s, "vault_floor"):
			some += 1
	assert_between(some, 50, 110, "about %d%% of layouts" % ChargePlug.FIZZLE_CHANCE)
	assert_eq(ChargePlug.will_fizzle(12, "vault_floor"), ChargePlug.will_fizzle(12, "vault_floor"))


func test_the_fuse_cant_be_lit_from_afar() -> void:
	var plug := _at_plug()
	_give(_id(), "thermal_charge")
	me.global_position = Vector3(0, 0.1, 6)
	plug.request_interact("vault_floor")
	assert_eq(plug.fuse_left, 0.0)


# --- Nothing soft-locks ---------------------------------------------------------------

func test_every_new_answer_is_on_the_van_rack() -> void:
	assert_has(HeistScript.VAN_TOOLS, "drill", "the vault door and the cafe wall")
	assert_has(HeistScript.VAN_TOOLS, "thermal_charge", "the floor plug")
	# The safe needs no tool at all.
	for e in ["drill_jumped", "safe_click", "safe_click_masked", "safe_cracked", "charge_fizzled", "charge_relit", "plug_blown"]:
		assert_false(Sfx.entry_for(e).is_empty(), "%s has a sound entry" % e)


func test_play_again_resets_all_three() -> void:
	_at_vault(me)
	_give(_id(), "drill")
	heist.request_action_start("drill:vault", 0)
	_run(1.0)
	_listen()
	heist.reset_state()
	assert_true(heat.jobs.is_empty())
	assert_true(ear.safes.is_empty())
	assert_eq((_obstacle("vault_floor") as ChargePlug).fuse_left, 0.0)
