extends GutTest
## Playtest 2026-11-29: guards and cameras used to raise the alarm the instant
## they spotted you. Now they notice over a second or two, then WARN; the alarm
## only goes off if you stay in sight for CONFIRM_TIME more. Break line of sight
## during the warning and there's no alarm (a guard searches instead).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const GuardScript := preload("res://scripts/gameplay/guard.gd")
const CameraScript := preload("res://scripts/gameplay/security_camera.gd")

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


func _patrol(seconds: float, seen := true) -> void:
	var players: Array[Node3D] = []
	if seen:
		players.append(me)
	var t := 0.0
	while t < seconds - 0.001 and not heist.is_alarm():
		guard._patrol(0.1, players)
		t += 0.1


func test_noticing_takes_a_moment() -> void:
	assert_almost_eq(1.0 / GuardScript.NOTICE_CLOSE, 1.1, 0.05, "about a second up close")
	assert_almost_eq(1.0 / GuardScript.NOTICE_FAR, 2.2, 0.05, "about two seconds farther off")
	me.global_position = guard.global_position + Vector3(0, 0, -3)  # close
	_patrol(0.6)
	assert_between(guard.suspicion, 0.3, 0.99, "the ? fills, no instant alarm")
	assert_false(heist.is_alarm())


## Normal's sight speed (#874 made it slower than 1.0): times below are scaled by it.
func _slow() -> float:
	return 1.0 / float(Difficulty.value("normal", "detect"))


func test_a_full_meter_warns_first_then_alarms() -> void:
	me.global_position = guard.global_position + Vector3(0, 0, -3)
	_patrol(1.3 * _slow())
	assert_eq(guard.suspicion, 1.0)
	assert_gt(guard.warning, 0.0, "he warns")
	assert_false(heist.is_alarm(), "not yet")
	var bubble := guard.get_node_or_null("SpeechBubble") as Label3D
	assert_not_null(bubble, "he shouts it (over his head, in the captions)")
	_patrol(GuardScript.CONFIRM_TIME * _slow() + 0.2)
	assert_true(heist.is_alarm(), "you stayed in sight: the alarm")


func test_breaking_line_of_sight_during_the_warning_avoids_the_alarm() -> void:
	me.global_position = guard.global_position + Vector3(0, 0, -3)
	_patrol(1.5)
	assert_gt(guard.warning, 0.0)
	guard.process_mode = Node.PROCESS_MODE_INHERIT  # he'll walk to search: back in the physics world
	await wait_physics_frames(2)
	_patrol(5.0, false)  # ducked out of sight
	assert_false(heist.is_alarm(), "no alarm")
	assert_eq(guard.warning, 0.0, "the warning faded")
	assert_true(guard.is_investigating(), "he comes looking instead")


func test_confirm_rate() -> void:
	assert_almost_eq(GuardScript.confirm_rate(1.0, false), 1.0 / GuardScript.CONFIRM_TIME, 0.0001)
	assert_gt(GuardScript.confirm_rate(1.35, false), GuardScript.confirm_rate(1.0, false), "Hard is quicker")
	assert_lt(GuardScript.confirm_rate(1.0, true), GuardScript.confirm_rate(1.0, false), "a rail guard is slower")


func test_cameras_warn_too() -> void:
	var cam: Node3D = heist.level.cameras[0]
	cam.process_mode = Node.PROCESS_MODE_DISABLED
	heist.cameras_on = true
	# Stand where it's looking: in its cone.
	_stand_in_front_of(cam)
	assert_ne(cam._seen_player(), 0, "the test stands in the camera's view")
	var t := 0.0
	while t < 1.8 * _slow():
		cam._physics_process(0.1)
		_stand_in_front_of(cam)  # it sweeps: keep in its cone
		t += 0.1
	assert_false(heist.is_alarm(), "a camera warns first")
	assert_gt(cam.warning, 0.0, "red light, a beep")
	while t < (1.8 + CameraScript.CONFIRM_TIME) * _slow() + 0.5 and not heist.is_alarm():
		cam._physics_process(0.1)
		_stand_in_front_of(cam)
		t += 0.1
	assert_true(heist.is_alarm(), "stay in view: the alarm")


func _stand_in_front_of(cam: Node3D) -> void:
	var fwd := -cam.global_basis.z
	var flat := Vector3(fwd.x, 0, fwd.z).normalized()
	me.global_position = Vector3(cam.global_position.x, 0, cam.global_position.z) + flat * 5.0


func test_he_shouts_once_per_sighting() -> void:
	me.global_position = guard.global_position + Vector3(0, 0, -3)
	var shouts := [0]
	heist.heist_event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "guard_warning":
			shouts[0] += 1)
	guard.process_mode = Node.PROCESS_MODE_INHERIT  # out of sight he walks to search: in the physics world
	await wait_physics_frames(2)
	_patrol(1.3)
	# Flicker at the edge of view: in, out, in, out...
	for i in 20:
		guard._patrol(0.05, [] as Array[Node3D])
		guard._patrol(0.05, [me] as Array[Node3D])
	assert_eq(shouts[0], 1, "one shout, not one a frame")


func test_peeking_doesnt_beat_the_warning() -> void:
	assert_eq(GuardScript.warning_after_unseen(0.6, 1.0, 1.0), 0.6, "still on edge: it holds")
	assert_lt(GuardScript.warning_after_unseen(0.6, 0.2, 1.0), 0.6, "calmed down: it fades")


func test_bodies_have_their_own_clock() -> void:
	assert_almost_eq(GuardScript.body_time(1.0, false), GuardScript.BODY_TIME, 0.0001)
	assert_gt(GuardScript.body_time(1.0, true), GuardScript.body_time(1.0, false), "rail guards are slower")


func test_resets_clear_the_warning() -> void:
	me.global_position = guard.global_position + Vector3(0, 0, -3)
	_patrol(1.5)
	assert_gt(guard.warning, 0.0)
	guard.knock_out(3.0)
	assert_eq(guard.warning, 0.0, "knocked out")
	_patrol(0.1)
	guard.reset()
	assert_eq(guard.warning, 0.0, "reset")
	heist.raise_alarm("test")
	guard.warning = 0.7
	heist.cancel_alarm()
	assert_eq(guard.warning, 0.0, "a cancelled alarm leaves no warning behind")


func test_a_warning_guard_cant_be_held_up() -> void:
	var w = heist.get_node_or_null("Weapons")
	if w == null:
		for n in heist.get_children():
			if n.has_method("_can_hold_up"):
				w = n
	assert_not_null(w)
	assert_true(w._can_hold_up(guard), "a calm guard can be")
	guard.warning = 0.3
	assert_false(w._can_hold_up(guard), "one who's warning you is ready for it")


func test_stale_acks_are_ignored() -> void:
	assert_eq(HeistScript.build_key("bank", 7, "normal"), "bank/7/normal")
	assert_ne(HeistScript.build_key("bank", 7, "normal"), HeistScript.build_key("bank", 8, "normal"), "a new layout")
	assert_ne(HeistScript.build_key("bank", 7, "normal"), HeistScript.build_key("bank", 7, "hard"), "a new tier")
	assert_eq(heist._current_build(), HeistScript.build_key(heist.level_id, heist.layout_seed, heist.difficulty))
