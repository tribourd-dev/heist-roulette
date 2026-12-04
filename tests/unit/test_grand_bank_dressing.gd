extends GutTest
## The Grand Bank's dressing (stage 5, #355; GBDressing, GBFurniture): every
## piece of furniture stands in its own room on its own storey, its solids stay
## off every way in, layer answer, patrol, civilian's spot, spawn, the van, the
## rack, every door and every stair's ends, and on the built level they overlap
## nothing else; every district has a throwable within reach of its guards; the
## colour bands, signs and props are built and mirror with the layout.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## ApproachCheck's sweep, and how far past it a solid must stay.
const SWEEP_R := ApproachCheck.RADIUS
const MARGIN := 0.12
## A guard's navmesh agent (0.5 m) and a civilian's: their waypoints stay this far from a solid.
const GUARD_CLEAR := 0.9
const CIVILIAN_CLEAR := 0.7
## In front of and behind a door, along and across its wall (m).
const DOOR_APRON := 1.2
const DOOR_SIDE := 0.3
## A throwable within this far (flat) of every guard's waypoint.
const THROW_REACH := 12.0


func _level(seed_value: int) -> GrandBankLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("grand_bank")
	return h.level


static func _rect(box: AABB) -> Rect2:
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)


## Flat distance from segment a-b to `r` (0 if it crosses it). Pure.
static func seg_rect(a: Vector3, b: Vector3, r: Rect2) -> float:
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	if r.has_point(a2) or r.has_point(b2):
		return 0.0
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(a2, b2, corners[i], corners[(i + 1) % 4]) != null:
			return 0.0
	var d := INF
	for c: Vector2 in corners:
		d = minf(d, c.distance_to(Geometry2D.get_closest_point_to_segment(c, a2, b2)))
	for p: Vector2 in [a2, b2]:
		d = minf(d, p.distance_to(Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))))
	return d


static func _solids() -> Array:
	var out := []
	for row: Array in GBDressing.ITEMS:
		if GBDressing.solid(row):
			for box in GBDressing.item_boxes(row):
				out.append([box, "%s %s at (%s, %s)" % [row[1], row[2], row[3], row[4]], int(row[0])])
	for row: Array in GBDressing.PROPS:
		var size: Vector3 = GBDressing.PROP_KINDS[row[2]][0]
		var at := GBDressing.prop_at(row)
		out.append([AABB(at - Vector3(size.x, 0, size.z) / 2.0, size), "prop %s" % row[1], int(row[0])])
	return out


func _on(y: float, k: int) -> bool:
	return absf(y - Storey.y(k)) < 0.5


static func _same_room(a: Vector3, b: Vector3) -> bool:
	var k := Storey.of(a.y + 0.1)
	return GrandBankRooms.room_at(k, a.x, a.z) == GrandBankRooms.room_at(k, b.x, b.z)


func _paths() -> Array:
	var out := []
	for a in GBWaysIn.approaches():
		out.append(["way in " + str(a.id), a.path])
	for r in GBRoutes.layer_routes():
		out.append(["layer route " + str(r.get("id", "?")), r.path])
	return out


# --- Pure: the tables ---------------------------------------------------------------------------

func test_every_item_stands_in_its_room() -> void:
	for row: Array in GBDressing.ITEMS:
		assert_true(GBFurniture.KINDS.has(row[2]), "kind %s exists" % row[2])
		var k := int(row[0])
		var yaw := deg_to_rad(float(row[5]))
		var front := Vector3(sin(yaw), 0, cos(yaw))
		var p := Vector3(float(row[3]), 0, float(row[4])) + front * 0.3
		assert_eq(GrandBankRooms.room_at(k, p.x, p.z), row[1], "%s %s at (%s, %s) is in its room on storey %d" % [row[1], row[2], row[3], row[4], k])
		assert_eq(absi(roundi(float(row[5]))) % 90, 0, "%s %s: a quarter turn" % [row[1], row[2]])
	for row: Array in GBDressing.PROPS:
		assert_true(GBDressing.PROP_KINDS.has(row[2]), "prop kind %s" % row[2])
		assert_ne(GrandBankRooms.room_at(int(row[0]), float(row[3]), float(row[4])), "", "prop %s is indoors" % row[1])


func test_solids_clear_every_way_in_and_layer_answer() -> void:
	for path_def: Array in _paths():
		var path: Array = path_def[1]
		for i in range(1, path.size()):
			var p0 := ApproachCheck.point_of(path[i - 1])
			var p1 := ApproachCheck.point_of(path[i])
			for sol: Array in _solids():
				var k: int = sol[2]
				if not (_on(p0.y, k) and _on(p1.y, k)):
					continue
				var d := seg_rect(p0, p1, _rect(sol[0]))
				assert_gt(d, SWEEP_R + MARGIN, "%s leg %d clears %s (%.2f m)" % [path_def[0], i, sol[1], d])


func test_solids_clear_patrols_and_people() -> void:
	var routes := []
	for g: Dictionary in GBPopulation.GUARDS:
		routes.append([g.name, g.route])
	for i in GBPopulation.LANES.size():
		routes.append(["lane %d" % i, GBPopulation.LANES[i]])
	for r: Array in routes:
		var pts: Array = r[1]
		for i in pts.size():
			var p: Vector3 = pts[i]
			for sol: Array in _solids():
				if not _on(p.y, sol[2]):
					continue
				var rect := _rect(sol[0])
				assert_gt(seg_rect(p, p, rect), GUARD_CLEAR, "%s's waypoint %s clears %s" % [r[0], p, sol[1]])
				if i > 0 and _on((pts[i - 1] as Vector3).y, sol[2]) and _same_room(pts[i - 1], p):  # a leg across rooms follows the navmesh
					assert_gt(seg_rect(pts[i - 1], p, rect), 0.55, "%s's leg to %s clears %s" % [r[0], p, sol[1]])
	var people: Array = GBPopulation.STAFF.duplicate()
	people.append_array(GBPopulation.CUSTOMERS)
	people.append(GBPopulation.PRESIDENT)
	for s: Dictionary in people:
		var spots: Array = [s.at]
		spots.append_array(s.wander)
		for p: Vector3 in spots:
			for sol: Array in _solids():
				if _on(p.y, sol[2]):
					assert_gt(seg_rect(p, p, _rect(sol[0])), CIVILIAN_CLEAR, "%s's spot %s clears %s" % [s.name, p, sol[1]])


func test_solids_clear_every_day_cash_spot() -> void:
	# QA (gb-grand): a pallet stack sealed in a bag of the armoured car's cash.
	# Seeds 0 and 1 always put the cash in the cash office, so check every set.
	for set_i in GBLoot.DAY_CASH.size():
		for p: Vector3 in GBLoot.DAY_CASH[set_i]:
			for sol: Array in _solids():
				if _on(p.y, sol[2]):
					assert_gt(seg_rect(p, p, _rect(sol[0])), 0.5, "%s cash at %s clears %s" % [GBLoot.DAY_CASH_WHERE[set_i], p, sol[1]])


func test_solids_clear_doors_and_stairs() -> void:
	for d: Array in GrandBankRooms.DOORS:
		var k := int(d[0])
		var w := float(d[3]) / 2.0 + DOOR_SIDE
		var apron := Rect2(d[1] - w, d[2] - DOOR_APRON, w * 2.0, DOOR_APRON * 2.0) if d[4] == "x" \
			else Rect2(d[1] - DOOR_APRON, d[2] - w, DOOR_APRON * 2.0, w * 2.0)
		for sol: Array in _solids():
			if sol[2] == k:
				assert_false(_rect(sol[0]).intersects(apron), "%s keeps clear of the door at (%s, %s) on storey %d" % [sol[1], d[1], d[2], k])
	for s: Dictionary in GrandBankRooms.STAIRS:
		for end: Vector3 in [s.low, s.high]:
			for sol: Array in _solids():
				if _on(end.y, sol[2]):
					assert_gt(seg_rect(end, end, _rect(sol[0])), 1.6, "%s's end %s is clear of %s" % [s.id, end, sol[1]])


func test_solids_clear_spawns_van_and_rack() -> void:
	var zone: AABB = HeistScript.VAN_ZONE
	var zr := Rect2(zone.position.x, zone.position.z, zone.size.x, zone.size.z).grow(0.5)
	for sol: Array in _solids():
		if sol[2] != 0:
			continue
		var r := _rect(sol[0])
		assert_false(r.intersects(zr), "the van zone is clear of %s" % sol[1])
		for sp in HeistScript.SPAWN_POINTS:
			assert_gt(seg_rect(sp, sp, r), 0.6, "spawn %s is clear of %s" % [sp, sol[1]])
		assert_lt(r.end.y, 3.0, "the street and the van's rack (z > 4) are clear of %s" % sol[1])


func test_a_throwable_in_reach_of_every_guard() -> void:
	for g: Dictionary in GBPopulation.GUARDS:
		for p: Vector3 in g.route:
			var best := INF
			for row: Array in GBDressing.PROPS:
				var at := GBDressing.prop_at(row)
				if Storey.of(at.y + 0.1) == Storey.of(p.y + 0.1):
					best = minf(best, Vector2(at.x - p.x, at.z - p.z).length())
			assert_lt(best, THROW_REACH, "%s at %s has a throwable within %.0f m (%.1f)" % [g.name, p, THROW_REACH, best])


# --- On the built level ---------------------------------------------------------------------------

func test_built_on_both_layouts() -> void:
	for seed_value in [0, 1]:
		var lvl := _level(seed_value)
		var c: Dictionary = GBDressing.last_counts
		assert_gt(int(c.get("panels", 0)), 300, "colour bands painted (seed %d)" % seed_value)
		assert_eq(int(c.get("props", 0)), GBDressing.PROPS.size())
		assert_eq(int(c.get("signs", 0)), GBDressing.SIGNS.size() + GBDressing.BOARDS.size())
		var sign := -1.0 if seed_value % 2 == 1 else 1.0
		var first: Array = GBDressing.PROPS[0]
		var p := lvl.get_node(NodePath(first[1])) as Node3D
		assert_almost_eq(p.position.x, float(first[3]) * sign, 0.01, "props mirror with the layout")
		var bodies := lvl._nav.find_children(GBDressing.BODY + "*", "StaticBody3D", false, false)
		assert_gt(bodies.size(), 8, "a furniture body per district and storey")
		for b in bodies:
			assert_true(b.has_meta(GBColliderFold.FOLDED), "%s's shapes are folded like the shell's" % b.name)


func test_furniture_overlaps_nothing_else_seed_0() -> void:
	await _overlaps(0)


func test_furniture_overlaps_nothing_else_seed_1() -> void:
	await _overlaps(1)


## On a level built alone (no other layout's colliders in the world).
func _overlaps(seed_value: int) -> void:
	var lvl := _level(seed_value)
	for r in lvl.find_children("*", "NavigationRegion3D", true, false):
		(r as NavigationRegion3D).navigation_mesh = null  # nothing to wait for but physics
	await wait_physics_frames(2)
	var space := lvl.get_world_3d().direct_space_state
	var own: Array[RID] = []
	for b in lvl._nav.find_children(GBDressing.BODY + "*", "StaticBody3D", false, false):
		own.append((b as CollisionObject3D).get_rid())
	for row: Array in GBDressing.ITEMS:
		if not GBDressing.solid(row):
			continue
		for box in GBDressing.item_boxes(row):
			var hits := _hits(lvl, space, own, box)
			assert_eq(hits.size(), 0, "seed %d: %s %s at (%s, %s) overlaps %s" % [seed_value, row[1], row[2], row[3], row[4], ", ".join(hits)])


## The names of every collider (but `own`) inside `box` (unmirrored) shrunk by 3 cm.
func _hits(lvl: Level, space: PhysicsDirectSpaceState3D, own: Array[RID], box: AABB) -> Array[String]:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := BoxShape3D.new()
	sh.size = box.size - Vector3(0.06, 0.06, 0.06)
	q.shape = sh
	q.transform = Transform3D(Basis.IDENTITY, lvl.to_global(lvl._m(box.get_center())))
	q.collision_mask = 1 | 4 | 16
	q.collide_with_areas = false
	q.exclude = own
	var names: Array[String] = []
	for h in space.intersect_shape(q, 4):
		names.append(str((h.collider as Node).name))
	return names

func test_doorway_band_faces_are_painted_once() -> void:
	var level := Level.new()
	add_child_autofree(level)
	var parts := {}
	var covered := {}
	var wall := AABB(Vector3(0, 0, -0.15), Vector3(1.2, 3.7, 0.30))
	var lines := [{0: [wall]}, {}]
	var room := Rect2(0, 0, 3, 3)
	assert_gt(GBDressing._band_rect(level, parts, lines, room, 0.0, Color.BLUE, Color.WHITE, covered), 0)
	assert_eq(GBDressing._band_rect(level, parts, lines, room, 0.0, Color.BLUE, Color.WHITE, covered), 0,
		"a second room rectangle over the same wall must not emit overlapping faces")
