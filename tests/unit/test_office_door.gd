extends GutTest
## Locked office door (#44): lockpicks open it quietly; anyone can break it open
## loudly, which sends nearby guards to investigate.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var me: Node3D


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
	me.global_position = Vector3(-8, 0.1, -9.0)  # in the hall, at the office doorway


func _id() -> int:
	return me.name.to_int()


func _hold(tool_id: String) -> void:
	for t in heist.get_tools():
		t.carried_by = _id() if t.tool_id == tool_id else (0 if t.carried_by == _id() else t.carried_by)


func _investigating() -> Array:
	var out := []
	for g in heist._guards:
		if g.is_investigating():
			out.append(g.name)
	return out


func test_door_blocks_until_opened() -> void:
	var door: StaticBody3D = heist.get_node("bank/OfficeDoor")
	assert_eq(door.collision_layer, 1, "solid while locked")
	heist.request_interact("office_door")
	await wait_process_frames(3)
	assert_true(heist.office_door_open)
	assert_eq(door.collision_layer & 1, 0, "walk-through once open (the swung panel only blocks sight, #229)")
	heist.reset_state()
	await wait_process_frames(3)
	assert_false(heist.office_door_open, "Play again locks it again")
	assert_eq(door.collision_layer, 1)


func test_prompts() -> void:
	var info: Dictionary = heist.get_interaction("office_door", _id())
	assert_eq(info.prompt, "Break the door open (loud)")
	assert_eq(info.time, HeistScript.DOOR_BREAK_TIME)
	assert_eq(info.get("hint"), "Needs lockpicks to open quietly")
	_hold("lockpicks")
	info = heist.get_interaction("office_door", _id())
	assert_eq(info.prompt, "Pick the lock")
	assert_eq(info.time, HeistScript.DOOR_PICK_TIME)
	assert_false(info.has("hint"))


func test_lockpicks_open_quietly() -> void:
	_hold("lockpicks")
	watch_signals(heist)
	heist.request_interact("office_door")
	assert_true(heist.office_door_open)
	assert_eq(_investigating(), [], "no noise")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["door_picked", {"by": _id()}])


func test_break_alerts_guards_within_15m_only() -> void:
	var far = heist.get_node("bank/GuardVault")
	far.global_position = Vector3(14, 0, -12)  # ~22 m from the door
	watch_signals(heist)
	heist.request_interact("office_door")
	assert_true(heist.office_door_open)
	var heard := _investigating()
	assert_has(heard, "GuardHall")
	assert_has(heard, "GuardOffice")
	assert_does_not_have(heard, "GuardVault", "too far to hear it")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["door_broken", {"by": _id()}])


func test_break_during_alarm_does_not_change_guards() -> void:
	heist.raise_alarm("test")
	heist.request_interact("office_door")
	assert_true(heist.office_door_open)
	assert_eq(_investigating(), [])


func test_investigating_guard_goes_back_to_patrol() -> void:
	var g = heist.get_node("bank/GuardOffice")
	g.investigate(Vector3(-8, 0, -10.6))
	assert_true(g.is_investigating())
	g.global_position = Vector3(-8, 0, -10.6)  # arrived
	for i in 8:
		g._step_investigate(1.1)
	assert_false(g.is_investigating(), "back to patrol after ~8 s at the spot")
