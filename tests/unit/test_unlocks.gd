extends GutTest
## Unlocks, the Locker and cosmetics (#78): the catalogue matches the spec,
## buying and equipping follow the rules, and looks apply. Cosmetic only.

const ProfileScript := preload("res://scripts/autoload/profile.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")

var prof


func before_each() -> void:
	prof = ProfileScript.new()
	prof.path = "user://test_unlocks_%d.json" % randi()
	add_child_autofree(prof)
	prof.data = ProfileScript.fresh()


func after_each() -> void:
	DirAccess.remove_absolute(prof.path)


func test_catalogue_matches_spec() -> void:
	assert_eq(Unlocks.CATALOGUE.size(), 25 + Perks.IDS.size(), "the 24 from the spec + the tutorial's Graduate mask + the gear perks (#231)")
	assert_eq(Unlocks.ids_of("mask").size(), 9)
	assert_eq(Unlocks.ids_of("outfit").size(), 8)
	assert_eq(Unlocks.ids_of("van").size(), 4)
	assert_eq(Unlocks.ids_of("tool_skin").size(), 4)
	assert_eq(Unlocks.get_def("mask_crown").rank, 40)
	assert_eq(Unlocks.get_def("mask_crown").price, 75000)
	for id in ProfileScript.STARTERS:
		assert_eq(Unlocks.get_def(id).price, 0, "%s is a free starter" % id)
	for id in Unlocks.CATALOGUE:
		assert_lte(Unlocks.get_def(id).rank, Progression.MAX_RANK, id)


func test_tool_skins_name_real_tools() -> void:
	for id in Unlocks.ids_of("tool_skin"):
		assert_true(Tools.DEFS.has(Unlocks.get_def(id).look.tool), id)


func test_rank_gates_buying() -> void:
	prof.data.cash = 100000
	assert_eq(Unlocks.can_buy(prof.data, "mask_skull"), "Reach rank 5")
	assert_false(prof.buy("mask_skull"))
	prof.data.xp = Progression.xp_for_rank(5)
	assert_eq(Unlocks.can_buy(prof.data, "mask_skull"), "")
	assert_true(prof.buy("mask_skull"))
	assert_eq(prof.data.cash, 100000 - 6000)


func test_cash_gates_buying_exactly() -> void:
	prof.data.xp = Progression.xp_for_rank(2)
	prof.data.cash = 1999
	assert_eq(Unlocks.can_buy(prof.data, "mask_clown"), "Need $1")
	prof.data.cash = 2000
	assert_true(prof.buy("mask_clown"))
	assert_eq(prof.data.cash, 0)


func test_no_double_buy() -> void:
	prof.data.xp = Progression.xp_for_rank(2)
	prof.data.cash = 10000
	assert_true(prof.buy("mask_clown"))
	assert_eq(Unlocks.can_buy(prof.data, "mask_clown"), "Owned")
	assert_false(prof.buy("mask_clown"))
	assert_eq(prof.data.cash, 8000)


func test_equip_only_owned() -> void:
	assert_false(prof.equip("mask_gold"), "not owned")
	assert_true(prof.equip("outfit_navy"), "a free starter")
	assert_eq(prof.data.equipped.outfit, "outfit_navy")
	assert_true(prof.is_equipped("outfit_navy"))


func test_tool_skins_toggle_one_per_tool() -> void:
	prof.data.owned.append_array(["skin_gold_drill", "skin_chrome_lockpicks"])
	assert_true(prof.equip("skin_gold_drill"))
	assert_true(prof.equip("skin_chrome_lockpicks"))
	assert_eq(prof.data.equipped.tool_skins.size(), 2)
	assert_eq(Unlocks.tool_skin_look(prof.data.equipped.tool_skins, "drill").color, Color(1.0, 0.78, 0.25))
	assert_true(prof.equip("skin_gold_drill"), "again = unequip")
	assert_eq(prof.data.equipped.tool_skins, ["skin_chrome_lockpicks"])
	assert_eq(Unlocks.tool_skin_look(prof.data.equipped.tool_skins, "laptop"), {})


func test_buy_persists() -> void:
	prof.data.xp = Progression.xp_for_rank(3)
	prof.data.cash = 5000
	prof.buy("outfit_olive")
	var again = ProfileScript.new()
	add_child_autofree(again)
	again.load_profile(prof.path)
	assert_has(again.data.owned, "outfit_olive")
	assert_eq(again.data.cash, 3500)


func test_every_mask_look_builds() -> void:
	var node := MeshInstance3D.new()
	add_child_autofree(node)
	for id in Unlocks.ids_of("mask"):
		PlayerScript.apply_mask_look(node, Unlocks.get_def(id).look)
		# A generated model (#282) or, without one, the programmer-art shape.
		assert_true(node.mesh != null or node.has_node("MaskModel"), id)
	var shape_only: Dictionary = Unlocks.get_def("mask_crown").look.duplicate()
	shape_only.erase("model")
	PlayerScript.apply_mask_look(node, shape_only)
	assert_not_null(node.mesh, "the fallback shape builds")
	assert_gt(node.get_child_count(), 0, "the crown is an extra")


func test_locker_builds_every_tab() -> void:
	var locker := Locker.new()
	add_child_autofree(locker)
	assert_eq(locker._tabs.get_tab_count(), Unlocks.KINDS.size())
