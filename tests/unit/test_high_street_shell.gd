extends GutTest
## The High Street Branch's shell (#595), on the built level: every door gap is
## open (or holds its vault layer's door, #600), rooms are walled from each other and the street, the atrium has a
## railing (not a wall), the roof a parapet, and the coal tunnel is a crawl.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: Level


func before_all() -> void:
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist._swap_level("high_street")
	lvl = heist.level
	await wait_physics_frames(3)


func after_all() -> void:
	var players: Node = heist.players_root
	remove_child(heist)
	heist.free()
	players.free()
	await wait_physics_frames(2)


## A level-space point (unmirrored) at height h over storey k's floor, in world space.
func _at(x: float, k: int, z: float, h: float) -> Vector3:
	return lvl.to_global(lvl._m(Vector3(x, Storey.y(k) + h, z)))


func _blocked(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.collision_mask = 1
	return not lvl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func test_edge_kinds() -> void:
	assert_eq(HSShell.edge_kind(0, "LOK", "BRK"), "wall")
	assert_eq(HSShell.edge_kind(0, "HAL", ""), "wall", "the street front")
	assert_eq(HSShell.edge_kind(0, "YRD", ""), "", "outdoors and outside: nothing")
	assert_eq(HSShell.edge_kind(0, "HAL", "HAL"), "")
	assert_eq(HSShell.edge_kind(1, "MEZ", "ATR"), "railing", "round the atrium")
	assert_eq(HSShell.edge_kind(2, "ROF", ""), "parapet", "the roof's edge")
	assert_eq(HSShell.edge_kind(2, "ROF", "PLT"), "wall")


func test_every_door_is_open() -> void:
	for d: Array in HSRooms.DOORS:
		var k := int(d[0])
		var gate := HSLayers.gate_at(k, d[1], d[2])
		if gate != "":  # a layer's door fills this gap (test_high_street_layers.gd)
			assert_true(lvl.obstacles.has(gate), "storey %d: the %s-%s gap holds %s" % [k, d[1], d[2], gate])
			continue
		if d[1] == "CEL" and d[2] == "MIN":  # boarded up (#823): HSCellarBoards fills it (test_high_street_cafe_back.gd)
			assert_true(lvl.obstacles.has(HSCafeBack.BOARDS_ID), "the cellar's doorway holds its boards")
			continue
		var locked := ""
		for row: Array in HSDoors.DOORS:
			if int(row[2]) == k and [row[3], row[4]] in [[d[1], d[2]], [d[2], d[1]]]:
				locked = row[0]
		if locked != "":  # #847: a locked door fills this gap (test_high_street_layout_pass2.gd)
			assert_true(lvl.obstacles.has(locked), "storey %d: the %s-%s gap holds %s" % [k, d[1], d[2], locked])
			continue
		var at := HSShell.door_centre(d)
		var step := Vector2(0.6, 0) if HSShell.door_span(d)[2] else Vector2(0, 0.6)
		var a := _at(at.x - step.x, k, at.y - step.y, 1.0)
		var b := _at(at.x + step.x, k, at.y + step.y, 1.0)
		assert_false(_blocked(a, b), "storey %d: the %s-%s door at %s is open" % [k, d[1], d[2], at])
		assert_eq(int(HSShell.door_span(d)[1]), maxi(2, ceili(float(d[4]) - 0.05)), "its width in cells, 2 at least (a guard's path)")


func test_rooms_are_walled() -> void:
	# A sample of edges with no door: each blocks at chest height.
	var walls := [[0, Vector2(-14, -28), "x"], [0, Vector2(-30, 0), "z"], [0, Vector2(22, -4), "x"], [1, Vector2(-12, -28), "x"],
		[-1, Vector2(2, -28), "x"], [-2, Vector2(-6, -32), "x"], [-1, Vector2(-10, -34), "z"]]
	for w: Array in walls:
		var at: Vector2 = w[1]
		var step := Vector2(0.6, 0) if w[2] == "x" else Vector2(0, 0.6)
		assert_true(_blocked(_at(at.x - step.x, w[0], at.y - step.y, 1.2), _at(at.x + step.x, w[0], at.y + step.y, 1.2)),
			"storey %d: a wall at %s" % [w[0], at])


func test_atrium_railing() -> void:
	# From the mezzanine's south walk into the atrium (z -4 is their edge).
	assert_true(_blocked(_at(0, 1, -3.4, 0.6), _at(0, 1, -4.6, 0.6)), "a railing at knee height")
	assert_false(_blocked(_at(0, 1, -3.4, 1.6), _at(0, 1, -4.6, 1.6)), "open above it: you see the hall below")


func test_the_coal_tunnel_is_a_crawl() -> void:
	assert_true(_blocked(_at(-21, -1, -36, 0.4), _at(-21, -1, -36, 1.6)), "a low ceiling: crouch only")
	assert_false(_blocked(_at(-24, -1, -36, 0.5), _at(-19, -1, -36, 0.5)), "clear along it at crouch height (#830: x -27..-13, then the incline)")


func test_roof_parapet() -> void:
	assert_true(_blocked(_at(0, 2, -0.5, 0.6), _at(0, 2, 0.5, 0.6)), "a parapet along the street front")
