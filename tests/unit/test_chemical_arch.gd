extends GutTest
## Desert Chemical Supply's architecture (ChemicalArchitecture, the Arch kit
## pass): its solid pieces (the water tanks' legs, rocks and scrub, desert
## trees, the roadside sign's posts, the north-light block on the roof) keep
## clear of every way in on every layout, of every guard's posts, of the spawn
## points, the van zone and the tool rack; every patrol is still walkable;
## overhead dressing is out of reach; the fence dressing follows the fence;
## nothing interactive is batchable; the solids mirror. (The ways in
## themselves: test_map_approaches.gd and test_chemical.gd.)

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PLAYER_R := 0.4
const SWEEP_R := ApproachCheck.RADIUS
const GUARD_R := 0.5


## [floor point, radius] of every round-ish solid piece (unmirrored).
func _solids() -> Array:
	var out := []
	for t in ChemicalArchitecture.TANKS:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				out.append([t + Vector3(sx, 0, sz) * ChemicalArchitecture.TANK_LEG, ChemicalArchitecture.LEG_R])
	for rk: Array in ChemicalArchitecture.ROCKS:
		out.append([rk[0], float(rk[1]) * ChemicalArchitecture.ROCK_REACH])
	for t in ChemicalArchitecture.TREES:
		out.append([t, 0.2])
	for p in ChemicalArchitecture.SIGN_POSTS:
		out.append([p, 0.08])
	var r := ChemicalArchitecture.NORTH_LIGHT
	out.append([Vector3(r.get_center().x, ChemicalLevel.ROOF, r.get_center().y), r.size.length() / 2.0])
	return out


## The point of leg a-b nearest `p` on the floor plan, at the leg's height there.
func _nearest(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var p2 := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var ab := Vector2(b.x, b.z) - a2
	var t := 0.0 if ab.length_squared() < 1e-6 else clampf((p2 - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return a.lerp(b, t)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Even seeds covering every guards / dock / loot pick.
func _seeds() -> Array[int]:
	var want := {}
	var out: Array[int] = []
	for s in range(0, 200, 2):
		var lvl: ChemicalLevel = Levels.create("chemical")
		lvl.built_seed = s
		var key := "%d%d%d" % [lvl.choice("guards", 2), lvl.choice("dock", 2), lvl.choice("loot", 2)]
		lvl.free()
		if not want.has(key):
			want[key] = true
			out.append(s)
	return out


func test_solids_clear_the_ways_in() -> void:
	var seeds := _seeds()
	assert_gte(seeds.size(), 4, "the layouts cover the variants")
	for s in seeds:
		var lvl := _chem(s)  # the lane gate exists only once built
		var aps := lvl.approaches()
		for a in aps:
			var path: Array = a.path
			for i in range(1, path.size()):
				var p0 := ApproachCheck.point_of(path[i - 1])
				var p1 := ApproachCheck.point_of(path[i])
				for sol in _solids():
					var at: Vector3 = sol[0]
					var near := _nearest(at, p0, p1)
					if absf(near.y - at.y) > 1.8:
						continue  # another floor where the leg passes it
					assert_gt(_flat(at, near), float(sol[1]) + SWEEP_R, "seed %d %s leg %d clears the piece at %s" % [s, a.id, i, at])
				if absf(p0.y - ChemicalLevel.ROOF) < 1.8 or absf(p1.y - ChemicalLevel.ROOF) < 1.8:
					var r := ChemicalArchitecture.NORTH_LIGHT.grow(SWEEP_R)
					for k in 41:
						var p := p0.lerp(p1, k / 40.0)
						assert_false(r.has_point(Vector2(p.x, p.z)), "seed %d %s leg %d clears the north lights" % [s, a.id, i])
		_drop(lvl)
		await wait_physics_frames(1)


func test_solids_clear_the_guards_posts() -> void:
	for s in _seeds():
		var lvl := _chem(s)
		var routes: Array = []
		for g in lvl.guards:
			routes.append([g.name, g.waypoints])
		var extra: Array[Vector3] = []
		for p in lvl.extra_guard_route():
			extra.append(lvl._m(p))
		routes.append(["GuardExtra", extra])
		for rt: Array in routes:
			for w: Vector3 in rt[1]:
				for sol in _solids():
					var at: Vector3 = sol[0]
					if absf(w.y - at.y) > 0.5:
						continue
					assert_gt(_flat(w, at), float(sol[1]) + GUARD_R, "seed %d %s's post %s is clear of %s" % [s, rt[0], w, at])
		_drop(lvl)
		await wait_physics_frames(1)


func test_solids_clear_spawns_van_and_rack() -> void:
	for sol in _solids():
		var p: Vector3 = sol[0]
		var r: float = sol[1]
		for sp in HeistScript.SPAWN_POINTS:
			assert_gt(_flat(p, sp), r + PLAYER_R, "spawn %s is clear of %s" % [sp, p])
		var zone: AABB = HeistScript.VAN_ZONE
		var zr := Rect2(zone.position.x, zone.position.z, zone.size.x, zone.size.z).grow(r + PLAYER_R)
		assert_false(zr.has_point(Vector2(p.x, p.z)), "the van zone is clear of %s" % p)
		var rack := HeistScript.rack_rect().grow_individual(1.2 + r, 1.0 + r, 1.0 + r, 1.0 + r)  # 1.2 m west: the far row's side
		assert_false(rack.has_point(Vector2(p.x, p.z)), "the tool rack is clear of %s" % p)


func test_solids_are_solid_and_dressing_is_visual() -> void:
	var lvl := _chem(0)
	for n in ["Cladding*", "Band*", "SawtoothRoof*", "GableRoof*", "GatehousePaint*", "ChainLink*", "WaterTank*", "Pavement*",
			"NameBoard*", "RoadSign*", "Pipes*", "PipeDrops*", "BasementPipes*", "Trusses*", "FloorPaint*", "Placards*", "Paint*", "NorthLightPlinth*"]:
		var found := lvl.find_children(n, "MeshInstance3D", true, false)
		assert_gt(found.size(), 0, "the warehouse has %s" % n)
		for mi in found:
			if str(mi.get_parent().name).begins_with("Breach"):
				continue  # a breach's own paint: hidden with it (the breach is the solid)
			assert_false(mi.get_parent() is CollisionObject3D, "%s is visual only" % mi.name)
	assert_eq(lvl.find_children("NorthLight*", "StaticBody3D", true, false).size(), 1, "the north lights are solid")
	var rocks := lvl.find_children("Rock*", "StaticBody3D", true, false).size() + lvl.find_children("Scrub*", "StaticBody3D", true, false).size()
	assert_eq(rocks, ChemicalArchitecture.ROCKS.size(), "every rock and bush is solid")
	_drop(lvl)


func test_the_fence_dressing_follows_the_fence() -> void:
	for s in [0, 1]:
		var lvl := _chem(s)
		var runs := ChemicalArchitecture.fence_runs(lvl)
		assert_gte(runs.size(), 8, "seed %d: the fence's runs" % s)
		var total := 0.0
		for r: Array in runs:
			total += (r[1] as Vector3).distance_to(r[0])
			# No run across the loose panel (x 30..31.2 on the south fence: the crawl).
			var a: Vector3 = r[0]
			var b: Vector3 = r[1]
			if absf(a.z + 2.0) < 0.1 and absf(b.z + 2.0) < 0.1:
				assert_false(minf(a.x, b.x) < 30.3 and maxf(a.x, b.x) > 30.9, "seed %d: the loose panel stays a gap" % s)
		assert_gt(total, 200.0, "seed %d: the fence is dressed" % s)
		_drop(lvl)
		await wait_physics_frames(1)


func test_batching_leaves_interactive_things_alone() -> void:
	for s in [0, 1]:
		var lvl := _chem(s)
		var inside := {}
		for id: String in lvl.obstacles:
			for mi in (lvl.obstacles[id] as Node).find_children("*", "MeshInstance3D", true, false):
				inside[mi] = id
		for g in lvl.guards:
			for mi in g.find_children("*", "MeshInstance3D", true, false):
				inside[mi] = g.name
		for b in lvl.find_children("Breach*", "StaticBody3D", true, false):
			for mi in b.find_children("*", "MeshInstance3D", true, false):
				inside[mi] = b.name
		var merged := 0
		for mi: MeshInstance3D in lvl.find_children("*", "MeshInstance3D", true, false):
			if not Arch.batchable(lvl, mi):
				continue
			merged += 1
			assert_false(inside.has(mi), "seed %d: %s (%s) is never batched" % [s, mi.name, inside.get(mi, "")])
		for n in ["Cladding*", "ChainLink*", "WaterTank*", "Trusses*"]:
			for mi in lvl.find_children(n, "MeshInstance3D", true, false):
				assert_true(Arch.batchable(lvl, mi), "seed %d: %s batches" % [s, mi.name])
		assert_gt(merged, 200, "seed %d: the dressing batches" % s)
		_drop(lvl)
		await wait_physics_frames(2)


## Roofs, tanks, trusses, high pipes and signs hang above any head: the
## bottom of each is 2.75 m or more over whatever is walkable under it (probed
## on a grid over its footprint).
func test_overhead_dressing_is_out_of_reach() -> void:
	for s in [0, 1]:
		var lvl := _chem(s)
		await wait_physics_frames(2)
		var space := lvl.get_world_3d().direct_space_state
		for n in ["GableRoof*", "WaterTank*", "Trusses*", "RoadSign*", "Pipes*", "BasementPipes*", "NameBoard*"]:
			for mi: MeshInstance3D in lvl.find_children(n, "MeshInstance3D", true, false):
				var box := Arch._to_level(lvl, mi) * mi.get_aabb()
				# Just inside its footprint: not on the edge of the wall it hangs on.
				if box.size.x > 0.7 and box.size.z > 0.7:
					box = AABB(box.position + Vector3(0.3, 0, 0.3), box.size - Vector3(0.6, 0, 0.6))
				var nx := maxi(1, ceili(box.size.x / 1.0))
				var nz := maxi(1, ceili(box.size.z / 1.0))
				for i in nx + 1:
					for j in nz + 1:
						var p := Vector3(box.position.x + box.size.x * i / nx, 0, box.position.z + box.size.z * j / nz)
						var floor_y := _floor_under(space, p, box.position.y - 0.01)
						assert_gte(box.position.y - floor_y, 2.75, "seed %d %s bottom %.2f over its floor %.2f at %s" % [s, mi.name, box.position.y, floor_y, p])
		_drop(lvl)
		await wait_physics_frames(2)


## The highest surface someone can stand on under `p` below `from_y`: a slab,
## a floor or a stair (not a wall's, a railing's or a shelf's flat top more than
## a jump above its storey's floor).
func _floor_under(space: PhysicsDirectSpaceState3D, p: Vector3, from_y: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, from_y, p.z), Vector3(p.x, from_y - 20.0, p.z), 1)
	for k in 12:
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return -100.0
		var y: float = (hit.position as Vector3).y
		var n: Vector3 = hit.normal
		if n.y < 0.99 or y - Storey.y(floori((y + 0.05) / Storey.HEIGHT)) < 0.95:
			return y
		q.exclude = q.exclude + [hit.rid]
	return -100.0


## Every solid the kit pass adds is one the tests above know about.
func test_every_solid_is_listed() -> void:
	var lvl := _chem(0)
	var count := 0
	for b in lvl._nav.get_children():
		for prefix in ["Post", "Rock", "Scrub", "Tree", "NorthLight"]:
			if b is StaticBody3D and str(b.name).begins_with(prefix):
				count += 1
	var want := ChemicalArchitecture.TANKS.size() * 4 + ChemicalArchitecture.ROCKS.size() + ChemicalArchitecture.TREES.size() \
		+ ChemicalArchitecture.SIGN_POSTS.size() + 1
	assert_eq(count, want, "every solid is in _solids()")
	_drop(lvl)


## Every guard can still walk every leg of his patrol, on every layout (and a
## mirrored one).
func test_patrols_still_walk() -> void:
	var seeds := _seeds()
	seeds.append(1)
	for s in seeds:
		var lvl := _chem(s)
		var map: RID = lvl.get_world_3d().navigation_map
		var it0 := NavigationServer3D.map_get_iteration_id(map)
		for i in 240:
			await get_tree().physics_frame
			if NavigationServer3D.map_get_iteration_id(map) > it0 and NavigationServer3D.map_get_closest_point(map, Vector3(0, 0, -10)).distance_to(Vector3(0, 0, -10)) < 1.0:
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
					assert_lt(_flat(end, b), 0.8, "seed %d %s reaches %s from %s" % [s, g.name, b, a])
					assert_lt(absf(end.y - b.y), 1.0, "seed %d %s stays on his floor at %s" % [s, g.name, b])
		_drop(lvl)
		await wait_physics_frames(2)


func test_the_north_lights_cannot_be_climbed_and_mirror() -> void:
	assert_gt(ChemicalArchitecture.NORTH_LIGHT_H, 1.0, "a jump reaches 0.9 m")
	for s in [0, 1]:
		var lvl := _chem(s)
		await wait_physics_frames(2)
		var space := lvl.get_world_3d().direct_space_state
		var r := ChemicalArchitecture.NORTH_LIGHT
		var x := -r.get_center().x if s == 1 else r.get_center().x
		# Just south of a glazed face: the block's full height; every slope too
		# steep to walk up (each tooth has its own wedge, #259).
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, ChemicalLevel.ROOF + 3.0, r.position.y + 0.02),
			Vector3(x, ChemicalLevel.ROOF - 0.5, r.position.y + 0.02), 1)
		var hit := space.intersect_ray(q)
		assert_false(hit.is_empty())
		if not hit.is_empty():
			assert_almost_eq((hit.position as Vector3).y, ChemicalLevel.ROOF + ChemicalArchitecture.NORTH_LIGHT_H, 0.05, "seed %d: the block's top" % s)
			assert_lt((hit.normal as Vector3).y, cos(deg_to_rad(45.0)), "seed %d: too steep to walk up" % s)
		var t: Vector3 = ChemicalArchitecture.TANKS[1]
		var tx := -t.x if s == 1 else t.x
		var leg := PhysicsRayQueryParameters3D.create(Vector3(tx + ChemicalArchitecture.TANK_LEG, 1.0, t.z + 2.0),
			Vector3(tx + ChemicalArchitecture.TANK_LEG, 1.0, t.z - 2.0), 1)
		var legs := PhysicsRayQueryParameters3D.create(Vector3(tx - ChemicalArchitecture.TANK_LEG, 1.0, t.z + 2.0),
			Vector3(tx - ChemicalArchitecture.TANK_LEG, 1.0, t.z - 2.0), 1)
		assert_false(space.intersect_ray(leg).is_empty() or space.intersect_ray(legs).is_empty(), "seed %d: the tank's legs" % s)
		_drop(lvl)
		await wait_physics_frames(2)


func _chem(layout_seed: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("chemical")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _drop(lvl: Level) -> void:
	lvl.heist.get_parent().remove_child(lvl.heist)
	lvl.heist.free()
