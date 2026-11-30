extends GutTest
## The depot's architecture (DepotArchitecture, the Arch kit pass): its solid
## pieces (floodlight masts, street lamps, trees, the canteen bench, the ramp's
## curved wing walls, the north-light block and the dish on the comms roof) keep
## clear of every way in on every fence layout, of every guard's posts on every
## variant, of the spawn points, the van zone and the tool rack; the dressing is
## visual; the fence dressing follows both fence layouts; static batching leaves
## every interactive thing alone. (The ways in themselves: test_map_approaches.gd;
## the barriers: test_depot_storeys.gd.)

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## A player's capsule (player.gd) and ApproachCheck's sweep.
const PLAYER_R := 0.4
const SWEEP_R := ApproachCheck.RADIUS
## A guard's capsule, roughly (the navmesh's agent radius).
const GUARD_R := 0.5


## [floor point, radius] of every round-ish solid piece (unmirrored).
func _solids() -> Array:
	var out := []
	for m in DepotArchitecture.MASTS:
		out.append([m, DepotArchitecture.MAST_R])
	for l in DepotArchitecture.LAMPS:
		out.append([l, 0.16])
	for t in DepotArchitecture.TREES:
		out.append([t, 0.2])
	for b in DepotArchitecture.BENCHES:
		out.append([b, Vector2(0.8, 0.3).length()])
	for w: Array in DepotArchitecture.WINGS:
		for p in Arch.arc_points(w[0], w[1], w[2], w[3], 8):
			out.append([p, 0.2])
	var d := DepotArchitecture.DISH_AT
	out.append([Vector3(d.x, DepotLevel.T, d.z), DepotArchitecture.DISH_R])
	var r := DepotArchitecture.NORTH_LIGHT
	out.append([Vector3(r.get_center().x, DepotLevel.T, r.get_center().y), r.size.length() / 2.0])
	return out


func _flat_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	return Vector2(p.x, p.z).distance_to(Vector2(_nearest(p, a, b).x, _nearest(p, a, b).z))


## The point of leg a-b nearest `p` on the floor plan, at the leg's height there
## (a stair or ramp leg climbs).
func _nearest(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var p2 := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var ab := Vector2(b.x, b.z) - a2
	var t := 0.0 if ab.length_squared() < 1e-6 else clampf((p2 - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return a.lerp(b, t)


## Distance from the north-light block's footprint to a leg (sampled).
func _rect_dist(r: Rect2, a: Vector3, b: Vector3) -> float:
	var best := INF
	for i in 41:
		var p := a.lerp(b, i / 40.0)
		var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.z, r.position.y, r.end.y))
		best = minf(best, q.distance_to(Vector2(p.x, p.z)))
	return best


## Even seeds covering every weak-fence, vault-lock and roving-post pick.
func _seeds() -> Array[int]:
	var want := {}
	var out: Array[int] = []
	for s in range(0, 200, 2):
		var lvl: DepotLevel = Levels.create("depot")
		lvl.built_seed = s
		var key := "%d%d%d" % [lvl.weak_fence(), lvl.vault_lock(), lvl.roving_post()]
		lvl.free()
		if not want.has(key):
			want[key] = true
			out.append(s)
	return out


func test_solids_clear_the_ways_in() -> void:
	var seeds := _seeds()
	assert_gte(seeds.size(), 6, "the layouts cover the variants")
	for s in seeds:
		var lvl: DepotLevel = Levels.create("depot")
		lvl.built_seed = s
		var aps := lvl.approaches()
		lvl.free()
		for a in aps:
			var path: Array = a.path
			for i in range(1, path.size()):
				var p0 := ApproachCheck.point_of(path[i - 1])
				var p1 := ApproachCheck.point_of(path[i])
				for sol in _solids():
					var at: Vector3 = sol[0]
					# Another floor where the leg passes it (a stair leg climbs: its
					# height there, with a body's height of slack).
					if absf(_nearest(at, p0, p1).y - at.y) > 1.8:
						continue
					assert_gt(_flat_dist(at, p0, p1), float(sol[1]) + SWEEP_R, "seed %d %s leg %d clears the piece at %s" % [s, a.id, i, at])
				if absf(p0.y - DepotLevel.T) < 1.8 or absf(p1.y - DepotLevel.T) < 1.8:
					assert_gt(_rect_dist(DepotArchitecture.NORTH_LIGHT, p0, p1), SWEEP_R, "seed %d %s leg %d clears the north lights" % [s, a.id, i])


func test_solids_clear_the_guards_posts() -> void:
	for s in _seeds():
		var lvl := _depot(s)
		for g in lvl.guards:
			for w: Vector3 in g.waypoints:
				for sol in _solids():
					var at: Vector3 = sol[0]
					if absf(w.y - at.y) > 0.5:
						continue
					assert_gt(Vector2(w.x - at.x, w.z - at.z).length(), float(sol[1]) + GUARD_R, "seed %d %s's post %s is clear of %s" % [s, g.name, w, at])
				if absf(w.y - DepotLevel.T) < 0.5:
					var r := DepotArchitecture.NORTH_LIGHT.grow(GUARD_R)
					assert_false(r.has_point(Vector2(w.x, w.z)), "seed %d %s's post %s is off the north lights" % [s, g.name, w])
		_drop(lvl)
		await wait_physics_frames(1)


func test_solids_clear_spawns_van_and_rack() -> void:
	for sol in _solids():
		var p: Vector3 = sol[0]
		var r: float = sol[1]
		for sp in HeistScript.SPAWN_POINTS:
			assert_gt(Vector2(p.x - sp.x, p.z - sp.z).length(), r + PLAYER_R, "spawn %s is clear of %s" % [sp, p])
		var zone: AABB = HeistScript.VAN_ZONE
		var zr := Rect2(zone.position.x, zone.position.z, zone.size.x, zone.size.z).grow(r + PLAYER_R)
		assert_false(zr.has_point(Vector2(p.x, p.z)), "the van zone is clear of %s" % p)
		var rack := HeistScript.rack_rect().grow_individual(1.2 + r, 1.0 + r, 1.0 + r, 1.0 + r)  # 1.2 m west: the far row's side
		assert_false(rack.has_point(Vector2(p.x, p.z)), "the tool rack is clear of %s" % p)


func test_solids_are_solid_and_dressing_is_visual() -> void:
	var lvl := _depot(0)
	for n in ["Cladding*", "Band*", "Window*", "SawtoothRoof*", "HipRoof*", "GableRoof*", "LeanTo*", "FuelCanopy*",
			"Checker*", "Paint*", "PortalFrames*", "RampRibs*", "SecurityFence*", "Floodlight*", "Chevrons*", "Stripes*",
			"YardMarkings*", "Pavement*", "TowerFrame*", "Shutter*", "WindowFrame*", "BasementDressing*"]:
		var found := lvl.find_children(n, "MeshInstance3D", true, false)
		assert_gt(found.size(), 0, "the depot has %s" % n)
		for mi in found:
			assert_false(mi.get_parent() is CollisionObject3D, "%s is visual only" % mi.name)
	assert_eq(lvl.find_children("NorthLight*", "StaticBody3D", true, false).size(), 1, "the north lights are solid")
	assert_eq(lvl.find_children("DishBody*", "StaticBody3D", true, false).size(), 1, "the dish is solid")
	assert_eq(lvl.find_children("CurvedWall*", "StaticBody3D", true, false).size() > 0, true, "the ramp's wing walls are solid")
	for w in lvl.find_children("CurvedWall*", "StaticBody3D", true, false):
		var box := ((w.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
		assert_gte(box.y, Arch.EDGE_MIN, "a wing wall nobody jumps")
	_drop(lvl)


func test_the_fence_dressing_follows_both_fence_layouts() -> void:
	for f in [0, 1]:
		var s := -1
		for k in range(0, 100, 2):
			var probe: DepotLevel = Levels.create("depot")
			probe.built_seed = k
			var ok: bool = probe.weak_fence() == f
			probe.free()
			if ok:
				s = k
				break
		for layout_seed in [s, s + 1]:
			var lvl := _depot(layout_seed)
			var runs := DepotArchitecture.fence_runs(lvl)
			assert_gte(runs.size(), 10, "seed %d: the fence's runs" % layout_seed)
			var total := 0.0
			var gap := Vector2(-44.0 if f == 0 else 44.0, -13.0 if f == 0 else -37.0)
			for r: Array in runs:
				total += (r[1] as Vector3).distance_to(r[0])
				assert_almost_eq((r[0] as Vector3).y, 0.0, 0.01)
				# No run (nor its razor wire) across the weak stretch: it's a gate.
				var a: Vector3 = r[0]
				var b: Vector3 = r[1]
				if absf(a.x - gap.x) < 0.1 and absf(b.x - gap.x) < 0.1:
					assert_false(minf(a.z, b.z) < gap.y - 0.5 and maxf(a.z, b.z) > gap.y + 0.5, "seed %d: the weak stretch stays open" % layout_seed)
			assert_gt(total, 250.0, "seed %d: the perimeter is dressed" % layout_seed)
			_drop(lvl)
			await wait_physics_frames(1)


func test_batching_leaves_interactive_things_alone() -> void:
	# (Arch.batch_static itself only runs on rendering peers; headless, ask
	# Arch.batchable about every mesh it would see.)
	for s in [0, 1]:
		var lvl := _depot(s)
		var inside := {}
		for id: String in lvl.obstacles:
			for mi in (lvl.obstacles[id] as Node).find_children("*", "MeshInstance3D", true, false):
				inside[mi] = id
		for g in lvl.guards:
			for mi in g.find_children("*", "MeshInstance3D", true, false):
				inside[mi] = g.name
		var merged := 0
		for mi: MeshInstance3D in lvl.find_children("*", "MeshInstance3D", true, false):
			if not Arch.batchable(lvl, mi):
				continue
			merged += 1
			assert_false(inside.has(mi), "seed %d: %s (%s) is never batched" % [s, mi.name, inside.get(mi, "")])
		for n in ["Cladding*", "SecurityFence*", "FuelCanopy*", "RampRibs*", "Floodlight*"]:
			for mi in lvl.find_children(n, "MeshInstance3D", true, false):
				assert_true(Arch.batchable(lvl, mi), "seed %d: %s batches" % [s, mi.name])
		assert_gt(merged, 300, "seed %d: the dressing batches" % s)
		_drop(lvl)
		await wait_physics_frames(2)


func test_the_north_lights_cannot_be_climbed() -> void:
	# A jump reaches 0.9 m: the block (and the dish's mount) are taller.
	assert_gt(DepotArchitecture.NORTH_LIGHT_H, 1.0)
	var lvl := _depot(0)
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	# Just south of a tooth's glazed face: the block's full height. Mid-tooth:
	# a slope too steep to walk up (each tooth has its own wedge, #259).
	var r := DepotArchitecture.NORTH_LIGHT
	var depth := r.size.y / DepotArchitecture.NORTH_LIGHT_TEETH
	for probe in [[r.position.y + 0.02, true], [r.position.y + depth * 0.5, false]]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(r.get_center().x, DepotLevel.T + 3.0, probe[0]),
			Vector3(r.get_center().x, DepotLevel.T - 0.5, probe[0]), 1)
		var hit := space.intersect_ray(q)
		assert_false(hit.is_empty())
		if hit.is_empty():
			continue
		if probe[1]:
			assert_almost_eq((hit.position as Vector3).y, DepotLevel.T + DepotArchitecture.NORTH_LIGHT_H, 0.05, "the block's top")
		assert_lt((hit.normal as Vector3).y, cos(deg_to_rad(45.0)), "too steep to walk up")
	_drop(lvl)


func _depot(layout_seed: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("depot")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _drop(lvl: Level) -> void:
	lvl.heist.get_parent().remove_child(lvl.heist)
	lvl.heist.free()


## Roofs and lamps hang above any head: the bottom of every roof, floodlight
## and the shutter box is 2.75 m or more over whatever is walkable under it.
func test_overhead_dressing_is_out_of_reach() -> void:
	var lvl := _depot(0)
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	for n in ["SawtoothRoof*", "GableRoof*", "HipRoof*", "LeanTo*", "Floodlight*", "Shutter*"]:
		for mi: MeshInstance3D in lvl.find_children(n, "MeshInstance3D", true, false):
			var box := Arch._to_level(lvl, mi) * mi.get_aabb()
			var c := box.get_center()
			if n == "SawtoothRoof*" and DepotArchitecture.NORTH_LIGHT.grow(0.1).has_point(Vector2(c.x, c.z)):
				continue  # on the solid north-light block
			var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, box.position.y - 0.01, c.z), Vector3(c.x, box.position.y - 20.0, c.z), 1)
			var hit := space.intersect_ray(q)
			var floor_y: float = (hit.position as Vector3).y if not hit.is_empty() else -100.0
			if n == "Shutter*" and box.size.y > 3.0:
				continue  # the guide rails: on the wall face, 0.1 m
			assert_gte(box.position.y - floor_y, 2.75, "%s bottom %.2f over its floor %.2f" % [mi.name, box.position.y, floor_y])
	_drop(lvl)


## Every guard can still walk every leg of his patrol (the navmesh routes round
## the new solids: the roof guard round the north lights), on every post.
func test_patrols_still_walk() -> void:
	var done := {}
	for s in _seeds():
		var probe: DepotLevel = Levels.create("depot")
		probe.built_seed = s
		var key := "%d%d" % [probe.roving_post(), s % 4]
		probe.free()
		if done.has(key):
			continue
		done[key] = true
		var lvl := _depot(s)
		var map: RID = lvl.get_world_3d().navigation_map
		var it0 := NavigationServer3D.map_get_iteration_id(map)
		for i in 240:
			await get_tree().physics_frame
			if NavigationServer3D.map_get_iteration_id(map) > it0 and NavigationServer3D.map_get_closest_point(map, Vector3(0, 0, -8)).distance_to(Vector3(0, 0, -8)) < 1.0:
				break
		await wait_physics_frames(2)
		for g in lvl.guards:
			var pts: Array[Vector3] = g.waypoints
			for i in pts.size():
				var a := pts[i]
				var b := pts[(i + 1) % pts.size()]
				var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, a), b, true)
				assert_gt(path.size(), 0, "seed %d %s: a path %s -> %s" % [s, g.name, a, b])
				if path.size() > 0:
					var end: Vector3 = path[path.size() - 1]
					assert_lt(Vector2(end.x - b.x, end.z - b.z).length(), 0.8, "seed %d %s reaches %s from %s" % [s, g.name, b, a])
					assert_lt(absf(end.y - b.y), 1.0, "seed %d %s stays on his floor at %s" % [s, g.name, b])
		_drop(lvl)
		await wait_physics_frames(2)


## The solids land where the layout says on mirrored seeds too.
func test_mirrored_solids_are_mirrored() -> void:
	var lvl := _depot(1)
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	var c := DepotArchitecture.NORTH_LIGHT.get_center()
	for x in [-c.x, c.x]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, DepotLevel.T + 3.0, c.y), Vector3(x, DepotLevel.T - 0.5, c.y), 1)
		var hit := space.intersect_ray(q)
		assert_false(hit.is_empty())
		if not hit.is_empty():
			if x > 0.0:
				assert_gt((hit.position as Vector3).y, DepotLevel.T + 0.4, "seed 1: the block at x %.1f" % x)
			else:
				assert_almost_eq((hit.position as Vector3).y, DepotLevel.T, 0.05, "seed 1: the block at x %.1f" % x)
	var dish := lvl.find_children("DishBody*", "StaticBody3D", true, false)
	assert_eq(dish.size(), 1)
	if dish.size() == 1:
		assert_almost_eq((dish[0] as Node3D).position.x, -DepotArchitecture.DISH_AT.x, 0.01, "seed 1: the dish mirrored")
	for m in DepotArchitecture.MASTS:
		var q := PhysicsRayQueryParameters3D.create(Vector3(-m.x, 5.0, m.z + 1.0), Vector3(-m.x, 5.0, m.z - 1.0), 1)
		assert_false(space.intersect_ray(q).is_empty(), "seed 1: the mast at x %.1f" % -m.x)
	_drop(lvl)
