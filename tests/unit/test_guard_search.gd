extends GutTest
## Guard search and call-outs (#224, audit P2): a guard that loses sight of
## someone searches where it last saw them; halfway to the alarm it calls the
## guards within 15 m over to look.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var guard: Node3D
var other: Node3D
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
		g.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE  # still in physics, so it can walk when stepped by hand
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(14, 0, -20)
		g.rotation.y = PI
		g.waypoints.clear()
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.global_position = Vector3(14, 0, -18)
	guard = heist._guards[0]
	other = heist._guards[1]
	guard.global_position = Vector3(-5, 0, -3)
	guard.rotation.y = 0.0  # facing -z
	await wait_physics_frames(2)


## Patrol `seconds` with `me` in view (5 m ahead), then one step with nobody in view.
func _see_then_lose(seconds: float) -> Vector3:
	me.global_position = guard.global_position + Vector3(0, 0, -5)
	var seen_at: Vector3 = me.global_position
	var players: Array[Node3D] = [me]
	var t := 0.0
	while t < seconds - 0.001:
		guard._patrol(0.1, players)
		t += 0.1
	me.global_position = Vector3(20, 0, 20)  # gone
	var none: Array[Node3D] = []
	guard._patrol(0.1, none)
	return seen_at


func test_losing_sight_searches_the_last_seen_spot() -> void:
	var seen_at := _see_then_lose(0.8)
	assert_false(heist.is_alarm())
	assert_true(guard.is_investigating(), "searching")
	assert_almost_eq((guard._investigate_point as Vector3).distance_to(seen_at), 0.0, 0.6, "where it last saw you (on the floor)")
	assert_eq(guard._investigate_left, guard.SEARCH_TIME)
	assert_true(guard.searching, "synced, so every peer shows the tell")


func test_search_ends_and_the_patrol_resumes() -> void:
	var seen_at := _see_then_lose(0.8)
	guard.global_position = seen_at  # arrived
	var t := 0.0
	while t < guard.SEARCH_TIME + 0.2 and guard.is_investigating():
		guard._step_investigate(0.1)
		t += 0.1
	assert_false(guard.is_investigating(), "back to the route after SEARCH_TIME")
	assert_almost_eq(t, guard.SEARCH_TIME, 0.15, "searched for SEARCH_TIME")


func test_no_search_without_suspicion() -> void:
	guard._last_seen = guard.global_position + Vector3(0, 0, -5)
	guard.suspicion = 0.0
	var none: Array[Node3D] = []
	guard._patrol(0.1, none)
	assert_false(guard.is_investigating())


func test_halfway_suspicious_calls_guards_within_15m() -> void:
	other.global_position = guard.global_position + Vector3(10, 0, 0)
	var players: Array[Node3D] = [me]
	me.global_position = guard.global_position + Vector3(0, 0, -5)
	guard._patrol(0.1, players)
	assert_false(other.is_investigating(), "not yet: suspicion below CALL_AT")
	while guard.suspicion < guard.CALL_AT:
		guard._patrol(0.1, players)
	assert_false(heist.is_alarm())
	assert_true(other.is_investigating(), "called over")
	assert_almost_eq((other._investigate_point as Vector3).distance_to(me.global_position), 0.0, 0.6, "to where you are")


func test_guards_further_than_15m_arent_called() -> void:
	other.global_position = guard.global_position + Vector3(16, 0, 0)
	assert_eq(guard.call_nearby(Vector3.ZERO), 0)
	assert_false(other.is_investigating())


func test_out_cold_guards_arent_called() -> void:
	other.global_position = guard.global_position + Vector3(5, 0, 0)
	other.knock_out(30.0)
	assert_eq(guard.call_nearby(Vector3.ZERO), 0)


func test_calls_once_per_sighting() -> void:
	other.global_position = guard.global_position + Vector3(10, 0, 0)
	var players: Array[Node3D] = [me]
	me.global_position = guard.global_position + Vector3(0, 0, -5)
	while guard.suspicion < guard.CALL_AT:
		guard._patrol(0.1, players)
	other._investigate_point = null  # it went and looked
	guard._patrol(0.1, players)
	assert_false(other.is_investigating(), "no second call while it keeps watching")


func test_rail_guards_neither_search_nor_call() -> void:
	guard.on_rail = true
	other.global_position = guard.global_position + Vector3(10, 0, 0)
	_see_then_lose(2.5)
	assert_false(guard.is_investigating(), "stays on its rail")
	assert_false(other.is_investigating(), "doesn't radio anyone")


func test_no_search_during_the_alarm() -> void:
	heist.raise_alarm("test")
	guard.search(Vector3(1, 0, 1))
	assert_false(guard.is_investigating())


func test_a_glimpse_isnt_worth_a_search() -> void:
	_see_then_lose(0.1)  # about 0.12 suspicion
	assert_lt(guard.suspicion, guard.SEARCH_MIN)
	assert_false(guard.is_investigating())


func test_losing_and_reseeing_you_doesnt_call_again() -> void:
	other.global_position = guard.global_position + Vector3(10, 0, 0)
	var players: Array[Node3D] = [me]
	var none: Array[Node3D] = []
	me.global_position = guard.global_position + Vector3(0, 0, -5)
	while guard.suspicion < guard.CALL_AT:
		guard._patrol(0.1, players)
	assert_true(other.is_investigating())
	other._investigate_point = null  # it went and looked
	guard._patrol(0.1, none)  # ducked out of view...
	me.global_position = guard.global_position + Vector3(1, 0, -5)
	guard._patrol(0.1, players)  # ...and back
	assert_false(other.is_investigating(), "one call per scare, not per glimpse")


func test_calling_doesnt_pull_a_guard_off_its_own_search() -> void:
	other.global_position = guard.global_position + Vector3(8, 0, 0)
	var own_lead := other.global_position + Vector3(3, 0, 0)
	other.search(own_lead)
	assert_eq(guard.call_nearby(guard.global_position + Vector3(0, 0, -5)), 0)
	assert_true(other.searching)
	assert_almost_eq((other._investigate_point as Vector3).distance_to(own_lead), 0.0, 0.6, "still on its own lead")


func test_an_unreachable_spot_cant_strand_a_guard() -> void:
	guard.search(guard.global_position + Vector3(0, 0, -5))
	guard._walk_left = 0.0  # as if it had walked for WALK_GIVE_UP without getting there
	var t := 0.0
	while guard.is_investigating() and t < guard.SEARCH_TIME + 1.0:
		guard._step_investigate(0.1)
		t += 0.1
	assert_false(guard.is_investigating(), "looked around where it was, then went back to its route")
	assert_false(guard.searching)


func test_the_alarm_turns_a_search_into_a_chase() -> void:
	guard.search(guard.global_position + Vector3(0, 0, -5))
	heist.raise_alarm("test")
	guard._physics_process(0.1)
	assert_false(guard.searching)
	assert_eq(guard.activity(), "chasing")


func test_knocked_out_forgets_the_search() -> void:
	guard.search(guard.global_position + Vector3(0, 0, -5))
	guard.knock_out(10.0)
	assert_false(guard.searching)
	assert_false(guard.is_investigating())
