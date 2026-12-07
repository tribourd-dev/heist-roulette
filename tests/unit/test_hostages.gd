extends GutTest
## Hostages (#55): grab, tie and untie civilians; the hostage area that buys
## police time; picking up tied civilians and players (the pick-up spec,
## docs/superpowers/specs/2026-12-06-pick-up-design.md).
## Rules: docs/superpowers/specs/2026-11-28-levels-hostages-design.md

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const B := 4242  # a second crew member (a stand-in)

var heist
var me: Node3D
var other: Node3D
var hostages: Hostages
var civ: Civilian


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	var players := Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	other = Node3D.new()
	other.name = str(B)
	players.add_child(other)
	heist.reset_state()
	heist.start_heist()
	hostages = heist.get_hostages()
	civ = heist.get_civilians()[0]
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED  # no wandering or witnessing mid-test
	me.global_position = civ.global_position + Vector3(1.0, 0.1, 0)
	other.global_position = civ.global_position + Vector3(-1.0, 0.1, 0)


func _id() -> int:
	return me.name.to_int()


func _target() -> String:
	return "civ:" + civ.name


func _step(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		hostages._host_step(0.1)
		t += 0.1


func _tie_civ() -> void:
	civ.set_held(B)
	hostages._start(_id(), "tie_civ:" + civ.name, true)
	_step(Hostages.TIE_TIME + 0.2)


func _put_in_area() -> void:
	var area: AABB = heist.level.hostage_area()
	civ.global_position = area.get_center()
	civ.global_position.y = 0.0


# --- Grab, tie, untie ----------------------------------------------------------------

func test_prompts() -> void:
	assert_eq(hostages.get_interaction(_target(), _id()),
		{"prompt": "Grab the customer", "time": Hostages.GRAB_TIME, "hold_action": "grab_civ:" + civ.name})
	civ.set_held(B)
	assert_eq(hostages.get_interaction(_target(), _id()).prompt, "Tie them up")
	civ.set_tied(true)
	assert_eq(hostages.get_interaction(_target(), _id()).prompt, "Untie them")
	heist.state = heist.State.STAGING
	assert_eq(hostages.get_interaction(_target(), _id()), {}, "nothing before the heist")


func test_grab_holds_until_let_go() -> void:
	hostages._start(_id(), "grab_civ:" + civ.name)
	_step(Hostages.GRAB_TIME + 0.2)
	assert_eq(civ.cstate, Civilian.CState.HELD)
	hostages._end(_id())
	assert_eq(civ.cstate, Civilian.CState.RUN, "let go during CASING: runs to report")


func test_tie_civilian_takes_3s_one_person() -> void:
	civ.set_held(B)
	hostages._start(_id(), "tie_civ:" + civ.name, true)
	_step(Hostages.TIE_TIME - 0.3)
	assert_eq(civ.cstate, Civilian.CState.HELD, "not yet")
	watch_signals(heist)
	_step(0.5)
	assert_eq(civ.cstate, Civilian.CState.TIED)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["hostage_tied", {"by": _id(), "civilian": str(civ.name)}])


func test_cowering_civilian_can_be_tied_alone() -> void:
	heist.raise_alarm("test")
	civ._think(0.1, 0)
	assert_eq(civ.cstate, Civilian.CState.PANIC)
	assert_eq(hostages.get_interaction(_target(), _id()).prompt, "Tie them up")
	hostages._start(_id(), "tie_civ:" + civ.name, true)
	_step(Hostages.TIE_TIME + 0.2)
	assert_eq(civ.cstate, Civilian.CState.TIED)


func test_free_civilian_needs_a_holder_to_tie() -> void:
	hostages._start(_id(), "tie_civ:" + civ.name, true)
	_step(Hostages.TIE_TIME + 0.2)
	assert_eq(civ.cstate, Civilian.CState.IDLE, "nobody holding them, not cowering")


func test_tie_too_far_does_nothing() -> void:
	civ.set_held(B)
	me.global_position = civ.global_position + Vector3(8, 0.1, 0)
	hostages._start(_id(), "tie_civ:" + civ.name, true)
	_step(Hostages.TIE_TIME + 0.2)
	assert_eq(civ.cstate, Civilian.CState.HELD)


func test_untie_civilian_runs_or_flees() -> void:
	_tie_civ()
	hostages._start(B, "untie_civ:" + civ.name)
	_step(Hostages.UNTIE_TIME + 0.2)
	assert_eq(civ.cstate, Civilian.CState.RUN)
	_tie_civ()
	heist.raise_alarm("test")
	hostages._start(B, "untie_civ:" + civ.name)
	_step(Hostages.UNTIE_TIME + 0.2)
	assert_eq(civ.cstate, Civilian.CState.PANIC)


# --- Picking up (the pick-up spec) -------------------------------------------------------

## LimpBodies steps: the carried body follows its carrier and the character its body.
func _carry_step(seconds := 0.1) -> void:
	var lb: LimpBodies = heist.get_limp_bodies()
	var t := 0.0
	while t < seconds:
		for b in lb.all():
			b._physics_process(0.05)
		lb._physics_process(0.05)
		t += 0.05


func test_pick_up_uses_hand_slot() -> void:
	_tie_civ()
	assert_eq(heist.get_take(_target(), _id()).prompt, "Pick them up")
	heist.get_tools()[0].carried_by = _id()
	assert_eq(heist.get_take(_target(), _id()), {}, "hands full")
	heist.get_tools()[0].carried_by = 0
	heist.request_take_target(_target())
	assert_eq(heist.carrying(_id()), _target())
	assert_true(heist.carrying_heavy(_id()), "carry speed while carrying")
	assert_eq(heist.get_interaction("item:" + heist.get_tools()[1].name, _id()), {}, "can't pick up while carrying")
	assert_eq(hostages.get_interaction(_target(), B), {}, "nobody unties them out of your arms")
	heist.request_drop()
	assert_eq(heist.carrying(_id()), "", "G puts them down")


func test_carried_civilian_is_held_in_front_and_comes_along() -> void:
	_tie_civ()
	me.rotation = Vector3.ZERO
	heist.request_take_target(_target())
	_carry_step()
	var body: LimpBody = heist.get_limp_bodies().body_for(civ)
	assert_not_null(body)
	var rel: Vector3 = me.global_basis.inverse() * (body.global_position - me.global_position)
	assert_between(-rel.z, 0.3, 1.0, "in front of you")
	assert_between(rel.y, 0.6, 1.4, "at chest height")
	me.global_position += Vector3(4, 0, 0)
	_carry_step()
	var gap := Vector2(civ.global_position.x - me.global_position.x, civ.global_position.z - me.global_position.z).length()
	assert_lt(gap, 1.0, "comes along in your arms")
	assert_eq(civ.cstate, Civilian.CState.TIED, "still tied")


func test_a_tied_civilian_put_down_gets_up_still_tied() -> void:
	_tie_civ()
	heist.request_take_target(_target())
	_carry_step()
	heist.request_drop()
	_carry_step(LimpBodies.WAKE_WAIT + 0.5)
	assert_null(heist.get_limp_bodies().body_for(civ), "up where they lie")
	assert_eq(civ.cstate, Civilian.CState.TIED)


func test_untied_in_your_arms_they_drop() -> void:
	_tie_civ()
	heist.request_take_target(_target())
	_carry_step()
	civ.set_tied(false)
	_carry_step()
	assert_eq(heist.carrying(_id()), "", "free: out of your arms")
	assert_null(heist.get_limp_bodies().body_for(civ))


## T1: a follow step from outside the physics frame moves exactly the step,
## whatever the engine's own frame time is (it used to scale by it).
func test_civilian_follow_moves_exactly_one_step() -> void:
	civ.process_mode = Node.PROCESS_MODE_INHERIT  # follow() only slides when it can process
	civ.global_position = Vector3(0, 0, -5)
	var leader := Vector3(6, 0, -5)
	var dt := 0.25  # much longer than any engine frame
	var expected := Hostages.follow_step(civ.global_position, leader, dt)
	var before := civ.global_position
	civ.follow(leader, dt)
	var moved := civ.global_position - before
	assert_almost_eq(Vector2(moved.x, moved.z).length(), Vector2(expected.x, expected.z).length(), 0.05)


## The game's own path: from the physics frame with the physics delta.
func test_civilian_follow_in_the_physics_frame() -> void:
	civ.process_mode = Node.PROCESS_MODE_INHERIT
	civ.global_position = Vector3(0, 0, -5)
	var leader := Vector3(6, 0, -5)
	await get_tree().physics_frame
	var dt := get_physics_process_delta_time()
	var expected := Hostages.follow_step(civ.global_position, leader, dt)
	var before := civ.global_position
	civ.follow(leader, dt)
	var moved := civ.global_position - before
	civ.process_mode = Node.PROCESS_MODE_DISABLED
	assert_almost_eq(Vector2(moved.x, moved.z).length(), Vector2(expected.x, expected.z).length(), 0.02)


func test_only_tied_or_downed_people_can_be_picked_up() -> void:
	assert_eq(heist.get_take(_target(), _id()), {})
	assert_eq(heist.get_take("player:%d" % B, _id()), {}, "a free teammate with nothing in hand")


# --- The hostage area ------------------------------------------------------------------

func test_hostage_bonus_10s_cap_30() -> void:
	heist._swap_level("jewelry")  # 7 civilians
	heist.reset_state()
	heist.start_heist()
	heist.raise_alarm("test")
	var start: float = heist.time_left
	var area: AABB = heist.level.hostage_area()
	var civs: Array = heist.get_civilians()
	for c in civs:
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.set_tied(true)
		c.global_position = Vector3(area.get_center().x, 0, area.get_center().z)
	hostages._host_step(0.0)
	assert_eq(heist.time_left, start + Hostages.MAX_BONUS, "capped at +30")
	assert_eq(hostages.hostage_bonus, Hostages.MAX_BONUS)


func test_hostage_bonus_counts_once() -> void:
	_tie_civ()
	heist.raise_alarm("test")
	var start: float = heist.time_left
	_put_in_area()
	hostages._host_step(0.0)
	assert_eq(heist.time_left, start + Hostages.BONUS)
	civ.global_position += Vector3(0, 0, 10)  # out
	hostages._host_step(0.0)
	_put_in_area()  # and back in
	hostages._host_step(0.0)
	assert_eq(heist.time_left, start + Hostages.BONUS, "no double counting")


func test_no_bonus_before_the_alarm() -> void:
	_tie_civ()
	_put_in_area()
	var start: float = heist.time_left
	hostages._host_step(0.0)
	assert_eq(heist.time_left, start)
	heist.raise_alarm("test")
	start = heist.time_left
	hostages._host_step(0.0)
	assert_eq(heist.time_left, start + Hostages.BONUS, "counts once the police are coming")


func test_untie_in_area_removes_10s_once() -> void:
	_tie_civ()
	heist.raise_alarm("test")
	_put_in_area()
	hostages._host_step(0.0)
	var with_bonus: float = heist.time_left
	hostages._start(B, "untie_civ:" + civ.name)
	other.global_position = civ.global_position + Vector3(1, 0.1, 0)
	_step(Hostages.UNTIE_TIME + 0.2)
	assert_eq(heist.time_left, with_bonus - Hostages.BONUS, "the saboteur's angle: time back off")
	hostages._host_step(0.0)
	assert_eq(heist.time_left, with_bonus - Hostages.BONUS, "once")


func test_reset_clears_everything() -> void:
	_tie_civ()
	heist.request_take_target(_target())
	heist.reset_state()
	assert_eq(heist.carrying(_id()), "")
	assert_eq(hostages.hostage_bonus, 0.0)
	assert_eq(civ.cstate, Civilian.CState.IDLE)


# --- Tied players ------------------------------------------------------------------------

func _real_restraints() -> Node:
	var r = preload("res://scripts/gameplay/restraints.gd").new()
	r.heist = heist
	add_child_autofree(r)
	return r


func test_tied_player_picked_up_and_no_time() -> void:
	var r := _real_restraints()
	r.tied_ids = PackedInt32Array([B])
	other.global_position = me.global_position + Vector3(1, 0, 0)
	heist.request_take_target("player:%d" % B)
	assert_eq(heist.carrying(_id()), "player:%d" % B)
	r._host_step(0.05)
	assert_eq(r.grabber_of(B), _id(), "carried counts as held")
	heist.raise_alarm("test")
	var start: float = heist.time_left
	var c: Vector3 = heist.level.hostage_area().get_center()
	me.global_position = Vector3(c.x + 1, 0.1, c.z)
	_carry_step()
	hostages._host_step(0.0)
	assert_eq(heist.time_left, start, "tied players add no time")
	assert_eq(heist.carrying(_id()), "player:%d" % B, "still carrying")


func test_nobody_grabs_a_standing_teammate() -> void:
	_real_restraints()
	assert_eq(heist.get_take("player:%d" % B, _id()), {}, "standing, untied, empty-handed: nothing")


# --- Fixes from the code review --------------------------------------------------------

func test_untie_of_a_hostage_past_the_cap_takes_nothing() -> void:
	heist._swap_level("jewelry")
	heist.reset_state()
	heist.start_heist()
	hostages = heist.get_hostages()
	heist.raise_alarm("test")
	var c: Vector3 = heist.level.hostage_area().get_center()
	var civs: Array = heist.get_civilians()
	for i in 4:
		civs[i].process_mode = Node.PROCESS_MODE_DISABLED
		civs[i].set_tied(true)
		civs[i].global_position = Vector3(c.x, 0, c.z)
		hostages._host_step(0.0)  # one at a time: the 4th arrives after the cap
	var capped: float = heist.time_left
	other.global_position = Vector3(c.x + 1, 0.1, c.z)
	hostages._start(B, "untie_civ:" + civs[3].name)
	var t := 0.0
	while t < Hostages.UNTIE_TIME + 0.2:
		hostages._host_step(0.1)
		t += 0.1
	assert_eq(civs[3].cstate, Civilian.CState.RUN if not heist.is_alarm() else Civilian.CState.PANIC)
	assert_eq(heist.time_left, capped, "the 4th bought no time, so untying it takes none")


func test_two_grabbers_only_one_wins() -> void:
	hostages._start(_id(), "grab_civ:" + civ.name)
	hostages._start(B, "grab_civ:" + civ.name)
	watch_signals(heist)
	_step(Hostages.GRAB_TIME + 0.3)
	assert_eq(get_signal_emit_count(heist, "heist_event"), 1, "one civilian_grabbed")
	assert_eq(hostages.actions.size(), 1, "the loser's hold ended")


func test_new_hold_ends_the_previous_one() -> void:
	var civs: Array = heist.get_civilians()
	hostages._start(_id(), "grab_civ:" + civ.name)
	_step(Hostages.GRAB_TIME + 0.2)
	assert_eq(civ.cstate, Civilian.CState.HELD)
	me.global_position = civs[1].global_position + Vector3(1, 0.1, 0)
	hostages._start(_id(), "grab_civ:" + civs[1].name)
	assert_eq(civ.cstate, Civilian.CState.RUN, "the first one was let go, not left frozen")


func test_hostage_taking_counts_as_acting() -> void:
	assert_false(heist.is_acting(_id()))
	hostages._start(_id(), "grab_civ:" + civ.name)
	_step(0.1)
	assert_true(heist.is_acting(_id()), "grabbing a civilian is noticed")


func test_tied_player_cant_act_on_the_host() -> void:
	var r := _real_restraints()
	r.tied_ids = PackedInt32Array([_id()])
	assert_false(heist.can_act(_id()))
	assert_eq(hostages.get_interaction(_target(), _id()), {})
	assert_eq(heist.get_interaction("item:" + heist.get_tools()[0].name, _id()), {})
	assert_eq(heist.get_teller().get_interaction("teller", _id()), {})
	r.tied_ids = PackedInt32Array()
	assert_true(heist.can_act(_id()))


func test_play_again_unties_everyone() -> void:
	var r := _real_restraints()
	r.tied_ids = PackedInt32Array([B])
	r.held_by = {_id(): B}
	heist.reset_state()
	assert_eq(r.tied_ids.size(), 0)
	assert_true(r.held_by.is_empty())


func test_manager_prompt_uses_his_name() -> void:
	heist._swap_level("jewelry")
	var m = heist.get_teller()
	m.grabbing_by = _id()
	assert_eq(m.hold_status(_id()).prompt, "Grabbing the manager…")


func test_carried_one_gone_frees_hand() -> void:
	_tie_civ()
	heist.request_take_target(_target())
	civ.free()
	_carry_step()
	assert_eq(heist.carrying(_id()), "")


func test_carrier_gone_drops_them() -> void:
	_tie_civ()
	heist.request_take_target(_target())
	var id := _id()
	me.free()
	_carry_step()
	assert_eq(heist.carrying(id), "")
	assert_eq(heist.get_limp_bodies().carrier_of(_target()), 0)


# --- The knot (#279) -------------------------------------------------------------------

func _knot_waiting() -> bool:
	var a: Array = hostages.actions.get(_id(), [])
	return a.size() > 3 and a[3]


## Start tying the held customer and run until the tie stops at the knot.
func _tie_to_knot() -> void:
	civ.set_held(B)
	hostages._start(_id(), "tie_civ:" + civ.name)
	var t := 0.0
	while t < Hostages.TIE_TIME and not _knot_waiting():
		hostages._host_step(0.05)
		t += 0.05


func test_a_tie_stops_at_the_knot_until_pulled() -> void:
	_tie_to_knot()
	assert_true(_knot_waiting(), "the host paused the tie")
	var st := hostages.hold_status(_id())
	assert_true(st.has("knot"), "the knot's panel opens (#635)")
	assert_string_contains(st.prompt, "over, under, through")
	_step(SkillChecks.ROPE_WAIT * 0.5)
	assert_eq(civ.cstate, Civilian.CState.HELD, "holding E alone doesn't finish it")
	hostages.knot_pressed(_id(), true)
	assert_false(_knot_waiting())
	_step(Hostages.TIE_TIME * (1.0 - SkillChecks.KNOT_MIN) + 0.2)
	assert_eq(civ.cstate, Civilian.CState.TIED, "pulled tight: done")


func test_a_slipped_knot_yelps_and_costs_time() -> void:
	heist.state = heist.State.CASING
	_tie_to_knot()
	var at: float = hostages._active[_id()].t
	watch_signals(heist)
	hostages.knot_pressed(_id(), false)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["hostage_yelped", {"by": _id(), "who": str(civ.name)}])
	assert_almost_eq(float(hostages._active[_id()].t), at - SkillChecks.KNOT_SLIP, 0.001)
	_step(Hostages.TIE_TIME)
	assert_eq(civ.cstate, Civilian.CState.TIED, "the tie still finishes: no soft-lock")


func test_no_press_at_the_knot_slips_by_itself() -> void:
	_tie_to_knot()
	watch_signals(heist)
	_step(SkillChecks.ROPE_WAIT + SkillChecks.KNOT_GRACE + 0.3)
	assert_signal_emitted(heist, "heist_event")
	assert_false(_knot_waiting(), "not stuck waiting")
	_step(Hostages.TIE_TIME)
	assert_eq(civ.cstate, Civilian.CState.TIED)


func test_a_press_from_someone_else_does_nothing() -> void:
	_tie_to_knot()
	hostages.knot_pressed(B, true)
	assert_true(_knot_waiting(), "only the one tying can pull the knot")


func test_untying_has_no_knot() -> void:
	_tie_civ()
	hostages._start(B, "untie_civ:" + civ.name)
	var waiting := false
	for i in 40:
		hostages._host_step(0.1)
		var a: Array = hostages.actions.get(B, [])
		waiting = waiting or (a.size() > 3 and a[3])
	assert_false(waiting)
	assert_ne(civ.cstate, Civilian.CState.TIED, "untied in the plain 3 s")


func test_the_holder_is_told_a_knot_is_being_pulled() -> void:
	hostages._start(B, "grab_civ:" + civ.name)
	_step(Hostages.GRAB_TIME + 0.2)
	assert_eq(civ.cstate, Civilian.CState.HELD)
	assert_string_contains(hostages.hold_status(B).prompt, "someone can tie them up")
	hostages._start(_id(), "tie_civ:" + civ.name)
	var t := 0.0
	while t < Hostages.TIE_TIME and not _knot_waiting():
		hostages._host_step(0.05)
		t += 0.05
	assert_true(_knot_waiting())
	assert_string_contains(hostages.hold_status(B).prompt, "knot", "don't let go now")
