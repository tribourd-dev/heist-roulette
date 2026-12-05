extends GutTest
## The High Street Branch's arrival (#599): the ride's van parks at the kerb
## facing the bank, so the crew steps out of the open back in sight of the front
## door and walks straight to it; a rebuild on a new layout (Play again) gives a
## clean level each time.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## Just behind the van's open back, on the street.
const OUT_OF_THE_BACK := Vector3(0, 0, 6.6)

var heist


func _load(seed: int) -> Level:
	if heist != null:
		_unload()
		await wait_physics_frames(2)
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist.layout_seed = seed
	heist._swap_level("high_street")
	await wait_physics_frames(3)
	return heist.level


func _unload() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	heist = null


func after_all() -> void:
	if heist != null:
		_unload()
	await wait_physics_frames(2)


func test_the_crew_rides_in_the_van() -> void:
	for i in 4:
		var sp := Ride.spawn_point(i)
		assert_true(HeistScript.VAN_CARGO.has_point(sp + Vector3(0, 0.5, 0)), "spawn %d in the cargo" % i)


func test_out_of_the_back_to_the_front_door() -> void:
	for seed in [0, 1, 2, 7]:
		var lvl: Level = await _load(seed)
		var door := HSWaysIn.through(0, "", "HAL")
		var walk := {"path": [OUT_OF_THE_BACK, door[0] + Vector3(0, 0, 0.2), door[0], door[1]]}
		assert_eq(ApproachCheck.blocked_leg(lvl, walk), -1, "seed %d: the van's back to the front door, clear" % seed)
		var space := lvl.get_world_3d().direct_space_state
		var eye := lvl.to_global(lvl._m(OUT_OF_THE_BACK + Vector3(0, 1.6, 0)))
		var at := lvl.to_global(lvl._m(door[0] + Vector3(0, 1.6, 0)))
		var q := PhysicsRayQueryParameters3D.create(eye, at, 1)
		assert_true(space.intersect_ray(q).is_empty(), "seed %d: the front door in sight from the van" % seed)


func test_play_again_rebuilds_clean() -> void:
	var first: Level = await _load(0)
	var regions := (first.nav_regions as Array).size()
	var nodes := first.get_child_count()
	for seed in [1, 0]:
		var lvl: Level = await _load(seed)
		assert_eq((lvl.nav_regions as Array).size(), regions, "seed %d: the same navmesh zones" % seed)
		if seed == 0:  # another layout has other fixtures, so other dressing (#619); the same layout must match
			assert_eq(lvl.get_child_count(), nodes, "seed %d: the same level, nothing left over" % seed)
		assert_eq(lvl.mirrored, seed % 2 == 1)
