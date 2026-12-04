extends GutTest
## The call_home Chaos objective (#513): "Call your mum from a pay phone: you
## promised." Hold E 3 s on a working pay phone. Gives honest players a reason
## to repair lines and be seen on phones (the Informant spec).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const B := 4242


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


class FakeRoles extends Node:
	var objectives := {}
	var my_objective := ""

	func _ready() -> void:
		add_to_group("roles")

	func saboteur_id() -> int:
		return -1

	func objective_of(peer: int) -> String:
		return objectives.get(peer, "")


var heist
var me: Node3D
var roles: FakeRoles
var phone: PayPhone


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
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	phone = heist.get_pay_phone()
	me.global_position = phone.global_position + Vector3(-1, -1.2, 0)
	roles.objectives[_id()] = "call_home"


func _id() -> int:
	return me.name.to_int()


func test_its_a_chaos_objective_on_every_target_with_a_phone() -> void:
	var def := Objectives.get_def("call_home")
	assert_eq(def.type, Objectives.Type.CHAOS)
	assert_has(ObjectiveTracker.HANDLED, "call_home")
	assert_has(Objectives.ids_of_type(Objectives.Type.CHAOS), "call_home")
	for id in ["bank", "jewelry", "casino", "depot", "museum", "mansion", "marina", "chemical", "grand_bank"]:
		var lvl = load("res://scripts/levels/%s_level.gd" % id if id != "grand_bank" else
			"res://scripts/levels/grand_bank/grand_bank_level.gd").new()
		assert_has(lvl.objective_ids(), "call_home", id)
		lvl.free()


func test_dealt_like_any_chaos_objective() -> void:
	var rng := RandomNumberGenerator.new()
	var seen := false
	for s in 400:
		rng.seed = s
		var deal := Objectives.deal([1, 2, 3, 4] as Array[int], rng, ["call_home", "bag_runner", "ghost", "packer"] as Array[String])
		if "call_home" in deal.objectives.values():
			seen = true
			break
	assert_true(seen, "it comes up in the deal")


func test_make_a_call_on_a_working_phone() -> void:
	var offer: Dictionary = phone.get_interaction("phone", _id())
	assert_eq(offer.prompt, "Make a call")
	assert_almost_eq(float(offer.time), PayPhone.CALL_HOME_HOLD, 0.001)
	watch_signals(heist)
	phone.request_interact("phone")
	assert_signal_emitted_with_parameters(heist, "heist_event", ["phone_call", {"by": _id(), "kind": "home", "loud": false}])
	assert_true(phone.works(), "a call doesn't cut the line")
	var f := ObjectiveTracker.new_facts()
	ObjectiveTracker.record(f, "phone_call", {"by": _id(), "kind": "home"})
	ObjectiveTracker.record(f, "phone_call", {"by": _id(), "kind": "home"})
	assert_eq(f.called_home.size(), 1, "completes once")
	assert_true(ObjectiveTracker.evaluate("call_home", _id(), f, {"state": 3}, [_id()]))
	assert_false(ObjectiveTracker.evaluate("call_home", B, f, {"state": 3}, [_id(), B]), "not for someone else")


func test_not_on_a_dead_phone() -> void:
	roles.objectives[_id()] = ""
	phone.request_interact("phone")  # ripped out
	assert_false(phone.works())
	roles.objectives[_id()] = "call_home"
	assert_eq(phone.get_interaction("phone", _id()).prompt, "Rewire the phone", "repair it first")
	var said := []
	heist.heist_event.connect(func(k: String, _d: Dictionary) -> void: said.append(k))
	phone.request_interact("phone")
	assert_false("phone_call" in said, "the hold repaired it, no call")
	assert_true(phone.works())
	assert_eq(phone.get_interaction("phone", _id()).prompt, "Make a call", "then call")


func test_only_its_holder_sees_the_call() -> void:
	roles.objectives[_id()] = "bag_runner"
	assert_eq(phone.get_interaction("phone", _id()).prompt, "Rip out the phone (loud)")


func test_a_tracker_ignores_other_calls() -> void:
	var f := ObjectiveTracker.new_facts()
	ObjectiveTracker.record(f, "phone_call", {"by": 7, "kind": "informant"})
	assert_false(ObjectiveTracker.evaluate("call_home", 7, f, {"state": 3}, [7]))
