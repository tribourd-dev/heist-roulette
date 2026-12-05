extends GutTest
## The High Street Branch's finishes (#617): the Grand Bank's textures in the
## Branch Office's green, by flat colour; they re-skin the batches and change
## no collider or navmesh.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _level(seed_value: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("high_street")
	return h.level


func test_finish_by_colour() -> void:
	assert_eq(HSSurfaces.finish(Level.C_WALL), "patina", "walls: green marble, not the Grand Bank's ashlar")
	assert_eq(HSSurfaces.finish(Level.C_CEILING), "coffer")
	assert_eq(HSSurfaces.finish(Level.C_STEEL), "tread")
	assert_eq(HSSurfaces.finish(Level.C_GROUND), "setts")
	assert_eq(HSSurfaces.finish(HighStreetLevel.FLOOR_COLOR[HSRooms.PUBLIC]), "terrazzo")
	assert_eq(HSSurfaces.finish(HighStreetLevel.FLOOR_COLOR[HSRooms.VAULT]), "terrazzo")
	assert_eq(HSSurfaces.finish(HighStreetLevel.FLOOR_COLOR[HSRooms.STAFF]), "sealed_concrete")
	assert_eq(HSSurfaces.finish(HSOutdoors.C_NEIGHBOUR), "ashlar")
	assert_eq(HSSurfaces.finish(Color(0.8, 0.65, 0.2)), "", "brass, gold, props: their own colours")


func test_finishes_apply_and_leave_colliders_and_navmesh_alone() -> void:
	var lvl := _level(1)
	var before := _colliders(lvl)
	var nav_before := _nav_polys(lvl)
	Arch.batch_static(lvl, Arch.BATCH_CELL, true)  # what a window does (headless skips it)
	lvl.apply_surface_finishes()
	assert_gt(HSSurfaces.last_count, 30, "the shell's batches are re-skinned")
	assert_lt(HSSurfaces.last_ms, 1000.0, "a small part of the build")
	var found := {}
	var green_walls := false
	for mi: MeshInstance3D in lvl.find_children("*", "MeshInstance3D", true, false):
		var m := mi.get_active_material(0) as StandardMaterial3D if mi.mesh != null else null
		if m == null or m.albedo_texture == null or not m.albedo_texture.resource_path.begins_with(GBSurfaces.DIRECTORY):
			continue
		found[m.albedo_texture.resource_path.get_file().get_basename()] = true
		if m.normal_texture != null and m.albedo_color.g > m.albedo_color.r + 0.05:
			green_walls = true
		assert_eq(mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV].size(), mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(), "UVs on every vertex")
	for f in ["terrazzo", "coffer", "tread", "setts", "sealed_concrete"]:
		assert_true(found.has(f), "%s is on the level" % f)
	assert_true(green_walls, "the walls carry the Branch Office's green")
	assert_eq(_colliders(lvl), before, "no collider moved, resized or appeared")
	assert_eq(_nav_polys(lvl), nav_before, "the navmesh is untouched")


func _colliders(lvl: Level) -> int:
	var h := 0
	for c: CollisionShape3D in lvl.find_children("*", "CollisionShape3D", true, false):
		h = hash([h, c.global_position.snapped(Vector3.ONE * 0.01), c.shape.get_class()])
	return h


func _nav_polys(lvl: Level) -> int:
	var n := 0
	for r in lvl.nav_regions:
		n += (r as NavigationRegion3D).navigation_mesh.get_polygon_count()
	return n
