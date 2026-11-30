extends GutTest
## Mid-heist surprises (#207): one per real heist, fired while sneaking.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var sur: Surprises
var me: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.surprises_enabled = true
	sur = heist.get_surprises()
	sur.process_mode = Node.PROCESS_MODE_DISABLED  # the tests step it
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist._cameras:
		c.process_mode = Node.PROCESS_MODE_DISABLED
	heist.start_heist()


func test_one_surprise_is_planned_per_heist() -> void:
	assert_true(sur.planned in Surprises.IDS)
	assert_between(sur.fire_at, Surprises.FIRE_MIN, Surprises.FIRE_MAX)


func test_it_fires_on_time_while_sneaking() -> void:
	watch_signals(heist)
	sur.step(sur.fire_at - 1.0)
	assert_eq(sur.active, "")
	sur.step(1.5)
	assert_eq(sur.active, sur.planned)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["surprise", {"id": sur.planned}])
	assert_eq(heist.banner_extras(me.name.to_int()).size(), 1)
	sur.step(40.0)
	assert_eq(sur.active, "", "and wears off")


func test_skipped_once_the_alarm_is_on() -> void:
	heist.raise_alarm("test")
	sur.step(Surprises.FIRE_MAX + 1.0)
	assert_eq(sur.active, "")


func test_off_for_dev_runs_and_training() -> void:
	heist.restart_heist()
	heist.surprises_enabled = false
	heist.start_heist()
	assert_eq(sur.planned, "")
	heist.restart_heist()
	heist.surprises_enabled = true
	heist._swap_level("training")
	heist.start_heist()
	assert_eq(sur.planned, "")


func test_patrol_car_halves_the_police_time() -> void:
	sur.fire("patrol_car")
	heist.raise_alarm("test")
	assert_almost_eq(heist.time_left, heist.police_time() * Surprises.PATROL_FACTOR, 0.01)


func test_shift_change_slows_the_guards() -> void:
	var g = heist._guards[0]
	g.global_position = Vector3(0, 0, -3)
	g.rotation.y = 0.0
	g.waypoints.clear()
	me.global_position = Vector3(0, 0, -6)
	await wait_physics_frames(2)
	g._patrol(0.2, heist.get_visible_players())
	var normal: float = g.suspicion
	g.suspicion = 0.0
	sur.fire("shift_change")
	g._patrol(0.2, heist.get_visible_players())
	assert_gt(normal, 0.0)
	assert_almost_eq(g.suspicion, normal * Surprises.SHIFT_FACTOR, 0.01)


func test_power_flicker_darkens_every_camera() -> void:
	sur.fire("power_flicker")
	for c in heist._cameras:
		assert_true(c.is_jammed(), c.name)


func test_play_again_plans_a_new_one() -> void:
	sur.step(Surprises.FIRE_MAX + 1.0)
	heist.restart_heist()
	assert_eq(sur.active, "")
	heist.start_heist()
	assert_true(sur.planned in Surprises.IDS)
