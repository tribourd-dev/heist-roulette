extends GutTest
## Casing (casing spec): the crew starts unmasked. Unmasked, you can't act;
## guards and cameras ignore you in public and get suspicious (at half rate)
## in restricted areas. Masking up is one-way.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D
var guard: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.casing_enabled = true
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(14, 0, -20)
		g.waypoints.clear()
	for c in heist._cameras:
		c.process_mode = Node.PROCESS_MODE_DISABLED
	guard = heist._guards[0]
	guard.global_position = Vector3(-5, 0, -3)
	guard.rotation.y = 0.0  # facing -z
	await wait_physics_frames(2)


func _id() -> int:
	return me.name.to_int()


func _patrol(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		guard._patrol(0.1, heist.get_visible_players())
		t += 0.1


func test_everyone_starts_unmasked() -> void:
	assert_true(heist.is_unmasked(_id()))
	assert_false(heist.can_act(_id()))


func test_unmasked_cant_do_anything_criminal() -> void:
	var t = heist.get_tools()[0]
	me.global_position = t.global_position + Vector3(-1, 0, 0)
	assert_eq(heist.get_interaction("item:" + t.name, _id()), {}, "no tools")
	me.global_position = guard.global_position + Vector3(0, 0.1, 1.2)
	assert_eq(heist.get_takedowns().get_takedown("guard:" + guard.name, _id()), {}, "no takedowns")


func test_guards_ignore_customers_in_public() -> void:
	me.global_position = guard.global_position + Vector3(0, 0, -3)  # right in front, in the hall
	assert_false(heist.level.is_restricted(me.global_position))
	_patrol(3.0)
	assert_eq(guard.suspicion, 0.0)
	assert_false(heist.is_alarm())


func test_snooping_in_the_back_rooms_is_noticed_at_half_rate() -> void:
	guard.global_position = Vector3(0, 0, -12)
	me.global_position = Vector3(0, 0, -16)  # behind the hall wall: staff only
	assert_true(heist.level.is_restricted(me.global_position))
	assert_almost_eq(heist.spot_factor(me), HeistScript.TRESPASS_RATE, 0.001)
	_patrol(0.5)
	assert_gt(guard.suspicion, 0.0)
	var slow := 1.0 / float(Difficulty.value("normal", "detect"))  # Normal notices at 0.75x since #874
	_patrol(5.0 * slow)
	assert_false(heist.is_alarm(), "noticed: a warning first (playtest 2026-11-29)")
	assert_gt(guard.warning, 0.0, "'Sir, you can't be back here!'")
	_patrol(8.0 * slow)
	assert_true(heist.is_alarm(), "still there: the alarm")
	assert_eq(heist.alarm_reason, HeistScript.SNOOPING_ALARM_TEXT)


func test_mask_up_and_everything_works_again() -> void:
	watch_signals(heist)
	heist.request_mask_up()
	assert_false(heist.is_unmasked(_id()))
	assert_true(heist.can_act(_id()))
	assert_signal_emitted_with_parameters(heist, "heist_event", ["masked_up", {"by": _id()}])
	me.global_position = guard.global_position + Vector3(0, 0, -3)
	_patrol(0.3)
	assert_gt(guard.suspicion, 0.0, "a masked person in a bank")


func test_casing_off_means_everyone_starts_masked() -> void:
	heist.reset_state()
	heist.casing_enabled = false
	heist.start_heist()
	assert_false(heist.is_unmasked(_id()))


func test_play_again_unmasks_everyone_again() -> void:
	heist.request_mask_up()
	heist.restart_heist()
	heist.start_heist()
	assert_true(heist.is_unmasked(_id()))


func test_every_target_has_restricted_areas() -> void:
	for id in ["jewelry", "casino", "depot", "chemical", "museum", "mansion", "marina"]:
		heist._swap_level(id)
		assert_gt(heist.level.restricted.size(), 0, id)
