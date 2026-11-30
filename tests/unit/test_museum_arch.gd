extends GutTest
## The City Museum's architecture (MuseumArchitecture, the Arch kit pass): its
## solid pieces (the portico's columns, the plaza's trees, lamps, benches and
## planters, the sculpture hall's arcade, the gala's rope lines, the dome on the
## roof) keep clear of every way in on every variant, of every guard's posts and
## every civilian's spots, of the spawn points, the van zone and the tool rack;
## the dressing is visual and what hangs overhead is out of reach; the dome
## closes the atrium's roof; patrols still walk; static batching leaves every
## interactive thing alone. (The ways in themselves: test_map_approaches.gd.)

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## A player's capsule (player.gd) and ApproachCheck's sweep.
const PLAYER_R := 0.4
const SWEEP_R := ApproachCheck.RADIUS
## A guard's capsule, roughly (the navmesh's agent radius).
const GUARD_R := 0.5


## [floor point, radius] of every solid piece (unmirrored; the rope lines as
## points every 0.25 m).
func _solids() -> Array:
	var out := []
	for c in MuseumArchitecture.PORTICO_COLUMNS:
		out.append([c, MuseumArchitecture.PORTICO_R * 1.2])
	for c in MuseumArchitecture.arcade_columns():
		out.append([c, MuseumArchitecture.ARCADE_R * 1.2])
	for t in MuseumArchitecture.TREES:
		out.append([t, 0.2])
	for l in MuseumArchitecture.LAMPS:
		out.append([l, 0.16])
	for b in MuseumArchitecture.BENCHES:
		out.append([b, Vector2(0.9, 0.3).length()])
	for p in MuseumArchitecture.PLANTERS:
		out.append([p, Vector2(0.5, 0.5).length()])
	for ln: Array in MuseumArchitecture.ROPE_LINES:
		var a: Vector3 = ln[0]
		var b: Vector3 = ln[1]
		var n := ceili(a.distance_to(b) / 0.25)
		for i in n + 1:
			out.append([a.lerp(b, float(i) / n), MuseumArchitecture.ROPE_W / 2.0 + 0.13])
	out.append([MuseumArchitecture.DOME_AT, MuseumArchitecture.DRUM_R + 0.3])
	return out


## The point of leg a-b nearest `p` on the floor plan, at the leg's height there.
func _nearest(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var p2 := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var ab := Vector2(b.x, b.z) - a2
	var t := 0.0 if ab.length_squared() < 1e-6 else clampf((p2 - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return a.lerp(b, t)


func _flat_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var q := _nearest(p, a, b)
	return Vector2(p.x, p.z).distance_to(Vector2(q.x, q.z))


## Even seeds covering every variant that moves a way in or a post.
func _seeds() -> Array[int]:
	var want := {}
	var out: Array[int] = []
	for s in range(0, 200, 2):
		var lvl: MuseumLevel = Levels.create("museum")
		lvl.built_seed = s
		var key := "%d%d%d%d%d%d" % [lvl.painting(), lvl.locked_stairwell(), lvl.choice("guards", 2), lvl.choice("upper", 2),
			lvl.choice("balcony", 2), lvl.choice("crowd", 2)]
		lvl.free()
		if not want.has(key):
			want[key] = true
			out.append(s)
	return out


func test_solids_clear_the_ways_in() -> void:
	var seeds := _seeds()
	assert_gte(seeds.size(), 12, "the layouts cover the variants")
	for s in seeds:
		var lvl: MuseumLevel = Levels.create("museum")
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
					if absf(_nearest(at, p0, p1).y - at.y) > 1.8:
						continue  # another floor where the leg passes it
					assert_gt(_flat_dist(at, p0, p1), float(sol[1]) + SWEEP_R, "seed %d %s leg %d clears the piece at %s" % [s, a.id, i, at])


func test_solids_clear_the_posts_and_spots() -> void:
	for s in _seeds():
		var lvl := _museum(s)
		var people: Array = []
		for g in lvl.guards:
			for w: Vector3 in g.waypoints:
				people.append([w, g.name])
		for w in lvl.extra_guard_route():
			people.append([lvl._m(w), "GuardExtra"])
		for c in lvl.civilians:
			for w: Vector3 in c.wander:
				people.append([w, c.name])
		for e in lvl.police_entries():
			people.append([e, "police entry"])
		for job in lvl.jobs():
			people.append([job.pos, job.id])
		for pp: Array in people:
			var w: Vector3 = pp[0]
			var u := Vector3(-w.x if s % 2 == 1 else w.x, w.y, w.z)
			for sol in _solids():
				var at: Vector3 = sol[0]
				if absf(u.y - at.y) > 0.5:
					continue
				assert_gt(Vector2(u.x - at.x, u.z - at.z).length(), float(sol[1]) + GUARD_R, "seed %d %s's spot %s is clear of %s" % [s, pp[1], u, at])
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
	var lvl := _museum(0)
	for n in ["Band*", "Cornice*", "Pilaster*", "Window*", "Checker*", "Border*", "Rug*", "Paint*", "Pavement*", "Entablature*",
			"GableRoof*", "Rake*", "Medallion*", "Fascia*", "Dome*", "Arch*", "Niche*", "Frames*", "Bunting*", "Banner*",
			"Stanchions*", "RoadLine*", "SignBoard*"]:
		var found := lvl.find_children(n, "MeshInstance3D", true, false)
		assert_gt(found.size(), 0, "the museum has %s" % n)
		for mi in found:
			var on: Node = mi.get_parent()
			if str(on.name).begins_with("Breach"):
				continue  # a breach's own paint: hidden with it
			assert_false(on is CollisionObject3D, "%s is visual only" % mi.name)
	assert_eq(lvl.find_children("PorticoColumn*", "StaticBody3D", true, false).size(), MuseumArchitecture.PORTICO_COLUMNS.size())
	assert_eq(lvl.find_children("DomeBody*", "StaticBody3D", true, false).size(), 1, "the dome is solid")
	assert_eq(lvl.find_children("RopeLine*", "StaticBody3D", true, false).size(), MuseumArchitecture.ROPE_LINES.size(), "the rope lines are solid")
	var texts := []
	for l in lvl.find_children("Sign*", "Label3D", true, false):
		texts.append((l as Label3D).text)
	assert_has(texts, "City Museum", "a translation key: the Label3D translates it")
	assert_has(texts, MuseumArchitecture.GALA_TEXT)
	_drop(lvl)


## Overhead dressing hangs out of reach: the bottom of the portico's roof and
## entablature, every arch, the bunting and the fascias are 2.75 m or more over
## whatever is walkable under them.
func test_overhead_dressing_is_out_of_reach() -> void:
	var lvl := _museum(0)
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	var checked := 0
	for n in ["Entablature*", "GableRoof*", "Rake*", "Arch*", "Bunting*", "Fascia*"]:
		for mi: MeshInstance3D in lvl.find_children(n, "MeshInstance3D", true, false):
			var box := Arch._to_level(lvl, mi) * mi.get_aabb()
			var c := box.get_center()
			if n == "Arch*":
				c = box.position + Vector3(box.size.x / 2.0, 0, box.size.z / 2.0)
			var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, box.position.y - 0.01, c.z), Vector3(c.x, box.position.y - 20.0, c.z), 1)
			var hit := space.intersect_ray(q)
			var floor_y: float = (hit.position as Vector3).y if not hit.is_empty() else -100.0
			assert_gte(box.position.y - floor_y, 2.75, "%s (%s) bottom %.2f over its floor %.2f" % [mi.name, n, box.position.y, floor_y])
			checked += 1
	assert_gt(checked, 15, "the overhead pieces were checked")
	# The fascias and the bunting are one mesh each over the whole atrium: check
	# under every vertex (over the grand stair too), not just the middle.
	var under := 0
	for n in ["Fascia*", "Bunting*"]:
		for mi: MeshInstance3D in lvl.find_children(n, "MeshInstance3D", true, false):
			var xf := Arch._to_level(lvl, mi)
			for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var p := xf * v
				var q := PhysicsRayQueryParameters3D.create(p - Vector3(0, 0.01, 0), p - Vector3(0, 20.0, 0), 1)
				var hit := space.intersect_ray(q)
				if hit.is_empty() or str(hit.collider.name).begins_with("Railing"):
					continue  # a railing's top: nobody stands there
				assert_gte(p.y - (hit.position as Vector3).y, 2.75, "%s vertex %s over %s" % [n, p, hit.collider.name])
				under += 1
	assert_gt(under, 500, "the atrium's dressing was sampled")
	_drop(lvl)


## The dome closes the atrium's roof (seen from above: the dome, not the glass)
## and lands where the layout says on mirrored seeds too.
func test_dome_and_arcade_stand_where_the_layout_says() -> void:
	for s in [0, 1]:
		var lvl := _museum(s)
		await wait_physics_frames(2)
		var space := lvl.get_world_3d().direct_space_state
		var c := MuseumArchitecture.DOME_AT
		var q := PhysicsRayQueryParameters3D.create(Vector3(1.0, MuseumLevel.SR + 8.0, c.z + 1.0), Vector3(1.0, MuseumLevel.SR - 0.5, c.z + 1.0), 1)
		var hit := space.intersect_ray(q)
		assert_false(hit.is_empty(), "seed %d: something over the atrium" % s)
		if not hit.is_empty():
			assert_string_starts_with(str(hit.collider.name), "DomeBody", "seed %d: the dome" % s)
			assert_gt((hit.position as Vector3).y, MuseumLevel.SR + MuseumArchitecture.DRUM_H, "seed %d: its top" % s)
		var col: Vector3 = MuseumArchitecture.arcade_columns()[1]
		var x := -col.x if s == 1 else col.x
		var y := col.y + 1.5
		q = PhysicsRayQueryParameters3D.create(Vector3(x, y, col.z + 1.0), Vector3(x, y, col.z - 1.0), 1)
		hit = space.intersect_ray(q)
		assert_false(hit.is_empty(), "seed %d: the arcade's column at x %.1f" % [s, x])
		_drop(lvl)
		await wait_physics_frames(2)


func test_batching_leaves_interactive_things_alone() -> void:
	# (Arch.batch_static only runs on rendering peers; headless, ask
	# Arch.batchable about every mesh it would see.)
	for s in [0, 1]:
		var lvl := _museum(s)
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
		for n in ["Dome*", "Fascia*", "Bunting*", "Medallion*", "Entablature*"]:
			for mi in lvl.find_children(n, "MeshInstance3D", true, false):
				assert_true(Arch.batchable(lvl, mi), "seed %d: %s batches" % [s, mi.name])
		assert_gt(merged, 300, "seed %d: the dressing batches" % s)
		_drop(lvl)
		await wait_physics_frames(2)


## Every guard can still walk every leg of his patrol (the navmesh routes round
## the new solids: the gala guard past the rope lines, the upper guard past the
## arcade), on every post variant.
func test_patrols_still_walk() -> void:
	var done := {}
	for s in _seeds():
		var probe: MuseumLevel = Levels.create("museum")
		probe.built_seed = s
		var key := "%d%d%d%d" % [probe.choice("guards", 2), probe.choice("upper", 2), probe.choice("balcony", 2), s % 4]
		probe.free()
		if done.has(key):
			continue
		done[key] = true
		var lvl := _museum(s)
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
					assert_lt(Vector2(end.x - b.x, end.z - b.z).length(), 0.8, "seed %d %s reaches %s from %s" % [s, g.name, b, a])
					assert_lt(absf(end.y - b.y), 1.0, "seed %d %s stays on his floor at %s" % [s, g.name, b])
		_drop(lvl)
		await wait_physics_frames(2)


func _museum(layout_seed: int) -> MuseumLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("museum")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _drop(lvl: Level) -> void:
	lvl.heist.get_parent().remove_child(lvl.heist)
	lvl.heist.free()
