extends GutTest
## The Customer, High Street's social route (#611), end to end through the
## real interactables: in by the front door, the staff rota (HSRouteProps), the
## badge hook, the head teller's gate, a deposit viewing past the checkpoint,
## the safe book's override code, the security console (the time lock opens),
## the manager's vault door, the counting room's cage key and the cage, then
## the van. Every one of the route's ten steps is done, none skipped, and the
## crew stuck to the plan. The NPCs' walks are stood in for by their
## open_by_keyholder (teller.gd's own tests walk them).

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
	heist.unmasked_ids = PackedInt32Array()
	me.global_position = Vector3(40, 0, 40)


func _id() -> int:
	return me.name.to_int()


func _o(id: String) -> Node:
	return lvl.obstacles[id]


## Let the host look: the layers passed, then the route's steps.
func _look() -> void:
	lvl.layer_watch._acc = 1.0
	lvl.layer_watch._physics_process(0.0)
	lvl.route_tracker.check()


## Stand in room `code` (unmirrored table space) and look.
func _stand_in(code: String) -> void:
	var at := HSRoomRoles.centre(code) + Vector3(0, 0.1, 0)
	me.global_position = lvl.to_global(Vector3(-at.x if lvl.mirrored else at.x, at.y, at.z))
	_look()


## Stand by obstacle `id`, use it, and look.
func _use(id: String, off := Vector3(0, -0.5, 1.0)) -> void:
	var o: Node3D = _o(id)
	me.global_position = o.global_position + off
	o.request_interact(id)
	_look()


func _step(i: int) -> String:
	return lvl.route_tracker.route().steps[i].id


func test_the_rota_is_in_the_break_room() -> void:
	heist.start_heist()
	var rota: HSNoteSpot = _o("staff_rota")
	assert_eq(HSRooms.room_at(0, HSRouteProps.STAFF_ROTA.x, HSRouteProps.STAFF_ROTA.z), "BRK", "on the break room's fridge")
	me.global_position = rota.global_position + Vector3(0, -0.5, 1.0)
	assert_eq(rota.get_interaction("staff_rota", _id()).prompt, I18n.t("Read the staff rota"))
	rota.request_interact("staff_rota")
	assert_true(lvl.keyring.has_note("staff_rota"), "read: the crew knows whose locker")
	assert_true(rota.get_interaction("staff_rota", _id()).get("info_only", false), "read once: it says so")
	heist.reset_state()
	assert_false(rota.searched, "Play again pins it back up")


func test_the_customer_end_to_end() -> void:
	heist.get_node("RouteBoard").lock(0)
	heist.start_heist()
	var t := lvl.route_tracker
	t.check()
	assert_eq(t.route_id, "customer")
	assert_eq(t.route().steps.size(), 10, "the Customer's ten steps")

	_stand_in("HAL")
	assert_true(0 in t.done, "%s: in by the front door" % _step(0))
	_use("staff_rota")
	assert_true(1 in t.done, "%s: the rota read" % _step(1))
	_use("badge_hook")
	assert_true(2 in t.done, "%s: the badge taken" % _step(2))
	assert_eq(lvl.layer_watch.passed.size(), 0, "the break room and the lockers: not past the staff side yet")

	# The head teller, shown the badge, opens her gate (her walk: teller.gd).
	_o("teller_gate").open_by_keyholder(_id())
	assert_true(_o("teller_gate").open)
	_stand_in("TLR")
	assert_true(3 in t.done, "%s: past the staff side" % _step(3))

	# A viewing, unmasked: the clerk lets you past the checkpoint.
	heist.unmasked_ids = PackedInt32Array([_id()])
	_use("deposit_desk", Vector3(0, -0.5, 1.2))
	assert_true(_o("day_gate").open, "booked: the clerk opens the day gate")
	assert_eq(_o("day_gate").how, "appointment")
	_stand_in("VLB")
	assert_true(4 in t.done, "%s: past the checkpoint" % _step(4))
	heist.unmasked_ids = PackedInt32Array()  # through: masks on

	_use("safe_book")
	assert_true(5 in t.done, "%s: the override code noted" % _step(5))
	_use("security_console", Vector3(0, -0.6, 1.2))
	assert_true(_o("timelock_gate").open, "keyed in: the time lock opens")
	assert_true(6 in t.done, "%s: done by the time-lock gate opening" % _step(6))
	_stand_in("GTH")

	# The branch manager, walked down, unlocks the vault door (teller.gd).
	_o("vault_door").open_by_keyholder(_id())
	assert_true(_o("vault_door").unlocked)
	_stand_in("VLT")
	assert_true(7 in t.done, "%s: in the vault" % _step(7))

	_use("cage_key_hook")
	assert_true(8 in t.done, "%s: the cage key taken" % _step(8))
	var cage: BullionCage = _o("bullion_cage")
	me.global_position = cage.global_position + Vector3(1.0, -1.2, 0)
	cage.request_interact("bullion_cage")
	assert_true(cage.open, "the cage opens with its key")
	_look()
	assert_eq(Array(lvl.layer_watch.passed), [1, 2, 3, 4, 5], "the cage open: every layer passed")

	me.global_position = heist.to_global(Vector3(0, 0, 5.8))
	heist._escape()
	_look()
	assert_true(9 in t.done, "%s: the van left" % _step(9))
	assert_eq(t.done.size(), 10, "all ten steps done")
	assert_eq(t.skipped.size(), 0, "none skipped")
	assert_true(t.followed_all(), "stuck to the plan")
