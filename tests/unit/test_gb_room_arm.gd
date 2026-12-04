extends GutTest
## The armoury (#508, vault routes plan "routes and tools", Task 13): the cuff
## keys open the Clink's door through GBKeyLocks, quietly; the spare radio's
## carrier gets the guards' callouts with the room's name, nobody else does;
## the radio takes the hand.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: GrandBankLevel
var me: Node3D


func before_each() -> void:
	heist = HeistScript.new()
	heist.layout_seed = 0
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("grand_bank")
	lvl = heist.level
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()


func after_each() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func _radio():
	for t in lvl.site_tools:
		if str(t.name) == "SpareRadio":
			return t
	return null


func test_cuff_keys_open_clink() -> void:
	var hook = lvl.obstacles.get("key_cuffs")
	assert_not_null(hook, "a hook in the armoury")
	assert_true(GrandBankRooms.contains("ARM", 1, lvl._m(lvl.to_local(hook.global_position))), "in the armoury")
	var id := me.name.to_int()
	hook._use(id)
	assert_true(lvl.keyring.has_key("cuff_keys"), "the crew has the cuff keys")
	var locks = lvl.find_child("KeyLocks", true, false)
	if locks == null:
		for c in lvl.get_children():
			if c is GBKeyLocks:
				locks = c
	assert_not_null(locks)
	assert_eq(locks.key_for("clink_door"), "cuff_keys", "they open the Clink's door")


func test_radio_captions() -> void:
	var radio = _radio()
	assert_not_null(radio, "the spare radio lies in the armoury")
	assert_true(GrandBankRooms.contains("ARM", 1, lvl._m(radio.position)), "in the armoury")
	var g: Node3D = lvl.guards[0]
	# Nobody carries it: nothing relayed.
	g.investigate(g.global_position + Vector3(2, 0, 0))
	for i in 3:
		await wait_physics_frames(20)
	assert_eq(radio.last_relayed, "", "on the floor it relays nothing")
	g.set("_investigate_point", null)
	await wait_physics_frames(20)
	radio.carried_by = me.name.to_int()
	await wait_physics_frames(20)
	g.investigate(g.global_position + Vector3(2, 0, 0))
	await wait_physics_frames(30)
	assert_ne(radio.last_relayed, "", "carried: the guard's callout comes through")
	var shown := I18n.show(radio.last_relayed)
	assert_string_starts_with(shown, "Guard, ")
	assert_string_contains(shown, "checking a noise")
	var p := lvl._m(lvl.to_local(g.global_position))
	var code := GrandBankRooms.room_at(GBDistricts.storey_of(p.y), p.x, p.z)
	for r in GrandBankRooms.rooms():
		if r.code == code:
			assert_string_contains(shown, r.name, "with his room's name")
			break
	# A warning shout comes through too.
	radio.last_relayed = ""
	heist.heist_event.emit("guard_warning", {"guard": str(g.name), "trespass": true, "body": ""})
	assert_string_contains(I18n.show(radio.last_relayed), "warning someone off")


func test_radio_takes_the_hand() -> void:
	var radio = _radio()
	var id := me.name.to_int()
	radio.carried_by = id
	assert_eq(heist.carried_item(id), radio)
	assert_true(heist._hands_full(id), "one hand: the radio fills it")
	assert_eq(radio.display_name(), "Spare radio")
	heist.reset_state()
	assert_eq(radio.carried_by, 0, "Play again: back in the armoury")
