class_name HSWayfinding
extends RefCounted
## High Street's wayfinding (#827, the layout review's pass 1): a sign at each
## decision point a player meets, flat on the wall beside the door it is about,
## read from the side they come from. The hall's way to Loans and the deposit
## stair, its way out to the café next door, the antechamber's glass door (the
## vault, for staff), the deposit hall's door to the staff side, and STAFF ONLY
## notices on the staff doors upstairs and out the back. The stair signs are
## HSDressing's, the room plates too.
##
## Placed as the room plates are (HSDressing._plates): HSWallHang finds the
## wall's real face (its begin() has run in the dressing's build). Positions
## are unmirrored, through Level._m(); visual only, no collider.

## [node name (Wayfind_<name>), storey, door's room a, room b ("" the street), the room it is read from,
## staff notice (red)]. The wording is text_of(name).
const SIGNS := [
	["loans", 0, "HAL", "LOA", "HAL", false],
	["way_out", 0, "HAL", "", "HAL", false],
	["vault", 0, "HAL", "ANT", "HAL", true],
	["deposit_staff", -1, "SVC", "DEP", "DEP", true],
	["offices", 1, "MEZ", "COR1", "MEZ", true],
	["lounge", 1, "MEZ", "LNG", "MEZ", true],
	["staff_entrance", 0, "LNE", "LOK", "LNE", true],
	["loading_dock", 0, "STE", "YRD", "YRD", true],
]
## The board's middle above its floor (m): under the room plates (2.3 m), over a head.
const HEIGHT := 2.0
## From the door's edge to the board's near end, along the wall (m): clear of the door's casing. (It was
## 0.85 m to the board's middle, and a board is up to 2.5 m long: the long ones hung across the casing and
## into the doorway.)
const BESIDE := 0.3
## How much further from its door a board may hang to clear the wall kit's lamps and pilasters (m, in turn).
## Boards that hang at a height of their own (m, their middle): the deposit hall's staff door has 1.2 m of
## wall to its west (the strongroom's) and the hall's own sconce over the bust to its east (HSDepositHall,
## 2.04 m up), so its board hangs under that lamp.
const HEIGHTS := {"deposit_staff": 1.6}
const FURTHER: Array[float] = [0.0, 0.3, 0.6, 0.9, 1.2, 1.5]
const FONT := 34
## The board's size per font pixel (m): 12 cm letters. At WorldSign's 0.005 the two-line boards were 2.5 m
## long, longer than the clear wall between a door's casing and the next lamp.
const PIXEL := 0.0035
const C_PAINT := Color(0.92, 0.88, 0.76)
const C_INK := Color(0.12, 0.1, 0.08)
const C_STAFF_PAINT := Color(0.62, 0.12, 0.1)
const C_STAFF_INK := Color(0.97, 0.94, 0.88)


## A sign's wording (translated; the literals are the extractor's).
static func text_of(sign_name: String) -> String:
	match sign_name:
		"loans": return I18n.t("LOANS\nSAFE DEPOSIT DOWNSTAIRS")
		"way_out": return I18n.t("WAY OUT\nCAFÉ NEXT DOOR")
		"vault": return I18n.t("VAULT\nSTAFF ONLY")
		"deposit_staff": return I18n.t("STAFF ONLY\nVIEWINGS: ASK AT THE DESK")
		"offices": return I18n.t("STAFF ONLY\nOFFICES")
		"lounge": return I18n.t("EXECUTIVE LOUNGE\nSTAFF ONLY")
		"staff_entrance": return I18n.t("STAFF ENTRANCE")
		"loading_dock": return I18n.t("LOADING DOCK\nSTAFF ONLY")
	return ""


## Where sign `row` hangs (unmirrored): [wall point (x, z) on the wall's face, the way it faces (into the
## room it's read from)], or [] when neither side of its door has a wall to hang on. Needs HSWallHang.begin().
static func spot(row: Array) -> Array:
	var k := int(row[1])
	var door: Array = []
	for d: Array in HSRooms.DOORS:
		if int(d[0]) == k and ((d[1] == row[2] and d[2] == row[3]) or (d[1] == row[3] and d[2] == row[2])):
			door = d
	if door.is_empty():
		return []
	var c := HSShell.door_centre(door)
	var span := HSShell.door_span(door)
	var along := Vector2(0, 1) if span[2] else Vector2(1, 0)
	var normal := Vector2(along.y, along.x)  # across the wall
	if HSRooms.room_at(k, c.x + normal.x * 0.5, c.y + normal.y * 0.5) != row[4]:
		normal = -normal
	var half := board_width(row[0]) / 2.0
	var lit: Array = []  # a side with a wall, but one of the wall kit's lamps or pilasters where the board would hang
	for further: float in FURTHER:  # beside the door first, then along the wall to the first clear stretch
		for sgn: float in [1.0, -1.0]:
			var mid := c + along * sgn * (float(span[1]) / 2.0 + BESIDE + half + further)
			if HSRooms.room_at(k, mid.x + normal.x * 0.5, mid.y + normal.y * 0.5) != row[4]:
				continue  # past the room's corner
			var face := HSWallHang._face(Vector3(mid.x, Storey.y(k) + HEIGHT, mid.y), normal)
			if is_nan(face):
				continue
			var at := [mid + normal * (face + HSWallHang.SKIN), normal]
			if not HSWallHang.trim_at(mid, Storey.y(k), half + 0.15) and not HSWallHang.hung_at(mid, Storey.y(k), half + 0.1):
				return at
			if lit.is_empty():
				lit = at
	return lit


## How long sign `sign_name`'s board is (m), as WorldSign fits it to its longest line. Pure.
static func board_width(sign_name: String) -> float:
	var longest := 1
	for line in text_of(sign_name).split("\n"):
		longest = maxi(longest, line.length())
	return longest * FONT * PIXEL * WorldSign.CHAR_W + WorldSign.MARGIN * 2.0


## Hangs every sign on `lvl` (after HSWallHang.begin). Returns how many hang.
static func build(lvl: Level) -> int:
	var n := 0
	for row: Array in SIGNS:
		var at := spot(row)
		if at.is_empty():
			push_warning("HSWayfinding: no wall for %s" % row[0])
			continue
		var p: Vector2 = at[0]
		var d: Vector2 = at[1]
		var yaw := atan2(d.x, d.y)
		var staff: bool = row[5]
		WorldSign.flat(lvl, "Wayfind_%s" % row[0], text_of(row[0]), lvl._m(Vector3(p.x, Storey.y(int(row[1])) + float(HEIGHTS.get(row[0], HEIGHT)), p.y)),
			-yaw if lvl.mirrored else yaw, FONT, C_STAFF_INK if staff else C_INK, C_STAFF_PAINT if staff else C_PAINT, PIXEL)
		n += 1
	return n
