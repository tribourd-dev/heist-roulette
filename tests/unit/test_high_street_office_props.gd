extends GutTest
## High Street's notice board and nine office and back-room props at the art bar
## (#790, #735, #736, #738 to #741, #745, #756, #757): the ten kinds come from
## the third props file with normals and UVs and stay inside the boxes their
## stand-ins filled; the notice board hangs at eye height on its wall's face.
## And two fixes from the same round: a landing's two stair signs share a post
## instead of a spot, and a room's name plate lies flat on its own wall.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## kind -> the box it stays in: [min, max] (as the builder's BOXES; the board's z is from its wall's face).
const BOXES := {
	"notice_board": [Vector3(-0.60, 1.16, 0.0), Vector3(0.60, 2.16, 0.06)],
	"globe_stand": [Vector3(-0.325, 0.0, -0.325), Vector3(0.325, 1.15, 0.325)],
	"floor_lamp": [Vector3(-0.225, 0.0, -0.225), Vector3(0.225, 1.70, 0.225)],
	"photocopier": [Vector3(-0.50, 0.0, -0.35), Vector3(0.50, 1.05, 0.35)],
	"server_cab": [Vector3(-0.35, 0.0, -0.50), Vector3(0.35, 2.00, 0.50)],
	"workbench": [Vector3(-1.00, 0.0, -0.40), Vector3(1.00, 1.10, 0.40)],
	"safe_box": [Vector3(-0.35, 0.0, -0.30), Vector3(0.35, 0.90, 0.30)],
	"coin_sacks": [Vector3(-0.55, 0.0, -0.45), Vector3(0.55, 0.75, 0.45)],
	"tool_chest": [Vector3(-0.50, 0.0, -0.25), Vector3(0.50, 1.00, 0.25)],
	"canteen_set": [Vector3(-0.90, 0.0, -0.95), Vector3(0.90, 0.95, 0.95)],
}
const LOOKS := {"notice_board": 3}
## The art bar's guide for one prop; a cabinet of rack units and a table with four chairs get a little more.
const GUIDE := {"server_cab": 1700, "canteen_set": 1700}
const GUIDE_DEFAULT := 1500


func _level(seed_value: int) -> HighStreetLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("high_street")
	return h.level


func _has_kit() -> bool:
	return HSArtProps.available() and HSArtProps.has("notice_board")


func test_the_kit_holds_the_kinds_inside_their_boxes() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS): the dressing kit's stand-ins stay")
		return
	for kind: String in BOXES:
		assert_eq(HSArtProps.variants(kind), int(LOOKS.get(kind, 1)), "%s: its looks" % kind)
		assert_eq(HSDressing._size(kind).x, BOXES[kind][1].x - BOXES[kind][0].x, "%s: as wide as the dressing plans it" % kind)
		for i in HSArtProps.variants(kind):
			var name := kind if i == 0 else "%s_v%d" % [kind, i]
			assert_true(HSArtProps.has(name), "%s is in the kit" % name)
			var tris := HSArtProps.triangles(name)
			assert_gt(tris, 300, "%s is modelled (%d triangles)" % [name, tris])
			assert_lte(tris, int(GUIDE.get(kind, GUIDE_DEFAULT)), "%s: %d triangles, within the guide" % [name, tris])
			var lo: Vector3 = BOXES[kind][0] - Vector3.ONE * 0.005
			var hi: Vector3 = BOXES[kind][1] + Vector3.ONE * 0.005
			var outside := 0
			for key: String in HSArtProps._kit[name]:
				assert_true(key in [HSArtProps.PAINT, HSArtProps.ART, HSArtProps.LAMP], "%s: key %s" % [name, key])
				var part: Dictionary = HSArtProps._kit[name][key]
				assert_eq(part.v.size(), part.n.size(), "%s: a normal per corner" % name)
				assert_eq(part.v.size(), part.uv.size(), "%s: a UV per corner" % name)
				for v: Vector3 in part.v:
					if v.x < lo.x or v.y < lo.y or v.z < lo.z or v.x > hi.x or v.y > hi.y or v.z > hi.z:
						outside += 1
				for uv: Vector2 in part.uv:
					if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
						outside += 1
			assert_eq(outside, 0, "%s stays inside its stand-in's box, its UVs on the sheet" % name)
	assert_true(HSArtProps._kit["notice_board"].has(HSArtProps.ART), "the board's posters come from the pictures' sheet")
	assert_true(HSArtProps._kit["floor_lamp"].has(HSArtProps.LAMP), "the floor lamp's shade is lit")
	assert_true(HSArtProps._kit["server_cab"].has(HSArtProps.LAMP), "the server cabinet has lit pilot lamps")


func test_floor_kinds_keep_their_footprints() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	for kind: String in BOXES:
		if kind == "notice_board":
			continue
		var s := HSDressing._size(kind)
		assert_almost_eq(s, BOXES[kind][1] - BOXES[kind][0], Vector3.ONE * 0.001, "%s: the box is the collider the dressing plans" % kind)
		assert_true(HSDressing._solid(kind), "%s keeps its collider" % kind)


func test_notice_boards_hang_at_eye_height_on_their_walls() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	var lvl := _level(0)
	var boards := 0
	for row: Dictionary in lvl.dressing.placed:
		if row.kind != "notice_board":
			continue
		var out := HSWallHang.offset(row)
		if is_nan(out):
			continue
		boards += 1
		assert_almost_eq(out, Level.WALL_T / 2.0 + HSWallHang.SKIN, 0.001, "the board in %s: on its wall's face" % row.room)
	assert_gte(boards, 4, "notice boards on the offices' and back rooms' walls: %d" % boards)
	var lowest := INF
	for v: Vector3 in HSArtProps._kit["notice_board"][HSArtProps.PAINT].v:
		lowest = minf(lowest, v.y)
	assert_gt(lowest, 1.0, "a board hangs at eye height, not on the floor")
	assert_eq(HSArtProps.variant("notice_board", Vector3(3, 0, 4)), HSArtProps.variant("notice_board", Vector3(3, 0, 4)), "the same wall, the same board")


func test_a_landings_two_stair_signs_share_a_post() -> void:
	var spots: Array[Vector3] = []
	var down := HSDressing._sign_spot(spots, Vector3(14.55, 5.6, -23.4), false)
	var up := HSDressing._sign_spot(spots, Vector3(14.45, 5.6, -23.4), true)
	assert_eq(down, Vector3(14.55, 5.6, -23.4), "the first sign stands where it was planned")
	assert_eq(Vector2(up.x, up.z), Vector2(down.x, down.z), "the second shares its post")
	assert_almost_eq(up.y - down.y, HSDressing.SIGN_STACK, 0.001, "the way up over the way down")
	var far := HSDressing._sign_spot(spots, Vector3(14.5, 1.9, -23.4), true)
	assert_eq(far, Vector3(14.5, 1.9, -23.4), "another storey's landing is another spot")
	for mirror_seed in [0, 1]:
		var lvl := _level(mirror_seed)
		var signs := lvl.find_children("Sign*", "WorldSign", true, false)
		var through := 0
		for i in signs.size():
			for j in range(i + 1, signs.size()):
				var a: Vector3 = (signs[i] as Node3D).position
				var b: Vector3 = (signs[j] as Node3D).position
				if absf(a.y - b.y) < 0.4 and Vector2(a.x - b.x, a.z - b.z).length() < 0.6:
					through += 1
		assert_eq(through, 0, "seed %d: no two stair signs through each other" % mirror_seed)


func test_name_plates_lie_flat_on_their_rooms_walls() -> void:
	for mirror_seed in [0, 1]:
		var lvl := _level(mirror_seed)
		var flat := 0
		for code: String in HSDressing.ROOMS:
			var plate := lvl.get_node_or_null("Plate_%s" % code) as WorldSign
			if plate == null or plate._seek > 0:
				continue  # no plate, or one still looking for a wall (an open room)
			flat += 1
			var front: Vector3 = plate.position + plate.basis.z * 0.6
			if lvl.mirrored:
				front.x = -front.x
			var inside := false
			for r: Rect2 in HSRooms.room(code).rects:
				if r.has_point(Vector2(front.x, front.z)):
					inside = true
			assert_true(inside, "seed %d: %s's plate faces into its room" % [mirror_seed, code])
			assert_eq(plate.find_children("Face*", "Label3D", false, false).size(), 1, "%s's plate: one face, its back on the wall" % code)
		assert_gte(flat, 12, "seed %d: plates flat on a wall: %d" % [mirror_seed, flat])
