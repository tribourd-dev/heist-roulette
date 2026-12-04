extends "res://tests/unit/gb_room_case.gd"
## PLN (#495, vault-routes spec section 3b): the breaker. Its numbers; cameras
## and the cart hatch laser dark 60 s; emergency lighting (the ambient light at
## 40%) on every peer from the synced window, back after; GuardWing checks.

const Pln := preload("res://scripts/levels/grand_bank/roles/pln_breaker.gd")

var we: WorldEnvironment


func before_all() -> void:
	super.before_all()
	we = WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = Environment.new()
	add_child(we)


func after_all() -> void:
	we.free()
	await super.after_all()


func before_each() -> void:
	super.before_each()
	we.environment.ambient_light_energy = 1.0


func after_each() -> void:
	for c in lvl.cameras:
		c.jammed_left = 0.0
	(lvl.get_node("CartHatchLaser") as BlinkingLaser).off_left = 0.0


func test_numbers() -> void:
	var l := lever("PlnBreaker")
	assert_eq(l.lever_id, "pln_breaker")
	assert_numbers(l, 3.0, 60.0, 0.0, 1, 10.0, "GuardWing")
	assert_eq(l.get_interaction("pln_breaker", id()), {"prompt": "Trip the breaker", "time": 3.0})


func test_blackout() -> void:
	lever("PlnBreaker").pull(id())
	for c in lvl.cameras:
		assert_eq(c.jammed_left, 60.0, "%s dark 60 s" % c.name)
	var laser: BlinkingLaser = lvl.get_node("CartHatchLaser")
	assert_eq(laser.off_left, 60.0)
	assert_false(laser.lit())


func test_emergency_light() -> void:
	var l := lever("PlnBreaker") as GBLever
	l.call("_process", 0.016)
	assert_eq(we.environment.ambient_light_energy, 1.0, "power on: as Lighting set it")
	l.active_until = lvl.clock.elapsed + 60.0  # as a client gets it, synced
	l.call("_process", 0.016)
	assert_almost_eq(we.environment.ambient_light_energy, 0.4, 0.001, "emergency lighting")
	l.call("_process", 0.016)
	assert_almost_eq(we.environment.ambient_light_energy, 0.4, 0.001, "not dimmed again each frame")
	we.environment.ambient_light_energy = 0.9  # Lighting's next frame
	l.call("_process", 0.016)
	assert_almost_eq(we.environment.ambient_light_energy, 0.36, 0.001, "40% of whatever Lighting sets")
	l.active_until = lvl.clock.elapsed - 1.0
	l.call("_process", 0.016)
	assert_almost_eq(we.environment.ambient_light_energy, 0.9, 0.001, "power back")


func test_wing_resets_it() -> void:
	var l := lever("PlnBreaker")
	l.pull(id())
	var wing := person("GuardWing")
	wing._investigate_point = null
	at(l, 60.0)
	assert_true(wing.is_investigating(), "GuardWing climbs up to reset it")


func test_reset_restores_light() -> void:
	var l := lever("PlnBreaker") as GBLever
	l.pull(id())
	l.call("_process", 0.016)
	assert_almost_eq(we.environment.ambient_light_energy, 0.4, 0.001)
	heist.reset_state()
	assert_almost_eq(we.environment.ambient_light_energy, 1.0, 0.001, "Play again: the lights are back")
	assert_eq(l.used, 0)
