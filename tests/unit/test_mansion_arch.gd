extends GutTest
## Hillside Mansion's architecture (MansionArchitecture, the Arch kit's mansion
## pass): its solid pieces (the portico's, balcony's and ballroom's columns, the
## topiary, lamps, planters, the pergola's posts and the deck's chimneys) keep
## clear of every way in and of the guards' and guests' routes on their own
## storey, of the spawn points, the van's zone and the tool rack; the grand
## stair's balustrades leave the stair clear; low solids stay low; nothing
## interactive is batched; the dressing stays visual. (The ways in themselves:
## test_map_approaches.gd and --dev-route-run.)

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## A player's capsule (player.gd) and ApproachCheck's sweep.
const PLAYER_R := 0.4
const SWEEP_R := ApproachCheck.RADIUS
## An NPC's navigation radius (level.gd's navmesh agent).
const NPC_R := 0.45


## Even seeds covering every variant (safe room, open balcony door, party,
## guard loops, cellar guard); odd seeds are these mirrored.
func _seeds() -> Array[int]:
	var want := {}
	var out: Array[int] = []
	for s in range(0, 400, 2):
		var lvl := MansionLevel.new()
		lvl.built_seed = s
		var key := "%d%d%d%d%d" % [lvl.choice("safe", 2), lvl.choice("balcony", 3), lvl.choice("party", 2),
			lvl.choice("guards", 2), lvl.choice("cellar", 2)]
		lvl.free()
		if not want.has(key):
			want[key] = true
			out.append(s)
	return out


func _flat_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var p2 := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ab := b2 - a2
	var t := 0.0 if ab.length_squared() < 1e-6 else clampf((p2 - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p2.distance_to(a2 + ab * t)


## A leg on the piece's floor, or a flight of stairs that passes it.
func _same_floor(piece: Vector3, p0: Vector3, p1: Vector3) -> bool:
	return minf(p0.y, p1.y) < piece.y + 0.5 and maxf(p0.y, p1.y) > piece.y - 0.5


func test_the_seeds_cover_every_variant() -> void:
	assert_eq(_seeds().size(), 48, "2 safe rooms x 3 balcony doors x 2 parties x 2 guard loops x 2 cellar guards")


func test_solids_clear_the_ways_in() -> void:
	for s in _seeds():
		var lvl: Level = MansionLevel.new()
		lvl.built_seed = s
		var aps := lvl.approaches()
		lvl.free()
		for a in aps:
			var path: Array = a.path
			for i in range(1, path.size()):
				var p0 := ApproachCheck.point_of(path[i - 1])
				var p1 := ApproachCheck.point_of(path[i])
				for sol in MansionArchitecture.solids():
					if _same_floor(sol[0], p0, p1):
						var d := _flat_dist(sol[0], p0, p1)
						assert_gt(d, float(sol[1]) + SWEEP_R, "seed %d %s leg %d clears the piece at %s" % [s, a.id, i, sol[0]])


func test_solids_clear_spawns_van_and_rack() -> void:
	for sol in MansionArchitecture.solids():
		var p: Vector3 = sol[0]
		var r: float = sol[1]
		for sp in HeistScript.SPAWN_POINTS:
			assert_gt(Vector2(p.x - sp.x, p.z - sp.z).length(), r + PLAYER_R, "spawn %s is clear of %s" % [sp, p])
		var zone: AABB = HeistScript.VAN_ZONE
		var zr := Rect2(zone.position.x, zone.position.z, zone.size.x, zone.size.z).grow(r + PLAYER_R)
		assert_false(zr.has_point(Vector2(p.x, p.z)), "the van zone is clear of %s" % p)
		var rack := HeistScript.rack_rect().grow_individual(1.2 + r, 1.0 + r, 1.0 + r, 1.0 + r)  # 1.2 m west: the far row's side
		assert_false(rack.has_point(Vector2(p.x, p.z)), "the tool rack is clear of %s" % p)


## Guards' loops and guests' wanders stay clear of every solid piece on their
## storey (a waypoint in a column would strand them), on every variant.
func test_solids_clear_the_npc_routes() -> void:
	for s in _seeds():
		var lvl := _mansion(s)
		var walkers: Array = lvl.heist.get_guards() + lvl.heist.get_civilians()
		for w: Node3D in walkers:
			var pts: Array = (w.waypoints if "waypoints" in w else w.wander) as Array
			if pts.size() < 2:
				continue
			for i in pts.size():
				var p0: Vector3 = pts[i]
				var p1: Vector3 = pts[(i + 1) % pts.size()]
				for sol in MansionArchitecture.solids():
					var m := lvl._m(sol[0])
					if _same_floor(m, p0, p1):
						assert_gt(_flat_dist(m, p0, p1), float(sol[1]) + NPC_R, "seed %d %s's route clears the piece at %s" % [s, w.name, sol[0]])
		_free(lvl)


## No solid piece stands in the level's own furniture (bars, buffets, beds,
## loungers, hedges...) on its floor, on any party layout.
func test_solids_clear_the_furniture() -> void:
	for s in [0, 1] + _seeds().slice(1, 6):
		var lvl := _mansion(s)
		var boxes: Array[AABB] = []
		for body: StaticBody3D in lvl.find_children("*", "StaticBody3D", true, false):
			for c in body.get_children():
				if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
					var size: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
					var own := ["StairRail", "Planter", "Chimney"].any(func(n: String) -> bool: return str(body.name).begins_with(n))
					if size.y < 3.0 and not own:
						boxes.append(Arch._to_level(lvl, c) * AABB(-size / 2.0, size))
		for sol in MansionArchitecture.solids():
			var m := lvl._m(sol[0])
			var r: float = sol[1]
			for b in boxes:
				if b.end.y <= m.y + 0.05 or b.position.y >= m.y + 1.0:
					continue
				var q := Vector2(clampf(m.x, b.position.x, b.end.x), clampf(m.z, b.position.z, b.end.z))
				assert_gt(q.distance_to(Vector2(m.x, m.z)), r, "seed %d: the piece at %s keeps out of the box at %s" % [s, sol[0], b])
		_free(lvl)


## Every guard can still walk every leg of his loop, and every guest and staff
## member every leg of their wander (the navmesh routes round the new solids).
func test_npcs_still_walk() -> void:
	for s in _seeds().slice(0, 8):
		var lvl := _mansion(s)
		var map: RID = lvl.get_world_3d().navigation_map
		var it0 := NavigationServer3D.map_get_iteration_id(map)
		for i in 240:
			await get_tree().physics_frame
			var porch := lvl._m(Vector3(-6, MansionLevel.Y1, -24))
			if NavigationServer3D.map_get_iteration_id(map) > it0 and NavigationServer3D.map_get_closest_point(map, porch).distance_to(porch) < 1.0:
				break
		await wait_physics_frames(2)
		var walkers: Array = lvl.heist.get_guards() + lvl.heist.get_civilians()
		for w: Node3D in walkers:
			var pts: Array = (w.waypoints if "waypoints" in w else w.wander) as Array
			for i in pts.size():
				var a: Vector3 = pts[i]
				var b: Vector3 = pts[(i + 1) % pts.size()]
				var path := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, a), b, true)
				assert_gt(path.size(), 0, "seed %d %s: a path %s -> %s" % [s, w.name, a, b])
				if path.size() > 0:
					var end: Vector3 = path[path.size() - 1]
					assert_lt(Vector2(end.x - b.x, end.z - b.z).length(), 0.8, "seed %d %s reaches %s from %s" % [s, w.name, b, a])
		_free(lvl)
		await wait_physics_frames(2)


## The shut balcony doors stay doors: room paint skips them (which one is open
## is a clue from the garden).
func test_shut_balcony_doors_are_not_painted() -> void:
	for s in [0, 1]:
		var lvl := _mansion(s)
		var shut := lvl.find_children("BalconyDoor*", "StaticBody3D", true, false)
		assert_eq(shut.size(), 2, "two of three doors shut")
		for b in Arch.wall_boxes(lvl, MansionLevel.Y2):
			for z in [-30.0, -41.0, -52.0]:
				var door := AABB(Vector3(13.95, MansionLevel.Y2 + 0.5, z - 0.5), Vector3(0.1, 2, 1.0))
				assert_false(b.encloses(door), "seed %d: the doorway at z %s is not painted as wall" % [s, z])
		_free(lvl)


## The grand stair's balustrades: outside the stair's 2.4 m (so it stays
## 2.4 m wide to walk up), each on its edge.
func test_stair_rails_leave_the_stair_clear() -> void:
	for x in MansionArchitecture.STAIR_RAIL_X:
		assert_gt(absf(x - 6.0), 1.2, "the rail at x %s is outside the stair" % x)
		assert_lt(absf(x - 6.0), 1.35, "the rail at x %s is on the stair's edge" % x)
	assert_lt(MansionArchitecture.STAIR_RAIL_FROM, -38.6, "the rails start up the stair, clear of its foot")
	var lvl := _mansion(0)
	assert_eq(lvl.find_children("StairRail*", "StaticBody3D", true, false).size(), 2)
	_free(lvl)


## Solids under 1 m are no taller than 0.5 m: none hides a crouched player.
func test_low_solids_stay_low() -> void:
	assert_lte(MansionArchitecture.PLANTER_SIZE.y, 0.5)
	var lvl := _mansion(0)
	for b: StaticBody3D in lvl.find_children("Planter*", "StaticBody3D", true, false):
		var cs := b.get_child(0) as CollisionShape3D
		assert_lte((cs.shape as BoxShape3D).size.y, 0.5, "a planter is low")
	_free(lvl)


## Batch the level as a rendering peer would (tests run headless, where it's
## skipped): the dressing merges, and every door, obstacle, loot bag, NPC and
## breach keeps its own meshes.
func test_batching_spares_everything_interactive() -> void:
	var lvl := _mansion(0)
	var keep := {}
	for n: Node in lvl.find_children("*", "Node3D", true, false):
		if n.get_script() != null or n.has_meta("interact_id") or str(n.name).begins_with("Breach"):
			for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				keep[mi] = true
	assert_gt(keep.size(), 10, "doors, obstacles, loot and people found")
	var got := Arch.batch_static(lvl)
	assert_gt(int(got.merged), 100, "the dressing merges")
	assert_eq(lvl.find_children("Mansard*", "MeshInstance3D", true, false).size(), 0, "the mansard merged")
	for mi: MeshInstance3D in keep:
		assert_true(is_instance_valid(mi) and mi.is_inside_tree(), "an interactive mesh survives batching")
	_free(lvl)


func test_dressing_is_visual_and_the_pieces_are_there() -> void:
	for s in [0, 1]:
		var lvl := _mansion(s)
		for n in ["Mansard*", "Dormer*", "Window*", "Cornice*", "Pilaster*", "Balustrade*", "MezzBalustrade*", "Portico*",
				"Coffers*", "Chandelier*", "StairBalustrade*", "Checker*", "Paint*", "Arch*", "GableRoof*", "HipRoof*",
				"Pergola*", "Flowers*", "Pavement*", "PoolDress*"]:
			var found := lvl.find_children(n, "MeshInstance3D", true, false)
			assert_gt(found.size(), 0, "seed %d: the mansion has %s" % [s, n])
			for mi in found:
				var on: Node = mi.get_parent()
				if str(on.name).begins_with("Breach"):
					continue
				assert_false(on is CollisionObject3D, "%s is visual only" % mi.name)
		for pair in [["PorticoColumn*", MansionArchitecture.PORTICO_COLUMNS.size()], ["BalconyColumn*", MansionArchitecture.BALCONY_COLUMNS.size()],
				["BallroomColumn*", MansionArchitecture.BALLROOM_COLUMNS.size()], ["EngagedColumn*", MansionArchitecture.ENGAGED_COLUMNS.size()],
				["Topiary*", MansionArchitecture.TOPIARY.size()], ["Chimney*", MansionArchitecture.CHIMNEYS.size()]]:
			assert_eq(lvl.find_children(pair[0], "StaticBody3D", true, false).size(), pair[1], "seed %d: %s" % [s, pair[0]])
		_free(lvl)


## Visual dressing over walking height only where it's thin: the chandelier and
## the coffers hang out of reach, even from the grand stair.
func test_overhead_dressing_is_out_of_reach() -> void:
	var lvl := _mansion(0)
	for n in ["Chandelier*", "Coffers*", "Pergola*", "Vines*"]:
		for mi: MeshInstance3D in lvl.find_children(n, "MeshInstance3D", true, false):
			var box := mi.global_transform * mi.get_aabb()
			var floor_y := MansionLevel.Y1 if n != "Pergola*" and n != "Vines*" else 0.0
			assert_gt(box.position.y - floor_y, 2.75, "%s is above a jumping head (%.2f)" % [n, box.position.y])
	_free(lvl)


func _mansion(layout_seed: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("mansion")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _free(lvl: Level) -> void:
	var h: Node = lvl.heist
	h.get_parent().remove_child(h)
	h.free()
