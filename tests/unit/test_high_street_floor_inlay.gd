extends GutTest
## The hall floor's inlay on High Street (#815): a painted roundel before the
## front door. Visual only: no collider, in the hall, clear of the stair, and
## mirrored with the layout.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _level(seed_value: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("high_street")
	return h.level


func test_the_roundel_lies_in_the_hall_clear_of_the_door_and_the_stair() -> void:
	var c := HSFloorInlay.CENTRE
	var r := 2.25  # the disc and its lip
	var hall: Rect2 = HSRooms.ROOMS[0].rects[0]
	assert_eq(str(HSRooms.ROOMS[0].code), "HAL")
	assert_true(hall.grow(-r).has_point(Vector2(c.x, c.z)), "wholly on the hall's floor, off its walls")
	for s: Dictionary in HSLinks.STAIRS:
		if s.id == "GrandStair":
			assert_gt(c.z - r, float(s.low.z) + float(s.w) / 2.0, "south of the grand stair's flight")
	assert_almost_eq(c.x, -5.0, 0.01, "on the front door's axis")
	assert_eq(HSFloorInlay.centre(true).x, -HSFloorInlay.centre(false).x, "mirrored with the layout")
	assert_almost_eq(HSFloorInlay.centre(false).y, Storey.y(0) + 0.02, 0.001, "on the floor's top face")


func test_it_is_built_without_a_collider_or_a_shadow() -> void:
	for seed_value in [0, 1]:
		var lvl := _level(seed_value)
		var inlay := lvl.get_node_or_null("HallFloorInlay") as Node3D
		if not HSFloorInlay.available():
			assert_null(inlay, "without the model the floor is plain")
			continue
		assert_not_null(inlay, "the roundel is in the hall (seed %d)" % seed_value)
		assert_almost_eq(inlay.position.x, 5.0 if lvl.mirrored else -5.0, 0.01)
		assert_eq(inlay.find_children("*", "CollisionObject3D", true, false).size(), 0, "nothing to trip on")
		var meshes := inlay.find_children("*", "MeshInstance3D", true, false)
		assert_eq(meshes.size(), 1)
		var mi := meshes[0] as MeshInstance3D
		assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_true(mi.has_meta("no_batch"), "kept out of the level's flat batches")
		var mat := mi.material_override as StandardMaterial3D
		assert_eq(mat.albedo_texture.resource_path, HSFloorInlay.TEXTURE)
		assert_lt(mi.get_aabb().size.y, 0.02, "a thin disc: feet don't notice it")
		assert_almost_eq(mi.get_aabb().size.x, 4.42, 0.05, "4.4 m across")
