extends GutTest
## Session rules (#63): who spectates, promotion at staging, the deal count, and
## the host-leave messages.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const SessionScript := preload("res://scripts/gameplay/session.gd")

var heist
var session


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.reset_state()
	session = SessionScript.new()
	session.heist = heist
	add_child_autofree(session)


func after_each() -> void:
	Network.leave_game()


func test_joins_as_spectator_per_state() -> void:
	assert_false(Session.joins_as_spectator(HeistScript.State.STAGING))
	assert_true(Session.joins_as_spectator(HeistScript.State.CASING))
	assert_true(Session.joins_as_spectator(HeistScript.State.ALARM))
	assert_false(Session.joins_as_spectator(HeistScript.State.ESCAPED), "results screen: join as a player")
	assert_false(Session.joins_as_spectator(HeistScript.State.FAILED), "results screen: join as a player")


func test_staging_joiner_is_a_player() -> void:
	assert_false(session.admit(1002))
	assert_false(session.is_spectator(1002))


func test_mid_heist_joiner_spectates() -> void:
	heist.start_heist()
	assert_true(session.admit(1002), "admit says: don't spawn a body")
	assert_true(session.is_spectator(1002))


func test_spectators_promoted_at_staging() -> void:
	heist.start_heist()
	session.admit(1002)
	session.admit(1003)
	var promoted: PackedInt32Array = session.take_spectators()
	assert_eq(promoted, PackedInt32Array([1002, 1003]))
	assert_false(session.is_spectator(1002), "they're players now")
	assert_eq(session.spectators.size(), 0)


func test_leaving_spectator_is_forgotten() -> void:
	heist.start_heist()
	session.admit(1002)
	session.remove(1002)
	assert_false(session.is_spectator(1002))


func test_spectators_excluded_from_deal_count() -> void:
	# 2 players + 1 spectator: the deal is the 2 players; the spectator is never the saboteur.
	var all_ids: Array[int] = [1, 1002, 1003]
	var ids := Roles.deal_ids(all_ids, PackedInt32Array([1003]))
	assert_eq(ids, [1, 1002] as Array[int])
	for s in 50:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		assert_ne(Roles.deal_with(ids, Roles.NOT_FORCED, rng).saboteur, 1003)


func test_join_on_heist_start_tick_is_one_or_the_other() -> void:
	# Joined while still STAGING: a player, in the deal. Joined after the start: a spectator, not in it.
	assert_false(session.admit(1002))
	heist.start_heist()
	assert_true(session.admit(1003))
	var all_ids: Array[int] = [1, 1002, 1003]
	var ids := Roles.deal_ids(all_ids, session.spectators)
	assert_true(1002 in ids, "the staging joiner is dealt in")
	assert_false(1003 in ids, "the spectator isn't")
	assert_false(session.is_spectator(1002), "never both")


func test_host_end_messages() -> void:
	assert_eq(Network.host_end_message("bye"), "The host ended the game.")
	assert_eq(Network.host_end_message("timeout"), "Lost connection to the host.")
	assert_eq(Network.host_end_message(""), "")


func test_server_disconnect_sets_reason_bye_and_ends_session() -> void:
	assert_eq(Network.host_game(PortForTests.get_port()), OK)
	watch_signals(Network)
	Network._on_server_disconnected()
	assert_eq(Network.host_end_reason, "bye")
	assert_signal_emitted(Network, "session_ended")
	assert_false(Network.is_online())


func test_new_session_clears_the_old_reason() -> void:
	Network.host_end_reason = "timeout"
	assert_eq(Network.host_game(PortForTests.get_port()), OK)
	assert_eq(Network.host_end_reason, "")


func test_parse_start_heist_in() -> void:
	var a := Network.parse_dev_args(PackedStringArray(["--start-heist-in=4"]))
	assert_eq(a.start_heist_in, 4.0)
	assert_eq(Network.parse_dev_args(PackedStringArray()).start_heist_in, 0.0)


func test_spectator_camera_cycles_players_in_id_order() -> void:
	var ids: Array[int] = [1003, 1, 1002]
	assert_eq(SpectatorCamera.next_target(ids, 0), 1)
	assert_eq(SpectatorCamera.next_target(ids, 1), 1002)
	assert_eq(SpectatorCamera.next_target(ids, 1003), 1, "wraps around")
	var none: Array[int] = []
	assert_eq(SpectatorCamera.next_target(none, 1), 0)
