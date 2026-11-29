extends GutTest
## Stealth movement (audit P1): footsteps are heard (walk 4 m, sprint 9 m),
## crouching is silent, and guards see a crouched player from 60% as far.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	var crouching := false

	func respawn(pos: Vector3) -> void:
		global_position = pos


var heist
var me: FakePlayer
var guard
var steps: Footsteps


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.start_heist()  # casing off: masked
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(14, 0, -20)
		g.waypoints.clear()
	for c in heist._cameras:
		c.process_mode = Node.PROCESS_MODE_DISABLED
	guard = heist._guards[0]
	guard.global_position = Vector3(0, 0, -3)
	guard.rotation.y = 0.0  # facing -z
	steps = heist.get_footsteps()
	steps.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_physics_frames(2)


## Move `me` from `from` by `dist` metres along x in `dt` seconds, sampling footsteps.
func _walk(from: Vector3, dist: float, dt := 0.25) -> void:
	me.global_position = from
	steps.sample(dt)
	me.global_position = from + Vector3(dist, 0, 0)
	steps.sample(dt)


func test_radius_for() -> void:
	assert_eq(Footsteps.radius_for(0.5, false), 0.0, "shuffling")
	assert_eq(Footsteps.radius_for(4.5, false), Footsteps.WALK_RADIUS)
	assert_eq(Footsteps.radius_for(7.0, false), Footsteps.SPRINT_RADIUS)
	assert_eq(Footsteps.radius_for(7.0, true), 0.0, "crouched: silent")


func test_a_guard_hears_a_sprint_behind_him() -> void:
	_walk(Vector3(-1, 0, 5), 1.75)  # 7 m/s, about 8 m behind him
	assert_true(guard.is_investigating())
	assert_eq(steps.noise_of(me.name.to_int()), Footsteps.SPRINT_RADIUS)


func test_walking_is_heard_only_close() -> void:
	_walk(Vector3(-1, 0, 5), 1.1)  # 4.4 m/s, 8 m away
	assert_false(guard.is_investigating(), "too far for a walk")
	_walk(Vector3(-1, 0, 0), 1.1)  # about 3 m away
	assert_true(guard.is_investigating())


func test_crouching_is_silent_even_close() -> void:
	me.crouching = true
	_walk(Vector3(-0.5, 0, -1), 0.5)  # 2 m/s, 2 m behind him
	assert_false(guard.is_investigating())
	assert_eq(steps.noise_of(me.name.to_int()), 0.0)


func test_teleports_and_customers_make_no_noise() -> void:
	_walk(Vector3(-1, 0, 0), 5.0)  # 5 m in a sample: a teleport
	assert_false(guard.is_investigating(), "teleport")
	heist.unmasked_ids.append(me.name.to_int())
	_walk(Vector3(-1, 0, 0), 1.75)
	assert_false(guard.is_investigating(), "an unmasked customer")


func test_no_footstep_noise_after_the_alarm() -> void:
	heist.raise_alarm("test")
	_walk(Vector3(-1, 0, 0), 1.75)
	assert_false(guard.is_investigating())


func test_guards_see_a_crouched_player_from_less_far() -> void:
	guard.global_position = Vector3(5, 0, -1)  # east of the counter: a clear view down the hall
	me.global_position = Vector3(5, 0, -9)  # 8 m straight ahead
	assert_eq(guard._visible_player(heist.get_free_players()), me, "standing: seen at 8 m")
	me.crouching = true
	assert_null(guard._visible_player(heist.get_free_players()), "crouched: not at 8 m")
	me.global_position = Vector3(5, 0, -5)  # 4 m
	assert_eq(guard._visible_player(heist.get_free_players()), me, "crouched: still seen up close")
