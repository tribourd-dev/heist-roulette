extends GutTest
## Grand Bank stage 2 (#352): each answer to each of the vault's six layers,
## alone, opens that layer (rules here; the ways round a layer as paths a
## player's capsule sweeps, ApproachCheck); every gate that can shut has an
## inside release (no soft-locks); the six jobs are each reachable along two
## ways in. The clock, the lifts, the cart and the pacing have their own tests
## (test_grand_bank_machines.gd).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const B1 := -3.7
const B2 := -7.4
const ONE := 3.7

var heist
var lvl: GrandBankLevel
var me: Node3D
var friend: Node3D


func _build(layout_seed: int) -> void:
	heist = HeistScript.new()
	heist.layout_seed = layout_seed
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	friend = Node3D.new()
	friend.name = "2"
	players.add_child(friend)
	friend.global_position = Vector3(40, 0, 40)
	heist._swap_level("grand_bank")
	lvl = heist.level


func _free() -> void:
	var players: Node = heist.players_root
	heist.get_parent().remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


## Take seed 0's heist out of the world (two levels mustn't overlap) to build another.
func _set_aside() -> Array:
	var keep := [heist, lvl, me, friend]
	remove_child(heist)
	remove_child(heist.players_root)
	return keep


func _bring_back(keep: Array) -> void:
	heist = keep[0]
	lvl = keep[1]
	me = keep[2]
	friend = keep[3]
	add_child(heist.players_root)
	add_child(heist)
	await wait_physics_frames(2)


func _fresh() -> void:
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	me.global_position = Vector3(40, 0, 40)
	friend.global_position = Vector3(40, 0, 40)
	_hold("")


func before_all() -> void:
	_build(0)


func after_all() -> void:
	await _free()


func before_each() -> void:
	_fresh()


func _id() -> int:
	return me.name.to_int()


func _hold(tool_id: String) -> void:
	for t in heist.get_tools():
		if t.carried_by == _id():
			t.carried_by = 0
	for t in heist.get_tools():
		if t.tool_id == tool_id:
			t.carried_by = _id()
			if tool_id == "keycard_cloner":
				t.card = true
			return


func _at(p: Vector3) -> void:
	me.global_position = p


func _use(id: String) -> void:
	lvl.obstacles[id].request_interact(id)


func _o(id: String) -> Node:
	return lvl.obstacles[id]


## Hold the drill on `id` like a careful player (DrillHeat on the host).
func _drill(id: String) -> void:
	var heat: DrillHeat = heist.get_drill_heat()
	var o = _o(id)
	for cycle in 20:
		if o.open or not heat.is_target(id):
			return
		o.request_action_start("drill:" + id, 0)
		for i in 40:
			heat.host_step(0.05)
		o.request_action_end()
		for i in 12:
			heat.host_step(0.05)


## Listen to a dial (SafeEar) and catch every tumbler.
func _crack(id: String) -> void:
	var ear: SafeEar = heist.get_safe_ear()
	ear.start(_id(), "listen:" + id)
	for k in 200:
		if _o(id).open:
			return
		ear.host_step(0.1)
		if ear.hold_status(_id()).has("knot"):
			ear.press(_id(), true)


## A layout seed whose vault lock is `which`.
func _seed_for_lock(which: String) -> int:
	var probe := GrandBankLevel.new()
	for s in range(2, 400, 2):
		probe.built_seed = s
		if GBLayers.LOCKS[probe.choice("vault_lock", GBLayers.LOCKS.size())] == which:
			probe.free()
			return s
	probe.free()
	return -1


# --- Layer 1: the staff line --------------------------------------------------------------

func test_staff_door_lockpicks() -> void:
	_at(Vector3(10.8, 0, -18.6))
	assert_true(_o("teller_gate_e").get_interaction("teller_gate_e", _id()).get("info_only", false) == false)
	assert_eq(_o("teller_gate_e").get_interaction("teller_gate_e", _id()).prompt, "Force the door (loud)", "no tool: force")
	_hold("lockpicks")
	assert_eq(_o("teller_gate_e").get_interaction("teller_gate_e", _id()).prompt, "Pick the lock")
	_use("teller_gate_e")
	assert_true(_o("teller_gate_e").open, "picked")
	assert_eq(_o("teller_gate_e").how, "picked")


func test_staff_door_cloned_card() -> void:
	_at(Vector3(-6, ONE, -22.5))
	_hold("keycard_cloner")
	assert_eq(_o("staff_mez_mgr").get_interaction("staff_mez_mgr", _id()).prompt, "Swipe the cloned card")
	_use("staff_mez_mgr")
	assert_true(_o("staff_mez_mgr").open)


func test_staff_door_head_teller() -> void:
	var t: Teller = lvl.keyholder
	assert_eq(t.opens, _o("teller_gate_e"), "the head teller opens the east teller gate")
	_o("teller_gate_e").open_by_keyholder(_id())
	assert_true(_o("teller_gate_e").open)


func test_staff_door_follow_staff_through() -> void:
	var d: GBDoor = _o("staff_hall_sec")
	d.open_for_staff()
	assert_true(d.open, "a member of staff walks through: it swings open")
	_at(d.global_position + Vector3(0.3, -1.2, 0))
	d._physics_process(GBDoor.STAFF_SWING + 0.1)
	assert_true(d.open, "it won't shut on you in the doorway")
	_at(Vector3(40, 0, 40))
	d._physics_process(0.3)
	assert_false(d.open, "it swings shut behind them")


func test_staff_door_pushes_from_inside() -> void:
	_at(Vector3(14, 0, -16))
	assert_eq(_o("staff_hall_sec").get_interaction("staff_hall_sec", _id()).prompt, PushBarDoor.PUSH_TEXT)
	_use("staff_hall_sec")
	assert_true(_o("staff_hall_sec").open)


func test_staff_line_has_eight_doors() -> void:
	for s: Array in GBLayers.STAFF_DOORS:
		assert_true(_o(s[0]) is GBDoor, "%s is a staff door" % s[0])
	assert_true(_o("janitor_vent") is VentGrate, "the janitor's vent has a grate")


# --- Layer 2: the day gate ----------------------------------------------------------------

func test_day_gate_lockpicks() -> void:
	_at(Vector3(4, B1, -38.6))
	assert_true(_o("day_gate").get_interaction("day_gate", _id()).get("info_only", false), "steel: no forcing it")
	_hold("lockpicks")
	_use("day_gate")
	assert_true(_o("day_gate").open)


func test_day_gate_checkpoint_laptop() -> void:
	_at(Vector3(6.5, B1, -38))
	_hold("laptop")
	_use("checkpoint_terminal")
	assert_true(_o("day_gate").open, "the terminal opens it")
	assert_eq(_o("day_gate").how, "laptop")


func test_day_gate_frisked_key() -> void:
	var guard: Node3D = lvl.find_child("CheckpointGuard", true, false)
	assert_not_null(guard, "the checkpoint guard stands in")
	heist.get_takedowns()._frisk_guard(_id(), "guard:" + guard.name)
	assert_true(lvl.keyring.has_key("day_gate_key"), "frisked: the crew has his key")
	_at(Vector3(4, B1, -38.6))
	assert_eq(_o("day_gate").get_interaction("day_gate", _id()).prompt, "Unlock it with the day-gate key")
	_use("day_gate")
	assert_true(_o("day_gate").open)


func test_day_gate_branch_manager() -> void:
	# The branch manager's long walk is stage 3's NPC; his rule is here.
	_o("day_gate").open_by_keyholder(_id())
	assert_true(_o("day_gate").open)


# --- Layer 3: the time-lock gate ----------------------------------------------------------

func test_timelock_opens_and_shuts_on_its_schedule() -> void:
	var gate: TimeLockGate = _o("timelock_gate")
	var first: float = BankClock.SCHEDULES[lvl.clock.schedule].first
	lvl.clock.elapsed = first - 5.0
	gate._physics_process(0.016)
	assert_false(gate.open, "before the window")
	lvl.clock.elapsed = first + 1.0
	var spots := []
	var on_event := func(kind: String, d: Dictionary) -> void:
		if kind == "timelock_opened":
			spots.append(d.get("spot"))
	heist.heist_event.connect(on_event)
	gate._physics_process(0.016)
	heist.heist_event.disconnect(on_event)
	assert_true(gate.open, "the window opens it")
	assert_eq(spots, [gate.global_position], "#444: the bolts clunk at the gate")
	_at(Vector3(0, B2, -40.3))
	lvl.clock.elapsed = first + 100.0
	gate._physics_process(0.016)
	assert_true(gate.open, "it won't shut on someone in it")
	_at(Vector3(40, 0, 40))
	gate._physics_process(0.016)
	assert_false(gate.open, "the window over: shut")


func test_timelock_master_clock() -> void:
	_at(Vector3(-4, ONE, -22.6))
	_use("master_clock")
	assert_true(lvl.clock.was_wound(), "wound")
	lvl.clock.elapsed += BankClock.WIND_DELAY + 0.1  # the works catch up (#429)
	assert_true(lvl.clock.window_open(), "90 s later the time lock opens")
	_o("timelock_gate")._physics_process(0.016)
	assert_true(_o("timelock_gate").open)
	assert_true(_o("master_clock").get_interaction("master_clock", _id()).is_empty(), "once a heist")


func test_timelock_controller_laptop() -> void:
	_at(Vector3(0, ONE, -46.3))
	_hold("laptop")
	_use("timelock_controller")
	assert_true(_o("timelock_gate").forced, "open for good")


func test_timelock_drill() -> void:
	_at(Vector3(0, B2, -41.5))
	_hold("drill")
	assert_eq(_o("timelock_gate").get_interaction("timelock_gate", _id()).prompt, "Drill the time-lock gate")
	_drill("timelock_gate")
	assert_true(_o("timelock_gate").forced)
	assert_eq(_o("timelock_gate").how, "drill")


func test_timelock_thermal_charge() -> void:
	_at(Vector3(2.2, B2, -41.8))
	_hold("thermal_charge")
	_use("timelock_box")
	var box: TimeLockCharge = _o("timelock_box")
	for i in 40:
		if _o("timelock_gate").forced:
			break
		if box.fizzled:
			box.request_interact("timelock_box")  # relight it
		box._physics_process(0.5)
	assert_true(_o("timelock_gate").forced)
	assert_eq(_o("timelock_gate").how, "charge")


func test_timelock_inside_release() -> void:
	_at(Vector3(0, B2, -38.5))
	assert_eq(_o("timelock_gate").get_interaction("timelock_gate", _id()).prompt, "Pull the inside release")
	_use("timelock_gate")
	assert_true(_o("timelock_gate").open, "from inside it always opens: nobody is shut in")


# --- Layer 4: the man-trap ----------------------------------------------------------------

func _trap_run(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		lvl.man_trap._physics_process(0.1)
		t += 0.1


func test_mantrap_badge_cycles_one_at_a_time() -> void:
	var trap := lvl.man_trap
	_at(Vector3(0, B2, -37.6))
	assert_true(trap.offer(trap.door_out, _id()).get("info_only", false), "no badge: it won't cycle")
	lvl.keyring.give("badge")
	_use("mantrap_out")
	assert_true(trap.door_out.open, "the badge opens the outer door")
	assert_false(trap.door_in.open, "never both")
	_at(Vector3(0, B2, -34))
	_trap_run(ManTrap.DOOR_TIME + 0.2)
	assert_false(trap.door_out.open)
	assert_true(trap.door_in.open, "one inside: the inner door opens")
	_at(Vector3(0, B2, -30))
	_trap_run(ManTrap.DOOR_TIME + 0.2)
	assert_false(trap.door_in.open)
	assert_eq(trap.state, ManTrap.State.IDLE)


func test_mantrap_two_inside_buzz_and_back_out() -> void:
	var trap := lvl.man_trap
	lvl.keyring.give("badge")
	_at(Vector3(0, B2, -37.6))
	_use("mantrap_out")
	_at(Vector3(-0.8, B2, -34))
	friend.global_position = Vector3(0.8, B2, -34)
	var spots := []
	var on_event := func(kind: String, d: Dictionary) -> void:
		if kind == "mantrap_squeezed":
			spots.append(d.get("spot"))
	heist.heist_event.connect(on_event)
	_trap_run(ManTrap.DOOR_TIME + 0.2)
	heist.heist_event.disconnect(on_event)
	assert_eq(trap.state, ManTrap.State.STUCK, "two in it: neither door opens")
	assert_eq(spots, [trap.area.get_center()], "#444: the buzzer sounds in the man-trap")
	assert_false(trap.door_out.open or trap.door_in.open)
	# The inside release: open the door you came in by; never the way on.
	assert_true(trap.offer(trap.door_in, _id()).get("info_only", false), "two inside: the far door won't open from inside")
	_use("mantrap_in")
	assert_false(trap.door_in.open, "the host refuses it too")
	assert_eq(trap.offer(trap.door_out, _id()).prompt, "Open this door (back out)")
	_use("mantrap_out")
	assert_true(trap.door_out.open, "no soft-lock: they back out")
	_trap_run(ManTrap.DOOR_TIME + 0.2)  # nobody left: it shuts on... nobody in its doorway
	assert_eq(trap.state, ManTrap.State.IDLE)
	assert_true(trap.offer(trap.door_in, _id()).get("info_only", false), "still two inside: still no way on")


func test_mantrap_hold_shuts_each_door_on_its_own() -> void:
	var trap := lvl.man_trap
	trap.hold_both("jammer")
	friend.global_position = trap.door_out.global_position + Vector3(0, -1.2, -0.3)  # standing in the outer doorway
	_trap_run(ManTrap.HOLD_TIME + 0.5)
	assert_true(trap.door_out.open, "it won't shut on him")
	assert_false(trap.door_in.open, "but the inner one does: never both")


func test_mantrap_cart_counts_as_one() -> void:
	var trap := lvl.man_trap
	lvl.keyring.give("badge")
	lvl.cart.global_position = Vector3(0, B2, -34.5)
	_at(Vector3(0, B2, -37.6))
	_use("mantrap_out")
	_at(Vector3(0.5, B2, -33.5))
	_trap_run(ManTrap.DOOR_TIME + 0.2)
	assert_eq(trap.state, ManTrap.State.STUCK, "a person and the cart: buzz")
	lvl.cart.reset()


func test_mantrap_panel_jammer_and_laptop() -> void:
	for tool_id in ["jammer", "laptop"]:
		_fresh()
		_at(Vector3(-4.5, B2, -37.4))
		_hold(tool_id)
		_use("mantrap_panel")
		assert_true(lvl.man_trap.door_out.open and lvl.man_trap.door_in.open, "%s: both doors held open" % tool_id)
		_trap_run(ManTrap.HOLD_TIME + 0.5)
		assert_false(lvl.man_trap.door_out.open or lvl.man_trap.door_in.open, "%s: a minute later they shut" % tool_id)


func test_mantrap_booth_override() -> void:
	var ov: ManTrapOverride = _o("mantrap_override")
	_at(Vector3(-3.5, B2, -34))
	ov.request_action_start("override:mantrap_override", 0)
	_trap_run(0.2)
	assert_true(lvl.man_trap.door_out.open and lvl.man_trap.door_in.open, "a hand on the override: both open")
	ov.request_action_end()
	_trap_run(0.2)
	assert_false(lvl.man_trap.door_out.open or lvl.man_trap.door_in.open, "let go: they shut")
	lvl.man_trap.set_guard_override(true)  # stage 3: the held-up booth guard
	_trap_run(0.2)
	assert_true(lvl.man_trap.door_in.open)


func test_mantrap_way_out_is_free() -> void:
	_at(Vector3(0, B2, -30.5))
	assert_eq(lvl.man_trap.offer(lvl.man_trap.door_in, _id()).prompt, "Press to go through (one at a time)")
	_use("mantrap_in")
	assert_true(lvl.man_trap.door_in.open, "no badge needed from the rotunda")


func test_booth_back_door_opens_from_the_booth_only() -> void:
	var d: PushBarDoor = _o("booth_door")
	_at(Vector3(-10, B2, -34))
	assert_true(d.get_interaction("booth_door", _id()).get("info_only", false), "from Stair A it's locked")
	_at(Vector3(-6, B2, -34))
	_use("booth_door")
	assert_true(d.open, "someone inside opens it")


func test_cart_hatch_laser_blinks() -> void:
	assert_true(BlinkingLaser.lit_at(0.5))
	assert_false(BlinkingLaser.lit_at(BlinkingLaser.ON_TIME + 0.5), "a dark half to crawl through")
	assert_not_null(lvl.find_child("CartHatchLaser", true, false))


# --- Layer 5: the vault door --------------------------------------------------------------

func test_vault_dial_by_ear_then_the_wheel_together() -> void:
	var door := lvl.vault_door
	assert_eq(door.lock, "dial", "seed 0: the combination")
	_at(Vector3(2, B2, -25.5))
	assert_true(door.get_interaction("vault_door", _id()).get("info_only", false))
	_crack("vault_dial")
	assert_true(door.unlocked, "cracked by ear")
	assert_false(door.open, "unlocked isn't open: the wheel")
	_at(Vector3(-1.2, B2, -25.4))
	friend.global_position = Vector3(1.2, B2, -25.4)
	_o("vault_wheel_w").request_action_start("wheel:vault_wheel_w", 0)
	door.grab_handle(2, "vault_wheel_e")
	var t := 0.0
	while not door.open and t < 20.0:
		door._physics_process(0.1)
		t += 0.1
	assert_true(door.open)
	assert_almost_eq(t, GBVaultDoor.TWO_TIME, 0.25, "two on the wheel: 4 s")


func test_vault_wheel_alone_is_slow() -> void:
	var door := lvl.vault_door
	door.unlock("keyholder")  # the branch manager knows the combination (stage 3's NPC)
	assert_true(door.unlocked)
	_at(Vector3(-1.2, B2, -25.4))
	_o("vault_wheel_w").request_action_start("wheel:vault_wheel_w", 0)
	var t := 0.0
	while not door.open and t < 30.0:
		door._physics_process(0.1)
		t += 0.1
	assert_true(door.open)
	assert_almost_eq(t, GBVaultDoor.SOLO_TIME, 0.25, "alone: three times as long")
	assert_eq(door.how, "wheel_solo")


func test_vault_dial_keyholder() -> void:
	_o("vault_dial").open_by_keyholder(_id())
	assert_true(lvl.vault_door.unlocked, "the manager opens the dial")


func test_vault_inside_release() -> void:
	_at(Vector3(0, B2, -20))
	assert_eq(lvl.vault_door.get_interaction("vault_door", _id()).prompt, "Pull the inside release")
	_use("vault_door")
	assert_true(lvl.vault_door.open, "from inside it opens, locked or not")


func test_vault_thermal_lock() -> void:
	var s := _seed_for_lock("thermal")
	assert_gt(s, 0, "a layout with the thermal lock")
	var keep := _set_aside()
	_build(s)
	_fresh()
	assert_eq(lvl.vault_door.lock, "thermal")
	_at(Vector3(2.2, B2, -25.6))
	_hold("drill")
	_drill("vault_thermal")
	assert_true(lvl.vault_door.unlocked, "drilled through")
	await _free()
	await _bring_back(keep)


func test_vault_two_keys_together() -> void:
	var s := _seed_for_lock("keys")
	assert_gt(s, 0, "a layout with the two keys")
	var keep := _set_aside()
	_build(s)
	_fresh()
	assert_eq(lvl.vault_door.lock, "keys")
	assert_true(lvl.obstacles.has("key_president") and lvl.obstacles.has("key_cabinet"), "both keys are somewhere")
	_at(Vector3(-2.4, B2, -25.4))
	assert_true(_o("vault_key_w").get_interaction("vault_key_w", _id()).get("info_only", false), "no key: nothing to turn")
	lvl.keyring.give("president_key")
	lvl.keyring.give("cabinet_key")
	heist.heist_seconds = 10.0
	_use("vault_key_w")
	assert_false(lvl.vault_door.unlocked, "one key isn't enough")
	heist.heist_seconds = 10.0 + VaultKeyhole.KEY_WINDOW + 1.0
	_at(Vector3(2.4, B2, -25.4))
	_use("vault_key_e")
	assert_false(lvl.vault_door.unlocked, "too far apart in time")
	heist.heist_seconds += 1.0
	_at(Vector3(-2.4, B2, -25.4))
	_use("vault_key_w")
	assert_true(lvl.vault_door.unlocked, "turned together")
	await _free()
	await _bring_back(keep)


func test_spur_wall_drills_into_the_vault() -> void:
	assert_true(_o("spur_wall") is DrillWall)
	_at(Vector3(-9.5, B2, -14))
	_hold("drill")
	_drill("spur_wall")
	assert_true(_o("spur_wall").open, "the long way in, with no cart")


# --- Layer 6: the bullion cage ------------------------------------------------------------

func _bars_locked() -> int:
	return lvl.cage.locked_bags.filter(func(b: Node) -> bool: return b.locked).size()


func test_cage_bolt_cutters() -> void:
	assert_eq(_bars_locked(), 8, "eight bars, locked in")
	_at(Vector3(0, B2, -13.4))
	_hold("bolt_cutters")
	assert_eq(lvl.cage.get_interaction("bullion_cage", _id()).prompt, "Cut the cage's padlock")
	_use("bullion_cage")
	assert_true(lvl.cage.open)
	assert_eq(_bars_locked(), 0, "every bar free")


func test_cage_clerk_key() -> void:
	_at(Vector3(26.5, B1, -30))
	_use("key_clerk")
	assert_true(lvl.keyring.has_key("clerk_key"), "the clerk's key from the counting room")
	_at(Vector3(0, B2, -13.4))
	_use("bullion_cage")
	assert_true(lvl.cage.open)


func test_cage_bars_through_the_bars() -> void:
	_at(Vector3(3.5, B2, -13.2))
	_use("cage_slot")
	assert_false(lvl.cage.open, "the cage stays shut")
	assert_eq(_bars_locked(), 7, "one bar out, hand to hand")
	var out := lvl.cage.locked_bags.filter(func(b: Node) -> bool: return not b.locked)
	assert_almost_eq(out[0].global_position.z, -12.7, 0.01, "it lands outside the bars")


# --- No soft-locks -------------------------------------------------------------------------

func test_every_gate_that_shuts_has_an_inside_release() -> void:
	# The time-lock gate, both man-trap doors, the vault door, the staff swing
	# doors and the day gate: from the inside each one opens.
	_at(Vector3(0, B2, -38.5))
	assert_false(_o("timelock_gate").get_interaction("timelock_gate", _id()).is_empty(), "time lock: the release")
	_at(Vector3(0, B2, -34))
	for d in ["mantrap_out", "mantrap_in"]:
		assert_eq(lvl.man_trap.offer(_o(d), _id()).get("prompt", ""), "Open this door", "%s: from inside the trap" % d)
	_at(Vector3(0, B2, -20))
	assert_eq(lvl.vault_door.get_interaction("vault_door", _id()).prompt, "Pull the inside release")
	_at(Vector3(4, B1, -41.5))
	assert_eq(_o("day_gate").get_interaction("day_gate", _id()).prompt, PushBarDoor.PUSH_TEXT, "the day gate from the lobby")
	for s: Array in GBLayers.STAFF_DOORS:
		var d: GBDoor = _o(s[0])
		_at(lvl._m(s[1]) + d.inside * 1.0)
		assert_eq(d.get_interaction(s[0], _id()).get("prompt", ""), PushBarDoor.PUSH_TEXT, "%s from the staff side" % s[0])


# --- The routes ----------------------------------------------------------------------------

func _sweep(routes: Array[Dictionary], layout_seed: int) -> void:
	for r in routes:
		var missing := ApproachCheck.open_gates(lvl, r, true)
		assert_eq(missing, [] as Array[String], "seed %d %s: its gates exist" % [layout_seed, r.get("id", r.get("job", ""))])
		await wait_physics_frames(1)
		var leg := ApproachCheck.blocked_leg(lvl, r)
		var at := "" if leg < 0 else " (blocked from %s to %s)" % [ApproachCheck.point_of(r.path[leg - 1]), ApproachCheck.point_of(r.path[leg])]
		assert_eq(leg, -1, "seed %d: %s/%s is walkable%s" % [layout_seed, r.get("layer", r.get("job", "")), r.get("id", r.get("via", "")), at])
		ApproachCheck.open_gates(lvl, r, false)
		await wait_physics_frames(1)


func test_every_layer_has_alternatives() -> void:
	var by_layer := {}
	for r in lvl.layer_routes():
		by_layer[r.layer] = by_layer.get(r.layer, 0) + 1
	for k in range(1, 7):
		assert_gte(by_layer.get(k, 0), 2, "layer %d has at least two ways through" % k)


func test_layer_routes_are_walkable() -> void:
	heist.reset_state()
	await _sweep(lvl.layer_routes(), 0)


func test_six_jobs_each_reachable_by_two_ways_in() -> void:
	var jobs := lvl.jobs()
	assert_eq(jobs.size(), 6)
	var outside := jobs.filter(func(j: Dictionary) -> bool: return j.pos.y > B2 + 2.0).size()
	assert_gte(outside, 4, "four or more of the six are outside the vault")
	var vias := {}
	for r in GBRoutes.job_routes():
		if not vias.has(r.job):
			vias[r.job] = {}
		vias[r.job][r.via] = true
		var job: Dictionary = jobs.filter(func(j: Dictionary) -> bool: return j.id == r.job)[0]
		var end: Vector3 = lvl._m(ApproachCheck.point_of(r.path[-1]))
		assert_lt(Vector2(end.x - job.pos.x, end.z - job.pos.z).length(), 1.5, "%s via %s ends at the job" % [r.job, r.via])
		assert_true(Storey.same(end, job.pos), "%s via %s: on its floor" % [r.job, r.via])
	for j in jobs:
		assert_gte(vias.get(j.id, {}).size(), 2, "%s: two ways in" % j.id)
	heist.reset_state()
	await _sweep(GBRoutes.job_routes(), 0)


func test_bond_plate_job_is_in_the_cage() -> void:
	var job: Job = heist.get_job()
	var i := lvl.jobs().map(func(j: Dictionary) -> String: return j.id).find("bond_plate")
	job.setup_index(lvl, i)
	heist._items = heist._bags + heist._tools + lvl.prop_items  # as dev_job_run does after a switch
	assert_true(job.bag.locked, "locked in the cage")
	_at(Vector3(0, B2, -13.4))
	_hold("bolt_cutters")
	_use("bullion_cage")
	assert_false(job.bag.locked, "the cage opens: the plate is free")
	job.setup_index(lvl, 0)  # back to seed 0's job
	heist._items = heist._bags + heist._tools + lvl.prop_items
	assert_false(lvl.cage.locked_bags.any(func(b) -> bool: return not is_instance_valid(b)), "no freed job item left in the cage")


func test_mirrored_layout_routes() -> void:
	var keep := _set_aside()
	_build(1)
	_fresh()
	heist.reset_state()
	await _sweep(lvl.layer_routes(), 1)
	await _sweep(GBRoutes.job_routes(), 1)
	await _free()
	await _bring_back(keep)
