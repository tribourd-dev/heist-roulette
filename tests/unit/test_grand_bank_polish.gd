extends GutTest
## The Grand Bank's polish pass (GBPolish, GBPolishKit, GBGrandHall, GBStreet):
## it builds on both layouts and mirrors; every corner piece and every street
## solid keeps clear of every way in, layer answer, patrol, person, door, stair
## end, spawn and the van (the same rules as test_grand_bank_dressing.gd), and
## overlaps no other collider; nothing is placed in the vault (D12, stage 6's);
## the colliders stay out of the navmesh region, so its walkable shape is
## unchanged.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const Dressing := preload("res://tests/unit/test_grand_bank_dressing.gd")


func _level(seed_value: int) -> GrandBankLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("grand_bank")
	return h.level


func _rect(box: AABB) -> Rect2:
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)


## Every polish solid: [box (unmirrored), label, storey].
func _solids() -> Array:
	var out := []
	for row: Array in GBPolish.last_rows:
		out.append([GBPolish.clutter_box(row), "%s %s at (%s, %s)" % [row[1], row[2], row[3], row[4]], int(row[0])])
	for row: Array in GBPolishRooms.last_rows:
		out.append([GBPolishRooms.box_of(row), "%s %s at (%s, %s)" % [row[1], row[2], row[3], row[4]], int(row[0])])
	for s: Array in GBStreet.solids():
		out.append([s[0], s[1], 0])
	return out


func test_kit_kinds_build() -> void:
	for kind: String in GBPolishKit.KINDS:
		var m := GBPolishKit.local_mesh(kind, 1, false)
		assert_false(m.is_empty(), "%s has pieces" % kind)
		if not GBPolishKit.KINDS[kind].solid and not kind in ["troffer", "pendant", "bulkhead", "strip", "lantern", "rug_border", "quote_board", "pipe_run", "president_dress", "pair_screens"]:
			for mat: String in m:
				for v: Vector3 in m[mat][0]:
					assert_lt(v.z, GBPolishKit.WALL_PROUD + 0.001, "%s stays within %.2f m of its wall" % [kind, GBPolishKit.WALL_PROUD])
					assert_gt(v.z, -0.001, "%s stays in front of its wall" % kind)


func test_built_on_both_layouts() -> void:
	for seed_value in [0, 1]:
		var lvl := _level(seed_value)
		var c: Dictionary = GBPolish.last_counts
		assert_gt(int(c.get("fittings", 0)), 300, "light fittings on the ceilings (seed %d)" % seed_value)
		assert_gt(int(c.get("lights", 0)), 60, "mood lights (seed %d)" % seed_value)
		assert_gt(int(c.get("wall", 0)), 250, "wall dressing (seed %d)" % seed_value)
		assert_gt(int(c.get("corners", 0)), 40, "corner pieces (seed %d)" % seed_value)
		assert_gt(int(c.get("rugs", 0)), 8, "rugs (seed %d)" % seed_value)
		assert_gt(int(c.get("islands", 0)), 80, "islands and cabinets in the rooms' middles (seed %d)" % seed_value)
		for row: Array in GBPolishRooms.last_rows:
			assert_ne(row[6], "D12", "no island in the vault: %s" % [row])
			assert_false(row[1] in GBPolishRooms.WALKWAYS, "no island on a walkway: %s" % [row])
		var islands := lvl._nav.find_children(GBPolishRooms.BODY + "*", "StaticBody3D", false, false)
		assert_gt(islands.size(), 8, "the islands' bodies are under the navmesh region (guards path round them)")
		for b in islands:
			assert_true(b.has_meta(GBColliderFold.FOLDED), "%s is folded" % b.name)
		assert_eq(lvl.find_children(GBPolish.BODY + "*", "", false, false).size(), 0, "no corner collider outside the navmesh region (#432)")
		assert_gt(lvl._nav.find_children(GBPolish.BODY + "*", "StaticBody3D", false, false).size(), 8, "a body per district and storey, under the navmesh region (#432: guards path round them)")
		for row: Array in GBPolish.last_rows:
			assert_ne(row[6], "D12", "nothing in the vault (stage 6's): %s" % [row])


func test_nothing_lands_in_the_vault() -> void:
	for room in GrandBankRooms.rooms():
		if room.district == "D12":
			assert_eq(GBPolish.mood_of(room), "", "%s (D12) is left alone" % room.code)


func test_solids_clear_routes_people_doors_and_van() -> void:
	_level(0)
	var paths := []
	for a in GBWaysIn.approaches():
		paths.append(["way in " + str(a.id), a.path])
	for r in GBRoutes.layer_routes():
		paths.append(["layer route " + str(r.get("id", "?")), r.path])
	for r in GBRoutes.job_routes():
		paths.append(["job route " + str(r.get("id", "?")), r.path])
	for sol: Array in _solids():
		var r := _rect(sol[0])
		var k: int = sol[2]
		for pd: Array in paths:
			var path: Array = pd[1]
			for i in range(1, path.size()):
				var p0 := ApproachCheck.point_of(path[i - 1])
				var p1 := ApproachCheck.point_of(path[i])
				if absf(p0.y - Storey.y(k)) < 0.5 and absf(p1.y - Storey.y(k)) < 0.5:
					assert_gt(Dressing.seg_rect(p0, p1, r), ApproachCheck.RADIUS + 0.12, "%s leg %d clears %s" % [pd[0], i, sol[1]])
		for g: Dictionary in GBPopulation.GUARDS:
			for p: Vector3 in g.route:
				if absf(p.y - Storey.y(k)) < 0.5:
					assert_gt(Dressing.seg_rect(p, p, r), 0.9, "%s's waypoint %s clears %s" % [g.name, p, sol[1]])
		for d: Array in GrandBankRooms.DOORS:
			if int(d[0]) != k:
				continue
			var w := float(d[3]) / 2.0 + 0.3
			var apron := Rect2(d[1] - w, d[2] - 1.2, w * 2.0, 2.4) if d[4] == "x" else Rect2(d[1] - 1.2, d[2] - w, 2.4, w * 2.0)
			assert_false(r.intersects(apron), "%s keeps clear of the door at (%s, %s)" % [sol[1], d[1], d[2]])
		if k == 0:
			var zone: AABB = HeistScript.VAN_ZONE
			assert_false(r.intersects(Rect2(zone.position.x, zone.position.z, zone.size.x, zone.size.z).grow(0.5)), "the van zone is clear of %s" % sol[1])
			assert_false(r.intersects(DispatchVan.world_footprint().grow(0.5)), "the van is clear of %s" % sol[1])
			for sp in HeistScript.SPAWN_POINTS:
				assert_gt(Dressing.seg_rect(sp, sp, r), 0.6, "spawn %s is clear of %s" % [sp, sol[1]])


func test_solids_overlap_nothing_seed_0() -> void:
	await _overlaps(0)


func test_solids_overlap_nothing_seed_1() -> void:
	await _overlaps(1)


func _overlaps(seed_value: int) -> void:
	var lvl := _level(seed_value)
	for r in lvl.find_children("*", "NavigationRegion3D", true, false):
		(r as NavigationRegion3D).navigation_mesh = null  # nothing to wait for but physics
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	var own: Array[RID] = []
	for b in lvl._nav.find_children(GBPolish.BODY + "*", "StaticBody3D", false, false):
		own.append((b as CollisionObject3D).get_rid())
	for b in lvl._nav.find_children(GBPolishRooms.BODY + "*", "StaticBody3D", false, false):
		own.append((b as CollisionObject3D).get_rid())
	for b in lvl.find_children(GBStreet.BODY + "*", "StaticBody3D", false, false):
		own.append((b as CollisionObject3D).get_rid())
	for sol: Array in _solids():
		var box: AABB = sol[0]
		var q := PhysicsShapeQueryParameters3D.new()
		var sh := BoxShape3D.new()
		sh.size = box.size - Vector3(0.06, 0.06, 0.06)
		q.shape = sh
		q.transform = Transform3D(Basis.IDENTITY, lvl.to_global(lvl._m(box.get_center())))
		q.collision_mask = 1 | 4 | 16
		q.exclude = own
		var names: Array[String] = []
		for h in space.intersect_shape(q, 4):
			names.append(str((h.collider as Node).name))
		assert_eq(names.size(), 0, "seed %d: %s overlaps %s" % [seed_value, sol[1], ", ".join(names)])

func test_overhead_footprints_keep_clear_of_openings_and_other_fixtures() -> void:
	var room: Dictionary = GrandBankRooms.rooms_on(0).filter(func(r: Dictionary) -> bool: return r.code == "CSH")[0]
	var rect: Rect2 = room.rects[0]
	var plan := Rect2(rect.get_center() - Vector2(0.6, 0.3), Vector2(1.2, 0.6))
	var grid := GrandBankRooms.grid(0)
	assert_true(GBPolish.room_covers(plan, room, grid, []))
	var hole := Rect2(plan.end - Vector2(0.12, 0.15), Vector2(0.5, 0.5))
	assert_false(GBPolish.room_covers(plan, room, grid, [hole]), "a corner cannot hang into a cutout")
	var used := GBPolish.Taken.new()
	assert_true(GBPolish.reserve_overhead(used, plan, 3.5, 0.2))
	assert_false(GBPolish.reserve_overhead(used, plan, 3.5, 0.7), "a pipe cannot use the same mounting space")
