extends GutTest
## The informant's call and the sting (#515, the Informant spec's "The call" and
## "The sting"): with both missions done the saboteur gets "Make a call" (4 s) on
## a working phone; the call warms the receiver and starts the host's clock; the
## florist van parks in sight of the getaway van at TELL_AT s (synced) and the
## sting is in place at STING_SETUP s. The alarm doesn't cancel it; a reset does.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## The finished targets, the tutorial's warehouse and the Grand Bank.
const TARGETS: Array[String] = ["bank", "jewelry", "casino", "depot", "chemical", "museum", "mansion", "marina",
	"training", "grand_bank"]


class FakePlayer extends Node3D:
	func respawn(pos: Vector3, _yaw := 0.0) -> void:
		global_position = pos


var heist
var me: Node3D
var phone: PayPhone
var inf: Informant
var sting: Sting


func before_each() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	heist.players_root = Node3D.new()
	add_child_autofree(heist.players_root)
	me = FakePlayer.new()
	me.name = str(multiplayer.get_unique_id())
	heist.players_root.add_child(me)
	heist.reset_state()
	heist.start_heist()
	await wait_physics_frames(1)  # the deferred deal from Roles (none here) runs first
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-14, 0, -20)
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	phone = heist.get_pay_phone()
	me.global_position = phone.global_position + Vector3(-1, -1.2, 0)
	inf = heist.get_informant()
	sting = heist.get_sting()
	sting.process_mode = Node.PROCESS_MODE_DISABLED  # the tests drive its clock by hand


func _id() -> int:
	return me.name.to_int()


## Make us the informant with every mission done.
func _ready_to_call() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	inf.deal(_id(), rng)
	for m in inf.missions():
		inf._complete(m)
	assert_true(inf.done())


func test_the_numbers_are_the_specs() -> void:
	assert_eq(Sting.STING_SETUP, 75.0)
	assert_eq(Sting.TELL_AT, 25.0)
	assert_eq(Informant.CALL_HOLD, 4.0)
	assert_eq(PayPhone.WARM_TIME, 30.0)


func test_no_call_before_the_missions_are_done() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	inf.deal(_id(), rng)
	inf._complete(inf.missions()[0])
	assert_false(inf.can_call(_id()))
	assert_eq(phone.get_interaction("phone", _id()).prompt, "Rip out the phone (loud)", "the crew's prompt: nothing gives them away")


func test_only_the_informant_gets_the_call() -> void:
	_ready_to_call()
	assert_false(inf.can_call(_id() + 1), "nobody else")
	inf.deal(-1, RandomNumberGenerator.new())
	assert_false(inf.can_call(_id()), "no saboteur, no call")


func test_the_call_starts_the_sting() -> void:
	_ready_to_call()
	var offer: Dictionary = phone.get_interaction("phone", _id())
	assert_eq(offer.prompt, "Make a call", "the same words as call_home")
	assert_almost_eq(float(offer.time), Informant.CALL_HOLD, 0.001)
	var said := []
	heist.heist_event.connect(func(k: String, d: Dictionary) -> void: said.append([k, d]))
	assert_false(sting.called())
	phone.request_interact("phone")
	assert_true(inf.called())
	assert_true(sting.called(), "the clock runs")
	assert_true(phone.works(), "the line stays up")
	assert_almost_eq(phone.warm_left, PayPhone.WARM_TIME, 0.001, "the receiver's warm")
	assert_eq(said, [["phone_call", {"by": _id(), "kind": "contact", "loud": false}]], "a quiet dial, host-side only")
	assert_false(inf.can_call(_id()), "one call is enough")
	inf._called_at -= Informant.HANG_UP_MS + 1
	assert_eq(phone.get_interaction("phone", _id()).prompt, "Rip out the phone (loud)", "then the crew's prompts again")


func test_bolt_cutters_still_cut() -> void:
	_ready_to_call()
	var cutters
	for t in heist.get_tools():
		if t.tool_id == "bolt_cutters":
			cutters = t
	if cutters == null:  # the bank has none: make some
		cutters = heist.get_tools()[0]
		cutters.tool_id = "bolt_cutters"
	cutters.carried_by = _id()
	assert_eq(phone.get_interaction("phone", _id()).prompt, "Cut the phone line", "held cutters: the crew's cut")
	cutters.carried_by = 0
	assert_eq(phone.get_interaction("phone", _id()).prompt, "Make a call")


func test_no_call_on_a_dead_phone() -> void:
	_ready_to_call()
	inf._called = true  # (so the next hold is the crew's rip)
	phone.request_interact("phone")
	assert_false(phone.works())
	inf._called = false
	assert_eq(phone.get_interaction("phone", _id()).prompt, "Rewire the phone", "repair it first")
	phone.request_interact("phone")
	assert_false(sting.called(), "the hold rewired it, no call")
	assert_eq(phone.get_interaction("phone", _id()).prompt, "Make a call")


func test_no_call_while_staging() -> void:
	_ready_to_call()
	heist.state = HeistScript.State.STAGING
	assert_false(inf.can_call(_id()))


func test_no_van_before_the_call_or_the_tell() -> void:
	sting.tick(100.0)
	assert_false(sting.shown, "no call, no van")
	assert_false(sting.in_place())
	sting.start()
	sting.tick(Sting.TELL_AT - 0.1)
	assert_false(sting.shown, "not before %d s" % Sting.TELL_AT)
	assert_null(_van(), "not built yet")


func test_the_van_parks_at_the_tell_and_the_sting_is_in_place_later() -> void:
	sting.start()
	sting.tick(Sting.TELL_AT)
	assert_true(sting.shown)
	assert_false(sting.in_place(), "the crew has about 50 s")
	sting._process(0.0)
	var van := _van()
	assert_not_null(van)
	assert_true(van.visible)
	assert_almost_eq(van.global_position, heist.level.sting_spot().origin, Vector3.ONE * 0.01)
	sting.tick(Sting.STING_SETUP - Sting.TELL_AT - 0.1)
	assert_false(sting.in_place())
	sting.tick(0.2)
	assert_true(sting.in_place())
	sting.tick(500.0)
	assert_true(sting.shown, "it stays")


func test_a_second_start_keeps_the_first_clock() -> void:
	sting.start()
	sting.tick(40.0)
	sting.start()
	assert_almost_eq(sting.clock(), 40.0, 0.001)


func test_the_alarm_doesnt_cancel_it() -> void:
	sting.start()
	sting.tick(10.0)
	heist.raise_alarm("test")
	assert_true(heist.is_alarm())
	sting.process_mode = Node.PROCESS_MODE_INHERIT
	sting.tick(Sting.STING_SETUP)
	assert_true(sting.in_place())
	assert_true(sting.shown)


func test_the_clock_runs_only_while_the_heist_does() -> void:
	sting.start()
	sting.process_mode = Node.PROCESS_MODE_INHERIT
	heist.state = HeistScript.State.ESCAPED
	await wait_physics_frames(5)
	assert_almost_eq(sting.clock(), 0.0, 0.001, "stopped once the heist ends")
	heist.state = HeistScript.State.CASING
	await wait_physics_frames(5)
	assert_gt(sting.clock(), 0.0, "runs while casing")


func test_play_again_clears_it() -> void:
	_ready_to_call()
	phone.request_interact("phone")
	sting.tick(Sting.STING_SETUP)
	sting._process(0.0)
	assert_true(_van().visible)
	heist.reset_state()
	assert_false(sting.called())
	assert_false(sting.shown)
	assert_false(sting.in_place())
	assert_false(inf.called())
	assert_eq(phone.warm_left, 0.0)
	assert_false(_van().visible, "the florist van's gone")


## The van on a client: `shown` is replicated, and a peer that sees it set
## parks the van (it never sees the clock).
func test_a_client_sees_the_van_but_not_the_clock() -> void:
	var sync := sting.get_node_or_null("Sync") as MultiplayerSynchronizer
	if sync == null:
		for c in sting.get_children():
			if c is MultiplayerSynchronizer:
				sync = c
	assert_not_null(sync)
	var props: Array = []
	for p in sync.replication_config.get_properties():
		props.append(str(p))
	assert_eq(props, [".:shown"], "only the van's being there is synced")
	sting.shown = true  # what the synchronizer sets on a client
	sting._process(0.0)
	assert_true(_van().visible)
	assert_false(sting.called(), "the clock stays on the host")


## A late joiner may get `shown` before its level is the host's: the van moves
## to the new level's spot when it arrives (#515 review).
func test_the_van_follows_a_level_that_arrives_later() -> void:
	sting.shown = true
	sting._process(0.0)
	assert_almost_eq(_van().global_position, heist.level.sting_spot().origin, Vector3.ONE * 0.01)
	heist._swap_level("grand_bank")
	sting._process(0.0)
	assert_almost_eq(_van().global_position, heist.level.sting_spot().origin, Vector3.ONE * 0.01, "re-parked")
	assert_ne(heist.level.sting_spot().origin.z, DispatchVan.REAR_Z, "the Grand Bank's own spot")


func test_leaving_the_session_clears_the_van() -> void:
	sting.start()
	sting.tick(Sting.TELL_AT)
	sting._process(0.0)
	assert_true(_van().visible)
	Network.session_ended.emit()
	assert_false(sting.shown)
	assert_false(sting.called())
	assert_false(_van().visible)


## The caller's own machine hears of the call a round trip later: meanwhile a
## second hold is offered nothing, never the loud rip (#515 review).
func test_right_after_the_call_the_phone_only_hangs_up() -> void:
	_ready_to_call()
	phone.request_interact("phone")
	var offer: Dictionary = phone.get_interaction("phone", _id())
	assert_true(offer.get("info_only", false), "nothing to hold")
	assert_eq(offer.prompt, "Hang up")
	phone.request_interact("phone")
	assert_true(phone.works(), "not ripped out")
	inf._called_at -= Informant.HANG_UP_MS + 1
	assert_eq(phone.get_interaction("phone", _id()).prompt, "Rip out the phone (loud)", "then the crew's prompts")


## The informant's own machine: can_call from what the host told it by rpc.
func test_the_informants_own_machine_knows_when_to_call() -> void:
	inf._receive(["tag_bag", "insider"], ["tag_bag"], false, false)
	assert_eq(inf.my_missions.size(), 2)
	inf._receive(["tag_bag", "insider"], ["tag_bag", "insider"], false, false)
	assert_eq(inf.my_done.size(), 2, "both done")
	inf._receive(["tag_bag", "insider"], ["tag_bag", "insider"], false, true)
	assert_true(inf.my_called, "told the call went through")
	inf._receive([], [], false, false)
	assert_false(inf.my_called, "forgotten with the rest")


func test_the_receiver_stays_warm_for_30_s() -> void:
	_ready_to_call()
	phone.request_interact("phone")
	phone._process(0.0)
	assert_string_contains(phone.label().text, "warm")
	phone._process(PayPhone.WARM_TIME + 0.1)
	assert_eq(phone.warm_left, 0.0)
	assert_false(phone.label().text.contains("warm"), "cold again")


## The florist van's spot is clear of anything solid on every target, seeds 0
## and 1, and in sight of the getaway van (nothing between their sides).
func test_the_sting_spot_is_clear_and_in_sight_on_every_target() -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 2.8, 7.6)
	for id in TARGETS:
		for s in [0, 1]:
			var h: Node = HeistScript.new()
			h.layout_seed = s
			add_child_autofree(h)
			h.players_root = Node3D.new()
			add_child_autofree(h.players_root)
			h._swap_level(id)
			for g in h.get_guards():
				g.process_mode = Node.PROCESS_MODE_DISABLED
			for c in h.get_civilians():
				c.process_mode = Node.PROCESS_MODE_DISABLED
			await wait_physics_frames(2)
			var spot: Transform3D = h.level.sting_spot()
			var space: PhysicsDirectSpaceState3D = h.level.get_world_3d().direct_space_state
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = box
			q.collision_mask = 1 | Prop.LAYER
			q.transform = Transform3D(spot.basis, spot * Vector3(0, 0.15 + box.size.y / 2.0, 3.6))
			var hits := space.intersect_shape(q, 8)
			var names: Array[String] = []
			for hit in hits:
				names.append(str((hit.collider as Node).get_path()).get_file())
			assert_eq(hits.size(), 0, "%s seed %d: the florist van's spot is clear (hit %s)" % [id, s, names])
			var side := signf(spot.origin.x)
			var from := Vector3(side * 2.4, 1.6, DispatchVan.REAR_Z + 3.0)  # the getaway van's side facing it
			var to := spot * Vector3(0, 1.6, 3.0)
			var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
			var hit := space.intersect_ray(ray)
			assert_true(hit.is_empty(), "%s seed %d: in sight of the getaway van (hit %s)" % [id, s,
				str((hit.collider as Node).name) if not hit.is_empty() else ""])
			assert_lt(Vector2(spot.origin.x, spot.origin.z).distance_to(Vector2(0, DispatchVan.REAR_Z)), 15.0, "close by")
			h.get_parent().remove_child(h)
			h.free()
			await wait_physics_frames(2)


func _van() -> Node3D:
	return sting.get_node_or_null("FloristVan") as Node3D
