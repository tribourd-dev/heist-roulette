extends GutTest
## High Street's room dressing (#619): the Grand Bank polish pass's island counts
## room by room, the share of 4 x 4 m floor cells left bare, nothing standing in
## a way in, a door, a stair or a reach, a sign on every stair, and no floating
## text. Layout 0 (and 1 for the labels).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## Labels under these nodes are live feedback, not signs (as test_no_floating_text).
const FEEDBACK := ["Civilian", "Guard", "Teller", "Manager", "Customer", "Police", "GoldBar", "LootBag", "DepositRoulette",
	"Founder", "Statue", "Party", "Cake", "Sabot", "Hood", "Tape", "Voice", "Bubble", "Tool", "Jack", "Manual"]
## The bar's patch (GBPolishRooms: no floor patch about 4 x 4 m with nothing on it, outside a walkway).
const PATCH := 4.0
## The most of the floor cells (share) left bare: 0.16 on layout 0 (24 of 152) after the density pass (0.49 before it). The rest
## is the Grand Bank's overheads (ceiling pieces), not in the kit yet.
const MAX_BARE_SHARE := 0.2
## Rooms that fall short of the Grand Bank's island count, and why (see the PR's notes). (The plant room was
## here; since #855 it is one of the hand-placed rooms, held to test_high_street_room_layouts instead.)
const SHORT := {}

var heist
var lvl: HighStreetLevel


func after_each() -> void:
	if heist != null:
		remove_child(heist)
		heist.free()
		heist = null
	await wait_physics_frames(2)


func _build(layout_seed: int) -> void:
	heist = HeistScript.new()
	heist.layout_seed = layout_seed
	add_child(heist)
	var players := Node3D.new()
	add_child(players)
	heist.players_root = players
	heist._swap_level("high_street")
	lvl = heist.level


## Each dressed room has the Grand Bank's island count for its room (every kit kind
## of its list placed), except the rooms in SHORT and the rooms placed by hand (HSRoomLayouts, #855: their
## pieces and density are test_high_street_room_layouts').
func test_counts_follow_the_grand_bank() -> void:
	_build(0)
	for code: String in HSDressing.ROOMS:
		if HSRoomLayouts.has(code):
			continue
		var s: Dictionary = lvl.dressing.rooms[code]
		if SHORT.has(code):
			assert_lt(int(s.islands), int(s.target), "%s: short, as SHORT says" % code)
			continue
		assert_gte(int(s.islands), int(s.target), "%s: %d of the Grand Bank's %d islands" % [code, s.islands, s.target])


func test_every_dressed_room_has_furniture() -> void:
	_build(0)
	for code: String in HSDressing.ROOMS:
		var s: Dictionary = lvl.dressing.rooms[code]
		if not SHORT.has(code):
			assert_gt(int(s.islands) + int(s.cabinets), 0, "%s: some furniture" % code)


## The floor cut into 4 x 4 m cells (per room, from its corner): a cell is bare when
## no placed piece's footprint touches it. Over all dressed rooms the bare share
## stays within MAX_BARE_SHARE (a ceiling: see the constant).
func test_bare_floor_share_stays_within_the_ceiling() -> void:
	_build(0)
	var placed: Array = lvl.dressing.placed
	var bare_all := 0
	var total_all := 0
	for code: String in HSDressing.ROOMS:
		var room: Dictionary = HSRooms.room(code)
		var pieces: Array[Rect2] = []
		for p: Dictionary in placed:
			if p.room == code:
				pieces.append(p.fp)
		for r: Rect2 in room.rects:
			var x := r.position.x + PATCH / 2.0
			while x < r.end.x:
				var z := r.position.y + PATCH / 2.0
				while z < r.end.y:
					total_all += 1
					if not _touched(Rect2(x - PATCH / 2.0, z - PATCH / 2.0, PATCH, PATCH), pieces):
						bare_all += 1
					z += PATCH
				x += PATCH
	var share := float(bare_all) / float(maxi(1, total_all))
	assert_lte(share, MAX_BARE_SHARE, "bare floor share %.2f (%d of %d cells)" % [share, bare_all, total_all])


func _touched(cell: Rect2, pieces: Array[Rect2]) -> bool:
	for fp in pieces:
		if cell.intersects(fp):
			return true
	return false


## No piece stands within WALK of a way in, or on a door or a stair (per storey). The grid's rule; a piece
## placed by hand (HSRoomLayouts, #855) is held to HSRoomLayouts.problems instead: the ways in by WALK, the
## doors' and stairs' squares, the people's spots and walks by a body, standing room at each route's thing
## (test_high_street_room_layouts). A loans desk stands within REACH of its customer, as it should.
func test_ways_in_and_stairs_stay_clear() -> void:
	_build(0)
	var segs := HSDressing._segments()
	var keep: Dictionary = lvl.dressing.keep
	for p: Dictionary in lvl.dressing.placed:
		if p.get("authored", false):
			continue
		var fp: Rect2 = p.fp
		# Wall pieces (and boards) stand on the wall, not on the floor the ways in cross: only the floor pieces keep the walks.
		for seg: Array in (segs.get(int(p.k), []) if HSDressing._solid(p.kind) else []):
			var a: Vector2 = seg[0]
			var b: Vector2 = seg[1]
			for i in range(0, 21):
				var at := a.lerp(b, i / 20.0)
				assert_false(fp.grow(HSDressing.WALK).has_point(at),
					"%s %s at %s: a way in passes it" % [p.room, p.kind, at])
		# (A cabinet's room is found against its wall's line, then it steps out of the wall: FIT_GAP.)
		var slack := HSDressing.WALL_GAP - HSDressing.FIT_GAP if p.wall else 0.0
		for kr: Rect2 in keep.get(int(p.k), []):
			assert_false(fp.intersects(kr.grow(-slack)), "%s %s %s vs keep %s: in a door, stair or reach" % [p.room, p.kind, fp, kr])


## A sign at the foot and the head of every stair but the hall's (#618), each on a wall or a post.
func test_every_stair_is_signed() -> void:
	_build(0)
	await wait_physics_frames(6)  # a sign finds its wall on the first physics frames
	var signs := lvl.find_children("Sign*", "WorldSign", true, false)
	assert_eq(signs.size(), 2 * (HSLinks.STAIRS.size() - 1), "two signs a flight, the hall's stair excepted")
	for s: WorldSign in signs:
		var on_post := s.get_node_or_null("Post") != null or s.get_node_or_null("Rod") != null
		var one_face := s.find_children("Face*", "Label3D", false, false).size() == 1
		assert_true(on_post or one_face, "%s: on a wall or a post" % s.name)


func test_no_floating_text_on_high_street() -> void:
	_build(1)
	await wait_physics_frames(6)
	var out: Array[String] = []
	for n in lvl.find_children("*", "Label3D", true, false):
		var l := n as Label3D
		if l.billboard == BaseMaterial3D.BILLBOARD_DISABLED or l.text == "":
			continue
		var path := str(lvl.get_path_to(l))
		if FEEDBACK.any(func(f: String) -> bool: return path.contains(f)) or _carried(l.get_parent()):
			continue
		out.append("%s (%s)" % [path, l.text.replace("\n", " ")])
	assert_eq(out, [] as Array[String], "labels floating in the air on High Street")


## Loot and tools: their marks are feedback.
func _carried(n: Node) -> bool:
	var s: Script = n.get_script() if n != null else null
	while s != null:
		if s.resource_path.ends_with("carryable.gd"):
			return true
		s = s.get_base_script()
	return false


## The kit is in the build and its kinds are read from it (not GBPolishKit's boxes).
func test_the_blender_kit_is_used() -> void:
	assert_true(HSDressing.uses_kit(), "the kit's .glb is in assets/models/high_street")
	_build(0)
	HSDressing._read_kit()
	assert_gt(HSDressing._kit.size(), 0, "kinds read from the kit")
	for p: Dictionary in lvl.dressing.placed:
		assert_true(HSDressing._kit.has(p.kind), "%s is a kit kind" % p.kind)


## The density pass: the props kit's pieces in the rooms that use them, the mood's
## wall pieces along the walls, and a name plate on (nearly) every dressed room.
func test_density_props_walls_and_plates() -> void:
	assert_true(HSDressing.uses_props(), "the room props kit is in assets/models/high_street")
	_build(0)
	var records := 0
	var decor := 0
	for p: Dictionary in lvl.dressing.placed:
		if p.room == "ARC" and p.kind == "records_shelf":
			records += 1
		if p.get("decor", false):
			decor += 1
	assert_gte(records, 3, "the archive's records shelves")
	assert_gte(decor, 40, "wall pieces along the walls: %d" % decor)
	# The deposit hall's plate is HSDepositHall's now (#836: Plate_DEP), not the dressing's.
	assert_gte(int(lvl.dressing.plates), 14, "name plates on the dressed rooms: %d" % int(lvl.dressing.plates))
	assert_not_null(lvl.find_child("Plate_DEP", true, false), "and the deposit hall's own")


## The overheads (#619): every ceiling piece hangs from the ceiling's underside and its lowest
## point stays at FLOOR_CLEAR (3.0 m) or higher above its floor, so no head walks under it.
func test_overheads_hang_above_head_height() -> void:
	assert_true(HSOverheads.uses_kit(), "the overheads kit is in assets/models/high_street")
	_build(0)
	var placed: Array[Dictionary] = lvl.overheads.placed
	assert_gt(placed.size(), 60, "overheads placed on layout 0: %d" % placed.size())
	for p: Dictionary in placed:
		var k := int(p.k)
		assert_eq(p.y, HSOverheads.ceiling(k), "%s in %s hangs from the ceiling" % [p.kind, p.room])
		var lowest: float = float(p.y) - float(p.drop)
		# under the street's thicker slab (storey -1) the ceiling, and so every piece, is UNDER_GROUND lower
		assert_gte(lowest, HSOverheads.ceiling(k) - Level.WALL_H + HSOverheads.FLOOR_CLEAR,
			"%s in %s: lowest point %.2f m above its floor" % [p.kind, p.room, lowest - Storey.y(k)])
		assert_lt(Storey.y(k) + 1.8, lowest, "%s in %s: a 1.8 m head walks under it" % [p.kind, p.room])


## No overhead hangs over a way in, a door, a stair, an interactable's reach or a light-well:
## the keep-clear rects the floor dressing keeps, and the slab's holes above the room.
func test_overheads_clear_of_routes_doors_stairs_and_holes() -> void:
	_build(0)
	var keep: Dictionary = lvl.dressing.keep
	var segs := HSDressing._segments()
	for p: Dictionary in lvl.overheads.placed:
		var k := int(p.k)
		var fp: Rect2 = p.fp
		for kr: Rect2 in keep.get(k, []):
			assert_false(fp.intersects(kr), "%s in %s vs keep %s" % [p.kind, p.room, kr])
		for r: Rect2 in lvl.holes_at(Storey.y(k) + Storey.HEIGHT):
			assert_false(fp.intersects(r), "%s in %s over a hole %s" % [p.kind, p.room, r])
		for seg: Array in segs.get(k, []):
			var a: Vector2 = seg[0]
			var b: Vector2 = seg[1]
			for i in range(0, 21):
				var at := a.lerp(b, i / 20.0)
				if fp.has_point(at):
					assert_gt(float(p.y) - float(p.drop), Storey.y(k) + 1.8, "%s over a way in at %s" % [p.kind, at])


## The kit's meshes fit their footprints (each kind's triangles inside its size, to 1 cm),
## and every palette key the kit uses is in HSOverheads.PALETTE.
func test_overheads_kit_fits_its_footprints() -> void:
	HSOverheads._read_kit()
	assert_gt(HSOverheads._kit.size(), 0, "kinds read from the overheads kit")
	for kind: String in HSOverheads._kit:
		assert_true(HSOverheads.KINDS.has(kind), "%s is a known overhead kind" % kind)
		var s: Vector3 = HSOverheads.KINDS[kind].size
		for key: String in HSOverheads._kit[kind]:
			assert_true(HSOverheads.PALETTE.has(key), "%s: palette key %s" % [kind, key])
			var tri: PackedVector3Array = HSOverheads._kit[kind][key]
			for v: Vector3 in tri:
				assert_lte(absf(v.x), s.x / 2.0 + 0.01, "%s: x %.3f outside its footprint" % [kind, v.x])
				assert_lte(absf(v.z), s.z / 2.0 + 0.01, "%s: z %.3f outside its footprint" % [kind, v.z])
				assert_true(v.y <= 0.01 and v.y >= -s.y - 0.01, "%s: y %.3f outside its hang" % [kind, v.y])


## The modelled props (#619 finish): every palette key a prop's kit mesh uses is in
## HSDressing.PROPS_PALETTE, and each prop stays inside its footprint (the fern's fronds
## may reach 0.25 m past it; the desk's monitor and lamp stand up to a metre above its top).
func test_modelled_props_fit_their_footprints() -> void:
	HSDressing._read_kit()
	for kind: String in HSDressing.PROPS:
		assert_true(HSDressing._kit.has(kind), "%s is in the props kit" % kind)
		var s: Vector3 = HSDressing.PROPS[kind].size
		for key: String in HSDressing._kit.get(kind, {}):
			assert_true(HSDressing.PROPS_PALETTE.has(key), "%s: palette key %s" % [kind, key])
			for v: Vector3 in HSDressing._kit[kind][key]:
				assert_lte(absf(v.x), s.x / 2.0 + 0.25, "%s: x %.3f outside its footprint" % [kind, v.x])
				assert_lte(absf(v.z), s.z / 2.0 + 0.25, "%s: z %.3f outside its footprint" % [kind, v.z])
				assert_true(v.y >= -0.02 and v.y <= s.y + 1.0, "%s: y %.3f outside its height" % [kind, v.y])
