extends GutTest
## Lumière Jewellers' architecture (JewelryArchitecture): its solid pieces
## (street trees and lamps, lane lamps, chimneys, the water tank's legs, the
## hatch kiosk's posts) keep clear of every way in (every layout), the guards'
## routes (every third post), the spawn points, the van's zone and the tool
## rack; the kiosk clears the hatch lid open or shut; the facades and interiors
## stay visual; nothing interactive is batched.
## (The ways in themselves: test_map_approaches.gd.)

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const HatchScript := preload("res://scripts/gameplay/obstacles/hatch.gd")
## A player's capsule (player.gd), a guard's, and ApproachCheck's sweep.
const PLAYER_R := 0.4
const GUARD_R := 0.4
const SWEEP_R := ApproachCheck.RADIUS
## Layout options whose values change the ways in or the guards: [name, count].
const OPTIONS: Array = [["strongroom", 3], ["stair", 2], ["posts", 3]]


## [floor point, radius] of every solid piece on the ground (unmirrored).
func _ground_solids() -> Array:
	var out := []
	for t in JewelryArchitecture.STREET_TREES:
		out.append([t, 0.2])
	for l in JewelryArchitecture.STREET_LAMPS + JewelryArchitecture.LANE_LAMPS:
		out.append([l, 0.16])
	return out


## [floor point, radius] of every solid piece on the roof (unmirrored).
func _roof_solids() -> Array:
	var out := []
	for c: Array in JewelryArchitecture.CHIMNEYS:
		var size: Vector2 = c[1]
		out.append([c[0], size.length() / 2.0])
	var t := JewelryArchitecture.TANK_AT
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append([t + Vector3(sx, 0, sz) * JewelryArchitecture.TANK_LEG, JewelryArchitecture.LEG_R])
	for p in JewelryArchitecture.KIOSK_POSTS:
		out.append([p, JewelryArchitecture.KIOSK_R])
	return out


## A seed whose layout has choice `n` (of `count`) = `v`: seed 0 first, then up.
func _seed_with(n: String, count: int, v: int) -> int:
	var probe := JewelryLevel.new()
	var s := 0
	while s < 500:
		probe.built_seed = s
		if probe.choice(n, count) == v:
			break
		s += 2  # even: odd seeds are the same layouts mirrored
	probe.free()
	return s


## Seeds covering every value of every option in OPTIONS (seed 0 included).
func _seeds() -> Array[int]:
	var out: Array[int] = [0]
	for o: Array in OPTIONS:
		for v in int(o[1]):
			var s := _seed_with(o[0], o[1], v)
			assert_lt(s, 500, "a seed with %s = %d" % [o[0], v])
			if not s in out:
				out.append(s)
	return out


func _flat_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var p2 := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ab := b2 - a2
	var t := 0.0 if ab.length_squared() < 1e-6 else clampf((p2 - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p2.distance_to(a2 + ab * t)


## Does the leg a-b (x/z), swept by `r`, touch `rect`? (Sampled every 5 cm.)
## Each leg (two points on the same floor `y`) of every way in, for every layout.
func _legs(y: float) -> Array:
	var out := []
	for s in _seeds():
		var lvl := JewelryLevel.new()
		lvl.built_seed = s
		var aps := lvl.approaches()
		lvl.free()
		for a in aps:
			var path: Array = a.path
			for i in range(1, path.size()):
				var p0 := ApproachCheck.point_of(path[i - 1])
				var p1 := ApproachCheck.point_of(path[i])
				if absf(p0.y - y) < 0.5 and absf(p1.y - y) < 0.5:
					out.append([s, a.id, i, p0, p1])
	return out


func test_ground_solids_clear_the_ways_in() -> void:
	var legs := _legs(0.0)
	assert_gt(legs.size(), 20, "ground legs found")
	for leg in legs:
		for sol in _ground_solids():
			assert_gt(_flat_dist(sol[0], leg[3], leg[4]), float(sol[1]) + SWEEP_R,
				"seed %d %s leg %d clears the piece at %s" % [leg[0], leg[1], leg[2], sol[0]])


func test_roof_solids_clear_the_roof_way_in() -> void:
	var legs := _legs(JewelryLevel.TOP)
	assert_gt(legs.size(), 2, "roof legs found")
	for leg in legs:
		for sol in _roof_solids():
			assert_gt(_flat_dist(sol[0], leg[3], leg[4]), float(sol[1]) + SWEEP_R,
				"seed %d %s leg %d clears the roof piece at %s" % [leg[0], leg[1], leg[2], sol[0]])


func test_solids_clear_the_guards_routes() -> void:
	var seeds: Array[int] = []
	for v in 3:  # every third post: the basement, the roof, the lane
		seeds.append(_seed_with("posts", 3, v))
	for v in 2:  # both shop routes
		seeds.append(_seed_with("guards", 2, v))
	for s in seeds:
		var lvl := _jewelry(s)
		for g in lvl.guards:
			var pts: Array[Vector3] = []
			for w: Vector3 in g.waypoints:
				pts.append(lvl._m(w))  # unmirror (a no-op on even seeds)
			for i in pts.size():
				var a := pts[i]
				var b := pts[(i + 1) % pts.size()]
				if absf(a.y - b.y) > 0.5:
					continue
				var sols := _ground_solids() if absf(a.y) < 0.5 else (_roof_solids() if absf(a.y - JewelryLevel.TOP) < 0.5 else [])
				for sol in sols:
					assert_gt(_flat_dist(sol[0], a, b), float(sol[1]) + GUARD_R, "seed %d %s's leg %s-%s clears %s" % [s, g.name, a, b, sol[0]])
		_free(lvl)
		await wait_physics_frames(1)


func test_solids_clear_spawns_van_and_rack() -> void:
	for sol in _ground_solids():
		var p: Vector3 = sol[0]
		var r: float = sol[1]
		for sp in HeistScript.SPAWN_POINTS:
			assert_gt(Vector2(p.x - sp.x, p.z - sp.z).length(), r + PLAYER_R, "spawn %s is clear of %s" % [sp, p])
		var zone: AABB = HeistScript.VAN_ZONE
		var zr := Rect2(zone.position.x, zone.position.z, zone.size.x, zone.size.z).grow(r + PLAYER_R)
		assert_false(zr.has_point(Vector2(p.x, p.z)), "the van zone is clear of %s" % p)
		var rack := HeistScript.rack_rect().grow_individual(1.2 + r, 1.0 + r, 1.0 + r, 1.0 + r)  # 1.2 m west: the far row's side
		assert_false(rack.has_point(Vector2(p.x, p.z)), "the tool rack is clear of %s" % p)


## The kiosk over the roof hatch: its roof above the lid's whole swing, its
## posts off the hole and off the open lid, and the hatch still reachable from
## every side (no walls: as exposed as it was).
func test_kiosk_clears_the_hatch() -> void:
	var hole := JewelryLevel.HOLE_HATCH
	var r := Rect2(hole.position.x, hole.position.z, hole.size.x, hole.size.z)
	# The lid swings up round its north edge, past upright by up to 15 degrees.
	var lid := hole.size.z
	var open := Rect2(r.position.x, r.position.y - lid * sin(deg_to_rad(15.0)) - 0.05, r.size.x, lid * sin(deg_to_rad(15.0)) + 0.05)
	assert_gt(JewelryArchitecture.KIOSK_H - 0.16, lid + 0.1, "the fascia under the kiosk's roof clears the lid")
	for p in JewelryArchitecture.KIOSK_POSTS:
		var pr := Rect2(p.x, p.z, 0, 0).grow(JewelryArchitecture.KIOSK_R)
		assert_false(pr.intersects(r.grow(0.2)), "post %s is off the hole" % p)
		assert_false(pr.intersects(open.grow(0.2)), "post %s is off the open lid" % p)
	# Between the posts each side leaves a player's width (and more) open.
	var xs := [JewelryArchitecture.KIOSK_POSTS[0].x, JewelryArchitecture.KIOSK_POSTS[1].x]
	assert_gt(absf(xs[1] - xs[0]) - 2.0 * JewelryArchitecture.KIOSK_R, 2.0 * PLAYER_R + 1.0, "wide open between the posts")
	var lvl := _jewelry(0)
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	var c := r.get_center()
	for from in [Vector2(c.x, r.position.y - 1.5), Vector2(r.position.x - 1.5, c.y), Vector2(r.end.x + 1.5, c.y), Vector2(c.x, r.end.y + 1.5)]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(from.x, JewelryLevel.TOP + 1.2, from.y), Vector3(c.x, JewelryLevel.TOP + 1.2, c.y), 1)
		assert_true(space.intersect_ray(q).is_empty(), "nothing walls the hatch off from %s" % from)
	_free(lvl)


func test_dressing_is_visual_and_the_pieces_are_there() -> void:
	var lvl := _jewelry(0)
	for n in ["LumiereSkin*", "TailorBrick*", "Window*", "Cornice*", "Band*", "Pilaster*", "Checker*", "Border*", "Paint*",
			"Plinths*", "Oriel*", "Quoins*", "FireIron*", "FireRailing*", "WaterTank*", "Rivets*", "Panelling*", "Pegboard*",
			"TaskLamps*", "Awning*", "WallLantern*", "FenceBattens*", "KioskFascia*", "GableRoof*", "PilasterGold*", "Rug*"]:
		var found := lvl.find_children(n, "MeshInstance3D", true, false)
		assert_gt(found.size(), 0, "the jeweller's has %s" % n)
		for mi in found:
			var on: Node = mi.get_parent()
			if str(on.name).begins_with("Breach"):
				continue
			assert_false(on is CollisionObject3D, "%s is visual only" % mi.name)
	var names := []
	for l in lvl.find_children("Sign*", "Label3D", true, false):
		names.append((l as Label3D).text)
	assert_has(names, "Lumière Jewellers", "the name over the yard (a translation key)")
	assert_has(names, "Fitwell & Sons, Tailors", "the painted sign on the alley")
	_free(lvl)


## The fire escape's landings keep their railing colliders; only the plain
## boxes are swapped for iron.
func test_fire_escape_railings_keep_their_colliders() -> void:
	var lvl := _jewelry(1)
	var n := 0
	for body in lvl._nav.get_children():
		if body is StaticBody3D and str(body.name).begins_with("Railing") and lvl._m((body as Node3D).position).x > 11.8:
			n += 1
			assert_true((body.get_child(0) as CollisionShape3D).shape is BoxShape3D, "%s still collides" % body.name)
			for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", false, false):
				assert_false(mi.visible, "%s's plain box is hidden" % body.name)
	assert_eq(n, 6, "the fire escape's six railings")
	_free(lvl)


## Batch the level as a rendering peer would (tests run headless, where it's
## skipped): the dressing merges, and every door, obstacle, loot bag, NPC and
## breach keeps its own meshes.
func test_batching_spares_everything_interactive() -> void:
	var lvl := _jewelry(0)
	var keep := {}
	for n: Node in lvl.find_children("*", "Node3D", true, false):
		if n.get_script() != null or n.has_meta("interact_id") or str(n.name).begins_with("Breach"):
			for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				keep[mi] = true
	assert_gt(keep.size(), 10, "doors, obstacles, loot and people found")
	var got := Arch.batch_static(lvl)
	assert_gt(int(got.merged), 200, "the dressing merges")
	assert_eq(lvl.find_children("Rivets*", "MeshInstance3D", true, false).size(), 0, "the rivets merged")
	for mi: MeshInstance3D in keep:
		assert_true(is_instance_valid(mi) and mi.is_inside_tree(), "an interactive mesh survives batching")
	_free(lvl)


func _jewelry(layout_seed: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("jewelry")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _free(lvl: Level) -> void:
	var h: Node = lvl.heist
	h.get_parent().remove_child(h)
	h.free()
