extends GutTest
## The bank's architecture (BankArchitecture, the Arch kit's showcase): its
## solid pieces (portico columns, trees, lamps, benches, planters, the hall's
## columns, the cafe's pavement tables) keep clear of every way in, the spawn
## points, the van's zone and the tool rack; the lantern closes its roof hole;
## the facade stays visual. (The ways in themselves: test_map_approaches.gd.)

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## A player's capsule (player.gd) and ApproachCheck's sweep.
const PLAYER_R := 0.4
const SWEEP_R := ApproachCheck.RADIUS


## [floor point, radius] of every solid street and hall piece (unmirrored).
func _solids() -> Array:
	var out := []
	for c in BankArchitecture.PORTICO_COLUMNS:
		out.append([c, 0.36])
	for c in BankArchitecture.HALL_COLUMNS:
		out.append([c, 0.36])
	for t in BankArchitecture.TREES:
		out.append([t, 0.2])
	for l in BankArchitecture.LAMPS:
		out.append([l, 0.16])
	for b in BankArchitecture.BENCHES:
		out.append([b, Vector2(0.9, 0.3).length()])
	for p in BankArchitecture.PLANTERS:
		out.append([p, Vector2(0.45, 0.45).length()])
	for t in BankArchitecture.CAFE_TABLES:
		out.append([Vector3(t.x, 0, t.z), Vector2(0.5, 0.5).length()])
	return out


func _flat_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var p2 := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ab := b2 - a2
	var t := 0.0 if ab.length_squared() < 1e-6 else clampf((p2 - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p2.distance_to(a2 + ab * t)


func test_solids_clear_the_ways_in() -> void:
	for s in [0, 2]:  # odd seeds are these mirrored; 2 picks other variants
		var lvl: Level = BankLevel.new()
		lvl.built_seed = s
		var aps := lvl.approaches()
		lvl.free()
		for a in aps:
			var path: Array = a.path
			for i in range(1, path.size()):
				var p0 := ApproachCheck.point_of(path[i - 1])
				var p1 := ApproachCheck.point_of(path[i])
				if absf(p0.y) > 0.5 or absf(p1.y) > 0.5:
					continue  # another floor
				for sol in _solids():
					var d := _flat_dist(sol[0], p0, p1)
					assert_gt(d, float(sol[1]) + SWEEP_R, "seed %d %s leg %d clears the piece at %s" % [s, a.id, i, sol[0]])


## The roof's solid pieces: [floor point, radius] (the lantern round its drum).
func _roof_solids() -> Array:
	return [[BankArchitecture.LANTERN_AT, BankArchitecture.LANTERN_R + 0.15], [Vector3(-12, BankLevel.TOP, -3), 0.64],
		[Vector3(12, BankLevel.TOP, -8.5), 0.68], [Vector3(-8, BankLevel.TOP, -7.5), 0.66], [Vector3(10.5, BankLevel.TOP, -2.5), 0.66],
		[Vector3(6, BankLevel.TOP, -6), Vector2(1.2, 0.8).length()]]


func test_roof_solids_clear_the_roof_way_in() -> void:
	for skylight in [Vector3(-10.5, BankLevel.UP, -16), Vector3(12, BankLevel.UP, -18)]:
		var lvl := BankLevel.new()
		lvl.skylight_at = skylight
		var aps := lvl.approaches()
		lvl.free()
		for a in aps:
			var path: Array = a.path
			for i in range(1, path.size()):
				var p0 := ApproachCheck.point_of(path[i - 1])
				var p1 := ApproachCheck.point_of(path[i])
				if absf(p0.y - BankLevel.TOP) > 0.5 or absf(p1.y - BankLevel.TOP) > 0.5:
					continue
				for sol in _roof_solids():
					assert_gt(_flat_dist(sol[0], p0, p1), float(sol[1]) + SWEEP_R, "%s leg %d clears the roof piece at %s" % [a.id, i, sol[0]])


func test_guards_still_follow_into_the_closet() -> void:
	var lvl := _bank(0)
	var map: RID = lvl.get_world_3d().navigation_map
	var it0 := NavigationServer3D.map_get_iteration_id(map)
	for i in 180:  # until the baked navmesh is in the map
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > it0 and NavigationServer3D.map_get_closest_point(map, Vector3(0, 0, 3)).distance_to(Vector3(0, 0, 3)) < 1.0:
			break
	await wait_physics_frames(2)
	var to := Vector3(-13.8, 0, -8.8)
	var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, Vector3(-12, 0, -4)), to, true)
	assert_gt(path.size(), 0, "a path")
	if path.size() > 0:
		var end: Vector3 = path[path.size() - 1]
		assert_lt(Vector2(end.x - to.x, end.z - to.z).length(), 0.8, "a guard's path reaches into the janitor's closet")


func test_breach_paint_hides_with_the_breach() -> void:
	var lvl := _bank(0)
	for b in lvl.find_children("Breach*", "StaticBody3D", true, false):
		if absf((b as Node3D).position.x) > 14.0 and (b as Node3D).position.z > -6.0:  # the hall's side door
			assert_gt(b.find_children("Paint*", "MeshInstance3D", true, false).size(), 0, "the side door is painted like the hall")
	lvl.open_breaches()
	for b in lvl.find_children("Breach*", "StaticBody3D", true, false):
		assert_false((b as Node3D).visible, "%s (and its paint) hidden in the assault" % b.name)


func test_solids_clear_spawns_van_and_rack() -> void:
	for sol in _solids():
		var p: Vector3 = sol[0]
		var r: float = sol[1]
		for sp in HeistScript.SPAWN_POINTS:
			assert_gt(Vector2(p.x - sp.x, p.z - sp.z).length(), r + PLAYER_R, "spawn %s is clear of %s" % [sp, p])
		var zone: AABB = HeistScript.VAN_ZONE
		var zr := Rect2(zone.position.x, zone.position.z, zone.size.x, zone.size.z).grow(r + PLAYER_R)
		assert_false(zr.has_point(Vector2(p.x, p.z)), "the van zone is clear of %s" % p)
		# The tool rack (rack_rect): keep 1 m off it, 1.2 m on the west where the far row is reached.
		var rack := HeistScript.rack_rect().grow_individual(1.2 + r, 1.0 + r, 1.0 + r, 1.0 + r)  # 1.2 m west: the far row's side
		assert_false(rack.has_point(Vector2(p.x, p.z)), "the tool rack is clear of %s" % p)


func _bank(layout_seed: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("bank")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func test_lantern_closes_its_hole_and_lights_the_hall() -> void:
	for s in [0, 1]:
		var lvl := _bank(s)
		await wait_physics_frames(2)
		var space := lvl.get_world_3d().direct_space_state
		var c := BankArchitecture.LANTERN_AT
		# Straight down the middle of the hole: the lantern, not the hall floor.
		var q := PhysicsRayQueryParameters3D.create(lvl._m(c + Vector3(0.3, 4.0, 0.3)), lvl._m(c + Vector3(0.3, -0.5, 0.3)), 1)
		var hit := space.intersect_ray(q)
		assert_false(hit.is_empty(), "seed %d: something closes the hole" % s)
		if not hit.is_empty():
			assert_eq(str(hit.collider.name).left(7), "Lantern", "seed %d: the lantern" % s)
		# The roof keeps no ceiling or fitting under the hole.
		for f in lvl.light_fittings():
			var u := Vector3(-f.x if s == 1 else f.x, f.y, f.z)
			var inside := absf(u.x - c.x) < 1.8 + 0.45 and absf(u.z - c.z) < 1.8 + 0.45 and f.y > 7.0
			assert_false(inside, "seed %d: no fitting under the lantern at %s" % [s, f])
		lvl.get_parent().queue_free()
		await wait_physics_frames(2)


func test_facade_and_dressing_are_visual() -> void:
	var lvl := _bank(0)
	for n in ["Window*", "Cornice*", "Band*", "Pilaster*", "Checker*", "Paint*", "Coffers*", "Entablature*", "GableRoof*", "Pavement*"]:
		var found := lvl.find_children(n, "MeshInstance3D", true, false)
		assert_gt(found.size(), 0, "the bank has %s" % n)
		for mi in found:
			var on: Node = mi.get_parent()
			if str(on.name).begins_with("Breach"):
				continue  # a breach's own paint: hidden with it (the breach is the solid)
			assert_false(on is CollisionObject3D, "%s is visual only" % mi.name)
	assert_eq(lvl.find_children("PorticoColumn*", "StaticBody3D", true, false).size(), 4)
	assert_eq(lvl.find_children("HallColumn*", "StaticBody3D", true, false).size(), BankArchitecture.HALL_COLUMNS.size())
	var signs := lvl.find_children("Sign*", "Label3D", true, false)
	assert_eq(signs.size(), 1)
	var sign := signs[0] as Label3D
	assert_not_null(sign)
	assert_eq(sign.text, "The Prosperous & Unassailable Bank", "a translation key: the Label3D translates it")
