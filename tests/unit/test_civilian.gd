extends GutTest
## Civilians (#54): idle until they see crew *acting* (carrying a tool or loot,
## restraining someone, escorting staff), then a witness meter, a run to the
## nearest guard (= the alarm), and panic once the alarm is on.
## Rules: docs/superpowers/specs/2026-11-28-levels-hostages-design.md

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var me: Node3D
var civ: Civilian


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	var players := Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist.reset_state()
	heist.start_heist()
	civ = heist.get_civilians()[0]
	# Keep the guards far away unless a test brings one close.
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-14, 0, -20)


func _id() -> int:
	return me.name.to_int()


func _carry_a_tool() -> void:
	heist.get_tools()[0].carried_by = _id()


func _think(seconds: float, seen: int) -> void:
	var t := 0.0
	while t < seconds:
		civ._think(0.1, seen)
		t += 0.1


func test_levels_place_civilians() -> void:
	assert_eq(heist.get_civilians().size(), 7, "two customers, the concierge and the janitor in the bank hall (#383), one on the mezzanine, a barista and a customer next door (#259)")
	heist._swap_level("jewelry")
	assert_eq(heist.get_civilians().size(), 7, "2 clerks, 3 customers, a window-shopper and the tailor next door (#259)")
	for c in heist.get_civilians():
		assert_eq(c.cstate, Civilian.CState.IDLE)


func test_is_acting() -> void:
	assert_false(heist.is_acting(_id()), "empty-handed crew look like customers")
	_carry_a_tool()
	assert_true(heist.is_acting(_id()), "carrying a tool")
	heist.get_tools()[0].carried_by = 0
	heist.get_teller().escorted_by = _id()
	assert_true(heist.is_acting(_id()), "escorting the teller")


func test_witness_fills_then_runs() -> void:
	_think(Civilian.WITNESS_TIME * 0.5, _id())
	assert_eq(civ.cstate, Civilian.CState.WITNESS)
	assert_almost_eq(civ.witness, 0.5, 0.08)
	_think(Civilian.WITNESS_TIME * 0.6, _id())
	assert_eq(civ.cstate, Civilian.CState.RUN)
	assert_eq(civ.reporting_on, _id())


func test_lost_sight_drains_back_to_idle() -> void:
	_think(Civilian.WITNESS_TIME * 0.5, _id())
	_think(5.0, 0)
	assert_eq(civ.witness, 0.0)
	assert_eq(civ.cstate, Civilian.CState.IDLE)


func test_run_to_guard_raises_alarm() -> void:
	var guard = heist._guards[0]
	guard.global_position = civ.global_position + Vector3(0.8, 0, 0)
	watch_signals(heist)
	_think(Civilian.WITNESS_TIME + 0.2, _id())
	_think(0.3, 0)
	assert_true(heist.is_alarm())
	assert_eq(heist.alarm_reason, Civilian.ALARM_TEXT)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["civilian_reported", {"civilian": str(civ.name), "on": _id()}], 1)  # after "witnessed"


func test_alarm_panics_every_state() -> void:
	var others: Array = heist.get_civilians()
	others[1].cstate = Civilian.CState.RUN
	civ.witness = 0.5
	civ.cstate = Civilian.CState.WITNESS
	heist.raise_alarm("test")
	for c in others:
		c._think(0.1, 0)
		assert_eq(c.cstate, Civilian.CState.PANIC, str(c.name))
	assert_eq(civ.witness, 0.0)


func test_no_witness_during_alarm() -> void:
	heist.raise_alarm("test")
	_think(Civilian.WITNESS_TIME * 2, _id())
	assert_eq(civ.cstate, Civilian.CState.PANIC)


func test_grab_cancels_report() -> void:
	_think(Civilian.WITNESS_TIME + 0.2, _id())
	assert_eq(civ.cstate, Civilian.CState.RUN)
	civ.set_held(_id())
	assert_eq(civ.cstate, Civilian.CState.HELD)
	var guard = heist._guards[0]
	guard.global_position = civ.global_position + Vector3(0.5, 0, 0)
	_think(1.0, 0)
	assert_false(heist.is_alarm(), "held civilians don't report")


func test_release_running_civilian_runs_again() -> void:
	civ.set_held(_id())
	civ.set_held(0)
	assert_eq(civ.cstate, Civilian.CState.RUN, "let go during CASING: off to tell a guard")
	civ.set_tied(true)
	assert_eq(civ.cstate, Civilian.CState.TIED)
	heist.raise_alarm("test")
	civ.set_tied(false)
	assert_eq(civ.cstate, Civilian.CState.PANIC, "let go during the alarm: panic")


func test_tied_civilians_dont_witness() -> void:
	civ.set_tied(true)
	_think(Civilian.WITNESS_TIME * 2, _id())
	assert_eq(civ.cstate, Civilian.CState.TIED)
	assert_eq(civ.witness, 0.0)


func test_sees_only_acting_crew_in_cone() -> void:
	civ.global_position = Vector3(-3.5, 0, -1.5)  # in the hall, a clear line north
	civ.rotation.y = 0.0  # facing -z
	me.global_position = Vector3(-3.5, 0.1, -5.5)  # 4 m ahead
	await wait_physics_frames(2)
	assert_eq(civ._seen_acting_player(), 0, "not acting")
	_carry_a_tool()
	assert_eq(civ._seen_acting_player(), _id())
	me.global_position = Vector3(-3.5, 0.1, -0.5)  # behind
	assert_eq(civ._seen_acting_player(), 0, "out of the cone")
	me.global_position = Vector3(-3.5, 0.1, -1.5 - Civilian.VIEW_RANGE - 1)
	assert_eq(civ._seen_acting_player(), 0, "too far")


func test_reset_goes_home_idle() -> void:
	var home: Vector3 = civ.global_position
	_think(Civilian.WITNESS_TIME + 0.2, _id())
	civ.global_position += Vector3(2, 0, 0)
	heist.reset_state()
	assert_eq(civ.cstate, Civilian.CState.IDLE)
	assert_eq(civ.witness, 0.0)
	assert_almost_eq(civ.global_position.x, home.x, 0.01)
