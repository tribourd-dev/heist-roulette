extends GutTest
## High Street's guards (#614; spec section 1: ten on Normal): every patrol
## point stands on the navmesh and each leg of every round is walkable, on
## layouts 0 and 1 (mirrored); every route into the vault passes through
## guarded rooms (none unguarded); every storey has a round; crew-size scaling
## sends the roof, the yard and the offices home for small crews (on the
## host's heist start too); every room is on the navmesh from a round; Hard
## builds eleven; the checkpoint guard is HSLayers' (one of him, his key on him).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## How close (m) a walked path must end to its waypoint.
const REACH := 0.6
## The fewest of a route's steps that must be in a room some round walks through.
const GUARDED_STEPS := 3


func test_ten_on_normal_and_scaling() -> void:
	assert_eq(HSPopulation.planned_guards("normal", 4), 10, "ten guards for four players (spec)")
	assert_eq(HSPopulation.planned_guards("normal", 3), 9, "three: the roof stays home")
	assert_eq(HSPopulation.planned_guards("normal", 2), 7, "two: the yard and the offices too")
	assert_eq(HSPopulation.planned_guards("hard", 4), 11, "Hard: a second hall guard")


func test_every_storey_has_a_round() -> void:
	var storeys := {}
	for g: Dictionary in HSPopulation.GUARDS:
		for p: Vector3 in g.route:
			storeys[Storey.of(p.y)] = true
	for k in range(HSRooms.LOWEST, HSRooms.HIGHEST + 1):
		if k in MINE_ONLY_STOREYS:
			continue
		assert_true(storeys.has(k), "storey %d has a guard" % k)


## Storeys that are only the forgotten mine (#830: B3, nobody knows it's there).
const MINE_ONLY_STOREYS := [-3]


func test_no_route_unguarded() -> void:
	# Four players: at least GUARDED_STEPS of every route's steps in guarded
	# rooms; two (fewer guards, by design): at least one. The Night Shift
	# (#830) goes under the guards, down the forgotten mine: its danger is the
	# drill, heard on the rounds upstairs (HSVaultFloor), so it is held to that.
	for crew: int in [4, 2]:
		var guarded := _rooms_on_rounds(crew)
		for s in [0, 1, 2, 7]:
			for r: Dictionary in HSVaultRoutes.routes_for_seed(s):
				if r.id == "night_shift":
					continue
				var n := 0
				for st: Dictionary in r.steps:
					if st.room in guarded:
						n += 1
				assert_gte(n, GUARDED_STEPS if crew >= 4 else 1, "crew %d seed %d %s: %d of its steps in guarded rooms" % [crew, s, r.id, n])


func test_the_drill_under_the_vault_reaches_the_rounds() -> void:
	var c := HSMineBreach.BREACH.get_center()
	var top := Vector3(c.x, Storey.y(-2), c.y)
	for crew: int in [4, 2]:
		var hum := 0
		var red := 0
		for g: Dictionary in HSPopulation.GUARDS:
			if g.get("crew", 0) > crew:
				continue
			for p: Vector3 in g.route:
				if Storey.hears(top, p, HSVaultFloor.ABOVE_HUM_RADIUS):
					hum += 1
				if Storey.hears(top, p, HSVaultFloor.ABOVE_RED_RADIUS):
					red += 1
		assert_gt(hum, 0, "crew %d: a round hears the drill running" % crew)
		assert_gt(red, hum, "crew %d: more hear it bucking" % crew)


## The rooms no round walks through, by design (HSPopulation's doc): behind
## the vault's layers, the café next door and its cellar, the forgotten mine
## (#830) and the stairs (rounds cross them between storeys).
const UNPATROLLED := ["GTH", "VLT", "BOX", "CAF", "CAK", "FRZ", "BIN", "CFU", "CEL", "MIN", "TUN", "HED", "INC", "DRF", "UVL", "STE", "SS1",
	"SST", "SST2", "BLK", "DST"]
## Rooms no guard walks to: under the café freezer's hatch (a ladder, #823), the
## crawl-only coal tunnel and the mine on down under the vault (#830); the café's shut upper storey.
const CRAWL_ONLY := ["CEL", "MIN", "TUN", "HED", "INC", "DRF", "UVL", "CFU"]
## Stair rooms: their centres are on the flight; the landings are the rooms beside them.
const STAIRS := ["STE", "SS1", "SST", "SST2", "BLK", "DST"]


func test_every_room_on_a_round_or_by_design() -> void:
	var guarded := _rooms_on_rounds(4)
	for r: Dictionary in HSRooms.ROOMS:
		if r.kind == HSRooms.VOID or r.code in UNPATROLLED:
			continue
		assert_true(guarded.has(r.code), "%s (%s) on a round" % [r.code, r.name])


func test_rounds_on_the_navmesh() -> void:
	for s in [0, 1]:
		var heist = _build(s)
		var lvl: HighStreetLevel = heist.level
		var map: RID = await NavSettle.own_map(lvl)
		var probe := lvl.to_global(lvl._m(Vector3(-10, 0, 12)))
		for i in 300:
			if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, probe).distance_to(probe) < 1.0:
				break
			await get_tree().physics_frame
		assert_eq(lvl.guards.size(), 10, "seed %d: ten guards built" % s)
		var names: Array[String] = []
		for g in lvl.guards:
			names.append(str(g.name))
		assert_eq(names.count("CheckpointGuard"), 1, "one checkpoint guard (HSLayers')")
		assert_eq(lvl.guards[names.find("CheckpointGuard")].get_meta("carries", ""), "day_gate_key", "his key, for a frisk")
		for g: Dictionary in HSPopulation.GUARDS:
			if g.get("hard", false):
				continue
			var pts: Array = g.route
			for i in pts.size():
				var a := lvl.to_global(lvl._m(pts[i]))
				var q := NavigationServer3D.map_get_closest_point(map, a)
				assert_lt(q.distance_to(a), REACH, "seed %d %s point %d %s: on the navmesh (nearest %s)" % [s, g.name, i, pts[i], q])
				var b := lvl.to_global(lvl._m(pts[(i + 1) % pts.size()]))
				var path := NavigationServer3D.map_get_path(map, a, b, true)
				var end: Vector3 = path[-1] if path.size() > 0 else a
				assert_lt(end.distance_to(b), REACH, "seed %d %s leg %d: walkable (ends at %s)" % [s, g.name, i, end])
		# Every room a guard could be sent to (an alarm, a noise): reachable
		# from the hall guard's post.
		var hall := lvl.to_global(lvl._m(HSPopulation.GUARDS[0].route[0]))
		for r: Dictionary in HSRooms.ROOMS:
			if r.kind == HSRooms.VOID or r.code in CRAWL_ONLY or r.code in STAIRS:
				continue
			var cg := lvl.to_global(lvl._m(HSRoomRoles.centre(r.code)))
			var near := NavigationServer3D.map_get_closest_point(map, cg)
			var path := NavigationServer3D.map_get_path(map, hall, near, true)
			var end: Vector3 = path[-1] if path.size() > 0 else hall
			assert_lt(end.distance_to(near), REACH, "seed %d %s reachable by a guard (ends at %s)" % [s, r.code, end])
		await _free(heist)
		NavigationServer3D.free_rid(map)


func test_hard_builds_eleven() -> void:
	var heist = _build(1, "hard")
	var lvl: HighStreetLevel = heist.level
	assert_eq(lvl.guards.size(), 11)
	assert_eq(str(lvl.guards[-1].name), "GuardHall2")
	await _free(heist)


func test_the_host_applies_the_crew_at_the_start() -> void:
	var heist = _build(0)
	var lvl: HighStreetLevel = heist.level
	heist.crew_size = 3
	heist.heist_started.emit()
	var off: Array[String] = []
	for g in lvl.guards:
		if g.off_duty:
			off.append(str(g.name))
	assert_eq(off, ["GuardRoof"] as Array[String], "three players: the roof stays home")
	await _free(heist)


func test_crew_of_two_sends_three_home() -> void:
	var heist = _build(0)
	var lvl: HighStreetLevel = heist.level
	lvl.population.apply_crew(2)
	var off: Array[String] = []
	for g in lvl.guards:
		if g.off_duty:
			off.append(str(g.name))
	off.sort()
	assert_eq(off, ["GuardOffices", "GuardRoof", "GuardYard"] as Array[String])
	lvl.population.apply_crew(4)
	for g in lvl.guards:
		assert_false(g.off_duty, "%s back for a crew of four" % g.name)
	await _free(heist)


## The rooms the rounds stand in: each waypoint's room, and the rooms along the
## straight leg to the next one sampled every metre on the same storey.
func _rooms_on_rounds(crew: int) -> Dictionary:
	var out := {}
	var rounds: Array = []
	for g: Dictionary in HSPopulation.GUARDS:
		if not (g.get("hard", false) or int(g.get("crew", 1)) > crew):
			rounds.append(g.route)
	for lg: Array in HSPopulation.LAYER_GUARDS:
		rounds.append(lg[1])
	for pts: Array in rounds:
		for i in pts.size():
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[(i + 1) % pts.size()]
			out[HSRooms.room_at(Storey.of(a.y), a.x, a.z)] = true
			if Storey.of(a.y) != Storey.of(b.y):
				continue
			var n := int(a.distance_to(b))
			for t in n:
				var p := a.lerp(b, float(t) / maxf(1.0, n))
				out[HSRooms.room_at(Storey.of(p.y), p.x, p.z)] = true
	out.erase("")
	return out


func _build(layout_seed: int, tier := "normal"):
	var heist = HeistScript.new()
	heist.layout_seed = layout_seed
	heist.difficulty = tier
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist._swap_level("high_street")
	return heist


func _free(heist) -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)
