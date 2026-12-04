extends GutTest
## The builders' kit (#505, vault routes plan "routes and tools", Task 10): a
## thermal drill and a thermal charge lie in tonight's wing under renovation,
## on free floor; the kit's drill works like the van's; Play again puts them back.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const Sec := preload("res://tests/unit/test_gb_room_sec.gd")

var me: Node3D


func _build(layout_seed: int) -> Node:
	var heist = HeistScript.new()
	heist.layout_seed = layout_seed
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("grand_bank")
	return heist


func _free(heist) -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


func _kit(lvl: Level) -> Array:
	var out := []
	for t in lvl.site_tools:
		if str(t.name) in ["BuildersDrill", "BuildersCharge"]:
			out.append(t)
	return out


func test_kit_in_tonights_wing() -> void:
	for v in GBVariants.RENO_WINGS.size():
		var s := Sec.seed_for("reno", GBVariants.RENO_WINGS.size(), v)
		assert_gte(s, 0, "a seed with reno %d" % v)
		for layout in [s, s + 1]:  # and its mirror image
			var heist = _build(layout)
			var lvl: GrandBankLevel = heist.level
			await wait_physics_frames(2)
			var wing := GBRenKit.wing(lvl)
			assert_eq(wing, lvl.variants.reno, "the same wing GBVariants renovated")
			var row: Array = GBRenKit.KIT[wing]
			var kit := _kit(lvl)
			assert_eq(kit.size(), 2, "seed %d: two tools" % layout)
			var ids := []
			var space := lvl.get_world_3d().direct_space_state
			for t in kit:
				ids.append(t.tool_id)
				var p: Vector3 = lvl._m(t.position)
				assert_true(GrandBankRooms.contains(row[0], int(row[1]), p), "seed %d: %s lies in %s" % [layout, t.tool_id, row[0]])
				# On free floor: floor under it, nothing solid where it lies or a player stands to take it.
				var floor_y := Storey.y(int(row[1]))
				var down := PhysicsRayQueryParameters3D.create(t.global_position, t.global_position - Vector3(0, 1, 0), 1)
				var hit := space.intersect_ray(down)
				assert_false(hit.is_empty(), "seed %d: floor under the %s" % [layout, t.tool_id])
				if not hit.is_empty():
					assert_almost_eq(hit.position.y, floor_y, 0.15, "on the storey's floor")
				var shape := BoxShape3D.new()
				shape.size = Vector3(1.4, 1.6, 1.4)
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = shape
				q.collision_mask = 1
				q.transform = Transform3D(Basis.IDENTITY, lvl.to_global(lvl._m(Vector3(p.x, floor_y + 0.9, p.z))))
				var hits := space.intersect_shape(q, 4)
				var names := hits.map(func(h: Dictionary) -> String: return "%s@%s" % [h.collider.name, lvl._m(lvl.to_local(h.collider.global_position))])
				assert_eq(hits.size(), 0, "seed %d: nothing solid round the %s %s" % [layout, t.tool_id, names])
			ids.sort()
			assert_eq(ids, ["drill", "thermal_charge"])
			await _free(heist)


func test_kit_tools_work() -> void:
	var heist = _build(0)
	var lvl: GrandBankLevel = heist.level
	heist.reset_state()
	heist.start_heist()
	heist.unmasked_ids = PackedInt32Array()
	var drill = null
	for t in _kit(lvl):
		if t.tool_id == "drill":
			drill = t
	var id := me.name.to_int()
	drill.carried_by = id
	assert_eq(heist.carried_tool(id), "drill", "the kit's drill is a drill to the heist")
	me.global_position = lvl._m(Vector3(-13, -3.7, -6))
	var offer: Dictionary = lvl.obstacles["cellar_wall"].get_interaction("cellar_wall", id)
	assert_true(str(offer.get("hold_action", "")).begins_with("drill:"), "it drills the cellar's thin wall like the van's: %s" % offer)
	drill.carried_by = 0
	await _free(heist)


func test_reset() -> void:
	var heist = _build(0)
	var homes := {}
	for t in _kit(heist.level):
		homes[t] = t.position
		t.carried_by = 7
		t.position += Vector3(2, 0, 2)
	heist.reset_state()
	for t in homes:
		assert_eq(t.carried_by, 0)
		assert_eq(t.position, homes[t], "Play again: %s back on site" % t.tool_id)
	await _free(heist)
