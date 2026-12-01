extends GutTest
## Police entries (#226): every real target has at least two places officers
## come in, far from the van, on the walkable floor; the bank's breach gaps
## stay shut until the assault.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const REAL := ["bank", "jewelry", "casino", "depot", "chemical", "museum", "mansion", "marina"]


func _build(id: String, layout_seed := 0) -> Level:
	var heist = HeistScript.new()
	add_child_autofree(heist)
	var lvl: Level = Levels.create(id)
	lvl.heist = heist
	lvl.built_seed = layout_seed
	lvl.mirrored = layout_seed % 2 == 1
	add_child_autofree(lvl)
	lvl.build()
	return lvl


func test_every_real_level_has_two_entries() -> void:
	for id: String in REAL:
		assert_gte(_build(id).police_entries().size(), 2, id)
	assert_eq(_build("training").police_entries().size(), 2, "Field training (#280) brings them in from the street; the assault stays off in the other lessons (test_field_training)")


func test_entries_are_far_from_the_van() -> void:
	var van: Vector3 = HeistScript.VAN_ZONE.get_center()
	for id: String in REAL:
		for s in [0, 1]:
			for e: Vector3 in _build(id, s).police_entries():
				var d := Vector2(e.x - van.x, e.z - van.z).length()
				assert_gte(d, 12.0, "%s seed %d entry %s" % [id, s, e])


func test_entries_are_on_the_navmesh() -> void:
	# One level at a time, each against its own navmesh region (levels built side
	# by side in one test world would overlap).
	for id: String in REAL:
		var lvl := _build(id)
		var region: RID = lvl._nav.get_rid()
		# The region syncs to the map a few frames after the bake; until then it answers (0, 0, 0).
		for i in 30:
			await wait_physics_frames(1)
			if NavigationServer3D.region_get_closest_point(region, lvl.police_entries()[0]) != Vector3.ZERO:
				break
		for e: Vector3 in lvl.police_entries():
			var p := NavigationServer3D.region_get_closest_point(region, e)
			assert_lt(Vector2(p.x - e.x, p.z - e.z).length(), 0.6, "%s entry %s" % [id, e])
		lvl.get_parent().remove_child(lvl)
		lvl.heist.get_parent().remove_child(lvl.heist)
		await wait_physics_frames(2)


func test_bank_breaches_block_until_opened() -> void:
	var lvl := _build("bank")
	var blockers := lvl.find_children("Breach*", "StaticBody3D", true, false)
	assert_eq(blockers.size(), 2, "the fire exit and the side door")
	for b: StaticBody3D in blockers:
		assert_eq(b.collision_layer, 1, "shut before the assault")
	lvl.open_breaches()
	for b: StaticBody3D in blockers:
		assert_eq(b.collision_layer, 0, "kicked in")
		assert_false(b.visible)
