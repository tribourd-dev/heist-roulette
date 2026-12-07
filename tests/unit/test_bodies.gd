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
	# In the physics world: he walks over to a body, and to search where it was.
	guard.process_mode = Node.PROCESS_MODE_INHERIT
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
	assert_false(heist.is_alarm(), "he warns first: no instant body alarm")
	assert_gt(guard.warning, 0.0, "the !? warning shows")
	_patrol(guard.CONFIRM_TIME + 0.5)
	assert_true(heist.is_alarm(), "the body stayed in view for the confirm time")
	assert_eq(heist.alarm_reason, guard.BODY_OUT_COLD_ALARM_TEXT)


## Normal's sight speed (#874 made it slower than 1.0): times are scaled by it.
func _slow() -> float:
	return 1.0 / float(Difficulty.value("normal", "detect"))


func test_tied_civilian_counts_too() -> void:
	civ.global_position = guard.global_position + Vector3(0, 0, -4)
	civ.cstate = Civilian.CState.TIED
	_patrol((guard.BODY_TIME + guard.CONFIRM_TIME) * _slow() + 0.5)
	assert_true(heist.is_alarm())
	assert_eq(heist.alarm_reason, guard.BODY_TIED_ALARM_TEXT)


func test_the_alarm_says_what_he_found() -> void:
	other.knock_out(45.0)
	assert_eq(guard.body_alarm_text(other), guard.BODY_OUT_COLD_ALARM_TEXT, "a guard out cold (tased, knocked out)")
	other.set_tied(true)
	assert_eq(guard.body_alarm_text(other), guard.BODY_TIED_ALARM_TEXT, "a tied guard")
	civ.cstate = Civilian.CState.TIED
	assert_eq(guard.body_alarm_text(civ), guard.BODY_TIED_ALARM_TEXT, "a tied customer")
	civ.cstate = Civilian.CState.OUT
	assert_eq(guard.body_alarm_text(civ), guard.BODY_OUT_COLD_ALARM_TEXT, "a customer out cold")
	other.reset()
	other.surrender(30.0)
	assert_eq(guard.body_alarm_text(other), guard.BODY_HANDS_UP_ALARM_TEXT, "a guard held up isn't napping")
	civ.cstate = Civilian.CState.IDLE
	civ.surrender(30.0)
	assert_true(civ in heist.get_bodies(), "a held-up customer counts as a body")
	assert_eq(guard.body_alarm_text(civ), guard.BODY_HANDS_UP_ALARM_TEXT, "a customer held up isn't out cold")
	assert_eq([guard.BODY_OUT_COLD_ALARM_TEXT, guard.BODY_TIED_ALARM_TEXT, guard.BODY_HANDS_UP_ALARM_TEXT].size(),
			{guard.BODY_OUT_COLD_ALARM_TEXT: 0, guard.BODY_TIED_ALARM_TEXT: 0, guard.BODY_HANDS_UP_ALARM_TEXT: 0}.size(), "three different texts")


func test_a_body_seen_briefly_doesnt_alarm() -> void:
	other.global_position = guard.global_position + Vector3(0, 0, -4)
	other.knock_out(45.0)
	_patrol(guard.BODY_TIME + 0.5)  # noticed, warned, not confirmed
	assert_gt(guard.warning, 0.0)
	other.global_position = Vector3(14, 0, -20)  # dragged away, out of sight
	_patrol(8.0)
	assert_false(heist.is_alarm(), "out of sight before the warning filled: no alarm")
	assert_eq(guard._body_warn, 0.0, "his body warning faded")


func test_dragging_the_body_away_during_the_warning_cancels_it() -> void:
	other.global_position = guard.global_position + Vector3(0, 0, -4)
	other.knock_out(45.0)
	_patrol(guard.BODY_TIME + guard.CONFIRM_TIME * 0.6)  # well into the warning
	assert_false(heist.is_alarm())
	assert_gt(guard._body_warn, 0.4)
	other.global_position = guard.global_position + Vector3(0, 0, 4)  # behind him now
	_patrol(guard.CONFIRM_TIME * 2.0)
	assert_false(heist.is_alarm(), "the body's gone: no alarm")
	assert_true(guard.searching, "he goes to look where it was")
	assert_eq(guard._body_warn, 0.0)


func test_he_warns_once_about_a_body() -> void:
	other.global_position = guard.global_position + Vector3(0, 0, -4)
	other.set_tied(true)
	var shouts: Array = []
	heist.heist_event.connect(func(kind: String, d: Dictionary) -> void:
		if kind == "guard_warning":
			shouts.append(d.get("body", "")))
	_patrol(guard.BODY_TIME + 1.5)
	assert_eq(shouts, ["tied"], "one shout, about someone tied up")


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


func test_he_walks_over_to_look() -> void:
	other.global_position = guard.global_position + Vector3(0, 0, -6)
	other.knock_out(45.0)
	var before: float = guard.global_position.distance_to(other.global_position)
	_patrol(guard.BODY_TIME + 1.5)
	assert_lt(guard.global_position.distance_to(other.global_position), before - 0.1, "closer after warning")
	assert_false(heist.is_alarm())


## A body's warning is its own: the crew seen next to it get the normal
## notice time, not the body's head start.
func test_a_body_doesnt_jump_start_spotting_the_crew() -> void:
	other.global_position = guard.global_position + Vector3(0, 0, -4)
	other.knock_out(45.0)
	_patrol((guard.BODY_TIME + guard.CONFIRM_TIME * 0.8) * _slow())
	assert_gt(guard._body_warn, 0.6)
	var me: Node3D = heist.players_root.get_child(0)
	me.global_position = guard.global_position + Vector3(0.5, 0, -3)
	var t := 0.0
	while t < 0.6:
		guard._patrol(0.1, [me] as Array[Node3D])
		t += 0.1
	assert_false(heist.is_alarm(), "no instant 'spotted the crew'")
	assert_lt(guard._own_sus, 1.0, "noticing the crew starts from his own view of them")
	assert_gt(guard.warning, 0.6, "what everyone sees still shows the body's warning")


## A player at the edge of his view next to a body: what everyone sees (the
## "?"/"!?", barks, music, cones) holds steady instead of flipping.
func test_the_shown_warning_doesnt_flicker() -> void:
	other.global_position = guard.global_position + Vector3(0, 0, -4)
	other.knock_out(45.0)
	_patrol(guard.BODY_TIME + 1.0)
	var me: Node3D = heist.players_root.get_child(0)
	me.global_position = guard.global_position + Vector3(0.5, 0, -3)
	var low_sus := 1.0
	var last_warn: float = guard.warning
	var dropped := false
	for i in 10:
		guard._patrol(0.05, [me] as Array[Node3D])
		low_sus = minf(low_sus, guard.suspicion)
		dropped = dropped or guard.warning < last_warn - 0.001
		last_warn = guard.warning
		guard._patrol(0.05, [] as Array[Node3D])
		low_sus = minf(low_sus, guard.suspicion)
		dropped = dropped or guard.warning < last_warn - 0.001
		last_warn = guard.warning
	assert_almost_eq(low_sus, 1.0, 0.001, "the ? stays up")
	assert_false(dropped, "the !? never drops back")


func test_rail_guards_take_longer() -> void:
	guard.on_rail = true
	other.global_position = guard.global_position + Vector3(0, 0, -4)
	other.knock_out(45.0)
	_patrol(guard.BODY_TIME + guard.CONFIRM_TIME + 0.5)  # enough for a real guard
	assert_false(heist.is_alarm(), "a cardboard guard is slower")


func test_a_held_up_guard_counts_as_a_body() -> void:
	other.surrender(30.0)
	assert_true(other in heist.get_bodies())
