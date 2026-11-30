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


func test_every_target_has_light_fittings_clear_of_walls() -> void:
	for level_id: String in ["bank", "jewelry", "casino", "depot", "museum", "marina", "training"]:
		for layout_seed in [0, 1]:
			var lvl: Level = await _build(level_id, layout_seed)
			var where := "%s seed %d" % [level_id, layout_seed]
			var mmi := lvl.get_node_or_null("LightFittings") as MultiMeshInstance3D
			assert_not_null(mmi, "%s has light fittings" % where)
			if mmi == null:
				continue
			assert_gt(mmi.multimesh.instance_count, 4, where)
			assert_eq(mmi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadows")
			var spots := lvl.light_fittings()
			assert_eq(spots.size(), mmi.multimesh.instance_count)
			var walls := _wall_rects(lvl)
			var half := Vector2(Level.LIGHT_SIZE.x, Level.LIGHT_SIZE.z) / 2.0
			for i in spots.size():
				var p := spots[i]
				var panel := Rect2(Vector2(p.x, p.z) - half, half * 2.0)
				for w: Array in walls:
					if w[1] == Storey.of(p.y - Level.WALL_H / 2.0):  # walls on the fitting's own storey
						assert_false((w[0] as Rect2).intersects(panel), "%s fitting %d at %s crosses a wall" % [where, i, p])
				if level_id == "museum":
					var u := lvl._m(p)
					assert_false(u.x > -8.0 and u.x < 8.0 and u.z > -32.5 and u.z < -19.5 and p.y > 1.0,
						"%s fitting %d at %s hangs in the atrium void" % [where, i, p])
				var inside := false
				for b: AABB in lvl.buildings:
					var x := lvl._m(p).x  # buildings are unmirrored; mirroring flips x only
					if x > b.position.x and x < b.end.x and p.z > b.position.z and p.z < b.end.z and absf(p.y - (b.end.y - Level.LIGHT_SIZE.y / 2.0)) < 0.01:
						inside = true
				assert_true(inside, "%s fitting %d inside a building, just under its ceiling" % [where, i])


## Every collider reaching the ceiling, as a footprint (from world transforms).
func _wall_rects(lvl: Level) -> Array:
	var out: Array = []  # [Rect2 footprint, storey]
	for cs: CollisionShape3D in lvl.find_children("*", "CollisionShape3D", true, false):
		if not (cs.get_parent() is StaticBody3D) or not (cs.shape is BoxShape3D):
			continue
		var size: Vector3 = (cs.shape as BoxShape3D).size
		var box: AABB = lvl.global_transform.affine_inverse() * cs.global_transform * AABB(-size / 2.0, size)
		var top := Storey.y(Storey.of(box.position.y)) + Level.WALL_H - 0.2  # any storey (#259)
		if box.end.y >= top and box.position.y <= top:
			out.append([Rect2(box.position.x, box.position.z, box.size.x, box.size.z), Storey.of(box.position.y)])
	return out


func test_roofed_bank_rooms_are_lit_too() -> void:
	var lvl: Level = await _build("bank", 0)
	var office := false
	var vault := false
	for p in lvl.light_fittings():
		if p.x > -15.0 and p.x < -2.0 and p.z > -22.0 and p.z < -10.0:
			office = true
		if p.x > 3.0 and p.x < 13.0 and p.z > -22.0 and p.z < -14.0:
			vault = true
	assert_true(office, "the security office (under the roof) has fittings")
	assert_true(vault, "so does the vault")


func test_fittings_dim_in_lockdown() -> void:
	var day: Dictionary = Lighting.params(0.0, false, 0.0)
	var lockdown: Dictionary = Lighting.params(1.0, false, 1.0)
	assert_lt(lockdown.fittings_energy, day.fittings_energy * 0.3, "the alarm darkens the panels too")
	var lvl: Level = await _build("bank", 0)
	assert_not_null(lvl.light_fittings_material(), "Lighting can reach the panels")


func test_bank_wall_decor_hangs_on_walls() -> void:
	for id: String in ["prop_bank_emblem", "prop_wall_clock", "prop_painting"]:
		assert_true(ItemModels.has_model(id), "%s loads (an LFS pointer? run git lfs pull)" % id)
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
