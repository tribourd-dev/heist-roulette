extends GutTest
## The level framework (#53): every registered target builds and hands the
## rules what they need. See docs/superpowers/specs/2026-11-28-levels-hostages-design.md.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _heist() -> Node:
	var heist = HeistScript.new()
	add_child_autofree(heist)
	return heist


func test_registry_order_matches_all() -> void:
	assert_eq(Levels.ORDER.size(), Levels.ALL.size())
	for id in Levels.ORDER:
		assert_true(Levels.has(id), id)


func test_every_level_builds() -> void:
	for id in Levels.ORDER:
		var lvl: Level = Levels.create(id)
		lvl.heist = _heist()
		add_child_autofree(lvl)
		lvl.build()
		assert_eq(lvl.level_id(), id)
		assert_ne(lvl.display_name(), "", id)
		assert_gt(lvl.brief().size(), 0, "%s has a brief" % id)
		assert_gt(lvl.bags.size(), 0, "%s has loot" % id)
		assert_gt(lvl.guards.size(), 0, "%s has guards" % id)
		assert_not_null(lvl.van_door, "%s has the shared van" % id)


func test_positions_on_floor() -> void:
	for id in Levels.ORDER:
		var lvl: Level = Levels.create(id)
		lvl.heist = _heist()
		add_child_autofree(lvl)
		lvl.build()
		for g in lvl.guards:
			assert_almost_eq(g.position.y, 0.0, 0.01, "%s/%s" % [id, g.name])
		for b in lvl.bags:
			assert_between(b.position.y, 0.0, 2.0, "%s/%s" % [id, b.name])


func test_names_unique() -> void:
	for id in Levels.ORDER:
		var lvl: Level = Levels.create(id)
		lvl.heist = _heist()
		add_child_autofree(lvl)
		lvl.build()
		var seen := {}
		for n in lvl.guards + lvl.cameras + lvl.bags:
			assert_false(seen.has(n.name), "%s: %s twice" % [id, n.name])
			seen[n.name] = true


func test_next_id_wraps() -> void:
	assert_eq(Levels.next_id(Levels.ORDER[-1]), Levels.ORDER[0])


func test_unknown_id_falls_back_to_default() -> void:
	assert_eq(Levels.create("nope").level_id(), Levels.DEFAULT)


func test_heist_loads_the_bank_by_default() -> void:
	var heist := _heist()
	assert_eq(heist.level_id, "bank")
	assert_eq(heist.level.get_parent(), heist)
	assert_eq(heist.level.name, "bank")
	assert_eq(heist.brief(), BankLevel.BRIEF)
	# The rules see the level's content.
	assert_eq(heist._bags, heist.level.bags)
	assert_eq(heist.get_teller(), heist.level.teller)
	assert_eq(heist.get_items().size(), heist.level.bags.size() + HeistScript.VAN_TOOLS.size())


func test_van_tools_are_shared_not_level_content() -> void:
	var heist := _heist()
	for t in heist.get_tools():
		assert_eq(t.get_parent(), heist, "%s stays with the van" % t.name)
