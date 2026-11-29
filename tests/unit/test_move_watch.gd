extends GutTest
## MoveWatch (#255): the host feeds each remote player's position to MoveGuard
## and refuses a teleporter's actions for a moment.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const CLIENT := 5  # a remote peer: not the host, not a tutorial bot

var heist


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist._move_watch.reset()  # drop the grace the level build just gave


func _teleport(peer: int, t: float) -> void:
	heist._move_watch.observe(peer, Vector3.ZERO, t)
	heist._move_watch.observe(peer, Vector3(10, 0, 0), t + 0.033)


func test_teleport_pauses_then_recovers() -> void:
	_teleport(CLIENT, 10.0)
	assert_true(heist._move_watch.is_paused(CLIENT, 11.0))
	assert_false(heist._move_watch.is_paused(CLIENT, 12.2))


func test_still_player_then_teleport_flags() -> void:
	var t := 10.0
	for i in 300:
		heist._move_watch.observe(CLIENT, Vector3.ZERO, t)
		t += 1.0 / 30.0
	heist._move_watch.observe(CLIENT, Vector3(10, 0, 0), t)
	assert_true(heist._move_watch.is_paused(CLIENT, t + 0.1), "standing still doesn't bank a teleport")


func test_restart_grace_covers_the_respawn() -> void:
	heist._move_watch.observe(CLIENT, Vector3(40, 0, -20), 10.0)
	heist._move_watch.grace_all(20.0)
	heist._move_watch.observe(CLIENT, Vector3(0, 0, 2), 22.5)
	assert_false(heist._move_watch.is_paused(CLIENT, 22.6), "the respawn jump arrives a round trip later")
	heist._move_watch.observe(7, Vector3(30, 0, 0), 21.0)  # someone first seen during the grace
	heist._move_watch.observe(7, Vector3(0, 0, 2), 21.5)
	assert_false(heist._move_watch.is_paused(7, 21.6))


func test_forget_and_reset() -> void:
	_teleport(CLIENT, 10.0)
	heist._move_watch.forget(CLIENT)
	assert_false(heist._move_watch.is_paused(CLIENT, 10.5), "left: a rejoin starts clean")
	_teleport(CLIENT, 10.0)
	heist.reset_state()
	assert_false(heist._move_watch.is_paused(CLIENT, 10.5), "Play again starts clean")


func test_move_ok_trusts_host_and_bots() -> void:
	var host: int = multiplayer.get_unique_id()
	var now := Time.get_ticks_msec() / 1000.0
	_teleport(host, now)
	assert_true(heist.move_ok(host), "the host is the authority")
	Network.bot_ids.append(9101)
	_teleport(9101, now)
	assert_true(heist.move_ok(9101), "tutorial bots act through the host")
	Network.bot_ids.erase(9101)
	_teleport(CLIENT, now)
	assert_false(heist.move_ok(CLIENT))
	assert_true(heist.move_ok(6), "never seen: nothing to refuse")
