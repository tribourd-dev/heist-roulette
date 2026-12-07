extends GutTest
## High Street's layout pass 2 (#847): the hall reads as a bank hall (the grand
## stair off the front door's axis and clear of the tellers' counter, the
## counter's wall right under the mezzanine's edge, 3 m clear on every main
## path), the thresholds at the back and upstairs (HSDoors: each present, shut,
## opened by its own answers and pushed open from inside, swung open by the
## guards on their rounds), one loud way in again, and the security room walled
## off from the light-well; seed 1 the mirror of seed 0.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## The hall's main paths (unmirrored plan points), each nav-pathed from the front door.
const FRONT := Vector3(-5, 0, 2)
const MAIN := {"the counter": Vector3(-10, 0, -12.6), "the tellers' gate": Vector3(-3, 0, -13), "loans": Vector3(10.5, 0, -6),
	"the glass door": Vector3(7, 0, -16.5), "the grand stair's foot": Vector3(-6.5, 0, -8)}
## The least clear width along a main path (m), away from the doorways themselves.
const CLEAR := 3.0
const NEAR_DOOR := 1.2

var heist
var lvl: HighStreetLevel
var me: Node3D


func _load(layout_seed: int) -> void:
	if heist != null:
		_unload()
		await wait_physics_frames(2)
	heist = HeistScript.new()
	heist.layout_seed = layout_seed
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	me = Node3D.new()
	me.name = str(multiplayer.get_unique_id())
	players.add_child(me)
	heist._swap_level("high_street")
	lvl = heist.level
	await wait_physics_frames(3)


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


# --- The hall (pure) ---------------------------------------------------------------------------

## The grand stair's footprint in plan: its flight, its balustrades and its newels.
func _stair_rect() -> Rect2:
	var s: Dictionary = HSHall._stair_spec()
	var lo: Vector3 = s.low
	var hi: Vector3 = s.high
	var half := HSHall.RAIL_OFF + 0.13
	assert_lt(absf(hi.z - lo.z), 0.01, "the flight runs along x")
	return Rect2(minf(lo.x, hi.x) - 0.57, lo.z - half, absf(hi.x - lo.x) + 1.14, half * 2.0)


func test_the_stair_clear_of_the_counter_and_the_door_axis() -> void:
	var r := _stair_rect()
	var counter_front := HSHall.COUNTER_WALL_Z + Level.WALL_T / 2.0 + HSHall.COUNTER_DEPTH
	assert_gte(r.position.y - counter_front, 2.0, "the stair 2 m and more off the tellers' counter (%s)" % r)
	var door := Vector2.ZERO
	for d: Array in HSRooms.DOORS:
		if int(d[0]) == 0 and d[1] == "HAL" and d[2] == "":
			door = d[3]
	var axis := door.x
	assert_gte(minf(absf(r.position.x - axis), absf(r.end.x - axis)), 2.0, "the stair 2 m and more off the front door's axis x %.1f" % axis)
	assert_false(r.position.x < axis and r.end.x > axis, "the stair doesn't cross the door's axis")


func test_the_counter_under_the_mezzanine_edge() -> void:
	# No atrium over the tellers' line: the counter's wall is the atrium's north edge.
	for rect: Rect2 in HSRooms.room("ATR").rects:
		assert_gte(rect.position.y, HSHall.COUNTER_WALL_Z, "the atrium stops at the counter's wall (%s)" % rect)
	var tlr: Rect2 = HSRooms.room("TLR").rects[0]
	assert_eq(tlr.end.y, HSHall.COUNTER_WALL_Z, "the tellers' line ends at the counter's wall")
	assert_eq(HSRooms.room_at(1, -10, HSHall.COUNTER_WALL_Z - 0.5), "MEZ", "the mezzanine's walk over the tellers' line")
	assert_eq(HSRooms.room_at(1, -10, HSHall.COUNTER_WALL_Z + 0.5), "ATR", "the atrium over the queue")
	# The stair lands through the railing's gap round its notch.
	var top: Vector3 = HSHall._stair_spec().high
	assert_eq(HSRooms.room_at(1, top.x - 0.5, top.z), "MEZ", "the stair's top on the mezzanine's walk")
	assert_eq(HSRooms.room_at(1, top.x + 0.5, top.z), "ATR", "the flight in the atrium")


func test_the_base_closes_the_flight_underneath() -> void:
	var p := HSHall.base_points()
	assert_eq(p.size(), 6)
	var s: Dictionary = HSHall._stair_spec()
	assert_lt(p[4].y, float(s.high.y) - 0.1, "the base's top under the landing")
	assert_gt(p[4].y, 3.0, "and closes almost all of it")


# --- The hall (built) ---------------------------------------------------------------------------

func test_hall_main_paths_three_metres_clear() -> void:
	for s in [0, 1]:
		await _load(s)
		var map: RID = await NavSettle.own_map(lvl)
		var probe := lvl.to_global(lvl._m(Vector3(-10, 0, 12)))
		for i in 300:
			if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, probe).distance_to(probe) < 1.0:
				break
			await get_tree().physics_frame
		var space := lvl.get_world_3d().direct_space_state
		var a := NavigationServer3D.map_get_closest_point(map, lvl.to_global(lvl._m(FRONT)))
		for name: String in MAIN:
			var b := NavigationServer3D.map_get_closest_point(map, lvl.to_global(lvl._m(MAIN[name])))
			var path := NavigationServer3D.map_get_path(map, a, b, true)
			assert_gt(path.size(), 1, "seed %d: a path to %s" % [s, name])
			var narrow := 99.0
			var where := Vector3.ZERO
			for k in range(1, path.size()):
				var seg := path[k] - path[k - 1]
				seg.y = 0
				if seg.length() < 0.01:
					continue
				var dir := seg.normalized()
				var side := Vector3(-dir.z, 0, dir.x)
				var t := 0.0
				while t < seg.length():
					var at := path[k - 1] + dir * t
					t += 0.25
					var plan: Vector3 = lvl._m(lvl.to_local(at))
					if plan.z > -NEAR_DOOR or HSRooms.room_at(0, plan.x, plan.z) != "HAL" or absf(plan.x - 12.0) < NEAR_DOOR \
							or absf(plan.z + 18.0) < NEAR_DOOR or (absf(plan.z - HSHall.COUNTER_WALL_Z) < 1.6 and absf(plan.x + 3.0) < 1.5):
						continue
					var w := 0.0
					for sg in [-1.0, 1.0]:
						var o := at + Vector3(0, 0.9, 0)
						var q := PhysicsRayQueryParameters3D.create(o, o + side * sg * 15.0)
						q.collision_mask = 1
						var hit := space.intersect_ray(q)
						w += 15.0 if hit.is_empty() else o.distance_to(hit.position)
					if w < narrow:
						narrow = w
						where = plan
			assert_gte(narrow, CLEAR, "seed %d: the way to %s is %.2f m wide at %s" % [s, name, narrow, where])
		NavigationServer3D.free_rid(map)


func test_the_hall_columns_and_base_built() -> void:
	await _load(0)
	assert_eq(int(HSHall.last_counts.get("columns", 0)), HSHall.COLUMNS.size(), "the columns under the walks")
	assert_true(HSHall.last_counts.get("base", false), "the stair's base")
	var space := lvl.get_world_3d().direct_space_state
	# Under the flight's middle: the base, solid.
	var s: Dictionary = HSHall._stair_spec()
	var mid: Vector3 = (s.low + s.high) / 2.0
	var q := PhysicsPointQueryParameters3D.new()
	q.position = lvl.to_global(lvl._m(Vector3(mid.x, 0.5, mid.z)))
	q.collision_mask = 1
	assert_false(space.intersect_point(q).is_empty(), "nobody walks under the stair")


# --- The doors -----------------------------------------------------------------------------------

func _id() -> int:
	return me.name.to_int()


func _hold(tool_id: String) -> void:
	for t in heist.get_tools():
		if t.carried_by == _id():
			t.carried_by = 0
	for t in heist.get_tools():
		if t.tool_id == tool_id:
			t.carried_by = _id()
			return


func _offer(id: String) -> Dictionary:
	return lvl.obstacles[id].get_interaction(id, _id())


func _stand(id: String, inside: bool) -> void:
	var d: Node3D = lvl.obstacles[id]
	me.global_position = d.global_position + (d.get("inside") as Vector3) * (1.0 if inside else -1.0) + Vector3(0, -1.2, 0)


func _fresh() -> void:
	heist.reset_state()
	heist.start_heist()
	lvl.keyring.keys = PackedStringArray()
	_hold("")


func test_each_door_its_answers() -> void:
	await _load(0)
	for row: Array in HSDoors.DOORS:
		var id: String = row[0]
		var answers: Array = row[5]
		assert_true(lvl.obstacles.has(id), "%s built" % id)
		var d: GBDoor = lvl.obstacles[id]
		_fresh()
		assert_false(d.open, "%s shut at the start" % id)
		# Inside: the push bar, always.
		_stand(id, true)
		assert_eq(_offer(id).prompt, PushBarDoor.PUSH_TEXT, "%s pushes open from inside" % id)
		_stand(id, false)
		if "picks" in answers:
			_hold("lockpicks")
			assert_eq(_offer(id).prompt, "Pick the lock", "%s: lockpicks" % id)
			d.request_interact(id)
			assert_true(d.open, "%s picked open" % id)
			assert_eq(d.how, "picked")
			_fresh()
			_stand(id, false)
		if "badge" in answers:
			lvl.keyring.give("staff_badge", _id())
			assert_eq(_offer(id).prompt, I18n.t("Unlock it with %s") % GBKeyring.name_of("staff_badge"), "%s: the badge" % id)
			d.request_interact(id)
			assert_true(d.open, "%s unlocked with the badge" % id)
			_fresh()
			_stand(id, false)
		if answers == ["force"]:
			for tool_id in ["lockpicks", "keycard_cloner"]:
				_hold(tool_id)
				assert_eq(_offer(id).prompt, "Force the door (loud)", "%s with %s: only force" % [id, tool_id])
			_hold("")
			d.request_interact(id)
			assert_true(d.open, "%s forced" % id)
			assert_eq(d.how, "forced")
		elif not "force" in answers:
			assert_true(_offer(id).get("info_only", false), "%s: empty hands, no badge: locked" % id)
	_fresh()


func test_the_clerk_opens_the_deposit_staff_door() -> void:
	await _load(0)
	_fresh()
	var desk: HSDepositDesk = lvl.obstacles["deposit_desk"]
	assert_eq(desk.doors.size(), 1, "the clerk's viewing opens the staff door too")
	assert_eq(desk.doors[0], lvl.obstacles[HSDoors.CLERK_OPENS])


func test_guards_swing_their_doors() -> void:
	await _load(0)
	_fresh()
	var pop: HSPopulation = lvl.population
	var guard: Node3D = null
	for g in lvl.guards:
		if str(g.name) == "GuardHall":  # on duty for any crew (GuardOffices is a crew of 3's)
			guard = g
	assert_not_null(guard)
	for id: String in HSDoors.ids():
		var d: GBDoor = lvl.obstacles[id]
		assert_false(d.open, "%s shut" % id)
		guard.global_position = d.global_position + Vector3(0, -1.2, 0) - (d.inside as Vector3) * 1.0
		pop.staff_doors()
		assert_true(d.open, "%s swings open for the guard" % id)
		guard.global_position = Vector3(0, -50, 0)
		d._physics_process(GBDoor.STAFF_SWING + 0.1)
		assert_false(d.open, "%s swings shut behind him" % id)
	# And the doors on the rounds: every guard's round that crosses a door of ours is on the navmesh, through it.
	var crossing := 0
	for g: Dictionary in HSPopulation.GUARDS:
		var pts: Array = g.route
		for i in pts.size():
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[(i + 1) % pts.size()]
			if Storey.of(a.y) != Storey.of(b.y):
				continue
			for row: Array in HSDoors.DOORS:
				if HSRooms.room_at(Storey.of(a.y), a.x, a.z) in [row[3], row[4]] and HSRooms.room_at(Storey.of(b.y), b.x, b.z) in [row[3], row[4]] \
						and HSRooms.room_at(Storey.of(a.y), a.x, a.z) != HSRooms.room_at(Storey.of(b.y), b.x, b.z):
					crossing += 1
	assert_gt(crossing, 0, "some rounds go through the new doors (they swing them)")


func test_a_loud_way_in() -> void:
	var loud := HSWaysIn.approaches().filter(func(a: Dictionary) -> bool: return a.kind == "loud")
	assert_gt(loud.size(), 0, "a loud way in")
	for a: Dictionary in loud:
		assert_true("hs_dock_door" in a.gates, "%s: forces the dock door" % a.id)
	assert_eq(HSDoors.row("hs_dock_door")[5], ["force"], "the dock door: force only, from outside")
	var kinds := {}
	for a: Dictionary in HSWaysIn.approaches():
		kinds[a.kind] = true
	assert_eq(kinds.size(), 3, "social, quiet and loud ways in")


func test_the_security_room_enclosed() -> void:
	assert_eq(HSShell.edge_kind(1, "SEC", "LWL"), "wall", "a wall between the security room and the light-well")
	assert_eq(HSShell.edge_kind(1, "COR1", "LWL"), "railing", "the corridor's gallery keeps its railing")
	for s in [0, 1]:
		await _load(s)
		var space := lvl.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(lvl.to_global(lvl._m(Vector3(8, 5.9, -19))), lvl.to_global(lvl._m(Vector3(8, 5.9, -25))))
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		assert_false(hit.is_empty(), "seed %d: from the gallery a wall stops the eye before the security room" % s)
		if not hit.is_empty():
			var z: float = lvl._m(lvl.to_local(hit.position)).z
			assert_almost_eq(z, -22.0 + Level.WALL_T / 2.0, 0.05, "seed %d: on the light-well's far side" % s)


func test_mirror_parity_of_the_doors_and_the_stair() -> void:
	var at := {}
	for s in [0, 1]:
		await _load(s)
		for id: String in HSDoors.ids():
			at["%d:%s" % [s, id]] = (lvl.obstacles[id] as Node3D).position
		at["%d:stair" % s] = (lvl._nav.get_node("GrandStair") as Node3D).position
	for key: String in at:
		if not key.begins_with("0:"):
			continue
		var a: Vector3 = at[key]
		var b: Vector3 = at["1:" + key.substr(2)]
		assert_almost_eq(b.x, -a.x, 0.01, "%s mirrored in x" % key.substr(2))
		assert_almost_eq(b.z, a.z, 0.01, "%s: same z" % key.substr(2))


func test_transoms_over_the_staff_doors() -> void:
	await _load(1)
	var panels := lvl.find_children("DoorTransom*", "MeshInstance3D", false, false)
	assert_eq(panels.size(), HSDoors.transom_doors().size(), "a panel over each staff door's leaves")
	for t: Array in HSDoors.transom_doors():
		var s := HSLayers.door_at(t[1], t[2], t[0])
		var want: Vector3 = lvl._m(s[0])
		var found := false
		for p: MeshInstance3D in panels:
			if absf(p.position.x - want.x) < 0.01 and absf(p.position.z - want.z) < 0.01:
				found = true
				var box := p.mesh.get_aabb()  # the stand-in's box, or the overpanel's art fitted to it (#856)
				var top := p.position.y + box.end.y
				var bottom := p.position.y + box.position.y
				assert_gt(bottom, want.y + HSLayers.DOOR_H, "%s-%s: over the leaves" % [t[1], t[2]])
				assert_lte(top, want.y + HSDoors.HEAD_BOTTOM + 0.001, "%s-%s: under the doorway's head" % [t[1], t[2]])
		assert_true(found, "%s-%s: its transom, mirrored" % [t[1], t[2]])


func test_the_security_room_walled_all_round() -> void:
	# Every edge cell of the security room's plan, on the first floor: a wall to whatever is beyond (its one
	# gap is the door to the office corridor, which HSDoors fills).
	var r: Rect2 = HSRooms.room("SEC").rects[0]
	var gaps := HSShell.door_gaps(1)
	var open := 0
	for x in range(int(r.position.x), int(r.end.x)):
		for side: Array in [[r.position.y - 0.5, int(r.position.y)], [r.end.y + 0.5, int(r.end.y)]]:
			var beyond := HSRooms.room_at(1, x + 0.5, side[0])
			if beyond != "SEC":
				assert_eq(HSShell.edge_kind(1, "SEC", beyond), "wall", "SEC to %s at x %d" % [beyond, x])
				if gaps.has("h:%d:%d" % [x, side[1]]):
					open += 1
					assert_eq(beyond, "COR1", "a gap only onto the office corridor (x %d)" % x)
	for z in range(int(r.position.y), int(r.end.y)):
		for side: Array in [[r.position.x - 0.5, int(r.position.x)], [r.end.x + 0.5, int(r.end.x)]]:
			var beyond := HSRooms.room_at(1, side[0], z + 0.5)
			if beyond != "SEC":
				assert_eq(HSShell.edge_kind(1, "SEC", beyond), "wall", "SEC to %s at z %d" % [beyond, z])
				assert_false(gaps.has("v:%d:%d" % [side[1], z]), "no gap on its sides (z %d)" % z)
	assert_eq(open, 2, "one doorway, two cells, onto the corridor (HSDoors' security door)")
