extends GutTest
## Desert Chemical Supply (#259, big maps spec section 5): the homage map. Its
## storeys and ways in, the thermal charge on the roll-up doors (quiet but
## bright), the drums and the hand truck, the alarmed front door, and its variants.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")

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
	heist._swap_level("chemical")
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	_freeze_npcs()


func _freeze_npcs() -> void:
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-38, 0, -58)  # parked in the pallet yard's far corner
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.level.cameras:
		c.process_mode = Node.PROCESS_MODE_DISABLED


func _id() -> int:
	return me.name.to_int()


func _hold(id: String) -> void:
	for t in heist.get_tools():
		t.carried_by = _id() if t.tool_id == id else (0 if t.carried_by == _id() else t.carried_by)


func _door(id: String) -> RollUpDoor:
	return heist.level.obstacles[id]


func _outside(o: Node3D) -> void:
	me.global_position = Vector3(o.global_position.x, 0.1, o.global_position.z + 1.2)


func _burn(door: RollUpDoor, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		door._physics_process(0.1)
		t += 0.1


# --- The map ------------------------------------------------------------------------

func test_registered_but_not_in_the_demo() -> void:
	assert_true("chemical" in Levels.ORDER)
	assert_false("chemical" in Demo.LEVELS)
	assert_eq(I18n.t(heist.level.display_name()), "Desert Chemical Supply")
	assert_gt(SabotageTasks.for_level("chemical").size(), 5)
	assert_almost_eq(heist.level.lowest_floor(), ChemicalLevel.B, 0.01, "the basement is the lowest floor")


func test_four_levels_and_ways_in_across_them() -> void:
	var aps: Array[Dictionary] = heist.level.approaches()
	assert_gte(aps.size(), 4)
	var storeys := {}
	for a in aps:
		for item in a.path:
			storeys[Storey.of(ApproachCheck.point_of(item).y)] = true
	for k in [-1, 0, 1, 2]:
		assert_true(storeys.has(k), "a way in passes storey %d" % k)


func test_every_gate_blocks_its_way_in() -> void:
	# Each gate on its own: with every other gate of the approach open, shutting
	# this one blocks it (no gate is decoration).
	await wait_physics_frames(2)
	var lvl: Level = heist.level
	for a in lvl.approaches():
		for gate: String in a.gates:
			ApproachCheck.open_gates(lvl, a, true)
			ApproachCheck.open_gates(lvl, {"gates": [gate]}, false)
			await wait_physics_frames(1)
			assert_gt(ApproachCheck.blocked_leg(lvl, a), 0, "%s: %s shut blocks it" % [a.id, gate])
			ApproachCheck.open_gates(lvl, a, false)


func test_npcs_stay_few() -> void:
	assert_eq(heist._guards.size(), 1, "Normal: one guard walking the yard")
	assert_eq(heist.get_civilians().size(), 1, "and the night watchman")
	assert_true(heist.get_civilians()[0].staff, "his key card can be cloned")
	assert_true(heist.get_civilians()[0].has_phone, "and he has the site's only mobile")
	var route: Array[Vector3] = heist.level.extra_guard_route()
	var heights := {}
	for p in route:
		heights[Storey.of(p.y)] = true
	assert_eq(heights.size(), 2, "Hard's inside guard patrols the floor and the mezzanine")


func test_gatehouse_front_is_public_the_rest_staff_only() -> void:
	var lvl: Level = heist.level
	assert_false(lvl.is_restricted(lvl._m(Vector3(-9, 0, -3.5))), "the hatch")
	assert_false(lvl.is_restricted(lvl._m(Vector3(10, 0, 5))), "the street")
	for p in [Vector3(-9, 0, -6.5), Vector3(0, 0, -10), Vector3(0, 0, -30), Vector3(30, ChemicalLevel.UP, -20),
			Vector3(20, ChemicalLevel.ROOF, -30), Vector3(-10, ChemicalLevel.B, -15), Vector3(39, ChemicalLevel.UP, -31)]:
		assert_true(lvl.is_restricted(lvl._m(p)), "%s is staff only" % p)


# --- The thermal charge -----------------------------------------------------------------

func test_the_door_needs_a_tool_from_outside() -> void:
	var d := _door("rollup_e")
	_outside(d)
	var info: Dictionary = d.get_interaction("rollup_e", _id())
	assert_true(info.get("info_only", false))
	_hold("thermal_charge")
	assert_eq(d.get_interaction("rollup_e", _id()).time, RollUpDoor.PLACE_TIME)
	_hold("drill")
	assert_eq(d.get_interaction("rollup_e", _id()).time, RollUpDoor.DRILL_TIME)


func test_the_charge_burns_through_quietly() -> void:
	var d := _door("rollup_e")
	_outside(d)
	_hold("thermal_charge")
	watch_signals(heist)
	d.request_interact("rollup_e")
	assert_true(d.is_burning())
	assert_false(d.open, "it burns first")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["thermal_charge_lit", {"by": _id(), "door": "rollup_e"}])
	assert_true(d.get_interaction("rollup_e", _id()).get("info_only", false), "nothing to do while it burns")
	_burn(d, RollUpDoor.BURN_TIME + 0.2)
	assert_true(d.open, "the lock is slag")
	assert_false(heist.is_alarm(), "nobody saw it")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["rollup_burned", {"by": _id(), "door": "rollup_e", "spot": "RollUpEast"}])
	heist.reset_state()
	assert_false(d.open)
	assert_false(d.is_burning())


func test_a_camera_that_sees_the_glow_raises_the_alarm() -> void:
	await wait_physics_frames(2)
	var d := _door("rollup_w")  # the dock camera watches the west door on seed 0
	var cam = heist.level.cameras.filter(func(c: Node) -> bool: return c.name == "CamDock")[0]
	cam.rotation.y = cam.base_yaw
	await wait_physics_frames(1)
	assert_true(cam.sees_point(d.glow_point()), "the dock camera has the west door in view")
	_outside(d)
	_hold("thermal_charge")
	d.request_interact("rollup_w")
	_burn(d, RollUpDoor.NOTICE_TIME * 2.0)
	assert_true(heist.is_alarm(), "bright: the camera caught it")
	assert_eq(heist.alarm_reason, RollUpDoor.CAMERA_ALARM_TEXT)
	assert_eq(HeistLog.alarm_source(heist.alarm_reason), "camera")


func test_cameras_off_and_the_glow_goes_unseen() -> void:
	await wait_physics_frames(2)
	var d := _door("rollup_w")
	heist.cameras_on = false  # the panel's been done
	_outside(d)
	_hold("thermal_charge")
	d.request_interact("rollup_w")
	_burn(d, RollUpDoor.BURN_TIME + 0.2)
	assert_true(d.open)
	assert_false(heist.is_alarm())


func test_a_guard_who_sees_the_glow_comes_over_then_calls_it() -> void:
	await wait_physics_frames(2)
	var d := _door("rollup_e")
	var g = heist._guards[0]
	g.global_position = heist.level._m(Vector3(14, 0, -8))
	g.rotation.y = 0.0  # facing north, at the door
	await wait_physics_frames(1)
	assert_true(g.sees(d.glow_point()))
	_outside(d)
	_hold("thermal_charge")
	d.request_interact("rollup_e")
	d._physics_process(0.1)
	assert_true(g.searching, "he walks over to look")
	_burn(d, RollUpDoor.NOTICE_TIME * 2.0)
	assert_true(heist.is_alarm())
	assert_eq(HeistLog.alarm_source(heist.alarm_reason), "guard")


func test_the_drill_is_loud_and_inside_opens_by_hand() -> void:
	var d := _door("rollup_e")
	_outside(d)
	_hold("drill")
	var g = heist._guards[0]
	g.global_position = d.global_position + Vector3(0, -1.75, 8)
	d.request_interact("rollup_e")
	assert_true(d.open)
	assert_true(g.is_investigating(), "heard")
	var w := _door("rollup_w")
	_hold("")
	me.global_position = Vector3(w.global_position.x, 0.1, w.global_position.z - 1.2)
	assert_eq(w.get_interaction("rollup_w", _id()).time, RollUpDoor.RAISE_TIME, "from inside: raise it by hand")
	w.request_interact("rollup_w")
	assert_true(w.open)


func test_the_front_door_alarm() -> void:
	var f: KeycardDoor = heist.level.obstacles["front_door"]
	me.global_position = Vector3(f.global_position.x, 0.1, f.global_position.z + 1.0)
	f.request_interact("front_door")
	assert_true(f.open)
	assert_true(heist.is_alarm(), "smashed in: the alarm")
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	_hold("keycard_cloner")
	var cloner = heist.carried_item(_id())
	cloner.card = true
	f.request_interact("front_door")
	assert_true(f.open)
	assert_false(heist.is_alarm(), "a cloned card opens it quietly")


# --- Drums and the hand truck -------------------------------------------------------------

func test_drums_are_the_heaviest_loot() -> void:
	assert_lt(HandTruck.DRUM_SPEED, PlayerScript.CARRY_SPEED, "a drum by hand: a crawl")
	assert_gt(HandTruck.SPEED, PlayerScript.CARRY_SPEED, "on the hand truck: near walking pace")
	assert_lt(HandTruck.SPEED, PlayerScript.WALK_SPEED)
	var drums: Array = heist.level.bags.filter(func(b: Node) -> bool: return b.kind == "drum")
	assert_eq(drums.size(), 5, "four in the cage, one in the basement")
	var drum = drums[0]
	drum.carried_by = _id()
	assert_true(heist.carrying_heavy(_id()))
	assert_eq(heist.carry_speed(_id(), PlayerScript.CARRY_SPEED), HandTruck.DRUM_SPEED)


func test_the_hand_truck_rolls_a_drum_and_lets_go() -> void:
	var truck: HandTruck = heist.level.obstacles["hand_truck"]
	me.global_position = truck.global_position + Vector3(0, 0, 1.0)
	assert_eq(truck.get_interaction("hand_truck", _id()).time, HandTruck.GRAB_TIME)
	watch_signals(heist)
	truck.request_interact("hand_truck")
	assert_eq(truck.pushed_by, _id())
	assert_true(heist.pushing_truck(_id()))
	assert_true(heist.carrying_heavy(_id()), "no sprint or jump while wheeling it")
	var drum = heist.level.bags.filter(func(b: Node) -> bool: return b.kind == "drum")[0]
	drum.carried_by = _id()
	assert_eq(heist.carry_speed(_id(), PlayerScript.CARRY_SPEED), HandTruck.SPEED, "the drum rides the truck")
	me.global_position += Vector3(3, 0, 0)
	truck._physics_process(0.1)
	assert_lt(Vector2(truck.global_position.x - me.global_position.x, truck.global_position.z - me.global_position.z).length(), 1.0,
		"it follows")
	heist.request_drop()
	assert_eq(drum.carried_by, 0, "G drops the drum first")
	assert_eq(truck.pushed_by, _id(), "and keeps the truck")
	heist.request_drop()
	assert_eq(truck.pushed_by, 0, "then G lets go")
	assert_signal_emitted(heist, "heist_event")


func test_the_hand_truck_wont_take_stairs() -> void:
	var truck: HandTruck = heist.level.obstacles["hand_truck"]
	me.global_position = truck.global_position + Vector3(0, 0, 1.0)
	truck.request_interact("hand_truck")
	me.global_position += Vector3(0, 1.0, -1.0)  # halfway up a flight
	truck._physics_process(0.1)
	assert_eq(truck.pushed_by, 0, "parked at the bottom")
	assert_almost_eq(truck.global_position.y, 0.0, 0.01, "on its own floor")


func test_the_hand_truck_lets_go_when_caught_and_resets() -> void:
	var truck: HandTruck = heist.level.obstacles["hand_truck"]
	var home := truck.global_position
	me.global_position = truck.global_position + Vector3(0, 0, 1.0)
	truck.request_interact("hand_truck")
	me.global_position += Vector3(2, 0, 0)
	truck._physics_process(0.1)
	heist.cuffed_ids = PackedInt32Array([_id()])
	truck._physics_process(0.1)
	assert_eq(truck.pushed_by, 0)
	heist.reset_state()
	assert_eq(truck.global_position, home, "Play again: back on the loading bay")


func test_a_drum_cant_be_thrown() -> void:
	var drum = heist.level.bags.filter(func(b: Node) -> bool: return b.kind == "drum")[0]
	var at: Vector3 = drum.global_position
	drum.carried_by = _id()
	heist.request_throw()
	assert_eq(drum.carried_by, _id(), "still in your arms")
	assert_false(drum.flying)
	assert_eq(at, drum.home)


func test_the_truck_only_speeds_up_a_drum() -> void:
	var truck: HandTruck = heist.level.obstacles["hand_truck"]
	me.global_position = truck.global_position + Vector3(0, 0, 1.0)
	truck.request_interact("hand_truck")
	var drawer = heist.level.bags.filter(func(b: Node) -> bool: return b.kind == "drawer")[0]
	drawer.carried_by = _id()
	assert_eq(heist.carry_speed(_id(), PlayerScript.CARRY_SPEED), PlayerScript.CARRY_SPEED, "other loot: the usual pace")


func test_the_truck_parks_short_of_a_wall() -> void:
	await wait_physics_frames(2)
	var truck: HandTruck = heist.level.obstacles["hand_truck"]
	me.global_position = heist.level._m(Vector3(3.5, 0, -16.6))  # backed up to the south wall
	truck.global_position = me.global_position
	truck.grab(_id())
	truck.global_position = heist.level._m(Vector3(3.5, 0, -15.6))  # drawn into the wall
	truck.let_go("dropped")
	assert_gt(truck.global_position.z, -16.6, "between the pusher and the wall")
	assert_lt(truck.global_position.z, -16.15, "parked inside the building, short of the wall's face")


func test_a_tool_in_hand_and_no_truck() -> void:
	var truck: HandTruck = heist.level.obstacles["hand_truck"]
	me.global_position = truck.global_position + Vector3(0, 0, 1.0)
	_hold("drill")
	assert_true(truck.get_interaction("hand_truck", _id()).get("info_only", false))


# --- Variants ---------------------------------------------------------------------------

func test_variants_change_the_ways_in() -> void:
	var lane := {}
	var cam := {}
	var yard := {}
	for s in [2, 4, 6, 8, 10, 12, 14, 16]:
		heist.layout_seed = s
		heist._swap_level("chemical")
		lane[heist.level.obstacles.has("lane_gate")] = true
		for c in heist.level.cameras:
			if c.name == "CamDock":
				cam[snappedf(c.global_position.x, 0.5)] = true
		yard[heist._guards[0].waypoints[0]] = true
	assert_eq(lane.size(), 2, "the lane is sometimes chained")
	assert_eq(cam.size(), 2, "the dock camera watches either door")
	assert_eq(yard.size(), 2, "two yard patrols")
