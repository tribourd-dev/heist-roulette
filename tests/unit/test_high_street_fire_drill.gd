extends GutTest
## The Fire Drill, High Street's loud route (#613), end to end through the real
## interactables: a thermal charge burns the yard gate's padlock (the gate is a
## RollUpDoor now), the mezzanine's fire alarm empties the building onto the
## street and leaves the staff side open, a jammer on the checkpoint, the drill
## on the time lock and on the vault door's thermal lock, the van's bolt
## cutters on the cage, a bag for the news van out front, and the van. Every
## step done, none skipped. Plus each new piece's own rules.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: HighStreetLevel
var me: Node3D


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("high_street")
	lvl = heist.level


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func before_each() -> void:
	heist.reset_state()
	var board: RouteBoard = heist.get_node("RouteBoard")
	board.chosen = -1
	board.votes = {}
	lvl.keyring.keys = PackedStringArray()
	lvl.keyring.notes = PackedStringArray()
	lvl.clock.elapsed = 0.0
	lvl.clock.wound_at = -1.0
	heist.get_drill_heat().jobs.clear()
	heist.unmasked_ids = PackedInt32Array()
	me.global_position = Vector3(40, 0, 40)
	_hold("")


func _id() -> int:
	return me.name.to_int()


func _o(id: String) -> Node:
	return lvl.obstacles[id]


func _hold(tool_id: String) -> void:
	for t in heist.get_tools():
		if t.carried_by == _id():
			t.carried_by = 0
	for t in heist.get_tools():
		if t.tool_id == tool_id and not t.has_meta("site_tool"):
			t.carried_by = _id()
			return


func _look() -> void:
	lvl.layer_watch._acc = 1.0
	lvl.layer_watch._physics_process(0.0)
	lvl.route_tracker.check()


func _stand_in(code: String) -> void:
	var at := HSRoomRoles.centre(code) + Vector3(0, 0.1, 0)
	me.global_position = lvl.to_global(Vector3(-at.x if lvl.mirrored else at.x, at.y, at.z))
	_look()


func _in_room(k: int, p: Vector3, code: String) -> bool:
	return HSRooms.room_at(k, -p.x if lvl.mirrored else p.x, p.z) == code


## Hold the drill on `target` (id of an obstacle) until `done` says so.
func _drill(target: String, done: Callable) -> void:
	var heat: DrillHeat = heist.get_drill_heat()
	_hold("drill")
	for cycle in 40:
		if done.call() or not heat.is_target(target):
			break
		_o(target).request_action_start("drill:" + target, 0)
		for i in 40:
			heat.host_step(0.05)
		_o(target).request_action_end()
		for i in 12:
			heat.host_step(0.05)
	_hold("")


## Burn the yard gate's padlock from the back lane.
func _burn_the_yard_gate() -> void:
	var gate: RollUpDoor = _o("yard_gate")
	me.global_position = gate.global_position + Vector3(0, -1.2, -1.0)  # the lane's side
	_hold("thermal_charge")
	assert_eq(gate.get_interaction("yard_gate", _id()).prompt, "Set the thermal charge on the lock")
	gate.request_interact("yard_gate")
	_hold("")
	for i in int(RollUpDoor.BURN_TIME / 0.1) + 2:
		gate._physics_process(0.1)
	_look()


## The bank clock on past the news van's arrival, and it pulls up.
func _arrive(van: HSNewsVan) -> void:
	lvl.clock.elapsed = maxf(lvl.clock.elapsed, van.due) + 0.5
	van._physics_process(0.1)


func _ring_the_bell() -> void:
	var f := lvl.fire_alarm
	me.global_position = f.spot() + Vector3(0, -1.4, 0.8)
	f.request_interact("fire_alarm")
	_look()


func test_props_where_they_belong() -> void:
	assert_true(_in_room(1, lvl.to_local(lvl.fire_alarm.global_position), "MEZ"), "the call point's on the mezzanine")
	var van := lvl.to_local(lvl.news_van.global_position)
	assert_gt(van.z, 2.0, "the news van parks on the street, outside")
	assert_gt(absf(van.x) - HSNewsVan.SIZE.x / 2.0, 2.5 + 1.0, "clear of the crew's van")
	assert_true(_o("yard_gate") is RollUpDoor, "the yard gate has a padlock to burn")


func test_the_yard_gate() -> void:
	heist.start_heist()
	var gate: RollUpDoor = _o("yard_gate")
	me.global_position = gate.global_position + Vector3(0, -1.2, -1.0)
	assert_true(gate.get_interaction("yard_gate", _id()).get("info_only", false), "empty-handed from the lane: a padlock")
	_burn_the_yard_gate()
	assert_true(gate.open, "the charge burned through")
	heist.reset_state()
	heist.start_heist()
	me.global_position = gate.global_position + Vector3(0, -1.2, 1.0)  # in the yard
	assert_eq(gate.get_interaction("yard_gate", _id()).prompt, "Unlatch and raise the door", "from the yard, by hand")


func test_the_fire_alarm() -> void:
	heist.start_heist()
	var f := lvl.fire_alarm
	me.global_position = f.spot() + Vector3(0, -1.4, 0.8)
	assert_eq(f.get_interaction("fire_alarm", _id()).prompt, HSFireAlarm.BREAK_TEXT)
	var people := 0
	for c in lvl.civilians:
		if is_instance_valid(c):
			people += 1
	f.request_interact("fire_alarm")
	assert_true(f.active(), "the bell rings")
	for id: String in HSFireAlarm.STAFF_SIDE_DOORS:
		assert_true(_o(id).open, "%s propped open as the staff file out" % id)
		assert_eq(_o(id).how, "fire_alarm")
	for i in int(HSFireAlarm.WINDOW / 0.5) + 2:
		_o("staff_door")._physics_process(0.5)
	assert_false(_o("staff_door").open, "the drill over: it swings shut")
	var checker := f.checker_guard()
	assert_not_null(checker, "a guard on his rounds (#614) goes to see who rang it")
	if checker != null:
		assert_ne(str(checker.name), "CheckpointGuard", "never the checkpoint's: he stays at his post")
	assert_eq(f._routes.size(), people, "everyone walking about files out")
	assert_eq(lvl.news_van.stage, HSNewsVan.Stage.COMING, "the news van's on its way")
	assert_true(f.get_interaction("fire_alarm", _id()).get("info_only", false), "once a heist")
	heist.reset_state()
	assert_false(f.active(), "Play again: no bell")
	assert_false(_o("staff_door").open, "the doors shut again")
	assert_eq(lvl.news_van.stage, HSNewsVan.Stage.IDLE, "and the news van stays home")


func test_no_fire_drill_in_the_alarm() -> void:
	heist.start_heist()
	heist.raise_alarm("test")
	var f := lvl.fire_alarm
	me.global_position = f.spot() + Vector3(0, -1.4, 0.8)
	assert_eq(f.get_interaction("fire_alarm", _id()).prompt, GBLever.REFUSE_TEXT)


func test_the_news_van_takes_one_bag() -> void:
	heist.start_heist()
	var van := lvl.news_van
	assert_false(van.visible, "nobody's called it: not there")
	me.global_position = van.global_position + Vector3(0, -1.0, -1.8)
	assert_eq(van.get_interaction("news_van", _id()), {}, "nothing to offer")
	van.call_van(_id())
	_arrive(van)
	assert_eq(van.stage, HSNewsVan.Stage.PARKED, "it pulls up")
	van._process(0.0)
	assert_true(van.visible, "parked: seen")
	assert_true(van.get_interaction("news_van", _id()).get("info_only", false), "no bag: nothing to hand over")
	var bag = lvl.bags[0]
	bag.carried_by = _id()
	assert_eq(van.get_interaction("news_van", _id()).prompt, HSNewsVan.HAND_TEXT)
	var cash: int = heist.cash
	van.request_interact("news_van")
	assert_true(bag.secured, "the bag's secured")
	assert_eq(heist.cash, cash + bag.value + roundi(bag.value * HSNewsVan.BONUS), "its value and the style bonus")
	assert_eq(van.stage, HSNewsVan.Stage.GONE, "one bag and it drives off")
	van._process(0.0)
	assert_false(van.visible)


func test_the_fire_drill_end_to_end() -> void:
	heist.get_node("RouteBoard").lock(2)
	heist.start_heist()
	var t := lvl.route_tracker
	t.check()
	assert_eq(t.route_id, "fire_drill")
	var n: int = t.route().steps.size()

	_burn_the_yard_gate()
	assert_true(_o("yard_gate").open)
	assert_true(0 in t.done, "the yard gate burned")
	_stand_in("YRD")
	_stand_in("STE")
	_ring_the_bell()
	assert_true(1 in t.done, "the fire alarm pulled")
	_stand_in("ANT")
	assert_eq(t.skipped.size(), 0, "the staff side open: nothing skipped")

	_hold("jammer")
	var day: Node3D = _o("day_gate")
	me.global_position = day.global_position - (day.get("inside") as Vector3) + Vector3(0, -1.2, 0)
	day.request_interact("day_gate")
	_hold("")
	assert_true(day.open, "jammed")
	_stand_in("VLB")
	assert_true(2 in t.done, "past the checkpoint")

	var tg: Node3D = _o("timelock_gate")
	me.global_position = tg.global_position - (tg.get("inside") as Vector3) + Vector3(0, -1.2, 0)
	_drill("timelock_gate", func() -> bool: return _o("timelock_gate").open)
	assert_true(_o("timelock_gate").open, "drilled through the time lock")
	_stand_in("GTH")
	assert_true(3 in t.done, "in the gate hall")
	var tl: Node3D = _o("vault_thermal")
	me.global_position = tl.global_position + Vector3(0.8, -1.2, 0)
	_drill("vault_thermal", func() -> bool: return _o("vault_door").unlocked)
	assert_true(_o("vault_door").unlocked, "drilled through the thermal lock")
	_stand_in("VLT")
	assert_true(4 in t.done, "in the vault")

	var cage: BullionCage = _o("bullion_cage")
	me.global_position = cage.global_position + Vector3(1.0, -1.2, 0)
	_hold("bolt_cutters")
	cage.request_interact("bullion_cage")
	_hold("")
	assert_true(cage.open)
	_look()
	assert_true(5 in t.done, "the cage open")

	var van := lvl.news_van
	_arrive(van)
	assert_eq(van.stage, HSNewsVan.Stage.PARKED, "the news van's out front")
	lvl.bags[0].carried_by = _id()
	me.global_position = van.global_position + Vector3(0, -1.0, -1.8)
	van.request_interact("news_van")
	_look()
	assert_true(6 in t.done, "a bag for the news")

	me.global_position = heist.to_global(Vector3(0, 0, 5.8))
	heist._escape()
	_look()
	assert_true((n - 1) in t.done, "the van left")
	assert_eq(t.done.size(), n, "every step done")
	assert_eq(t.skipped.size(), 0, "none skipped")
	assert_true(t.followed_all(), "stuck to the plan")


func test_the_yard_gate_step_any_way_it_opens() -> void:
	for way in ["drill", "hand"]:
		heist.reset_state()
		heist.get_node("RouteBoard").lock(2)
		heist.start_heist()
		var gate: RollUpDoor = _o("yard_gate")
		if way == "drill":
			_hold("drill")
			me.global_position = gate.global_position + Vector3(0, -1.2, -1.0)
			gate.request_interact("yard_gate")
			_hold("")
		else:
			me.global_position = gate.global_position + Vector3(0, -1.2, 1.0)
			gate.request_interact("yard_gate")
		assert_true(gate.open, "%s: open" % way)
		_look()
		assert_true(0 in lvl.route_tracker.done, "%s: the route's first step done" % way)


func test_the_news_van_comes_in_the_alarm_too() -> void:
	heist.start_heist()
	heist.raise_alarm("test")
	var van := lvl.news_van
	van._physics_process(0.1)
	assert_eq(van.stage, HSNewsVan.Stage.COMING, "a robbery: even better television")
	_arrive(van)
	assert_eq(van.stage, HSNewsVan.Stage.PARKED)


func test_the_news_van_waits_for_a_clear_kerb() -> void:
	heist.start_heist()
	var van := lvl.news_van
	van.call_van(_id())
	me.global_position = van.global_position + Vector3(0, -1.0, 0)
	_arrive(van)
	assert_eq(van.stage, HSNewsVan.Stage.COMING, "someone stands where it parks: it waits")
	me.global_position = Vector3(40, 0, 40)
	van._physics_process(0.1)
	assert_eq(van.stage, HSNewsVan.Stage.PARKED, "clear: it pulls up")


func test_no_viewing_with_the_clerk_out_on_the_street() -> void:
	heist.start_heist()
	var desk: HSDepositDesk = _o("deposit_desk")
	heist.unmasked_ids = PackedInt32Array([_id()])
	me.global_position = desk.global_position + Vector3(0, -0.5, 1.2)
	assert_false(desk.get_interaction("deposit_desk", _id()).is_empty(), "at her desk: a viewing")
	var clerk: Node3D = null
	for c in lvl.civilians:
		if str(c.name) == HSDepositDesk.CLERK:
			clerk = c
	var home := clerk.global_position
	clerk.global_position = lvl.to_global(Vector3(-10, 0, 4))
	assert_eq(desk.get_interaction("deposit_desk", _id()), {}, "she's out on the street: nobody to book you in")
	clerk.global_position = home


## Last: the mirrored layout (seed 1) puts everything where it belongs too.
## Play again: a fresh bank. The news van home, the clock back to 4:45, the
## branch manager back at his desk (#613 review).
func test_play_again_resets_the_van_the_clock_and_the_manager() -> void:
	heist.start_heist()
	var van := lvl.news_van
	van.call_van(_id())
	_arrive(van)
	lvl.clock.elapsed = 300.0
	var manager: Node3D = lvl.get_node("BranchManager")
	var home := manager.position
	manager.position += Vector3(3, 0, 3)
	lvl.reset_target()
	assert_eq(van.stage, HSNewsVan.Stage.IDLE, "the van's not out front")
	assert_eq(lvl.clock.elapsed, 0.0, "the clock's back to the start")
	assert_eq(manager.position, home, "the manager's at his desk")


func test_zz_mirrored() -> void:
	heist.layout_seed = 1
	heist._swap_level("high_street")
	lvl = heist.level
	assert_true(lvl.mirrored)
	assert_eq(lvl.room_code_at(lvl.to_local(lvl.fire_alarm.global_position)), "MEZ", "the call point")
	assert_eq(lvl.room_code_at(lvl.to_local(lvl.breaker.global_position)), "PLT", "the breaker")
	assert_eq(lvl.room_code_at(lvl.to_local(_o("timelock_schedule").global_position)), "ARC", "the schedule")
	assert_gt(lvl.to_local(lvl.news_van.global_position).z, 2.0, "the news van on the street")
	assert_eq((_o("yard_gate") as RollUpDoor).inside, Vector3(0, 0, 1), "the yard gate's yard side")
