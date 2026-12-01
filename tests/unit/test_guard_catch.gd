extends GutTest
## Guards grab, then cuff (GuardCatch): a chasing guard who reaches you grabs
## you; the cuffs close over a few seconds; you wriggle free (with diminishing
## returns) or a teammate rescues you (takedown, taser, hold-up, a thrown bonk).
## Officers cuff faster; a second guard piles on; the heist ending clears it.
## The real bank, guards and civilians driven only by the test.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const GuardScript := preload("res://scripts/gameplay/guard.gd")
const RestraintsScript := preload("res://scripts/gameplay/restraints.gd")
const BarksScript := preload("res://scripts/audio/barks.gd")
const VICTIM := 202
const SPOT := Vector3(-5, 0, -3)  # the open banking hall


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D  # the host: the rescuer
var victim: Node3D
var c: GuardCatch
var g: Node3D
var _clock := 1000.0  # the wriggle taps' clock (seconds), always moving on


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	victim = FakePlayer.new()
	victim.name = str(VICTIM)
	heist.players_root.add_child(victim)
	heist.reset_state()
	heist.start_heist()
	heist.crew_size = 4  # the base tuning: a full crew (CrewScale, #377)
	heist.unmasked_ids = PackedInt32Array()
	for gg in heist._guards:
		gg.process_mode = Node.PROCESS_MODE_DISABLED
		gg.global_position = Vector3(14, 0, -20)
	for cc in heist.get_civilians():
		cc.process_mode = Node.PROCESS_MODE_DISABLED
		cc.global_position = Vector3(14, 0, -18)
	c = heist.get_guard_catch()
	c.process_mode = Node.PROCESS_MODE_DISABLED
	heist.get_takedowns().process_mode = Node.PROCESS_MODE_DISABLED
	heist.get_weapons().process_mode = Node.PROCESS_MODE_DISABLED
	g = heist._guards[0]
	g.process_mode = Node.PROCESS_MODE_INHERIT  # in the physics space (the shove, the chase)...
	g.set_physics_process(false)  # ...but driven only by the test
	g.global_position = SPOT
	victim.global_position = SPOT + Vector3(0, 0.1, 0.8)
	me.global_position = SPOT + Vector3(0, 0.1, 30)  # out of the way until a rescue
	heist.raise_alarm("test")
	g.alerted = true
	await wait_physics_frames(2)


func _step(seconds: float) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		c.step(0.05)
		t += 0.05


## `n` wriggles at a human pace (the bucket allows ~15 a second).
func _wriggle(n: int, peer := VICTIM) -> void:
	for i in n:
		_clock += 0.15
		c.struggle_tap(peer, _clock)


# --- The grab --------------------------------------------------------------------------

func test_contact_grabs_then_cuffs_after_the_timer() -> void:
	g._chase(0.02, heist.get_catchable_players())
	assert_true(heist.is_nabbed(VICTIM), "contact: grabbed, not cuffed")
	assert_false(heist.is_cuffed(VICTIM))
	assert_eq(g.holding(), VICTIM, "GRABBING him")
	assert_false(heist.can_act(VICTIM), "no actions in a guard's grip")
	assert_false(victim in heist.get_catchable_players(), "nobody else grabs him on top")
	assert_lte(Vector2(g.global_position.x - victim.global_position.x, g.global_position.z - victim.global_position.z).length(),
		GuardScript.GRAB_LUNGE + 0.01, "the lunge: at arm's length")
	_step(GuardCatch.CUFF_TIME - 0.2)
	assert_false(heist.is_cuffed(VICTIM), "the cuffs take a while")
	assert_gt(c.cuff_progress(VICTIM), 0.85)
	_step(0.3)
	assert_true(heist.is_cuffed(VICTIM), "click")
	assert_false(heist.is_nabbed(VICTIM))
	assert_eq(g.holding(), 0, "back to chasing")


func test_the_grabbing_guard_stands_still() -> void:
	heist.guard_grab(VICTIM, g)
	var at: Vector3 = g.global_position
	g._physics_process(0.1)
	assert_eq(g.velocity, Vector3.ZERO)
	assert_almost_eq(g.global_position.distance_to(at), 0.0, 0.05)


func test_no_grab_through_a_floor() -> void:
	victim.global_position = g.global_position + Vector3(0.3, Storey.HEIGHT, 0)
	await wait_physics_frames(2)
	g._chase(0.1, heist.get_catchable_players())
	assert_false(heist.is_nabbed(VICTIM))


# --- Struggling ----------------------------------------------------------------------------

func test_a_struggle_breaks_free_and_dazes_the_guard() -> void:
	heist.guard_grab(VICTIM, g)
	var before: float = g.global_position.distance_to(victim.global_position)
	_wriggle(GuardCatch.STRUGGLE_TAPS - 1)
	assert_true(heist.is_nabbed(VICTIM), "one tap short")
	assert_gt(c.struggle_of(VICTIM), 0.8)
	_wriggle(1)
	assert_false(heist.is_nabbed(VICTIM), "wriggled free")
	assert_false(heist.is_cuffed(VICTIM))
	assert_true(g.dizzy, "pinwheeling")
	assert_gt(g.global_position.distance_to(victim.global_position), before + 0.3, "shoved back")
	assert_eq(c.heat_of(VICTIM), 1)
	assert_false(c.can_grab(VICTIM), "slipping away: no instant re-grab")
	assert_false(heist.guard_grab(VICTIM, heist._guards[1]), "not by anyone")
	g._physics_process(GuardCatch.SHAKE_OFF_DIZZY + 0.05)
	assert_false(g.dizzy, "back on his feet")


func test_the_struggle_decays_and_ignores_scripted_bursts() -> void:
	heist.guard_grab(VICTIM, g)
	for i in 20:
		c.struggle_tap(VICTIM, _clock)  # twenty at once
	assert_almost_eq(c.struggle_of(VICTIM), GuardCatch.TAP_BURST / GuardCatch.STRUGGLE_TAPS, 0.01, "only the burst counts")
	var s := c.struggle_of(VICTIM)
	_step(1.0)
	assert_almost_eq(c.struggle_of(VICTIM), s - GuardCatch.STRUGGLE_DECAY, 0.01, "idle: it slips back")


func test_diminishing_returns() -> void:
	assert_eq(GuardCatch.taps_needed(0), 8)
	assert_eq(GuardCatch.taps_needed(1), 13)
	assert_eq(GuardCatch.taps_needed(2), 18)
	assert_almost_eq(GuardCatch.cuff_seconds(0, false), 2.5, 0.001)
	assert_almost_eq(GuardCatch.cuff_seconds(1, false), 1.875, 0.001)
	assert_almost_eq(GuardCatch.cuff_seconds(2, false), 1.40625, 0.001)
	# Third grab in the window: 18 taps in 1.4 s is beyond a human (and the bucket).
	assert_gt(GuardCatch.taps_needed(2) / GuardCatch.cuff_seconds(2, false), 12.0, "the third time you need a friend")
	heist.guard_grab(VICTIM, g)
	_wriggle(8)
	_step(GuardCatch.SLIP_TIME + 0.1)
	var g2: Node3D = heist._guards[1]
	g2.global_position = SPOT + Vector3(0.5, 0, 0)
	assert_true(heist.guard_grab(VICTIM, g2), "slip over: grabbable again")
	assert_eq(c._taps[VICTIM], 13, "harder to wriggle")
	assert_almost_eq(c._cuff_time[VICTIM], 1.875, 0.001, "and the cuffs are quicker")
	_wriggle(13)
	assert_eq(c.heat_of(VICTIM), 2)
	_step(GuardCatch.HEAT_WINDOW + 0.1)
	assert_eq(c.heat_of(VICTIM), 0, "the heat fades after a quiet spell")


func test_pulled_apart_breaks_the_grab_but_counts_as_heat() -> void:
	heist.guard_grab(VICTIM, g)
	victim.global_position = g.global_position + Vector3(0, 0.1, GuardCatch.HOLD_RANGE + 0.5)
	_step(0.05)
	assert_false(heist.is_nabbed(VICTIM))
	assert_eq(c.heat_of(VICTIM), 1, "a cheap escape still costs heat")
	assert_false(g.dizzy, "no stun for walking off")
	assert_true(c.can_grab(VICTIM), "and no slip: he can grab right back")


# --- Rescues --------------------------------------------------------------------------------

func test_a_takedown_rescues_even_in_the_alarm() -> void:
	var tk: Takedowns = heist.get_takedowns()
	var target: String = "guard:" + g.name
	me.global_position = g.global_position + Vector3(0, 0.1, -1.3)
	assert_eq(tk.get_takedown(target, 1), {}, "a chasing guard: no takedown")
	heist.guard_grab(VICTIM, g)
	assert_true(g.is_busy())
	assert_false(tk.get_takedown(target, 1).is_empty(), "busy cuffing: take him down")
	tk.request_action_start(target)
	tk._host_step(Takedowns.SILENT_TIME + 0.1)
	assert_true(g.is_down())
	assert_lte(g.down_left, GuardScript.ALARM_OUT_MAX, "out for a short while in the alarm")
	_step(0.05)
	assert_false(heist.is_nabbed(VICTIM), "rescued")
	assert_false(heist.is_cuffed(VICTIM))
	assert_gt(c.slip_left(VICTIM), 0.0, "a moment to run")
	assert_eq(c.heat_of(VICTIM), 0, "a rescue doesn't add heat")


func test_the_taser_rescues() -> void:
	for t in heist.get_tools():
		if t.tool_id == "taser":
			t.carried_by = 1
	var w: Weapons = heist.get_weapons()
	me.global_position = g.global_position + Vector3(0, 0.1, -4)
	heist.guard_grab(VICTIM, g)
	assert_eq(w.get_takedown("guard:" + g.name, 1).get("kind", ""), "tase")
	w.request_action_start("guard:" + g.name)
	w._host_step(Weapons.TASE_TIME + 0.1)
	assert_true(g.is_down())
	_step(0.05)
	assert_false(heist.is_nabbed(VICTIM), "rescued")


func test_a_hold_up_rescues() -> void:
	for t in heist.get_tools():
		if t.tool_id == "pistol":
			t.carried_by = 1
	var w: Weapons = heist.get_weapons()
	me.global_position = g.global_position + Vector3(0, 0.1, -4)
	assert_false(w.can_hold_up(g), "a chasing guard won't put his hands up")
	heist.guard_grab(VICTIM, g)
	assert_true(w.can_hold_up(g), "one busy cuffing will")
	assert_eq(w.get_takedown("guard:" + g.name, 1).get("kind", ""), "hold_up")
	w.request_action_start("guard:" + g.name)
	w._host_step(Weapons.HOLD_UP_TIME + 0.1)
	assert_true(g.surrendered)
	assert_lte(g.down_left, GuardScript.ALARM_OUT_MAX)
	_step(0.05)
	assert_false(heist.is_nabbed(VICTIM), "rescued")


func test_a_thrown_bag_bonks_him() -> void:
	heist.guard_grab(VICTIM, g)
	var bag = heist.get_bags()[0]
	bag.thrown_by = 1
	bag.flying = true
	var at: Vector3 = g.global_position + Vector3(0, 1.2, 0.3)
	watch_signals(heist)
	assert_true(heist.thrown_hit(bag, at + Vector3(0, 0, 1.5), at), "the one thrown-hit check (Bonk) finds him")
	_step(0.05)
	assert_false(heist.is_nabbed(VICTIM), "bonk")
	assert_true(g.dizzy, "seeing stars")
	assert_false(g.is_out(), "dazed, not out: he gets up again")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["guard_bonked", {"by": 1, "id": VICTIM, "guard": str(g.name)}])


func test_your_own_throw_doesnt_count() -> void:
	heist.guard_grab(VICTIM, g)
	var bag = heist.get_bags()[0]
	bag.thrown_by = VICTIM
	bag.flying = true
	var at: Vector3 = g.global_position + Vector3(0, 1.0, 0)
	heist.thrown_hit(bag, at, at)
	_step(0.05)
	assert_true(heist.is_nabbed(VICTIM))
	assert_false(g.dizzy, "no stagger either")


# --- Officers, pile-ons, endings ------------------------------------------------------------

func test_officers_grab_and_cuff_faster() -> void:
	heist.time_left = 0.05
	heist._physics_process(0.1)
	var police: Police = heist.get_police()
	police._physics_process(0.016)
	var o: Node3D = police.officers[0]
	me.global_position = o.global_position + Vector3(0, 0, 0.5)
	victim.global_position = Vector3(14, 0.1, 40)
	o._physics_process(0.1)
	var id: int = multiplayer.get_unique_id()
	assert_true(heist.is_nabbed(id), "an officer grabs too")
	assert_almost_eq(c._cuff_time[id], GuardCatch.POLICE_CUFF_TIME, 0.001)
	_step(GuardCatch.POLICE_CUFF_TIME + 0.1)
	assert_true(heist.is_cuffed(id))


func test_two_guards_pile_on() -> void:
	var g2: Node3D = heist._guards[1]
	g2.alerted = true
	heist.guard_grab(VICTIM, g)
	g2.global_position = victim.global_position + Vector3(0.8, -0.1, 0)
	await wait_physics_frames(2)
	me.global_position = SPOT + Vector3(0, 0.1, 300)  # gone: nobody else to chase
	heist.cuffed_ids.append(1)
	g2._chase(0.02, heist.get_catchable_players())
	assert_eq(g2.holding(), 0, "only one guard holds you")
	assert_eq(g2.velocity, Vector3.ZERO, "the other piles on beside you")
	_step(GuardCatch.CUFF_TIME / GuardCatch.pile_rate(1) + 0.1)
	assert_true(heist.is_cuffed(VICTIM), "two guards cuff faster")


func test_knocking_out_the_grabber_doesnt_hand_you_to_his_mate() -> void:
	var g2: Node3D = heist._guards[1]
	g2.alerted = true
	g2.global_position = victim.global_position + Vector3(0.8, -0.1, 0)
	heist.guard_grab(VICTIM, g)
	g.knock_out(30.0)
	_step(0.05)
	assert_false(heist.is_nabbed(VICTIM))
	assert_false(heist.guard_grab(VICTIM, g2), "a moment's slip first")
	_step(GuardCatch.SLIP_TIME + 0.05)
	assert_true(heist.guard_grab(VICTIM, g2), "then he can")


func test_the_heist_ending_mid_grab_clears_it() -> void:
	heist.guard_grab(VICTIM, g)
	heist._end(HeistScript.State.FAILED, "test")
	_step(0.05)
	assert_false(heist.is_nabbed(VICTIM))
	assert_false(heist.is_cuffed(VICTIM), "no cuffs after the end")
	assert_eq(g.holding(), 0)


func test_play_again_clears_grabs_and_heat() -> void:
	heist.guard_grab(VICTIM, g)
	_wriggle(8)
	heist.reset_state()
	assert_eq(c.grabs, {})
	assert_eq(c.heat_of(VICTIM), 0)
	assert_true(c.slip_left(VICTIM) <= 0.0)
	assert_false(g.dizzy)


func test_a_player_leaving_mid_grab() -> void:
	heist.guard_grab(VICTIM, g)
	heist.players_root.remove_child(victim)
	victim.free()
	_step(0.05)
	assert_eq(c.grabs, {})
	assert_eq(g.holding(), 0)


# --- Feedback and the rest of the crew ------------------------------------------------------

func test_teammates_see_a_banner_but_the_victim_doesnt() -> void:
	heist.guard_grab(VICTIM, g)
	assert_eq(c.banner_lines(VICTIM).size(), 0, "your own prompt says it")
	assert_eq(c.banner_lines(1).size(), 1)
	assert_true(heist.banner_extras(1).size() >= 1)


func test_a_teammate_cant_restraint_grab_a_nabbed_player() -> void:
	var s := {"active": true, "held_by": {}, "tied_ids": PackedInt32Array(), "caught_ids": PackedInt32Array(),
		"cooldown_ids": PackedInt32Array(), "nabbed_ids": [VICTIM]}
	assert_false(RestraintsScript.can_act("grab", 1, VICTIM, s))
	assert_false(RestraintsScript.can_act("grab", VICTIM, 1, s), "and the nabbed can't grab anyone")


func test_barks_and_bars() -> void:
	assert_eq(BarksScript.event_bark("nabbed"), ["guard", "nabbing"])
	assert_eq(BarksScript.event_bark("wriggled_free"), ["guard", "shaken"])
	assert_eq(BarksScript.event_bark("guard_bonked"), ["guard", "bonked"])
	assert_eq(GuardScript.cuff_bar(0.0), "[--------]")
	assert_eq(GuardScript.cuff_bar(0.5), "[####----]")
	assert_eq(GuardScript.cuff_bar(1.0), "[########]")
	assert_almost_eq(CameraFeel.shake_roll(0.0, 1.0), 0.0, 0.0001, "no shake, no roll")
	assert_lte(absf(CameraFeel.shake_roll(1.0, 0.05)), CameraFeel.SHAKE_DEG)
