extends GutTest
## Mission reachability (Phase 4), on every target and both layouts (seed 0,
## and an odd seed = mirrored):
## - every loot item and obstacle stands within reach of walkable floor (not
##   inside a wall, on a roof or off the map), and the van is reachable from
##   the street;
## - every guard can walk his whole patrol loop on the navmesh (a broken loop
##   is a guard walking into a wall: K11).
## Players move by physics, not the navmesh, and some rooms (the casino count
## room) are deliberately navmesh islands guards never enter, so loot isn't
## required to be connected to the street.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const START := Vector3(0, 0, 3)  # the street, just south of every building
const REACH := 2.6  # player.gd INTERACT_REACH
## A patrol leg may end this far short of its waypoint: the navmesh stops an
## agent radius (0.5 m) from walls and props, and the guard counts a waypoint
## reached within 0.6 m (it slides the rest of the way along the obstacle).
## Voxels don't mirror exactly, so a waypoint by a prop sits ~1.0 m out on one
## layout and a little less on the other.
const LEG_SLACK := 1.25


func _build(id: String, layout_seed: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level(id)
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


## Distance from `to` to where a walk from `from` along the navmesh can get.
func _gap(lvl: Level, to: Vector3, from_point := START) -> float:
	var map: RID = lvl.get_world_3d().navigation_map
	var from := NavigationServer3D.map_get_closest_point(map, from_point)
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	if path.is_empty():
		return INF
	var end: Vector3 = path[path.size() - 1]
	if not Storey.same(end, to):
		return INF  # ends on another storey, right above or below it (#259 rev. 2)
	return Vector2(end.x - to.x, end.z - to.z).length()


func _check_level(id: String, layout_seed: int) -> void:
	var lvl := _build(id, layout_seed)
	# Let the navigation server pick up the new region (querying earlier is an
	# engine error): wait until the street is on the map.
	var map: RID = lvl.get_world_3d().navigation_map
	# The map syncs asynchronously: the previous test's level can still be on it
	# for a frame or two (and the street from it passes the check below). Wait for
	# a sync after this build, so only this layout's navmesh is there (#259:
	# the mirrored bank's patrol was measured against the unmirrored one's walls).
	# The unit tests' maps are synchronous (tests/nav_sync.gd, #542): one is enough.
	var it0 := NavigationServer3D.map_get_iteration_id(map)
	for i in 90:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > it0 				and NavigationServer3D.map_get_closest_point(map, START).distance_to(START) < 1.0:
			break
	var where := "%s seed %d" % [id, layout_seed]
	for b in lvl.bags:
		var gap := _to_floor(map, b.global_position)
		assert_lt(gap, REACH, "%s: loot %s within reach of the floor (%.2f m)" % [where, b.name, gap])
	for key in lvl.obstacles:
		var o: Node3D = lvl.obstacles[key]
		var gap := _to_floor(map, o.global_position)
		assert_lt(gap, REACH, "%s: obstacle %s within reach of the floor (%.2f m)" % [where, key, gap])
	assert_lt(_gap(lvl, lvl.van_door.global_position), REACH, "%s: the van" % where)
	assert_gt(lvl.bags.size(), 0, "%s: has loot to check" % where)
	assert_gt(lvl.obstacles.size(), 0, "%s: has obstacles to check" % where)
	var legs := 0
	for g in lvl.guards:
		var n: int = g.waypoints.size()
		for i in n:
			var a: Vector3 = g.waypoints[i]
			var b: Vector3 = g.waypoints[(i + 1) % n]
			var gap := _gap(lvl, b, a)
			assert_lt(gap, LEG_SLACK, "%s: %s can walk %s -> %s (ends %.2f m short)" % [where, g.name, a, b, gap])
			legs += 1
	assert_gt(legs, 0, "%s: walked some patrol legs" % where)


## Flat distance from `p` to the nearest walkable floor.
func _to_floor(map: RID, p: Vector3) -> float:
	# On its own storey: a desk upstairs is measured against the upstairs floor.
	var q := NavigationServer3D.map_get_closest_point(map, Vector3(p.x, Storey.y(Storey.of(p.y - 1.0)), p.z))
	return Vector2(q.x - p.x, q.z - p.z).length()


# One layout per test: each gets a fresh tree and navigation map.
func test_bank() -> void:
	await _check_level("bank", 0)


func test_bank_mirrored() -> void:
	await _check_level("bank", 1)


func test_jewelry() -> void:
	await _check_level("jewelry", 0)


func test_jewelry_mirrored() -> void:
	await _check_level("jewelry", 1)


func test_casino() -> void:
	await _check_level("casino", 0)


func test_casino_mirrored() -> void:
	await _check_level("casino", 1)


func test_depot() -> void:
	await _check_level("depot", 0)


func test_depot_mirrored() -> void:
	await _check_level("depot", 1)


## The depot's roving guard on its other posts (#259): the basement and the roofs.
func _depot_seed(post: int) -> int:
	for s in range(2, 200, 2):
		var lvl: DepotLevel = Levels.create("depot")
		lvl.built_seed = s
		var ok := lvl.roving_post() == post
		lvl.free()
		if ok:
			return s
	return -1


func test_depot_basement_post() -> void:
	await _check_level("depot", _depot_seed(1))


func test_depot_roof_post() -> void:
	await _check_level("depot", _depot_seed(2) + 1)


func test_chemical() -> void:
	await _check_level("chemical", 0)


func test_chemical_mirrored() -> void:
	await _check_level("chemical", 1)


func test_chemical_other_patrol() -> void:
	await _check_level("chemical", 2)  # the yard guard's other route, the lane gate


func test_museum() -> void:
	await _check_level("museum", 0)


func test_museum_mirrored() -> void:
	await _check_level("museum", 1)


func test_museum_variant() -> void:
	await _check_level("museum", 2)


func test_mansion() -> void:
	await _check_level("mansion", 0)


func test_mansion_mirrored() -> void:
	await _check_level("mansion", 1)


func test_mansion_other_rooms() -> void:
	await _check_level("mansion", 2)


func test_marina() -> void:
	await _check_level("marina", 0)


func test_marina_mirrored() -> void:
	await _check_level("marina", 1)


func test_marina_variant() -> void:
	await _check_level("marina", 2)


func test_training() -> void:
	await _check_level("training", 0)
