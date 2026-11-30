extends GutTest
## The M9 tools: keycard cloner + keycard doors, EMP + laser grids, smoke, and
## the spreader on the rack. Built on the bank with test-only obstacles added.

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
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED


func _id() -> int:
	return me.name.to_int()


func _tool(id: String):
	for t in heist.get_tools():
		if t.tool_id == id:
			return t
	return null


func _hold(id: String):
	for t in heist.get_tools():
		t.carried_by = _id() if t.tool_id == id else (0 if t.carried_by == _id() else t.carried_by)
	return _tool(id)


func test_thirteen_tools_on_the_rack() -> void:
	assert_eq(HeistScript.VAN_TOOLS.size(), 13)  # 10 + the two weapons (#198) + the thermal charge (#259)
	for id in ["keycard_cloner", "spreader", "emp", "smoke"]:
		assert_not_null(_tool(id), id)
		assert_true(Tools.DEFS.has(id))


# --- Keycard cloner and doors ----------------------------------------------------------

func _staff() -> Civilian:
	var c: Civilian = heist.get_civilians()[0]
	c.staff = true
	return c


func test_clone_only_staff_unseen() -> void:
	var civ := _staff()
	_hold("keycard_cloner")
	me.global_position = civ.global_position + Vector3(1.5, 0.1, 0)
	var hostages: Hostages = heist.get_hostages()
	assert_eq(hostages.get_interaction("civ:" + civ.name, _id()).prompt, "Clone their keycard")
	civ.cstate = Civilian.CState.WITNESS
	assert_eq(hostages.get_interaction("civ:" + civ.name, _id()), {}, "not while they're watching you")
	civ.cstate = Civilian.CState.IDLE
	civ.staff = false
	assert_eq(hostages.get_interaction("civ:" + civ.name, _id()), {}, "customers have no keycard")


func test_clone_loads_the_card_once() -> void:
	var civ := _staff()
	var cloner = _hold("keycard_cloner")
	me.global_position = civ.global_position + Vector3(1.5, 0.1, 0)
	watch_signals(heist)
	heist.get_hostages().request_interact("civ:" + civ.name)
	assert_true(cloner.card)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["keycard_cloned", {"by": _id(), "civilian": str(civ.name)}])
	assert_eq(heist.get_hostages().get_interaction("civ:" + civ.name, _id()), {}, "already loaded")


func _door() -> KeycardDoor:
	var d := KeycardDoor.new()
	heist.level._add_scripted_obstacle(d, "test_door", "TestDoor", Vector3(-3, 1.5, -3), Vector3(1.8, 3, 0.25), Color.GRAY)
	return d


func test_keycard_door_swipe_uses_the_card() -> void:
	var door := _door()
	var cloner = _hold("keycard_cloner")
	me.global_position = Vector3(-3, 0.1, -1.8)
	assert_eq(door.get_interaction("test_door", _id()).prompt, "Force the door (loud)")
	cloner.card = true
	assert_eq(door.get_interaction("test_door", _id()).prompt, "Swipe the cloned card")
	watch_signals(heist)
	door.request_interact("test_door")
	assert_true(door.open)
	assert_false(cloner.card, "one load, one door")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["keycard_door_opened", {"by": _id(), "door": "test_door"}])


func test_keycard_door_force_is_loud() -> void:
	var door := _door()
	me.global_position = Vector3(-3, 0.1, -1.8)
	heist._guards[0].global_position = Vector3(-3, 0, -6)
	door.request_interact("test_door")
	assert_true(door.open)
	assert_true(heist._guards[0].is_investigating())


# --- EMP, lasers, smoke ------------------------------------------------------------------

func test_emp_thrown_goes_off_once() -> void:
	var emp = _hold("emp")
	watch_signals(heist)
	emp.thrown_by = _id()
	emp.carried_by = 0
	emp._land(Vector3(-1.4, 0.25, -10))  # right under CamVault
	assert_eq(emp.charges, 0)
	assert_false(emp.is_pickable(), "spent")
	assert_eq(heist.effects.size(), 1)
	assert_true(heist.level.get_node("CamVault").is_jammed(), "cameras in range go dark")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["emp_used", {"by": _id()}], 0)
	emp._land(Vector3(-1.4, 0.25, -10))
	assert_eq(heist.effects.size(), 1, "only once")


func test_effects_expire_and_reset() -> void:
	heist.spawn_effect("smoke", Vector3.ZERO, _id())
	heist._step_effects(HeistScript.SMOKE_TIME - 0.1)
	assert_eq(heist.effects.size(), 1)
	heist._step_effects(0.2)
	assert_eq(heist.effects.size(), 0)
	heist.spawn_effect("emp", Vector3.ZERO, _id())
	var emp = _tool("emp")
	emp.charges = 0
	heist.reset_state()
	assert_eq(heist.effects.size(), 0)
	assert_eq(emp.charges, 1, "Play again restocks the van")


func test_smoke_blocks_sight_lines() -> void:
	heist.spawn_effect("smoke", Vector3(0, 0, -5), _id())
	assert_true(heist.smoke_blocks(Vector3(0, 1.6, 0), Vector3(0, 1.2, -10)), "through the cloud")
	assert_false(heist.smoke_blocks(Vector3(10, 1.6, 0), Vector3(10, 1.2, -10)), "well to the side")


func test_smoke_hides_you_from_a_guard() -> void:
	var g = heist._guards[0]
	g.global_position = Vector3(0, 0, -2)
	g.rotation.y = 0.0
	me.global_position = Vector3(0, 0.1, -7)
	await wait_physics_frames(2)
	var players: Array[Node3D] = [me]
	assert_eq(g._visible_player(players), me, "seen in the open")
	heist.spawn_effect("smoke", Vector3(0, 0, -4.5), _id())
	assert_null(g._visible_player(players), "not through smoke")


func test_laser_grid_trips_unless_off() -> void:
	var grid: LaserGrid = heist.level._add_laser_grid("TestLasers", AABB(Vector3(-6, 0, -4), Vector3(4, 3, 1)))
	assert_true(grid.is_live())
	heist.cameras_on = false
	assert_false(grid.is_live(), "the panel kills the lasers too")
	heist.cameras_on = true
	heist.spawn_effect("emp", Vector3(-4, 0, -3.5), _id())
	assert_false(grid.is_live(), "EMP'd")
	heist.effects = []
	me.global_position = Vector3(-4, 0.1, -3.5)
	grid._physics_process(0.1)
	assert_true(heist.is_alarm())
	assert_eq(heist.alarm_reason, LaserGrid.ALARM_TEXT)
	assert_eq(HeistLog.alarm_source(LaserGrid.ALARM_TEXT), "laser")
