extends GutTest
## Bodies (#185): a guard who sees someone out cold or tied gets suspicious,
## then raises the alarm; a civilian who sees one runs for help. Out of sight
## is fine, and nobody cares once the alarm is on.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var guard: Node3D
var other: Node3D
var civ: Civilian


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	var me := FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	me.global_position = Vector3(20, 0, 20)  # out of everyone's way
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(14, 0, -20)
		g.rotation.y = PI  # facing +z, away from the test spot
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.global_position = Vector3(14, 0, -18)
	guard = heist._guards[0]
	other = heist._guards[1]
	civ = heist.get_civilians()[0]
	guard.global_position = Vector3(-5, 0, -3)
	guard.rotation.y = 0.0  # facing -z
	guard.waypoints.clear()  # stands still
	await wait_physics_frames(2)


func _patrol(seconds: float) -> void:
	var none: Array[Node3D] = []
	var t := 0.0
	while t < seconds:
		guard._patrol(0.1, none)
		t += 0.1


func test_guard_who_sees_a_downed_guard_raises_the_alarm() -> void:
	other.global_position = guard.global_position + Vector3(0, 0, -4)
	other.knock_out(45.0)
	_patrol(0.2)
	assert_gt(guard.suspicion, 0.0, "getting suspicious")
	assert_false(heist.is_alarm())
	_patrol(1.0)
	assert_true(heist.is_alarm())
	assert_eq(heist.alarm_reason, guard.BODY_ALARM_TEXT)


func test_tied_civilian_counts_too() -> void:
	civ.global_position = guard.global_position + Vector3(0, 0, -4)
	civ.cstate = Civilian.CState.TIED
	_patrol(1.2)
	assert_true(heist.is_alarm())


func test_out_of_sight_is_fine() -> void:
	other.global_position = guard.global_position + Vector3(0, 0, 4)  # behind him
	other.knock_out(45.0)
	_patrol(2.0)
	assert_false(heist.is_alarm())
	assert_eq(guard.suspicion, 0.0)


func test_awake_people_arent_bodies() -> void:
	assert_eq(heist.get_bodies(), [])
	civ.knock_out(45.0)
	other.set_tied(true)
	assert_eq(heist.get_bodies().size(), 2)


func test_a_guard_doesnt_count_himself() -> void:
	guard.knock_out(45.0)
	assert_null(guard._visible_body())


func test_civilian_who_sees_a_body_runs_for_help() -> void:
	other.global_position = Vector3(-5, 0, -7)
	other.knock_out(45.0)
	civ.global_position = Vector3(-5, 0, -3)
	civ.rotation.y = 0.0  # facing -z, at the body
	assert_true(civ._sees_body())
	civ._body_seen = true
	for i in 30:
		if civ.cstate == Civilian.CState.RUN:
			break
		civ._think(0.1, 0)
	assert_eq(civ.cstate, Civilian.CState.RUN)


func test_civilian_ignores_bodies_in_the_alarm() -> void:
	other.global_position = Vector3(-5, 0, -7)
	other.knock_out(45.0)
	civ.global_position = Vector3(-5, 0, -3)
	civ.rotation.y = 0.0
	heist.raise_alarm("test")
	assert_false(civ._sees_body())
