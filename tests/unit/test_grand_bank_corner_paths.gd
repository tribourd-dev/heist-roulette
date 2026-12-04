extends GutTest
## The polish pass's solid corner pieces are part of what guards path round
## (#432): their bodies sit under the navmesh region, so the bake carves them out
## like stage 5's furniture. Every piece is off the navmesh by an agent's
## radius, and the floor beside every piece still joins the middle of its room
## (chases and searches end anywhere a player can stand). Every patrol leg's
## path is test_grand_bank_population's (test_every_route_is_walkable).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## Rooms whose corner floor and middle weren't joined before #432 either (the
## same check with the pieces outside the navmesh): stage 5's furniture splits
## them (K49).
const SPLIT_ALREADY: Array[String] = ["CAN", "RDG"]

var heist
var lvl: GrandBankLevel
var map: RID


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	heist.players_root = Node3D.new()
	add_child(heist.players_root)
	heist._swap_level("grand_bank")
	lvl = heist.level
	# The level's own map: the shared one can answer with an earlier test's
	# freed level (after test_bank.gd it did, every time).
	map = await NavSettle.own_map(lvl)
	for i in 240:  # until the map has the baked regions (as test_dispatch_van.gd)
		if NavigationServer3D.map_get_iteration_id(map) > 0 \
				and NavigationServer3D.map_get_closest_point(map, Vector3(0, 0, -10)).distance_to(Vector3(0, 0, -10)) < 1.0:
			break
		await get_tree().physics_frame


func after_all() -> void:
	for r in lvl.find_children("*", "NavigationRegion3D", true, false):
		(r as NavigationRegion3D).navigation_mesh = null  # CI: nothing to wait for but physics
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	NavigationServer3D.free_rid(map)
	await wait_physics_frames(2)


func test_the_corner_bodies_are_navmesh_source() -> void:
	var bodies := 0
	for b in lvl._nav.get_children():
		if String(b.name).begins_with(GBPolish.BODY):
			bodies += 1
	assert_gt(bodies, 0, "the corner pieces' bodies are under the navmesh region")
	for b in lvl.get_children():
		assert_false(String(b.name).begins_with(GBPolish.BODY), "none left outside it: %s" % b.name)
	assert_gt(GBPolish.last_rows.size(), 150, "the corner pieces (%d)" % GBPolish.last_rows.size())
	gut.p("corner pieces: %d, bodies: %d" % [GBPolish.last_rows.size(), bodies])


func test_the_navmesh_keeps_off_every_corner_piece() -> void:
	var radius: float = lvl._nav.navigation_mesh.agent_radius
	var off := 0
	for row: Array in GBPolish.last_rows:
		var box := GBPolish.clutter_box(row)
		var c := lvl._m(box.get_center())
		c.y = box.position.y
		var p := NavigationServer3D.map_get_closest_point(map, c)
		if not Storey.same(p, c):
			continue  # no floor of its own storey near it
		var r := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		var q := lvl._m(p)
		var d := Vector2(q.x, q.z).distance_to(Vector2(clampf(q.x, r.position.x, r.end.x), clampf(q.z, r.position.y, r.end.y)))
		assert_gt(d, radius - 0.15, "%s %s at %s: the nearest walkable point %s is round it" % [row[1], row[2], c, p])
		off += 1
	assert_gt(off, GBPolish.last_rows.size() * 0.9, "most pieces have walkable floor beside them (%d of %d)" % [off, GBPolish.last_rows.size()])


## The floor near `at` (level space): the first point on rings round it whose
## nearest walkable point lies on the floor (the navmesh rides about 0.4 m over
## it; a desk's top is K47's kind of island). INF if none.
func _floor_near(at: Vector3, reach: float) -> Vector3:
	for r: float in [reach * 0.5, reach, reach * 1.5]:
		for i in 16:
			var a := TAU * i / 16.0
			var q := NavigationServer3D.map_get_closest_point(map, at + Vector3(cos(a), 0, sin(a)) * r)
			if q.y - at.y > -0.1 and q.y - at.y < 0.6 and Vector2(q.x - at.x, q.z - at.z).length() < r + 0.6:
				return q
	return Vector3.INF


func test_no_corner_piece_cuts_off_its_corner() -> void:
	# Chases and searches end where a player stood, and a corner is a likely
	# spot. With the pieces in the navmesh, the floor beside each still joins
	# the middle of its room (rooms behind locked gates are their own business:
	# the pieces stand clear of every door, so a room's links don't change).
	var checked := 0
	for row: Array in GBPolish.last_rows:
		var box := GBPolish.clutter_box(row)
		var c := lvl._m(box.get_center())
		c.y = box.position.y
		var mid := Vector3.INF
		var m := Vector3.INF
		for room in GrandBankRooms.rooms_on(int(row[0])):
			if room.code == row[1]:
				var best: Rect2 = room.rects[0]
				for rect: Rect2 in room.rects:
					if rect.get_area() > best.get_area():
						best = rect
				m = lvl._m(Vector3(best.get_center().x, box.position.y, best.get_center().y))
				mid = _floor_near(m, minf(best.size.x, best.size.y) / 3.0)
		if mid == Vector3.INF or row[1] in SPLIT_ALREADY:
			continue
		# Beside it on the room's side: out from the piece towards the room's middle.
		var toward := Vector3(m.x - c.x, 0, m.z - c.z).normalized()
		var p := Vector3.INF
		for d: float in [0.9, 1.2, 1.6, 2.0]:
			var q := NavigationServer3D.map_get_closest_point(map, c + toward * (maxf(box.size.x, box.size.z) / 2.0 + d))
			if q.y - c.y > -0.1 and q.y - c.y < 0.6 and q.distance_to(c + toward * (maxf(box.size.x, box.size.z) / 2.0 + d) + Vector3(0, 0.4, 0)) < 0.8:
				p = q
				break
		if p == Vector3.INF:
			continue  # furniture right beside it: nowhere to stand there anyway
		checked += 1
		var path := NavigationServer3D.map_get_path(map, p, mid, true)
		assert_false(path.is_empty(), "%s %s: a path from beside it" % [row[1], row[2]])
		if not path.is_empty():
			assert_lt(path[path.size() - 1].distance_to(mid), 1.0, "%s %s: from beside it %s to the room's middle %s" % [row[1], row[2], p, mid])
	assert_gt(checked, GBPolish.last_rows.size() * 0.75, "checked most pieces (%d of %d)" % [checked, GBPolish.last_rows.size()])
