extends GutTest
## The Golden Ace's architecture (CasinoArchitecture, the Arch kit's casino
## pass): its solid pieces (the marquee's and porte-cochere's columns, the
## gaming floor's columns, the round roulette table, the palms, lamps and
## planters) keep clear of every way in, the spawn points, the van's zone and
## the tool rack; the vault and its lantern stay off the roof guard's route;
## nothing interactive is batched; the dressing stays visual. (The ways in
## themselves: test_map_approaches.gd.)

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## A player's capsule (player.gd) and ApproachCheck's sweep.
const PLAYER_R := 0.4
const SWEEP_R := ApproachCheck.RADIUS


## [floor point, radius] of every solid street and floor piece (unmirrored).
func _solids() -> Array:
	var out := []
	for c in CasinoArchitecture.MARQUEE_COLUMNS:
		out.append([c, CasinoArchitecture.MARQUEE_R * 1.2])
	for c in CasinoArchitecture.PORCH_COLUMNS:
		out.append([c, CasinoArchitecture.PORCH_R * 1.2])
	for c in CasinoArchitecture.FLOOR_COLUMNS:
		out.append([c, CasinoArchitecture.FLOOR_R * 1.2])
	out.append([CasinoArchitecture.ROULETTE_AT, CasinoArchitecture.ROULETTE_R])
	for t in CasinoArchitecture.PALMS:
		out.append([t, CasinoArchitecture.PALM_R])
	for l in CasinoArchitecture.LAMPS:
		out.append([l, 0.16])
	for p in CasinoArchitecture.PLANTERS:
		out.append([p, Vector2(0.5, 0.5).length()])
	return out


func _flat_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var p2 := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ab := b2 - a2
	var t := 0.0 if ab.length_squared() < 1e-6 else clampf((p2 - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p2.distance_to(a2 + ab * t)


func test_solids_clear_the_ways_in() -> void:
	for s in [0, 2, 3, 4, 7]:  # odd seeds are these mirrored; the others pick other variants
		var lvl: Level = CasinoLevel.new()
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


## The floor's columns stand off the guards' and gamblers' routes (a waypoint in
## a column would strand them), on every guard variant.
func test_floor_pieces_clear_the_floor_routes() -> void:
	for s in [0, 2, 3, 4]:
		var lvl := _casino(s)
		var walkers: Array = lvl.heist.get_guards() + lvl.heist.get_civilians()
		for w: Node in walkers:
			var pts: Array = w.waypoints if "waypoints" in w else w.wander
			if pts.size() < 2:
				continue
			for i in pts.size():
				var p0: Vector3 = pts[i]
				var p1: Vector3 = pts[(i + 1) % pts.size()]
				if absf(p0.y) > 0.5 or absf(p1.y) > 0.5:
					continue
				for sol in [[CasinoArchitecture.ROULETTE_AT, CasinoArchitecture.ROULETTE_R]] + CasinoArchitecture.FLOOR_COLUMNS.map(func(c: Vector3) -> Array: return [c, CasinoArchitecture.FLOOR_R * 1.2]):
					var at: Vector3 = sol[0]
					var m := lvl._m(at)
					assert_gt(_flat_dist(m, p0, p1), float(sol[1]) + 0.45, "seed %d %s's route clears the piece at %s" % [s, w.name, at])
		_free(lvl)


## The vault and the lantern on the roof: off the roof guard's route.
func test_vault_clears_the_roof_patrol() -> void:
	var lvl := _casino(_seed_with_roof_guard())
	var guard: Node = null
	for g in lvl.heist.get_guards():
		if g.name == "GuardRoof":
			guard = g
	assert_not_null(guard, "the roof guard's variant")
	if guard != null:
		var pts: Array = guard.waypoints
		var v := CasinoArchitecture.VAULT
		for i in pts.size():
			var p0: Vector3 = pts[i]
			var p1: Vector3 = pts[(i + 1) % pts.size()]
			for t in 21:
				var p := p0.lerp(p1, t / 20.0)
				var u := lvl._m(p)
				assert_false(v.grow(0.45).has_point(Vector2(u.x, u.z)), "the roof guard's route at %s keeps off the vault" % p)
	_free(lvl)


func _seed_with_roof_guard() -> int:
	var probe := CasinoLevel.new()
	var s := 0
	while true:
		probe.built_seed = s
		if probe.choice("posts", 3) == 2:
			break
		s += 1
	probe.free()
	return s


func test_vault_closes_the_dome() -> void:
	for s in [0, 1]:
		var lvl := _casino(s)
		await wait_physics_frames(2)
		var space := lvl.get_world_3d().direct_space_state
		var c := Vector3(-6.5, 0, -7.5)
		var q := PhysicsRayQueryParameters3D.create(lvl._m(c + Vector3(0, CasinoLevel.TOP + 6, 0)), lvl._m(c + Vector3(0, CasinoLevel.TOP - 0.5, 0)), 1)
		var hit := space.intersect_ray(q)
		assert_false(hit.is_empty(), "seed %d: something over the atrium" % s)
		if not hit.is_empty():
			assert_eq(str(hit.collider.name).left(5), "Vault", "seed %d: the vault" % s)
			assert_gt(hit.position.y, CasinoLevel.TOP + 1.0, "seed %d: the vault rises over the roof" % s)
		_free(lvl)


## Batch the level as a rendering peer would (tests run headless, where it's
## skipped): the dressing merges, and every door, obstacle, loot bag, NPC and
## breach keeps its own meshes.
func test_batching_spares_everything_interactive() -> void:
	var lvl := _casino(0)
	var keep := {}
	for n: Node in lvl.find_children("*", "Node3D", true, false):
		if n.get_script() != null or n.has_meta("interact_id") or str(n.name).begins_with("Breach"):
			for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				keep[mi] = true
	assert_gt(keep.size(), 10, "doors, obstacles, loot and people found")
	var dressing := lvl.find_children("Marquee*", "MeshInstance3D", true, false).size()
	var got := Arch.batch_static(lvl)
	assert_gt(int(got.merged), 100, "the dressing merges")
	assert_eq(lvl.find_children("Marquee*", "MeshInstance3D", true, false).size(), 0, "the marquee (%d meshes) merged" % dressing)
	for mi: MeshInstance3D in keep:
		assert_true(is_instance_valid(mi) and mi.is_inside_tree(), "an interactive mesh survives batching")
	var glass := lvl.find_children("VaultGlass*", "MeshInstance3D", true, false)
	assert_eq(glass.size(), 1, "the vault's see-through glass stays its own mesh")
	_free(lvl)


func test_dressing_is_visual_and_the_pieces_are_there() -> void:
	var lvl := _casino(0)
	for n in ["Marquee*", "Window*", "Cornice*", "Band*", "Pilaster*", "Checker*", "Paint*", "BarDress*", "Chandelier*",
			"VaultGlass*", "VaultRibs*", "AceCard*", "GableRoof*", "Pavement*", "Arch*"]:
		var found := lvl.find_children(n, "MeshInstance3D", true, false)
		assert_gt(found.size(), 0, "the casino has %s" % n)
		for mi in found:
			var on: Node = mi.get_parent()
			if str(on.name).begins_with("Breach"):
				continue
			assert_false(on is CollisionObject3D, "%s is visual only" % mi.name)
	assert_eq(lvl.find_children("MarqueeColumn*", "StaticBody3D", true, false).size(), CasinoArchitecture.MARQUEE_COLUMNS.size())
	assert_eq(lvl.find_children("PorchColumn*", "StaticBody3D", true, false).size(), CasinoArchitecture.PORCH_COLUMNS.size())
	assert_eq(lvl.find_children("FloorColumn*", "StaticBody3D", true, false).size(), CasinoArchitecture.FLOOR_COLUMNS.size())
	assert_eq(lvl.find_children("Palm*", "StaticBody3D", true, false).size(), CasinoArchitecture.PALMS.size())
	var roulette := lvl.find_children("Roulette*", "StaticBody3D", true, false)
	assert_eq(roulette.size(), 1)
	if roulette.size() == 1:
		var cs := roulette[0].get_child(0) as CollisionShape3D
		assert_true(cs.shape is CylinderShape3D, "the roulette table is round")
	var marquee := lvl.find_child("MarqueeName", true, false) as Label3D
	assert_not_null(marquee)
	if marquee != null:
		assert_eq(marquee.text, "The Golden Ace", "a translation key: the Label3D translates it")
	_free(lvl)


func _casino(layout_seed: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("casino")
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _free(lvl: Level) -> void:
	var h: Node = lvl.heist
	h.get_parent().remove_child(h)
	h.free()
