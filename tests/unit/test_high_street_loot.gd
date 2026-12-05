extends GutTest
## The High Street Branch's loot (#604): the vault's cash, the bullion cage's
## gold (bolt cutters or the counting room's key), the deposit boxes (cash,
## junk or a bell, by seed) and the dumbwaiter, which carries bags, one at a
## time, never a person.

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


func _bags(prefix: String) -> Array:
	return lvl.bags.filter(func(b: Node) -> bool: return str(b.name).begins_with(prefix))


func test_vault_cash() -> void:
	var cash := _bags("VaultCash")
	assert_eq(cash.size(), 8)
	for b in cash:
		assert_eq(int(b.value), HSLoot.CASH_VALUE)
		assert_false(b.locked, "on the shelves, free to take")
		var p := ApproachCheck.point_of(b.position)
		var at: Vector3 = lvl._m(p) if lvl.mirrored else p
		assert_eq(HSRooms.room_at(-2, at.x, at.z), "VLT", "%s in the vault" % b.name)


func test_gold_in_the_cage() -> void:
	var gold := _bags("GoldBar")
	assert_eq(gold.size(), 4)
	var cage: BullionCage = lvl.obstacles["bullion_cage"]
	for b in gold:
		assert_eq(int(b.value), HSLoot.GOLD_VALUE)
		assert_true(b.locked, "locked in the cage")
		assert_true(b in cage.locked_bags)


func test_cage_with_the_counting_room_key() -> void:
	var cage: BullionCage = lvl.obstacles["bullion_cage"]
	assert_eq(HSRooms.room_at(-1, HSLoot.CAGE_KEY.x, HSLoot.CAGE_KEY.z), "CNT", "the key hangs in the counting room")
	var hook: Node3D = lvl.obstacles["cage_key_hook"]
	me.global_position = hook.global_position + Vector3(-0.6, -1.4, 0)
	hook.request_interact("cage_key_hook")
	assert_true(lvl.keyring.has_key("cage_key"))
	me.global_position = cage.global_position + Vector3(1.0, -1.2, 0)
	assert_eq(cage.get_interaction("bullion_cage", _id()).prompt, I18n.t("Unlock it with %s") % GBKeyring.name_of("cage_key"))
	cage.request_interact("bullion_cage")
	assert_true(cage.open)
	for b in _bags("GoldBar"):
		assert_false(b.locked, "open: the gold is free to take")


func test_cage_with_bolt_cutters() -> void:
	var cage: BullionCage = lvl.obstacles["bullion_cage"]
	me.global_position = cage.global_position + Vector3(1.0, -1.2, 0)
	_hold("bolt_cutters")
	assert_eq(cage.get_interaction("bullion_cage", _id()).prompt, "Cut the cage's padlock")
	cage.request_interact("bullion_cage")
	assert_true(cage.open)


func test_deposit_boxes_by_seed() -> void:
	var rolls := HSLoot.rolls(lvl.built_seed)
	assert_eq(rolls.size(), 12)
	assert_eq(HSLoot.rolls(lvl.built_seed), rolls, "the same boxes every time on this layout")
	var cash_rolls := rolls.filter(func(r: Dictionary) -> bool: return r.what == "cash")
	var bags := _bags("DepositCash")
	assert_eq(bags.size(), cash_rolls.size(), "a bag behind every cash box")
	for b in bags:
		assert_true(b.locked, "behind its door")
		assert_true(b.light, "light")
		assert_between(int(b.value), 500, 4000)
	assert_eq(HSRooms.room_at(-2, HSLoot.BOX_COLS[0], HSLoot.BOX_FACE_Z - 0.5), "BOX", "in the deposit-box room")


func test_box_lockpicks_and_what_falls_out() -> void:
	var rolls := HSLoot.rolls(lvl.built_seed)
	for i in rolls.size():
		var box: HSDepositBox = lvl.obstacles["hs_box_%d" % (i + 1)]
		me.global_position = box.global_position + Vector3(0, -1.2, -0.8)
		assert_true(box.get_interaction(box.interact_id, _id()).get("info_only", false), "empty hands: lockpicks or a drill")
		_hold("lockpicks")
		assert_eq(box.get_interaction(box.interact_id, _id()).prompt, I18n.t("Pick deposit box %d") % (i + 1))
		box.request_interact(box.interact_id)
		assert_true(box.open)
		if rolls[i].what == "cash":
			assert_false(box.bag.locked, "box %d: its cash drops out" % (i + 1))
			assert_eq(int(box.bag.value), int(rolls[i].value))
		else:
			assert_null(box.bag, "box %d: %s, no bag" % [i + 1, rolls[i].what])
		_hold("")


func test_dumbwaiter_carries_a_bag_up() -> void:
	var dw: LootLift = lvl.dumbwaiter
	assert_false(dw.physical, "no platform: nobody rides it")
	assert_eq(dw.capacity, 1, "one bag at a time")
	assert_eq(dw.stops.size(), 2)
	assert_eq(HSRooms.room_at(-2, HSLoot.DUMBWAITER.x, HSLoot.DUMBWAITER.y), "VLT", "from the vault")
	assert_eq(HSRooms.room_at(-1, HSLoot.DUMBWAITER.x, HSLoot.DUMBWAITER.y), "ARC", "up to the archive")
	dw.car_y = dw.stops[0]
	dw.moving = false
	var bag: Node3D = _bags("VaultCash")[0]
	assert_true(dw.put_in(bag, 0, _id()), "a bag goes in at the vault")
	assert_false(dw.has_room(), "full with one")
	assert_eq(dw.go(1, _id()), "")
	for i in 200:
		dw._physics_process(0.1)
		if not dw.moving:
			break
	assert_eq(dw.at_stop(), 1, "up at the archive")
	assert_almost_eq(bag.global_position.y, dw.out_spots[1].y, 0.05, "the bag comes out upstairs")
	assert_false(bag.locked, "free to take")


func test_loot_total() -> void:
	var total := 0
	for b in lvl.bags:
		total += int(b.value)
	var boxes := 0
	for r in HSLoot.rolls(lvl.built_seed):
		boxes += int(r.value)
	assert_eq(total, 8 * HSLoot.CASH_VALUE + 4 * HSLoot.GOLD_VALUE + boxes, "vault cash + gold + the boxes' cash")


func test_dumbwaiter_refuses_gold() -> void:
	var dw: LootLift = lvl.dumbwaiter
	dw.car_y = dw.stops[0]
	dw.moving = false
	var panel: Node3D = lvl.obstacles["dumbwaiter_0"]
	var bar: Node3D = _bags("GoldBar")[0]
	me.global_position = panel.global_position + Vector3(0, -1.1, 0.8)
	bar.locked = false
	bar.carried_by = _id()
	assert_eq(panel.get_interaction("dumbwaiter_0", _id()).prompt, "A gold bar is too heavy for the dumbwaiter")
	bar.carried_by = 0


# --- #605: out to the van, and the police --------------------------------------------------------

func test_loot_carried_to_the_van_is_secured() -> void:
	var bag: Node3D = _bags("VaultCash")[1]
	var before: int = heist.cash
	bag.carried_by = _id()
	me.global_position = Vector3(0, 0.1, 5.0)
	heist._physics_process(0.016)
	assert_true(bag.secured, "at the van: secured")
	assert_eq(heist.cash, before + HSLoot.CASH_VALUE)


func test_police_entries() -> void:
	var entries: Array[Vector3] = lvl.police_entries()
	assert_eq(entries.size(), 4, "the café's front, the alley, the back lane, the yard")
	var space := lvl.get_world_3d().direct_space_state
	for p in entries:
		var zone: AABB = HeistScript.VAN_ZONE
		var flat := Vector2(p.x - clampf(p.x, zone.position.x, zone.end.x), p.z - clampf(p.z, zone.position.z, zone.end.z)).length()
		assert_gte(flat, 12.0, "%s at least 12 m from the van" % p)
		var q := PhysicsRayQueryParameters3D.create(lvl.to_global(p) + Vector3(0, 1.0, 0), lvl.to_global(p) - Vector3(0, 1.0, 0), 1)
		assert_false(space.intersect_ray(q).is_empty(), "%s on the ground" % p)
		var unm: Vector3 = lvl._m(p)
		assert_eq(HSRooms.room_at(0, unm.x, unm.z) in ["", "ALY", "LNE", "YRD"], true, "%s outdoors" % p)
