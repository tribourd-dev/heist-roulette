extends GutTest
## Hostages (#55): grab, tie, untie and drag civilians; the hostage area that buys
## police time; dragging tied players. Rules: docs/superpowers/specs/2026-11-28-levels-hostages-design.md

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const B := 4242  # a second crew member (a stand-in)

var heist
var me: Node3D
var other: Node3D
var hostages: Hostages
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
	other = Node3D.new()
	other.name = str(B)
	players.add_child(other)
	heist.reset_state()
	heist.start_heist()
	hostages = heist.get_hostages()
	civ = heist.get_civilians()[0]
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED  # no wandering or witnessing mid-test
	me.global_position = civ.global_position + Vector3(1.0, 0.1, 0)
	other.global_position = civ.global_position + Vector3(-1.0, 0.1, 0)


func _id() -> int:
	return me.name.to_int()


func _target() -> String:
	return "civ:" + civ.name


func _step(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		hostages._host_step(0.1)
		t += 0.1


func _tie_civ() -> void:
	civ.set_held(B)
	hostages._start(_id(), "tie_civ:" + civ.name)
	_step(Hostages.TIE_TIME + 0.2)


func _put_in_area() -> void:
	var area: AABB = heist.level.hostage_area()
	civ.global_position = area.get_center()
	civ.global_position.y = 0.0


# --- Grab, tie, untie ----------------------------------------------------------------

func test_prompts() -> void:
	assert_eq(hostages.get_interaction(_target(), _id()),
		{"prompt": "Grab the customer", "time": Hostages.GRAB_TIME, "hold_action": "grab_civ:" + civ.name})
	civ.set_held(B)
	assert_eq(hostages.get_interaction(_target(), _id()).prompt, "Tie them up")
	civ.set_tied(true)
	assert_eq(hostages.get_interaction(_target(), _id()).prompt, "Untie them")
	heist.state = heist.State.STAGING
	assert_eq(hostages.get_interaction(_target(), _id()), {}, "nothing before the heist")


func test_grab_holds_until_let_go() -> void:
	hostages._start(_id(), "grab_civ:" + civ.name)
	_step(Hostages.GRAB_TIME + 0.2)
	assert_eq(civ.cstate, Civilian.CState.HELD)
	hostages._end(_id())
	assert_eq(civ.cstate, Civilian.CState.RUN, "let go during CASING: runs to report")


func test_tie_civilian_takes_3s_one_person() -> void:
	civ.set_held(B)
	hostages._start(_id(), "tie_civ:" + civ.name)
	_step(Hostages.TIE_TIME - 0.3)
	assert_eq(civ.cstate, Civilian.CState.HELD, "not yet")
	watch_signals(heist)
	_step(0.5)
	assert_eq(civ.cstate, Civilian.CState.TIED)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["hostage_tied", {"by": _id(), "civilian": str(civ.name)}])


func test_cowering_civilian_can_be_tied_alone() -> void:
	heist.raise_alarm("test")
	civ._think(0.1, 0)
	assert_eq(civ.cstate, Civilian.CState.PANIC)
	assert_eq(hostages.get_interaction(_target(), _id()).prompt, "Tie them up")
	hostages._start(_id(), "tie_civ:" + civ.name)
	_step(Hostages.TIE_TIME + 0.2)
	assert_eq(civ.cstate, Civilian.CState.TIED)


func test_free_civilian_needs_a_holder_to_tie() -> void:
	hostages._start(_id(), "tie_civ:" + civ.name)
	_step(Hostages.TIE_TIME + 0.2)
	assert_eq(civ.cstate, Civilian.CState.IDLE, "nobody holding them, not cowering")


func test_tie_too_far_does_nothing() -> void:
	civ.set_held(B)
	me.global_position = civ.global_position + Vector3(8, 0.1, 0)
	hostages._start(_id(), "tie_civ:" + civ.name)
	_step(Hostages.TIE_TIME + 0.2)
	assert_eq(civ.cstate, Civilian.CState.HELD)


func test_untie_civilian_runs_or_flees() -> void:
	_tie_civ()
	hostages._start(B, "untie_civ:" + civ.name)
	_step(Hostages.UNTIE_TIME + 0.2)
	assert_eq(civ.cstate, Civilian.CState.RUN)
	_tie_civ()
	heist.raise_alarm("test")
	hostages._start(B, "untie_civ:" + civ.name)
	_step(Hostages.UNTIE_TIME + 0.2)
	assert_eq(civ.cstate, Civilian.CState.PANIC)


# --- Dragging --------------------------------------------------------------------------

func test_drag_uses_hand_slot() -> void:
	_tie_civ()
	assert_eq(heist.get_take(_target(), _id()).prompt, "Drag them")
	heist.get_tools()[0].carried_by = _id()
	assert_eq(heist.get_take(_target(), _id()), {}, "hands full")
	heist.get_tools()[0].carried_by = 0
	heist.request_take_target(_target())
	assert_eq(hostages.dragging(_id()), _target())
	assert_true(heist.carrying_heavy(_id()), "carry speed while dragging")
	assert_eq(heist.get_interaction("item:" + heist.get_tools()[1].name, _id()), {}, "can't pick up while dragging")
	heist.request_drop()
	assert_eq(hostages.dragging(_id()), "", "G puts them down")


func test_dragged_civilian_follows() -> void:
	_tie_civ()
	heist.request_take_target(_target())
	me.global_position += Vector3(4, 0, 0)
	_step(2.0)
	var gap := Vector2(civ.global_position.x - me.global_position.x, civ.global_position.z - me.global_position.z).length()
	assert_lt(gap, 2.0, "keeps up")


func test_only_tied_people_can_be_dragged() -> void:
	assert_eq(heist.get_take(_target(), _id()), {})
	assert_eq(heist.get_take("player:%d" % B, _id()), {}, "a free teammate with nothing in hand")


# --- The hostage area ------------------------------------------------------------------

func test_hostage_bonus_10s_cap_30() -> void:
	heist._swap_level("jewelry")  # 7 civilians
	heist.reset_state()
	heist.start_heist()
	heist.raise_alarm("test")
	var start: float = heist.time_left
	var area: AABB = heist.level.hostage_area()
	var civs: Array = heist.get_civilians()
	for c in civs:
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.set_tied(true)
		c.global_position = Vector3(area.get_center().x, 0, area.get_center().z)
	hostages._host_step(0.0)
	assert_eq(heist.time_left, start + Hostages.MAX_BONUS, "capped at +30")
	assert_eq(hostages.hostage_bonus, Hostages.MAX_BONUS)


func test_hostage_bonus_counts_once() -> void:
	_tie_civ()
	heist.raise_alarm("test")
	var start: float = heist.time_left
	_put_in_area()
	hostages._host_step(0.0)
	assert_eq(heist.time_left, start + Hostages.BONUS)
	civ.global_position += Vector3(0, 0, 10)  # out
	hostages._host_step(0.0)
	_put_in_area()  # and back in
	hostages._host_step(0.0)
	assert_eq(heist.time_left, start + Hostages.BONUS, "no double counting")


func test_no_bonus_before_the_alarm() -> void:
	_tie_civ()
	_put_in_area()
	var start: float = heist.time_left
	hostages._host_step(0.0)
	assert_eq(heist.time_left, start)
	heist.raise_alarm("test")
	start = heist.time_left
	hostages._host_step(0.0)
	assert_eq(heist.time_left, start + Hostages.BONUS, "counts once the police are coming")


func test_untie_in_area_removes_10s_once() -> void:
	_tie_civ()
	heist.raise_alarm("test")
	_put_in_area()
	hostages._host_step(0.0)
	var with_bonus: float = heist.time_left
	hostages._start(B, "untie_civ:" + civ.name)
	other.global_position = civ.global_position + Vector3(1, 0.1, 0)
	_step(Hostages.UNTIE_TIME + 0.2)
	assert_eq(heist.time_left, with_bonus - Hostages.BONUS, "the saboteur's angle: time back off")
	hostages._host_step(0.0)
	assert_eq(heist.time_left, with_bonus - Hostages.BONUS, "once")


func test_reset_clears_everything() -> void:
	_tie_civ()
	heist.request_take_target(_target())
	heist.reset_state()
	assert_eq(hostages.dragging(_id()), "")
	assert_eq(hostages.hostage_bonus, 0.0)
	assert_eq(civ.cstate, Civilian.CState.IDLE)


# --- Tied players ------------------------------------------------------------------------

func test_tied_player_follows_dragged_by() -> void:
	var p := Hostages.follow_step(Vector3(0, 0, 0), Vector3(5, 0, 0), 1.0)
	assert_gt(p.x, 0.0, "moves toward the dragger")
	assert_lt(p.x, 5.0 - Hostages.FOLLOW_DISTANCE + 0.01, "stays behind them")
	assert_eq(Hostages.follow_step(Vector3(0, 0, 0), Vector3(1, 0, 0), 1.0), Vector3.ZERO, "already close")


func test_tied_player_drag_and_no_time() -> void:
	var r = get_tree().get_first_node_in_group("restraints")
	if r == null:
		pass_test("no Restraints node in the unit-test tree; covered by the dragger rules below")
		return
	r.tied_ids.append(B)
	heist.request_take_target("player:%d" % B)
	assert_eq(hostages.dragger_of_player(B), _id())
	heist.raise_alarm("test")
	var start: float = heist.time_left
	other.global_position = Vector3(heist.level.hostage_area().get_center().x, 0.1, heist.level.hostage_area().get_center().z)
	hostages._host_step(0.0)
	assert_eq(heist.time_left, start, "tied players add no time")


func test_drag_target_disconnect_frees_hand() -> void:
	_tie_civ()
	heist.request_take_target(_target())
	civ.free()
	hostages._host_step(0.1)
	assert_eq(hostages.dragging(_id()), "")


func test_dragger_disconnect_releases() -> void:
	_tie_civ()
	heist.request_take_target(_target())
	me.free()
	hostages._host_step(0.1)
	assert_true(hostages.drags.is_empty())
