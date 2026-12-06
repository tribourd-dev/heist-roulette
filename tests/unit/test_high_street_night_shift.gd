extends GutTest
## The Night Shift, High Street's quiet route (#612), end to end through the
## real interactables: in by the café cellar, the coal tunnel to the coal
## store, the plant room's breaker (every camera dark), the time lock's
## schedule in the archive, through the time lock in its window, the three
## digits and the dial, tonight's bolt cutters through the cage, and the van.
## Every step done, none skipped. Where things are (HSRouteProps) is checked
## against the room table, mirrored or not.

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


func _use(id: String, off := Vector3(0, -0.5, 1.0)) -> void:
	var o: Node3D = _o(id)
	me.global_position = o.global_position + off
	o.request_interact(id)
	_look()


func _site_cutters() -> Node3D:
	for t in lvl.site_tools:
		if is_instance_valid(t) and str(t.name) == "SiteCutters":
			return t
	return null


## Is level-space point `p` (mirrored as built) in room `code` on storey k?
func _in_room(k: int, p: Vector3, code: String) -> bool:
	return HSRooms.room_at(k, -p.x if lvl.mirrored else p.x, p.z) == code


func test_props_in_their_rooms() -> void:
	assert_eq(HSRooms.room_at(-1, HSRouteProps.SCHEDULE.x, HSRouteProps.SCHEDULE.z), "ARC", "the schedule's in the archive")
	assert_eq(HSRooms.room_at(2, HSRouteProps.BREAKER.x, HSRouteProps.BREAKER.z), "PLT", "the breaker's in the plant room")
	for room: String in HSRouteProps.CUTTERS:
		var at: Vector3 = HSRouteProps.CUTTERS[room]
		assert_eq(HSRooms.room_at(-1, at.x, at.z), room, "the cutters' spot in %s" % room)
	assert_true(_in_room(-1, lvl.to_local(_o("timelock_schedule").global_position), "ARC"), "built in the archive")
	assert_true(_in_room(2, lvl.to_local(lvl.breaker.global_position), "PLT"), "built in the plant room")
	var cutters := _site_cutters()
	assert_not_null(cutters, "tonight's bolt cutters lie on site")
	var room := HSRouteProps.cutters_room(lvl.built_seed)
	assert_true(_in_room(-1, lvl.to_local(cutters.global_position), room), "in tonight's room, %s" % room)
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
		assert_true(("ns_cutters_" + room.to_lower()) in ids, "seed %d: the route sends you to %s" % [s, room])
	assert_eq(seen.size(), 2, "some nights the boiler room, some the coal store")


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

	_stand_in("CEL")
	assert_true(0 in t.done, "in by the café cellar")
	_stand_in("TUN")
	_stand_in("CST")
	assert_true(1 in t.done, "through the tunnel to the coal store")
	assert_eq(Array(lvl.layer_watch.passed), [1, 2], "behind the staff side and the checkpoint")

	# The walk's order (#827): up the staff stair for the archive, the first floor's digits and the
	# roof's breaker, then all the way down for the time lock and the vault.
	var at := func(id: String) -> int:
		for i in n:
			if t.route().steps[i].id == id:
				return i
		return -1
	_use("timelock_schedule")
	assert_true(at.call("ns_window") in t.done, "the time lock's window noted")
	for note in ["digit_1", "digit_2", "digit_3"]:
		_use(note + "_spot")
		assert_true(lvl.keyring.has_note(note), "%s found" % note)
	assert_true(at.call("ns_digit_desk") in t.done and 4 in t.done, "the desk's digit and tonight's second one")
	var b := lvl.breaker
	me.global_position = b.spot() + Vector3(0, -1.1, 0.8)
	b.request_interact("plt_breaker")
	_look()
	assert_true(at.call("ns_breaker") in t.done, "the breaker thrown")
	assert_eq(Array(t.skipped), [], "nothing skipped upstairs")

	var gate: TimeLockGate = _o("timelock_gate")
	lvl.clock.elapsed = BankClock.next_window(lvl.clock.schedule, 0.0, lvl.clock.schedules) + 1.0
	gate._physics_process(0.016)
	assert_true(gate.open, "the window: the time lock opens by itself")
	_stand_in("GTH")
	assert_true(at.call("ns_slip") in t.done, "slipped through in the window")

	var dial: VaultDial = _o("vault_dial")
	me.global_position = dial.global_position + Vector3(0.8, -1.2, 0)
	dial.request_interact("vault_dial")
	assert_true(_o("vault_door").unlocked, "all three: dialled straight in")
	_stand_in("VLT")
	assert_true(at.call("ns_dial") in t.done, "in the vault")

	var cutters := _site_cutters()
	cutters.carried_by = _id()
	var cage: BullionCage = _o("bullion_cage")
	me.global_position = cage.global_position + Vector3(1.0, -1.2, 0)
	cage.request_interact("bullion_cage")
	assert_true(cage.open, "tonight's cutters through the cage")
	_look()
	assert_true(8 in t.done, "the cage open")

	me.global_position = heist.to_global(Vector3(0, 0, 5.8))
	heist._escape()
	_look()
	assert_true((n - 1) in t.done, "the van left")
	assert_eq(t.done.size(), n, "every step done")
	assert_eq(t.skipped.size(), 0, "none skipped")
	assert_true(t.followed_all(), "stuck to the plan")
