extends GutTest
## The teller (#46): grab -> alarm -> escort -> 20 s at the vault -> vault open.
## Drives the real bank level with stand-in player nodes, calling the teller's
## host-side methods directly (no RPCs needed in a test).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")
const VAULT_SPOT := Vector3(8, 0, -12.2)  # just in front of the vault door (8, -14)

var heist
var teller
var players: Node3D
var events: Array = []


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	players = Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	heist.reset_state()
	heist.start_heist()
	teller = heist.get_teller()
	# The customers wander in real time and can walk into her path: hold them still.
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	events = []
	heist.heist_event.connect(func(kind: String, data: Dictionary) -> void: events.append([kind, data]))


func _player(id: int, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = str(id)
	players.add_child(p)
	p.global_position = pos
	return p


func _step(seconds: float, dt := 0.1) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		teller._host_step(dt)
		t += dt


func _next_to_teller(id: int) -> Node3D:
	return _player(id, teller.global_position + Vector3(1.0, 0, 0))


func _events_of(kind: String) -> Array:
	return events.filter(func(e: Array) -> bool: return e[0] == kind)


func _grab(id: int) -> void:
	teller._start(id, "grab")
	_step(Teller.GRAB_TIME + 0.1)


func test_teller_exists_behind_the_counter() -> void:
	assert_not_null(teller)
	assert_eq(teller.escorted_by, 0)
	assert_lt(teller.global_position.z, -6.9, "behind (north of) the hall counter")


func test_no_grab_prompt_in_staging() -> void:
	heist.reset_state()
	assert_eq(teller.get_interaction("teller", 1), {})


func test_grab_prompt_once_heist_runs() -> void:
	var info: Dictionary = teller.get_interaction("teller", 1)
	assert_eq(info.get("hold_action"), "grab")
	assert_eq(info.get("time"), Teller.GRAB_TIME)
	assert_eq(teller.get_interaction("vault", 1), {}, "only the teller target")


func test_grab_needs_range_and_hold_time() -> void:
	_player(1, teller.global_position + Vector3(5, 0, 0))
	teller._start(1, "grab")
	_step(1.0)
	assert_eq(teller.escorted_by, 0, "too far away to grab")
	players.get_node("1").global_position = teller.global_position + Vector3(1, 0, 0)
	teller._start(1, "grab")
	_step(Teller.GRAB_TIME - 0.2)
	assert_eq(teller.escorted_by, 0, "not held long enough yet")
	_step(0.3)
	assert_eq(teller.escorted_by, 1)


func test_grab_trips_alarm_once_with_attribution() -> void:
	_next_to_teller(1)
	_next_to_teller(1002)
	_grab(1)
	assert_eq(heist.state, HeistScript.State.ALARM)
	assert_eq(heist.alarm_reason, "The teller hit the panic button!", "anonymous on screen")
	assert_eq(_events_of("alarm_raised"), [["alarm_raised", {"by": 1}]], "credited to the grabber")
	assert_eq(_events_of("teller_grabbed"), [["teller_grabbed", {"by": 1}]])
	teller._end(1)
	_step(0.2)
	_grab(1002)
	assert_eq(teller.escorted_by, 1002, "anyone can grab her again")
	assert_eq(_events_of("alarm_raised").size(), 1, "later grabs don't re-trip the alarm")
	assert_eq(_events_of("teller_grabbed").size(), 1, "teller_grabbed is for the first grab only")


func test_first_grab_after_another_alarm_still_reports_teller_grabbed() -> void:
	# A guard already raised the alarm: no second alarm, but the first grab still counts.
	heist.raise_alarm("A guard spotted the crew!")
	events.clear()
	_next_to_teller(1)
	_grab(1)
	assert_eq(_events_of("alarm_raised").size(), 0)
	assert_eq(_events_of("teller_grabbed"), [["teller_grabbed", {"by": 1}]])


func test_teller_is_not_offered_to_others_while_escorted() -> void:
	_next_to_teller(1)
	_grab(1)
	assert_eq(teller.get_interaction("teller", 1002), {})


func test_teller_follows_escort() -> void:
	var escort := _next_to_teller(1)
	_grab(1)
	var start: Vector3 = teller.global_position
	escort.global_position = start + Vector3(3.0, 0, 0)  # walk 3 m along the counter
	_step(2.0)
	var gap := Vector2(teller.global_position.x, teller.global_position.z).distance_to(
		Vector2(escort.global_position.x, escort.global_position.z))
	assert_gt(teller.global_position.x, start.x + 1.0, "she moved toward the escort")
	assert_almost_eq(gap, Teller.FOLLOW_DISTANCE, 0.4, "and stays about 1.2 m behind")


func test_escort_walking_away_frees_teller() -> void:
	var escort := _next_to_teller(1)
	_grab(1)
	escort.global_position = teller.global_position + Vector3(Teller.BREAK_RANGE + 2.0, 0, 0)
	_step(0.1)
	assert_eq(teller.escorted_by, 0)


func test_opening_needs_both_near_the_vault_for_20s() -> void:
	var escort := _next_to_teller(1)
	_grab(1)
	# Away from the vault: nothing happens.
	_step(3.0)
	assert_eq(teller.opening, 0.0, "not near the vault")
	# Both at the vault.
	teller.global_position = VAULT_SPOT
	escort.global_position = VAULT_SPOT + Vector3(0.8, 0, 0)
	_step(Teller.OPEN_TIME - 0.5)
	assert_false(heist.vault_open, "not yet: 19.5 s")
	assert_almost_eq(teller.opening, (Teller.OPEN_TIME - 0.5) / Teller.OPEN_TIME, 0.02)
	_step(1.0)
	assert_true(heist.vault_open, "open after 20 s")
	assert_eq(_events_of("vault_opened_by_teller"), [["vault_opened_by_teller", {"by": 1}]])


func test_leaving_the_vault_resets_opening() -> void:
	var escort := _next_to_teller(1)
	_grab(1)
	teller.global_position = VAULT_SPOT
	escort.global_position = VAULT_SPOT + Vector3(0.8, 0, 0)
	_step(10.0)
	escort.global_position = VAULT_SPOT + Vector3(-3.5, 0, 2.0)  # escort steps away from the door
	_step(0.1)
	assert_eq(teller.opening, 0.0)


func test_release_stops_and_resets() -> void:
	var escort := _next_to_teller(1)
	_grab(1)
	teller.global_position = VAULT_SPOT
	escort.global_position = VAULT_SPOT + Vector3(0.8, 0, 0)
	_step(10.0)
	teller._end(1)
	_step(0.1)
	assert_eq(teller.escorted_by, 0)
	assert_eq(teller.opening, 0.0, "letting go resets the progress")
	var here: Vector3 = teller.global_position
	escort.global_position = VAULT_SPOT + Vector3(-2, 0, 3)
	_step(1.0)
	assert_eq(teller.global_position, here, "released, she stays put")
	assert_false(heist.vault_open)


func test_escort_disconnect_frees_teller() -> void:
	var escort := _next_to_teller(1)
	_grab(1)
	players.remove_child(escort)
	escort.free()
	_step(0.1)
	assert_eq(teller.escorted_by, 0)
	assert_eq(teller.opening, 0.0)


func test_play_again_resets_teller() -> void:
	var escort := _next_to_teller(1)
	var home: Vector3 = teller.global_position
	_grab(1)
	escort.global_position = home + Vector3(3, 0, 0)
	_step(2.0)
	heist.reset_state()
	assert_eq(teller.global_position, home, "back behind the counter")
	assert_eq(teller.escorted_by, 0)
	# A fresh heist: grabbing her trips the alarm again.
	heist.start_heist()
	escort.global_position = home + Vector3(1, 0, 0)
	events.clear()
	_grab(1)
	assert_eq(_events_of("alarm_raised").size(), 1)


func test_teller_route_does_not_count_as_vault_cracker() -> void:
	var escort := _next_to_teller(1)
	_grab(1)
	teller.global_position = VAULT_SPOT
	escort.global_position = VAULT_SPOT + Vector3(0.8, 0, 0)
	_step(Teller.OPEN_TIME + 0.5)
	assert_true(heist.vault_open)
	assert_eq(_events_of("vault_cracked"), [], "vault_cracker only counts the drill route")


func test_hold_target_id_parses_players_only() -> void:
	assert_eq(PlayerScript.hold_target_id("player:1005"), 1005)
	assert_eq(PlayerScript.hold_target_id("teller"), 0)
