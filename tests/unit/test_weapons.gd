extends GutTest
## Weapons (#198): the pistol holds people up or fires a warning shot, the
## taser knocks people out at range. Nobody gets hurt.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D
var w: Weapons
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
	heist.reset_state()
	heist.start_heist()
	w = heist.get_weapons()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.global_position = Vector3(14, 0, -18)
	guard = heist._guards[0]
	guard.global_position = Vector3(-5, 0, -3)
	civ = heist.get_civilians()[0]
	civ.global_position = Vector3(-3, 0, -3)
	await wait_physics_frames(2)


func _id() -> int:
	return me.name.to_int()


func _hold(tool: String) -> Node:
	for t in heist.get_tools():
		if t.tool_id == tool:
			t.carried_by = _id()
			return t
	return null


func _run(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		w._host_step(0.1)
		t += 0.1


func _use(target: String, seconds := 1.0) -> void:
	w.request_action_start(target)
	_run(seconds)


func test_both_weapons_are_on_the_rack() -> void:
	assert_true("pistol" in HeistScript.VAN_TOOLS and "taser" in HeistScript.VAN_TOOLS)
	assert_not_null(_hold("pistol"))


func test_no_weapon_no_offer_and_no_takedown_with_one() -> void:
	me.global_position = guard.global_position + Vector3(0, 0.1, 1.2)
	assert_eq(w.get_takedown("guard:" + guard.name, _id()), {})
	_hold("pistol")
	assert_eq(heist.get_takedowns().get_takedown("guard:" + guard.name, _id()), {}, "hands full: no takedown")


func test_hold_up_a_civilian_from_range() -> void:
	_hold("pistol")
	me.global_position = civ.global_position + Vector3(6, 0.1, 0)
	assert_eq(w.get_takedown("civ:" + civ.name, _id()).kind, "hold_up")
	watch_signals(heist)
	_use("civ:" + civ.name)
	assert_true(civ.is_out() and civ.surrendered)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["held_up", {"by": _id(), "target": "civ:" + civ.name}])
	assert_true(civ in heist.get_bodies(), "guards who see them get suspicious")


func test_too_far_means_a_warning_shot_not_a_hold_up() -> void:
	_hold("pistol")
	me.global_position = civ.global_position + Vector3(Weapons.PISTOL_RANGE + 2, 0.1, 0)
	assert_eq(w.get_takedown("civ:" + civ.name, _id()), {})
	assert_eq(w.get_takedown("shot:", _id()).kind, "shot")


func test_a_held_up_guard_raises_the_alarm_unless_tied() -> void:
	_hold("pistol")
	me.global_position = guard.global_position + Vector3(0, 0.1, -5)  # in front: he sees you
	guard.suspicion = 0.8
	_use("guard:" + guard.name)
	assert_true(guard.surrendered)
	for i in int(Weapons.SURRENDER_TIME * 10) + 2:
		guard._step_out(0.1)
	assert_true(heist.is_alarm())
	assert_eq(heist.alarm_reason, guard.HELD_UP_ALARM_TEXT)


func test_tied_after_a_hold_up_stays_out() -> void:
	guard.surrender(Weapons.SURRENDER_TIME)
	guard.set_tied(true)
	for i in 300:
		guard._step_out(0.1)
	assert_false(heist.is_alarm())


func test_no_hold_ups_on_chasing_guards() -> void:
	_hold("pistol")
	me.global_position = guard.global_position + Vector3(0, 0.1, -5)
	heist.raise_alarm("test")
	assert_eq(w.get_takedown("guard:" + guard.name, _id()), {})


func test_warning_shot_in_stealth_raises_the_alarm_and_panics_civilians() -> void:
	_hold("pistol")
	me.global_position = civ.global_position + Vector3(3, 0.1, 0)
	_use("shot:")
	assert_true(heist.is_alarm())
	assert_eq(heist.alarm_reason, Weapons.SHOTS_ALARM_TEXT)
	assert_eq(civ.cstate, Civilian.CState.PANIC)


func test_warning_shot_makes_chasing_guards_take_cover() -> void:
	_hold("pistol")
	heist.raise_alarm("test")
	me.global_position = guard.global_position + Vector3(4, 0.1, 0)
	_use("shot:")
	assert_almost_eq(guard.cover_left, Weapons.COVER_TIME, 0.01)
	assert_eq(w.get_takedown("shot:", _id()), {}, "cooling down")
	_run(Weapons.SHOT_COOLDOWN + 0.2)
	assert_eq(w.get_takedown("shot:", _id()).kind, "shot", "ready again")


func test_taser_knocks_out_at_range_and_uses_charges() -> void:
	var taser := _hold("taser")
	assert_eq(taser.charges, Weapons.TASER_CHARGES)
	me.global_position = guard.global_position + Vector3(0, 0.1, -5)
	_use("guard:" + guard.name)
	assert_true(guard.is_down())
	assert_almost_eq(guard.down_left, Weapons.TASE_OUT_TIME - 0.0, 1.0)
	assert_eq(taser.charges, Weapons.TASER_CHARGES - 1)


func test_taser_stops_a_chasing_guard_briefly() -> void:
	_hold("taser")
	heist.raise_alarm("test")
	me.global_position = guard.global_position + Vector3(0, 0.1, -5)
	_use("guard:" + guard.name)
	assert_true(guard.is_down())
	assert_lte(guard.down_left, Weapons.TASE_CHASE_TIME)


func test_an_empty_taser_does_nothing() -> void:
	var taser := _hold("taser")
	taser.charges = 0
	me.global_position = civ.global_position + Vector3(3, 0.1, 0)
	assert_eq(w.get_takedown("civ:" + civ.name, _id()), {})
	assert_eq(taser.describe(), "taser (empty)")


func test_taser_crackle_is_heard() -> void:
	_hold("taser")
	var other: Node3D = heist._guards[1]
	other.global_position = civ.global_position + Vector3(0, 0, -4)
	me.global_position = civ.global_position + Vector3(3, 0.1, 0)
	_use("civ:" + civ.name)
	assert_true(civ.is_out())
	assert_true(other.is_investigating())


func test_aim_picks_the_person_under_the_crosshair() -> void:
	_hold("pistol")
	var eye := civ.global_position + Vector3(6, 1.5, 0)
	var at_civ := (civ.global_position + Vector3(0, 1.0, 0) - eye).normalized()
	assert_eq(w.aim_target(_id(), eye, at_civ), "civ:" + civ.name)
	assert_eq(w.aim_target(_id(), eye, Vector3(0, 0, -1)), "shot:", "nobody there")


func test_using_a_weapon_counts_as_acting() -> void:
	_hold("pistol")
	me.global_position = civ.global_position + Vector3(4, 0.1, 0)
	w.request_action_start("civ:" + civ.name)
	assert_true(heist.is_acting(_id()))


func test_play_again_refills_the_taser() -> void:
	var taser := _hold("taser")
	taser.charges = 0
	heist.reset_state()
	assert_eq(taser.charges, Weapons.TASER_CHARGES)
