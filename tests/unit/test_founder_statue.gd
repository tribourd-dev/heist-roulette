extends GutTest
## "One More Thing": the Founder's Statue (founder_statue.gd) in the real bank,
## with a real player body: grab, carry and drop; the statue's collision box on
## its carrier (and only there); the front door face-on and sideways; clang,
## wobble, steady, crash and dents; the van; Play again; what the host refuses.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const DT := 1.0 / 60.0

var heist: Node
var statue: FounderStatue
var me: CharacterBody3D  # our own peer id: we are its authority
var them: CharacterBody3D  # "777": somebody else's body
var _kinds: Array = []  # every heist_event kind since the set-up


class FakeGuard extends Node3D:
	var heard: Array[Vector3] = []

	func investigate(point: Vector3) -> void:
		heard.append(point)

	func reset() -> void:
		pass


func before_each() -> void:
	await _setup(0)


func after_each() -> void:
	for a in ["move_up", "move_down", "move_left", "move_right"]:
		Input.action_release(a)
	Network.dev_virtual_capture = false


func _setup(layout_seed: int) -> void:
	if heist != null:
		heist.players_root.free()
		heist.free()
	heist = HeistScript.new()
	heist.layout_seed = layout_seed
	add_child_autofree(heist)
	if layout_seed != 0:
		heist._swap_level("bank")
	var players := Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	_kinds = []
	heist.heist_event.connect(func(kind: String, _data: Dictionary) -> void: _kinds.append(kind))
	for g in heist.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	me = PLAYER_SCENE.instantiate()
	me.name = str(multiplayer.get_unique_id())
	me.position = Vector3(0, 0.05, -4)
	players.add_child(me)
	them = PLAYER_SCENE.instantiate()
	them.name = "777"
	them.position = Vector3(2, 0.05, -4)
	players.add_child(them)
	# Nothing here moves by itself: the tests step the two scripts by hand.
	me.set_physics_process(false)
	them.set_physics_process(false)
	them.set_process(false)  # (a remote body follows its sync buffer; ours stays put)
	heist.set_physics_process(false)
	statue = FounderStatue.of(heist)
	statue.set_physics_process(false)
	heist.start_heist()
	Network.dev_virtual_capture = true
	await wait_physics_frames(2)


func _id() -> int:
	return me.name.to_int()


## `frames` physics frames of our player and the statue (collider, bumps, host).
func _step(frames: int) -> void:
	for i in frames:
		me._physics_process(DT)
		statue._physics_process(DT)


## Host frames only, `moving` the carrier at the statue's speed or leaving them still.
func _host(seconds: float, moving := false) -> void:
	var carrier: Node3D = heist.get_player(statue.carried_by)
	for i in int(seconds / DT):
		if moving and carrier != null:
			carrier.global_position.x += FounderStatue.SPEED * DT
		statue.host_step(DT)


func _place(pos: Vector3, yaw: float) -> void:
	me.velocity = Vector3.ZERO
	me.global_position = pos
	me.rotation.y = yaw


func _carry() -> void:
	statue.carried_by = _id()
	_step(2)


# --- The statue itself --------------------------------------------------------------

func test_it_stands_on_its_plinth_by_the_front_door() -> void:
	assert_not_null(statue, "the bank has the Founder's Statue")
	assert_not_null(heist.level.find_child("StatuePlinth", true, false), "on a plinth")
	assert_almost_eq(statue.position.x, FounderStatue.PLINTH_AT.x, 0.01)
	assert_lt(Vector2(statue.position.x, statue.position.z).length(), 4.0, "near the front door")
	var bags: Array = heist.get_bags()
	for b in bags:
		if str(b.name).begins_with("Loot") or str(b.name).begins_with("Safe"):
			assert_lt(bags.find(b), bags.find(statue), "after the bank's own loot, which keeps its order")
	assert_eq(statue.get_meta("interact_id"), "item:FounderStatue")


func test_only_the_bank_has_one() -> void:
	heist._swap_level("jewelry")
	assert_null(FounderStatue.of(heist))


func test_it_is_worth_about_three_bags_and_says_so() -> void:
	assert_eq(statue.value, 7500)
	assert_eq(heist.get_interaction("item:FounderStatue", _id()).get("prompt"), "Heave up the Founder's Statue ($7,500)")
	assert_eq(heist.get_interaction("item:FounderStatue", _id()).get("time"), FounderStatue.GRAB_TIME, "a real hold, not a tap")
	assert_eq((statue.get_node("Tag") as Label3D).text, "$7,500")


func test_it_never_raises_the_score_line() -> void:
	var values: Array = []
	for b in heist.get_bags():
		if b != statue and not b.get("job") and not b.get("bonus"):  # nor other bonus loot (the gold cart, #339)
			values.append(b.value)
	assert_eq(heist.score_line(), HeistScript.score_line_for(values), "the score line is the bank's own loot")
	assert_true(statue.bonus)


func test_its_meshes_are_never_batched() -> void:
	var meshes := statue.find_children("*", "MeshInstance3D", true, false)
	assert_gt(meshes.size(), 8, "built from primitives")
	for m in meshes:
		assert_false(Arch.batchable(heist.level, m), "%s moves with the statue" % m.name)


func test_mirrored_layout_mirrors_the_plinth() -> void:
	await _setup(1)
	assert_almost_eq(statue.position.x, -FounderStatue.PLINTH_AT.x, 0.01)
	assert_almost_eq((heist.level.find_child("StatuePlinth", true, false) as Node3D).position.x, -FounderStatue.PLINTH_AT.x, 0.01)


func test_pure_helpers() -> void:
	assert_eq(FounderStatue.value_for(0), 7500)
	assert_eq(FounderStatue.value_for(1), 6000)
	assert_eq(FounderStatue.value_for(3), 3000)
	assert_eq(FounderStatue.value_for(9), 3000, "never worthless")
	assert_eq(FounderStatue.what_at(Vector3(0.3, 0, -0.9)), "door")
	assert_eq(FounderStatue.what_at(Vector3(-1.0, 0, 2.2)), "column")
	assert_eq(FounderStatue.what_at(Vector3(8, 0, -6)), "")
	assert_eq(FounderStatue.clang_text("Rook", "door"), "Rook clipped the door frame with the statue")
	assert_eq(FounderStatue.clang_text("Rook", ""), "Rook banged the statue into something")


# --- Grab, carry, drop -----------------------------------------------------------------

func test_grab_carry_and_drop() -> void:
	_place(Vector3(-3.4, 0.05, -2.9), PI)
	heist.request_interact("item:FounderStatue")
	assert_eq(statue.carried_by, _id(), "grabbed off the plinth")
	assert_true(heist.carrying_heavy(_id()), "no sprint, no jump")
	assert_eq(heist.carry_speed(_id(), 3.4), FounderStatue.SPEED)
	assert_lt(FounderStatue.SPEED, 3.4, "slower than any bag")
	assert_true(heist.get_interaction("item:Loot0", _id()).is_empty(), "hands full")
	_step(2)
	statue._process(DT)
	assert_almost_eq(statue.global_position.z, me.global_position.z + 0.55, 0.01, "held across the chest, in front")
	assert_almost_eq(statue.rotation.y, me.rotation.y, 0.001, "wide axis across the carrier's facing")
	heist.request_drop()
	_step(2)
	assert_eq(statue.carried_by, 0)
	assert_true(statue.is_pickable(), "pickable again where it lies")
	assert_almost_eq(statue.global_position.y, 0.25, 0.05, "on the floor")
	assert_lt(Vector2(statue.global_position.x - me.global_position.x, statue.global_position.z - me.global_position.z).length(), 1.0)
	assert_almost_eq(statue.lie_yaw, me.rotation.y, 0.001, "lying the way it was held")


func test_only_one_carrier_at_a_time() -> void:
	statue.carried_by = 777
	assert_true(heist.get_interaction("item:FounderStatue", _id()).is_empty(), "taken")


func test_it_cannot_be_thrown() -> void:
	_carry()
	heist.request_throw()
	assert_eq(statue.carried_by, _id())
	assert_false(statue.flying)


func test_carrier_walks_at_statue_speed() -> void:
	_place(Vector3(0, 0.05, -5), 0.0)
	_carry()
	_place(Vector3(0, 0.05, 20), 0.0)  # the open street
	_step(2)
	Input.action_press("move_down")
	_step(60)
	assert_almost_eq(Vector2(me.velocity.x, me.velocity.z).length(), FounderStatue.SPEED, 0.05)


# --- The collider ----------------------------------------------------------------------

func test_collider_only_while_carried_and_only_on_the_carrier() -> void:
	assert_false(me.has_node(FounderStatue.COLLIDER_NAME), "nothing before the grab")
	_carry()
	var col := me.get_node_or_null(FounderStatue.COLLIDER_NAME) as CollisionShape3D
	assert_not_null(col, "the carrier's own body gets the statue's box")
	assert_false(col.disabled)
	assert_eq((col.shape as BoxShape3D).size.x, FounderStatue.WIDTH)
	assert_false(them.has_node(FounderStatue.COLLIDER_NAME))
	heist.request_drop()
	_step(2)
	await wait_physics_frames(1)
	assert_false(me.has_node(FounderStatue.COLLIDER_NAME), "gone with the statue")
	# Carried by somebody else's body: their machine adds it, not ours.
	statue.carried_by = 777
	_step(3)
	assert_false(them.has_node(FounderStatue.COLLIDER_NAME), "never on a body we don't move")
	assert_false(me.has_node(FounderStatue.COLLIDER_NAME))


func test_collider_goes_when_caught_and_on_play_again() -> void:
	_carry()
	heist.cuff(_id())
	_step(2)
	await wait_physics_frames(1)
	assert_false(me.has_node(FounderStatue.COLLIDER_NAME), "caught: dropped")
	heist.cuffed_ids = PackedInt32Array()
	_carry()
	heist.reset_state()
	_step(2)
	await wait_physics_frames(1)
	assert_false(me.has_node(FounderStatue.COLLIDER_NAME), "Play again")


func test_collider_goes_with_the_level() -> void:
	_carry()
	heist._swap_level("jewelry")
	await wait_physics_frames(2)
	assert_false(me.has_node(FounderStatue.COLLIDER_NAME), "a new target: no box left on the carrier")


# --- The front door ----------------------------------------------------------------------

func test_face_on_is_blocked_at_the_door_and_sideways_passes() -> void:
	for layout_seed in [0, 1]:
		if layout_seed != 0:
			await _setup(layout_seed)
		# Without the statue the door is just a door.
		_place(Vector3(0, 0.05, -3.2), PI)
		Input.action_press("move_up")
		_step(120)
		Input.action_release("move_up")
		assert_gt(me.global_position.z, 1.0, "seed %d: empty-handed, straight out" % layout_seed)
		# Face on: 3 m of statue, 2.1 m of door.
		_place(Vector3(0, 0.05, -3.2), PI)
		_carry()
		Input.action_press("move_up")
		_step(240)
		Input.action_release("move_up")
		assert_lt(me.global_position.z, -0.6, "seed %d: face-on, the frame stops it" % layout_seed)
		assert_eq(_kinds.count("statue_clang"), 1, "seed %d: and it clanged, once" % layout_seed)
		assert_eq(statue.dents, 0, "seed %d: leaning on the frame isn't a second bump" % layout_seed)
		# Stuck? Back out the way you came.
		Input.action_press("move_down")
		_step(60)
		Input.action_release("move_down")
		assert_lt(me.global_position.z, -2.0, "seed %d: backing out always works" % layout_seed)
		_host(3.0)
		# Sideways: facing along the wall, the statue along the door's axis.
		_place(Vector3(0.3, 0.05, -2.2), PI / 2.0)
		_step(2)
		Input.action_press("move_left")
		for i in 300:
			if me.global_position.z >= 3.2:
				break
			_step(1)
		Input.action_release("move_left")
		assert_gt(me.global_position.z, 3.0, "seed %d: sideways, out past the portico columns" % layout_seed)
		assert_eq(_kinds.count("statue_clang"), 1, "seed %d: without touching anything" % layout_seed)
		assert_eq(statue.carried_by, _id())
		# And on into the van zone, still sideways.
		Input.action_press("move_left")
		for i in 120:
			if heist.in_van_zone(me.global_position):
				break
			_step(1)
		Input.action_release("move_left")
		assert_true(heist.in_van_zone(me.global_position), "seed %d: a route to the van" % layout_seed)
		assert_eq(_kinds.count("statue_clang"), 1, "seed %d: all the way without a clang" % layout_seed)


func test_face_on_between_the_portico_columns_is_blocked_too() -> void:
	_place(Vector3(0, 0.05, 0.9), 0.0)  # outside, back to the door, facing the bank
	_carry()
	Input.action_press("move_down")  # backwards towards the van
	_step(240)
	Input.action_release("move_down")
	assert_lt(me.global_position.z, 3.0, "2.8 m between the columns: not face-on")
	assert_eq(_kinds.count("statue_clang"), 1, "a clang off the columns")


func test_turning_stops_at_the_frame_and_is_free_in_the_open() -> void:
	_place(Vector3(0, 0.05, 20), 0.0)
	_carry()
	assert_almost_eq(FounderStatue.gate_turn(me, 1.0), 1.0, 0.001, "open street: turn as you like")
	# In the doorway, sideways: the frame is in the way of turning face-on.
	_place(Vector3(0.3, 0.05, 0.0), PI / 2.0)
	_step(1)
	var turned := FounderStatue.gate_turn(me, PI / 2.0)
	assert_lt(absf(turned), PI / 2.0 - 0.3, "the jambs stop the turn short of face-on")
	me.rotate_y(turned)
	assert_false(statue._overlaps(me, FounderStatue._yaw_xf(me)), "and the box is never left inside the wall")
	assert_almost_eq(FounderStatue.gate_turn(me, -turned), -turned, 0.001, "turning back is always free")
	# Nobody else's turns are touched.
	assert_eq(FounderStatue.gate_turn(them, 2.0), 2.0)


func test_a_fast_swing_into_a_wall_clangs_and_a_slow_one_does_not() -> void:
	# Facing east along the south wall: the statue's far end is 0.3 m off it.
	_place(Vector3(6, 0.05, -1.95), -PI / 2.0)
	_carry()
	for i in 10:
		FounderStatue.gate_turn(me, 0.002)
		_step(1)
	assert_false(statue.wobbling, "easing it round: no clang")
	_host(1.0)
	for i in 4:
		me.rotate_y(FounderStatue.gate_turn(me, -0.3))
		_step(1)
	assert_true(statue.wobbling, "swung into the wall")
	assert_false(statue._overlaps(me, FounderStatue._yaw_xf(me)), "pushed back, not through")


func test_grabbing_where_it_does_not_fit_steps_the_carrier_clear() -> void:
	# By the plinth's side, facing along the wall: the box would be in the wall.
	_place(Vector3(-1.9, 0.05, -0.9), PI / 2.0)
	var before := me.global_position
	statue.carried_by = _id()
	_step(3)
	var col := me.get_node(FounderStatue.COLLIDER_NAME) as CollisionShape3D
	assert_false(col.disabled, "room was found")
	assert_gt(me.global_position.distance_to(before), 0.2, "by stepping away from the wall")
	assert_lt(me.global_position.distance_to(before), FounderStatue.ROOM_REACH + 0.1)
	assert_false(statue._overlaps(me, FounderStatue._yaw_xf(me)))


# --- Clang, wobble, steady, crash ------------------------------------------------------

func test_clang_wobble_then_recover_by_stopping() -> void:
	_carry()
	var guard := FakeGuard.new()
	add_child_autofree(guard)
	guard.global_position = statue.global_position + Vector3(6, 0, 0)
	heist._guards = [guard]
	watch_signals(heist)
	assert_eq(statue.bump(_id(), 2.0), "clang")
	assert_true(statue.wobbling)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["statue_clang", {"by": _id(), "what": ""}])
	assert_eq(guard.heard.size(), 1, "a guard 6 m away hears the clang")
	_host(0.3)
	assert_true(statue.wobbling, "a beat to react")
	_host(0.5)
	assert_false(statue.wobbling, "standing still steadies it")
	assert_eq(statue.dents, 0)
	assert_eq(statue.carried_by, _id(), "still in hand")
	heist._guards = []


func test_wobble_lasts_about_two_seconds_on_the_move() -> void:
	_carry()
	_place(Vector3(-10, 0.05, 20), 0.0)
	statue.host_step(DT)
	statue.bump(_id(), 2.0)
	_host(1.5, true)
	assert_true(statue.wobbling, "still wobbling while you keep walking")
	_host(0.8, true)
	assert_false(statue.wobbling, "it settles in the end")


func test_teammate_steadies_it_at_once() -> void:
	_carry()
	statue.bump(_id(), 2.0)
	assert_eq(statue.get_interaction("item:FounderStatue", 777).get("prompt"), "Steady the statue")
	assert_eq(statue.get_interaction("item:FounderStatue", 777).get("time"), 0.0, "a press, not a hold")
	assert_true(statue.get_interaction("item:FounderStatue", _id()).is_empty(), "not the carrier's own hand")
	assert_eq(FounderStatue.retarget(heist, "player:%d" % _id(), 777), "item:FounderStatue", "E on the carrier counts")
	assert_eq(FounderStatue.retarget(heist, "player:%d" % _id(), _id()), "player:%d" % _id())
	assert_false(statue.steady(_id()), "the carrier can't steady it by asking")
	them.global_position = me.global_position + Vector3(30, 0, 0)
	assert_false(statue.steady(777), "too far away")
	assert_true(statue.wobbling)
	them.global_position = me.global_position + Vector3(1.5, 0, 0)
	watch_signals(heist)
	assert_true(statue.steady(777))
	assert_false(statue.wobbling, "steady at once")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["statue_steadied", {"by": 777, "carrier": _id()}])
	assert_true(statue.get_interaction("item:FounderStatue", 777).is_empty(), "nothing to steady now")
	assert_eq(FounderStatue.retarget(heist, "player:%d" % _id(), 777), "player:%d" % _id(), "E on the carrier is a grab again")


func test_a_caught_teammate_cannot_steady() -> void:
	_carry()
	statue.bump(_id(), 2.0)
	them.global_position = me.global_position + Vector3(1.5, 0, 0)
	heist.cuffed_ids.append(777)
	assert_false(statue.steady(777))
	assert_true(statue.get_interaction("item:FounderStatue", 777).is_empty())


func test_second_bump_while_wobbling_is_a_crash_with_a_dent() -> void:
	_place(Vector3(0, 0.05, -4), PI)
	_carry()
	var guard := FakeGuard.new()
	add_child_autofree(guard)
	guard.global_position = statue.global_position + Vector3(14, 0, 0)
	heist._guards = [guard]
	statue.bump(_id(), 2.0)
	assert_eq(guard.heard.size(), 0, "14 m: out of a clang's earshot")
	_host(0.6, true)
	watch_signals(heist)
	assert_eq(statue.bump(_id(), 2.0), "crash")
	assert_eq(guard.heard.size(), 1, "a crash carries twice as far")
	assert_eq(statue.dents, 1)
	assert_eq(statue.value, 6000, "a dent off the price")
	assert_eq(statue.carried_by, 0, "it slipped")
	assert_false(statue.wobbling)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["statue_crashed", {"by": _id(), "value": 6000, "dents": 1}])
	assert_almost_eq(statue.global_position.y, 0.25, 0.05, "on the floor")
	assert_lt(statue.global_position.distance_to(me.global_position), 1.0, "where it fell")
	assert_true(statue.is_pickable(), "pickable again")
	assert_eq(heist.get_interaction("item:FounderStatue", _id()).get("prompt"), "Heave up the Founder's Statue ($6,000)", "the new value shows")
	assert_eq((statue.get_node("Tag") as Label3D).text, "$6,000")
	heist._guards = []


func test_value_has_a_floor() -> void:
	for i in 5:
		_carry()
		statue.bump(_id(), 2.0)
		_host(0.5, true)
		statue.bump(_id(), 2.0)
		_host(0.5)
	assert_eq(statue.dents, 5)
	assert_eq(statue.value, FounderStatue.MIN_VALUE, "dented five times, still worth carrying")


func test_drop_mid_wobble() -> void:
	_carry()
	statue.bump(_id(), 2.0)
	heist.request_drop()
	_step(2)
	assert_eq(statue.carried_by, 0, "G always puts it down")
	assert_false(statue.wobbling, "and that ends the wobble")
	assert_eq(statue.dents, 0, "no dent for a drop")
	assert_true(statue.is_pickable())
	assert_true(heist.is_active(), "the heist goes on")
	assert_eq(statue.bump(_id(), 2.0), "", "nothing to bump on the floor")


# --- What the host refuses ---------------------------------------------------------------

func test_host_refuses_bumps_from_anyone_but_the_carrier() -> void:
	_carry()
	assert_eq(statue.bump(777, 5.0), "", "a bystander can't clang it")
	assert_false(statue.wobbling)
	statue.bump(_id(), 2.0)
	_host(0.6, true)
	assert_eq(statue.bump(777, 5.0), "", "nor crash it")
	assert_eq(statue.dents, 0)
	assert_eq(statue.carried_by, _id())


func test_host_rate_limits_bumps() -> void:
	_carry()
	assert_eq(statue.bump(_id(), 2.0), "clang")
	assert_eq(statue.bump(_id(), 2.0), "", "the same hit reported twice is one hit")
	_host(0.2, true)
	assert_eq(statue.bump(_id(), 2.0), "", "still inside the gap")
	assert_eq(statue.dents, 0)
	_host(0.3, true)
	assert_eq(statue.bump(_id(), 2.0), "crash", "a real second hit")


func test_host_refuses_soft_and_bogus_bumps() -> void:
	_carry()
	assert_eq(statue.bump(_id(), 0.4), "", "a nudge isn't a bump")
	assert_eq(statue.bump(_id(), NAN), "")
	assert_eq(statue.bump(_id(), -3.0), "")
	assert_false(statue.wobbling)
	heist.state = HeistScript.State.STAGING
	assert_eq(statue.bump(_id(), 2.0), "", "not outside a heist")


func test_host_checks_the_fit_itself() -> void:
	# Somebody else's body (their machine should keep the box out of the wall),
	# standing where the statue is half inside the door frame.
	them.global_position = Vector3(0, 0.05, -0.6)
	them.rotation.y = PI
	statue.carried_by = 777
	_host(0.3)
	assert_eq(statue.carried_by, 777, "a moment of lag is forgiven")
	_host(0.5)
	assert_eq(statue.carried_by, 0, "inside the wall for good: it slips")
	assert_eq(statue.dents, 1)
	# In the open, the same carrier keeps it.
	them.global_position = Vector3(0, 0.05, -4)
	statue.carried_by = 777
	_host(2.0)
	assert_eq(statue.carried_by, 777)


# --- The van, the results, Play again ----------------------------------------------------

func test_securing_at_the_van_adds_its_value() -> void:
	_carry()
	statue.bump(_id(), 2.0)
	_host(0.5, true)
	statue.bump(_id(), 2.0)  # one dent on the way
	_carry()
	_place(Vector3(0, 0.05, 5.5), 0.0)
	them.global_position = Vector3(1.5, 0.05, 5.5)  # short of the score line: everyone aboard to leave
	watch_signals(heist)
	heist._physics_process(DT)
	statue.host_step(DT)
	assert_true(statue.secured)
	assert_eq(heist.cash, 6000, "the dented value is what counts")
	assert_eq(statue.carried_by, 0)
	assert_false(statue.is_pickable())
	assert_gt(statue.global_position.z, 7.0, "jammed in the van's back doors")
	assert_lt(statue.global_position.y, 2.0, "not stacked on the roof")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["statue_secured", {"by": _id(), "value": 6000, "dents": 1}])
	assert_eq(I18n.show(statue.result_line()), "The Founder's Statue: $6,000, dented once")
	_step(2)
	await wait_physics_frames(1)
	assert_false(me.has_node(FounderStatue.COLLIDER_NAME))
	heist.request_interact("van")
	assert_eq(heist.state, HeistScript.State.ESCAPED)
	assert_string_contains(I18n.show(heist.result_text), "The Founder's Statue: $6,000, dented once")


func test_statue_alone_is_not_the_biggest_bag() -> void:
	_carry()
	_place(Vector3(0, 0.05, 5.5), 0.0)
	watch_signals(heist)
	heist._physics_process(DT)
	var most := 0
	for b in heist.get_bags():
		if b != statue:
			most = maxi(most, b.value)
	assert_signal_emitted_with_parameters(heist, "heist_event", ["bag_secured",
		{"by": _id(), "bag": "FounderStatue", "kind": "statue", "value": 7500, "max_value": most}], 0)


func test_result_lines() -> void:
	assert_eq(statue.result_line(), "", "never touched: not mentioned")
	_carry()
	statue.host_step(DT)
	heist.request_drop()
	assert_eq(I18n.show(statue.result_line()), "The Founder's Statue: left behind")
	statue.dents = 2
	assert_eq(I18n.show(statue.result_line()), "The Founder's Statue: left behind, dented 2 times")
	statue.secured = true
	assert_eq(I18n.show(statue.result_line()), "The Founder's Statue: $4,500, dented 2 times")
	statue.dents = 0
	assert_eq(I18n.show(statue.result_line()), "The Founder's Statue: $7,500, not a scratch on it")


func test_leaving_without_it_is_fine() -> void:
	heist._bags[0].carried_by = _id()
	_place(Vector3(0, 0.05, 5.5), 0.0)
	for i in 4:
		heist._physics_process(DT)
		if heist.cash < heist.score_line():
			for b in heist.get_bags():
				if b != statue and not b.secured and b.kind == "vault":
					b.carried_by = _id()
					break
	assert_gte(heist.cash, heist.score_line())
	them.global_position = Vector3(1, 0.05, 5.5)  # a duo leaves together (#378)
	heist.request_interact("van")
	assert_eq(heist.state, HeistScript.State.ESCAPED)
	assert_true(heist.haul_ok(), "the statue was never needed")
	assert_false(I18n.show(heist.result_text).contains("Statue"))


func test_reset_on_play_again() -> void:
	_carry()
	statue.bump(_id(), 2.0)
	_host(0.5, true)
	statue.bump(_id(), 2.0)
	assert_eq(statue.dents, 1)
	heist.reset_state()
	assert_eq(statue.position, statue.home, "back on the plinth")
	assert_eq(statue.dents, 0)
	assert_eq(statue.value, FounderStatue.BASE_VALUE)
	assert_false(statue.wobbling)
	assert_false(statue.secured)
	assert_eq(statue.lie_yaw, 0.0)
	assert_eq(statue.carried_by, 0)
	assert_eq(statue.result_line(), "")
	# And after being secured.
	heist.start_heist()
	_carry()
	_place(Vector3(0, 0.05, 5.5), 0.0)
	heist._physics_process(DT)
	assert_true(statue.secured)
	heist.reset_state()
	assert_false(statue.secured)
	assert_eq(statue.position, statue.home)
	assert_eq(heist.cash, 0)


# --- Dev flag -----------------------------------------------------------------------------

func test_one_more_thing_prefills_the_score_line_and_spawns_in_the_hall() -> void:
	assert_eq(heist.cash, 0)
	var cash := DevStatueRun.prefill(heist)
	assert_gte(cash, heist.score_line(), "the crew could already leave")
	assert_true(heist.haul_ok())
	assert_false(statue.secured, "the statue is the one more thing")
	for i in 4:
		var at := DevStatueRun.hall_spawn(i)
		var pos: Vector3 = at.pos
		assert_true(pos.z < -1.0 and pos.z > -9.0 and absf(pos.x) < 14.0, "spawn %d is in the hall" % i)
		assert_lt(pos.distance_to(statue.global_position), 6.0, "by the statue")
		var facing := -Basis(Vector3.UP, float(at.yaw)).z
		assert_gt(facing.dot((statue.global_position - pos).normalized()), 0.7, "facing it")
