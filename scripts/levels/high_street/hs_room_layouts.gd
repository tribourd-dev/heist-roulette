class_name HSRoomLayouts
extends RefCounted
## High Street's hand-placed room layouts (#855): the ten rooms the dressing's
## grid planner left idle or wrong (HSDressing's islands sort to a room's middle
## and are dropped wherever a guard's leg or a customer's wander crosses, and its
## Grand Bank lists put coin sacks in the records and a mail cage in the lockers).
## The owner: "make sure that props are placed properly in every room and that
## they are to scale to make sure the rooms dont feel empty and props dont feel
## out of place". Each room is furnished as the room it claims to be, from the
## existing kits: against its walls or in deliberate groups, round the things the
## routes use (a digit's drawer, the safe book, the badge hook, the breaker, the
## staff rota), clear of its doors and its ways in.
##
## HSDressing.plan takes these rows instead of its islands, fillers, cabinets and
## corner pieces for these rooms (its wall pieces and name plates are unchanged),
## and builds, collides and audits them as its own. Plan coordinates, unmirrored
## (HSDressing mirrors them). Pure data and rules: unit-tested without a scene.
##
## A row: [kind, where, along or yaw, (options)].
## - where "N", "S", "E" or "W": against that wall of the room's rect, its back to
##   the wall (HSDressing.WALL_GAP off its line), facing the room; the third value
##   is its centre along the wall (x on N/S, z on E/W).
## - where a Vector2: its centre (plan x, z); the third value is its yaw (degrees:
##   0 faces +z, 90 faces +x, as HSDressing's).
## - options: "scale" (uniform, for a model taller than its room: the boiler),
##   "lift" (m above the floor: a pipe run hung on a wall), "off" (m further off
##   its wall than WALL_GAP).
## - a wall piece (the notice board: not solid) against a wall hangs on that wall's
##   face (HSWallHang finds it at build), instead of the dressing's own boards.

const LAYOUTS := {
	# The café (ground, 10 x 14): the counter on the west wall with the barista
	# behind it and the back counter and the fridge against the wall, tables down
	# the east wall and along the window, two in the middle east of the walk from
	# the door to the kitchen. The staff rota lies on the table by the window
	# (HSRouteProps.STAFF_ROTA).
	"CAF": [
		["serving_counter", Vector2(-29.2, -9.5), 90.0],
		["kitchen", "W", -10.5],
		["vending", "W", -7.8],
		["cafe_set", "E", -12.0], ["cafe_set", "E", -6.4], ["cafe_set", "E", -3.7],
		["cafe_set", "E", -1.2],
		["cafe_set", "S", -30.6],
		["cafe_set", Vector2(-25.3, -11.0), 90.0], ["cafe_set", Vector2(-25.3, -6.0), 90.0],
		["plant_fern", Vector2(-22.68, -13.42), 0.0],
		["umbrella_stand", Vector2(-28.95, -0.45), 0.0],
	],
	# Loans (ground, 10 x 18; the deposit stair's opening takes its middle east):
	# three loan desks along the north wall with a chair before each, two waiting
	# sofas and their tables on the west wall, the brochures' plinth by the hall's
	# door, the files and the copier on the east wall. The south strip is the
	# deposit hall's way in.
	"LOA": [
		["loan_desk", "N", 13.6], ["loan_desk", "N", 15.4], ["loan_desk", "N", 18.6],
		["chair", Vector2(13.6, -15.55), 180.0], ["chair", Vector2(15.4, -15.55), 180.0], ["chair", Vector2(18.6, -15.55), 180.0],
		["sofa", "W", -14.3], ["sofa", "W", -11.5],
		["coffee_table", Vector2(13.75, -14.3), 90.0], ["coffee_table", Vector2(13.75, -11.5), 90.0],
		["display_plinth", Vector2(12.75, -9.0), 0.0],
		["filing_row", "E", -14.6], ["desk_drawers", "E", -5.4], ["photocopier", "E", -3.5],
		["plant_fern", Vector2(21.4, -0.66), 0.0], ["plant_fern", Vector2(12.6, -0.66), 0.0],
		["umbrella_stand", Vector2(21.6, -10.2), 0.0],
		["notice_board", "W", -6.0],
	],
	# The boiler room (B1, 11 x 16 since #855): two boilers on the north wall
	# either side of where the bolt cutters lie, a pump between, the racks and the
	# generator and the switchboard down the east wall under a pipe run, the
	# workbench by the stair door. (The kit's boiler is 3.55 m tall and the room
	# 3.2 m: placed at 0.73, 2.6 m; a boiler made to fit is in ASSET_MANIFEST.)
	"BOI": [
		["boiler", "N", 19.6, {"scale": 0.73}], ["boiler", "N", 26.9, {"scale": 0.73}],
		["pump", "N", 22.1],
		["rack_row", "E", -29.9], ["rack_row", "E", -26.9], ["switchboard", "E", -24.5],
		["generator", "E", -22.2],
		["pipes", "E", -26.0, {"lift": 2.62}],
		["workbench", "S", 21.6], ["tool_chest", "S", 23.5], ["pallet_stack", "S", 25.3], ["stepladder", "S", 27.0],
		["crates", "W", -25.0], ["drum", "W", -27.2], ["drum", "W", -27.85],
		["parcel_cage", "W", -31.0],
		["notice_board", "W", -29.3],
	],
	# The plant room (the roof, 5 x 8): two pumps on the east wall, the generator
	# on the west, the tool chest beside the breaker (north wall, HSRouteProps).
	"PLT": [
		["pump", "E", -28.0], ["pump", "E", -30.2],
		["generator", "W", -31.0],
		["tool_chest", "N", 21.1],
		["drum", "W", -28.9],
	],
	# The meeting room (first floor, 6 x 12): the board table in the middle with
	# its chairs, the credenza and the copier on the north wall (tonight's minutes
	# lie in a drawer between them some nights: HSLayers.DIGIT_2_SPOTS), a
	# sideboard on the east wall, the cooler and the coat stand by the door.
	"MTG": [
		["meeting_table", Vector2(1.0, -30.4), 90.0], ["meeting_table", Vector2(1.0, -28.8), 90.0],
		["sideboard", "N", -0.78], ["photocopier", "N", 3.1],
		["sideboard", "E", -25.0],
		["water_cooler", Vector2(-1.6, -23.0), 0.0],
		["coat_stand", Vector2(3.55, -22.6), 0.0],
		["notice_board", "W", -28.0],
	],
	# The staff lockers (ground, 8 x 12): rows of lockers down both walls with a
	# bench before each run, the aisle down the middle (the back door's way in),
	# a gap on the west wall for the spare badge's hook (HSLayers.BADGE_HOOK).
	"LOK": [
		["lockers", "W", -32.8], ["lockers", "W", -30.8], ["lockers", "W", -25.2], ["lockers", "W", -23.2],
		["lockers", "E", -32.8], ["lockers", "E", -30.8], ["lockers", "E", -28.8], ["lockers", "E", -26.8],
		["lockers", "E", -24.8],
		["bench", Vector2(-20.3, -31.8), 90.0], ["bench", Vector2(-20.3, -24.2), 90.0],
		["bench", Vector2(-15.7, -31.8), -90.0], ["bench", Vector2(-15.7, -26.8), -90.0],
	],
	# The cash office (ground, 8 x 12): two desks on the west wall, the counting
	# table and its trolley on the east, the cash cage in the south-east corner,
	# the safe book's safe (north wall, HSLayers.SAFE_BOOK) between a safe box and
	# the coin sacks, the files on the north wall.
	"CSH": [
		["desk_drawers", "W", -30.0], ["desk_drawers", "W", -27.8], ["desk_drawers", "W", -25.6],
		["count_table", "E", -30.0], ["cash_trolley", "E", -27.6],
		["cash_cage", "E", -24.5],
		["coin_sacks", "N", 1.27],
		["safe_box", "N", -3.3], ["filing_cabinet", "N", -4.5], ["filing_cabinet", "N", -5.1],
		["water_cooler", Vector2(-5.6, -22.6), 0.0],
		["notice_board", "N", -0.9],
	],
	# The manager's office (first floor, 10 x 12): his desk across the north end
	# with his writing table (tonight's first digit, HSLayers.DIGIT_SPOTS) at its
	# side and the drinks cabinet behind, the bookcases on the west wall, a lounge
	# corner on the east for his visitors.
	"MGR": [
		["exec_desk", Vector2(-7.0, -32.0), 0.0],
		["drinks_cabinet", "N", -4.0], ["filing_cabinet", "N", -10.4],
		["bookcase", "W", -30.6], ["bookcase", "W", -28.4], ["desk_drawers", "W", -25.4],
		["globe_stand", Vector2(-11.45, -33.45), 0.0],
		["lounge_set", "E", -26.0],
		["floor_lamp", Vector2(-2.5, -23.6), 0.0],
		["plant_fern", Vector2(-11.36, -22.66), 0.0], ["plant_tall", Vector2(-2.5, -28.3), 0.0],
		["notice_board", "E", -31.5],
	],
	# The staff canteen (first floor, 5 x 12): three tables with their benches on
	# the west wall, the serving counter and two vending machines on the east,
	# the kitchenette on the north wall beside the notice board's drawer (tonight's
	# second digit some nights: HSLayers.DIGIT_2_SPOTS).
	"CNT1": [
		["canteen_set", "W", -31.4], ["canteen_set", "W", -28.6], ["canteen_set", "W", -25.8],
		["serving_counter", "E", -29.0],
		["vending", "E", -25.2], ["vending", "E", -24.25],
		["kitchen", "N", 20.75],
	],
	# Records (first floor, 10 x 12): shelves of records down both walls, filing
	# rows on the north wall either side of the card index (the third digit,
	# HSLayers.DIGIT_SPOTS), a reading table and the map drawers either side of
	# the aisle from the door.
	"REC": [
		["records_shelf", "W", -33.2], ["records_shelf", "W", -31.98], ["records_shelf", "W", -30.76],
		["records_shelf", "W", -29.54], ["filing_cabinet", "W", -28.0],
		["records_shelf", "W", -25.88], ["records_shelf", "W", -24.66],
		["records_shelf", "E", -33.2], ["records_shelf", "E", -31.98], ["records_shelf", "E", -30.76],
		["records_shelf", "E", -29.54], ["filing_cabinet", "E", -28.0],
		["records_shelf", "E", -25.88], ["records_shelf", "E", -24.66],
		["filing_row", "N", -19.6], ["filing_row", "N", -14.4],
		["reading_table", Vector2(-19.6, -27.5), 90.0],
		["map_drawers", Vector2(-14.4, -27.5), -90.0],
		["notice_board", "S", -20.5],
	],
}


static func has(code: String) -> bool:
	return LAYOUTS.has(code)


## The placements of room `code` in HSDressing.plan's row form: {kind, at (plan x, z), yaw, fp (plan rect),
## k, room, y, wall (its back on a wall), filler, scale, authored}. Pure.
static func rows(code: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var room: Dictionary = HSRooms.room(code)
	if room.is_empty() or not LAYOUTS.has(code):
		return out
	var k := int(room.k)
	var r: Rect2 = room.rects[0]
	for spec: Array in LAYOUTS[code]:
		var kind: String = spec[0]
		var opts: Dictionary = spec[3] if spec.size() > 3 else {}
		var s := float(opts.get("scale", 1.0))
		var at: Vector2
		var yaw: float
		var on_wall := spec[1] is String
		if on_wall:
			var d: Vector2 = {"N": Vector2(0, 1), "S": Vector2(0, -1), "W": Vector2(1, 0), "E": Vector2(-1, 0)}[spec[1]]
			yaw = rad_to_deg(atan2(d.x, d.y))
			var wfp := HSDressing._footprint(kind, yaw) * s
			var depth := wfp.x if absf(d.x) > 0.5 else wfp.z
			var off := HSDressing.WALL_GAP + float(opts.get("off", 0.0)) + depth / 2.0
			if absf(d.x) > 0.5:
				at = Vector2((r.position.x if d.x > 0.0 else r.end.x) + d.x * off, float(spec[2]))
			else:
				at = Vector2(float(spec[2]), (r.position.y if d.y > 0.0 else r.end.y) + d.y * off)
		else:
			at = spec[1]
			yaw = float(spec[2])
		var fp3 := HSDressing._footprint(kind, yaw) * s
		if on_wall and kind == "notice_board":  # a wall piece: on the wall's line, its face found at build (HSWallHang)
			var d: Vector2 = {"N": Vector2(0, 1), "S": Vector2(0, -1), "W": Vector2(1, 0), "E": Vector2(-1, 0)}[spec[1]]
			var depth := fp3.x if absf(d.x) > 0.5 else fp3.z
			at -= d * (HSDressing.WALL_GAP + depth / 2.0)
			var line := Rect2(at, Vector2.ZERO).expand(at + d * depth)
			var fp := line.grow_individual(fp3.x / 2.0, 0.0, fp3.x / 2.0, 0.0) if absf(d.x) < 0.5 \
				else line.grow_individual(0.0, fp3.z / 2.0, 0.0, fp3.z / 2.0)
			out.append({"kind": kind, "at": at, "yaw": yaw, "fp": fp, "k": k, "room": code, "y": Storey.y(k), "wall": false,
				"filler": false, "decor": true, "authored": true})
			continue
		out.append({"kind": kind, "at": at, "yaw": yaw, "fp": Rect2(at.x - fp3.x / 2.0, at.y - fp3.z / 2.0, fp3.x, fp3.z),
			"k": k, "room": code, "y": Storey.y(k) + float(opts.get("lift", 0.0)), "wall": on_wall, "filler": false,
			"scale": s, "authored": true})
	return out


# --- The rules each layout is held to (test_high_street_room_layouts) -------------------------

## Two pieces' footprints may touch, not cross (m).
const OVERLAP := 0.01
## A person's spot (a guard's round point, a staff or customer's post or wander) keeps this far from every
## piece (m): the navmesh's agent radius (0.5) and a hand.
const PERSON := 0.6
## A person's walk (a leg of a round or a wander) keeps this far from every piece (m): a body's half width.
const BODY := 0.3
## A piece is grouped when it stands this near a wall (m, its footprint's edge to the room's line: the wall's
## half thickness and WALL_GAP are 0.33) or this near another piece or a route's thing (m: a walkway's
## width and a little, so a table across the aisle from the shelves it serves counts). Else it is stranded.
const WALL_NEAR := 0.4
const GROUP_NEAR := 1.5
## A table with its chairs round it is a group of its own, and may stand in a room's middle.
const CENTREPIECES: Array[String] = ["grand_table_chairs", "meeting_table", "cafe_set", "canteen_set", "lounge_set"]
## Before each route's thing in the room, a square this wide (m) a player stands on, within STAND_REACH of it.
const STAND := 0.8
const STAND_REACH := 1.4
## The least furnishing a layout leaves a room with: floor pieces per 100 m2, and the share of its floor they cover.
const MIN_PER_100 := 7.0
const MIN_COVER := 0.08


## The solid (floor) rows of room `code`.
static func solids(code: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in rows(code):
		if HSDressing._solid(row.kind):
			out.append(row)
	return out


## The route's things in room `code`: [name, plan box (what it stands on), whether it lies on a piece (the
## rota on its table)]. Tonight's second combination number: every room it may be in is listed. Pure.
static func anchors(code: String) -> Array:
	var room: Dictionary = HSRooms.room(code)
	var k := int(room.k)
	var all: Array = [
		["digit_1", HSLayers.DIGIT_SPOTS.digit_1, Vector2(1.2, 0.6), false],
		["digit_3", HSLayers.DIGIT_SPOTS.digit_3, Vector2(1.2, 0.6), false],
		["safe_book", HSLayers.SAFE_BOOK, Vector2(0.8, 0.5), false],
		["badge_hook", HSLayers.BADGE_HOOK, Vector2(0.3, 0.3), false],
		["breaker", HSRouteProps.BREAKER, Vector2(0.9, 0.5), false],
		["staff_rota", HSRouteProps.STAFF_ROTA, Vector2(HSRouteProps.STAFF_ROTA_SIZE.x, HSRouteProps.STAFF_ROTA_SIZE.z), true],
		["cutters", HSRouteProps.CUTTERS.BOI, Vector2(1.0, 0.4), false],
	]
	for r: String in HSLayers.DIGIT_2_SPOTS:
		all.append(["digit_2 " + r, HSLayers.DIGIT_2_SPOTS[r], Vector2(1.2, 0.6), false])
	var out: Array = []
	for a: Array in all:
		var p: Vector3 = a[1]
		if Storey.of(p.y) == k and HSRooms.room_at(k, p.x, p.z) == code:
			var size: Vector2 = a[2]
			out.append([a[0], Rect2(Vector2(p.x, p.z) - size / 2.0, size), a[3]])
	return out


## The people's spots in room `code`: every guard's round point, every staff and customer's post and
## wander, the branch manager's post. Plan (x, z). Pure.
static func people(code: String) -> Array[Vector2]:
	var room: Dictionary = HSRooms.room(code)
	var k := int(room.k)
	var pts: Array[Vector3] = [HSLayers.MANAGER]
	for g: Dictionary in HSPopulation.GUARDS:
		for p: Vector3 in g.route:
			pts.append(p)
	for who: Dictionary in HSPopulation.STAFF + HSPopulation.CUSTOMERS:
		pts.append(who.at)
		for p: Vector3 in who.wander:
			pts.append(p)
	var out: Array[Vector2] = []
	for p: Vector3 in pts:
		if Storey.of(p.y) == k and HSRooms.room_at(k, p.x, p.z) == code:
			out.append(Vector2(p.x, p.z))
	return out


## The legs the people walk inside room `code` (a guard's round, a staff or customer's post to their wander
## points, both ends in the room): [from, to, who]. A piece stands clear of them by BODY, so nobody's walk
## runs through furniture. (A leg out of the room goes by its door, whose square is kept clear.) Pure.
static func walks_of(code: String) -> Array:
	var k := int(HSRooms.room(code).k)
	var out: Array = []
	var paths: Array = []
	for g: Dictionary in HSPopulation.GUARDS:
		paths.append([g.get("name", "guard"), g.route])
	for who: Dictionary in HSPopulation.STAFF + HSPopulation.CUSTOMERS:
		paths.append([who.get("name", "someone"), [who.at] + who.wander])
	for path: Array in paths:
		var pts: Array = path[1]
		for i in range(pts.size() - 1):
			var p := HSDressing._point(pts[i])
			var q := HSDressing._point(pts[i + 1])
			if Storey.of(p.y) == k and Storey.of(q.y) == k and HSRooms.room_at(k, p.x, p.z) == code \
					and HSRooms.room_at(k, q.x, q.z) == code:
				out.append([Vector2(p.x, p.z), Vector2(q.x, q.z), path[0]])
	return out


## The gap between two plan rects (m; 0 where they touch or cross).
static func gap(a: Rect2, b: Rect2) -> float:
	var dx := maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
	var dz := maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	return Vector2(dx, dz).length()


## Room `code`'s floor area (m2) and its pieces' cover: {area, count, cover (share), per_100}. Pure.
static func density(code: String) -> Dictionary:
	var area := 0.0
	for r: Rect2 in HSRooms.room(code).rects:
		area += r.get_area()
	var cover := 0.0
	var n := 0
	for row: Dictionary in solids(code):
		cover += (row.fp as Rect2).get_area()
		n += 1
	return {"area": area, "count": n, "cover": cover / area, "per_100": 100.0 * n / area}


## What breaks the rules in room `code`'s layout, one line each ([] when none). Pure.
static func problems(code: String) -> Array[String]:
	var out: Array[String] = []
	var room: Dictionary = HSRooms.room(code)
	var k := int(room.k)
	var r: Rect2 = room.rects[0]
	var inner := r.grow(-Level.WALL_T / 2.0 + OVERLAP)
	var mine := solids(code)
	var keep := _keep(code)
	var walks: Array = []
	for a: Dictionary in HSWaysIn.approaches():
		var pts: Array = a.path
		for i in range(pts.size() - 1):
			var p := HSDressing._point(pts[i])
			var q := HSDressing._point(pts[i + 1])
			if Storey.of(p.y) == k and Storey.of(q.y) == k:
				walks.append([Vector2(p.x, p.z), Vector2(q.x, q.z), a.get("id", "?")])
	var anchor_list := anchors(code)
	var legs := walks_of(code)
	for row: Dictionary in rows(code):
		if row.get("decor", false):
			continue
		if not inner.encloses(row.fp):
			out.append("%s %s at %s: through a wall (%s)" % [code, row.kind, row.at, row.fp])  # i18n-ignore
	for i in mine.size():
		var row: Dictionary = mine[i]
		var fp: Rect2 = row.fp
		var what := "%s %s at %s" % [code, row.kind, row.at]  # i18n-ignore
		for j in range(i + 1, mine.size()):
			if fp.grow(-OVERLAP).intersects(mine[j].fp):
				out.append("%s: crosses the %s at %s" % [what, mine[j].kind, mine[j].at])  # i18n-ignore
		for kr: Rect2 in keep:
			if fp.intersects(kr):
				out.append("%s: in a door's or a stair's keep-clear %s" % [what, kr])  # i18n-ignore
		for w: Array in walks:
			var grown := fp.grow(HSDressing.WALK)
			for t in 21:
				if grown.has_point((w[0] as Vector2).lerp(w[1], t / 20.0)):
					out.append("%s: within %.1f m of the way in %s" % [what, HSDressing.WALK, w[2]])  # i18n-ignore
					break
		for p: Vector2 in people(code):
			if gap(fp, Rect2(p, Vector2.ZERO)) < PERSON:
				out.append("%s: on a person's spot %s" % [what, p])  # i18n-ignore
		for leg: Array in legs:
			for t in 21:
				var at: Vector2 = (leg[0] as Vector2).lerp(leg[1], t / 20.0)
				if fp.grow(BODY).has_point(at):
					out.append("%s: across %s's walk %s-%s" % [what, leg[2], leg[0], leg[1]])  # i18n-ignore
					break
		for a: Array in anchor_list:
			if not a[2] and fp.intersects(a[1]):
				out.append("%s: over %s" % [what, a[0]])  # i18n-ignore
		# Grouped: by a wall, or by another piece or a route's thing (a table with its chairs is a group of its own).
		var near: bool = row.kind in CENTREPIECES or minf(minf(fp.position.x - r.position.x, r.end.x - fp.end.x),
			minf(fp.position.y - r.position.y, r.end.y - fp.end.y)) <= WALL_NEAR
		for other: Dictionary in mine:
			if other != row and gap(fp, other.fp) <= GROUP_NEAR:
				near = true
		for a: Array in anchor_list:
			if gap(fp, a[1]) <= GROUP_NEAR:
				near = true
		if not near:
			out.append("%s: stranded (no wall, no piece within %.1f m)" % [what, GROUP_NEAR])  # i18n-ignore
	# A player can stand at each of the route's things.
	for a: Array in anchor_list:
		if not _standing_room(a[1], inner, mine):
			out.append("%s: nowhere to stand at %s" % [code, a[0]])  # i18n-ignore
	var d := density(code)
	if float(d.per_100) < MIN_PER_100 or float(d.cover) < MIN_COVER:
		out.append("%s: sparse (%d pieces in %.0f m2: %.1f per 100 m2, %.0f%% covered)" % [code, d.count, d.area, d.per_100,  # i18n-ignore
			100.0 * float(d.cover)])
	return out


## The keep-clears room `code`'s pieces are held to: HSDressing's square at each of its doors and the
## footprint of each flight that starts or ends in it (HSDressing.fixed_keep's, but only this room's: a
## flight's square reaches through the wall into the next room, where it keeps nothing clear).
static func _keep(code: String) -> Array[Rect2]:
	var k := int(HSRooms.room(code).k)
	var out: Array[Rect2] = []
	for d: Array in HSRooms.doors_of(k, code):
		var c := HSShell.door_centre(d)
		out.append(Rect2(c - Vector2.ONE * HSDressing.DOOR_CLEAR, Vector2.ONE * HSDressing.DOOR_CLEAR * 2.0))
	for s: Dictionary in HSLinks.STAIRS:
		var low: Vector3 = s.low
		var high: Vector3 = s.high
		for e: Vector3 in [low, high]:
			if Storey.of(e.y) == k and HSRooms.room_at(k, e.x, e.z) == code:
				out.append(Rect2(Vector2(low.x, low.z), Vector2.ZERO).expand(Vector2(high.x, high.z)).grow(
					maxf(HSDressing.STAIR_CLEAR, float(s.w) / 2.0 + HSDressing.STAIR_SIDE)))
				break
	return out


## Whether a STAND square fits inside `inner`, off every piece and off `box`, within STAND_REACH of its middle.
static func _standing_room(box: Rect2, inner: Rect2, mine: Array[Dictionary]) -> bool:
	for i in 16:
		var dir := Vector2.from_angle(TAU * i / 16.0)
		for reach: float in [0.6, 0.9, 1.2]:
			var c: Vector2 = box.get_center() + dir * reach
			var sq := Rect2(c - Vector2.ONE * STAND / 2.0, Vector2.ONE * STAND)
			if not inner.encloses(sq) or sq.intersects(box):
				continue
			var free := true
			for row: Dictionary in mine:
				if sq.intersects(row.fp):
					free = false
					break
			if free:
				return true
	return false
