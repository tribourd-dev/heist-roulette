extends GutTest
## The level framework (#53): every registered target builds and hands the
## rules what they need. See docs/superpowers/specs/2026-11-28-levels-hostages-design.md.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _heist() -> Node:
	var heist = HeistScript.new()
	add_child_autofree(heist)
	return heist


## Every target on the board, built once for the read-only tests below (#437:
## each test used to build all of them again). Built in the tree, as before, then
## taken out of it at once, so nothing moves between the tests that read them.
var _built: Array[Level] = []


func _every_level() -> Array[Level]:
	if _built.is_empty():
		for id in Levels.ORDER:
			var heist: Node = HeistScript.new()
			add_child(heist)
			var lvl: Level = Levels.create(id)
			lvl.heist = heist
			add_child(lvl)
			lvl.build()
			remove_child(lvl)
			remove_child(heist)
			_built.append(lvl)
	return _built


func after_all() -> void:
	for lvl in _built:
		lvl.heist.free()
		lvl.free()
	_built.clear()


func test_registry_order_matches_all() -> void:
	for id in Levels.ORDER:
		assert_true(Levels.has(id), id)
	for id in Levels.ALL:
		assert_true(id in Levels.ORDER or id == "training", "%s is on the job board (only the tutorial's warehouse isn't)" % id)


func test_every_level_builds() -> void:
	var built := _every_level()
	for k in Levels.ORDER.size():
		var id: String = Levels.ORDER[k]
		var lvl := built[k]
		assert_eq(lvl.level_id(), id)
		assert_ne(lvl.display_name(), "", id)
		assert_gt(lvl.brief().size(), 0, "%s has a brief" % id)
		assert_gt(lvl.bags.size(), 0, "%s has loot" % id)
		assert_gt(lvl.guards.size(), 0, "%s has guards" % id)
		assert_not_null(lvl.van_door, "%s has the shared van" % id)


func test_positions_on_floor() -> void:
	var built := _every_level()
	for k in Levels.ORDER.size():
		var id: String = Levels.ORDER[k]
		var lvl := built[k]
		# On a storey's floor (#259: basements, mezzanines and roofs count). A guard
		# not on shift yet (the Head Office's night guards, until closing time) waits
		# off the map, as a retired guard does.
		for g in lvl.guards:
			if g.get("off_duty") == true:
				continue
			assert_almost_eq(g.position.y, Storey.y(Storey.of(g.position.y)), 0.01, "%s/%s" % [id, g.name])
		for b in lvl.bags:
			var above: float = b.position.y - Storey.y(Storey.of(b.position.y - 0.5))
			assert_between(above, 0.0, 2.5, "%s/%s" % [id, b.name])


func test_names_unique() -> void:
	var built := _every_level()
	for k in Levels.ORDER.size():
		var id: String = Levels.ORDER[k]
		var lvl := built[k]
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
	assert_eq(heist.brief().slice(2, 2 + BankLevel.BRIEF.size()), BankLevel.BRIEF, "the level's brief, after the job's line (#227) and the score line")
	assert_eq(heist.brief()[2 + BankLevel.BRIEF.size()], heist.level.ways_in()[0], "then its ways in (#259)")
	# The rules see the level's content.
	assert_eq(heist._bags, heist.level.bags)
	assert_eq(heist.get_teller(), heist.level.teller)
	assert_eq(heist.get_items().size(), heist.level.bags.size() + HeistScript.VAN_TOOLS.size() + heist.level.prop_items.size())


func test_van_tools_are_shared_not_level_content() -> void:
	var heist := _heist()
	for t in heist.get_tools():
		assert_eq(t.get_parent(), heist, "%s stays with the van" % t.name)


func test_level_swap_keeps_node_names() -> void:
	var heist := _heist()
	var old: Level = heist.level
	var guard_names := []
	for g in heist.level.guards:
		guard_names.append(str(g.get_path()))
	heist.set_level("bank")  # a rebuild of the same target
	assert_ne(heist.level, old, "a fresh Level")
	assert_false(is_instance_valid(old) and old.is_inside_tree(), "the old one is gone")
	assert_eq(heist.level.name, "bank", "same node name, not bank2")
	var after := []
	for g in heist.level.guards:
		after.append(str(g.get_path()))
	assert_eq(after, guard_names)
	assert_eq(heist._bags, heist.level.bags, "the rules see the new loot")


func test_swap_resets_tools_and_state() -> void:
	var heist := _heist()
	var drill = heist.get_tools()[0]
	drill.global_position = Vector3(5, 0.25, -5)  # moved off the rack
	heist.cash = 500
	heist.set_level("bank")
	assert_eq(heist.cash, 0)
	assert_almost_eq(drill.global_position.z, HeistScript.RACK_Z0, 0.01, "back on the rack")
	assert_eq(heist.get_items().size(), heist.level.bags.size() + HeistScript.VAN_TOOLS.size() + heist.level.prop_items.size())


func test_set_level_only_in_staging() -> void:
	var heist := _heist()
	heist.start_heist()
	var before: Level = heist.level
	heist.set_level("bank")
	assert_eq(heist.level, before, "no swaps mid-heist")


func test_set_level_ignores_unknown_ids() -> void:
	var heist := _heist()
	var before: Level = heist.level
	heist.set_level("nope")
	assert_eq(heist.level, before)


func test_job_board() -> void:
	var heist := _heist()
	var label: Label3D = heist.get_node("JobLabel")
	assert_string_contains(label.text, "The Prosperous & Unassailable Bank")
	var info: Dictionary = heist.get_interaction("job_board", 2)
	assert_true(info.get("info_only", false), "only the host picks the job: the crew gets a hint")
	info = heist.get_interaction("job_board", 1)
	assert_eq(info.prompt, "Pick the job")
	assert_eq(info.time, 0.0, "a press opens the picker (JobPicker)")


func test_level_syncs_wait_for_each_peer() -> void:
	var heist := _heist()
	var syncs: Array[MultiplayerSynchronizer] = heist._level_syncs()
	assert_gt(syncs.size(), 0)
	for sync in syncs:
		assert_false(sync.public_visibility, "%s hidden until the peer has built the level" % sync.get_parent().name)
	heist.set_level("bank")
	for sync in heist._level_syncs():
		assert_false(sync.public_visibility, "and again after a switch")


## K2 (Phase 8): one ceiling per building; the depot's garage and office keep
## the alley between them open to the sky.
func test_ceilings_per_building() -> void:
	var built := _every_level()
	for k in Levels.ORDER.size():
		var id: String = Levels.ORDER[k]
		var lvl := built[k]
		var roofs := lvl.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Ceiling"))
		if lvl.roofs.is_empty():
			assert_eq(roofs.size(), lvl.buildings.size(), id)
			assert_gt(roofs.size(), 0, "%s has a ceiling" % id)
		else:
			# Storeys (#259): a slab over a building replaces its ceiling there, so
			# count coverage instead: every point inside every building has a
			# ceiling or a slab right over it (a stacked building may have no
			# visual ceiling at all).
			for b in lvl.buildings:
				var gaps := 0
				var n := 0
				for i in 9:
					for j in 9:
						var p := Vector3(lerpf(b.position.x + 0.4, b.end.x - 0.4, i / 8.0), 0, lerpf(b.position.z + 0.4, b.end.z - 0.4, j / 8.0))
						n += 1
						gaps += 0 if _covered(lvl, roofs, b, p) else 1
				assert_eq(gaps, 0, "%s: building %s covered (%d of %d points open)" % [id, b, gaps, n])
		if id == "depot":
			# #259: the wash bay, the garage (one storey-1 box: a double-height hall),
			# its parts store, the office and its control room, the staff block, the basement.
			assert_eq(lvl.buildings.size(), 7, "wash bay, garage, parts store, office x2, staff block, basement")
			for b in lvl.buildings:
				for y in [1.0, 5.0]:
					assert_false(b.has_point(Vector3(4, y, -20)), "the alley between them stays open (y %.0f)" % y)


## Is floor point `p` (x/z) inside building `b` under one of its ceilings, or a slab at its top?
func _covered(lvl: Level, ceilings: Array, b: AABB, p: Vector3) -> bool:
	for c: MeshInstance3D in ceilings:
		var size: Vector3 = (c.mesh as BoxMesh).size
		if absf(c.position.y - (b.end.y + 0.1)) < 0.05 and absf(p.x - c.position.x) <= size.x / 2.0 and absf(p.z - c.position.z) <= size.z / 2.0:
			return true
	for r: AABB in lvl.roofs:
		if absf(r.position.y - (b.end.y + 0.2)) < 0.4 and p.x >= r.position.x and p.x <= r.end.x and p.z >= r.position.z and p.z <= r.end.z:
			return true
	return false


func test_a_new_session_after_the_tutorial_leaves_the_warehouse() -> void:
	# #406: the tutorial sets the level to "training" and the heist node lives on,
	# so the next hosted game started in the warehouse, where the job board is off.
	assert_eq(Levels.session_level("training", "", false), Levels.DEFAULT, "a normal session after the tutorial: back to the bank")
	assert_eq(Levels.session_level("training", "", true), "", "the tutorial itself keeps its warehouse")
	var was := Levels.all_levels
	Levels.all_levels = true  # jewelry on the board
	assert_eq(Levels.session_level("jewelry", "", false), "", "a target the crew picked stays picked")
	Levels.all_levels = false  # the launch board: just the bank
	assert_eq(Levels.session_level("jewelry", "", false), Levels.DEFAULT, "any level off the job board, not just the warehouse")
	assert_eq(Levels.session_level("grand_bank", "", false), "", "the Head Office is on the launch board (stage 6's swap): it stays picked")
	Levels.all_levels = was
	assert_eq(Levels.session_level("bank", "casino", false), "casino", "--level wins")
	assert_eq(Levels.session_level("bank", "training", false), "training", "--level=training is a deliberate choice")
