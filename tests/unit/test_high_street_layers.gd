extends GutTest
## The High Street Branch's vault layers (#600-#603): each answer opens its
## gate, and nothing else does. Layer 1 (#600), the staff side: the tellers'
## gate (the head teller), the staff door (the badge), the side door
## (lockpicks), the glass door (from inside only).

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
	heist.start_heist()
	lvl.keyring.keys = PackedStringArray()
	lvl.keyring.notes = PackedStringArray()
	lvl.clock.elapsed = 0.0
	lvl.clock.wound_at = -1.0
	heist.get_drill_heat().jobs.clear()
	me.global_position = Vector3(40, 0, 40)
	_hold("")


func _id() -> int:
	return me.name.to_int()


func _hold(tool_id: String) -> void:
	for t in heist.get_tools():
		if t.carried_by == _id():
			t.carried_by = 0
	for t in heist.get_tools():
		if t.tool_id == tool_id:
			t.carried_by = _id()
			return


func _o(id: String) -> Node:
	return lvl.obstacles[id]


func _offer(id: String) -> Dictionary:
	return _o(id).get_interaction(id, _id())


## Stand 1 m outside door `id` (on the side away from its inside).
func _outside(id: String) -> void:
	var d: Node3D = _o(id)
	me.global_position = d.global_position - (d.get("inside") as Vector3) * 1.0 + Vector3(0, -1.2, 0)


func _inside(id: String) -> void:
	var d: Node3D = _o(id)
	me.global_position = d.global_position + (d.get("inside") as Vector3) * 1.0 + Vector3(0, -1.2, 0)


func _nothing_opens(id: String, why: String) -> void:
	_outside(id)
	for tool_id in ["", "lockpicks", "keycard_cloner", "drill"]:
		_hold(tool_id)
		var o := _offer(id)
		assert_true(o.get("info_only", false), "%s with %s: nothing to do (%s)" % [id, tool_id if tool_id != "" else "empty hands", why])
	_hold("")


func test_four_doors_on_the_staff_side() -> void:
	for s: Array in HSLayers.STAFF_SIDE:
		assert_true(lvl.obstacles.has(s[0]), "%s placed" % s[0])
		var d: GBDoor = _o(s[0])
		assert_false(d.open, "%s starts shut" % s[0])
		assert_false(d.force, "%s can't be forced" % s[0])


func test_tellers_gate_only_the_head_teller() -> void:
	_nothing_opens("teller_gate", "only the head teller")
	lvl.keyring.give("staff_badge")
	_outside("teller_gate")
	assert_true(_offer("teller_gate").get("info_only", false), "the badge doesn't open it")
	var t: Teller = lvl.keyholder
	assert_eq(t.opens, _o("teller_gate"), "the head teller opens it")
	_o("teller_gate").open_by_keyholder(_id())
	assert_true(_o("teller_gate").open)


func test_staff_door_only_the_badge() -> void:
	_nothing_opens("staff_door", "only the badge")
	lvl.keyring.give("staff_badge")
	_outside("staff_door")
	assert_eq(_offer("staff_door").prompt, I18n.t("Unlock it with %s") % GBKeyring.name_of("staff_badge"))
	_o("staff_door").request_interact("staff_door")
	assert_true(_o("staff_door").open)
	assert_eq(_o("staff_door").how, "key")


func test_side_door_only_lockpicks() -> void:
	_outside("side_door")
	assert_true(_offer("side_door").get("info_only", false), "empty hands: locked")
	lvl.keyring.give("staff_badge")
	assert_true(_offer("side_door").get("info_only", false), "the badge doesn't open it")
	_hold("lockpicks")
	assert_eq(_offer("side_door").prompt, "Pick the lock")
	_o("side_door").request_interact("side_door")
	assert_true(_o("side_door").open)
	assert_eq(_o("side_door").how, "picked")


func test_glass_door_from_inside_only() -> void:
	_nothing_opens("glass_door", "it opens from inside")
	lvl.keyring.give("staff_badge")
	_outside("glass_door")
	assert_true(_offer("glass_door").get("info_only", false), "the badge doesn't open it")
	_inside("glass_door")
	assert_eq(_offer("glass_door").prompt, PushBarDoor.PUSH_TEXT)
	_o("glass_door").request_interact("glass_door")
	assert_true(_o("glass_door").open)


func test_the_badge_hangs_in_the_lockers() -> void:
	var hook: Node3D = _o("badge_hook")
	var at := lvl._m(HSLayers.BADGE_HOOK)
	assert_eq(HSRooms.room_at(0, HSLayers.BADGE_HOOK.x, HSLayers.BADGE_HOOK.z), "LOK", "in the lockers")
	assert_almost_eq(hook.position.x, at.x, 0.01)
	me.global_position = hook.global_position + Vector3(0.6, -1.4, 0)
	hook.request_interact("badge_hook")
	assert_true(lvl.keyring.has_key("staff_badge"), "taken: the crew has the badge")


func test_every_door_pushes_open_from_inside() -> void:
	for s: Array in HSLayers.STAFF_SIDE:
		_inside(s[0])
		assert_eq(_offer(s[0]).prompt, PushBarDoor.PUSH_TEXT, "%s from inside" % s[0])


# --- Layer 2: the checkpoint (#601) ---------------------------------------------------------

func test_day_gate_frisked_key() -> void:
	_nothing_but_jammer("day_gate")
	var guard: Node3D = null
	for g in lvl.guards:
		if str(g.name) == "CheckpointGuard":
			guard = g
	assert_not_null(guard, "the checkpoint guard stands his post")
	assert_eq(str(guard.get_meta("carries", "")), "day_gate_key", "with the day-gate key on him")
	assert_eq(HSRooms.room_at(-1, HSLayers.CHECKPOINT_GUARD[0].x, HSLayers.CHECKPOINT_GUARD[0].z), "CHK")
	lvl.frisked(guard, _id())
	assert_true(lvl.keyring.has_key("day_gate_key"), "frisked: the crew has his key")
	_outside("day_gate")
	assert_eq(_offer("day_gate").prompt, I18n.t("Unlock it with %s") % GBKeyring.name_of("day_gate_key"))
	_o("day_gate").request_interact("day_gate")
	assert_true(_o("day_gate").open)
	assert_eq(_o("day_gate").how, "key")


func test_day_gate_booked_viewing() -> void:
	var desk: HSDepositDesk = _o("deposit_desk")
	assert_eq(desk.gate, _o("day_gate"), "the desk's clerk opens the checkpoint's gate")
	me.global_position = desk.global_position + Vector3(0, -0.5, 1.2)
	assert_eq(desk.get_interaction("deposit_desk", _id()), {}, "masked: nothing to book")
	heist.unmasked_ids = PackedInt32Array([_id()])
	assert_eq(desk.get_interaction("deposit_desk", _id()).prompt, HSDepositDesk.BOOK_TEXT, "a customer books a viewing")
	desk.request_interact("deposit_desk")
	assert_true(_o("day_gate").open, "the clerk lets you through")
	assert_eq(_o("day_gate").how, "appointment")
	heist.unmasked_ids = PackedInt32Array()


func test_no_viewing_with_the_clerk_tied_or_in_an_alarm() -> void:
	var desk: HSDepositDesk = _o("deposit_desk")
	heist.unmasked_ids = PackedInt32Array([_id()])
	me.global_position = desk.global_position + Vector3(0, -0.5, 1.2)
	heist.raise_alarm("test")
	assert_eq(desk.get_interaction("deposit_desk", _id()), {}, "an alarm: no appointments")
	heist.unmasked_ids = PackedInt32Array()


func test_day_gate_jammer() -> void:
	_outside("day_gate")
	_hold("jammer")
	assert_eq(_offer("day_gate").prompt, HSDayGate.JAM_TEXT)
	_o("day_gate").request_interact("day_gate")
	assert_true(_o("day_gate").open)
	assert_eq(_o("day_gate").how, "jammed")


func test_lobby_door_key_or_jammer() -> void:
	_nothing_but_jammer("lobby_door")
	lvl.keyring.give("day_gate_key")
	_outside("lobby_door")
	_o("lobby_door").request_interact("lobby_door")
	assert_true(_o("lobby_door").open, "the day-gate key opens the staff stair's door too")


func test_layer_two_gates_push_open_from_below() -> void:
	for id in ["day_gate", "lobby_door"]:
		_inside(id)
		assert_eq(_offer(id).prompt, PushBarDoor.PUSH_TEXT, "%s from the vault's side" % id)


## Nothing but the jammer opens `id` from outside (lockpicks, a card, a drill,
## the staff badge: info only).
func _nothing_but_jammer(id: String) -> void:
	_outside(id)
	for tool_id in ["", "lockpicks", "keycard_cloner", "drill"]:
		_hold(tool_id)
		assert_true(_offer(id).get("info_only", false), "%s with %s: locked" % [id, tool_id if tool_id != "" else "empty hands"])
	_hold("")
	lvl.keyring.give("staff_badge")
	assert_true(_offer(id).get("info_only", false), "%s: the staff badge doesn't open it" % id)


# --- Layer 3: the time lock (#602) -----------------------------------------------------------

func test_time_lock_shut_without_an_answer() -> void:
	_outside("timelock_gate")
	for tool_id in ["", "lockpicks", "keycard_cloner", "jammer"]:
		_hold(tool_id)
		assert_true(_offer("timelock_gate").get("info_only", false), "time-locked with %s" % (tool_id if tool_id != "" else "empty hands"))
	_hold("")


func test_time_lock_opens_in_its_window() -> void:
	var gate: TimeLockGate = _o("timelock_gate")
	var clock: BankClock = lvl.clock
	assert_eq(gate.clock, clock, "on the level's bank clock")
	assert_eq(clock.faces.size(), HSLayers.CLOCK_FACES.size(), "every wall clock shows it")
	var first := BankClock.next_window(clock.schedule, 0.0, clock.schedules)
	assert_lt(first, BankClock.NIGHT, "tonight has a window")
	clock.elapsed = first + 1.0
	gate._physics_process(0.016)
	assert_true(gate.open, "the window: it opens by itself")
	assert_eq(gate.how, "window")


## #621: High Street's own schedules; the one-window night opens at 5:30 for
## 2.5 minutes, round when the Night Shift reaches the gate (about 6:20-7:15).
func test_time_lock_schedules_are_high_streets() -> void:
	assert_eq(lvl.clock.schedules, HSLayers.TIME_LOCKS, "the level's own table")
	assert_eq(HSLayers.TIME_LOCKS.size(), BankClock.SCHEDULES.size(), "a layout's choice means the same")
	for t in [383.0, 435.0]:  # seed 7 and seed 0's arrivals
		assert_true(BankClock.scheduled_open(2, t, HSLayers.TIME_LOCKS), "open when the Night Shift arrives (%d s)" % t)
	assert_false(BankClock.scheduled_open(2, 329.0, HSLayers.TIME_LOCKS), "not before 5:30")
	assert_false(BankClock.scheduled_open(2, 481.0, HSLayers.TIME_LOCKS), "shut for the night after 8:00")
	assert_false(BankClock.scheduled_open(2, 383.0 + 70.0), "the Grand Bank's table is unchanged (its 90 s window at 6:00)")


func test_time_lock_override_code_at_the_console() -> void:
	var term: GBTerminal = _o("security_console")
	assert_eq(HSRooms.room_at(1, HSLayers.CONSOLE.x, HSLayers.CONSOLE.z), "SEC", "the console is in the security room")
	assert_eq(HSRooms.room_at(0, HSLayers.SAFE_BOOK.x, HSLayers.SAFE_BOOK.z), "CSH", "the code is in the cash office")
	me.global_position = term.global_position + Vector3(0, -0.6, 1.2)
	assert_true(term.get_interaction("security_console", _id()).get("info_only", false), "no code: nothing to key in")
	var book: HSNoteSpot = _o("safe_book")
	me.global_position = book.global_position + Vector3(0, -0.5, 1.0)
	book.request_interact("safe_book")
	assert_true(lvl.keyring.has_note("override_code"), "read the safe book: the crew has the code")
	me.global_position = term.global_position + Vector3(0, -0.6, 1.2)
	assert_false(term.get_interaction("security_console", _id()).get("info_only", false), "the code: key it in")
	term.request_interact("security_console")
	assert_true(_o("timelock_gate").open, "keyed in: the time lock opens")
	assert_eq(_o("timelock_gate").how, "code")
	lvl.keyring.notes = PackedStringArray()


func test_time_lock_drill() -> void:
	var heat: DrillHeat = heist.get_drill_heat()
	var gate: TimeLockGate = _o("timelock_gate")
	_outside("timelock_gate")
	_hold("drill")
	for cycle in 20:
		if gate.open or not heat.is_target("timelock_gate"):
			break
		gate.request_action_start("drill:timelock_gate", 0)
		for i in 40:
			heat.host_step(0.05)
		gate.request_action_end()
		for i in 12:
			heat.host_step(0.05)
	assert_true(gate.open, "drilled through")
	assert_eq(gate.how, "drill")
	_hold("")


func test_time_lock_inside_release() -> void:
	_inside("timelock_gate")
	assert_eq(_offer("timelock_gate").prompt, "Pull the inside release")
	_o("timelock_gate").request_interact("timelock_gate")
	assert_true(_o("timelock_gate").open, "no one is shut in the gate hall")


# --- Layer 4: the vault door (#603) ----------------------------------------------------------

func test_vault_door_locked_without_an_answer() -> void:
	var door: GBVaultDoor = _o("vault_door")
	_outside("vault_door")
	for tool_id in ["", "lockpicks", "keycard_cloner", "jammer"]:
		_hold(tool_id)
		assert_true(_offer("vault_door").get("info_only", false), "locked with %s" % (tool_id if tool_id != "" else "empty hands"))
	_hold("")
	assert_false(door.unlocked)


func test_digits_help_the_dial() -> void:
	assert_eq(VaultDial.tumblers_needed(PackedStringArray()), 3, "no digits: three tumblers by ear")
	var found := PackedStringArray()
	for note in ["digit_1", "digit_2", "digit_3"]:
		var spot: HSNoteSpot = _o(note + "_spot")
		me.global_position = spot.global_position + Vector3(0, -0.5, 1.0)
		spot.request_interact(note + "_spot")
		assert_true(lvl.keyring.has_note(note), "%s found" % note)
		found.append(note)
		assert_eq(VaultDial.tumblers_needed(found), 3 - found.size(), "each digit sets a tumbler")
	var dial: VaultDial = _o("vault_dial")
	me.global_position = dial.global_position + Vector3(0.8, -1.2, 0)
	dial.request_interact("vault_dial")
	assert_true(_o("vault_door").unlocked, "all three: dialled straight in")


func test_digit_spots_in_their_rooms() -> void:
	assert_eq(HSRooms.room_at(1, HSLayers.DIGIT_SPOTS.digit_1.x, HSLayers.DIGIT_SPOTS.digit_1.z), "MGR", "the manager's desk")
	assert_eq(HSRooms.room_at(1, HSLayers.DIGIT_SPOTS.digit_3.x, HSLayers.DIGIT_SPOTS.digit_3.z), "REC", "the records")
	var tonight: String = HSRoomRoles.DIGIT_ROOMS[HSRoomRoles.choices_for_seed(lvl.built_seed).digit_room]
	var at: Vector3 = HSLayers.DIGIT_2_SPOTS[tonight]
	assert_eq(HSRooms.room_at(1, at.x, at.z), tonight, "digit 2 in tonight's room")
	assert_almost_eq(_o("digit_2_spot").position.z, at.z, 0.01)


func test_vault_door_branch_manager() -> void:
	var t: Teller = null
	for c in lvl.get_children():
		if str(c.name) == "BranchManager":
			t = c
	assert_not_null(t, "the branch manager is in")
	assert_eq(HSRooms.room_at(1, HSLayers.MANAGER.x, HSLayers.MANAGER.z), "MGR", "in his office")
	assert_eq(t.opens, _o("vault_door"))
	_o("vault_door").open_by_keyholder(_id())
	assert_true(_o("vault_door").unlocked, "walked down: he unlocks it")


func test_vault_door_thermal_lock() -> void:
	var heat: DrillHeat = heist.get_drill_heat()
	var tl: VaultThermalLock = _o("vault_thermal")
	me.global_position = tl.global_position + Vector3(0.8, -1.2, 0)
	_hold("drill")
	for cycle in 40:
		if _o("vault_door").unlocked or not heat.is_target("vault_thermal"):
			break
		tl.request_action_start("drill:vault_thermal", 0)
		for i in 40:
			heat.host_step(0.05)
		tl.request_action_end()
		for i in 12:
			heat.host_step(0.05)
	assert_true(_o("vault_door").unlocked, "drilled through the thermal lock")
	_hold("")


func test_vault_door_wheel_then_inside_lever() -> void:
	var door: GBVaultDoor = _o("vault_door")
	door.unlock("test", _id())
	_outside("vault_door")
	assert_eq(_offer("vault_door").prompt, "Unlocked: turn the wheel (two handles)")
	assert_eq(door.handles.size(), 2)
	assert_gt((door.handles[0] as Node3D).global_position.distance_to((door.handles[1] as Node3D).global_position), 2.0, "the handles stand apart")
	_inside("vault_door")
	assert_eq(_offer("vault_door").prompt, "Pull the inside release")
	door.request_interact("vault_door")
	assert_true(door.open, "no one is shut in the vault")
