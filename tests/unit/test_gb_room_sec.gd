extends GutTest
## The security lobby's lost property (#504, vault routes plan "routes and
## tools", Task 9): the tray holds lockpicks, bolt cutters or a jammer by the
## `lost_property` choice; taking it is a 1 s hold; the tray is the room's spot
## (where the framework puts a confiscated manual); Play again puts it back.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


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


## The first layout seed whose `name` choice (of `count`) is `value`.
static func seed_for(name: String, count: int, value: int) -> int:
	for s in 400:
		var probe := GrandBankLevel.new()
		probe.built_seed = s
		var v := probe.choice(name, count)
		probe.free()
		if v == value:
			return s
	return -1


func _tray_tool(lvl: Level) -> Node:
	for t in lvl.site_tools:
		if str(t.name) == "LostProperty":
			return t
	return null


func test_tool_by_seed() -> void:
	for v in 3:
		var s := seed_for("lost_property", 3, v)
		assert_gte(s, 0, "a seed with lost_property %d" % v)
		var heist = _build(s)
		var t = _tray_tool(heist.level)
		assert_not_null(t, "seed %d: a tool on the tray" % s)
		if t != null:
			assert_eq(t.tool_id, GBSecLostProperty.TOOLS[v], "seed %d (lost_property %d)" % [s, v])
			assert_true(t in heist.get_tools(), "it's one of the heist's tools")
		await _free(heist)
	assert_eq(GBSecLostProperty.TOOLS, ["lockpicks", "bolt_cutters", "jammer"] as Array[String])


func test_take_1s() -> void:
	var heist = _build(0)
	var t = _tray_tool(heist.level)
	assert_eq(t.pickup_time(), 1.0, "on the tray: a 1 s hold")
	t.position += Vector3(3, 0, 0)
	assert_eq(t.pickup_time(), t.PICKUP_TIME, "dropped elsewhere: as any tool")
	await _free(heist)


func test_tray_is_manual_spot() -> void:
	for s in [0, 1]:
		var heist = _build(s)
		var lvl: GrandBankLevel = heist.level
		var spot := GBRoomRoles.spot(lvl, "SEC")
		var surf := GBSecLostProperty.surface(lvl)
		assert_eq(Vector2(surf.x, surf.z), Vector2(spot.x, spot.z), "seed %d: the tray is over the room's spot" % s)
		var t = _tray_tool(lvl)
		assert_almost_eq(t.position.x, surf.x, 0.01)
		assert_almost_eq(t.position.z, surf.z, 0.01)
		assert_between(t.position.y, surf.y, surf.y + 0.3, "seed %d: the tool lies on the tray" % s)
		await _free(heist)


func test_reset() -> void:
	var heist = _build(0)
	var t = _tray_tool(heist.level)
	var home: Vector3 = t.position
	t.carried_by = 7
	t.position = home + Vector3(5, 0, 5)
	heist.reset_state()
	assert_eq(t.carried_by, 0, "Play again: nobody holds it")
	assert_eq(t.position, home, "Play again: back on the tray")
	await _free(heist)
