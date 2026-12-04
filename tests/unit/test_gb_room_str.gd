extends GutTest
## The stores' bolt cutters (#507, vault routes plan "routes and tools", Task
## 12): on the pegboard when `stores_cutters` is 1, an empty hook and a
## "BORROWED - DEREK" tag when 0; Play again puts them back.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const Sec := preload("res://tests/unit/test_gb_room_sec.gd")


func _build(layout_seed: int) -> Node:
	var heist = HeistScript.new()
	heist.layout_seed = layout_seed
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist._swap_level("grand_bank")
	return heist


func _free(heist) -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func _cutters(lvl: Level) -> Node:
	for t in lvl.site_tools:
		if str(t.name) == "StoresCutters":
			return t
	return null


func test_cutters_by_seed() -> void:
	for v in 2:
		var s := Sec.seed_for("stores_cutters", 2, v)
		assert_gte(s, 0, "a seed with stores_cutters %d" % v)
		var heist = _build(s)
		var lvl: GrandBankLevel = heist.level
		var t = _cutters(lvl)
		var tag := lvl.find_child("BorrowedTag", false, false) as Label3D
		if v == 1:
			assert_not_null(t, "seed %d: bolt cutters on the shelf" % s)
			if t != null:
				assert_eq(t.tool_id, "bolt_cutters")
				assert_true(t in heist.get_tools(), "one of the heist's tools")
				assert_true(GrandBankRooms.contains("STR", -1, lvl._m(t.position)), "in the stores")
			assert_null(tag, "no borrowed tag")
		else:
			assert_null(t, "seed %d: no cutters" % s)
			assert_not_null(tag, "an empty hook, labelled")
			if tag != null:
				assert_eq(tag.text, "BORROWED - DEREK")
		assert_eq(GBRoomRoles.available(lvl, "STR"), v == 1, "the room-roles table agrees")
		await _free(heist)


func test_reset() -> void:
	var heist = _build(Sec.seed_for("stores_cutters", 2, 1))
	var t = _cutters(heist.level)
	var home: Vector3 = t.position
	t.carried_by = 7
	t.position = home + Vector3(0, 0, 4)
	heist.reset_state()
	assert_eq(t.carried_by, 0)
	assert_eq(t.position, home, "Play again: back on the hook")
	await _free(heist)
