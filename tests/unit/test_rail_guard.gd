extends GutTest
## The tutorial's rail guard (#152): spots you like a real guard but slower,
## never leaves its rail to chase or check out noises, and never catches anyone.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var guard: Node3D
var me: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	me.global_position = Vector3(20, 0, 20)
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(14, 0, -20)
		g.rotation.y = PI
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.global_position = Vector3(14, 0, -18)
	guard = heist._guards[0]
	guard.global_position = Vector3(-5, 0, -3)
	guard.rotation.y = 0.0  # facing -z
	guard.waypoints.clear()
	await wait_physics_frames(2)


## Seconds of patrolling with `me` `dist` m in front of the guard; true if it raised the alarm.
func _spotted_within(seconds: float, dist := 5.0) -> bool:
	me.global_position = guard.global_position + Vector3(0, 0, -dist)
	var players: Array[Node3D] = [me]
	var t := 0.0
	while t < seconds - 0.001 and not heist.is_alarm():
		guard._patrol(0.1, players)
		t += 0.1
	return heist.is_alarm()


func test_a_real_guard_spots_you_fast() -> void:
	assert_false(_spotted_within(2.0), "a normal guard notices, then warns: no alarm in the first 2 s (playtest)")
	# Normal notices at 0.75x since #874: 4 s becomes about 5.3 s.
	assert_true(_spotted_within(4.0 / float(Difficulty.value("normal", "detect"))), "control: stay in view and a normal guard raises it")


func test_a_rail_guard_gives_you_time() -> void:
	guard.on_rail = true
	assert_false(_spotted_within(2.0), "two seconds in view isn't enough")
	assert_gt(guard.suspicion, 0.3, "but it's clearly suspicious (the ?)")
	assert_true(_spotted_within(10.0), "stay in view (12 s in all) and it still raises the alarm")


func test_a_rail_guard_is_as_slow_up_close() -> void:
	guard.on_rail = true
	assert_false(_spotted_within(3.0, 1.5), "even right next to it")
	assert_almost_eq(guard.suspicion, 3.0 * guard.RAIL_RATE, 0.05)


func test_a_rail_guard_never_catches_or_chases() -> void:
	guard.on_rail = true
	heist.raise_alarm("test")
	me.global_position = guard.global_position + Vector3(0, 0, -0.5)  # well within CATCH_RANGE
	var start: Vector3 = guard.global_position
	for i in 20:
		guard._physics_process(0.1)
	assert_eq(heist.cuffed_ids.size(), 0, "nobody caught")
	assert_almost_eq(guard.global_position.distance_to(start), 0.0, 0.01, "stays on its rail")
	assert_true(guard.alerted, "still shows the alarm (!)")


func test_a_real_guard_catches_you_in_reach() -> void:
	heist.raise_alarm("test")
	me.global_position = guard.global_position + Vector3(0, 0, -0.5)
	guard._physics_process(0.1)
	# Guards grab first, then cuff over a few seconds (GuardCatch, #330).
	assert_true(heist.get_guard_catch().is_nabbed(me.name.to_int()), "control: a normal guard grabs")
	for i in 40:
		heist.get_guard_catch().step(0.1)
	assert_eq(heist.cuffed_ids.size(), 1, "control: a normal guard cuffs")


func test_a_rail_guard_ignores_noises() -> void:
	guard.on_rail = true
	guard.investigate(guard.global_position + Vector3(3, 0, 0))
	assert_false(guard.is_investigating())


func test_the_training_guard_is_on_a_rail() -> void:
	var lvl: Level = Levels.create("training")
	lvl.heist = heist
	add_child_autofree(lvl)
	lvl.build()
	assert_eq(lvl.guards.size(), 1)
	assert_true(lvl.guards[0].on_rail)
