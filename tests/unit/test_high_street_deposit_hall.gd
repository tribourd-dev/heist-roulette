extends GutTest
## High Street's deposit hall (#836, HSDepositHall): the room table's new hall
## and strongroom; every piece inside its room, off the doors, the way in, the
## aisle and the people's spots; no two pieces (nor a piece and the walls'
## trim, the desk, a sign or a ceiling panel) clipping more than 2 cm; the
## clerk's desk, the day gate and the clock still there; and the navmesh walks
## from the deposit stair to the desk, into the strongroom and to the day gate,
## on a layout and its mirror.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const F := -3.7
## The deepest two things may overlap (m): the owner's clipping rule.
const CLIP := 0.02
## Clearance from a walk (a capsule's radius and a margin) and round a person's spot (m).
const WALK := 0.75
const SPOT := 0.75
## The narrowest walkway: the aisle from the stair's door to the grille keeps this clear (m).
const AISLE := 1.5


func test_the_hall_is_sized_and_zoned() -> void:
	var dep := HSRooms.room("DEP")
	var sdr := HSRooms.room("SDR")
	assert_eq((dep.rects[0] as Rect2).get_area(), 288.0, "the hall: 24 x 12 m (was 544 m2)")
	assert_eq((sdr.rects[0] as Rect2).get_area(), 120.0, "the strongroom: 10 x 12 m")
	assert_eq(sdr.access, HSRooms.VAULT, "the strongroom dresses as the vault's")
	assert_true(HSRooms.door_on_edge(-1, "DEP", "DST", Vector2(12, -10)), "in from the deposit stair")
	assert_true(HSRooms.door_on_edge(-1, "SVC", "DEP", Vector2(-10, -18)), "the staff door to the service corridor")
	assert_true(HSRooms.door_on_edge(-1, "DEP", "SDR", Vector2(-12, -10.5)), "the strongroom's grille")
	assert_eq(HSRooms.room_at(-1, 0, -4), "", "south of the hall: foundation, no room")
	assert_true(HSRoomRoles.ROWS.has("SDR"), "the strongroom has a role row")
	var zones := {}
	for row: Dictionary in HSDepositHall.plan():
		zones[row.name] = true
	for want in ["RugAisle", "QueueRope", "BenchEast", "BoothPartition", "BoothCurtain", "BoothTable", "BoothChair", "Pillar0",
			"DayGrille", "GuardLectern", "BankNorth", "IslandWest", "LoungeWest", "ArmchairWest", "PlantReception"]:
		assert_true(zones.has(want), "%s planned" % want)


## Every piece in its room, inside the walls' faces (a wall piece may touch its face), on the floor
## and under the ceiling. The grille's folded bars stand in the strongroom doorway's reveal.
func test_every_piece_inside_its_room() -> void:
	for row: Dictionary in HSDepositHall.plan():
		var b: AABB = row.box
		var r: Rect2 = (HSRooms.room(row.room).rects[0] as Rect2)
		var inner := r.grow(-HSDepositHall.FACE + CLIP)
		if row.name.begins_with("DayGrille"):
			inner = r.grow(HSDepositHall.FACE + CLIP)
		var foot := Rect2(b.position.x, b.position.z, b.size.x, b.size.z)
		assert_true(inner.encloses(foot), "%s %s inside %s's walls (%s)" % [row.name, foot, row.room, inner])
		assert_gte(b.position.y, F - 0.001, "%s not sunk in the floor" % row.name)
		assert_lte(b.end.y, F + HSDepositHall.CEIL + 0.001, "%s under the ceiling" % row.name)


## Nothing but a rug in front of a door (its opening and 1.2 m either side); the grille's bars only in
## the reveal by its jambs, leaving 2 m and more of opening.
func test_doors_kept_clear() -> void:
	var clear := 0.0
	for d: Array in HSRooms.doors_of(-1, "DEP") + HSRooms.doors_of(-1, "SDR"):
		var span := HSShell.door_span(d)
		var c := HSShell.door_centre(d)
		var along_z: bool = span[2]
		var r := Rect2(c.x - 1.2, span[0], 2.4, span[1]) if along_z else Rect2(span[0], c.y - 1.2, span[1], 2.4)
		for row: Dictionary in HSDepositHall.plan():
			if row.floor:
				continue
			var b: AABB = row.box
			var foot := Rect2(b.position.x, b.position.z, b.size.x, b.size.z)
			if row.name.begins_with("DayGrille"):
				continue
			assert_lte(_depth(AABB(Vector3(foot.position.x, 0, foot.position.y), Vector3(foot.size.x, 1, foot.size.y)), AABB(Vector3(r.position.x, 0, r.position.y), Vector3(r.size.x, 1, r.size.y))), CLIP, "%s clear of the door %s-%s" % [row.name, d[1], d[2]])
	var lo := -12.0
	var hi := -9.0
	for row: Dictionary in HSDepositHall.plan():
		if row.name == "DayGrille":
			var b: AABB = row.box
			if b.get_center().z < -10.5:
				lo = b.end.z
			else:
				hi = b.position.z
	clear = hi - lo
	assert_gte(clear, 2.0, "the grille parked open leaves %.2f m" % clear)


## The way in through the hall (HSWaysIn's deposit legs on B1), the guard's round points, the clerk,
## the customer and the spot in front of the desk: nothing solid within reach. The aisle stays clear.
func test_walks_and_spots_kept_clear() -> void:
	var legs: Array = []
	for a: Dictionary in HSWaysIn.approaches():
		if a.id != "deposit":
			continue
		var pts: Array = a.path
		for i in range(pts.size() - 1):
			var p: Vector3 = pts[i] if pts[i] is Vector3 else pts[i][0]
			var q: Vector3 = pts[i + 1] if pts[i + 1] is Vector3 else pts[i + 1][0]
			if Storey.of(p.y) == -1 and Storey.of(q.y) == -1:
				legs.append([Vector2(p.x, p.z), Vector2(q.x, q.z)])
	assert_gt(legs.size(), 2, "the deposit way's legs on B1")
	var spots: Array[Vector2] = [Vector2(HSLayers.DEPOSIT_CLERK.x, HSLayers.DEPOSIT_CLERK.z),
		Vector2(HSLayers.DEPOSIT_CLERK.x + 2, HSLayers.DEPOSIT_CLERK.z),
		Vector2(HSLayers.DEPOSIT_DESK.x, HSLayers.DEPOSIT_DESK.z + 1.2)]
	for g: Dictionary in HSPopulation.GUARDS:
		for p: Vector3 in g.route:
			if Storey.of(p.y) == -1:
				spots.append(Vector2(p.x, p.z))
	for c: Dictionary in HSPopulation.CUSTOMERS:
		if Storey.of(c.at.y) == -1:
			spots.append(Vector2(c.at.x, c.at.z))
			for w: Vector3 in c.wander:
				spots.append(Vector2(w.x, w.z))
	for row: Dictionary in HSDepositHall.plan():
		if not row.solid:
			continue
		var b: AABB = row.box
		var foot := Rect2(b.position.x, b.position.z, b.size.x, b.size.z)
		for leg: Array in legs:
			assert_gt(_seg_rect(leg[0], leg[1], foot), WALK, "%s clear of the way in %s-%s" % [row.name, leg[0], leg[1]])
		for s in spots:
			if HSRooms.room_at(-1, s.x, s.y) in ["DEP", "SDR"]:
				assert_gt(_seg_rect(s, s, foot), SPOT, "%s clear of the spot %s" % [row.name, s])
		assert_false(foot.intersects(Rect2(-11.5, -10.5 - AISLE / 2.0 - 0.5, 23.0, AISLE + 1.0)), "%s off the aisle" % row.name)


## The owner's clipping rule: no two pieces of different things overlap deeper than 2 cm (the art bar's
## real meshes, not their footprints); nor a piece and the clerk's desk, the walls' pilasters, lamps and
## door casings, a sign or a ceiling light panel. Both layouts (the mirror).
func test_nothing_clips() -> void:
	for s in [0, 1]:
		var heist = _build(s)
		var lvl: HighStreetLevel = heist.level
		var boxes: Array = []  # [name, group, AABB (plan space)]
		for row: Dictionary in lvl.deposit_hall.placed:
			var b: AABB = row.box
			if row.art != "" and HSArtProps.has(row.art):
				var yaw := deg_to_rad(float(row.yaw))
				b = HSArtProps.mesh_of(HSArtProps.variant(row.art, lvl._m(row.origin)), Transform3D(Basis(Vector3.UP, yaw), row.origin)).get_aabb()
			if not row.floor:
				boxes.append([row.name, row.group, b])
		var desk: Node3D = lvl.obstacles["deposit_desk"]
		var dc := lvl._m(lvl.to_local(desk.global_position))
		boxes.append(["DepositDesk", "desk", AABB(dc - Vector3(1.2, 0.5, 0.4), Vector3(2.4, 1.0, 0.8))])
		var n := boxes.size()
		for i in n:
			for j in range(i + 1, n):
				if boxes[i][1] == boxes[j][1]:
					continue
				var depth := _depth(boxes[i][2], boxes[j][2])
				assert_lte(depth, CLIP, "seed %d: %s and %s overlap %.3f m" % [s, boxes[i][0], boxes[j][0], depth])
		# The walls' own pieces in these rooms (HSWalls' plan; local boxes, the kit's sizes about).
		var local := {"pilaster": AABB(Vector3(-0.25, 0, 0), Vector3(0.5, 3.5, 0.15)), "sconce_body": AABB(Vector3(-0.15, -0.15, 0), Vector3(0.3, 0.5, 0.25)),
			"jamb": AABB(Vector3(0, 0, 0), Vector3(0.18, 2.6, 0.06))}
		for p: Dictionary in lvl.walls.placed:
			if not (p.group in ["DEP", "SDR"]) or not local.has(p.piece):
				continue
			var wb: AABB = (p.xf as Transform3D) * (local[p.piece] as AABB)
			for b: Array in boxes:
				var depth := _depth(b[2], wb)
				assert_lte(depth, CLIP, "seed %d: %s clips the wall's %s at %s (%.3f m)" % [s, b[0], p.piece, wb.position, depth])
		# Signs and clocks on these rooms' walls, and the ceiling's light panels.
		for sign: WorldSign in lvl.find_children("*", "WorldSign", true, false):
			var at := lvl._m(lvl.to_local(sign.global_position))
			if Storey.of(at.y - 1.5) != -1 or not (HSRooms.room_at(-1, at.x, at.z) in ["DEP", "SDR"]):
				continue
			var sz := sign.size()
			var turned := absf(sin(sign.global_rotation.y)) > 0.7
			var half := Vector3(sz.z if turned else sz.x, sz.y, sz.x if turned else sz.z) / 2.0
			var sb := AABB(at - half, half * 2.0)
			for b: Array in boxes:
				if String(b[0]).begins_with("Picture") or String(b[0]).begins_with("Sconce") or String(b[0]).begins_with("Notice"):
					assert_lte(_depth(b[2], sb), 0.05, "seed %d: %s and the sign %s" % [s, b[0], sign.name])
				else:
					assert_lte(_depth(b[2], sb), CLIP, "seed %d: %s clips the sign %s (%.3f m)" % [s, b[0], sign.name, _depth(b[2], sb)])
		for v: Vector3 in lvl.light_fittings():
			var at := lvl._m(lvl.to_local(v))
			var pb := AABB(at - Level.LIGHT_SIZE / 2.0, Level.LIGHT_SIZE)
			for b: Array in boxes:
				assert_lte(_depth(b[2], pb), CLIP, "seed %d: %s clips a ceiling panel at %s" % [s, b[0], at])
		await _free(heist)


## The clerk at her desk, the desk's booking and the day gate it opens, and the hall's clock (a live
## time-lock face like the others).
func test_desk_clerk_gate_and_clock() -> void:
	var heist = _build(1)
	var lvl: HighStreetLevel = heist.level
	var desk = lvl.obstacles.get("deposit_desk")
	assert_true(desk is HSDepositDesk, "the clerk's desk")
	assert_true(lvl.obstacles.get("day_gate") is HSDayGate, "the day gate")
	assert_eq(desk.gate, lvl.obstacles["day_gate"], "the desk books the day gate")
	var at := lvl._m(lvl.to_local(desk.global_position))
	assert_eq(HSRooms.room_at(-1, at.x, at.z), "DEP", "the desk in the hall (mirrored layout)")
	var clerk: Node3D = lvl.find_child("DepositClerk", true, false)
	assert_not_null(clerk, "the clerk")
	var c := lvl._m(lvl.to_local(clerk.global_position))
	assert_eq(HSRooms.room_at(-1, c.x, c.z), "DEP", "the clerk in the hall")
	assert_lt(Vector2(c.x - at.x, c.z - at.z).length(), HSDepositDesk.AT_DESK, "at her desk: she can book you in")
	assert_eq(lvl.clock.faces.size(), 4, "the deposit hall's clock is one of the time lock's faces")
	assert_gt(int(lvl.deposit_hall.solids), 30, "the hall's pieces stand solid")
	assert_gt(int(lvl.deposit_hall.signs), 4, "its signs")
	await _free(heist)


## The navmesh: from the deposit stair's landing to the spot in front of the desk, into the strongroom
## (the guard's round point there) and to the day gate's front, on layout 0 and its mirror.
func test_navmesh_walks_the_hall() -> void:
	for s in [0, 1]:
		var heist = _build(s)
		var lvl: HighStreetLevel = heist.level
		var map: RID = await NavSettle.own_map(lvl)
		var from := lvl.to_global(lvl._m(Vector3(14, F, -13)))
		for i in 300:
			if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, from).distance_to(from) < 1.0:
				break
			await get_tree().physics_frame
		for to: Vector3 in [HSLayers.DEPOSIT_DESK + Vector3(0, 0, 1.2), Vector3(-15, F, -10), Vector3(-20, F, -12), Vector3(10.5, F, -23.4),
				Vector3(-10.4, F, -7.9)]:  # the last: just inside viewing booth 1
			var b := lvl.to_global(lvl._m(to))
			var path := NavigationServer3D.map_get_path(map, from, b, true)
			var end: Vector3 = path[-1] if path.size() > 0 else from
			assert_lt(end.distance_to(b), 0.6, "seed %d: the stair to %s (ends at %s)" % [s, to, end])
		await _free(heist)
		NavigationServer3D.free_rid(map)


## How deep two boxes overlap: the least of their overlaps along x, y and z (0 apart).
func _depth(a: AABB, b: AABB) -> float:
	var d := INF
	for i in 3:
		var o := minf(a.end[i], b.end[i]) - maxf(a.position[i], b.position[i])
		if o <= 0.0:
			return 0.0
		d = minf(d, o)
	return d


## The distance from segment p-q to rect r (0 inside).
func _seg_rect(p: Vector2, q: Vector2, r: Rect2) -> float:
	var best := INF
	for i in 21:
		var t := i / 20.0
		var x := p.lerp(q, t)
		var dx := maxf(maxf(r.position.x - x.x, 0.0), x.x - r.end.x)
		var dz := maxf(maxf(r.position.y - x.y, 0.0), x.y - r.end.y)
		best = minf(best, Vector2(dx, dz).length())
	return best


func _build(layout_seed: int):
	var heist = HeistScript.new()
	heist.layout_seed = layout_seed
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
