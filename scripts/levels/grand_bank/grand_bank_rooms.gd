class_name GrandBankRooms
extends RefCounted
## The Grand Bank's plan as data (spec docs/superpowers/specs/2026-12-01-grand-bank-design.md,
## section 3): every room's rectangles per storey, the door gaps, the stairs and
## the navigation zones. GBShell builds the slabs, walls and stairs from these
## tables, and tests check them, so the plan in the spec and the plan in the
## game can't drift. Everything here is unmirrored; the level mirrors (Level._m).
##
## Stage 0 (the measuring prototype): rooms, walls, door gaps and stairs only.
## Room names are plan labels, not shown to players yet (the directory boards
## of stage 5 will translate them).
## North is -z, the street is south (+z). A rect is Rect2(x, z, width, depth).

## Storeys (Storey.y(k)): B2 -2, B1 -1, G 0, 1, 2, the roof 3.
const LOWEST := -2
const HIGHEST := 3
## The block: x -28..28, z -48..0 (the old tunnel runs on under the pavement to z 2).
const BLOCK := Rect2(-28, -48, 56, 48)
const PLAN := Rect2(-28, -48, 56, 50)

## Room kinds. "room": walls round it. "open": open air (terraces, the roof):
## a parapet at the block's edge, no wall to another open room. "void": the
## atrium and the dome (no floor; a railing round it).
const ROOM := "room"
const OPEN := "open"
const VOID := "void"

## Spec section 3's districts (the colour bands on the walls), for floor colours.
const DISTRICT_COLOR := {
	"D1": Color(0.55, 0.53, 0.5), "D2": Color(0.78, 0.72, 0.58), "D3": Color(0.55, 0.4, 0.28),
	"D4": Color(0.36, 0.5, 0.38), "D5": Color(0.46, 0.46, 0.48), "D6": Color(0.36, 0.44, 0.6),
	"D7": Color(0.72, 0.5, 0.3), "D8": Color(0.62, 0.3, 0.28), "D9": Color(0.5, 0.34, 0.5),
	"D10": Color(0.5, 0.52, 0.54), "D11": Color(0.7, 0.62, 0.3), "D12": Color(0.42, 0.47, 0.52),
	"D13": Color(0.5, 0.36, 0.26), "D14": Color(0.5, 0.34, 0.3),
}


## Every room: {code, name, k, rects, district, kind, surface}. Built once.
static func rooms() -> Array[Dictionary]:
	if not _rooms.is_empty():
		return _rooms
	# --- Ground floor (G) ---
	_r("HAL", "Grand hall", 0, [Rect2(-12, -20, 24, 20)], "D2", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("TLR", "Teller aisle", 0, [Rect2(-12, -24, 24, 4)], "D2", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("CAF", "Penny's Cafe", 0, [Rect2(-28, -12, 12, 12)], "D3", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("ATM", "ATM lobby", 0, [Rect2(-16, -12, 4, 12)], "D3", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("LOA", "Loans hall", 0, [Rect2(-28, -24, 16, 12)], "D3", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("MAI", "Mail room", 0, [Rect2(-28, -36, 12, 12)], "D4", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("CAN", "Canteen and kitchen", 0, [Rect2(-28, -48, 12, 12)], "D4", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("WCO", "West corridor", 0, [Rect2(-16, -48, 4, 24)], "D4", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("CSH", "Cash office", 0, [Rect2(-12, -32, 24, 8)], "D5", ROOM, "carpet")  # i18n-ignore (plan labels)
	_core(0, "concrete")
	_r("LOK", "Staff lockers", 0, [Rect2(-8, -48, 16, 8)], "D5", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("RIS", "Riser", 0, [Rect2(-12, -48, 4, 4)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("STO", "Cleaning store", 0, [Rect2(8, -48, 4, 4)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("SDR", "Safe-deposit reception", 0, [Rect2(12, -12, 16, 12)], "D6", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("SEC", "Security lobby", 0, [Rect2(12, -24, 16, 12)], "D6", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("ECO", "East corridor", 0, [Rect2(12, -48, 4, 24)], "D6", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("BAY", "Armoured-car bay", 0, [Rect2(16, -40, 12, 16)], "D6", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("DOK", "Loading dock", 0, [Rect2(16, -48, 12, 8)], "D6", ROOM, "concrete")  # i18n-ignore (plan labels)
	# --- First floor (1) ---
	_r("REN", "Wing under renovation", 1, [Rect2(-28, -48, 12, 12)], "D7", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("TUB", "Tube Exchange", 1, [Rect2(-28, -36, 12, 12)], "D7", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("TRD", "Trading floor", 1, [Rect2(-28, -24, 16, 24)], "D7", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("WCO", "West corridor", 1, [Rect2(-16, -48, 4, 24)], "D7", ROOM, "tile")  # i18n-ignore (plan labels)
	_core(1, "concrete")
	_r("RIS", "Riser", 1, [Rect2(-12, -48, 4, 4)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("STO", "Store", 1, [Rect2(8, -48, 4, 4)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("SRV", "Server room", 1, [Rect2(-8, -48, 16, 8)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("MGR", "Branch manager's office", 1, [Rect2(-12, -32, 12, 8)], "D5", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("BRK", "Staff break room", 1, [Rect2(0, -32, 12, 8)], "D5", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("MEZ", "Mezzanine gallery", 1, [Rect2(-12, -24, 24, 4), Rect2(-12, -4, 24, 4), Rect2(-12, -20, 4, 16), Rect2(8, -20, 4, 16)], "D2", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("VD1", "Atrium", 1, [Rect2(-8, -20, 16, 16)], "D2", VOID, "")  # i18n-ignore (plan labels)
	_r("ECO", "East corridor", 1, [Rect2(12, -48, 4, 36)], "D8", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("CLK", "The Clink", 1, [Rect2(16, -48, 12, 8)], "D8", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("GBR", "Guards' break room", 1, [Rect2(16, -40, 12, 8)], "D8", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("ARM", "Armoury", 1, [Rect2(16, -32, 12, 8)], "D8", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("CTL", "Security control room", 1, [Rect2(16, -24, 12, 12)], "D8", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("PVT", "Private banking lounge", 1, [Rect2(12, -12, 16, 12)], "D2", ROOM, "carpet")  # i18n-ignore (plan labels)
	# --- Executive floor (2) ---
	_r("TER", "Terraces", 2, [Rect2(-28, -48, 8, 48), Rect2(20, -48, 8, 48), Rect2(-20, -48, 40, 4)], "D10", OPEN, "concrete")  # i18n-ignore (plan labels)
	_r("DIN", "Executive dining", 2, [Rect2(-20, -44, 8, 20)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("BRD", "Boardroom", 2, [Rect2(-20, -24, 8, 24)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("STA", "Stair A", 2, [Rect2(-12, -44, 4, 12)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("STB", "Stair B", 2, [Rect2(8, -44, 4, 12)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("PAN", "Pantry", 2, [Rect2(-12, -32, 4, 8)], "D9", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("TRO", "Trophy nook", 2, [Rect2(8, -32, 4, 8)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("CMP", "Company secretary", 2, [Rect2(-8, -44, 16, 4)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("EXW", "Executive washroom", 2, [Rect2(-8, -40, 4, 4)], "D9", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("LFT", "Dead lift shaft", 2, [Rect2(-4, -40, 4, 4)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("CLO", "Cloakroom", 2, [Rect2(0, -40, 8, 4)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("COR", "Core corridor", 2, [Rect2(-8, -36, 16, 4)], "D5", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("LNG", "Executive lounge", 2, [Rect2(-8, -32, 16, 8)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("GAL", "Executive gallery", 2, [Rect2(-12, -24, 24, 4), Rect2(-12, -4, 24, 4), Rect2(-12, -20, 4, 16), Rect2(8, -20, 4, 16)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("BRG", "The bridge", 2, [Rect2(-8, -12, 16, 2)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("VD2", "Atrium", 2, [Rect2(-8, -20, 16, 8), Rect2(-8, -10, 16, 6)], "D2", VOID, "")  # i18n-ignore (plan labels)
	_r("VPO", "Vice-presidents' offices", 2, [Rect2(12, -44, 8, 20)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("PRS", "President's office", 2, [Rect2(12, -24, 8, 16)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("SCY", "Secretary's room", 2, [Rect2(12, -8, 8, 8)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	# --- The roof (3) ---
	_r("RF", "Roof", 3, [Rect2(-8, -44, 4, 12), Rect2(-4, -44, 4, 4), Rect2(-4, -36, 4, 4), Rect2(0, -44, 8, 12),  # i18n-ignore (plan labels)
		Rect2(-12, -32, 32, 8), Rect2(-20, -24, 40, 4), Rect2(-20, -20, 12, 16), Rect2(8, -20, 12, 16),  # i18n-ignore
		Rect2(-20, -4, 4, 4), Rect2(16, -4, 4, 4)], "D10", OPEN, "concrete")  # i18n-ignore
	_r("PLN", "Plant deck", 3, [Rect2(-20, -44, 8, 20)], "D10", OPEN, "concrete")  # i18n-ignore (plan labels)
	_r("HEL", "Helipad", 3, [Rect2(8, -44, 12, 12)], "D10", OPEN, "concrete")  # i18n-ignore (plan labels)
	_r("SGN", "The sign", 3, [Rect2(-16, -4, 32, 4)], "D10", OPEN, "concrete")  # i18n-ignore (plan labels)
	_r("BLK", "Stair A bulkhead", 3, [Rect2(-12, -44, 4, 12)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("LMR", "Lift machine room", 3, [Rect2(-4, -40, 4, 4)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("DOM", "The dome", 3, [Rect2(-8, -20, 16, 16)], "D2", VOID, "")  # i18n-ignore (plan labels)
	# --- Lower ground (B1) ---
	_r("SDH", "Safe-deposit hall", -1, [Rect2(12, -24, 16, 24)], "D11", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("ARC", "Archives", -1, [Rect2(-12, -24, 24, 24)], "D11", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("RDG", "Reading room", -1, [Rect2(-12, -32, 24, 8)], "D11", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("CEL", "Cafe cellar", -1, [Rect2(-24, -12, 12, 12)], "D3", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("STR", "Stores", -1, [Rect2(-28, -36, 16, 12)], "D11", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("CLD", "Cold store", -1, [Rect2(-28, -48, 16, 12)], "D11", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("STA", "Stair A", -1, [Rect2(-12, -44, 4, 12)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("STB", "Stair B", -1, [Rect2(8, -44, 4, 12)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("COR", "Core corridor", -1, [Rect2(-8, -36, 16, 4)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("LAU", "Laundry", -1, [Rect2(-8, -40, 4, 4)], "D11", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("PIT", "Lift pit", -1, [Rect2(-4, -40, 4, 4)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("CHK", "Checkpoint", -1, [Rect2(0, -40, 8, 4)], "D11", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("VLB", "Vault lobby", -1, [Rect2(-8, -48, 16, 8)], "D12", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("RIS", "Riser", -1, [Rect2(-12, -48, 4, 4)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("GCP", "Guard's cupboard", -1, [Rect2(8, -48, 4, 4)], "D11", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("ECO", "East corridor", -1, [Rect2(12, -48, 4, 24)], "D11", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("CNT", "Counting room", -1, [Rect2(16, -40, 12, 16)], "D11", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("COI", "Coin store", -1, [Rect2(16, -48, 12, 8)], "D11", ROOM, "concrete")  # i18n-ignore (plan labels)
	# --- Vault level (B2) ---
	_r("LLB", "Lower lobby", -2, [Rect2(-8, -48, 16, 8)], "D12", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("GTH", "Gate hall", -2, [Rect2(-8, -40, 16, 4)], "D12", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("MTR", "Man-trap", -2, [Rect2(-2, -36, 4, 4)], "D12", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("BTH", "Control booth", -2, [Rect2(-8, -36, 6, 4)], "D12", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("CHT", "Cart hatch", -2, [Rect2(2, -36, 6, 4)], "D12", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("ROT", "The rotunda", -2, [Rect2(-8, -32, 16, 8)], "D12", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("VLT", "The vault", -2, [Rect2(-8, -24, 16, 16)], "D12", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("BUL", "Bullion passage", -2, [Rect2(8, -40, 8, 4)], "D12", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("PLT", "Plant room", -2, [Rect2(12, -48, 16, 8), Rect2(16, -40, 12, 4), Rect2(12, -36, 16, 12)], "D13", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("PSW", "West passage", -2, [Rect2(-12, -48, 4, 4)], "D13", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("PSE", "East passage", -2, [Rect2(8, -48, 4, 8)], "D13", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("PMP", "Pump room", -2, [Rect2(-20, -48, 8, 16)], "D13", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("TUN", "The old bullion tunnel", -2, [Rect2(-24, -44, 4, 46)], "D13", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("SPR", "The spur", -2, [Rect2(-20, -16, 12, 4)], "D13", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("STA", "Stair A", -2, [Rect2(-12, -44, 4, 12)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	return _rooms


static var _rooms: Array[Dictionary] = []


static func _r(code: String, name: String, k: int, rects: Array, district: String, kind: String, surface: String) -> void:
	var rs: Array[Rect2] = []
	for r: Rect2 in rects:
		rs.append(r)
	_rooms.append({"code": code, "name": name, "k": k, "rects": rs, "district": district, "kind": kind, "surface": surface})


## The core rooms repeated on G and the first floor (spec: "as on the ground floor").
static func _core(k: int, surface: String) -> void:
	_r("STA", "Stair A", k, [Rect2(-12, -44, 4, 12)], "D5", ROOM, surface)  # i18n-ignore (plan labels)
	_r("STB", "Stair B", k, [Rect2(8, -44, 4, 12)], "D5", ROOM, surface)  # i18n-ignore (plan labels)
	_r("COR", "Core corridor", k, [Rect2(-8, -36, 16, 4)], "D5", ROOM, surface)  # i18n-ignore (plan labels)
	_r("JAN", "Janitor's closet", k, [Rect2(-8, -40, 4, 4)], "D5", ROOM, surface)  # i18n-ignore (plan labels)
	_r("LFT", "Dead lift shaft", k, [Rect2(-4, -40, 4, 4)], "D5", ROOM, surface)  # i18n-ignore (plan labels)
	_r("NPS", "North passage", k, [Rect2(0, -40, 4, 4)], "D5", ROOM, surface)  # i18n-ignore (plan labels)
	_r("WC", "Toilets", k, [Rect2(4, -40, 4, 4)], "D5", ROOM, "tile")  # i18n-ignore (plan labels)


## The rooms on storey `k`.
static func rooms_on(k: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in rooms():
		if r.k == k:
			out.append(r)
	return out


## Door gaps: [k, x, z, width, along]. `along` "x": the wall runs along x (the
## door is in a wall at that z); "z": the wall runs along z. From the spec's
## door tables; the ones it leaves out (so a room isn't sealed) are marked +.
## Stage 0 has gaps only: no doors, locks or gates.
const DOORS := [
	# G: the street front
	[0, 0.0, 0.0, 3.2, "x"], [0, -6.5, 0.0, 2.1, "x"], [0, 6.5, 0.0, 2.1, "x"],
	[0, -22.0, 0.0, 1.8, "x"], [0, -14.0, 0.0, 1.8, "x"], [0, 20.0, 0.0, 1.8, "x"],
	# G: the hall
	[0, -12.0, -6.0, 3.0, "z"], [0, -12.0, -16.0, 3.0, "z"], [0, 12.0, -6.0, 3.0, "z"], [0, 12.0, -16.0, 1.8, "z"],
	[0, -10.8, -20.0, 1.8, "x"], [0, 10.8, -20.0, 1.8, "x"],  # the teller gates: 1.8 m, not the spec's 1.2 m (guards path through)
	[0, -10.0, -24.0, 1.8, "x"], [0, 10.0, -24.0, 1.8, "x"],
	[0, -12.0, -28.0, 1.8, "z"], [0, 12.0, -28.0, 1.8, "z"], [0, 0.0, -32.0, 1.8, "x"],
	# G: outside doors
	[0, -28.0, -30.0, 1.8, "z"], [0, -22.0, -48.0, 1.8, "x"], [0, 0.0, -48.0, 1.8, "x"],
	[0, 28.0, -18.0, 1.8, "z"], [0, 28.0, -32.0, 8.0, "z"], [0, 22.0, -48.0, 4.0, "x"],
	# G: staff
	[0, 26.0, -12.0, 1.8, "x"], [0, -16.0, -30.0, 1.8, "z"], [0, -16.0, -42.0, 1.8, "z"],
	[0, -12.0, -34.0, 1.8, "z"], [0, -8.0, -34.0, 1.8, "z"], [0, 8.0, -34.0, 1.8, "z"], [0, 12.0, -34.0, 1.8, "z"],
	[0, 16.0, -28.0, 2.4, "z"], [0, 16.0, -44.0, 1.8, "z"], [0, 14.0, -24.0, 1.8, "x"], [0, 24.0, -40.0, 2.4, "x"],
	[0, -6.0, -36.0, 1.8, "x"], [0, 2.0, -36.0, 1.8, "x"], [0, 2.0, -40.0, 1.8, "x"], [0, 6.0, -36.0, 1.8, "x"],  # +
	# 1
	[1, -12.0, -12.0, 1.8, "z"], [1, -6.0, -24.0, 1.8, "x"], [1, 6.0, -24.0, 1.8, "x"], [1, 12.0, -6.0, 1.8, "z"],
	[1, 12.0, -14.0, 1.8, "z"], [1, 28.0, -18.0, 1.8, "z"], [1, -22.0, -24.0, 1.8, "x"],
	[1, -12.0, -34.0, 1.8, "z"], [1, -8.0, -34.0, 1.8, "z"], [1, 8.0, -34.0, 1.8, "z"], [1, 12.0, -34.0, 1.8, "z"],
	[1, -16.0, -30.0, 1.8, "z"], [1, -16.0, -42.0, 1.8, "z"], [1, -14.0, -24.0, 1.8, "x"],  # +
	[1, 16.0, -18.0, 1.8, "z"], [1, 16.0, -28.0, 1.8, "z"], [1, 16.0, -36.0, 1.8, "z"], [1, 16.0, -44.0, 1.8, "z"],  # +
	[1, 14.0, -12.0, 1.8, "x"], [1, -6.0, -36.0, 1.8, "x"], [1, 2.0, -36.0, 1.8, "x"], [1, 6.0, -36.0, 1.8, "x"],  # +
	[1, 2.0, -40.0, 1.8, "x"], [1, -4.0, -32.0, 1.8, "x"], [1, 4.0, -32.0, 1.8, "x"],  # +
	# 2
	[2, -12.0, -12.0, 1.8, "z"], [2, 12.0, -4.0, 1.8, "z"], [2, 16.0, -8.0, 1.8, "x"], [2, 0.0, -24.0, 3.0, "x"],
	[2, -20.0, -12.0, 1.8, "z"], [2, -20.0, -34.0, 1.8, "z"], [2, 20.0, -34.0, 1.8, "z"],
	[2, -8.0, -34.0, 1.8, "z"], [2, 8.0, -34.0, 1.8, "z"],
	[2, -12.0, -34.0, 1.8, "z"], [2, 12.0, -34.0, 1.8, "z"], [2, -6.0, -36.0, 1.8, "x"], [2, 4.0, -36.0, 1.8, "x"],  # +
	[2, 4.0, -40.0, 1.8, "x"], [2, 0.0, -32.0, 1.8, "x"], [2, -8.0, -28.0, 1.8, "z"], [2, 8.0, -28.0, 1.8, "z"],  # +
	# The roof: the bulkhead door
	[3, -8.0, -34.0, 1.8, "z"],
	# B1
	[-1, 12.0, -18.0, 1.8, "z"], [-1, 14.0, -24.0, 1.8, "x"], [-1, 0.0, -24.0, 3.0, "x"],
	[-1, -4.0, -32.0, 1.8, "x"], [-1, 4.0, -32.0, 1.8, "x"], [-1, -6.0, -36.0, 1.8, "x"], [-1, 4.0, -36.0, 1.8, "x"],
	[-1, -12.0, -34.0, 1.8, "z"], [-1, 4.0, -40.0, 1.8, "x"],
	[-1, -8.0, -34.0, 1.8, "z"], [-1, 8.0, -34.0, 1.8, "z"], [-1, 12.0, -34.0, 1.8, "z"],  # +
	[-1, 16.0, -28.0, 1.8, "z"], [-1, 16.0, -44.0, 1.8, "z"], [-1, -4.0, -38.0, 1.8, "z"], [-1, 12.0, -46.0, 1.8, "z"],  # +
	# B2
	[-2, 0.0, -40.0, 3.0, "x"], [-2, 0.0, -36.0, 1.8, "x"], [-2, 0.0, -32.0, 1.8, "x"], [-2, 0.0, -24.0, 3.0, "x"],
	[-2, -8.0, -34.0, 1.8, "z"], [-2, -12.0, -34.0, 1.8, "z"], [-2, 8.0, -38.0, 1.8, "z"],
	[-2, -20.0, -42.0, 1.8, "z"], [-2, -20.0, -14.0, 1.8, "z"],
	[-2, -8.0, -46.0, 1.8, "z"], [-2, -12.0, -46.0, 1.8, "z"], [-2, 8.0, -44.0, 1.8, "z"], [-2, 12.0, -44.0, 1.8, "z"],  # +
	[-2, 16.0, -38.0, 1.8, "z"],  # +
]

## Boundaries that aren't walls: [k, code a, code b, kind]. The teller counter
## is waist high (the gates in it are door gaps).
const LOW_EDGES := [[0, "HAL", "TLR", "counter"]]
const COUNTER_H := 1.0

## The stairwells: switchback flights (spec: "landing at the south end, two
## flights north of it"). {id, rect, from_k, to_k}. A storey's landing is the
## south 4 m (z -36..-32); its flights run 6 m north (z -42..-36) to a half
## landing (z -44..-42) 1.85 m up: 17°.
const STAIRWELLS := [
	{"id": "A", "rect": Rect2(-12, -44, 4, 12), "from_k": -2, "to_k": 3},
	{"id": "B", "rect": Rect2(8, -44, 4, 12), "from_k": -1, "to_k": 2},
]
## The stair flights (and half landing) part of a stairwell: open in every slab above its lowest storey.
const FLIGHT_DEPTH := 8.0
const LANDING_Z := -36.0
const HALF_LANDING_Z := -42.0

## The vault stair, 1.8 m wide, 32°: from the B1 vault lobby down to the B2
## lower lobby. Stage 0 turned it to run along x (west, down): the spec's
## (-5, -41) -> (-5, -47) left 0.85 m at each end between the stair and a wall,
## too little to turn onto it (no path used it). This way each end has 3-7 m.
const VAULT_STAIR_TOP := Vector3(1, -3.7, -44)
const VAULT_STAIR_FOOT := Vector3(-5, -7.4, -44)
const VAULT_STAIR_W := 1.8
const VAULT_STAIR_HOLE := Rect2(-5, -45, 6, 2)
## Its navigation zone: from flat floor at one end to flat floor at the other.
const VAULT_STAIR_ZONE := Rect2(-8, -48, 10, 8)

## The vault, the van and the measuring points (stage 0's walk run).
const VAN_POINT := Vector3(0, 0, 4.5)
const VAULT_POINT := Vector3(0, -7.4, -16)
const ROOF_POINT := Vector3(0, 11.1, -28)
const LOWER_LOBBY_POINT := Vector3(4, -7.4, -44)
## The spec's main way down (section 1): through a teller gate, the cash office
## and its core door, then the stairs, the day gate and the vault stair.
const MAIN_ROUTE_VIA: Array[Vector3] = [Vector3(11, 0, -21), Vector3(10, 0, -25), Vector3(0, 0, -33), Vector3(4, -3.7, -39)]
## One point per storey, far from the stairs, for the path query between every pair.
const STOREY_POINTS := {
	-2: Vector3(0, -7.4, -16), -1: Vector3(0, -3.7, -10), 0: Vector3(0, 0, -10),
	1: Vector3(-20, 3.7, -10), 2: Vector3(-16, 7.4, -12), 3: Vector3(0, 11.1, -28),
}


## The flights' part of a stairwell's rect (open in the slabs above its lowest storey).
static func flight_rect(well: Dictionary) -> Rect2:
	var r: Rect2 = well.rect
	return Rect2(r.position.x, r.position.y, r.size.x, FLIGHT_DEPTH)


## Holes in storey `k`'s floor, besides the atrium (a "void" room): stair flights.
static func holes_on(k: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for w: Dictionary in STAIRWELLS:
		if k > int(w.from_k) and k <= int(w.to_k):
			out.append(flight_rect(w))
	if k == -1:
		out.append(VAULT_STAIR_HOLE)
	return out


# --- The 1 m grid ---------------------------------------------------------------------

## Storey `k` on a 1 m grid over PLAN: {Vector2i(x, z) cell min corner: room index
## in rooms()}. Cells no room covers are absent (outside, or solid).
static func grid(k: int) -> Dictionary:
	var out := {}
	var all := rooms()
	for i in all.size():
		var r: Dictionary = all[i]
		if r.k != k:
			continue
		for rect: Rect2 in r.rects:
			for x in range(int(rect.position.x), int(rect.end.x)):
				for z in range(int(rect.position.y), int(rect.end.y)):
					out[Vector2i(x, z)] = i
	return out


## Pure check: pairs of rooms on the same storey whose rects overlap (none expected).
static func overlaps() -> Array[String]:
	var out: Array[String] = []
	var all := rooms()
	for i in all.size():
		for j in range(i + 1, all.size()):
			if all[i].k != all[j].k:
				continue
			for a: Rect2 in all[i].rects:
				for b: Rect2 in all[j].rects:
					if a.intersects(b):  # touching edges don't count
						out.append("%s/%s on %d" % [all[i].code, all[j].code, all[i].k])  # i18n-ignore
	return out


## Floor area (m²) of storey `k`: indoor rooms ("room"), open air ("open"). Voids excluded.
static func area(k: int, kind := ROOM) -> float:
	var total := 0.0
	for r in rooms_on(k):
		if r.kind == kind:
			for rect: Rect2 in r.rects:
				total += rect.get_area()
	return total


## Navigation zones (spec section 8: one region per district, joined at doors
## and stairs). Each is an unmirrored AABB; neighbours share a face, and a
## zone's edge is only ever cut across flat floor (a door, a landing), never
## across a stair: the stairs are zones of their own, spanning their storeys.
static func nav_zones() -> Array[AABB]:
	var out: Array[AABB] = []
	var vertical: Array[Dictionary] = []
	for w: Dictionary in STAIRWELLS:
		vertical.append({"rect": w.rect, "from_k": w.from_k, "to_k": w.to_k})
	vertical.append({"rect": VAULT_STAIR_ZONE, "from_k": -2, "to_k": -1})  # the vault stair
	for v in vertical:
		out.append(_band(v.rect, v.from_k, v.to_k))
	for k in range(LOWEST, HIGHEST + 1):
		# West, the middle (south and north of the cash office line) and east. The
		# tunnel runs on under the pavement on B2 only.
		var columns: Array[Rect2] = [Rect2(-28, -48, 16, 50 if k == LOWEST else 48), Rect2(-12, -24, 24, 24),
			Rect2(-12, -48, 24, 24), Rect2(12, -48, 16, 48)]
		var cut: Array[Rect2] = []
		for v in vertical:
			if k >= int(v.from_k) and k <= int(v.to_k):
				cut.append(v.rect)
		for c in columns:
			for part in Level.cut_rects(c, cut):
				out.append(_band(part, k, k))
	# The street, the lanes and the yards round the block (the ground's ring).
	for part in Level.cut_rects(Rect2(-52, -66, 104, 86), [BLOCK]):
		out.append(_band(part, 0, 0))
	return out


## A zone over `rect` from storey `k0`'s floor to storey `k1`'s (headroom included,
## the slab above excluded).
static func _band(rect: Rect2, k0: int, k1: int) -> AABB:
	var y0 := Storey.y(k0) - 0.6
	var y1 := Storey.y(k1) + 3.0
	return AABB(Vector3(rect.position.x, y0, rect.position.y), Vector3(rect.size.x, y1 - y0, rect.size.y))
