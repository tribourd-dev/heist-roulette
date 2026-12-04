extends "res://tests/unit/gb_room_case.gd"
## SRV (#493, vault-routes spec section 3b): reboot the camera server. Its
## numbers; the click is heard in the control room, not at the server; every
## camera down 45 s; the operator checks the server room afterwards.

const Srv := preload("res://scripts/levels/grand_bank/roles/srv_reboot.gd")


func after_each() -> void:
	for c in lvl.cameras:
		c.jammed_left = 0.0


func test_numbers() -> void:
	var l := lever("SrvReboot")
	assert_eq(l.lever_id, "srv_reboot")
	assert_numbers(l, 5.0, 45.0, 0.0, 1, 0.0, "GuardOperator")
	assert_eq(l.get_interaction("srv_reboot", id()), {"prompt": "Reboot the camera server", "time": 5.0})


func test_noise_in_the_control_room() -> void:
	var noises := []
	var on_noise := func(at_p: Vector3, r: float, _w: bool) -> void: noises.append([at_p, r])
	heist.noise_made.connect(on_noise)
	lever("SrvReboot").pull(id())
	heist.noise_made.disconnect(on_noise)
	assert_eq(noises.size(), 1, "one click")
	assert_eq(noises[0][1], 6.0, "6 m")
	assert_lt(noises[0][0].distance_to(lvl.to_global(lvl._m(Srv.CLICK_AT))), 0.01, "in the control room")
	assert_gt(noises[0][0].distance_to(lever("SrvReboot").spot()), 20.0, "not at the server")


func test_cameras_down() -> void:
	lever("SrvReboot").pull(id())
	for c in lvl.cameras:
		assert_eq(c.jammed_left, 45.0, "%s dark 45 s" % c.name)
	assert_eq(lever("SrvReboot").used, 1)
	at(lever("SrvReboot"), 100.0)
	assert_false(lever("SrvReboot").pull(id()), "once a heist")


func test_operator_checks() -> void:
	var l := lever("SrvReboot")
	l.pull(id())
	var op := person("GuardOperator")
	op._investigate_point = null  # the click upstairs: that look is over
	at(l, 44.9)
	assert_false(op.is_investigating())
	at(l, 45.0)
	assert_true(op.is_investigating(), "the operator comes down to look")
	assert_lt(Vector2(op._investigate_point.x - l.spot().x, op._investigate_point.z - l.spot().z).length(), 2.0, "at the server")


func test_not_in_alarm() -> void:
	heist.state = heist.State.ALARM
	assert_false(lever("SrvReboot").pull(id()))
	for c in lvl.cameras:
		assert_false(c.is_jammed())
