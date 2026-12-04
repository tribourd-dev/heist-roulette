class_name GrandBankRooms
extends RefCounted
## The Grand Bank's plan as data (spec docs/superpowers/specs/2026-12-01-grand-bank-design.md,
## section 3): every room's rectangles per storey, the door gaps, the stairs and
## the navigation zones. GBShell builds the slabs, walls and stairs from these
## tables, and tests check them, so the plan in the spec and the plan in the
## game can't drift. Everything here is unmirrored; the level mirrors (Level._m).
##
## Stage 0 built the rooms, walls, door gaps and the two stairwells; stage 1
## (#351) adds the shafts, the openings in the floors (stairs, ladders, chutes,
## drops), the links between storeys (LINKS) and what each door gap is
## (DOORS' options). Stage 2b (#373, docs/superpowers/specs/2026-12-01-grand-bank-silhouette.md)
## clips G, 1 and 2 to outline() (a round corner, chamfers, the angled side and
## its notch: no longer a box), opens two courts (WELL) with balconies, makes the
## rotunda's void round on 2 and on the roof, and adds the pavilion's rooms. Room names are plan labels, not shown to players yet (the
## directory boards of stage 5 will translate them).
## North is -z, the street is south (+z). A rect is Rect2(x, z, width, depth).

## Storeys (Storey.y(k)): B2 -2, B1 -1, G 0, 1, 2, the roof 3.
const LOWEST := -2
const HIGHEST := 3
## The block: x -28..28, z -48..0. The old tunnel runs on under the pavement to
## its stairs up to the subway kiosk (z 0..10), so the plan reaches z 10.
const BLOCK := Rect2(-28, -48, 56, 48)
const PLAN := Rect2(-28, -48, 56, 58)

## Room kinds. "room": walls round it. "open": open air (terraces, the roof):
## a parapet at the block's edge, no wall to another open room. "void": the
## atrium and the dome (no floor; a railing round it).
const ROOM := "room"
const OPEN := "open"
const VOID := "void"
## A closed shaft: walls round it like a room, but no floor (the laundry chute
## boxed in on the ground floor).
const SHAFT := "shaft"
## A court open to the sky (stage 2b): walls round it like a room, a floor only
## on the ground floor, open above (a railing to a balcony, a parapet to a terrace).
const WELL := "well"
## A balcony inside a court (stage 2b): a floor, a railing to the court's air.
const BALCONY := "balcony"

## Spec section 3's districts (the colour bands on the walls), for floor colours.
const DISTRICT_COLOR := {
	"D1": Color(0.55, 0.53, 0.5), "D2": Color(0.78, 0.72, 0.58), "D3": Color(0.55, 0.4, 0.28),
	"D4": Color(0.36, 0.5, 0.38), "D5": Color(0.46, 0.46, 0.48), "D6": Color(0.36, 0.44, 0.6),
	"D7": Color(0.72, 0.5, 0.3), "D8": Color(0.62, 0.3, 0.28), "D9": Color(0.5, 0.34, 0.5),
	"D10": Color(0.5, 0.52, 0.54), "D11": Color(0.7, 0.62, 0.3), "D12": Color(0.42, 0.47, 0.52),
	"D13": Color(0.5, 0.36, 0.26), "D14": Color(0.5, 0.34, 0.3),
}


## Stage 2b's courts and the pavilion (unmirrored).
const PIGEON_COURT := Rect2(-20, -24, 6, 6)
## Stage 3 (#353) widened Staff Court north into the car bay: 6 x 9 m, not 6 x 6.
const STAFF_COURT := Rect2(16, -27, 6, 9)
## The pavilion's rooms on 1 and 2, projecting over the portico.
const PAVILION := Rect2(-8, 0, 16, 3)
## The rotunda (2) and the great drum's ledge (the roof): a round void.
const ROTUNDA_CENTRE := Vector2(0, -12)
const ROTUNDA_R := 8.0


## Every room: {code, name, k, rects, district, kind, surface}. Built once.
static func rooms() -> Array[Dictionary]:
	if not _rooms.is_empty():
		return _rooms
	# --- Ground floor (G) ---
	_r("HAL", "Grand hall", 0, [Rect2(-12, -20, 24, 20)], "D2", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("TLR", "Teller aisle", 0, [Rect2(-12, -24, 24, 4)], "D2", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("CAF", "Penny's Cafe", 0, [Rect2(-28, -12, 12, 12)], "D3", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("ATM", "ATM lobby", 0, [Rect2(-16, -12, 4, 12)], "D3", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("LOA", "Loans hall", 0, [Rect2(-28, -24, 8, 12), Rect2(-20, -18, 8, 6), Rect2(-14, -24, 2, 6)], "D3", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("PGC", "Pigeon Court", 0, [PIGEON_COURT], "D14", WELL, "concrete")  # i18n-ignore (plan labels)
	_r("MAI", "Mail room", 0, [Rect2(-28, -36, 12, 12)], "D4", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("CAN", "Canteen and kitchen", 0, [Rect2(-28, -48, 12, 12)], "D4", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("WCO", "West corridor", 0, [Rect2(-16, -48, 4, 24)], "D4", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("CSH", "Cash office", 0, [Rect2(-12, -32, 24, 8)], "D5", ROOM, "carpet")  # i18n-ignore (plan labels)
	_core(0, "concrete")
	_r("CHU", "Laundry chute", 0, [Rect2(-8, -40, 2, 2)], "D5", SHAFT, "")  # i18n-ignore (plan labels)
	_r("HST", "Cash hoist", 0, [Rect2(16, -40, 2, 2)], "D6", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("LOK", "Staff lockers", 0, [Rect2(-8, -48, 16, 8)], "D5", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("RIS", "Riser", 0, [Rect2(-12, -48, 4, 4)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("STO", "Cleaning store", 0, [Rect2(8, -48, 4, 4)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("SDR", "Safe-deposit reception", 0, [Rect2(12, -12, 16, 12)], "D6", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("SEC", "Security lobby", 0, [Rect2(12, -24, 4, 12), Rect2(16, -18, 12, 6), Rect2(22, -24, 6, 6)], "D6", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("STC", "Staff Court", 0, [STAFF_COURT], "D14", WELL, "concrete")  # i18n-ignore (plan labels)
	_r("ECO", "East corridor", 0, [Rect2(12, -48, 4, 24)], "D6", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("BAY", "Armoured-car bay", 0, [Rect2(18, -40, 10, 2), Rect2(16, -38, 12, 11), Rect2(22, -27, 6, 3)], "D6", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("PLS", "Pallet store", 0, [Rect2(16, -48, 12, 8)], "D6", ROOM, "concrete")  # i18n-ignore (plan labels)
	# --- First floor (1) ---
	_r("REN", "Wing under renovation", 1, [Rect2(-28, -48, 12, 12)], "D7", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("TUB", "Tube Exchange", 1, [Rect2(-28, -36, 12, 12)], "D7", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("TRD", "Trading floor", 1, [Rect2(-28, -24, 8, 24), Rect2(-20, -18, 8, 18), Rect2(-14, -24, 2, 6)], "D7", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("PGB", "Pigeon Court balcony", 1, [Rect2(-20, -24, 2, 6)], "D14", BALCONY, "concrete")  # i18n-ignore (plan labels)
	_r("PGC", "Pigeon Court", 1, [Rect2(-18, -24, 4, 6)], "D14", WELL, "")  # i18n-ignore (plan labels)
	_r("PAV", "Pavilion room", 1, [PAVILION], "D2", ROOM, "tile")  # i18n-ignore (plan labels)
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
	# Stage 2b re-plans the security wing round the angled side: the Clink moves
	# next to Staff Court (a friend breaks you out from the balcony).
	_r("GBR", "Guards' break room", 1, [Rect2(16, -48, 12, 8)], "D8", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("ARM", "Armoury", 1, [Rect2(16, -40, 12, 8)], "D8", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("CLK", "The Clink", 1, [Rect2(16, -32, 12, 5), Rect2(22, -27, 6, 3)], "D8", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("CTL", "Security control room", 1, [Rect2(16, -18, 12, 6), Rect2(22, -24, 6, 6)], "D8", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("SCB", "Staff Court balcony", 1, [Rect2(20, -27, 2, 9), Rect2(16, -27, 4, 2)], "D14", BALCONY, "concrete")  # i18n-ignore (plan labels)
	_r("STC", "Staff Court", 1, [Rect2(16, -25, 4, 7)], "D14", WELL, "")  # i18n-ignore (plan labels)
	_r("PVT", "Private banking lounge", 1, [Rect2(12, -12, 2, 3), Rect2(22, -12, 6, 3), Rect2(12, -9, 16, 9)], "D2", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("PST", "President's stair", 1, [Rect2(14, -12, 8, 3)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	# --- Executive floor (2) ---
	# The terrace ring: west, the front (stage 2b's setback), east and the north strip.
	_r("TER", "Terraces", 2, [Rect2(-28, -48, 8, 48), Rect2(20, -48, 8, 21), Rect2(22, -27, 6, 9), Rect2(20, -18, 8, 18), Rect2(18, -44, 2, 4), Rect2(19, -40, 1, 1),  # i18n-ignore
		Rect2(-20, -48, 40, 4), Rect2(-20, -4, 12, 4), Rect2(8, -4, 12, 4)], "D10", OPEN, "concrete")  # i18n-ignore (plan labels)
	_r("PGC", "Pigeon Court", 2, [PIGEON_COURT], "D14", WELL, "")  # i18n-ignore (plan labels)
	_r("STC", "Staff Court", 2, [STAFF_COURT], "D14", WELL, "")  # i18n-ignore (plan labels)
	_r("PVU", "The Founder's Room", 2, [PAVILION], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("DIN", "Executive dining", 2, [Rect2(-20, -44, 8, 20)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("BRD", "Boardroom", 2, [Rect2(-20, -18, 8, 14), Rect2(-14, -24, 2, 6)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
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
	# The rotunda: the void is round on 2 (r 8); the old square's corners are gallery floor.
	var round2 := _round_void([Rect2(-8, -20, 16, 8), Rect2(-8, -10, 16, 6)])
	var gal: Array = [Rect2(-12, -24, 24, 4), Rect2(-8, -4, 16, 4), Rect2(-12, -20, 4, 16), Rect2(8, -20, 4, 16)]
	gal.append_array(round2[1])
	_r("GAL", "Executive gallery", 2, gal, "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("BRG", "The bridge", 2, [Rect2(-8, -12, 16, 2)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("VD2", "Atrium", 2, round2[0], "D2", VOID, "")  # i18n-ignore (plan labels)
	# (Stage 2b: its north-east corner is terrace, so the ring passes inside the angled parapet.)
	_r("VPO", "Vice-presidents' offices", 2, [Rect2(12, -44, 6, 4), Rect2(12, -40, 7, 1), Rect2(12, -39, 8, 12), Rect2(12, -27, 4, 3)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("PRS", "President's office", 2, [Rect2(12, -24, 4, 6), Rect2(12, -18, 8, 10)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	_r("SCY", "Secretary's room", 2, [Rect2(12, -8, 8, 4)], "D9", ROOM, "carpet")  # i18n-ignore (plan labels)
	# --- The roof (3) ---
	# Stage 2b: the courts open in the deck, the front row is the terrace below
	# (the sign moves to the pavilion's frieze), the belvedere round the pavilion's
	# drum, and the great drum's ledge round the round void.
	var round3 := _round_void([Rect2(-8, -20, 16, 16)])
	var rf: Array = [Rect2(-8, -44, 4, 12), Rect2(-4, -44, 4, 4), Rect2(-4, -36, 4, 4), Rect2(0, -44, 8, 12),
		Rect2(-12, -32, 28, 8), Rect2(16, -32, 4, 5), Rect2(-14, -24, 30, 4), Rect2(-14, -20, 6, 2), Rect2(-20, -18, 12, 14), Rect2(8, -20, 8, 2),
		Rect2(8, -18, 12, 14)]
	rf.append_array(round3[1])
	_r("RF", "Roof", 3, rf, "D10", OPEN, "concrete")  # i18n-ignore (plan labels)
	_r("PLN", "Plant deck", 3, [Rect2(-20, -44, 8, 20)], "D10", OPEN, "concrete")  # i18n-ignore (plan labels)
	_r("HEL", "Helipad", 3, [Rect2(8, -44, 12, 12)], "D10", OPEN, "concrete")  # i18n-ignore (plan labels)
	_r("BEL", "The belvedere", 3, [Rect2(-8, -4, 16, 7)], "D10", OPEN, "concrete")  # i18n-ignore (plan labels)
	_r("BLK", "Stair A bulkhead", 3, [Rect2(-12, -44, 4, 12)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("LMR", "Lift machine room", 3, [Rect2(-4, -40, 4, 4)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("PGC", "Pigeon Court", 3, [PIGEON_COURT], "D14", WELL, "")  # i18n-ignore (plan labels)
	_r("STC", "Staff Court", 3, [Rect2(16, -27, 4, 9)], "D14", WELL, "")  # i18n-ignore (plan labels)
	_r("DOM", "The dome", 3, round3[0], "D2", VOID, "")  # i18n-ignore (plan labels)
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
	_r("CNT", "Counting room", -1, [Rect2(18, -40, 10, 2), Rect2(16, -38, 12, 14)], "D11", ROOM, "tile")  # i18n-ignore (plan labels)
	_r("HST", "Cash hoist", -1, [Rect2(16, -40, 2, 2)], "D11", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("TSH", "Tunnel stair", -1, [Rect2(-24, 0, 4, 10)], "D13", ROOM, "concrete")  # i18n-ignore (plan labels)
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
	_r("PLT", "Plant room", -2, [Rect2(12, -48, 16, 8), Rect2(18, -40, 10, 2), Rect2(16, -38, 12, 2), Rect2(12, -36, 16, 12)], "D13", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("HST", "Cash hoist", -2, [Rect2(16, -40, 2, 2)], "D12", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("PSW", "West passage", -2, [Rect2(-12, -48, 4, 4)], "D13", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("PSE", "East passage", -2, [Rect2(8, -48, 4, 8)], "D13", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("PMP", "Pump room", -2, [Rect2(-20, -48, 8, 16)], "D13", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("TUN", "The old bullion tunnel", -2, [Rect2(-24, -44, 4, 54)], "D13", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("SPR", "The spur", -2, [Rect2(-20, -16, 12, 4)], "D13", ROOM, "concrete")  # i18n-ignore (plan labels)
	_r("STA", "Stair A", -2, [Rect2(-12, -44, 4, 12)], "D5", ROOM, "concrete")  # i18n-ignore (plan labels)
	return _rooms


static var _rooms: Array[Dictionary] = []


static func _r(code: String, name: String, k: int, rects: Array, district: String, kind: String, surface: String) -> void:
	var rs: Array[Rect2] = []
	for r: Rect2 in rects:
		rs.append(r)
	_rooms.append({"code": code, "name": name, "k": k, "rects": rs, "district": district, "kind": kind, "surface": surface})


## `square`'s cells split by the rotunda's circle: [the cells wholly inside it
## (the void), the rest (floor)], each as rects one row deep. Pure.
static func _round_void(square: Array) -> Array:
	var inside: Array = []
	var rest: Array = []
	for sq: Rect2 in square:
		for z in range(int(sq.position.y), int(sq.end.y)):
			var x0 := int(sq.position.x)
			var x1 := int(sq.end.x)
			var a := x1
			var b := x0
			for x in range(x0, x1):
				if _cell_in_circle(Vector2i(x, z), ROTUNDA_CENTRE, ROTUNDA_R):
					a = mini(a, x)
					b = maxi(b, x + 1)
			if a >= b:
				rest.append(Rect2(x0, z, x1 - x0, 1))
				continue
			inside.append(Rect2(a, z, b - a, 1))
			if a > x0:
				rest.append(Rect2(x0, z, a - x0, 1))
			if b < x1:
				rest.append(Rect2(b, z, x1 - b, 1))
	return [inside, rest]


## Are all four corners of `cell` inside the circle? Pure.
static func _cell_in_circle(cell: Vector2i, c: Vector2, r: float) -> bool:
	for d in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		if (Vector2(cell) + d).distance_to(c) > r + 0.0001:
			return false
	return true


## The core rooms repeated on G and the first floor (spec: "as on the ground floor").
static func _core(k: int, surface: String) -> void:
	_r("STA", "Stair A", k, [Rect2(-12, -44, 4, 12)], "D5", ROOM, surface)  # i18n-ignore (plan labels)
	_r("STB", "Stair B", k, [Rect2(8, -44, 4, 12)], "D5", ROOM, surface)  # i18n-ignore (plan labels)
	_r("COR", "Core corridor", k, [Rect2(-8, -36, 16, 4)], "D5", ROOM, surface)  # i18n-ignore (plan labels)
	# On the ground floor the laundry chute (CHU) is boxed in in its corner.
	var jan: Array = [Rect2(-6, -40, 2, 4), Rect2(-8, -38, 2, 2)] if k == 0 else [Rect2(-8, -40, 4, 4)]
	_r("JAN", "Janitor's closet", k, jan, "D5", ROOM, surface)  # i18n-ignore (plan labels)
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


## Is there a room `code` on storey `k`? (GBRoomRoles' rows.) Pure.
static func has_room(code: String, k: int) -> bool:
	for r in rooms_on(k):
		if r.code == code:
			return true
	return false


## Is `point` (unmirrored; only x and z matter) inside room `code`'s rects on storey `k`? Pure.
static func contains(code: String, k: int, point: Vector3) -> bool:
	for r in rooms_on(k):
		if r.code == code:
			for rect: Rect2 in r.rects:
				if rect.has_point(Vector2(point.x, point.z)):
					return true
	return false


## Door gaps: [k, x, z, width, along] or [k, x, z, width, along, options].
## `along` "x": the wall runs along x (the door is in a wall at that z); "z":
## the wall runs along z. From the spec's door tables; the ones it leaves out
## (so a room isn't sealed) are marked +. A gap can be in a wall, the teller
## counter, a railing or a parapet. Options:
##   "edge": the far side is outdoors with no navmesh (a window or a door onto
##           the fire escape, a window over the alley).
##   "link": the gap is one end of a LINKS entry (a ladder's top, the
##           scaffolding's): the room graph follows the link, not the gap.
##   "from": only passable from that room (a push-bar door, a window you drop out of).
##   "vent": a crawl gap, Level.VENT_H high (a duct runs through it).
##   "drill": the drill's thin wall stands in it (guards' navmesh never crosses it).
##   "shaft": one side is a shaft you climb (the hoist's rungs): no floor, no navmesh.
##   "sill"/"head": a window: wall up to the sill, open up to the head.
##   "low_rail": a railing gap filled with a LOW_RAIL_H rail a running jump clears (a drop).
##   "no_nav": kept off the guards' navmesh (GBLayers blocks it: the control booth's door into the rotunda).
##   "band": the gap is in a thick angled or curved outer wall (stage 2b), not on
##           a grid line: GBShell cuts it out of that wall; x, z is on its centre line.
##   "plank": the end of the plank across Pigeon Court (a parapet gap on the roof).
## Gates (stage 1's placeholders, GBWaysIn) stand in some of these gaps.
const DOORS := [
	# G: the street front
	[0, 0.0, 0.0, 3.2, "x"], [0, -6.5, 0.0, 2.1, "x"], [0, 6.5, 0.0, 2.1, "x"],
	[0, -14.0, 0.0, 1.8, "x"], [0, 20.0, 0.0, 1.8, "x"],
	[0, -20.1, -0.72, 1.8, "x", {"band": true}],  # the cafe's street door, in the round corner (stage 2b; was (-22, 0))
	# G: the hall
	[0, -12.0, -6.0, 3.0, "z"], [0, -12.0, -16.0, 3.0, "z"], [0, 12.0, -6.0, 3.0, "z"], [0, 12.0, -16.0, 1.8, "z"],
	[0, -10.8, -20.0, 1.8, "x"], [0, 10.8, -20.0, 1.8, "x"],  # the teller gates: 1.8 m, not the spec's 1.2 m (guards path through)
	[0, -10.0, -24.0, 1.8, "x"], [0, 10.0, -24.0, 1.8, "x"],
	[0, -12.0, -28.0, 1.8, "z"], [0, 12.0, -28.0, 1.8, "z"], [0, 0.0, -32.0, 1.8, "x"],
	# G: outside doors (the kitchen's moved east of the north-west chamfer, stage 2b)
	[0, -28.0, -30.0, 1.8, "z"], [0, -19.5, -48.0, 1.8, "x"], [0, 0.0, -48.0, 1.8, "x"],
	[0, -28.0, -34.0, 1.1, "z", {"vent": true}],  # the mail conveyor's flap into the mail cage (stage 4: MailConveyor; a push-bar flap)
	[0, 28.0, -18.0, 1.8, "z"], [0, 22.0, -37.25, 2.8, "z"], [0, 17.1, -48.0, 1.8, "x"],  # the roller door in the notch; the dock door
	# G: staff
	[0, 26.0, -12.0, 1.8, "x"], [0, -16.0, -30.0, 1.8, "z"], [0, -16.0, -42.0, 1.8, "z"],
	[0, -12.0, -34.0, 1.8, "z"], [0, -8.0, -34.0, 1.8, "z"], [0, 8.0, -34.0, 1.8, "z"], [0, 12.0, -34.0, 1.8, "z"],
	[0, 16.0, -29.5, 2.4, "z"], [0, 16.0, -44.0, 1.8, "z"], [0, 14.0, -24.0, 1.8, "x"], [0, 19.8, -40.0, 1.8, "x"],
	[0, -6.0, -36.0, 1.8, "x"], [0, 2.0, -36.0, 1.8, "x"], [0, 2.0, -40.0, 1.8, "x"], [0, 6.0, -36.0, 1.8, "x"],  # +
	[0, 18.0, -39.0, 1.8, "z", {"shaft": true}], [0, 12.0, -46.0, 1.8, "z"],  # + the hoist's bay door; the cleaning store
	[0, -2.0, -36.0, 1.8, "x", {"from": "LFT"}],  # + the dead lift's door: pried open from inside the shaft
	[0, -13.0, -24.0, 1.1, "x", {"vent": true}],  # + the janitor's vent: the loans hall to the west corridor (stage 2; 2b moved it 1 m east, off Pigeon Court's corner)
	# G: the courts (stage 2b). Pigeon Court: the loans hall's service door, its
	# window, the mail room's back door (lockpicks), the west corridor's window.
	[0, -20.0, -21.0, 1.8, "z"], [0, -17.0, -18.0, 1.4, "x", {"sill": 0.9, "head": 2.2}],
	[0, -18.0, -24.0, 1.8, "x"], [0, -15.0, -24.0, 1.4, "x", {"sill": 0.9, "head": 2.2}],
	# Staff Court: from the security lobby, and on to the bay.
	[0, 19.0, -18.0, 1.8, "x"], [0, 19.0, -27.0, 1.8, "x"],  # stage 3: the court reaches z -27
	# 1
	[1, -12.0, -12.0, 1.8, "z"], [1, -6.0, -24.0, 1.8, "x"], [1, 6.0, -24.0, 1.8, "x"], [1, 12.0, -6.0, 1.8, "z"],
	[1, 12.0, -14.0, 1.8, "z"], [1, -22.0, -24.0, 1.8, "x"],
	[1, 28.0, -18.0, 1.8, "z", {"edge": true, "from": "CTL"}],  # the fire escape door: opens from inside only
	[1, 28.0, -20.0, 1.8, "z", {"edge": true}],  # + the control room's window onto the fire escape (the glass cutter; 2b: off the corner)
	[1, -28.0, -14.5, 1.4, "z", {"edge": true, "from": "TRD", "sill": 0.9, "head": 2.2}],  # + the trading floor's
	[1, -28.0, -18.0, 1.4, "z", {"edge": true, "from": "TRD", "sill": 0.9, "head": 2.2}],  # + windows over the alley
	[1, -12.0, -34.0, 1.8, "z"], [1, -8.0, -34.0, 1.8, "z"], [1, 8.0, -34.0, 1.8, "z"], [1, 12.0, -34.0, 1.8, "z"],
	[1, -16.0, -30.0, 1.8, "z"], [1, -16.0, -42.0, 1.8, "z"], [1, -13.0, -24.0, 1.8, "x"],  # +
	[1, 16.0, -16.0, 1.8, "z"], [1, 16.0, -28.0, 1.8, "z"], [1, 16.0, -36.0, 1.8, "z"], [1, 16.0, -44.0, 1.8, "z"],  # +
	[1, -6.0, -36.0, 1.8, "x"], [1, 2.0, -36.0, 1.8, "x"], [1, 6.0, -36.0, 1.8, "x"],  # +
	[1, 2.0, -40.0, 1.8, "x"], [1, -4.0, -32.0, 1.8, "x"], [1, 4.0, -32.0, 1.8, "x"], [1, 12.0, -46.0, 1.8, "z"],  # +
	[1, 22.0, -10.5, 1.8, "z", {"from": "PST"}],  # + the foot of the president's stair: opens from the stair side
	[1, -2.0, -36.0, 1.8, "x", {"from": "LFT"}],  # +
	[1, -6.8, -4.0, 2.2, "x"], [1, 6.8, -4.0, 2.2, "x"],  # + the grand stairs' heads, in the atrium railing
	[1, -5.0, -20.0, 2.0, "x", {"low_rail": true}], [1, 5.0, -20.0, 2.0, "x", {"low_rail": true}],  # + drops onto the counter
	[1, 0.0, -4.0, 2.0, "x", {"low_rail": true}],  # + a drop into the hall by the door
	# 1: the courts' balconies (stage 2b). Pigeon Court: the trading floor's French
	# window and window, the balcony's drop. Staff Court: the control room's
	# balcony door and window, the Clink's barred window, the balcony's drop.
	[1, -20.0, -21.0, 1.8, "z"], [1, -17.0, -18.0, 1.4, "x", {"sill": 0.9, "head": 2.2}],
	[1, -18.0, -19.0, 1.6, "z", {"low_rail": true}],  # the balcony's drop into the court (clear of the ladder's foot)
	[1, 22.0, -21.0, 1.8, "z", {"from": "CTL"}], [1, 18.0, -18.0, 1.4, "x", {"sill": 0.9, "head": 2.2}],
	[1, 18.0, -27.0, 1.4, "x", {"sill": 0.9, "head": 2.2}], [1, 20.0, -19.0, 1.6, "z", {"low_rail": true}],
	# 1: the pavilion room, off the mezzanine; its middle window, out only (a drop by the van).
	[1, -4.0, 0.0, 1.8, "x"], [1, 4.0, 0.0, 1.8, "x"],
	[1, 0.0, 3.0, 1.4, "x", {"edge": true, "from": "PAV", "sill": 0.5, "head": 2.5}],  # a low sill a jump clears, 2 m clear over it (QA)
	# 1: the guards' break room's window over the yard, in the angled wall.
	[1, 20.3, -44.0, 1.4, "z", {"band": true, "edge": true, "from": "GBR", "sill": 0.9, "head": 2.2}],
	# 2
	[2, -12.0, -12.0, 1.8, "z"], [2, 12.0, -6.0, 1.8, "z"], [2, 0.0, -24.0, 3.0, "x"],
	[2, 13.0, -8.0, 1.8, "x"],  # the secretary to the president: at x 13, not the spec's 16, clear of his stair's railing
	[2, -20.0, -12.0, 1.8, "z"], [2, -20.0, -34.0, 1.8, "z"], [2, 20.0, -34.0, 1.8, "z"],
	[2, -8.0, -34.0, 1.8, "z"], [2, 8.0, -34.0, 1.8, "z"],
	[2, -12.0, -34.0, 1.8, "z"], [2, 12.0, -34.0, 1.8, "z"], [2, -6.0, -36.0, 1.8, "x"], [2, 4.0, -36.0, 1.8, "x"],  # +
	[2, 4.0, -40.0, 1.8, "x"], [2, 0.0, -32.0, 1.8, "x"], [2, -8.0, -28.0, 1.8, "z"], [2, 8.0, -28.0, 1.8, "z"],  # +
	[2, -2.0, -36.0, 1.8, "x", {"from": "LFT"}],  # +
	[2, -8.0, -11.0, 2.0, "z"], [2, 8.0, -11.0, 2.0, "z"],  # + the bridge's ends, open to the gallery
	[2, -28.0, -35.0, 1.8, "z", {"link": true}],  # + the scaffolding's top
	[2, 25.17, -29.5, 1.8, "z", {"link": true, "band": true}],  # + the fire escape's gangway, through the angled parapet (stage 2b)
	# 2 (stage 2b): the front terrace's glass doors (the boardroom, the secretary,
	# the gallery's south strip each side of the Founder's Room), the Founder's
	# Room off the gallery, and the courts' low-railed drops.
	[2, -16.0, -4.0, 1.8, "x"], [2, 16.0, -4.0, 1.8, "x"], [2, -8.0, -2.0, 1.8, "z"], [2, 8.0, -2.0, 1.8, "z"],
	[2, 0.0, 0.0, 3.0, "x"],
	# The terraces' ladders down onto the courts' balconies (a jump off a 2 m balcony overshoots it).
	[2, -20.0, -21.0, 1.2, "z", {"link": true}], [2, 22.0, -21.0, 1.2, "z", {"link": true}],
	# The roof: the bulkhead door, the machine room, the ladders' tops and the dome's catwalk
	[3, -8.0, -34.0, 1.8, "z"], [3, -2.0, -36.0, 1.8, "x"],  # + the machine room
	[3, -20.0, -26.0, 1.2, "z", {"link": true}], [3, 20.0, -30.0, 1.2, "z", {"link": true}],  # + (stage 2b: off the courts; stage 3: 3 m further north, off the wider court)
	[3, -17.0, -24.0, 1.0, "x", {"plank": true}], [3, -17.0, -18.0, 1.0, "x", {"plank": true}],  # + the plank's ends
	# B1
	[-1, 12.0, -18.0, 1.8, "z"], [-1, 14.0, -24.0, 1.8, "x"], [-1, 0.0, -24.0, 3.0, "x"],
	[-1, -4.0, -32.0, 1.8, "x"], [-1, 4.0, -32.0, 1.8, "x"], [-1, -6.0, -36.0, 1.8, "x"], [-1, 4.0, -36.0, 1.8, "x"],
	[-1, -12.0, -34.0, 1.8, "z"], [-1, 4.0, -40.0, 1.8, "x"],
	[-1, -12.0, -6.0, 2.0, "z", {"drill": true}],  # the cafe cellar's thin wall into the archives
	[-1, -6.0, -40.0, 1.1, "x", {"vent": true}],  # the laundry vent into the vault lobby
	[-1, -8.0, -34.0, 1.8, "z"], [-1, 8.0, -34.0, 1.8, "z"], [-1, 12.0, -34.0, 1.8, "z"],  # +
	[-1, 16.0, -28.0, 1.8, "z"], [-1, 16.0, -44.0, 1.8, "z"], [-1, -4.0, -38.0, 1.8, "z"], [-1, 12.0, -46.0, 1.8, "z"],  # +
	[-1, 18.0, -39.0, 1.8, "z", {"shaft": true}],  # + the hoist's middle stop
	[-1, -20.0, -36.0, 1.8, "x"],  # + the cold store, from the stores
	[-1, -24.0, -4.0, 1.2, "z", {"vent": true, "link": true}],  # + the barrel ramp's mouth (vault routes #500, GBCelRamp)
	# B2
	[-2, 0.0, -40.0, 3.0, "x"], [-2, 0.0, -36.0, 1.8, "x"], [-2, 0.0, -32.0, 1.8, "x"], [-2, 0.0, -24.0, 3.0, "x"],
	[-2, -8.0, -34.0, 1.8, "z"], [-2, -12.0, -34.0, 1.8, "z"], [-2, 8.0, -38.0, 1.8, "z"],
	[-2, -20.0, -42.0, 1.8, "z"], [-2, -20.0, -14.0, 1.8, "z"],
	[-2, 5.0, -36.0, 1.1, "x", {"vent": true}], [-2, 5.0, -32.0, 1.1, "x", {"vent": true}],  # the cart hatch's crawl
	[-2, -8.0, -46.0, 1.8, "z"], [-2, -12.0, -46.0, 1.8, "z"], [-2, 8.0, -44.0, 1.8, "z"], [-2, 12.0, -44.0, 1.8, "z"],  # +
	[-2, 16.0, -39.0, 1.8, "z"],  # + the hoist's foot (no door from the plant room: it would go round the time-lock gate)
	[-1, 23.5, -24.0, 1.8, "x", {"no_nav": true}],  # + stage 6: the stud wall from the deposit hall to the counting room (GBVariants, StudWall)
	[-2, -5.0, -32.0, 1.8, "x", {"no_nav": true}],  # + the control booth into the rotunda (stage 2: the booth is on the inside, so its back door is a way round the man-trap once opened from inside)
	[-2, -8.0, -14.0, 2.0, "z", {"drill": true}],  # + the spur's thick wall into the vault (the drill, from the tunnel)
	[-2, -24.0, -15.2, 1.2, "z", {"vent": true, "link": true}],  # + the barrel ramp's foot, in the tunnel (#500)
]


## A door entry's options (its sixth item), or {}. Pure.
static func door_options(d: Array) -> Dictionary:
	return d[5] if d.size() > 5 else {}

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
## lower lobby. Stage 0 turned it to run along x: the spec's (-5, -41) ->
## (-5, -47) left 0.85 m at each end between the stair and a wall, too little to
## turn onto it. Stage 1 turned it round (top at the west end, down eastwards),
## so the walk from the day gate crosses the lobby first: it puts the van-to-vault
## walk inside the owner's 115-145 m (stage 0's way round measured 114.8 m).
const VAULT_STAIR_TOP := Vector3(-6, -3.7, -45)
const VAULT_STAIR_FOOT := Vector3(0, -7.4, -45)
const VAULT_STAIR_W := 1.8
const VAULT_STAIR_HOLE := Rect2(-6, -46, 6, 2)
## Its navigation zone: from flat floor at one end to flat floor at the other.
const VAULT_STAIR_ZONE := Rect2(-8, -48, 10, 8)

## Straight flights inside the block (the stairwells are STAIRWELLS; the
## scaffolding and the fire escape are GBOutdoors'): {id, low, high, w}, the
## low end on its floor, unmirrored. At most 32° (test_grand_bank_rooms).
const STAIRS := [
	# The grand stairs: along the atrium's edges, up towards the front (spec section 3).
	{"id": "GrandStairW", "low": Vector3(-6.8, 0, -12), "high": Vector3(-6.8, 3.7, -4), "w": 2.2},
	{"id": "GrandStairE", "low": Vector3(6.8, 0, -12), "high": Vector3(6.8, 3.7, -4), "w": 2.2},
	# The gallery stair, mezzanine to the executive gallery, along the north wall.
	{"id": "GalleryStair", "low": Vector3(1, 3.7, -22.5), "high": Vector3(7, 7.4, -22.5), "w": 1.8},
	# The marble stair, reception down to the safe-deposit hall (lands at (24, -9)).
	{"id": "MarbleStair", "low": Vector3(24, -3.7, -9), "high": Vector3(24, 0, -3), "w": 2.4},
	# The president's private stair: his office down to its own lobby (PST) off the lounge.
	{"id": "PresidentStair", "low": Vector3(20, 3.7, -10.5), "high": Vector3(14, 7.4, -10.5), "w": 1.8},
	# The tunnel's stairs: B2 up to a landing under the pavement, then up to the kiosk.
	{"id": "TunnelStairLow", "low": Vector3(-23, -7.4, 2), "high": Vector3(-23, -3.7, 8), "w": 1.8},
	{"id": "TunnelStairHigh", "low": Vector3(-21, -3.7, 8), "high": Vector3(-21, 0, 2), "w": 1.8},
]

## Holes in the floors besides the stairwells' flights and the atrium:
## [k, rect, railed sides, low]. Sides: "n" the -z edge, "s" +z, "w" -x, "e"
## +x; `low` rails are LOW_RAIL_H (a drop a running jump clears). Rects in
## storeys other than G are whole 1 m cells (the slabs are built from cells).
const OPENINGS := [
	# G (holes in the ground)
	[0, Rect2(22.8, -9, 2.4, 6), "nwe", false],  # the marble stair
	[0, Rect2(-22, 2, 2, 6), "wes", false],  # the subway kiosk's stair (its gate is the north side)
	[0, Rect2(16, -40, 2, 2), "", false],  # the cash hoist's shaft
	[0, Rect2(-3, -40, 2, 2), "", false],  # the dead lift's ladder
	[0, Rect2(-8, -40, 2, 2), "", false],  # the laundry chute (boxed in: CHU)
	[0, Rect2(-24, -11, 2, 2), "", false],  # the cafe stockroom's trapdoor (a hatch shuts it)
	# 1
	[1, Rect2(-3, -40, 2, 2), "", false], [1, Rect2(-8, -40, 2, 2), "", false],  # the lift; the chute's hatch in the closet
	[1, Rect2(-20, -39, 2, 2), "", false],  # the renovation hole into the canteen (clear of the skylight above; 2b: off the chamfer)
	# 2
	[2, Rect2(-3, -40, 2, 2), "", false], [2, Rect2(-8, -40, 2, 2), "", false],  # the lift; the chute's top in the washroom
	[2, Rect2(1, -24, 6, 3), "sw", false],  # the gallery stair
	[2, Rect2(14, -12, 6, 3), "ns", false],  # the president's stair
	[2, Rect2(-25, -13, 2, 2), "", false], [2, Rect2(23, -19, 2, 2), "", false], [2, Rect2(-25, -43, 2, 2), "", false],  # skylights: trading floor, control room, renovation
	[2, Rect2(-11, -15, 2, 2), "nswe", true], [2, Rect2(9, -15, 2, 2), "nswe", true],  # the gallery's drops onto the mezzanine
	# The roof
	[3, Rect2(-3, -40, 2, 2), "", false],  # the machine room's hatch onto the lift's ladder
	[3, Rect2(-17, -11, 2, 2), "", false], [3, Rect2(-1, -29, 2, 2), "", false],  # stage 2b's lanterns: the boardroom, the lounge
	# B1
	[-1, Rect2(-6, -46, 6, 2), "nse", false],  # the vault stair
	[-1, Rect2(16, -40, 2, 2), "", false],  # the hoist
	[-1, Rect2(-24, 2, 2, 6), "ne", false],  # the tunnel's lower flight
]
## A railing a running jump clears (player.gd: about 0.9 m): the atrium's drops.
const LOW_RAIL_H := 0.8

## Climb volumes (Ladder): {id, rect (x, z), y0, y1, wall}: hands free of
## loot, W up and S down. `wall` is the side the rungs are on. y1 is a little
## over the top floor, so you climb out onto it.
const LADDERS := [
	{"id": "LiftLadder", "rect": Rect2(-3, -39.85, 2, 1.85), "y0": -3.7, "y1": 11.8, "wall": "n"},
	{"id": "HoistRungs", "rect": Rect2(16.15, -39.85, 1.7, 1.7), "y0": -7.4, "y1": 0.7, "wall": "n"},
	{"id": "CellarLadder", "rect": Rect2(-23.85, -11, 1.85, 2), "y0": -3.7, "y1": 0.7, "wall": "w"},
	{"id": "TerraceLadderW", "rect": Rect2(-21.2, -26.6, 1.05, 1.2), "y0": 7.4, "y1": 11.8, "wall": "e"},
	{"id": "TerraceLadderE", "rect": Rect2(20.15, -30.6, 1.05, 1.2), "y0": 7.4, "y1": 11.8, "wall": "w"},
	# Stage 2b: down from the terraces onto the courts' balconies (through a gap in the parapet).
	{"id": "PigeonLadder", "rect": Rect2(-19.95, -21.6, 0.95, 1.2), "y0": 3.7, "y1": 8.1, "wall": "w"},
	{"id": "StaffLadder", "rect": Rect2(21.0, -21.6, 0.95, 1.2), "y0": 3.7, "y1": 8.1, "wall": "e"},
]

## The links between storeys (spec section 3, "the 20 links"): {id, kind, a,
## b, way}. a and b are [k, x, z] points in the rooms they join (outside the
## block at any storey is the street, "OUT"); way "both" or "down" (a to b
## only). Kinds: stair, ladder, drop, chute, crawl (the barrel ramp), bags (loot only: the dumbwaiter
## and the mail chute, whose machines are stage 2's). For the room graph and the
## "every storey joins the next in four places" test; GBLinks builds them.
const LINKS := [
	{"id": "grand_w", "kind": "stair", "a": [0, -6.8, -13], "b": [1, -6.8, -2], "way": "both"},
	{"id": "grand_e", "kind": "stair", "a": [0, 6.8, -13], "b": [1, 6.8, -2], "way": "both"},
	{"id": "gallery", "kind": "stair", "a": [1, 0, -22.5], "b": [2, 7.5, -22.5], "way": "both"},
	{"id": "stair_a_b2", "kind": "stair", "a": [-2, -10, -34], "b": [-1, -10, -34], "way": "both"},
	{"id": "stair_a_b1", "kind": "stair", "a": [-1, -10, -34], "b": [0, -10, -34], "way": "both"},
	{"id": "stair_a_g", "kind": "stair", "a": [0, -10, -34], "b": [1, -10, -34], "way": "both"},
	{"id": "stair_a_1", "kind": "stair", "a": [1, -10, -34], "b": [2, -10, -34], "way": "both"},
	{"id": "stair_a_2", "kind": "stair", "a": [2, -10, -34], "b": [3, -10, -34], "way": "both"},
	{"id": "stair_b_b1", "kind": "stair", "a": [-1, 10, -34], "b": [0, 10, -34], "way": "both"},
	{"id": "stair_b_g", "kind": "stair", "a": [0, 10, -34], "b": [1, 10, -34], "way": "both"},
	{"id": "stair_b_1", "kind": "stair", "a": [1, 10, -34], "b": [2, 10, -34], "way": "both"},
	{"id": "marble", "kind": "stair", "a": [0, 24, -2], "b": [-1, 24, -10], "way": "both"},
	{"id": "vault_stair", "kind": "stair", "a": [-1, -7, -45], "b": [-2, 1, -45], "way": "both"},
	{"id": "president", "kind": "stair", "a": [2, 13, -10.5], "b": [1, 20, -10.5], "way": "both"},
	{"id": "tunnel_low", "kind": "stair", "a": [-2, -22, 1], "b": [-1, -22, 9], "way": "both"},
	{"id": "tunnel_high", "kind": "stair", "a": [-1, -22, 9], "b": [0, -21, 1], "way": "both"},
	{"id": "lift_b1", "kind": "ladder", "a": [-1, -2, -38], "b": [0, -2, -38], "way": "both"},
	{"id": "lift_g", "kind": "ladder", "a": [0, -2, -38], "b": [1, -2, -38], "way": "both"},
	{"id": "lift_1", "kind": "ladder", "a": [1, -2, -38], "b": [2, -2, -38], "way": "both"},
	{"id": "lift_2", "kind": "ladder", "a": [2, -2, -38], "b": [3, -2, -38], "way": "both"},
	{"id": "hoist_b2", "kind": "ladder", "a": [-2, 17, -39], "b": [-1, 17, -39], "way": "both"},
	{"id": "hoist_b1", "kind": "ladder", "a": [-1, 17, -39], "b": [0, 17, -39], "way": "both"},
	{"id": "cellar", "kind": "ladder", "a": [0, -23, -10], "b": [-1, -23, -10], "way": "both"},
	{"id": "terrace_ladder_w", "kind": "ladder", "a": [2, -21, -26], "b": [3, -19, -26], "way": "both"},
	{"id": "terrace_ladder_e", "kind": "ladder", "a": [2, 21, -30], "b": [3, 19, -30], "way": "both"},
	{"id": "laundry_2", "kind": "chute", "a": [2, -7, -39], "b": [-1, -7, -39], "way": "down"},
	{"id": "laundry_1", "kind": "chute", "a": [1, -7, -39], "b": [-1, -7, -39], "way": "down"},
	{"id": "mail_chute", "kind": "bags", "a": [1, -26, -23], "b": [0, -26, -25], "way": "down"},
	{"id": "dumbwaiter_b1", "kind": "bags", "a": [-1, -18, -43], "b": [0, -18, -43], "way": "both"},
	{"id": "dumbwaiter_g", "kind": "bags", "a": [0, -18, -43], "b": [1, -18, -43], "way": "both"},
	{"id": "dumbwaiter_1", "kind": "bags", "a": [1, -18, -43], "b": [2, -18, -43], "way": "both"},
	{"id": "atrium_w", "kind": "drop", "a": [1, -5, -21], "b": [0, -5, -19], "way": "down"},
	{"id": "atrium_e", "kind": "drop", "a": [1, 5, -21], "b": [0, 5, -19], "way": "down"},
	{"id": "atrium_s", "kind": "drop", "a": [1, 0, -2], "b": [0, 0, -5], "way": "down"},
	{"id": "gallery_drop_w", "kind": "drop", "a": [2, -10, -14], "b": [1, -10, -14], "way": "down"},
	{"id": "gallery_drop_e", "kind": "drop", "a": [2, 10, -14], "b": [1, 10, -14], "way": "down"},
	{"id": "skylight_trd", "kind": "drop", "a": [2, -24, -12], "b": [1, -24, -12], "way": "down"},
	{"id": "skylight_ctl", "kind": "drop", "a": [2, 24, -18], "b": [1, 24, -18], "way": "down"},
	{"id": "skylight_ren", "kind": "drop", "a": [2, -24, -42], "b": [1, -24, -42], "way": "down"},
	{"id": "drum_ledge", "kind": "drop", "a": [3, -8.6, -11], "b": [2, -7, -11], "way": "down"},  # stage 2b: was the dome's hatch
	{"id": "reno_hole", "kind": "drop", "a": [1, -19, -38], "b": [0, -19, -38], "way": "down"},
	{"id": "scaffolding", "kind": "stair", "a": [0, -31, -30], "b": [2, -26, -35], "way": "both"},
	{"id": "fire_escape_low", "kind": "stair", "a": [1, 30, -19], "b": [0, 32, -8], "way": "down"},  # up only once lowered from above
	{"id": "fire_escape_high", "kind": "stair", "a": [1, 30, -19], "b": [2, 24, -29.5], "way": "both"},  # by the gangway (2b)
	# Stage 2b's links, all down only: the courts' drops, two new lanterns, the pavilion's window.
	{"id": "pigeon_ladder", "kind": "ladder", "a": [2, -21, -21], "b": [1, -19, -21], "way": "both"},
	{"id": "pigeon_drop_1", "kind": "drop", "a": [1, -19, -21], "b": [0, -17, -21], "way": "down"},
	{"id": "staff_ladder", "kind": "ladder", "a": [2, 23, -21], "b": [1, 21, -21], "way": "both"},
	{"id": "staff_drop_1", "kind": "drop", "a": [1, 21, -21], "b": [0, 18, -20], "way": "down"},
	{"id": "lantern_brd", "kind": "drop", "a": [3, -16, -10], "b": [2, -16, -10], "way": "down"},
	{"id": "lantern_lng", "kind": "drop", "a": [3, 0, -28], "b": [2, 0, -28], "way": "down"},
	{"id": "pavilion_window", "kind": "drop", "a": [1, 0, 2], "b": [0, 0, 3.8], "way": "down"},
	# Vault routes (#500): the barrel ramp, a crouch-only crawl from the cafe cellar to the old tunnel (GBCelRamp).
	{"id": "barrel_ramp", "kind": "crawl", "a": [-1, -23, -4], "b": [-2, -22, -15.2], "way": "both"},
]

## The vault, the van and the measuring points (the walk run).
const VAN_POINT := Vector3(0, 0, 4.5)
const VAULT_POINT := Vector3(0, -7.4, -16)
const ROOF_POINT := Vector3(6, 11.1, -28)  # 2b: off the lounge's saucer dome
const LOWER_LOBBY_POINT := Vector3(4, -7.4, -44)
## The spec's main way down (section 1): through a teller gate, the cash office
## and its core door, then the stairs, the day gate and the vault stair.
const MAIN_ROUTE_VIA: Array[Vector3] = [Vector3(11, 0, -21), Vector3(10, 0, -25), Vector3(0, 0, -33), Vector3(4, -3.7, -39)]
## One point per storey, far from the stairs, for the path query between every pair.
const STOREY_POINTS := {
	-2: Vector3(0, -7.4, -16), -1: Vector3(0, -3.7, -10), 0: Vector3(0, 0, -10),
	1: Vector3(-20, 3.7, -10), 2: Vector3(-16, 7.4, -12), 3: Vector3(6, 11.1, -28),
}


## The flights' part of a stairwell's rect (open in the slabs above its lowest storey).
static func flight_rect(well: Dictionary) -> Rect2:
	var r: Rect2 = well.rect
	return Rect2(r.position.x, r.position.y, r.size.x, FLIGHT_DEPTH)


## Holes in storey `k`'s floor, besides the atrium (a "void" room) and shafts:
## the stairwells' flights and OPENINGS.
static func holes_on(k: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for w: Dictionary in STAIRWELLS:
		if k > int(w.from_k) and k <= int(w.to_k):
			out.append(flight_rect(w))
	for o: Array in OPENINGS:
		if int(o[0]) == k:
			out.append(o[1])
	return out


## The room code at a point [k, x, z] (unmirrored), "OUT" outside the block's
## rooms (the street, the lanes, the outside stairs), or "" in solid ground. Pure.
static func room_at(k: int, x: float, z: float) -> String:
	var g := grid(k)
	var cell := Vector2i(floori(x), floori(z))
	if g.has(cell):
		return rooms()[g[cell]].code
	if k < 0 and PLAN.has_point(Vector2(x, z)):
		return ""  # solid ground below the street
	return "OUT"


## Each district's boxes (spec section 8, `_add_district`): {district: [AABB]},
## one storey-high box per room rect, unmirrored. Stage 3 hides districts out
## of sight and puts their NPCs to sleep; for now it's data. Pure.
static func district_boxes() -> Dictionary:
	var out := {}
	for r in rooms():
		if not out.has(r.district):
			out[r.district] = []
		for rect: Rect2 in r.rects:
			out[r.district].append(_band(rect, r.k, r.k))
	return out


# --- The 1 m grid ---------------------------------------------------------------------

## Storey `k` on a 1 m grid over PLAN: {Vector2i(x, z) cell min corner: room index
## in rooms()}. Cells no room covers are absent (outside, or solid). On the
## storeys OUTLINE shapes (G, 1, 2) a cell inside the block belongs to the
## building only when its centre is inside the outline (stage 2b). Cached.
static func grid(k: int) -> Dictionary:
	if _grids.has(k):
		return _grids[k]
	var out := {}
	var all := rooms()
	var clip := k in OUTLINE_KS
	for i in all.size():
		var r: Dictionary = all[i]
		if r.k != k:
			continue
		for rect: Rect2 in r.rects:
			for x in range(int(rect.position.x), int(rect.end.x)):
				for z in range(int(rect.position.y), int(rect.end.y)):
					var c := Vector2(x + 0.5, z + 0.5)
					if clip and BLOCK.has_point(c) and not in_outline(c.x, c.y):
						continue
					out[Vector2i(x, z)] = i
	_grids[k] = out
	return out


static var _grids := {}


# --- The outline (stage 2b, #373: "not a box") ---------------------------------------------

## The storeys whose outer wall follows outline(); B1, B2 and the roof keep the block.
const OUTLINE_KS := [0, 1, 2]
## Non-axis walls are thick enough to hide the 1 m grid's steps (the silhouette
## addendum, "How angled and curved walls get built"): a 1:3 line steps at most
## (3 + 1) / (2 √10) = 0.63 m off it, a 45° line or the curve 0.71 m.
const SKEW_T := 1.3
const CURVE_T := 1.45
## The round south-west corner.
const CORNER_C := Vector2(-16, -12)
const CORNER_R := 12.0


## The outline above ground, clockwise from the alley's south end, unmirrored:
## [{kind "line"/"arc", a, b (Vector2: x, z), thick (0 = an ordinary 1 m grid
## wall), c, r, from, to (an arc: centre, radius, degrees; 0° east, 90° south)}].
## Pure. Stage 2b went past the addendum's 22 m cut (see its result section): a
## bigger round corner (r 12, not 8), a south-east chamfer and a longer
## north-west chamfer take the axis-aligned share from 79 % to under 70 %.
static func outline() -> Array[Dictionary]:
	if not _outline.is_empty():
		return _outline
	var pts: Array[Vector2] = [Vector2(-16, 0), Vector2(24, 0), Vector2(28, -4), Vector2(28, -21), Vector2(24, -33), Vector2(22, -35),
		Vector2(22, -39), Vector2(19, -48), Vector2(-22, -48), Vector2(-28, -42), Vector2(-28, -12)]
	_outline.append({"kind": "arc", "a": Vector2(-28, -12), "b": Vector2(-16, 0), "thick": CURVE_T, "c": CORNER_C, "r": CORNER_R,
		"from": 180.0, "to": 90.0})
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var axis := is_equal_approx(a.x, b.x) or is_equal_approx(a.y, b.y)
		var steep := absf(b.x - a.x) != absf(b.y - a.y)
		_outline.append({"kind": "line", "a": a, "b": b, "thick": 0.0 if axis else (SKEW_T if steep else CURVE_T)})
	return _outline


static var _outline: Array[Dictionary] = []


## A segment's length (m). Pure.
static func seg_length(s: Dictionary) -> float:
	if s.kind == "arc":
		return deg_to_rad(absf(float(s.to) - float(s.from))) * float(s.r)
	return (s.a as Vector2).distance_to(s.b)


## Is (x, z) inside the outline (the block less its cut corners)? Strictly:
## a point on the line is outside. Pure.
static func in_outline(x: float, z: float) -> bool:
	if x <= BLOCK.position.x or x >= BLOCK.end.x or z <= BLOCK.position.y or z >= BLOCK.end.y:
		return false
	if x < CORNER_C.x and z > CORNER_C.y and Vector2(x, z).distance_to(CORNER_C) >= CORNER_R:
		return false  # the round corner
	if x + z >= 24.0 or x + z <= -70.0:
		return false  # the south-east and north-west chamfers
	if z <= -21.0 and z > -33.0:
		return x < 28.0 + (z + 21.0) / 3.0  # the angled side, 1:3
	if z <= -33.0 and z > -35.0:
		return x < 22.0 + (z + 35.0)  # the notch's cheek, 45°
	if z <= -35.0 and z > -39.0:
		return x < 22.0  # the notch
	if z <= -39.0:
		return x < 22.0 + (z + 39.0) / 3.0  # the angled side past the notch
	return true


## Where point `p` is from non-axis segment `s`: Vector2(d, t), `d` its signed
## distance from the line (outward +), `t` how far along it from `a`. Pure.
static func seg_frame(s: Dictionary, p: Vector2) -> Vector2:
	if s.kind == "arc":
		var c: Vector2 = s.c
		var v := p - c
		var ang := rad_to_deg(atan2(v.y, v.x))
		var from: float = s.from
		var sweep := float(s.to) - from
		var rel := wrapf(ang - from, -180.0, 180.0) * signf(sweep)
		return Vector2(v.length() - float(s.r), deg_to_rad(rel) * float(s.r))
	var a: Vector2 = s.a
	var dir: Vector2 = ((s.b as Vector2) - a).normalized()
	var n := Vector2(dir.y, -dir.x)  # clockwise round the building: the outside is on the left of travel
	var mid := (a + (s.b as Vector2)) / 2.0
	if in_outline(mid.x + n.x * 0.5, mid.y + n.y * 0.5):
		n = -n
	return Vector2((p - a).dot(n), (p - a).dot(dir))


## The non-axis segment whose thick wall holds point `p`, or {}. `slack` widens
## the band along its length (its ends overlap the next wall). Pure.
static func band_at(p: Vector2, slack := 0.05) -> Dictionary:
	for s in outline():
		if float(s.thick) <= 0.0:
			continue
		var f := seg_frame(s, p)
		if absf(f.x) <= float(s.thick) / 2.0 + 0.001 and f.y >= -slack and f.y <= seg_length(s) + slack:
			return s
	return {}


## The share of the outline's length that runs along x or z, and its total
## length (m): Vector2(share, perimeter). Pure.
static func axis_share() -> Vector2:
	var axis := 0.0
	var total := 0.0
	for s in outline():
		var l := seg_length(s)
		total += l
		if float(s.thick) <= 0.0:
			axis += l
	return Vector2(axis / total, total)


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


## Floor area (m²) of storey `k`: indoor rooms ("room"), open air ("open"),
## courts ("well"). Counted in grid cells, so the outline clips it (stage 2b).
static func area(k: int, kind := ROOM) -> float:
	var all := rooms()
	var g := grid(k)
	var n := 0
	for cell: Vector2i in g:
		if all[g[cell]].kind == kind:
			n += 1
	return float(n)


## Navigation zones (spec section 8: one region per district, joined at doors
## and stairs). Each is an unmirrored AABB; neighbours share a face, and a
## zone's edge is only ever cut across flat floor (a door, a landing), never
## across a stair: the stairs are zones of their own, spanning their storeys.
static func nav_zones() -> Array[AABB]:
	var out: Array[AABB] = []
	var vertical: Array[Dictionary] = []
	for w: Dictionary in STAIRWELLS:
		vertical.append({"rect": w.rect, "from_k": w.from_k, "to_k": w.to_k})
	vertical.append_array(VERTICAL_ZONES)
	for v in vertical:
		out.append(_band(v.rect, v.from_k, v.to_k))
	for k in range(LOWEST, HIGHEST + 1):
		# West, the middle (south and north of the cash office line) and east.
		# Below the street the west column runs on under the pavement (the tunnel).
		var columns: Array[Rect2] = [Rect2(-28, -48, 16, 58 if k < 0 else 48), Rect2(-12, -24, 24, 24),
			Rect2(-12, -48, 24, 24), Rect2(12, -48, 16, 48)]
		var cut: Array[Rect2] = []
		for v in vertical:
			if k >= int(v.from_k) and k <= int(v.to_k):
				cut.append(v.rect)
		for c in columns:
			for part in Level.cut_rects(c, cut):
				out.append(_band(part, k, k))
		if k == 1 or k == 2:
			out.append(_band(PAVILION, k, k))  # stage 2b: the pavilion's rooms, over the portico
	# The street, the lanes and the yards round the block (the ground's ring),
	# less the tunnel's stairs (a zone of their own).
	for part in Level.cut_rects(Rect2(-52, -66, 104, 86), [BLOCK, TUNNEL_STAIR_ZONE]):
		out.append(_band(part, 0, 0))
	return out


## Zones spanning storeys besides the stairwells: each holds a stair and flat
## floor at both ends. {rect, from_k, to_k}.
const TUNNEL_STAIR_ZONE := Rect2(-24, 0, 4, 10)
const VERTICAL_ZONES := [
	{"rect": VAULT_STAIR_ZONE, "from_k": -2, "to_k": -1},
	{"rect": TUNNEL_STAIR_ZONE, "from_k": -2, "to_k": 0},
	# The hall, mezzanine and executive gallery round the atrium: the grand stairs and the gallery stair.
	{"rect": Rect2(-12, -24, 24, 24), "from_k": 0, "to_k": 2},
	{"rect": Rect2(20, -12, 8, 12), "from_k": -1, "to_k": 0},  # the marble stair
	{"rect": Rect2(12, -14, 16, 6), "from_k": 1, "to_k": 2},  # the president's stair
]


## A zone over `rect` from storey `k0`'s floor to storey `k1`'s (headroom included,
## the slab above excluded).
static func _band(rect: Rect2, k0: int, k1: int) -> AABB:
	var y0 := Storey.y(k0) - 0.6
	var y1 := Storey.y(k1) + 3.0
	return AABB(Vector3(rect.position.x, y0, rect.position.y), Vector3(rect.size.x, y1 - y0, rect.size.y))
