extends GutTest
## The Grand Bank, stage 0 (spec docs/superpowers/specs/2026-12-01-grand-bank-design.md):
## the room table matches the spec's plan, the shell builds within the stage 0
## limits, its navigation zones join at every stair (a guard's path between
## every pair of storeys) on both mirror images, and it stays off the job board.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const WalkRun := preload("res://scripts/gameplay/dev_walk_run.gd")


## The level's own navigation map, once it has this level (#542: the shared
## one still answered with earlier tests' levels, and no storey joined another).
func _map(lvl: GrandBankLevel) -> RID:
	var map: RID = await NavSettle.own_map(lvl)
	var probe := lvl.to_global(lvl._m(GrandBankRooms.VAN_POINT))
	for i in 300:
		if NavigationServer3D.map_get_iteration_id(map) > 0 				and NavigationServer3D.map_get_closest_point(map, probe).distance_to(probe) < 1.5:
			break
		await get_tree().physics_frame
	return map


func _build(layout_seed: int) -> GrandBankLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("grand_bank")
	return h.level as GrandBankLevel


# --- The plan (pure) ----------------------------------------------------------------

func test_no_two_rooms_on_a_storey_overlap() -> void:
	assert_eq(GrandBankRooms.overlaps(), [] as Array[String])


func test_storey_areas_match_the_spec() -> void:
	# Stage 2b's cell counts (the silhouette addendum's result section): the
	# outline clips G, 1 and 2; the courts are open air (WELL); the pavilion adds
	# a room on 1 and 2; the front row on 2 is the terrace. Exact, as a regression
	# check: test_grand_bank_rooms checks them against stage 1's within 10 %.
	assert_eq(GrandBankRooms.area(0) + GrandBankRooms.area(0, GrandBankRooms.SHAFT), 2405.0, "G (the laundry chute is boxed in; stage 3: the wider court)")
	assert_eq(GrandBankRooms.area(1), 2197.0, "1")
	assert_eq(GrandBankRooms.area(2), 1495.0, "2 indoors")
	assert_eq(GrandBankRooms.area(2, GrandBankRooms.OPEN), 822.0, "2 terraces")
	assert_eq(GrandBankRooms.area(3) + GrandBankRooms.area(3, GrandBankRooms.OPEN), 1476.0, "the roof")
	assert_eq(GrandBankRooms.area(0, GrandBankRooms.WELL), 90.0, "Pigeon Court 6 x 6 m, Staff Court 6 x 9 m (stage 3)")
	var indoor := 0.0
	for k in range(GrandBankRooms.LOWEST, GrandBankRooms.HIGHEST):
		indoor += GrandBankRooms.area(k)
	assert_between(indoor, 10000.0, 11000.0, "about 10,500 m² indoors (section 2)")


func test_every_door_is_in_a_wall_between_two_places() -> void:
	for d: Array in GrandBankRooms.DOORS:
		if GrandBankRooms.door_options(d).get("band", false):
			continue  # in a thick angled or curved wall: test_grand_bank_silhouette
		var k := int(d[0])
		var along: String = d[4]
		var line: float = d[2] if along == "x" else d[1]
		var at: float = d[1] if along == "x" else d[2]
		var found := false
		for run in GBShell.edge_runs(k):
			if run.along == along and is_equal_approx(run.line, line) and run.kind in ["wall", "counter", "railing", "parapet"] \
					and at - float(d[3]) / 2.0 >= run.from - 0.01 and at + float(d[3]) / 2.0 <= run.to + 0.01:
				found = true
		assert_true(found, "door %s sits wholly in a wall" % [d])


func test_stairs_are_gentle_enough() -> void:
	assert_lte(Level.stairs_deg(GrandBankRooms.VAULT_STAIR_FOOT, GrandBankRooms.VAULT_STAIR_TOP), 32.0, "the vault stair")
	var half := Vector3(0, Storey.HEIGHT / 2.0, GrandBankRooms.HALF_LANDING_Z - GrandBankRooms.LANDING_Z)
	assert_lte(Level.stairs_deg(Vector3.ZERO, half), 32.0, "a stairwell flight")


func test_nav_zones_never_overlap() -> void:
	var zones := GrandBankRooms.nav_zones()
	var bad := 0
	for i in zones.size():
		for j in range(i + 1, zones.size()):
			if zones[i].intersects(zones[j]):
				bad += 1
	assert_eq(bad, 0, "no two zones share any volume (they only touch)")


func test_merge_cells_covers_each_cell_once() -> void:
	var cells := {Vector2i(0, 0): true, Vector2i(1, 0): true, Vector2i(0, 1): true, Vector2i(1, 1): true, Vector2i(3, 0): true}
	var rects := GBShell.merge_cells(cells)
	var total := 0.0
	for r in rects:
		total += r.get_area()
	assert_eq(rects.size(), 2)
	assert_eq(total, 5.0)


func test_cut_span_leaves_the_door_gap() -> void:
	var parts := GBShell.cut_span(Vector2(0, 10), [Vector2(4, 5.8)] as Array[Vector2])
	assert_eq(parts, [Vector2(0, 4), Vector2(5.8, 10)] as Array[Vector2])


# --- The registry ---------------------------------------------------------------------

func test_the_headline_job_on_the_launch_board() -> void:
	assert_true(Levels.has("grand_bank"))
	assert_eq(Levels.ORDER[0], "grand_bank", "the headline job comes first (stage 6, #356)")
	assert_eq(Levels.available().slice(0, 2), ["grand_bank", "bank"] as Array[String], "the Head Office, then the Branch Office")
	assert_true(Levels.ALL.has("grand_bank"), "a finished target: every target's rules apply")
	assert_false(Levels.IN_CONSTRUCTION.has("grand_bank"), "out of construction (the High Street Branch is in, #586)")
	var lvl := Levels.create("grand_bank")
	assert_eq(lvl.level_id(), "grand_bank")
	lvl.free()
	var bank := Levels.create("bank")
	assert_eq(bank.level_id(), "bank", "today's bank is untouched")
	bank.free()


# --- The shell, built -----------------------------------------------------------------

func test_shell_builds_within_the_stage_0_limits() -> void:
	var lvl := _build(0)
	var nodes := lvl.find_children("*", "", true, false).size()
	# The owner lifted the 4,500 node cap (2026-12-02: reported, not gating). 9,000 is
	# where to stop and look: the toon kit as the default look (#402) instances the
	# kit per body, about +1,840 nodes on the Head Office (6,363 measured).
	assert_lt(nodes, 9000, "nodes (reported, not gating since 2026-12-02; stop at 9,000)")
	assert_lt(lvl.bake_ms, 5000.0, "the navmesh bake (stop at 5 s)")
	assert_gt(lvl.nav_regions.size(), 30, "one region per zone")
	assert_lte(lvl.lowest_floor(), Storey.y(GrandBankRooms.LOWEST), "B2 isn't 'off the map'")
	var bodies := lvl.find_children("Shell*", "StaticBody3D", true, false)
	assert_eq(bodies.size(), 9, "one merged collider per storey, plus the stairs, the links and the outdoors")


func test_stair_treads_meet_landings_and_flights_have_headroom() -> void:
	var lvl := _build(0)
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	var checked := 0
	for mesh: MeshInstance3D in lvl.find_children("*Treads", "MeshInstance3D", false, false):
		# The first mesh is the stair body. The separate nosing mesh receives
		# an auto-generated name because Arch.emit gives them the same prefix.
		var id := String(mesh.name).trim_suffix("Treads")
		var flight := lvl._nav.get_node(id) as StaticBody3D
		var box := (flight.get_child(0) as CollisionShape3D).shape as BoxShape3D
		var xf := flight.global_transform
		var top := xf * Vector3(0, box.size.y / 2.0, -box.size.z / 2.0)
		var bottom := xf * Vector3(0, box.size.y / 2.0, box.size.z / 2.0 - 0.4)
		var bounds := mesh.mesh.get_aabb()
		assert_almost_eq(bounds.end.y, top.y, 0.002, "%s meets its upper landing" % id)
		for sample in range(1, 20):
			for lateral: float in [-0.32, 0.0, 0.32]:
				var at := bottom.lerp(top, sample / 20.0) + xf.basis.x * lateral
				var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.04, at + Vector3.UP * 1.65, 1, [flight.get_rid()])
				ray.hit_from_inside = true
				assert_true(space.intersect_ray(ray).is_empty(), "%s clear at %s" % [id, at])
		checked += 1
	assert_eq(checked, 28, "all built flights have stepped geometry")


func test_a_guard_walks_through_every_door() -> void:
	var lvl := _build(0)
	var map: RID = await _map(lvl)
	var crossed := 0
	var checked := 0
	for d: Array in GrandBankRooms.DOORS:
		var opts := GrandBankRooms.door_options(d)
		if opts.get("edge", false) or opts.get("link", false) or opts.get("vent", false) or opts.get("drill", false) \
				or opts.get("low_rail", false) or opts.get("shaft", false) or opts.get("no_nav", false) or opts.has("sill") \
				or opts.get("plank", false):
			continue  # outdoors, a ladder's top, a crawl, the drill's wall, a drop, a shaft, a door kept off the navmesh,
			# a window, the plank: not a guard's way
		var y := Storey.y(int(d[0]))
		var c := Vector3(d[1], y, d[2])
		var n := Vector3(0, 0, 1) if d[4] == "x" else Vector3(1, 0, 0)
		var a := lvl._m(c - n)
		var b := lvl._m(c + n)
		var ca := NavigationServer3D.map_get_closest_point(map, a)
		var cb := NavigationServer3D.map_get_closest_point(map, b)
		assert_true(ca.distance_to(a) <= 0.8 and cb.distance_to(b) <= 0.8, "door %s has navmesh on both sides" % [d])
		checked += 1
		var r: Dictionary = WalkRun.path_between(map, a, b)
		if r.ok and r.metres < 4.0:
			crossed += 1
		else:
			assert_true(false, "door %s: a guard goes %.1f m round instead of through" % [d, r.metres])
	assert_gt(checked, 100, "the walkable doors")
	NavigationServer3D.free_rid(map)
	assert_eq(crossed, checked)


func test_batches_never_span_storeys() -> void:
	var lvl := _build(0)
	var stats := Arch.batch_static(lvl, Arch.BATCH_CELL, true)
	assert_gt(stats.batches, 0)
	var bad := PackedStringArray()
	for mi: MeshInstance3D in lvl.find_children("StaticBatch*", "MeshInstance3D", false, false):
		var box := mi.mesh.get_aabb()
		if box.size.y > Storey.HEIGHT + 0.7:
			bad.append("%s" % box)
	assert_eq(bad.size(), 0, "batches taller than a storey: %s" % ", ".join(bad))


func test_not_in_the_demo() -> void:
	Demo.forced = true
	assert_false(Levels.has("grand_bank"), "the demo is the bank only")
	Demo.forced = false


func test_every_storey_joins_every_other_both_ways_round() -> void:
	for layout_seed in [0, 1]:
		var lvl := _build(layout_seed)
		var map: RID = await _map(lvl)
		var keys: Array = GrandBankRooms.STOREY_POINTS.keys()
		for i in keys.size():
			for j in range(i + 1, keys.size()):
				var r: Dictionary = WalkRun.path_between(map, lvl._m(GrandBankRooms.STOREY_POINTS[keys[i]]), lvl._m(GrandBankRooms.STOREY_POINTS[keys[j]]))
				assert_true(r.ok, "seed %d: a guard paths from storey %d to %d" % [layout_seed, keys[i], keys[j]])
		var van: Dictionary = WalkRun.path_between(map, lvl._m(GrandBankRooms.VAN_POINT), lvl._m(GrandBankRooms.VAULT_POINT))
		assert_true(van.ok, "seed %d: the van to the vault" % layout_seed)
		assert_between(van.metres, 100.0, 160.0, "seed %d: the shortest van-to-vault path" % layout_seed)
		var roof: Dictionary = WalkRun.path_between(map, lvl._m(GrandBankRooms.ROOF_POINT), lvl._m(GrandBankRooms.LOWER_LOBBY_POINT))
		assert_true(roof.ok, "seed %d: a guard paths from the roof to the lower lobby" % layout_seed)
		lvl.get_parent().queue_free()
		await wait_physics_frames(2)
		NavigationServer3D.free_rid(map)
