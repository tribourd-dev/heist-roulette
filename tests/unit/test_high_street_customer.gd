extends GutTest
## The Customer, High Street's social route (#611), end to end through the
## real interactables, unmasked until the vault (a mask, once on, stays on):
## in by the front door, the staff rota on a café table (HSRouteProps), the
## head teller trusting the new starter on the rota and opening her gate, the
## spare badge from the lockers, a deposit viewing past the checkpoint, the
## safe book and the security console (casual errands), the branch manager
## trusting the badge and unlocking the vault door, then masks on: the
## counting room's cage key, the cage, the van. The crew stands in every room
## on the way, and after every step nothing has been skipped. The keyholders'
## walks are stood in for by putting them beside their lock (teller.gd's tests
## walk them); their trust, escort and opening are the real ones.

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


func _teller(n: String) -> Teller:
	for c in lvl.get_children():
		if str(c.name) == n:
			return c
	return null


func _no_skips(what: String) -> void:
	assert_eq(Array(lvl.route_tracker.skipped), [], "nothing skipped after %s" % what)


## Keyholder `t` (escorted by me) and I stand by `lock`; she opens it in her time.
func _keyholder_opens(t: Teller, lock: Node3D) -> void:
	me.global_position = lock.global_position + Vector3(0, -1.0, 0.8)
	t.global_position = lock.global_position + Vector3(0.6, -1.0, 0.8)
	for i in range(int(t.open_time / 0.25) + 4):
		t._trail = [me.global_position]
		t._step_escort(0.25)
		t.global_position = lock.global_position + Vector3(0.6, -1.0, 0.8)
	_look()


func test_the_rota_is_on_a_cafe_table() -> void:
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array([_id()])
	var rota: HSNoteSpot = _o("staff_rota")
	assert_eq(HSRooms.room_at(0, HSRouteProps.STAFF_ROTA.x, HSRouteProps.STAFF_ROTA.z), "CAF", "in the café next door")
	var at := lvl.to_local(rota.global_position)
	assert_eq(HSRooms.room_at(0, -at.x if lvl.mirrored else at.x, at.z), "CAF", "built there")
	me.global_position = rota.global_position + Vector3(0, -0.4, 1.0)
	assert_eq(rota.get_interaction("staff_rota", _id()).prompt, I18n.t("Read the bank's staff rota"), "a customer can read it")
	rota.request_interact("staff_rota")
	assert_true(lvl.keyring.has_note("staff_rota"), "read: the crew knows who's new")
	assert_true(rota.get_interaction("staff_rota", _id()).get("info_only", false), "read once: it says so")
	heist.reset_state()
	assert_false(rota.searched, "Play again leaves it on the table again")


func test_casual_errands_and_crimes() -> void:
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array([_id()])
	for id: String in HSRouteProps.CASUAL:
		assert_true(_o(id).casual, "%s: a customer's errand" % id)
	assert_false(_o("side_door").casual, "picking the back door is still a crime")
	var door: Node3D = _o("side_door")
	me.global_position = door.global_position + Vector3(0, -1.2, -1.0)
	assert_eq(door.get_interaction("side_door", _id()), {}, "unmasked: no crimes")


func test_the_keyholders_trust_only_a_customer_with_the_right_thing() -> void:
	heist.start_heist()
	var t := _teller("HeadTeller")
	me.global_position = t.global_position + Vector3(0, 0, 1.2)
	heist.unmasked_ids = PackedInt32Array([_id()])
	assert_false(t.trusted(_id()), "no rota: she doesn't know you")
	lvl.keyring.give_note("staff_rota")
	assert_true(t.trusted(_id()))
	assert_eq(t.get_interaction("head_teller", _id()).prompt, "Tell the head teller you're the new starter on the rota")
	heist.unmasked_ids = PackedInt32Array()
	assert_false(t.trusted(_id()), "masked: nobody's new starter")
	assert_true(t.get_interaction("head_teller", _id()).has("hold_action"), "masked: a grab, as ever")
	heist.unmasked_ids = PackedInt32Array([_id()])
	heist.raise_alarm("test")
	assert_false(t.trusted(_id()), "in the alarm: trust nobody")
	var m := _teller("BranchManager")
	assert_eq(m.trusts, "staff_badge", "the manager trusts the badge")


func test_a_window_doesnt_key_in_the_override() -> void:
	heist.get_node("RouteBoard").lock(0)
	heist.start_heist()
	var gate: TimeLockGate = _o("timelock_gate")
	lvl.clock.elapsed = BankClock.next_window(lvl.clock.schedule, 0.0, lvl.clock.schedules) + 1.0
	gate._physics_process(0.016)
	assert_true(gate.open, "the window: the time lock opens by itself")
	_look()
	assert_false(_step("cu_console") in lvl.route_tracker.done, "but nobody keyed the override in")


## Where step `id` is in the chosen route (the order is the walk's, #827).
func _step(id: String) -> int:
	var steps: Array = lvl.route_tracker.route().steps
	for i in steps.size():
		if steps[i].id == id:
			return i
	return -1


func test_the_customer_end_to_end() -> void:
	heist.get_node("RouteBoard").lock(0)
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array([_id()])  # masks in pockets
	var t := lvl.route_tracker
	t.check()
	assert_eq(t.route_id, "customer")
	assert_eq(t.route().steps.size(), 10, "the Customer's ten steps")

	# The walk's order (#827): the café, the hall, the staff side; B1 for the cage key and the
	# viewing; the first floor for the console and the manager; down to the vault with him.
	_stand_in("CAF")
	_use("staff_rota", Vector3(0, -0.4, 1.0))
	assert_true(_step("cu_rota") in t.done, "the rota read in the café")
	_stand_in("HAL")
	assert_true(_step("cu_front") in t.done, "in by the front door")
	_no_skips("the rota")

	var teller := _teller("HeadTeller")
	me.global_position = teller.global_position + Vector3(0, 0, 1.2)
	teller.request_interact("head_teller")
	assert_eq(teller.escorted_by, _id(), "the new starter: she comes along")
	_keyholder_opens(teller, _o("teller_gate"))
	assert_true(_o("teller_gate").open, "she opens her gate")
	assert_false(heist.is_alarm(), "no panic button: she trusts you")
	assert_true(_step("cu_teller") in t.done, "the head teller let you through")
	teller.request_action_end()
	_stand_in("TLR")
	_stand_in("COR")
	_stand_in("LOK")
	_use("badge_hook", Vector3(1.0, -1.2, 0))
	assert_true(_step("cu_badge") in t.done, "the spare badge taken")
	_no_skips("the staff side")
	for room in ["COR", "CSH"]:
		_stand_in(room)
	_use("safe_book")
	assert_true(_step("cu_code") in t.done, "the override code read, like you belong")

	for room in ["COR", "ANT", "STE", "SST", "SVC", "CNT"]:
		_stand_in(room)
	_use("cage_key_hook")
	assert_true(_step("cu_cage") in t.done, "the cage key pocketed on the way")
	for room in ["SVC", "DEP"]:
		_stand_in(room)
	_use("deposit_desk", Vector3(0, -0.5, 1.2))
	assert_true(_o("day_gate").open, "booked: the clerk opens the day gate")
	assert_true(_step("cu_viewing") in t.done, "the viewing: the checkpoint's gate open for later")
	_no_skips("the viewing")

	for room in ["SVC", "SST", "SS1", "COR1", "SEC"]:
		_stand_in(room)
	_use("security_console", Vector3(0, -0.6, 1.2))
	assert_true(_o("security_console").open, "keyed in")
	assert_true(_o("timelock_gate").open, "the time lock opens")
	assert_true(_step("cu_console") in t.done, "the console step: the override keyed in")
	_no_skips("the console")

	_stand_in("COR1")
	_stand_in("MGR")
	var manager := _teller("BranchManager")
	me.global_position = manager.global_position + Vector3(0, 0, 1.2)
	manager.request_interact("branch_manager")
	assert_eq(manager.escorted_by, _id(), "head office's badge: he comes along")
	for room in ["COR1", "SS1", "STE", "ANT", "CHK", "VLB", "GTH"]:
		_stand_in(room)
	_keyholder_opens(manager, _o("vault_door"))
	assert_true(_o("vault_door").unlocked, "he unlocks the vault door")
	assert_false(heist.is_alarm(), "no panic button under his desk either")
	assert_true(_step("cu_manager") in t.done, "the manager's step")
	manager.request_action_end()
	heist.unmasked_ids = PackedInt32Array()  # in the vault: masks on, for good
	_stand_in("VLT")
	_no_skips("the vault door")

	var cage: BullionCage = _o("bullion_cage")
	me.global_position = cage.global_position + Vector3(1.0, -1.2, 0)
	cage.request_interact("bullion_cage")
	assert_true(cage.open, "the cage opens with its key")
	_look()

	me.global_position = heist.to_global(Vector3(0, 0, 5.8))
	heist._escape()
	_look()
	assert_true(_step("cu_out") in t.done, "the van left")
	assert_eq(t.done.size(), 10, "all ten steps done")
	assert_eq(t.skipped.size(), 0, "none skipped")
	assert_true(t.followed_all(), "stuck to the plan")


## Last: the mirrored layout (seed 1) puts the rota in the café too.
func test_zz_mirrored_the_rota_is_still_in_the_cafe() -> void:
	heist.layout_seed = 1
	heist._swap_level("high_street")
	lvl = heist.level
	assert_true(lvl.mirrored, "seed 1: mirrored")
	assert_eq(lvl.room_code_at(lvl.to_local(_o("staff_rota").global_position)), "CAF")
	for n in ["HeadTeller", "BranchManager"]:
		assert_ne(_teller(n).trusts, "", "%s still trusts a customer" % n)
