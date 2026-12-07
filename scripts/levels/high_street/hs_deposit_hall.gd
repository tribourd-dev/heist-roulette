class_name HSDepositHall
extends RefCounted
## High Street's safe-deposit hall and strongroom on B1 (#836). The owner: "the
## deposit hall still looks empty and the objects look out of place in the
## middle of the room". The hall was 34 x 16 m (544 m2) with one desk in it and
## the dressing's islands adrift on the terrazzo; it is now 24 x 12 m (DEP, x
## -12..12, z -18..-6) and zoned, with the strongroom (SDR, x -22..-12, the
## public boxes) through an open barred grille at the end of its aisle. The
## strip south of both (z -6..-2) is foundation under the hall (no room).
##
## | Zone | Where (plan, unmirrored) | What |
## |---|---|---|
## | the aisle | z -11.6..-9.4, the stair door to the grille | a runner; nothing on it |
## | reception | x 6.4..12, z -18..-12.4 | the clerk's desk (HSLayers), a rope-and-post queue lane to it, a bench on the east wall, a filing cabinet, the clock |
## | waiting | x -6.4..0.4, north wall | two lounge sets and a floor lamp on a rug, pictures over them |
## | viewing rooms | x -11.85..-4.8, south wall | three booths: walnut partitions, a curtain, a table, a chair, a lamp |
## | wall seating | south wall, x -4..4 | a bench, two armchairs and a lamp on a rug |
## | pillars | z -13.2 and -7.9 | five marble pillars flanking the aisle, floor to ceiling |
## | the grille | the strongroom door (x -12, z -12..-9) | a folding barred gate parked open in the reveal, the guard's lectern beside it |
## | strongroom | SDR | deposit-box banks on every wall and a double-sided island |
##
## Everything stands against a wall, a pillar, a rail or inside its zone's rug,
## clear of the doors, the deposit way in, the guard's round and the people's
## spots (test_high_street_deposit_hall checks it, and checks no two pieces
## clip). The art bar's kinds (HSArtProps) where the kit has them, greyboxes
## with clear node names for the rest (docs/ASSET_MANIFEST.md, "Deposit hall:
## art needed"). Pure planning (plan) and the scene build (build), in
## unmirrored plan coordinates, placed through the level's mirror.

const F := -3.7
## The floor tile's top over the storey's level (Level._floor: a 2 cm tile).
const TOP := 0.02
const HALL := Rect2(-12, -18, 24, 12)
const STRONGROOM := Rect2(-22, -18, 10, 12)
## A wall's face off its line (HSWalls.T) and the gap a piece keeps from it.
const FACE := 0.15
const GAP := 0.05
## The ceiling over the floor (Level.WALL_H).
const CEIL := 3.5
## The strongroom's opening (the door DEP-SDR in HSRooms, its 1 m cells).
const GRILLE_Z := Vector2(-12, -9)
## Deposit-box banks: depth, height, the island's height.
const BANK_D := 0.45
const BANK_H := 2.1
const ISLAND_H := 1.4
## Box doors per metre of bank (columns) and the rows' heights, bottom up.
const BOX_COLS := 3
const BOX_ROWS: Array[float] = [0.4, 0.4, 0.28, 0.28, 0.22, 0.22, 0.22]
## Pillars: shaft, base and capital.
const PILLARS: Array[Vector2] = [Vector2(-6, -13.2), Vector2(0, -13.2), Vector2(5, -13.2), Vector2(0, -7.9), Vector2(5, -7.9)]
const PILLAR_W := 0.6
const PILLAR_BASE := 0.8
## The viewing booths: their partitions' x (the west booth's west side is the wall), depth and height.
const BOOTH_X: Array[float] = [-11.85, -9.5, -7.15, -4.84]
const BOOTH_FRONT := -8.35
const BOOTH_H := 2.3
## The queue lane's two rails (x) and their run (z), in front of the clerk's desk.
const RAILS: Array[float] = [6.8, 9.2]
const RAIL_Z := Vector2(-14.65, -12.55)

## Greybox colours (none of them a floor's or a wall's: HSSurfaces repaints by colour).
const PALETTE := {
	"bank": Color(0.31, 0.34, 0.37), "box_door": Color(0.77, 0.64, 0.38), "keyhole": Color(0.07, 0.06, 0.05),
	"brass": Color(0.86, 0.66, 0.24), "marble": Color(0.8, 0.75, 0.64), "marble_trim": Color(0.09, 0.33, 0.28),
	"walnut": Color(0.35, 0.2, 0.1), "walnut_top": Color(0.5, 0.31, 0.15), "leather": Color(0.44, 0.09, 0.07),
	"curtain": Color(0.43, 0.07, 0.13), "rope": Color(0.63, 0.06, 0.08), "grille": Color(0.17, 0.17, 0.18),
	"rug_red": Color(0.49, 0.1, 0.11), "rug_gold": Color(0.73, 0.57, 0.23), "rug_green": Color(0.11, 0.31, 0.23),
	"rug_blue": Color(0.14, 0.2, 0.36), "shade": Color(0.95, 0.83, 0.55), "stand_in": Color(0.55, 0.5, 0.42),
}


## Every piece: {name (node name), room, group (pieces of one thing share it), box (AABB, unmirrored,
## absolute y), mat (PALETTE key; "" for an art kind), solid, art (an HSArtProps kind or ""), origin
## (the art piece's floor or wall point), yaw (deg), floor (a rug: lies on the floor), wall (hangs on
## a wall)}. Pure.
static func plan() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_rugs(out)
	_pillars(out)
	_reception(out)
	_waiting(out)
	_booths(out)
	_seating(out)
	_grille(out)
	_strongroom(out)
	return out


## The signs: [node name, text (translated), centre on its wall face (plan), yaw (deg, into the room), font].
static func signs() -> Array:
	return [
		["SafeDepositBoard", I18n.t("SAFE DEPOSIT"), Vector3(-12 + FACE, F + 2.95, -10.5), 90.0, 56],
		# stands on the booths' header (on the wall behind, the booths' numbers hid its middle from the aisle: #856)
		["ViewingRoomsBoard", I18n.t("VIEWING ROOMS"), Vector3(-8.3, F + BOOTH_H + 0.175, BOOTH_FRONT + 0.05), 180.0, 44],
		["EnquiriesBoard", I18n.t("ENQUIRIES AND VIEWINGS"), Vector3(12 - FACE, F + 2.85, -15.1), -90.0, 36],
		["StrongroomBoard", I18n.t("STRONGROOM"), Vector3(-17, F + 2.65, -18 + FACE), 0.0, 48],
		["Plate_DEP", I18n.t("Deposit hall"), Vector3(-1.0, F + 2.5, -18 + FACE), 0.0, HSDressing.PLATE_FONT],
		["BoothNumber", "1", Vector3(-10.68, F + BOOTH_H - 0.125, BOOTH_FRONT - 0.02), 180.0, 26],
		["BoothNumber", "2", Vector3(-8.33, F + BOOTH_H - 0.125, BOOTH_FRONT - 0.02), 180.0, 26],
		["BoothNumber", "3", Vector3(-6.0, F + BOOTH_H - 0.125, BOOTH_FRONT - 0.02), 180.0, 26],
	]


# --- The plan, zone by zone ---------------------------------------------------------------

static func _box(out: Array[Dictionary], n: String, room: String, group: String, centre: Vector3, size: Vector3, mat: String,
		solid := false, floor_piece := false) -> void:
	out.append({"name": n, "room": room, "group": group, "box": AABB(centre - size / 2.0, size), "mat": mat, "solid": solid,
		"art": "", "origin": Vector3.ZERO, "yaw": 0.0, "floor": floor_piece, "wall": false})


## A floor kind of the art bar at `x, z`, facing `yaw` (deg; +z is its front), its footprint's box.
static func _art(out: Array[Dictionary], n: String, room: String, kind: String, x: float, z: float, yaw: float) -> void:
	var fp := HSDressing._footprint(kind, yaw)  # the props' kinds too (the filing cabinet is HSDressing.PROPS')
	var c := Vector3(x, F + fp.y / 2.0, z)
	out.append({"name": n, "room": room, "group": n, "box": AABB(c - fp / 2.0, fp), "mat": "", "solid": true,
		"art": kind, "origin": Vector3(x, F, z), "yaw": yaw, "floor": false, "wall": false})


## A wall kind of the art bar on the face at (x, z) facing `yaw`, its box from `lo` to `hi` over the floor.
static func _wall_art(out: Array[Dictionary], n: String, room: String, kind: String, x: float, z: float, yaw: float,
		lo: float, hi: float) -> void:
	var s: Vector3 = HSDressing._size(kind)
	var d := Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw)))
	var along := Vector3(absf(d.z), 0, absf(d.x)) * s.x
	var size := along + Vector3(0, hi - lo, 0) + Vector3(absf(d.x), 0, absf(d.z)) * s.z
	var c := Vector3(x, F + (lo + hi) / 2.0, z) + d * (s.z / 2.0)
	out.append({"name": n, "room": room, "group": n, "box": AABB(c - size / 2.0, size), "mat": "", "solid": false,
		"art": kind, "origin": Vector3(x, F, z), "yaw": yaw, "floor": false, "wall": true})


## A rug (with a gold border under it): visual, 1 cm proud of the floor.
static func _rug(out: Array[Dictionary], n: String, room: String, r: Rect2, mat: String) -> void:
	var c := r.get_center()
	_box(out, n + "Border", room, n, Vector3(c.x, F + TOP + 0.004, c.y), Vector3(r.size.x + 0.16, 0.008, r.size.y + 0.16), "rug_gold",
		false, true)
	_box(out, n, room, n, Vector3(c.x, F + TOP + 0.006, c.y), Vector3(r.size.x, 0.01, r.size.y), mat, false, true)


static func _rugs(out: Array[Dictionary]) -> void:
	_rug(out, "RugAisle", "DEP", Rect2(-11.3, -11.6, 22.6, 2.2), "rug_red")
	_rug(out, "RugQueue", "DEP", Rect2(6.95, -15.0, 2.1, 2.3), "rug_green")
	_rug(out, "RugWaiting", "DEP", Rect2(-6.4, -17.75, 6.8, 2.6), "rug_blue")
	_rug(out, "RugSeating", "DEP", Rect2(-4.2, -7.7, 8.3, 1.45), "rug_green")


static func _pillars(out: Array[Dictionary]) -> void:
	for i in PILLARS.size():
		var p := PILLARS[i]
		var g := "Pillar%d" % i
		_box(out, g, "DEP", g, Vector3(p.x, F + CEIL / 2.0, p.y), Vector3(PILLAR_W, CEIL, PILLAR_W), "marble", true)
		_box(out, g + "Base", "DEP", g, Vector3(p.x, F + 0.15, p.y), Vector3(PILLAR_BASE, 0.3, PILLAR_BASE), "marble_trim")
		_box(out, g + "Capital", "DEP", g, Vector3(p.x, F + CEIL - 0.15, p.y), Vector3(PILLAR_BASE, 0.3, PILLAR_BASE), "marble_trim")


## The clerk's desk is HSLayers' (DEPOSIT_DESK); here its lane, the bench, the cabinet and a plant.
static func _reception(out: Array[Dictionary]) -> void:
	for x in RAILS:
		var g := "QueueRail%d" % roundi(x)
		var z0 := RAIL_Z.x
		var z1 := RAIL_Z.y
		for z in [z0 + 0.05, (z0 + z1) / 2.0, z1 - 0.05]:
			_box(out, "QueuePost", "DEP", g, Vector3(x, F + TOP + 0.48, z), Vector3(0.07, 0.96, 0.07), "brass")
			_box(out, "QueuePostFoot", "DEP", g, Vector3(x, F + TOP + 0.015, z), Vector3(0.3, 0.03, 0.3), "brass")
		_box(out, "QueueRope", "DEP", g, Vector3(x, F + TOP + 0.86, (z0 + z1) / 2.0), Vector3(0.04, 0.04, z1 - z0 - 0.1), "rope")
		_box(out, "QueueRail", "DEP", g, Vector3(x, F + 0.5, (z0 + z1) / 2.0), Vector3(0.08, 1.0, z1 - z0), "", true)
	# The waiting bench on the east wall, beside the desk: seat, plinth, back.
	_bench(out, "BenchEast", Rect2(12 - FACE - GAP - 0.55, -16.6, 0.55, 3.0), Vector3(1, 0, 0))
	if HSArtProps.has("filing_cabinet"):
		_art(out, "FilingCabinet", "DEP", "filing_cabinet", 5.85, -18 + FACE + GAP + 0.3, 0.0)
	else:
		_box(out, "FilingCabinet", "DEP", "FilingCabinet", Vector3(5.85, F + 0.65, -18 + FACE + GAP + 0.3), Vector3(0.5, 1.3, 0.6),
			"stand_in", true)
	_art(out, "PlantReception", "DEP", "plant_tall", 11.35, -17.4, 0.0)
	_art(out, "WaterCooler", "DEP", "water_cooler", 3.1, -17.55, 0.0)
	if HSArtProps.has("notice_board"):
		_wall_art(out, "NoticeRates", "DEP", "notice_board", 4.3, -18 + FACE, 0.0, 1.1, 2.1)
	_art(out, "UmbrellaStand", "DEP", "umbrella_stand", 11.55, -8.4, -90.0)
	_art(out, "CoatStand", "DEP", "coat_stand", 11.45, -6.6, -90.0)


## A bench in `r` (plan rect), its back to the wall on side `back` (the unit vector from the seat to the wall).
static func _bench(out: Array[Dictionary], n: String, r: Rect2, back: Vector3) -> void:
	var c := r.get_center()
	var long := Vector3(r.size.x, 0, r.size.y)
	_box(out, n, "DEP", n, Vector3(c.x, F + 0.235, c.y), long + Vector3(0, 0.47, 0), "", true)
	_box(out, n + "Seat", "DEP", n, Vector3(c.x, F + 0.43, c.y), long + Vector3(0, 0.08, 0), "leather")
	_box(out, n + "Plinth", "DEP", n, Vector3(c.x, F + 0.2, c.y) - back * 0.03, long - Vector3(absf(back.x), 0, absf(back.z)) * 0.1
		+ Vector3(0, 0.38, 0), "walnut")
	var thick := Vector3(absf(back.x), 0, absf(back.z)) * 0.08
	var along := long - Vector3(absf(back.x), 0, absf(back.z)) * long
	_box(out, n + "Back", "DEP", n, Vector3(c.x, F + 0.72, c.y) + back * (0.275 - 0.04), along + thick + Vector3(0, 0.5, 0), "walnut")


static func _waiting(out: Array[Dictionary]) -> void:
	var z := -18 + FACE + GAP + 1.1  # the lounge set's 2.2 m depth, its back to the wall
	_art(out, "LoungeWest", "DEP", "lounge_set", -5.0, z, 0.0)
	_art(out, "LoungeEast", "DEP", "lounge_set", -1.0, z, 0.0)
	_art(out, "FloorLampWaiting", "DEP", "floor_lamp", -3.0, -17.55, 0.0)
	# The bust stands on the south wall beside the display plinth (#856: under its old sconce it hid the staff door's notice, which hangs there).
	_art(out, "Bust", "DEP", "bust", 5.9, -6 - FACE - GAP - 0.3, 180.0)
	_art(out, "PlantWaiting", "DEP", "plant_tall", 1.4, -17.45, 0.0)
	_wall_art(out, "PictureWest", "DEP", "picture", -5.0, -18 + FACE, 0.0, 1.25, 1.95)
	_wall_art(out, "PictureEast", "DEP", "picture", -1.0, -18 + FACE, 0.0, 1.25, 1.95)
	_wall_art(out, "SconceBust", "DEP", "sconce", -7.1, -18 + FACE, 0.0, 2.04, 2.32)
	_wall_art(out, "SconcePlant", "DEP", "sconce", 1.4, -18 + FACE, 0.0, 2.04, 2.32)
	_art(out, "PlantGuard", "DEP", "plant_tall", -11.45, -16.3, 90.0)


## Three viewing booths on the south wall: walnut partitions with a header, a curtain drawn to one side,
## and in each a table against the wall, a chair at it and a lamp on it (booth 2's table has a box out).
static func _booths(out: Array[Dictionary]) -> void:
	var back := -6 - FACE
	var depth := back - BOOTH_FRONT
	for i in range(1, BOOTH_X.size()):
		var x := BOOTH_X[i]
		_box(out, "BoothPartition", "DEP", "Booths", Vector3(x, F + BOOTH_H / 2.0, (back + BOOTH_FRONT) / 2.0),
			Vector3(0.08, BOOTH_H, depth), "walnut", true)
	_box(out, "BoothHeader", "DEP", "Booths", Vector3((BOOTH_X[0] + BOOTH_X[-1] + 0.04) / 2.0, F + BOOTH_H - 0.125, BOOTH_FRONT + 0.05),
		Vector3(BOOTH_X[-1] + 0.04 - BOOTH_X[0], 0.25, 0.1), "walnut")
	for i in range(BOOTH_X.size() - 1):
		var x0 := BOOTH_X[i] + (0.04 if i > 0 else 0.0)
		var x1 := BOOTH_X[i + 1] - 0.04
		var cx := (x0 + x1) / 2.0
		var g := "Booth%d" % (i + 1)
		_box(out, "BoothCurtain", "DEP", g, Vector3(x0 + 0.37, F + 1.06, BOOTH_FRONT + 0.06), Vector3(0.7, 1.95, 0.05), "curtain", true)
		_box(out, "BoothCurtainRod", "DEP", g, Vector3(cx, F + 2.0, BOOTH_FRONT + 0.06), Vector3(x1 - x0 - 0.02, 0.03, 0.03), "brass")
		_box(out, "BoothTable", "DEP", g, Vector3(cx, F + 0.375, back - GAP - 0.275), Vector3(1.1, 0.75, 0.55), "", true)
		_box(out, "BoothTableTop", "DEP", g, Vector3(cx, F + 0.73, back - GAP - 0.275), Vector3(1.1, 0.04, 0.55), "walnut_top")
		_box(out, "BoothTableBody", "DEP", g, Vector3(cx, F + 0.36, back - GAP - 0.3), Vector3(0.95, 0.68, 0.45), "walnut")
		_box(out, "BoothLamp", "DEP", g, Vector3(cx + 0.38, F + 0.84, back - GAP - 0.2), Vector3(0.05, 0.18, 0.05), "brass")
		_box(out, "BoothLampShade", "DEP", g, Vector3(cx + 0.38, F + 0.98, back - GAP - 0.2), Vector3(0.2, 0.12, 0.2), "shade")
		var cz := back - GAP - 0.55 - 0.08 - 0.225
		_box(out, "BoothChair", "DEP", g, Vector3(cx, F + 0.25, cz), Vector3(0.45, 0.5, 0.45), "", true)
		_box(out, "BoothChairSeat", "DEP", g, Vector3(cx, F + 0.45, cz), Vector3(0.45, 0.06, 0.45), "leather")
		_box(out, "BoothChairLegs", "DEP", g, Vector3(cx, F + 0.21, cz), Vector3(0.38, 0.42, 0.38), "walnut")
		_box(out, "BoothChairBack", "DEP", g, Vector3(cx, F + 0.75, cz - 0.195), Vector3(0.45, 0.55, 0.06), "walnut")
		_rug(out, "RugBooth%d" % (i + 1), "DEP", Rect2(x0 + 0.15, BOOTH_FRONT + 0.25, x1 - x0 - 0.3, depth - 0.4), "rug_red")
		if i == 1:
			_box(out, "BoothDepositBox", "DEP", g, Vector3(cx - 0.15, F + 0.81, back - GAP - 0.3), Vector3(0.32, 0.12, 0.46), "bank")


## The wall seating on the south wall: a bench, two armchairs facing the room and a lamp between them.
static func _seating(out: Array[Dictionary]) -> void:
	_bench(out, "BenchSouth", Rect2(-3.9, -6 - FACE - GAP - 0.55, 3.0, 0.55), Vector3(0, 0, 1))
	var z := -6 - FACE - GAP - 0.425
	_art(out, "ArmchairWest", "DEP", "leather_chair", 1.6, z, 180.0)
	_art(out, "ArmchairEast", "DEP", "leather_chair", 3.4, z, 180.0)
	_art(out, "FloorLampSeating", "DEP", "floor_lamp", 2.5, -6.45, 180.0)
	_wall_art(out, "PictureBench", "DEP", "picture_tall", -2.4, -6 - FACE, 180.0, 1.15, 2.15)
	_art(out, "PlinthSouth", "DEP", "display_plinth", 8.0, -6 - FACE - GAP - 0.35, 180.0)
	_wall_art(out, "PictureSouth", "DEP", "picture", 9.9, -6 - FACE, 180.0, 1.25, 1.95)


## The strongroom's barred day gate, folded open into the reveal of its doorway on both jambs (a
## stack of bars on a top and a bottom rail), and the guard's lectern beside it on the hall's side.
static func _grille(out: Array[Dictionary]) -> void:
	for side in [0, 1]:
		var z0 := GRILLE_Z.x + 0.02 if side == 0 else GRILLE_Z.y - 0.32
		var z1 := z0 + 0.3
		var g := "Grille%d" % side
		_box(out, "DayGrille", "DEP", g, Vector3(-12, F + 1.15, (z0 + z1) / 2.0), Vector3(0.2, 2.3, z1 - z0), "", true)
		for j in 6:
			_box(out, "DayGrilleBar", "DEP", g, Vector3(-12 + (0.06 if j % 2 == 0 else -0.06), F + 1.17, z0 + 0.025 + j * 0.05),
				Vector3(0.025, 2.26, 0.025), "grille")
		for y in [0.06, 2.26]:
			_box(out, "DayGrilleRail", "DEP", g, Vector3(-12, F + y, (z0 + z1) / 2.0), Vector3(0.18, 0.04, z1 - z0), "grille")
	_box(out, "GuardLectern", "DEP", "GuardLectern", Vector3(-12 + FACE + GAP + 0.2, F + 0.55, -13.6), Vector3(0.4, 1.1, 0.5), "walnut", true)
	_box(out, "GuardLecternTop", "DEP", "GuardLectern", Vector3(-12 + FACE + GAP + 0.22, F + 1.12, -13.6), Vector3(0.44, 0.04, 0.54),
		"walnut_top")
	_box(out, "GuardPointInlay", "DEP", "GuardPoint", Vector3(-10.9, F + TOP + 0.003, -13.6), Vector3(0.8, 0.006, 0.8), "brass", false, true)


## The strongroom: deposit-box banks along every wall (clear of its door) and a double-sided island.
static func _strongroom(out: Array[Dictionary]) -> void:
	var w := -22 + FACE + GAP
	var e := -12 - FACE - GAP
	var n := -18 + FACE + GAP
	var s := -6 - FACE - GAP
	_bank(out, "BankWest", Rect2(w, n, BANK_D, s - n), Vector3(1, 0, 0), BANK_H)
	_bank(out, "BankNorth", Rect2(w + BANK_D + 0.05, n, e - w - BANK_D - 0.05, BANK_D), Vector3(0, 0, 1), BANK_H)
	_bank(out, "BankSouth", Rect2(w + BANK_D + 0.05, s - BANK_D, e - w - BANK_D - 0.05, BANK_D), Vector3(0, 0, -1), BANK_H)
	_bank(out, "BankEastN", Rect2(e - BANK_D, n + BANK_D + 0.05, BANK_D, GRILLE_Z.x - 0.4 - n - BANK_D - 0.05), Vector3(-1, 0, 0), BANK_H)
	_bank(out, "BankEastS", Rect2(e - BANK_D, GRILLE_Z.y + 0.4, BANK_D, s - BANK_D - 0.05 - GRILLE_Z.y - 0.4), Vector3(-1, 0, 0), BANK_H)
	_bank(out, "IslandWest", Rect2(-17.5 - BANK_D, -14, BANK_D, 4), Vector3(-1, 0, 0), ISLAND_H)
	_bank(out, "IslandEast", Rect2(-17.5, -14, BANK_D, 4), Vector3(1, 0, 0), ISLAND_H)
	_box(out, "IslandTop", "SDR", "IslandEast", Vector3(-17.5, F + ISLAND_H + 0.025, -12), Vector3(BANK_D * 2.0 + 0.1, 0.05, 4.1), "walnut_top")


## A bank of deposit boxes over plan rect `r`, its doors facing `front`, `h` tall: a steel body, rows of
## brass doors (BOX_ROWS, BOX_COLS a metre) a centimetre proud, a keyhole on each. One solid.
static func _bank(out: Array[Dictionary], n: String, r: Rect2, front: Vector3, h: float) -> void:
	var c := r.get_center()
	_box(out, n, "SDR", n, Vector3(c.x, F + h / 2.0, c.y), Vector3(r.size.x, h, r.size.y), "bank", true)
	var along_x := absf(front.z) > 0.5
	var length := r.size.x if along_x else r.size.y
	var start := r.position.x if along_x else r.position.y
	var cols := maxi(1, roundi(length * BOX_COLS))
	var cw := length / cols
	var face := Vector3(c.x, 0, c.y) + front * (BANK_D / 2.0 + 0.005)
	var y := F + 0.1
	for rh in BOX_ROWS:
		if y + rh > F + h - 0.06:
			break
		for i in cols:
			var t := start + cw * (i + 0.5)
			var at := Vector3(t, y + rh / 2.0, face.z) if along_x else Vector3(face.x, y + rh / 2.0, t)
			var size := Vector3(cw - 0.03, rh - 0.03, 0.01) if along_x else Vector3(0.01, rh - 0.03, cw - 0.03)
			_box(out, "BoxDoor", "SDR", n, at, size, "box_door")
			_box(out, "BoxKeyhole", "SDR", n, at + front * 0.007 + Vector3(0, rh * 0.2, 0), Vector3(0.03, 0.03, 0.03), "keyhole")
		y += rh


# --- The build ------------------------------------------------------------------------------

## Builds the plan into `lvl` (HighStreetLevel.build_target, after the café's art and before HSDressing:
## the art pieces placed here are emitted here, as DepositHallArt). Returns {placed, solids, art, signs}.
static func build(lvl: HighStreetLevel) -> Dictionary:
	var placed := plan()
	var stats := {"placed": placed, "solids": 0, "art": 0, "signs": 0}
	var root := Node3D.new()
	root.name = "DepositHall"
	lvl.add_child(root, true)
	var body := StaticBody3D.new()
	body.name = "DepositHallSolids"
	body.set_meta("no_paint", true)  # not a wall (Arch.wall_boxes)
	lvl._nav.add_child(body, true)
	var parts := {}
	var mats := {}
	for row: Dictionary in placed:
		var box: AABB = row.box
		if row.solid:
			var cs := CollisionShape3D.new()
			cs.name = row.name
			var sh := BoxShape3D.new()
			sh.size = box.size
			cs.shape = sh
			cs.position = lvl._m(box.get_center())
			body.add_child(cs)
			stats.solids += 1
		if row.art != "":
			if HSArtProps.has(row.art):
				var yaw := deg_to_rad(float(row.yaw))
				var xf := Transform3D(Basis(Vector3.UP, -yaw if lvl.mirrored else yaw), lvl._m(row.origin))
				HSArtProps.place("-1:%s" % row.room, row.art, xf, lvl.mirrored)
				stats.art += 1
			else:  # no kit (a checkout without LFS): its box stands in
				_draw(lvl, parts, mats, box, "stand_in")
			continue
		if row.mat != "" and not HSDepositArt.covers(row):  # #856: the kit draws the pillars, the booths, the banks...
			_draw(lvl, parts, mats, box, row.mat)
	for mi in Arch.emit(lvl, "DepositHallGreybox", parts, false, root):
		mi.set_meta("storey", -1)
	stats["kit"] = HSDepositArt.build(lvl)
	for mi in HSArtProps.emit(lvl):  # the art pieces' own meshes, apart from the dressing's
		mi.name = "DepositHallArt"
	for s: Array in signs():
		var at: Vector3 = s[2]
		var yaw := deg_to_rad(float(s[3]))
		WorldSign.flat(root, s[0], s[1], lvl._m(at), -yaw if lvl.mirrored else yaw, s[4])
		stats.signs += 1
	return stats


static func _draw(lvl: HighStreetLevel, parts: Dictionary, mats: Dictionary, box: AABB, key: String) -> void:
	if not mats.has(key):
		mats[key] = lvl._mat(PALETTE[key])
	Arch.part(lvl, parts, mats[key]).box(box.get_center(), box.size)
