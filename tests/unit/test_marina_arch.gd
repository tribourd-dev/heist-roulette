extends GutTest
## The Marina Yacht Club's architecture (MarinaArchitecture, the Arch kit
## pass): its solid pieces (palms, the flagpole, boardwalk lamps and bollards,
## the rope lines by the door, the roof cabana's posts, the yacht's bow) keep
## clear of every way in on every layout, of every guard's posts, of the spawn
## points, the van zone and the tool rack; every patrol still walks; the basin's
## ladders can still be reached past the bow; overhead dressing is out of
## reach; the balustrades follow the railings; nothing interactive is
## batchable; the solids mirror. (The ways in themselves: test_marina.gd.)

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PLAYER_R := 0.4
const SWEEP_R := ApproachCheck.RADIUS
const GUARD_R := 0.5


## [floor point, radius] of every solid piece (unmirrored); the bow's outline
## for the given yacht centreline.
func _solids(xc: float) -> Array:
	var out := []
	for p in MarinaArchitecture.PALMS:
		out.append([p, 0.22])
	out.append([MarinaArchitecture.FLAGPOLE, 0.09])
	for l in MarinaArchitecture.LAMPS:
		out.append([l, 0.16])
	for b in MarinaArchitecture.BOLLARDS:
		out.append([b, 0.24])
	for r: Array in MarinaArchitecture.ROPES:
		for k in 7:
			out.append([(r[0] as Vector3).lerp(r[1], k / 6.0), 0.2])
	for c in MarinaArchitecture.CABANA:
		out.append([c, 0.08])
	# The bow: its outline and inside it, on every level it spans.
	for i in 11:
		var a := PI * i / 10
		for f in [1.0, 0.5]:
			var p := Vector3(xc - cos(a) * MarinaLevel.HALF_BEAM * f, 0, MarinaLevel.BOW - sin(a) * MarinaArchitecture.BOW_LEN * f)
			for y in [MarinaLevel.WADE, MarinaLevel.P, 0.0]:
				out.append([Vector3(p.x, y, p.z), 0.05])
	return out


func _nearest(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var p2 := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var ab := Vector2(b.x, b.z) - a2
	var t := 0.0 if ab.length_squared() < 1e-6 else clampf((p2 - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return a.lerp(b, t)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Even seeds covering every moored / gangway / safe / guards / deck pick.
func _seeds() -> Array[int]:
	var want := {}
	var out: Array[int] = []
	for s in range(0, 400, 2):
		var lvl: MarinaLevel = Levels.create("marina")
		lvl.built_seed = s
		var key := "%d%d%d%d%d" % [lvl.moored(), lvl.gangway(), lvl.safe_cabin(), lvl.choice("guards", 2), lvl.choice("deck", 2)]
		lvl.free()
		if not want.has(key):
			want[key] = true
			out.append(s)
	return out


func test_solids_clear_the_ways_in() -> void:
	var seeds := _seeds()
	assert_gte(seeds.size(), 12, "the layouts cover the variants")
	for s in seeds:
		var lvl: MarinaLevel = Levels.create("marina")
		lvl.built_seed = s
		var aps := lvl.approaches()
		var sols := _solids(lvl.yacht_x())
		lvl.free()
		for a in aps:
			var path: Array = a.path
			for i in range(1, path.size()):
				var p0 := ApproachCheck.point_of(path[i - 1])
				var p1 := ApproachCheck.point_of(path[i])
				for sol in sols:
					var at: Vector3 = sol[0]
					var near := _nearest(at, p0, p1)
					if absf(near.y - at.y) > 1.8:
						continue  # another floor where the leg passes it
					assert_gt(_flat(at, near), float(sol[1]) + SWEEP_R, "seed %d %s leg %d clears the piece at %s" % [s, a.id, i, at])


func test_solids_clear_the_guards_posts() -> void:
	for s in _seeds():
		var lvl: MarinaLevel = _marina(s)
		var routes: Array = []
		for g in lvl.guards:
			routes.append([g.name, g.waypoints])
		var extra: Array[Vector3] = []
		for p in lvl.extra_guard_route():
			extra.append(lvl._m(p))
		routes.append(["GuardExtra", extra])
		for rt: Array in routes:
			for w: Vector3 in rt[1]:
				for sol in _solids(lvl.yacht_x()):
					var at: Vector3 = sol[0]
					if absf(w.y - at.y) > 0.5:
						continue
					assert_gt(_flat(w, at), float(sol[1]) + GUARD_R, "seed %d %s's post %s is clear of %s" % [s, rt[0], w, at])
		_drop(lvl)
		await wait_physics_frames(1)


func test_solids_clear_spawns_van_and_rack() -> void:
	for sol in _solids(5.5) + _solids(-5.5):
		var p: Vector3 = sol[0]
		var r: float = sol[1]
		for sp in HeistScript.SPAWN_POINTS:
			assert_gt(_flat(p, sp), r + PLAYER_R, "spawn %s is clear of %s" % [sp, p])
		var zone: AABB = HeistScript.VAN_ZONE
		var zr := Rect2(zone.position.x, zone.position.z, zone.size.x, zone.size.z).grow(r + PLAYER_R)
		assert_false(zr.has_point(Vector2(p.x, p.z)), "the van zone is clear of %s" % p)
		var rack := HeistScript.rack_rect().grow_individual(1.2 + r, 1.0 + r, 1.0 + r, 1.0 + r)  # 1.2 m west: the far row's side
		assert_false(rack.has_point(Vector2(p.x, p.z)), "the tool rack is clear of %s" % p)


## A wader can still walk round the bow to the basin's ladder on the moored
## side (a player capsule swept along the water's floor, both sides, mirrored too).
func test_the_basin_ladder_is_still_reachable() -> void:
	for s in [0, 1, 2, 3]:
		var lvl: MarinaLevel = _marina(s)
		await wait_physics_frames(2)
		var space := lvl.get_world_3d().direct_space_state
		var sd := lvl.side()
		var cap := CapsuleShape3D.new()
		cap.radius = PLAYER_R
		cap.height = 1.0  # waist-deep: a crouched wader's height under the pontoon
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.collision_mask = 1
		var y := MarinaLevel.WADE + 0.6
		# Along the water past the bow's stem to the ladder's foot (its ramp starts at z -71.5).
		var from := Vector3(-sd * 2.0, y, -70.9)
		var to := Vector3(sd * 8.0, y, -70.9)
		q.transform = Transform3D(Basis(), lvl._m(from))
		q.motion = lvl._m(to) - lvl._m(from)
		var frac := space.cast_motion(q)
		assert_almost_eq(frac[0], 1.0, 0.01, "seed %d (moored %s): the way past the bow to the ladder's foot is open" % [s, "east" if sd > 0 else "west"])
		_drop(lvl)
		await wait_physics_frames(2)


func test_dressing_is_visual_and_solids_are_listed() -> void:
	var lvl: MarinaLevel = _marina(0)
	for n in ["Mansard*", "Band*", "Window*", "Balustrade*", "Flagpole*", "Clapboard*", "GableFront*", "BigDoors*",
			"Trusses*", "Hull*", "Flybridge*", "Hardtop*", "Checker*", "Paint*", "Pavement*"]:
		var found := lvl.find_children(n, "MeshInstance3D", true, false)
		assert_gt(found.size(), 0, "the marina has %s" % n)
		for mi in found:
			if str(mi.get_parent().name).begins_with("Breach"):
				continue
			assert_false(mi.get_parent() is CollisionObject3D, "%s is visual only" % mi.name)
	var counts := {}
	for b in lvl._nav.get_children():
		if not b is StaticBody3D:
			continue
		var sh := (b.get_child(0) as CollisionShape3D).shape
		var n := str(b.name)
		for prefix in ["Palm", "Post", "LampPost", "Bollard", "RopeLine", "Bow"]:
			if n.begins_with(prefix) and (sh is CylinderShape3D or prefix in ["RopeLine", "Bow"]):
				counts[prefix] = int(counts.get(prefix, 0)) + 1
	assert_eq(counts.get("Palm", 0), MarinaArchitecture.PALMS.size())
	assert_eq(counts.get("Post", 0), 1 + MarinaArchitecture.CABANA.size(), "the flagpole and the cabana's posts")
	assert_eq(counts.get("LampPost", 0), MarinaArchitecture.LAMPS.size())
	assert_eq(counts.get("Bollard", 0), MarinaArchitecture.BOLLARDS.size())
	assert_eq(counts.get("RopeLine", 0), MarinaArchitecture.ROPES.size())
	assert_eq(counts.get("Bow", 0), 1)
	_drop(lvl)


func test_balustrades_follow_the_railings() -> void:
	for s in _seeds().slice(0, 4):
		var lvl: MarinaLevel = _marina(s)
		var runs := MarinaArchitecture.railings(lvl)
		var balcony := 0
		var edge := 0.0
		for r: Array in runs:
			var a: Vector3 = r[0]
			var b: Vector3 = r[1]
			if absf(a.y - MarinaLevel.U) < 0.1:
				balcony += 1
			else:
				edge += a.distance_to(b)
				# Never across a gangway's or a pier ramp's gap.
				var lo := minf(a.x, b.x)
				var hi := maxf(a.x, b.x)
				for g in [lvl.yacht_x(), -MarinaLevel.RAMP_X, MarinaLevel.RAMP_X]:
					if g == lvl.yacht_x() and lvl.gangway() != 0:
						continue
					assert_false(lo < g - 0.2 and hi > g + 0.2, "seed %d: no balustrade across the gap at x %.1f" % [s, g])
		assert_eq(balcony, 3, "seed %d: the balcony's three rails" % s)
		assert_gt(edge, 70.0, "seed %d: the boardwalk's edge" % s)
		_drop(lvl)
		await wait_physics_frames(1)


func test_batching_leaves_interactive_things_alone() -> void:
	for s in [0, 1]:
		var lvl: MarinaLevel = _marina(s)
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
		for n in ["Mansard*", "Balustrade*", "Clapboard*", "Hull*"]:
			for mi in lvl.find_children(n, "MeshInstance3D", true, false):
				assert_true(Arch.batchable(lvl, mi), "seed %d: %s batches" % [s, mi.name])
		assert_gt(merged, 200, "seed %d: the dressing batches" % s)
		_drop(lvl)
		await wait_physics_frames(2)


## Roofs, the flags, trusses and the flybridge's windscreen and hardtop hang
## above any head: probed on a grid over each one's footprint.
func test_overhead_dressing_is_out_of_reach() -> void:
	for s in [0, 1]:
		var lvl: MarinaLevel = _marina(s)
		await wait_physics_frames(2)
		var space := lvl.get_world_3d().direct_space_state
		for n in ["Mansard*", "GableRoof*", "Flagpole*", "Trusses*", "Flybridge*", "Hardtop*"]:
			for mi: MeshInstance3D in lvl.find_children(n, "MeshInstance3D", true, false):
				var box := Arch._to_level(lvl, mi) * mi.get_aabb()
				if box.size.x > 0.2 and box.size.z > 0.2:  # off the exact edge (a wall's corner)
					box = AABB(box.position + Vector3(0.05, 0, 0.05), box.size - Vector3(0.1, 0, 0.1))
				var nx := maxi(1, ceili(box.size.x / 1.0))
				var nz := maxi(1, ceili(box.size.z / 1.0))
				for i in nx + 1:
					for j in nz + 1:
						var p := Vector3(box.position.x + box.size.x * i / nx, 0, box.position.z + box.size.z * j / nz)
						var u := lvl._m(p)
						if n == "Mansard*" and Rect2(-40.2, -26.2, 28.4, 22.4).has_point(Vector2(u.x, u.z)):
							continue  # the skirt is outside the walls: inside is the roof slab
						var floor_y := _floor_under(space, p, box.position.y - 0.01)
						assert_gte(box.position.y - floor_y, 2.75, "seed %d %s bottom %.2f over its floor %.2f at %s" % [s, mi.name, box.position.y, floor_y, p])
		_drop(lvl)
		await wait_physics_frames(2)


## The highest surface someone can stand on under `p` below `from_y`: a floor,
## a stair, or anything low enough to jump on (a jacuzzi's rim, a table); not a
## wall's or a railing's top more than a jump above its storey's floor.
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


## Every guard (Hard's extra one too) can still walk every leg of his patrol,
## on every layout (and a mirrored one).
func test_patrols_still_walk() -> void:
	var seeds := _seeds().slice(0, 8)
	seeds.append(1)
	for s in seeds:
		var lvl: MarinaLevel = _marina(s)
		var map: RID = lvl.get_world_3d().navigation_map
		var it0 := NavigationServer3D.map_get_iteration_id(map)
		for i in 240:
			await get_tree().physics_frame
			if NavigationServer3D.map_get_iteration_id(map) > it0 and NavigationServer3D.map_get_closest_point(map, Vector3(0, 0, -15)).distance_to(Vector3(0, 0, -15)) < 1.0:
				break
		await wait_physics_frames(2)
		var routes: Array = []
		for g in lvl.guards:
			routes.append([g.name, g.waypoints])
		var extra: Array[Vector3] = []
		for p in lvl.extra_guard_route():
			extra.append(lvl._m(p))
		routes.append(["GuardExtra", extra])
		for rt: Array in routes:
			var pts: Array[Vector3] = rt[1]
			var gname: String = rt[0]
			for i in pts.size():
				var a := pts[i]
				var b := pts[(i + 1) % pts.size()]
				var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, a), b, true)
				assert_gt(path.size(), 0, "seed %d %s: a path %s -> %s" % [s, gname, a, b])
				if path.size() > 0:
					var end: Vector3 = path[path.size() - 1]
					assert_lt(_flat(end, b), 0.8, "seed %d %s reaches %s from %s" % [s, gname, b, a])
					assert_lt(absf(end.y - b.y), 1.0, "seed %d %s stays on his floor at %s" % [s, gname, b])
		_drop(lvl)
		await wait_physics_frames(2)


func test_mirrored_solids_are_mirrored() -> void:
	var lvl: MarinaLevel = _marina(1)
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	var f := MarinaArchitecture.FLAGPOLE
	var q := PhysicsRayQueryParameters3D.create(Vector3(-f.x, 5.0, f.z + 1.0), Vector3(-f.x, 5.0, f.z - 1.0), 1)
	assert_false(space.intersect_ray(q).is_empty(), "seed 1: the flagpole mirrored")
	var bows := lvl.find_children("Bow*", "StaticBody3D", true, false)
	assert_eq(bows.size(), 1)
	if bows.size() == 1:
		assert_almost_eq((bows[0] as Node3D).position.x, -lvl.yacht_x(), 0.01, "seed 1: the bow mirrored with the yacht")
	_drop(lvl)


func _marina(layout_seed: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("marina")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _drop(lvl: Level) -> void:
	lvl.heist.get_parent().remove_child(lvl.heist)
	lvl.heist.free()
