extends GutTest
## The architecture kit (Arch, scripts/levels/arch.gd): angled and curved walls
## block a player's capsule with no gaps but their doorways, columns block, the
## roofs and domes have the shape asked for, facade pieces stay visual only,
## paint_room paints walls and not doorways, everything mirrors on odd seeds,
## and static batching keeps the visuals while dropping the node count.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


class FakeHeist extends Node:
	var layout_seed := 0


## A test plot built with the kit the way a level would.
class KitLevel extends Level:
	func level_id() -> String:
		return "test_arch"

	func build_target() -> void:
		# A room x -6..6, z -12..-4 with a doorway in its south wall (x -1..1).
		_wall_x(-12, -6, 6)
		_wall_z(-6, -12, -4)
		_wall_z(6, -12, -4)
		_wall_x(-4, -6, -1)
		_wall_x(-4, 1, 6)
		# An angled wall in the yard, and a round tower with a door facing south.
		Arch.wall(self, Vector3(10, 0, -10), Vector3(14, 0, -6), C_WALL, WALL_H, WALL_T, false)
		Arch.curved_wall(self, Vector3(-14, 0, -10), 3.0, 0.0, 360.0, [Vector2(80, 100)], C_WALL, WALL_H, WALL_T, false)
		Arch.column(self, Vector3(3, 0, -8), 0.3)
		Arch.column(self, Vector3(4, 0, -6), 0.3)  # right under a light fitting's spot
		Arch.gable_roof(self, AABB(Vector3(-6, WALL_H, -12), Vector3(12, 1, 8)), 2.0)
		Arch.dome(self, Vector3(-14, WALL_H, -10), 3.0, 2.0, Color.GRAY, 12, 4, true)
		Arch.window(self, Vector3(-3, 0, -4), Vector3.BACK, 1.2, 1.4, 1.0, true)
		Arch.cornice(self, Vector3(-6, 0, -4), Vector3(6, 0, -4), Vector3.BACK, 3.0, Color.WHITE)
		Arch.door_arch(self, Vector3(0, 0, -4), Vector3.RIGHT, 2.0)
		Arch.tree(self, Vector3(8, 0, 2))
		Arch.lamp_post(self, Vector3(-8, 0, 2))
		Arch.fence(self, Vector3(16, 0, -14), Vector3(16, 0, -4))
		Arch.checker(self, Rect2(-6, -12, 12, 8), 0.0, 1.0, Color.WHITE, Color.BLACK)
		Arch.paint_room(self, Rect2(-6, -12, 12, 8), 0.0, Color(0.8, 0.7, 0.6), Color(0.3, 0.2, 0.1))


func _make(layout_seed := 0) -> Level:
	var h := FakeHeist.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	var lvl := KitLevel.new()
	lvl.heist = h
	add_child_autofree(lvl)
	lvl.build()
	return lvl


## Out of the physics world before the next layout (they'd overlap).
func _drop(lvl: Level) -> void:
	lvl.queue_free()
	await wait_physics_frames(2)


func _blocked(lvl: Level, a: Vector3, b: Vector3, radius := 0.38) -> bool:
	var space := lvl.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	q.transform = Transform3D(Basis.IDENTITY, a + Vector3(0, 0.97, 0))
	q.motion = b - a
	var hit := space.cast_motion(q)
	return not (hit.size() == 2 and hit[0] >= 0.999)


func test_angled_wall_blocks_and_mirrors() -> void:
	for s in [0, 1]:
		var lvl := _make(s)
		await wait_physics_frames(2)
		var m := -1.0 if s == 1 else 1.0
		# Straight across the wall's middle (12, -8), both ways.
		assert_true(_blocked(lvl, Vector3(m * 10.5, 0, -6.5), Vector3(m * 13.5, 0, -9.5)), "seed %d: the angled wall blocks" % s)
		assert_false(_blocked(lvl, Vector3(m * 9, 0, -2), Vector3(m * 9, 0, 0)), "seed %d: open ground stays open" % s)
		await _drop(lvl)


func test_curved_wall_has_no_gaps_but_its_door() -> void:
	for s in [0, 1]:
		var lvl := _make(s)
		await wait_physics_frames(2)
		var c := lvl._m(Vector3(-14, 0, -10))
		var leaks: Array[int] = []
		for deg in range(0, 360, 3):
			var a := deg_to_rad(deg + 1.5)
			var dir := Vector3(cos(a), 0, sin(a))
			if s == 1:
				dir.x = -dir.x
			# A small capsule (a guard squeezing, say) from inside to outside.
			var through := not _blocked(lvl, c + dir * 1.5, c + dir * 4.5, 0.2)
			var in_door := deg + 1.5 > 80.0 + 4.0 and deg + 1.5 < 100.0 - 4.0
			if through != in_door and not (deg + 1.5 > 76.0 and deg + 1.5 < 104.0):
				leaks.append(deg)
			if in_door:
				assert_true(through, "seed %d: the doorway at %d° is open" % [s, deg])
		assert_eq(leaks, [] as Array[int], "seed %d: the curve leaks nowhere" % s)
		await _drop(lvl)


func test_column_blocks_and_is_on_the_navmesh_region() -> void:
	var lvl := _make()
	await wait_physics_frames(2)
	assert_true(_blocked(lvl, Vector3(1.5, 0, -8), Vector3(4.5, 0, -8)), "a column blocks")
	var col := lvl.find_child("Column*", true, false) as StaticBody3D
	assert_not_null(col)
	assert_eq(col.get_parent(), lvl._nav, "solids bake into the navmesh")
	assert_eq(col.collision_layer, 1)


func test_a_column_to_the_ceiling_keeps_fittings_off_it() -> void:
	var lvl := _make()
	var near := 99.0
	var spots := 0
	for f in lvl.light_fittings():
		if f.y < 3.0:
			continue
		spots += 1
		near = minf(near, Vector2(f.x - 4.0, f.z + 6.0).length())
	assert_gt(spots, 0, "the room has fittings")
	assert_gt(near, 0.5, "none on the column (_ceiling_boxes reads cylinders)")


func test_roofs_and_dome_shapes() -> void:
	var lvl := _make()
	var gable: MeshInstance3D = lvl.find_child("GableRoof*", true, false)
	assert_not_null(gable)
	var box := gable.mesh.get_aabb()
	assert_almost_eq(box.end.y, Level.WALL_H + 2.0, 0.01, "the ridge is rise above the eaves")
	assert_almost_eq(box.size.x, 12.6, 0.01, "overhangs 0.3 each side")
	var dome := lvl.find_child("DomeBody*", true, false) as StaticBody3D
	assert_not_null(dome, "a solid dome has a body")
	await wait_physics_frames(2)
	# Nobody walks through the dome on the roof (stand on the tower's top: none here,
	# so sweep at dome height).
	var space := lvl.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(lvl._m(Vector3(-14, 7.0, -10)), lvl._m(Vector3(-14, 4.0, -10)), 1)
	assert_false(space.intersect_ray(q).is_empty(), "the dome is solid")


func test_facade_dressing_is_visual_only() -> void:
	var lvl := _make()
	for n in ["Window*", "Cornice*", "Arch*", "Checker*", "Paint*", "Pilaster*"]:
		for node in lvl.find_children(n, "MeshInstance3D", true, false):
			assert_false(node.get_parent() is CollisionObject3D, "%s is visual only" % node.name)
	assert_gt(lvl.find_children("Window*", "MeshInstance3D", true, false).size(), 0)
	await wait_physics_frames(2)
	# The window's wall is still the wall: and the door under the arch is still open.
	assert_false(_blocked(lvl, Vector3(0, 0, -2), Vector3(0, 0, -7)), "the doorway under the arch is open")


func test_fence_is_too_high_to_jump() -> void:
	var lvl := _make()
	var f := lvl.find_child("Fence*", true, false) as StaticBody3D
	var shape := (f.get_child(0) as CollisionShape3D).shape as BoxShape3D
	assert_gte(shape.size.y, Arch.EDGE_MIN)


func test_paint_room_paints_walls_not_doorways() -> void:
	var lvl := _make()
	var boxes := Arch.wall_boxes(lvl, 0.0)
	# The south wall (z -4) has a doorway x -1..1: two runs, the gap left bare.
	var runs := Arch.wall_runs(boxes, Vector3(-6, 0, -4), Vector3.RIGHT, 12.0, 0.0, Level.WALL_H)
	assert_eq(runs.size(), 2, "two stretches of wall either side of the door")
	assert_almost_eq(float(runs[0][1]), 5.15, 0.05, "the west stretch stops at the wall's end (x -0.85: walls overlap by WALL_T / 2)")
	assert_almost_eq(float(runs[1][0]), 6.85, 0.05, "the east one starts at the other")
	assert_almost_eq(float(runs[0][4]), -3.85, 0.01, "its room-side face")
	assert_gt(lvl.find_children("Paint*", "MeshInstance3D", true, false).size(), 0)


func test_paint_mirrors() -> void:
	var lvl := _make(1)
	var runs := Arch.wall_runs(Arch.wall_boxes(lvl, 0.0), Vector3(-6, 0, -4), Vector3.RIGHT, 12.0, 0.0, Level.WALL_H)
	assert_eq(runs.size(), 2, "wall_boxes come back unmirrored: same runs on a mirrored layout")


func test_arch_height_is_a_segment() -> void:
	assert_almost_eq(Arch.arch_height(0.0, 2.0, 2.9, 3.3), 3.3, 0.001)
	assert_almost_eq(Arch.arch_height(1.0, 2.0, 2.9, 3.3), 2.9, 0.001)
	assert_gt(Arch.arch_height(0.5, 2.0, 2.9, 3.3), 3.0)


func test_batching_merges_visuals_and_spares_the_rest() -> void:
	var lvl := _make()
	var before := lvl.find_children("*", "MeshInstance3D", true, false)
	var verts_before := 0
	var count_batchable := 0
	var bounds := AABB()
	for mi: MeshInstance3D in before:
		if Arch.batchable(lvl, mi):
			count_batchable += 1
			for s in mi.mesh.get_surface_count():
				var v: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				verts_before += v.size()
			var b := Arch._to_level(lvl, mi) * mi.mesh.get_aabb()
			bounds = b if bounds.size == Vector3.ZERO else bounds.merge(b)
	var nodes_before := lvl.find_children("*", "", true, false).size()
	var stats := Arch.batch_static(lvl)
	await wait_frames(1)
	assert_eq(stats.merged, count_batchable)
	assert_gt(stats.merged, stats.batches, "many meshes into fewer")
	var batches := lvl.find_children("StaticBatch*", "MeshInstance3D", false, false)
	assert_eq(batches.size(), stats.batches)
	var verts_after := 0
	var after_bounds := AABB()
	for mi: MeshInstance3D in batches:
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		verts_after += v.size()
		after_bounds = mi.mesh.get_aabb() if after_bounds.size == Vector3.ZERO else after_bounds.merge(mi.mesh.get_aabb())
	assert_eq(verts_after, verts_before, "every vertex kept")
	assert_almost_eq(after_bounds.position, bounds.position, Vector3.ONE * 0.01, "same place")
	assert_almost_eq(after_bounds.end, bounds.end, Vector3.ONE * 0.01, "same size")
	assert_lt(lvl.find_children("*", "", true, false).size(), nodes_before - stats.merged + stats.batches + 1, "fewer nodes")
	# Colliders stay; the van and the green zone (transparent) are untouched.
	assert_gt(lvl.find_children("Column*", "StaticBody3D", true, false).size(), 0)
	# The dispatch van (#395) merges its own meshes: body (painted), trim, lamps, panels.
	assert_eq(lvl._van.find_children("*", "MeshInstance3D", false, false).size(), 8, "the van keeps its meshes (it's painted)")
	assert_true((lvl._van as DispatchVan).paint_mesh().is_inside_tree(), "the painted body is still there")


func test_batching_spares_bank_obstacles_props_and_dressing() -> void:
	var h: Node = HeistScript.new()
	h.layout_seed = 0
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("bank")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	var lvl: Level = h.level
	var keep := {}
	for o in lvl.obstacles.values():
		for mi in (o as Node).find_children("*", "MeshInstance3D", true, false):
			keep[mi] = true
	for p in lvl.props:
		for mi in (p as Node).find_children("*", "MeshInstance3D", true, false):
			keep[mi] = true
	for b in lvl.find_children("Breach*", "StaticBody3D", true, false):
		for mi in b.find_children("*", "MeshInstance3D", true, false):
			keep[mi] = true
	var t0 := Time.get_ticks_usec()
	var stats := Arch.batch_static(lvl)
	print("[arch] bank batch: %d meshes into %d in %.1f ms" % [stats.merged, stats.batches, (Time.get_ticks_usec() - t0) / 1000.0])
	assert_gt(stats.merged, 150, "the bank's walls, floors and dressing merge")
	assert_lt(stats.batches, stats.merged / 2.0, "at least two meshes per batch on average")
	for mi in keep:
		assert_true(is_instance_valid(mi) and (mi as Node).is_inside_tree(), "kept: %s" % (mi as Node).get_path())
	# Every furnished box keeps its box (the dresser swaps it for a model).
	for d in lvl.find_children("Dress", "ObstacleDress", true, false):
		assert_not_null(ObstacleDress.box_mesh_of(d.get_parent()), "%s keeps its box" % d.get_parent().name)


## Every target batched (as on a windowed peer): its obstacles, props, loot,
## NPCs, breaches and the van keep their own meshes, a breach still hides in the
## assault, and every dressed box keeps the box its model replaces.
func test_batching_spares_the_moving_parts_on_every_target() -> void:
	for id in Levels.ALL:
		var h: Node = HeistScript.new()
		h.layout_seed = 0
		add_child_autofree(h)
		h.players_root = Node3D.new()
		add_child_autofree(h.players_root)
		h._swap_level(id)
		for g in h.get_guards():
			g.process_mode = Node.PROCESS_MODE_DISABLED
		for c in h.get_civilians():
			c.process_mode = Node.PROCESS_MODE_DISABLED
		var lvl: Level = h.level
		var keep := {}
		var owners: Array = lvl.obstacles.values() + lvl.props + lvl.bags + lvl.guards + lvl.civilians + lvl.cameras + [lvl._van]
		owners.append_array(lvl.find_children("Breach*", "StaticBody3D", true, false))
		for o in owners:
			if o is Node:
				for mi in (o as Node).find_children("*", "MeshInstance3D", true, false):
					keep[mi] = true
		var stats := Arch.batch_static(lvl)
		# 16: the old van's four wheel boxes batched here; the dispatch van (#395)
		# merges its own meshes.
		assert_gt(stats.merged, 16, "%s: its static visuals merge" % id)
		var lost := 0
		for mi in keep:
			if not (is_instance_valid(mi) and (mi as Node).is_inside_tree()):
				lost += 1
		assert_eq(lost, 0, "%s: nothing that moves, hides or is used loses its mesh" % id)
		for d in lvl.find_children("Dress", "ObstacleDress", true, false):
			assert_not_null(ObstacleDress.box_mesh_of(d.get_parent()), "%s: %s keeps its box" % [id, d.get_parent().name])
		lvl.open_breaches()
		for b in lvl.find_children("Breach*", "StaticBody3D", true, false):
			assert_false((b as Node3D).visible, "%s: %s hides" % [id, b.name])
		h.queue_free()
		await wait_physics_frames(2)


## A sawtooth block's solid follows its drawn teeth: a ray down anywhere lands on
## the tooth's slope (not on air above it), and every slope is too steep to walk.
func test_sawtooth_solid_matches_the_teeth_and_cannot_be_walked() -> void:
	for s in [0, 1]:
		var lvl := _make(s)
		var area := AABB(Vector3(20, 0.5, -10), Vector3(6, 1, 5))
		var teeth := 6
		var rise := 0.9
		Arch.sawtooth_solid(lvl, "Teeth", area, teeth, rise, 0.0)
		await wait_physics_frames(2)
		var space := lvl.get_world_3d().direct_space_state
		var depth := area.size.z / teeth
		for k in 24:
			var z := area.position.z + area.size.z * (k + 0.5) / 24.0
			var frac := fmod(z - area.position.z, depth) / depth
			var expect := area.position.y + rise * (1.0 - frac)
			var x := -23.0 if s == 1 else 23.0
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 4, z), Vector3(x, -1, z), 1))
			assert_false(hit.is_empty(), "seed %d z %.2f: solid" % [s, z])
			if hit.is_empty():
				continue
			assert_almost_eq((hit.position as Vector3).y, expect, 0.06, "seed %d z %.2f: on the tooth, not above it" % [s, z])
			assert_lt((hit.normal as Vector3).y, cos(deg_to_rad(45.0)), "seed %d z %.2f: too steep to walk" % [s, z])
		_drop(lvl)
		await wait_physics_frames(2)
