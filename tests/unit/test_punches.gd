extends GutTest
## Punching (#332; spec docs/superpowers/specs/2026-12-01-cartoon-crew-punch-design.md §3):
## the host's rules. Guards and civilians are knocked out (as the old loud
## takedown did); alarmed guards and officers only stagger; a crewmate staggers
## and drops what they carry, a second hit within 4 s knocks them out for 3 s,
## then 6 s of immunity. Cooldown, reach, line of sight, the wind-up, and who
## can't punch or be punched.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const B := 4242  # a second crew member


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D
var other: Node3D
var pn: Punches
var guard: Node3D
var civ: Civilian


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	other = FakePlayer.new()
	other.name = str(B)
	heist.players_root.add_child(other)
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()  # masked: punching needs a mask
	pn = heist.get_punches()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.global_position = Vector3(14, 0, -20)
	guard = heist._guards[0]
	civ = heist.get_civilians()[0]
	me.global_position = Vector3(0, 0.1, 0)
	other.global_position = Vector3(30, 0.1, 30)


func _id() -> int:
	return me.name.to_int()


## Puts `who` 1.2 m in front of me (-z) and punches at them; runs past the wind-up.
func _punch_at(who: Node3D, dist := 1.2) -> void:
	who.global_position = me.global_position + Vector3(0, 0, -dist)
	pn.punch(_id(), Vector3.FORWARD)
	pn._host_step(Punches.WINDUP + 0.02)


func _step(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		pn._host_step(0.05)
		t += 0.05


func test_resolve_table() -> void:
	assert_eq(Punches.resolve("guard", false, false, 0, false), {"result": "ko", "seconds": Takedowns.OUT_TIME})
	assert_eq(Punches.resolve("guard", true, false, 0, false), {"result": "stagger", "seconds": Punches.ALARM_STAGGER})
	assert_eq(Punches.resolve("guard", false, true, 0, false), {"result": "stagger", "seconds": Punches.OFFICER_STAGGER})
	assert_eq(Punches.resolve("civilian", false, false, 0, false), {"result": "ko", "seconds": Takedowns.OUT_TIME})
	assert_eq(Punches.resolve("crew", false, false, 0, false), {"result": "stagger", "seconds": Punches.CREW_STAGGER})
	assert_eq(Punches.resolve("crew", false, false, 1, false), {"result": "ko", "seconds": Punches.CREW_KO})
	assert_eq(Punches.resolve("crew", false, false, 1, true), {"result": "none", "seconds": 0.0}, "immune: nothing")


func test_a_guard_is_knocked_out_loudly() -> void:
	var events: Array = []
	heist.heist_event.connect(func(k: String, d: Dictionary) -> void: events.append([k, d]))
	_punch_at(guard)
	assert_true(guard.is_down())
	assert_has(events, ["takedown", {"by": _id(), "target": "guard:" + guard.name, "silent": false}], "listeners of the old loud takedown still hear it")


func test_an_alarmed_guard_only_staggers() -> void:
	heist.raise_alarm("test")
	_punch_at(guard)
	assert_true(guard.is_down(), "briefly down (the tase-out pattern)")
	assert_lte(guard.down_left, Punches.ALARM_STAGGER + 0.01)


func test_cooldown_and_refused_requests_count() -> void:
	_punch_at(other)
	assert_true(pn.is_staggered(B))
	pn.punch(_id(), Vector3.FORWARD)  # too soon
	pn._host_step(Punches.WINDUP + 0.02)
	assert_eq(pn.hits_on(B), 1, "the second punch was inside the cooldown")


func test_reach_and_line_of_sight() -> void:
	_punch_at(other, 1.4)
	assert_true(pn.is_staggered(B), "1.4 m: in reach")
	pn.reset()
	_step(1.0)
	_punch_at(other, 2.2)
	assert_false(pn.is_staggered(B), "2.2 m: out of reach")


func test_a_wall_blocks_a_punch() -> void:
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 3, 0.2)
	cs.shape = box
	wall.add_child(cs)
	wall.position = Vector3(0, 1, -0.6)
	add_child_autofree(wall)
	await wait_physics_frames(2)
	_punch_at(other, 1.2)
	assert_false(pn.is_staggered(B))


func test_windup_lets_a_target_step_away() -> void:
	other.global_position = me.global_position + Vector3(0, 0, -1.2)
	pn.punch(_id(), Vector3.FORWARD)
	other.global_position = Vector3(0, 0.1, -4.0)  # stepped back during the wind-up
	pn._host_step(Punches.WINDUP + 0.02)
	assert_false(pn.is_staggered(B), "a whiff")


func test_crew_stagger_drops_what_they_carry() -> void:
	var tool = null
	for t in heist.get_tools():
		if t.tool_id == "drill":
			tool = t
	tool.carried_by = B
	_punch_at(other)
	assert_true(pn.is_staggered(B))
	assert_eq(heist.carried_item(B), null, "dropped the drill")
	assert_false(heist.can_act(B), "staggered: can't act")


func test_second_hit_knocks_out_then_wakes() -> void:
	_punch_at(other)
	_step(Punches.COOLDOWN + 0.05)
	_punch_at(other)
	assert_true(pn.is_knocked_out(B))
	_step(Punches.CREW_KO + 0.1)
	assert_false(pn.is_knocked_out(B), "up again after 3 s")
	assert_true(heist.can_act(B))


func test_ko_immunity_after_waking() -> void:
	_punch_at(other)
	_step(Punches.COOLDOWN + 0.05)
	_punch_at(other)
	_step(Punches.CREW_KO + 0.1)
	for i in 3:  # chain-punching right after they get up
		_step(Punches.COOLDOWN + 0.05)
		_punch_at(other)
		assert_false(pn.is_knocked_out(B), "immune for 6 s")
		assert_false(pn.is_staggered(B), "not even a stagger")


func test_no_hits_on_downed_targets() -> void:
	guard.knock_out(10.0)
	_punch_at(guard)
	assert_almost_eq(guard.down_left, 10.0, 0.2, "out cold already: untouched")
	_step(1.0)
	civ.set_tied(true)
	_punch_at(civ)
	assert_eq(civ.cstate, Civilian.CState.TIED)


func test_spectators_unmasked_and_full_hands_cant_punch() -> void:
	heist.unmasked_ids = PackedInt32Array([_id()])
	_punch_at(other)
	assert_false(pn.is_staggered(B), "unmasked: mask up first")
	heist.unmasked_ids = PackedInt32Array()
	_step(1.0)
	var bag = heist._bags[0]
	bag.carried_by = _id()
	_punch_at(other)
	assert_false(pn.is_staggered(B), "hands full")
	bag.carried_by = 0
	_step(1.0)
	pn.punch(9999, Vector3.FORWARD)  # no body: a spectator
	pn._host_step(Punches.WINDUP + 0.02)
	assert_false(pn.is_staggered(B))


func test_stagger_breaks_a_grab() -> void:
	var r = preload("res://scripts/gameplay/restraints.gd").new()
	r.heist = heist
	add_child_autofree(r)
	r.held_by[_id() + 1000] = B  # B holds someone
	r._active[B] = {"kind": "grab", "target": _id() + 1000, "t": 99.0}
	_punch_at(other)
	assert_false(r.held_by.has(_id() + 1000), "the grab broke")
	assert_false(r._active.has(B))


func test_npc_ko_makes_noise_and_witnesses_panic() -> void:
	var g2: Node3D = heist._guards[1]
	g2.global_position = me.global_position + Vector3(4, 0, 0)
	_punch_at(civ)
	assert_true(civ.is_out())
	assert_true(g2.is_investigating(), "a guard nearby came to look")


func test_punched_event() -> void:
	watch_signals(heist)
	_punch_at(other)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["punched", {"by": _id(), "target": "player:%d" % B, "kind": "crew", "result": "stagger", "victim": B}])
	_step(Punches.COOLDOWN + 0.05)
	other.global_position = Vector3(30, 0.1, 30)
	pn.punch(_id(), Vector3.FORWARD)
	pn._host_step(Punches.WINDUP + 0.02)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["punched", {"by": _id(), "target": "", "kind": "whiff", "result": "none"}])


func test_reset_clears_punch_state() -> void:
	_punch_at(other)
	pn.reset()
	assert_false(pn.is_staggered(B))
	assert_eq(pn.hits_on(B), 0)
	assert_true(pn.staggered.is_empty() and pn.knocked_out.is_empty())


func test_can_act_false_while_staggered_or_ko() -> void:
	pn.staggered = {B: 1.0}
	assert_false(heist.can_act(B))
	pn.staggered = {}
	pn.knocked_out = {B: 1.0}
	assert_false(heist.can_act(B))
	pn.knocked_out = {}
	assert_true(heist.can_act(B))


func test_chain_punching_cant_keep_a_teammate_down() -> void:
	# A griefer punching every cooldown for 20 s: the victim still gets to act a fair share.
	var free_time := 0.0
	var t := 0.0
	var next := 0.0
	while t < 20.0:
		if t >= next:
			other.global_position = me.global_position + Vector3(0, 0, -1.2)
			pn.punch(_id(), Vector3.FORWARD)
			next = t + Punches.COOLDOWN + 0.01
		pn._host_step(0.05)
		if heist.can_act(B):
			free_time += 0.05
		t += 0.05
	assert_gt(free_time / 20.0, 0.4, "free %.0f%% of the time" % (free_time / 20.0 * 100.0))


func test_a_held_up_guard_isnt_punched() -> void:
	heist.raise_alarm("test")
	guard.surrendered = true
	_punch_at(guard)
	assert_true(guard.surrendered, "hands up stays hands up")
	assert_false(guard.is_down())


func test_holding_a_hostage_means_full_hands() -> void:
	var hs: Hostages = heist.get_hostages()
	civ.global_position = me.global_position + Vector3(1, 0, 0)
	hs._start(_id(), "grab_civ:" + civ.name)
	for i in 10:
		hs._host_step(0.1)
	assert_eq(civ.cstate, Civilian.CState.HELD)
	assert_false(pn.can_punch(_id()), "a hand on the hostage")


func test_someone_in_a_guards_grip_isnt_punched() -> void:
	heist.raise_alarm("test")
	var g2: Node3D = heist._guards[1]
	g2.global_position = other.global_position + Vector3(0.6, 0, 0)
	assert_true(heist.guard_grab(B, g2), "a guard has them")
	_punch_at(other)
	assert_false(pn.is_staggered(B), "held by an NPC: no punching them (#330)")
