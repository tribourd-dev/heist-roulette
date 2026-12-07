extends GutTest
## The High Street Branch's navmesh (#598): baked per zone, and a guard can walk
## from the street to every room on every storey (so between every pair) on
## layouts 0, 1, 2 and 7. Rooms reached only by crawling are guards-free.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## Off the guards' navmesh: under the café freezer's hatch (a ladder, #823) the wine
## cellar, the coal workings, the crouch-only coal tunnel and the mine on down
## under the vault (#830); and the café's shut upper storey (no way in).
const CRAWL_ONLY := ["CEL", "MIN", "TUN", "HED", "INC", "DRF", "UVL", "CFU"]
## Where the walks start: the street in front of the bank.
const HUB := Vector3(-10, 0, 12)


func test_zones_tile_each_storey() -> void:
	var zones := HSNav.zones()
	for k in range(HSRooms.LOWEST, HSRooms.HIGHEST + 1):
		var y := Storey.y(k) + 0.5
		var mid := Storey.y(k) + 1.0
		for x in range(-31, 31, 3):
			for z in range(-37, 0, 3):
				var p := Vector3(x + 0.3, mid, z + 0.3)  # off the zones' faces (on .5 and whole metres)
				var n := 0
				for zone in zones:
					if zone.has_point(p):
						n += 1
				assert_eq(n, 1, "storey %d: (%d, %d) in exactly one zone (y %.1f)" % [k, x, z, y])


func test_every_room_reachable() -> void:
	for s in [0, 1, 2, 7]:
		var heist = _build(s)
		var lvl: Level = heist.level
		assert_gt((lvl.nav_regions as Array).size(), 8, "seed %d: a region per zone" % s)
		var map: RID = await NavSettle.own_map(lvl)
		var hub := lvl.to_global(lvl._m(HUB))
		for i in 300:
			if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, hub).distance_to(hub) < 1.0:
				break
			await get_tree().physics_frame
		for r: Dictionary in HSRooms.rooms():
			if r.kind == HSRooms.VOID or r.code in CRAWL_ONLY:
				continue
			var spots := _on_mesh(lvl, map, r)
			assert_gt(spots.size(), 0, "seed %d %s: navmesh in it" % [s, r.code])
			var reached := false
			var best := Vector3.INF
			for at: Vector3 in spots:
				var path := NavigationServer3D.map_get_path(map, hub, at, true)
				var end: Vector3 = path[-1] if path.size() > 0 else hub
				if end.distance_to(at) < 0.6:
					reached = true
					break
				best = end
			assert_true(reached, "seed %d %s: a guard walks in from the street (got as near as %s)" % [s, r.code, best])
		await _free(heist)  # the level first, then its map (the GB tests' order)
		NavigationServer3D.free_rid(map)


## Points on the navmesh in room `r` (world space), nearest its centre first
## (a stair or the floor under one can stand on the centre; a pocket under a
## low flight is floor no one walks to).
func _on_mesh(lvl: Level, map: RID, r: Dictionary) -> Array[Vector3]:
	var y := Storey.y(int(r.k))
	var c: Vector2 = (r.rects[0] as Rect2).get_center()
	var cells: Array[Vector2] = []
	for rr: Rect2 in r.rects:
		for x in range(int(rr.position.x), int(rr.end.x)):
			for z in range(int(rr.position.y), int(rr.end.y)):
				cells.append(Vector2(x + 0.5, z + 0.5))
	cells.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(c) < b.distance_to(c))
	var out: Array[Vector3] = []
	for p in cells:
		var at := lvl.to_global(lvl._m(Vector3(p.x, y, p.y)))
		var q := NavigationServer3D.map_get_closest_point(map, at)
		if Vector2(q.x - at.x, q.z - at.z).length() <= 0.3 and absf(q.y - at.y) < 0.5:
			out.append(q)
	return out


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
