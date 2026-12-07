extends GutTest
## High Street's hand-placed rooms (#855, HSRoomLayouts): the ten rooms the
## owner called empty and out of place each have a role in the heist, the main
## pieces of the room they claim to be, a floor density over HSRoomLayouts'
## bound, every piece against a wall or in a group (none stranded), nothing in
## a door's or a stair's keep-clear or a way in, on a person's spot or over a
## route's thing, and standing room at each of those. The build places every
## row on layout 0 and on a mirrored layout, and the boiler room is smaller.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const ROOMS: Array[String] = ["MTG", "CAF", "LOA", "BOI", "PLT", "LOK", "CSH", "MGR", "CNT1", "REC"]
## The pieces that make each room the room it claims to be.
const MAIN := {
	"MTG": ["meeting_table", "sideboard"], "CAF": ["serving_counter", "cafe_set"], "LOA": ["loan_desk", "sofa"],
	"BOI": ["boiler", "pump", "rack_row"], "PLT": ["pump", "generator"], "LOK": ["lockers", "bench"],
	"CSH": ["count_table", "desk_drawers", "cash_cage"], "MGR": ["exec_desk", "bookcase", "lounge_set"],
	"CNT1": ["canteen_set", "serving_counter"], "REC": ["records_shelf", "filing_row"],
}

var heist


func after_each() -> void:
	if heist != null:
		remove_child(heist)
		heist.free()
		heist = null
	await wait_physics_frames(2)


func test_every_room_has_a_role_and_its_main_pieces() -> void:
	for code: String in ROOMS:
		assert_true(HSRoomLayouts.has(code), "%s: placed by hand" % code)
		var roles: Array = HSRoomRoles.ROWS[code].roles
		assert_false(roles.is_empty() or HSRoomRoles.ROLE_NONE in roles, "%s: a role in the heist (%s)" % [code, roles])
		var kinds: Array[String] = []
		for row: Dictionary in HSRoomLayouts.rows(code):
			kinds.append(row.kind)
		for kind: String in MAIN[code]:
			assert_has(kinds, kind, "%s: its %s" % [code, kind])


func test_every_room_is_furnished_to_the_bound() -> void:
	for code: String in ROOMS:
		var d := HSRoomLayouts.density(code)
		assert_gte(float(d.per_100), HSRoomLayouts.MIN_PER_100, "%s: %d pieces in %.0f m2" % [code, d.count, d.area])
		assert_gte(float(d.cover), HSRoomLayouts.MIN_COVER, "%s: %.0f%% of its floor furnished" % [code, 100.0 * float(d.cover)])


## Every rule of HSRoomLayouts.problems: inside the walls, no two pieces crossing, the doors' and stairs'
## keep-clears and the ways in clear, nobody's spot under a piece, nothing stranded, standing room at each
## route's thing (a combination's drawer, the safe book, the badge hook, the breaker, the rota, the cutters).
func test_no_layout_breaks_the_rules() -> void:
	for code: String in ROOMS:
		var bad := HSRoomLayouts.problems(code)
		assert_eq(bad.size(), 0, "%s: %s" % [code, "; ".join(bad)])


## A clear box inside every door of the ten rooms (its width and 1.5 m in): the doors' squares are in
## problems(); this is the plain rule the brief asks for, the lockers' back door's swing in it.
func test_door_approaches_are_clear() -> void:
	for code: String in ROOMS:
		var room: Dictionary = HSRooms.room(code)
		var k := int(room.k)
		var r: Rect2 = room.rects[0]
		for d: Array in HSRooms.doors_of(k, code):
			var c: Vector2 = d[3]
			var w := float(d[4])
			var along_x := absf(c.y - r.position.y) < 0.01 or absf(c.y - r.end.y) < 0.01
			var into := 1.0 if (along_x and absf(c.y - r.position.y) < 0.01) or (not along_x and absf(c.x - r.position.x) < 0.01) else -1.0
			var box := Rect2(c.x - w / 2.0, c.y, w, 1.5 * into).abs() if along_x else Rect2(c.x, c.y - w / 2.0, 1.5 * into, w).abs()
			for row: Dictionary in HSRoomLayouts.solids(code):
				assert_false((row.fp as Rect2).intersects(box), "%s %s: in the way of the door at %s" % [code, row.kind, c])


## The boiler room gave up its east 4 m (east of x 28 is earth under the yard): the stair door, the
## cutters and the vault guard's round point are still inside it.
func test_the_boiler_room_is_smaller() -> void:
	var boi: Rect2 = HSRooms.room("BOI").rects[0]
	assert_eq(boi, Rect2(17, -34, 11, 16))
	assert_true(HSRooms.door_on_edge(-1, "SST", "BOI", Vector2(17, -21)), "the stair's door still opens into it")
	var c: Vector3 = HSRouteProps.CUTTERS.BOI
	assert_eq(HSRooms.room_at(-1, c.x, c.z), "BOI", "tonight's cutters lie in it")
	assert_eq(HSRooms.room_at(-1, 24, -26), "BOI", "the vault guard's round still comes up into it")


## The build places every hand-placed row (layout 0, and mirrored on layout 1), and nothing of the grid's:
## its notice boards too, where its tall pieces leave the wall bare (test_high_street_office_props: seen).
func test_the_build_places_every_row() -> void:
	for s in [0, 1]:
		heist = HeistScript.new()
		heist.layout_seed = s
		add_child(heist)
		var players := Node3D.new()
		add_child(players)
		heist.players_root = players
		heist._swap_level("high_street")
		var lvl: HighStreetLevel = heist.level
		for code: String in ROOMS:
			var want := 0
			var boards := 0
			for row: Dictionary in HSRoomLayouts.rows(code):
				if HSDressing.kind_ok(row.kind):
					if row.get("decor", false):
						boards += 1
					else:
						want += 1
			var got := 0
			var other := 0
			var got_boards := 0
			for p: Dictionary in lvl.dressing.placed:
				if p.room != code:
					continue
				if p.get("decor", false):
					if p.kind == "notice_board":
						assert_true(p.get("authored", false), "seed %d %s: its own notice board, not the grid's" % [s, code])
						got_boards += 1
					continue
				if p.get("authored", false):
					got += 1
				else:
					other += 1
			assert_eq(got, want, "seed %d %s: every row placed" % [s, code])
			assert_eq(other, 0, "seed %d %s: nothing of the grid's" % [s, code])
			assert_eq(got_boards, boards, "seed %d %s: its notice board" % [s, code])
		remove_child(heist)
		heist.free()
		heist = null
		await wait_physics_frames(2)
