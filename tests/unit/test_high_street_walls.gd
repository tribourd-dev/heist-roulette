extends GutTest
## High Street's wall dressing and signage (#684 HSWalls, #690 HSSignage): every
## room's walls take their style's sheet, runs stop at corners and doors, the
## pieces are visual only (no collider, no navmesh change), thin, and clear of
## every doorway below head height, on a plain and a mirrored layout.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var lvl: HighStreetLevel


func _load(seed_value: int) -> void:
	if heist != null:
		_unload()
		await wait_physics_frames(2)
	heist = HeistScript.new()
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist.layout_seed = seed_value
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


func test_styles_by_room() -> void:
	assert_eq(HSWalls.style(0, "HAL", "TLR"), "public", "the hall: jade")
	assert_eq(HSWalls.style(0, "TLR", "HAL"), "staff", "the tellers' side of the same wall: slate")
	assert_eq(HSWalls.style(0, "CAK", "CAF"), "works", "the kitchen: glazed brick")
	assert_eq(HSWalls.style(-2, "VLT", "GTH"), "vault")
	assert_eq(HSWalls.style(0, "", "HAL"), "bank_ground", "the bank's street face")
	assert_eq(HSWalls.style(1, "", "MEZ"), "bank_upper")
	assert_eq(HSWalls.style(0, "", "CAF"), "cafe_ground", "the café's own brick")
	assert_eq(HSWalls.style(0, "YRD", "STE"), "bank_ground", "the yard's side is a street face too")
	assert_eq(HSWalls.style(-1, "", "DEP"), "", "underground: nobody sees it")
	# The old rooms under the café have their own sheets (#823's art); without their kit, as before it.
	var old_kit := ResourceLoader.exists(HSWalls.OLD_KIT)
	assert_eq(HSWalls.style(-1, "TUN", "MIN"), "tunnel" if old_kit and not HSMineshaft.on() else "", "the squeeze: the mineshaft's own rock stands in front (#863)")
	assert_eq(HSWalls.style(-1, "MIN", "CEL"), "mine" if old_kit and not HSMineshaft.on() else "", "the forgotten coal workings: the same")
	assert_eq(HSWalls.style(-1, "CEL", "MIN"), "cellar" if old_kit else "works", "the wine cellar: old brick")
	assert_eq(HSWalls.style(0, "FRZ", "CAK"), "works", "the walk-in freezer")
	assert_eq(HSWalls.style(0, "BIN", "CAK"), "cafe_ground", "the bin yard sees the café's back")
	assert_eq(HSWalls.style(1, "", "CFU"), "cafe_upper", "the café's shut upper storey keeps its street front")
	assert_eq(HSWalls.style(2, "ROF", "PLT"), "roof")
	assert_eq(HSWalls.style(2, "", "ROF", "parapet"), "parapet")
	for s: String in HSWalls.STYLES:
		assert_true(ResourceLoader.exists(HSWalls.TEXTURES + str(HSWalls.STYLES[s][2]) + ".png"), "%s has its sheet" % s)


func test_runs_cover_every_room_and_stop_at_corners_and_doors() -> void:
	var rooms := {}
	for k in range(HSRooms.LOWEST, HSRooms.HIGHEST + 1):
		for r: Dictionary in HSWalls.runs(k):
			assert_gt(float(r.b) - float(r.a), 0.0, "a run has a length (%s)" % [r])
			rooms[r.room] = true
			# Nothing of a run lies across a door's gap on its line.
			for d: Array in HSRooms.DOORS:
				if int(d[0]) != k:
					continue
				var span := HSShell.door_span(d)
				var at: Vector2 = d[3]
				if (span[2] == (r.o == "v")) and roundi(at.x if span[2] else at.y) == int(r.line):
					var g0 := float(span[0])
					var g1 := g0 + float(span[1])
					assert_true(float(r.b) <= g0 + 0.001 or float(r.a) >= g1 - 0.001, "run %s clear of door %s" % [r, d])
	for room: Dictionary in HSRooms.rooms():
		# #863: the mine's rooms are walled by the mineshaft's own rock (HSMineshaft.linings, test_high_street_mine_breach)
		if HSMineshaft.on() and room.code in ["MIN", "HED", "INC", "DRF", "UVL"]:
			continue
		if room.kind == HSRooms.ROOM and not room.code in HSWalls.ROUGH:  # the coal workings stay rough (#823)
			assert_true(rooms.has(room.code), "%s has dressed walls" % room.code)
	# The hall's long south wall: a door end and corners, trimmed by half a wall at an inside corner.
	var hall: Array = HSWalls.runs(0).filter(func(r: Dictionary) -> bool: return r.room == "HAL" and r.o == "h" and int(r.line) == 0)
	assert_eq(hall.size(), 2, "the hall's front wall, either side of the front door")
	assert_almost_eq(float(hall[0].a), -22.0 + HSWalls.T, 0.001, "stops at the café wall's face")
	assert_eq(hall[0].end_a, "corner_in")
	assert_eq(hall[0].end_b, "door")


func test_plan_is_thin_and_keeps_doorways_clear() -> void:
	var plan := HSWalls.plan()
	assert_gt(plan.size(), 800, "a full dressing")
	var by_piece := {}
	for p: Dictionary in plan:
		by_piece[p.piece] = int(by_piece.get(p.piece, 0)) + 1
	for piece: String in ["seg_interior", "bay_panel", "corner_interior", "seg_facade_ground", "seg_facade_upper", "bay_window",
			"seg_parapet", "pilaster", "pier", "jamb", "head", "key", "sconce_body", "sconce_glow"]:
		assert_gt(int(by_piece.get(piece, 0)), 0, "the plan uses %s" % piece)
	assert_eq(by_piece.sconce_body, by_piece.sconce_glow, "a globe on every lamp")
	for p: Dictionary in plan:
		if p.piece == "pier" and is_equal_approx((p.xf as Transform3D).origin.z, HSWalls.T):
			assert_true(HSWalls._clear_of_posts((p.xf as Transform3D).origin.x), "a pier on the front stands clear of the lamps and the flagpole")
	var heads := 0
	for d: Array in HSRooms.DOORS:
		if HSWalls.cased(d):
			heads += 1
	assert_eq(by_piece.head, heads, "a beam over every cased doorway")
	assert_false(HSWalls.cased([0, "HAL", "ANT", Vector2(7, -18), 2.0]), "the glass door keeps its own surround")
	assert_false(HSWalls.cased([1, "MEZ", "ATR", Vector2(-16, -8.5), 3.0]), "a gap in a railing takes no casing")


func test_build_is_visual_only_on_both_layouts() -> void:
	for seed_value: int in [0, 1]:
		await _load(seed_value)
		var root := lvl.get_node_or_null("WallDressing")
		assert_not_null(root, "the dressing is on the level (seed %d)" % seed_value)
		if root == null:
			continue
		assert_gt(int(lvl.walls.meshes), 40, "a mesh per room and sheet")
		assert_lt(int(lvl.walls.meshes), 260, "merged, not a node per piece")
		assert_gt(int(lvl.walls.triangles), 10000)
		assert_lt(int(lvl.walls.triangles), 120000, "inside the level's triangle budget")
		assert_eq(root.find_children("*", "CollisionShape3D", true, false).size(), 0, "no collider")
		assert_eq(root.find_children("*", "StaticBody3D", true, false).size(), 0, "no body")
		for mi: MeshInstance3D in root.get_children():
			var arrays := mi.mesh.surface_get_arrays(0)
			assert_eq((arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size(), (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "UVs on every vertex")
			assert_true(mi.has_meta("no_batch"), "kept out of the flat-colour batches")
			assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		# Every dressed mesh hugs the building: inside the plan's box (mirrored or not), grown by the deepest piece.
		var box := AABB(Vector3(HSRooms.PLAN.position.x - 0.5, Storey.y(HSRooms.LOWEST) - 0.1, HSRooms.PLAN.position.y - 0.5),
			Vector3(HSRooms.PLAN.size.x + 1.0, Storey.HEIGHT * (HSRooms.HIGHEST - HSRooms.LOWEST + 1) + 2.0, HSRooms.PLAN.size.y + 1.0))
		for mi: MeshInstance3D in root.get_children():
			var a := mi.get_aabb()
			assert_true(box.encloses(a), "%s stays on the building (%s)" % [mi.name, a])
		# The hall's public sheet is on the hall; the mirror flips x and keeps faces outward.
		var hall := root.get_node_or_null("Walls_HAL_hs_wall_public") as MeshInstance3D
		assert_not_null(hall)
		if hall != null:
			var c := hall.get_aabb().get_center()
			assert_true(c.x > 0.0 if seed_value == 1 else c.x < 0.0, "the hall's walls are on the hall's side of the plan")
			assert_true(_faces_out(hall), "triangles wind with their normals (seed %d)" % seed_value)


## Do the mesh's triangles wind the way their normals point (Godot: clockwise from the front)?
func _faces_out(mi: MeshInstance3D) -> bool:
	var arrays := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var good := 0
	var bad := 0
	for t in range(0, idx.size(), 3):
		var face := (v[idx[t + 2]] - v[idx[t]]).cross(v[idx[t + 1]] - v[idx[t]])
		if face.length() < 0.000001:
			continue
		if face.dot(n[idx[t]]) > 0.0:
			good += 1
		else:
			bad += 1
	return good > 0 and bad == 0


func test_signage() -> void:
	await _load(0)
	var root := lvl.get_node_or_null("Signage")
	assert_not_null(root)
	assert_eq(int(lvl.signage.signs), 4, "the name board, the blade sign, two Open signs")
	assert_eq(int(lvl.signage.labels), 6, "two lines on the board, both faces of the blade, an Open each")
	assert_eq(root.find_children("*", "CollisionShape3D", true, false).size(), 0, "no collider")
	var board := root.get_node("NameBoard") as Node3D
	assert_almost_eq(board.position.z, HSHall.COUNTER_WALL_Z + Level.WALL_T / 2.0, 0.2, "on the tellers' wall, the hall's side")
	assert_gt(board.position.y - 0.53, HSHall.SCREEN_TOP, "its frame clears the counter's screens")
	var blade := root.get_node("BladeSign") as Node3D
	assert_gt(blade.position.y - 1.1, 1.8, "the blade's board hangs over head height")
	for l: Label3D in root.find_children("*", "Label3D", true, false):
		assert_ne(l.text, "", "wording on every face")
	await _load(1)
	root = lvl.get_node_or_null("Signage")
	assert_almost_eq((root.get_node("NameBoard") as Node3D).position.x, -HSSignage.NAME_AT.x, 0.001, "mirrored with the layout")
