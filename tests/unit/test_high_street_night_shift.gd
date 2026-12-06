extends GutTest
## The Night Shift, High Street's quiet route (#612; #830: down the forgotten
## coal mine under the vault), end to end through the real interactables: in
## by the café's freezer hatch, the cellar's boards, down the mine to the
## chamber under the vault, the drill up through the vault's floor, tonight's
## bolt cutters through the cage, a bag up the old coal shaft's hoist, and the
## van. Every step done, none skipped. Where things are (HSRouteProps) is
## checked against the room table, mirrored or not; the plant room's breaker
## (still built, no longer on this route) still blinds the cameras.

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
	me.global_position = Vector3(40, 0, 40)
	for t in heist.get_tools():
		t.carried_by = 0


func _id() -> int:
	return me.name.to_int()


func _o(id: String) -> Node:
	return lvl.obstacles[id]


func _look() -> void:
	lvl.layer_watch._acc = 1.0
	lvl.layer_watch._physics_process(0.0)
	lvl.route_tracker.check()


func _stand_in(code: String) -> void:
	var at := HSRoomRoles.centre(code) + Vector3(0, 0.1, 0)
	me.global_position = lvl.to_global(Vector3(-at.x if lvl.mirrored else at.x, at.y, at.z))
	_look()


func _site_cutters() -> Node3D:
	for t in lvl.site_tools:
		if is_instance_valid(t) and str(t.name) == "SiteCutters":
			return t
	return null


func _hold(tool_id: String) -> void:
	for t in heist.get_tools():
		if t.carried_by == _id():
			t.carried_by = 0
	for t in heist.get_tools():
		if t.tool_id == tool_id and not t.has_meta("site_tool"):
			t.carried_by = _id()
			return


## Is level-space point `p` (mirrored as built) in room `code` on storey k?
func _in_room(k: int, p: Vector3, code: String) -> bool:
	return HSRooms.room_at(k, -p.x if lvl.mirrored else p.x, p.z) == code


func test_props_in_their_rooms() -> void:
	assert_eq(HSRooms.room_at(-1, HSRouteProps.SCHEDULE.x, HSRouteProps.SCHEDULE.z), "ARC", "the schedule's in the archive")
	assert_eq(HSRooms.room_at(2, HSRouteProps.BREAKER.x, HSRouteProps.BREAKER.z), "PLT", "the breaker's in the plant room")
	for room: String in HSRouteProps.CUTTERS:
		var at: Vector3 = HSRouteProps.CUTTERS[room]
		var k := int(HSRooms.room(room).k)
		assert_eq(HSRooms.room_at(k, at.x, at.z), room, "the cutters' spot in %s" % room)
	assert_true(_in_room(-1, lvl.to_local(_o("timelock_schedule").global_position), "ARC"), "built in the archive")
	assert_true(_in_room(2, lvl.to_local(lvl.breaker.global_position), "PLT"), "built in the plant room")
	var cutters := _site_cutters()
	assert_not_null(cutters, "tonight's bolt cutters lie on site")
	var room := HSRouteProps.cutters_room(lvl.built_seed)
	var p := lvl.to_local(cutters.global_position)
	assert_true(_in_room(int(HSRooms.room(room).k), p, room), "in tonight's room, %s" % room)
	assert_eq(Storey.of(p.y), int(HSRooms.room(room).k), "on its storey")
	assert_true(cutters in heist.get_tools(), "an ordinary tool: it works on every lock")


func test_cutters_room_follows_the_choice() -> void:
	var seen := {}
	for s in range(0, 40):
		var room := HSRouteProps.cutters_room(s)
		assert_true(room in HSRoomRoles.CUTTER_ROOMS)
		seen[room] = true
		var r: Dictionary = HSVaultRoutes.routes_for_seed(s)[1]
		var ids: Array[String] = []
		for st: Dictionary in r.steps:
			ids.append(st.id)
		# The mine passes the old drift; the boiler room is in the bank, off this route: the van's then.
		var want := "ns_cutters_drf" if room == "DRF" else "ns_cutters_van"
		assert_true(want in ids, "seed %d: cutters in %s, the route says %s" % [s, room, want])
	assert_eq(seen.size(), 2, "some nights the boiler room, some the old drift")


func test_the_breaker_blinds_every_camera() -> void:
	heist.start_heist()
	var b := lvl.breaker
	me.global_position = b.spot() + Vector3(0, -1.1, 0.8)
	assert_eq(b.get_interaction("plt_breaker", _id()).prompt, HSBreaker.TRIP_TEXT)
	b.request_interact("plt_breaker")
	assert_true(b.active(), "tripped: the power's off")
	assert_gt(lvl.cameras.size(), 0, "the bank's cameras (#616) are there to blind")
	for c in lvl.cameras:
		assert_gt(c.jammed_left, 0.0, "%s dark" % c.name)
	assert_true(b.get_interaction("plt_breaker", _id()).get("info_only", false), "once a heist")
	heist.reset_state()
	assert_false(b.active(), "Play again: the power's back")
	assert_eq(b.used, 0, "and the breaker can be tripped again")


func test_the_night_shift_end_to_end() -> void:
	heist.get_node("RouteBoard").lock(1)
	heist.start_heist()
	var t := lvl.route_tracker
	t.check()
	assert_eq(t.route_id, "night_shift")
	var n: int = t.route().steps.size()
	var at := func(id: String) -> int:
		for i in n:
			if str(t.route().steps[i].id).begins_with(id):
				return i
		return -1

	_stand_in("CEL")
	assert_true(at.call("ns_hatch") in t.done, "in by the café's freezer hatch")
	_o(HSCafeBack.BOARDS_ID)._open()
	_look()
	assert_true(at.call("ns_boards") in t.done, "the boards off the old mine")
	_stand_in("UVL")
	assert_true(at.call("ns_tunnel") in t.done, "down the mine, under the vault")
	assert_eq(Array(lvl.layer_watch.passed), [], "under the vault: no layer passed yet")

	var plug: HSVaultFloor = _o(HSVaultFloor.ID)
	me.global_position = lvl.to_global(lvl._m(Vector3(-11.0, Storey.y(-3) + HSMineBreach.PLATFORM_H, -29.0)))
	assert_true(plug.in_reach(me.global_position), "on the crates under the mark")
	var heat: DrillHeat = heist.get_drill_heat()
	_hold("drill")
	for cycle in 40:
		if plug.open:
			break
		plug.request_action_start("drill:" + HSVaultFloor.ID, 0)
		for i in 40:
			heat.host_step(0.05)
		plug.request_action_end()
		for i in 12:
			heat.host_step(0.05)
	_hold("")
	assert_true(plug.open, "drilled up through the vault's floor")
	_look()
	assert_true(at.call("ns_drill") in t.done, "through the floor")
	_stand_in("VLT")
	assert_eq(Array(lvl.layer_watch.passed), [1, 2, 3, 4], "in the vault: past every layer to its door")

	var room := HSRouteProps.cutters_room(lvl.built_seed)
	if room == "DRF":
		_site_cutters().carried_by = _id()
	else:
		_hold("bolt_cutters")
	var cage: BullionCage = _o("bullion_cage")
	me.global_position = cage.global_position + Vector3(1.0, -1.2, 0)
	cage.request_interact("bullion_cage")
	assert_true(cage.open, "the cutters through the cage")
	_look()
	assert_true(at.call("ns_cutters") in t.done, "the cage open")
	_hold("")

	var bag: Node3D = null
	for b in heist.get_bags():
		if b.get("kind") != "gold" and not b.get("bonus") and not b.secured:
			bag = b
			break
	assert_not_null(bag, "a cash bag to hoist")
	bag.carried_by = _id()
	var panel: LiftPanel = _o(HSMineBreach.HOIST_ID + "_0")
	me.global_position = panel.global_position + Vector3(-0.6, -1.1, 0.9)
	panel.request_interact(panel.interact_id)
	assert_true(str(bag.name) in lvl.coal_hoist.inside, "in the coal hoist")
	panel.request_interact(panel.interact_id)
	assert_true(lvl.coal_hoist.moving, "sent up to the bin yard")
	_look()
	assert_true(at.call("ns_hoist") in t.done, "the bag up the old coal shaft")

	me.global_position = heist.to_global(Vector3(0, 0, 5.8))
	heist._escape()
	_look()
	assert_true((n - 1) in t.done, "the van left")
	assert_eq(t.done.size(), n, "every step done")
	assert_eq(t.skipped.size(), 0, "none skipped")
	assert_true(t.followed_all(), "stuck to the plan")
