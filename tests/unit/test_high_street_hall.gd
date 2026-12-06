extends GutTest
## The High Street Branch's hall as the landmark (#618, HSHall): the atrium's
## lantern stands in a hole cut in the roof (solid: nobody falls in, the roof
## guard walks round it), the tellers' counter fills the wall's hall face either
## side of the staff gate and never the gate, the grand stair keeps its ramp,
## the glass door's leaves swing with the door, on layouts 0 and 1.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: Level


func _load(seed: int) -> void:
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


func test_the_roof_hole_is_the_atrium() -> void:
	var atr: Rect2 = HSRooms.room("ATR").rects[0]
	assert_eq(HSHall.roof_holes(), [atr] as Array[Rect2], "the lantern's hole is the atrium's void")


func test_counter_pieces_fill_each_run_and_skip_the_gate() -> void:
	var gate: Array = HSRooms.doors_of(0, "TLR").filter(func(d: Array) -> bool: return d[1] == "HAL" or d[2] == "HAL")[0]
	var span := HSShell.door_span(gate)
	var g0 := float(span[0])
	var g1 := g0 + float(span[1])
	var windows := 0
	for run: Array in HSHall.counter_runs():
		var total := 0.0
		for p: Array in HSHall.counter_pieces(run):
			var x0 := float(p[1]) - float(p[2]) / 2.0
			var x1 := float(p[1]) + float(p[2]) / 2.0
			assert_true(x1 <= g0 + 0.001 or x0 >= g1 - 0.001, "%s at %.2f stays out of the staff gate" % [p[0], p[1]])
			total += float(p[2])
			if p[0] == "window":
				windows += 1
				assert_eq(float(p[2]), HSHall.WINDOW_W)
		assert_almost_eq(total, absf(float(run[1]) - float(run[0])), 0.001, "the pieces fill the run")
	assert_gt(windows, 8, "a long tellers' line: %d windows" % windows)


func test_the_roof_guard_walks_round_the_lantern() -> void:
	var box := HSHall.ROOF_HOLE.grow(HSHall.LANTERN_CURB + 0.5)
	for g: Dictionary in HSPopulation.GUARDS:
		for p: Vector3 in g.route:
			if absf(p.y - Storey.y(2)) < 0.1:
				assert_false(box.has_point(Vector2(p.x, p.z)), "%s's point %s is clear of the lantern" % [g.name, p])
	for c: Dictionary in HSPopulation.CUSTOMERS:
		var face := HSHall.COUNTER_WALL_Z + Level.WALL_T / 2.0 + HSHall.COUNTER_DEPTH
		for p: Vector3 in [c.at] + Array(c.wander):
			if p.y == 0.0 and p.x < 2.0 and p.z < -11.0:
				assert_true(p.z > face + 0.4, "%s stands clear of the counter" % c.name)


func test_built_hall_on_both_layouts() -> void:
	for seed in [0, 1]:
		await _load(seed)
		var nav: Node = lvl._nav
		var solid := nav.get_node_or_null("AtriumLanternSolid") as StaticBody3D
		assert_not_null(solid, "layout %d: the lantern is solid" % seed)
		var c := HSHall.ROOF_HOLE.get_center()
		assert_almost_eq(solid.position.x, lvl._m(Vector3(c.x, 0, c.y)).x, 0.01, "layout %d: over the atrium (mirrored)" % seed)
		# Dropping onto the atrium from above lands on the lantern, not in the hall.
		var space := lvl.get_world_3d().direct_space_state
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(lvl._m(Vector3(c.x, 20, c.y)), lvl._m(Vector3(c.x, 1, c.y))))
		assert_false(hit.is_empty(), "layout %d: something solid over the atrium" % seed)
		if not hit.is_empty():
			assert_gt((hit.position as Vector3).y, Storey.y(2), "layout %d: the lantern stops a fall above the roof" % seed)
		assert_eq(nav.find_children("TellersCounterSolid*", "StaticBody3D", false, false).size(), 2, "layout %d: two counter runs" % seed)
		assert_eq(nav.find_children("GrandStairRail*", "StaticBody3D", false, false).size(), 2, "layout %d: two stair rails" % seed)
		assert_not_null(nav.get_node_or_null("GrandStair"), "layout %d: the ramp's collider stays" % seed)
		if HSHall.scene(HSHall.DOOR) != null:
			var mesh := (lvl.obstacles["glass_door"] as Node).get_node("Mesh") as MeshInstance3D
			assert_null(mesh.mesh, "layout %d: the door's box mesh goes" % seed)
			assert_not_null(mesh.get_node_or_null("GlassLeaves"), "layout %d: the glass leaves swing with the door" % seed)
			# Nine since the staff gate moved a metre east, clear of the stair's newel (#827).
			assert_eq(HSHall.last_counts.get("windows", 0), 9, "layout %d: nine teller windows" % seed)
