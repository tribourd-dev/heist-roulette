extends GutTest
## The informant's evidence missions (#514): two from the pool of five, never
## two of a kind, each done on its host-side event and not on a near miss
## (wrong peer, out of range, out of sight, wrong state). Progress reaches the
## saboteur only, never a synced var.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const B := 4242


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


class FakeRoles extends Node:
	var sab := 0

	func _ready() -> void:
		add_to_group("roles")

	func saboteur_id() -> int:
		return sab


var heist
var me: FakePlayer
var other: FakePlayer
var roles: FakeRoles
var inf: Informant


func before_each() -> void:
	roles = FakeRoles.new()
	add_child_autofree(roles)
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	other = FakePlayer.new()
	other.name = str(B)
	heist.players_root.add_child(other)
	roles.sab = _id()
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-30, 0, 30)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	inf = heist.get_informant()
	await wait_physics_frames(1)  # the heist's own deal (deferred) first, then each test's


func _id() -> int:
	return me.name.to_int()


## Deal exactly `ids` to the saboteur (the deal itself is random).
func _give(ids: Array) -> void:
	inf.deal(_id(), RandomNumberGenerator.new())
	inf._missions.clear()
	for id in ids:
		inf._missions.append(id)
	inf._tell()


func _bag() -> Node3D:
	for b in heist.get_bags():
		if b.kind == "vault" and not b.secured and HeistScript.throwable(b):
			return b
	return null


# --- The deal ----------------------------------------------------------------------------

func test_two_missions_never_two_of_a_kind() -> void:
	var rng := RandomNumberGenerator.new()
	var seen := {}
	for s in 200:
		rng.seed = s
		var m := Informant.pick(rng)
		assert_eq(m.size(), Informant.MISSIONS_PER_HEIST)
		assert_ne(m[0], m[1], "never two of a kind (seed %d)" % s)
		for id in m:
			assert_has(Informant.POOL, id)
			seen[id] = true
	assert_eq(seen.size(), Informant.POOL.size(), "every mission comes up")


func test_the_heist_deals_to_the_saboteur_after_roles() -> void:
	heist.reset_state()
	heist.start_heist()
	await wait_physics_frames(1)  # the deal waits for Roles (deferred)
	assert_eq(inf.missions().size(), 2)
	assert_eq(inf.my_missions, Array(inf.missions()), "the host is the saboteur here: told locally")
	assert_false(inf.done())


func test_no_saboteur_no_missions() -> void:
	inf.deal(-1, RandomNumberGenerator.new())
	assert_eq(inf.missions().size(), 0)
	assert_false(inf.done(), "no call without missions")


func test_nothing_is_synced_or_named() -> void:
	_give(["insider", "hands_on"])
	for c in inf.get_children():
		assert_false(c is MultiplayerSynchronizer, "no synchronizer on the informant")
	for n in heist.find_children("*", "", true, false):
		assert_false(str(n.name).contains(str(_id())) and str(n.name).contains("nform"), "no node named for them")
	assert_false(inf.is_in_group("saboteur"))


func test_play_again_forgets_everything() -> void:
	_give(["tag_bag", "hands_on"])
	var bag := _bag()
	me.global_position = bag.global_position + Vector3(0.5, 0, 0)
	heist.request_take_target("item:" + str(bag.name))
	heist.reset_state()
	assert_eq(inf.missions().size(), 0)
	assert_false(bag.has_meta(Informant.TAGGED))


# --- tag_bag -----------------------------------------------------------------------------

func test_tag_bag_needs_the_tag_and_the_secure() -> void:
	_give(["tag_bag", "insider"])
	var bag := _bag()
	var t := "item:" + str(bag.name)
	me.global_position = bag.global_position + Vector3(0.5, 0, 0)
	assert_string_contains(str(heist.get_take(t, _id()).get("prompt", "")), "tracker")
	assert_eq(inf.get_offer(t, B), {}, "the crew sees nothing")
	heist.request_take_target(t)
	assert_true(bag.has_meta(Informant.TAGGED))
	assert_false(SlapstickSabotage.rigged(bag), "the tracker isn't the confetti rig")
	assert_false(inf.is_done("tag_bag"), "not yet: it has to be secured")
	assert_true(inf.my_tagged)
	assert_false(str(heist.get_take(t, _id()).get("prompt", "")).contains("tracker"), "one tracker a heist")
	bag.carried_by = B
	heist._secure(bag)
	assert_true(inf.is_done("tag_bag"))


func test_securing_an_untagged_bag_is_a_near_miss() -> void:
	_give(["tag_bag", "insider"])
	var bag := _bag()
	me.global_position = bag.global_position + Vector3(0.5, 0, 0)
	heist.request_take_target("item:" + str(bag.name))
	var other_bag: Node3D
	for b in heist.get_bags():
		if b != bag and not b.secured:
			other_bag = b
			break
	other_bag.carried_by = _id()
	heist._secure(other_bag)
	assert_false(inf.is_done("tag_bag"))


func test_tag_out_of_reach_is_refused() -> void:
	_give(["tag_bag", "insider"])
	var bag := _bag()
	me.global_position = bag.global_position + Vector3(Informant.TAG_RANGE + 2.0, 0, 0)
	heist.request_take_target("item:" + str(bag.name))
	assert_false(bag.has_meta(Informant.TAGGED))


func test_no_tracker_prompt_without_the_mission() -> void:
	_give(["insider", "hands_on"])
	var bag := _bag()
	assert_eq(inf.get_offer("item:" + str(bag.name), _id()), {})


# --- witness_job -------------------------------------------------------------------------

func test_witness_the_vault_up_close() -> void:
	_give(["witness_job", "insider"])
	var vault: Node3D = heist.level.obstacles.get("vault")
	assert_not_null(vault, "the bank has a vault")
	await wait_physics_frames(2)
	var spot = _spot(vault, 3.0, true)
	assert_not_null(spot, "somewhere 3 m from the vault in sight of it")
	me.global_position = spot
	heist.heist_event.emit("vault_cracked", {"by": B})
	assert_true(inf.is_done("witness_job"))


func test_witness_too_far_is_a_near_miss() -> void:
	_give(["witness_job", "insider"])
	var vault: Node3D = heist.level.obstacles.get("vault")
	me.global_position = vault.global_position + Vector3(Informant.WITNESS_RANGE + 3.0, -1.2, 0)
	heist.heist_event.emit("vault_cracked", {"by": B})
	assert_false(inf.is_done("witness_job"))


func test_witness_through_a_wall_is_a_near_miss() -> void:
	_give(["witness_job", "insider"])
	var vault: Node3D = heist.level.obstacles.get("vault")
	await wait_physics_frames(2)
	var spot = null
	for d in [3.0, 4.0, 5.0, 5.8]:
		if spot == null:
			spot = _spot(vault, d, false)
	assert_not_null(spot, "somewhere within 6 m of the vault behind a wall")
	me.global_position = spot
	heist.heist_event.emit("vault_cracked", {"by": B})
	assert_false(inf.is_done("witness_job"))


## Feet `d` m from `vault` (eye level 1.5 m) where it is in sight (`seen`) or
## behind something solid; null if no direction of 16 gives that.
func _spot(vault: Node3D, d: float, seen: bool):
	var floor_y: float = vault.global_position.y - 1.2
	for i in 16:
		var a := TAU * i / 16.0
		var feet := Vector3(vault.global_position.x + cos(a) * d, floor_y, vault.global_position.z + sin(a) * d)
		if _clear(feet + Vector3(0, 1.5, 0), vault) == seen:
			return feet
	return null


func _clear(eye: Vector3, vault: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(eye, vault.global_position, 1)
	q.exclude = [(vault as CollisionObject3D).get_rid()] if vault is CollisionObject3D else []
	return heist.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# --- hands_on ----------------------------------------------------------------------------

func test_two_different_tools() -> void:
	_give(["hands_on", "insider"])
	heist.heist_event.emit("door_picked", {"by": _id()})
	assert_false(inf.is_done("hands_on"), "one tool")
	heist.heist_event.emit("door_picked", {"by": _id()})
	assert_false(inf.is_done("hands_on"), "the same tool twice is still one")
	heist.heist_event.emit("vault_cracked", {"by": _id()})
	assert_true(inf.is_done("hands_on"))


func test_someone_elses_tools_dont_count() -> void:
	_give(["hands_on", "insider"])
	heist.heist_event.emit("door_picked", {"by": B})
	heist.heist_event.emit("vault_cracked", {"by": B})
	assert_false(inf.is_done("hands_on"))


func test_a_loud_rip_is_no_tool() -> void:
	assert_eq(Informant.tool_for("phone_cut", {"by": 1, "loud": true}, ""), "", "ripped out by hand")
	assert_eq(Informant.tool_for("phone_cut", {"by": 1, "loud": false}, ""), "bolt_cutters")
	assert_eq(Informant.tool_for("truck_opened", {"tool": "drill"}, ""), "drill")
	assert_eq(Informant.tool_for("bag_secured", {}, "drill"), "", "not a tool event")


# --- face_time ---------------------------------------------------------------------------

func test_face_time_while_casing() -> void:
	_give(["face_time", "insider"])
	other.global_position = me.global_position + Vector3(2, 0, 0)
	for i in int(Informant.FACE_TIME / 0.1) - 2:
		inf._physics_process(0.1)
	assert_false(inf.is_done("face_time"), "not quite 3 s")
	for i in 4:
		inf._physics_process(0.1)
	assert_true(inf.is_done("face_time"))


func test_face_time_too_far_or_after_the_alarm() -> void:
	_give(["face_time", "insider"])
	other.global_position = me.global_position + Vector3(Informant.FACE_RANGE + 1.0, 0, 0)
	for i in 50:
		inf._physics_process(0.1)
	assert_false(inf.is_done("face_time"), "too far")
	other.global_position = me.global_position + Vector3(1, 0, 0)
	heist.raise_alarm("test")
	for i in 50:
		inf._physics_process(0.1)
	assert_false(inf.is_done("face_time"), "casing only")


# --- insider -----------------------------------------------------------------------------

func _staff_and_customer() -> Array:
	var staff: Node = null
	var customer: Node = null
	for c in heist.get_civilians():
		if c.get("staff") == true and staff == null:
			staff = c
		elif c.get("staff") != true and customer == null:
			customer = c
	return [staff, customer]


func test_insider_on_staff_only() -> void:
	_give(["insider", "hands_on"])
	var sc := _staff_and_customer()
	assert_not_null(sc[1], "the bank has customers")
	heist.heist_event.emit("held_up", {"by": _id(), "target": "civ:" + str(sc[1].name)})
	heist.heist_event.emit("hostage_tied", {"by": _id(), "civilian": str(sc[1].name)})
	assert_false(inf.is_done("insider"), "a customer isn't staff")
	heist.heist_event.emit("teller_grabbed", {"by": B})
	assert_false(inf.is_done("insider"), "someone else grabbed the teller")
	heist.heist_event.emit("teller_grabbed", {"by": _id()})
	assert_true(inf.is_done("insider"))


func test_insider_holding_up_a_member_of_staff() -> void:
	_give(["insider", "hands_on"])
	var sc := _staff_and_customer()
	if sc[0] == null:
		pass_test("no staff civilian on the bank")
		return
	heist.heist_event.emit("held_up", {"by": _id(), "target": "civ:" + str(sc[0].name)})
	assert_true(inf.is_done("insider"))


func test_both_done_opens_the_call() -> void:
	_give(["insider", "hands_on"])
	heist.heist_event.emit("teller_grabbed", {"by": _id()})
	assert_false(inf.done())
	heist.heist_event.emit("door_picked", {"by": _id()})
	heist.heist_event.emit("vault_cracked", {"by": _id()})
	assert_true(inf.done())
	assert_eq(inf.my_done.size(), 2, "the saboteur was told")


func test_missions_not_dealt_are_ignored() -> void:
	_give(["insider", "hands_on"])
	heist.heist_event.emit("vault_cracked", {"by": B})
	assert_false(inf.is_done("witness_job"))


# --- Review fixes ------------------------------------------------------------------------

func test_a_rip_with_a_tool_in_hand_is_no_tool() -> void:
	assert_eq(Informant.tool_for("phone_cut", {"by": 1, "loud": true}, "drill"), "", "ripped by hand, the drill in the other")
	assert_eq(Informant.tool_for("truck_opened", {"by": 1, "tool": ""}, "drill"), "", "a keyholder opened it")


func test_the_tagged_bag_still_takes_the_confetti_rig() -> void:
	_give(["tag_bag", "insider"])
	var bag := _bag()
	var t := "item:" + str(bag.name)
	me.global_position = bag.global_position + Vector3(0.5, 0, 0)
	heist.request_take_target(t)
	assert_true(bag.has_meta(Informant.TAGGED))
	assert_string_contains(str(heist.get_take(t, _id()).get("prompt", "")), "confetti", "T on the tagged bag: the rig")


func test_the_tracker_can_be_moved() -> void:
	_give(["tag_bag", "insider"])
	var bags: Array = []
	for b in heist.get_bags():
		if b.kind == "vault" and not b.secured and HeistScript.throwable(b):
			bags.append(b)
	assert_gt(bags.size(), 1, "two loose bags")
	me.global_position = bags[0].global_position + Vector3(0.5, 0, 0)
	heist.request_take_target("item:" + str(bags[0].name))
	me.global_position = bags[1].global_position + Vector3(0.5, 0, 0)
	assert_string_contains(str(inf.get_offer("item:" + str(bags[1].name), _id()).get("prompt", "")), "Move the tracker")
	heist.request_take_target("item:" + str(bags[1].name))
	assert_false(bags[0].has_meta(Informant.TAGGED), "one tracker")
	assert_true(bags[1].has_meta(Informant.TAGGED))
	bags[0].carried_by = B
	heist._secure(bags[0])
	assert_false(inf.is_done("tag_bag"), "the bag it left")
	bags[1].carried_by = B
	heist._secure(bags[1])
	assert_true(inf.is_done("tag_bag"))


func test_insider_by_the_teller() -> void:
	_give(["insider", "hands_on"])
	var teller: Node3D = heist.get_teller()
	assert_not_null(teller, "the bank has a teller")
	heist.heist_event.emit("held_up", {"by": B, "target": "guard:" + str(teller.name)})
	assert_false(inf.is_done("insider"), "someone else")
	heist.heist_event.emit("held_up", {"by": _id(), "target": "guard:" + str(teller.name)})
	assert_true(inf.is_done("insider"), "holding up the teller (a Teller is keyed guard:)")


func test_insider_making_the_teller_open_the_vault() -> void:
	_give(["insider", "hands_on"])
	heist.heist_event.emit("vault_opened_by_teller", {"by": _id()})
	assert_true(inf.is_done("insider"))


func test_insider_leading_the_teller_quietly() -> void:
	_give(["insider", "hands_on"])
	var teller: Node3D = heist.get_teller()
	inf._physics_process(0.1)
	assert_false(inf.is_done("insider"))
	teller.escorted_by = _id()
	inf._physics_process(0.1)
	assert_true(inf.is_done("insider"), "a compliant lead emits nothing: the host sees the escort")


func test_play_again_clears_the_saboteurs_own_screen() -> void:
	_give(["insider", "hands_on"])
	assert_eq(inf.my_missions.size(), 2)
	heist.reset_state()
	assert_eq(inf.my_missions.size(), 0)


# --- A mission that can't be done any more is swapped (#519 review) ------------------------

func test_an_unwitnessed_job_swaps_the_mission() -> void:
	_give(["witness_job", "insider"])
	var vault: Node3D = heist.level.obstacles.get("vault")
	me.global_position = vault.global_position + Vector3(Informant.WITNESS_RANGE + 3.0, -1.2, 0)
	heist.heist_event.emit("vault_cracked", {"by": B})
	assert_false("witness_job" in inf.missions(), "the job's done: that mission's gone")
	assert_eq(inf.missions().size(), 2)
	assert_true(inf.missions()[0] in ["tag_bag", "hands_on"], "a mission that can still be done")
	assert_eq(inf.missions()[1], "insider", "the other one stays")
	assert_eq(inf.my_missions, inf.missions(), "the informant is told")


func test_the_alarm_swaps_face_time() -> void:
	_give(["face_time", "hands_on"])
	heist.raise_alarm("test")
	assert_false("face_time" in inf.missions())
	assert_true(inf.missions()[0] in ["tag_bag", "insider"])


func test_a_done_mission_is_never_swapped() -> void:
	_give(["face_time", "hands_on"])
	inf._complete("face_time")
	heist.raise_alarm("test")
	assert_eq(inf.missions(), ["face_time", "hands_on"] as Array[String])
	assert_true(inf.is_done("face_time"))


func test_a_new_deal_forgets_the_clients_tracker_mark() -> void:
	var bag := _bag()
	bag.set_meta(Informant.TAGGED_HERE, true)  # this machine put the tracker there last heist
	inf._receive(["tag_bag", "insider"], [], false)
	assert_false(bag.has_meta(Informant.TAGGED_HERE), "Play again: no stale tracker in that bag")
