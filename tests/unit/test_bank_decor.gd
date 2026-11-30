extends GutTest
## Bank environment part B (#70): light fittings under every ceiling and flat
## wall decor. Both are visual only: no collision, no lights, nothing on the
## navmesh.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var _heist: Node
var _players: Node3D


func _build(id: String, layout_seed: int) -> Level:
	await _clear()
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child(h)
	_heist = h
	h.players_root = Node3D.new()
	add_child(h.players_root)
	_players = h.players_root
	h._swap_level(id)
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _clear() -> void:
	if is_instance_valid(_heist):
		_heist.queue_free()
	if is_instance_valid(_players):
		_players.queue_free()
	_heist = null
	_players = null
	await wait_physics_frames(2)


func after_each() -> void:
	await _clear()


func test_light_spots_grid() -> void:
	var spots := Level.light_spots(Rect2(0, 0, 10, 6), 3.0)
	assert_gt(spots.size(), 1)
	for p in spots:
		assert_between(p.x, Level.LIGHT_MARGIN, 10.0 - Level.LIGHT_MARGIN, "inside the room, off the walls")
		assert_between(p.z, Level.LIGHT_MARGIN, 6.0 - Level.LIGHT_MARGIN)
		assert_eq(p.y, 3.0)
	assert_eq(Level.light_spots(Rect2(0, 0, 2, 2), 3.0).size(), 0, "no fittings in a closet-sized strip")


func test_every_target_has_light_fittings_under_its_ceilings() -> void:
	for level_id: String in ["bank", "jewelry", "casino", "depot"]:
		var lvl: Level = await _build(level_id, 0)
		var mmi := lvl.get_node_or_null("LightFittings") as MultiMeshInstance3D
		assert_not_null(mmi, "%s has light fittings" % level_id)
		if mmi == null:
			continue
		assert_gt(mmi.multimesh.instance_count, 4, level_id)
		assert_eq(mmi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadows")
		var spots := lvl.light_fittings()
		assert_eq(spots.size(), mmi.multimesh.instance_count)
		for i in spots.size():
			var p := spots[i]
			var inside := false
			for b: AABB in lvl.buildings:
				var x := lvl._m(p).x  # buildings are unmirrored; mirroring flips x only
				if x > b.position.x and x < b.end.x and p.z > b.position.z and p.z < b.end.z and absf(p.y - (b.end.y - Level.LIGHT_SIZE.y / 2.0)) < 0.01:
					inside = true
			assert_true(inside, "%s fitting %d inside a building, just under its ceiling" % [level_id, i])


func test_bank_wall_decor_hangs_on_walls() -> void:
	for layout_seed in [0, 1]:
		var lvl: Level = await _build("bank", layout_seed)
		await wait_physics_frames(3)
		var decor := lvl.find_children("Decor*", "Node3D", false, false)
		assert_eq(decor.size(), 6, "seed %d: emblem, clock, four paintings" % layout_seed)
		for n: Node3D in decor:
			var d := n.get_node_or_null("Dress") as ObstacleDress
			assert_true(d != null and d.dressed(), "%s dressed" % n.name)
			assert_eq(n.find_children("*", "CollisionShape3D", true, false).size(), 0, "visual only")
			# Its front faces the room: a wall right behind it, nothing in front.
			var mi: MeshInstance3D = null
			for c in n.get_children():
				if c is MeshInstance3D and c.has_node("Model"):
					mi = c
			assert_not_null(mi)
			if mi == null:
				continue
			var holder: Node3D = mi.get_node("Model")
			var front: Vector3 = (n.global_basis * holder.transform.basis * Vector3(0, 0, 1)).normalized()
			var space := n.get_world_3d().direct_space_state
			var behind := space.intersect_ray(PhysicsRayQueryParameters3D.create(n.global_position, n.global_position - front * 0.4))
			var ahead := space.intersect_ray(PhysicsRayQueryParameters3D.create(n.global_position, n.global_position + front * 0.4))
			assert_false(behind.is_empty(), "seed %d %s: a wall behind it" % [layout_seed, n.name])
			assert_true(ahead.is_empty(), "seed %d %s: faces the room" % [layout_seed, n.name])
