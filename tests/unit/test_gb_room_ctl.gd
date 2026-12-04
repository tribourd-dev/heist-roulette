extends "res://tests/unit/gb_room_case.gd"
## CTL (#494, vault-routes spec section 3b): the vault laser's switch. Its
## numbers (unlimited uses, a minute apart); the cart hatch laser dark 30 s;
## the switch is in the operator's view at his post.

const Ctl := preload("res://scripts/levels/grand_bank/roles/ctl_lasers.gd")


func after_each() -> void:
	var laser: BlinkingLaser = lvl.get_node("CartHatchLaser")
	laser.off_left = 0.0


func test_numbers() -> void:
	var l := lever("CtlLasers")
	assert_eq(l.lever_id, "ctl_lasers")
	assert_numbers(l, 1.0, 30.0, 60.0, 0, 0.0, "GuardOperator")
	assert_eq(l.get_interaction("ctl_lasers", id()), {"prompt": "Switch the vault laser off", "time": 1.0})


func test_laser_off() -> void:
	var laser: BlinkingLaser = lvl.get_node("CartHatchLaser")
	var l := lever("CtlLasers")
	assert_true(l.pull(id()))
	assert_eq(laser.off_left, 30.0, "dark 30 s")
	assert_false(laser.lit())
	at(l, 30.0)
	at(l, 89.0)
	assert_false(l.pull(id()), "a minute between")
	at(l, 90.0)
	assert_true(l.pull(id()))
	for t in [180.0, 270.0, 360.0]:
		at(l, t)
		assert_true(l.pull(id()), "as often as you like")


func test_operator_sees_switch() -> void:
	var op := person("GuardOperator")
	var post: Vector3 = op.waypoints[0]
	var next: Vector3 = op.waypoints[1]
	op.global_position = post
	op.look_at(Vector3(next.x, post.y, next.z))  # walking his beat towards the end wall
	await wait_physics_frames(2)
	var spot := lever("CtlLasers").spot()
	assert_true(op.sees(spot), "at his post, pacing to the end wall, he sees the switch")
	me.global_position = spot + Vector3(-0.6 * (-1.0 if lvl.mirrored else 1.0), -1.3, 0)
	assert_true(op.can_spot(me), "and whoever's flicking it")


func test_not_in_alarm() -> void:
	heist.state = heist.State.ALARM
	assert_false(lever("CtlLasers").pull(id()))
