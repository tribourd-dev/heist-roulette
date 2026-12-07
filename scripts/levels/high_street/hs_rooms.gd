class_name HSRooms
extends RefCounted
## The High Street Branch's room table (#594; spec
## docs/superpowers/specs/2026-12-04-high-street-branch-design.md, section 2):
## every room of every storey as rects on a 1 m grid (level space, unmirrored:
## x across, z north is -z, the street south at z > 0), its kind, and the door
## gaps between rooms. The shell (#595), the links (#596), the navmesh (#598)
## and the map item all read this; nothing else places a wall.
##
## Storeys: -3 the old mine's deepest workings (no bank down there: the mine
## is older than the bank, #830), -2 the vault level, -1 cash services, 0
## ground, 1 first floor, 2 the roof (Storey.y). The bank is x -22..22, z -34..0; the café next door
## x -32..-22 (the café, its kitchen and walk-in freezer, the bin yard behind
## them); the yard (x 22..32, z -34..-14), the alley (x 22..28, z -14..0), the
## café's bin yard and the back lane (z -38..-34) are outdoors. Below ground
## (#823) the café's old wine cellar lies under its kitchen, the forgotten coal
## workings under its bin yard, the coal tunnel under the back lane and the
## boiler room under the yard. The mine runs on under the vault (#830): from
## the tunnel an old incline drops to a landing gallery beside the vault
## level, a second to the drift on B3, which turns in under the gate hall to
## the old working right under the vault's floor. The galleries keep their own
## lines: none lines up with a room above.
##
## Pure data and rules (unit-tested without a scene).

const LOWEST := -3
const HIGHEST := 2
## The bank's own block and everything the plans cover (the café, the yard, the lane).
const BLOCK := Rect2(-22, -34, 44, 34)
const PLAN := Rect2(-32, -38, 64, 38)

## Room kinds: a room with walls round it; open (one space with its
## neighbours, no wall between: the hall's bay); void (no floor here: the
## atrium); outdoor (no walls of its own); crawl (a low tunnel, crouch);
## sealed (a shut block: walls round it, a floor, no door, nobody inside: the
## café's upper storey keeps its street front, #823).
const ROOM := "room"
const OPEN := "open"
const VOID := "void"
const OUTDOOR := "outdoor"
const CRAWL := "crawl"
const SEALED := "sealed"

## Who may be there: public, staff (trespass unmasked) or vault.
const PUBLIC := "public"
const STAFF := "staff"
const VAULT := "vault"

## Every room: code, name (a plan label, shown by the map item), storey, rects,
## kind, access. Names are translated where shown.
const ROOMS: Array[Dictionary] = [
	# --- Ground (0) ------------------------------------------------------------------------
	# The hall runs back to the tellers' counter at z -14 (#847): the counter's wall stands right under the
	# mezzanine's north walk, so its railing is a clean balcony edge over the counter (the atrium used to
	# overhang the tellers' line by 2 m), and the queue has 2 m more floor.
	{"code": "HAL", "name": "The hall", "k": 0, "rects": [Rect2(-22, -14, 34, 14), Rect2(2, -18, 10, 4)], "kind": ROOM, "access": PUBLIC},
	{"code": "TLR", "name": "Tellers' line", "k": 0, "rects": [Rect2(-22, -18, 24, 4)], "kind": ROOM, "access": STAFF},
	{"code": "LOA", "name": "Loans", "k": 0, "rects": [Rect2(12, -18, 10, 18)], "kind": ROOM, "access": PUBLIC},
	{"code": "COR", "name": "Staff corridor", "k": 0, "rects": [Rect2(-22, -22, 24, 4)], "kind": ROOM, "access": STAFF},
	{"code": "LOK", "name": "Staff lockers", "k": 0, "rects": [Rect2(-22, -34, 8, 12)], "kind": ROOM, "access": STAFF},
	{"code": "BRK", "name": "Break room", "k": 0, "rects": [Rect2(-14, -34, 8, 12)], "kind": ROOM, "access": STAFF},
	{"code": "CSH", "name": "Cash office", "k": 0, "rects": [Rect2(-6, -34, 8, 12)], "kind": ROOM, "access": STAFF},
	{"code": "ANT", "name": "Antechamber", "k": 0, "rects": [Rect2(2, -34, 10, 16)], "kind": ROOM, "access": STAFF},
	{"code": "STE", "name": "Staff stair", "k": 0, "rects": [Rect2(12, -34, 10, 16)], "kind": ROOM, "access": STAFF},
	{"code": "CAF", "name": "Café", "k": 0, "rects": [Rect2(-32, -14, 10, 14)], "kind": ROOM, "access": PUBLIC},
	# The café's back (#823): a working kitchen behind the café with a back
	# passage, the walk-in freezer at its back (the floor hatch down to the wine
	# cellar), and the bin yard behind, open to the back lane.
	{"code": "CAK", "name": "Café kitchen", "k": 0, "rects": [Rect2(-32, -22, 10, 8), Rect2(-32, -26, 7, 4)], "kind": ROOM, "access": STAFF},
	{"code": "FRZ", "name": "Walk-in freezer", "k": 0, "rects": [Rect2(-25, -26, 3, 4)], "kind": ROOM, "access": STAFF},
	{"code": "BIN", "name": "Café bin yard", "k": 0, "rects": [Rect2(-32, -34, 10, 8)], "kind": OUTDOOR, "access": PUBLIC},
	{"code": "YRD", "name": "Yard", "k": 0, "rects": [Rect2(22, -34, 10, 20)], "kind": OUTDOOR, "access": STAFF},
	{"code": "ALY", "name": "Alley", "k": 0, "rects": [Rect2(22, -14, 6, 14)], "kind": OUTDOOR, "access": PUBLIC},
	{"code": "LNE", "name": "Back lane", "k": 0, "rects": [Rect2(-32, -38, 64, 4)], "kind": OUTDOOR, "access": PUBLIC},
	# --- First floor (1) -----------------------------------------------------------------------
	# The west walk has a notch (x -19..-16, z -10..-6) the grand stair rises through to its landing on the
	# walk's outer half (#847: the stair runs up the hall's west side, off the front door's axis).
	{"code": "MEZ", "name": "Mezzanine", "k": 1, "rects": [Rect2(-22, -18, 34, 4), Rect2(-22, -4, 34, 4), Rect2(-22, -14, 3, 10),
		Rect2(-19, -14, 3, 4), Rect2(-19, -6, 3, 2), Rect2(6, -14, 6, 10)], "kind": ROOM, "access": PUBLIC},
	{"code": "ATR", "name": "Atrium", "k": 1, "rects": [Rect2(-16, -14, 22, 10), Rect2(-19, -10, 3, 4)], "kind": VOID, "access": PUBLIC},
	# The corridor runs unbroken (#827): a railed gallery (x 6-10, z -20..-18) passes the light-well on its
	# hall side; the well used to cut it in two (the manager's office to the security room was 57 m round,
	# by the mezzanine and the lounge).
	{"code": "COR1", "name": "Office corridor", "k": 1, "rects": [Rect2(-22, -22, 28, 4), Rect2(10, -22, 12, 4), Rect2(6, -20, 4, 2)],
		"kind": ROOM, "access": STAFF},
	{"code": "LWL", "name": "Light-well", "k": 1, "rects": [Rect2(6, -22, 4, 2)], "kind": VOID, "access": STAFF},
	{"code": "REC", "name": "Records", "k": 1, "rects": [Rect2(-22, -34, 10, 12)], "kind": ROOM, "access": STAFF},
	{"code": "MGR", "name": "Manager's office", "k": 1, "rects": [Rect2(-12, -34, 10, 12)], "kind": ROOM, "access": STAFF},
	{"code": "MTG", "name": "Meeting room", "k": 1, "rects": [Rect2(-2, -34, 6, 12)], "kind": ROOM, "access": STAFF},
	{"code": "SEC", "name": "Security room", "k": 1, "rects": [Rect2(4, -34, 8, 12)], "kind": ROOM, "access": STAFF},
	{"code": "SS1", "name": "Staff stair", "k": 1, "rects": [Rect2(12, -34, 5, 12)], "kind": ROOM, "access": STAFF},
	{"code": "CNT1", "name": "Staff canteen", "k": 1, "rects": [Rect2(17, -34, 5, 12)], "kind": ROOM, "access": STAFF},
	{"code": "LNG", "name": "Executive lounge", "k": 1, "rects": [Rect2(12, -18, 10, 18)], "kind": ROOM, "access": STAFF},
	# The café's upper storey: shut (no stair since #823), over the café and its kitchen only.
	{"code": "CFU", "name": "Café upstairs (shut)", "k": 1, "rects": [Rect2(-32, -26, 10, 26)], "kind": SEALED, "access": STAFF},
	# --- B1, cash services (-1) ----------------------------------------------------------------
	# The deposit hall (#836): 24 x 12 m, zoned (HSDepositHall); the strongroom of public boxes through its grille
	# at the aisle's west end. South of both (z -6..-2) is foundation, no room.
	{"code": "DEP", "name": "Deposit hall", "k": -1, "rects": [Rect2(-12, -18, 24, 12)], "kind": ROOM, "access": PUBLIC},
	{"code": "SDR", "name": "Strongroom", "k": -1, "rects": [Rect2(-22, -18, 10, 12)], "kind": ROOM, "access": VAULT},
	{"code": "DST", "name": "Deposit stair", "k": -1, "rects": [Rect2(12, -18, 10, 16)], "kind": ROOM, "access": PUBLIC},
	{"code": "SVC", "name": "Service corridor", "k": -1, "rects": [Rect2(-22, -22, 34, 4)], "kind": ROOM, "access": STAFF},
	{"code": "ARC", "name": "Archive", "k": -1, "rects": [Rect2(-22, -34, 16, 12)], "kind": ROOM, "access": STAFF},
	{"code": "CNT", "name": "Counting room", "k": -1, "rects": [Rect2(-6, -34, 8, 12)], "kind": ROOM, "access": STAFF},
	{"code": "CHK", "name": "Checkpoint", "k": -1, "rects": [Rect2(2, -34, 10, 12)], "kind": ROOM, "access": VAULT},
	{"code": "SST", "name": "Staff stair", "k": -1, "rects": [Rect2(12, -34, 5, 16)], "kind": ROOM, "access": STAFF},
	# The boiler room under the yard (#855: 11 x 16 m, was 15 x 16 with eight small things in it; east of x 28 is earth).
	{"code": "BOI", "name": "Boiler room", "k": -1, "rects": [Rect2(17, -34, 11, 16)], "kind": ROOM, "access": STAFF},
	# Down the freezer's hatch (#823): the café's old wine cellar, forgotten, and
	# behind its boarded-up doorway the forgotten coal workings (a chamber under
	# the bin yard and a caved-in side gallery, a dead end), into the coal tunnel:
	# a crawl under the back lane to the head of the old incline (#830; it no
	# longer runs on to a coal store over the vault lobby: the store and its hatch are gone).
	{"code": "CEL", "name": "Old wine cellar", "k": -1, "rects": [Rect2(-30, -26, 8, 7)], "kind": ROOM, "access": STAFF},
	{"code": "MIN", "name": "Old coal workings", "k": -1, "rects": [Rect2(-29, -34, 7, 8), Rect2(-32, -31, 3, 2), Rect2(-27, -38, 5, 4)], "kind": ROOM, "access": STAFF},
	# #863: the tunnel is the squeeze under the roof fall (a crawl, 4 m); the incline's head beyond it is a room
	# of its own, its whole floor the incline's opening (HSMineBreach.INCLINES).
	{"code": "TUN", "name": "Old coal tunnel", "k": -1, "rects": [Rect2(-22, -38, 4, 4)], "kind": CRAWL, "access": STAFF},
	{"code": "HED", "name": "Old incline head", "k": -1, "rects": [Rect2(-18, -38, 8, 4)], "kind": ROOM, "access": STAFF},
	# --- B2, the vault level (-2) --------------------------------------------------------------
	{"code": "VLB", "name": "Vault lobby", "k": -2, "rects": [Rect2(2, -38, 10, 16)], "kind": ROOM, "access": VAULT},
	{"code": "GTH", "name": "Gate hall", "k": -2, "rects": [Rect2(-6, -34, 8, 12)], "kind": ROOM, "access": VAULT},
	{"code": "VLT", "name": "The vault", "k": -2, "rects": [Rect2(-22, -34, 16, 16)], "kind": ROOM, "access": VAULT},
	{"code": "BOX", "name": "Deposit-box room", "k": -2, "rects": [Rect2(-22, -18, 16, 8)], "kind": ROOM, "access": VAULT},
	{"code": "SST2", "name": "Staff stair", "k": -2, "rects": [Rect2(12, -34, 5, 16)], "kind": ROOM, "access": STAFF},
	# The mine's landing gallery (#830): the incline from the tunnel comes down here, beside the vault and
	# the gate hall (a wall between, no door), and the next incline goes on down to B3.
	{"code": "INC", "name": "Old incline", "k": -2, "rects": [Rect2(-19, -38, 19, 4)], "kind": ROOM, "access": STAFF},
	# --- B3, the old mine's deepest workings (-3; #830) ----------------------------------------
	# The drift at the incline's foot, under the back lane, turning in under the gate hall; and the old
	# working it leads to, which happens to lie right under the vault: the vault's floor is its roof.
	{"code": "DRF", "name": "Old drift", "k": -3, "rects": [Rect2(-9, -38, 12, 4), Rect2(-1, -34, 4, 6)], "kind": ROOM, "access": STAFF},
	{"code": "UVL", "name": "Under the vault", "k": -3, "rects": [Rect2(-15, -32, 14, 6)], "kind": ROOM, "access": STAFF},
	# --- The roof (2) --------------------------------------------------------------------------
	{"code": "ROF", "name": "Roof", "k": 2, "rects": [Rect2(-22, -34, 34, 34), Rect2(12, -26, 10, 26)], "kind": OUTDOOR, "access": STAFF},
	{"code": "PLT", "name": "Plant room", "k": 2, "rects": [Rect2(17, -34, 5, 8)], "kind": ROOM, "access": STAFF},
	{"code": "BLK", "name": "Stair bulkhead", "k": 2, "rects": [Rect2(12, -34, 5, 8)], "kind": ROOM, "access": STAFF},
]

## Rooms reached only by a stair or a ladder (#596), no door on their storey
## (#830: the old mine's landing gallery, between its two inclines; HSMineBreach).
const STAIR_ONLY: Array[String] = ["INC"]

## Door gaps: [storey, room a, room b ("" = the street / outside), centre (x, z) on
## their shared edge, width (m)]. Gates and locked doors are obstacles in later
## stages; here every one is a gap in the wall.
const DOORS: Array = [
	# Ground
	[0, "HAL", "", Vector2(-5, 0), 3.0],  # the front door
	[0, "CAF", "", Vector2(-27, 0), 2.0],  # the café's front door
	[0, "CAF", "CAK", Vector2(-27, -14), 1.6],  # the kitchen's swing door
	[0, "CAK", "FRZ", Vector2(-24, -22), 1.2],  # the freezer's heavy door (HSCafeBack)
	[0, "CAK", "BIN", Vector2(-29, -26), 1.6],  # the café's back door, out to the bin yard and the lane
	# The tellers' staff gate (layer 1), x -4..-2 (#827 moved it a metre east, clear of the grand stair's newel
	# then; #847 moved the stair off the front door's axis and the counter back to z -14).
	[0, "HAL", "TLR", Vector2(-3, -14), 1.2],
	[0, "TLR", "COR", Vector2(-10, -18), 1.4],
	[0, "COR", "LOK", Vector2(-18, -22), 1.2],
	[0, "COR", "BRK", Vector2(-10, -22), 1.2],
	[0, "COR", "CSH", Vector2(-2, -22), 1.2],
	[0, "COR", "ANT", Vector2(2, -20), 1.4],
	[0, "HAL", "ANT", Vector2(7, -18), 2.0],  # the antechamber's glass door: the vault stair in sight
	[0, "ANT", "STE", Vector2(12, -24), 1.4],  # north of the staff stair's opening
	[0, "HAL", "LOA", Vector2(12, -6), 3.0],
	[0, "LOA", "ALY", Vector2(22, -8), 1.4],  # the alley's side door
	[0, "STE", "YRD", Vector2(22, -26), 2.0],  # the loading dock: its door (HSDoors, #847) is a staff door's width
	[0, "LOK", "LNE", Vector2(-18, -34), 1.4],  # the staff back door
	# First floor
	[1, "MEZ", "COR1", Vector2(-6, -18), 1.4],  # the staff door
	[1, "COR1", "REC", Vector2(-17, -22), 1.2],
	[1, "COR1", "MGR", Vector2(-7, -22), 1.2],
	[1, "COR1", "MTG", Vector2(1, -22), 1.2],
	[1, "COR1", "SEC", Vector2(11, -22), 1.0],
	[1, "COR1", "CNT1", Vector2(18, -22), 1.4],
	[1, "COR1", "SS1", Vector2(14, -22), 1.4],
	[1, "MEZ", "ATR", Vector2(-19, -8), 3.2],  # the grand stair's top, through the railing round its notch (#847)
	[1, "MEZ", "LNG", Vector2(12, -9), 2.0],
	[1, "LNG", "COR1", Vector2(16, -18), 1.4],
	# B1
	[-1, "SVC", "DEP", Vector2(-10, -18), 1.6],
	[-1, "SVC", "ARC", Vector2(-14, -22), 1.2],
	[-1, "SVC", "CNT", Vector2(-2, -22), 1.2],
	[-1, "SVC", "CHK", Vector2(9, -22), 1.6],  # east of the vault stair's flight overhead
	[-1, "SVC", "SST", Vector2(12, -20), 1.4],
	[-1, "DEP", "DST", Vector2(12, -10), 3.0],
	[-1, "DEP", "SDR", Vector2(-12, -10.5), 3.0],  # the strongroom's barred grille, parked open (HSDepositHall)
	[-1, "SST", "BOI", Vector2(17, -21), 1.4],  # by the landing, clear of the flight's opening
	[-1, "CEL", "MIN", Vector2(-28, -26), 1.6],  # the boarded-up doorway behind the wine rack (HSCellarBoards)
	[-1, "MIN", "TUN", Vector2(-22, -36), 4.0],  # the haulage road runs into the squeeze under the roof fall (#863)
	[-1, "TUN", "HED", Vector2(-18, -36), 4.0],  # and out of it at the incline's head
	# B2
	[-2, "VLB", "GTH", Vector2(2, -28), 1.6],  # the time-lock gate (layer 3)
	[-2, "GTH", "VLT", Vector2(-6, -28), 2.0],  # the vault door (layer 4)
	[-2, "VLT", "BOX", Vector2(-14, -18), 1.6],
	[-2, "VLB", "SST2", Vector2(12, -26), 1.4],
	# B3 (#830)
	[-3, "DRF", "UVL", Vector2(-1, -30), 2.0],  # the drift opens into the old working under the vault
	# Roof
	[2, "ROF", "PLT", Vector2(18, -26), 1.4],
	[2, "ROF", "BLK", Vector2(16, -26), 1.2],
	[2, "ROF", "", Vector2(22, -17), 2.0],  # the fire escape's landing, through the parapet
]


static func rooms() -> Array[Dictionary]:
	return ROOMS


static func rooms_on(k: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in ROOMS:
		if int(r.k) == k:
			out.append(r)
	return out


static func room(code: String) -> Dictionary:
	for r: Dictionary in ROOMS:
		if r.code == code:
			return r
	return {}


## The room at (x, z) on storey k (unmirrored), or "" (outside every room).
static func room_at(k: int, x: float, z: float) -> String:
	for r: Dictionary in rooms_on(k):
		for rect: Rect2 in r.rects:
			if rect.has_point(Vector2(x, z)):
				return r.code
	return ""


## Do rooms `a` and `b` (b "" = outside) share the edge through `at`? The door
## sits on it: one side in `a`, the other in `b`, 0.5 m either way.
static func door_on_edge(k: int, a: String, b: String, at: Vector2) -> bool:
	for d: Vector2 in [Vector2(0.5, 0), Vector2(0, 0.5)]:
		var p := room_at(k, at.x + d.x, at.y + d.y)
		var q := room_at(k, at.x - d.x, at.y - d.y)
		if (p == a and q == b) or (p == b and q == a):
			return true
	return false


## The doors of storey k touching room `code`.
static func doors_of(k: int, code: String) -> Array:
	return DOORS.filter(func(d: Array) -> bool: return int(d[0]) == k and (d[1] == code or d[2] == code))
