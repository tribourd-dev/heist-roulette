extends GutTest
## The crew's notebook and key passes (#462, vault-routes spec section 2):
## notes are given once and synced like keys; PASSES says which key opens what;
## the man-trap takes any of its passes; GBKeyLocks opens a shut gate with a
## held key in 1 s, quietly; Play again clears the notebook.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")
const B2 := -7.4

var heist
var lvl: GrandBankLevel
var me: Node3D
var events: Array = []


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("grand_bank")
	lvl = heist.level
	heist.heist_event.connect(func(kind: String, data: Dictionary) -> void: events.append([kind, data]))
	await wait_physics_frames(2)  # the key locks move first among the level's providers


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func before_each() -> void:
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	me.global_position = Vector3(40, 0, 40)
	events.clear()


func _id() -> int:
	return me.name.to_int()


func _locks() -> GBKeyLocks:
	return lvl.get_node("KeyLocks")


func _kinds() -> Array:
	return events.map(func(e: Array) -> String: return e[0])


func test_keyring_covers_room_roles() -> void:
	for id: String in GBRoomRoles.KEYS:
		assert_true(GBKeyring.NAMES.has(id), id)
	for id: String in GBRoomRoles.NOTES:
		assert_true(GBKeyring.NOTES.has(id), id)
	for id: String in GBKeyring.PASSES:
		assert_true(GBKeyring.NAMES.has(id), "pass %s is a key" % id)


func test_note_given_once() -> void:
	assert_true(lvl.keyring.give_note("digit_1", _id()))
	assert_false(lvl.keyring.give_note("digit_1", _id()), "already in the notebook")
	assert_eq(lvl.keyring.notes, PackedStringArray(["digit_1"]))
	assert_true(lvl.keyring.has_note("digit_1"))
	assert_false(lvl.keyring.has_key("digit_1"), "a note isn't a key")
	assert_eq(_kinds().count("note_taken"), 1)
	assert_eq(events[0][1], {"by": _id(), "note": "digit_1"})
	assert_eq(GBKeyring.note_name("digit_1"), "a digit of the combination")


func test_has_pass() -> void:
	assert_eq(lvl.keyring.has_pass("man_trap"), "", "nothing held")
	lvl.keyring.give("vip_pass")
	assert_eq(lvl.keyring.has_pass("man_trap"), "vip_pass")
	assert_eq(lvl.keyring.has_pass("hoist_gate"), "")
	lvl.keyring.give("badge")
	assert_eq(lvl.keyring.has_pass("man_trap"), "badge", "the first pass in the table")
	assert_eq(GBKeyring.pass_for(PackedStringArray(["engineer_card"]), "hoist_gate_b1"), "engineer_card")


func test_man_trap_accepts_any_pass() -> void:
	var trap := lvl.man_trap
	me.global_position = lvl.to_global(lvl._m(Vector3(0, B2, -37.6)))
	assert_true(trap.offer(trap.door_out, _id()).get("info_only", false), "no pass: it won't cycle")
	lvl.keyring.give("inspection_order")
	var offer := trap.offer(trap.door_out, _id())
	assert_false(offer.get("info_only", false))
	assert_eq(offer.prompt, "Swipe a vault inspection order (one at a time)")
	lvl.obstacles["mantrap_out"].request_interact("mantrap_out")
	assert_true(trap.door_out.open, "the inspection order cycles it like a badge")


func test_key_lock_opens_gate() -> void:
	var gate: Obstacle = lvl.obstacles["hoist_gate"]
	me.global_position = gate.global_position + Vector3(0, -1.2, 0) + lvl._m(Vector3(1.0, 0, 0))
	assert_eq(_locks().get_interaction("hoist_gate", _id()), {}, "no card: nothing to offer")
	lvl.keyring.give("engineer_card", _id())
	var info := _locks().get_interaction("hoist_gate", _id())
	assert_eq(info.prompt, "Open with the engineer's maintenance card")
	assert_eq(info.time, 1.0)
	var providers := PlayerScript.order_providers(get_tree().get_nodes_in_group("interaction_providers"))
	var answers: Array[Dictionary] = []
	for p in providers:
		answers.append(p.get_interaction("hoist_gate", _id()))
	assert_eq(providers[PlayerScript.pick_provider(answers)], _locks(), "the key's offer wins over the chain's")
	var noises := []
	var on_noise := func(at: Vector3, r: float, _w: bool) -> void: noises.append([at, r])
	heist.noise_made.connect(on_noise)
	_locks().request_interact("hoist_gate")
	heist.noise_made.disconnect(on_noise)
	assert_true(gate.open, "the card opens the hoist gate")
	assert_eq(gate.how, "key")
	assert_true("key_used" in _kinds())
	assert_eq(events[_kinds().find("key_used")][1], {"by": _id(), "key": "engineer_card", "gate": "hoist_gate"})
	assert_eq(noises, [], "quietly")
	assert_eq(_locks().get_interaction("hoist_gate", _id()), {}, "open: nothing more to do")


func test_key_lock_needs_reach() -> void:
	lvl.keyring.give("engineer_card", _id())
	me.global_position = Vector3(40, 0, 40)
	_locks().request_interact("hoist_gate_b1")
	assert_false(lvl.obstacles["hoist_gate_b1"].open, "from across the street: no")


func test_reset_clears_notes() -> void:
	lvl.keyring.give_note("locker_no")
	lvl.keyring.give("badge")
	heist.reset_state()
	assert_eq(lvl.keyring.notes.size(), 0)
	assert_eq(lvl.keyring.keys.size(), 0)
