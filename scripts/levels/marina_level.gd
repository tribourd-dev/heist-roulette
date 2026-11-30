class_name MarinaLevel
extends Level
## Marina Yacht Club (#259, big maps spec §8): a members' club on the harbour
## and the owner's yacht, the Golden Parachute, moored stern-to off the quay.
## The prize is the owner's safe, below deck in one of three cabins (the seed
## picks which). Four levels: the piers and the yacht's lower deck at the
## water (storey -1, y -3.7), the street, the yard, the quay and the yacht's
## main deck (0), the clubhouse's upper floor, the boathouse loft and the
## yacht's sun deck and bridge (1, y 3.7), and the clubhouse's roof terrace and
## the boathouse roof (2, y 7.4). North is -z; the street and van are south.
##
##   x=-46  -40            -12  -2  2      18             40  46
##   z=-4  +[g]+-----[front door]---+--[gate]--+------------+-[open]+
##         |sl-| CLUBHOUSE: lounge  |  BOAT    | BOATHOUSE  | alley |
##         |ip |  (public), members |  YARD    | workshop,  | kayak |
##         |la-|  wing; upstairs:   | (cradles)| loft, roof | racks |
##         |ne |  offices; roof     |          | (skylight) | up to |
##   z=-26 |   +---[terrace]--------+ E stairs +-[harbour]--+-roof--+
##   z=-30 ======= BOARDWALK (0) over the CATWALK (-1) ==================
##   z=-36 ======+[W pier]+====[passerelle]=====+[E pier]+=============
##               |  -1    |   THE YACHT (moored |  -1    |
##               |        |   to one pier, the  |        |
##   z=-74       +--------+---- cross pontoon --+--------+
##
## Ways in: a member's guest through the clubhouse (a cloned card), the slip
## down to the catwalk under the boardwalk and along a pier to the yacht's crew
## door, the kayak racks to the boathouse roof and the skylight into its loft,
## and the loud one: force the yard gate and storm the yacht's salon.
## The spec's speedboat (a second exit) is left out: heist.gd's escape is the
## van's zone, shared by every target (see docs/PROGRESS.md).

const TellerScript := preload("res://scripts/gameplay/teller.gd")
const DisplayCaseScript := preload("res://scripts/gameplay/obstacles/display_case.gd")

## Job brief shown at staging (#47). Never names a tool.
const BRIEF: Array[String] = [
	"CLUBHOUSE — the bar's open to anyone; members only past the lounge",
	"THE GOLDEN PARACHUTE — the owner's yacht, stern-to; the safe's below deck",
	"GANGWAYS — only one is down tonight",
	"HARBOURMASTER — upstairs: the cameras and the suite's lasers",
	"BOATHOUSE — sails in the loft, a skylight, kayaks stacked out back",
	"STAFF — the owner never leaves the yacht, and knows the safe",
]

## Storey heights (Storey.y): the piers and the yacht's lower deck, upstairs, the roofs.
const P := -3.7
## The harbour floor (wading depth, on the piers' storey): anyone who goes in
## the water lands here, walled in, and climbs out by a ladder. No swimming,
## and no falling off the map with a bag (a fall-reset puts you by the van).
const WADE := -5.4
const U := 3.7
const R := 7.4
## The boardwalk's edges (the quay wall at z -30, the water at z -36).
const QUAY_S := -30.0
const QUAY_N := -36.0
## The piers: x from PIER_IN to PIER_OUT on each side, out to PIER_END.
const PIER_IN := 11.0
const PIER_OUT := 16.0
const PIER_END := -74.0
const RAMP_X := 14.75
## The yacht: 10 m beam, stern at z -37.5, bow at -69, moored with a 0.5 m gap.
const HALF_BEAM := 5.0
const HULL := 4.85
const STERN := -37.5
const BOW := -69.0
## The salon's aft wall (its door) and forward wall on the main deck.
const SALON_AFT := -46.0
const SALON_FWD := -60.0
## Where the hull's crew door is (z), on the side facing the moored pier.
const CREW_DOOR_Z := -44.8

const C_TEAK := Color(0.55, 0.4, 0.25)
const C_HULL := Color(0.9, 0.9, 0.88)
const C_SUPER := Color(0.86, 0.8, 0.68)  # the superstructure, cream
const C_NAVY := Color(0.1, 0.15, 0.3)
const C_WATER := Color(0.08, 0.22, 0.28)
const C_PONTOON := Color(0.45, 0.42, 0.38)
const C_FENCE := Color(0.5, 0.52, 0.55, 0.45)  # chain-link: see-through
const C_CLUB := Color(0.82, 0.78, 0.68)
const C_GLASS := Color(0.7, 0.9, 1.0, 0.35)
const C_SAIL := Color(0.92, 0.92, 0.86)
const C_CANVAS := Color(0.2, 0.3, 0.45)
const SAFE_VALUE := 5000
const TROPHY_VALUES: Array[int] = [1500, 2000, 2500]

var owner_npc: Node3D


func level_id() -> String:
	return "marina"


func display_name() -> String:
	return I18n.pack("Marina Yacht Club")  # translated where shown


func brief() -> Array[String]:
	return BRIEF


## No vault, cash drawers, trucks or dispatch board here.
func objective_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in super.objective_ids():
		if not id in ["vault_cracker", "drawer_thief", "dispatcher", "wrong_truck"]:
			ids.append(id)
	return ids


func ground() -> AABB:
	return AABB(Vector3(-46, -0.5, -80), Vector3(92, 0.5, 100))


## The harbour (everything north of the quay wall) and the dinghy slip's ramp
## down to the catwalk.
func ground_holes() -> Array[Rect2]:
	return [Rect2(-46, -80, 92, 50), Rect2(-45, -30, 4, 18)]


# --- Variants (#259) ------------------------------------------------------------------

## Which pier the yacht is tied to: 0 = west, 1 = east.
func moored() -> int:
	return choice("moored", 2)


## Which gangway is down: 0 = the passerelle from the quay to the stern, 1 = the
## side gangway from the pier up to the main deck. The other one is stowed.
func gangway() -> int:
	return choice("gangway", 2)


## Which cabin holds the safe: 0 = the owner's suite (forward, behind the
## lasers), 1 = the port aft cabin, 2 = the starboard aft cabin.
func safe_cabin() -> int:
	return choice("safe", 3)


## -1 = moored to the west pier, +1 = the east one.
func side() -> float:
	return -1.0 if moored() == 0 else 1.0


## The yacht's centreline (x, unmirrored).
func yacht_x() -> float:
	return side() * (PIER_IN - 0.5 - HALF_BEAM)


## A point on the yacht: `u` across from its centreline, unmirrored.
func _y(u: float, y: float, z: float) -> Vector3:
	return Vector3(yacht_x() + u, y, z)


## Hard: a guard in the boathouse, through the workshop and up round the loft.
func extra_guard_route() -> Array[Vector3]:
	return [Vector3(24, 0, -8.5), Vector3(38.5, 0, -9), Vector3(38.5, U, -19.5), Vector3(24, U, -24),
		Vector3(19.5, U, -19.5), Vector3(19.5, 0, -9)]


## The job (#227): the commodore's logbook upstairs in the clubhouse, the
## deck guard's yacht keys, the harbour charts in the boathouse loft, and the
## owner's tender at the far end of the piers. Three storeys.
func jobs() -> Array[Dictionary]:
	return [
		{"id": "logbook", "name": "The commodore's logbook", "where": "commodore's office", "kind": "item",
			"pos": _m(Vector3(-29, U + 0.25, -23)), "value": 0, "light": true},
		{"id": "yacht_keys", "name": "The yacht's keys", "where": "on the deck guard", "kind": "frisk",
			"pos": _m(_deck_route()[0]), "value": 0, "light": true, "guard": "GuardDeck"},
		{"id": "charts", "name": "The harbour charts", "where": "boathouse loft", "kind": "item",
			"pos": _m(Vector3(34, U + 0.25, -26)), "value": 0, "light": true},
		{"id": "tender", "name": "The owner's tender", "where": "end of the piers", "kind": "action",
			"pos": _m(Vector3(0, P, -75.5)), "value": 0, "light": true, "action": "Untie the owner's tender"},
	]


## The police assault (#226): the boat yard, the east end of the boardwalk and
## the foot of the slip.
func police_entries() -> Array[Vector3]:
	return [_m(Vector3(0, 0, -14)), _m(Vector3(30, 0, -33)), _m(Vector3(-43, P, -26))]


func build_target() -> void:
	_build_shore()
	_build_clubhouse()
	_next_building()
	_build_boathouse()
	_next_building()
	_build_harbour()
	_next_building()
	_build_yacht()
	_build_security()
	_build_loot()
	_build_people()


# --- Helpers --------------------------------------------------------------------------

## A wall along x at `z` from x1 to x2 (ascending) with door gaps: each [centre, width].
func _wall_xd(z: float, x1: float, x2: float, base: float, doors: Array = [], ceiling := true, color := C_WALL) -> void:
	var at := x1
	for d: Array in doors:
		_wall_seg(Vector3((at + d[0] - d[1] / 2.0) / 2.0, base, z), d[0] - d[1] / 2.0 - at, true, ceiling, color)
		at = d[0] + d[1] / 2.0
	_wall_seg(Vector3((at + x2) / 2.0, base, z), x2 - at, true, ceiling, color)


## A wall along z at `x` from z1 to z2 (ascending) with door gaps.
func _wall_zd(x: float, z1: float, z2: float, base: float, doors: Array = [], ceiling := true, color := C_WALL) -> void:
	var at := z1
	for d: Array in doors:
		_wall_seg(Vector3(x, base, (at + d[0] - d[1] / 2.0) / 2.0), d[0] - d[1] / 2.0 - at, false, ceiling, color)
		at = d[0] + d[1] / 2.0
	_wall_seg(Vector3(x, base, (at + z2) / 2.0), z2 - at, false, ceiling, color)


## One straight wall piece centred at `at` (y = its floor), `length` long.
func _wall_seg(at: Vector3, length: float, along_x: bool, ceiling: bool, color: Color) -> void:
	if length < 0.05:
		return
	var size := Vector3(length + WALL_T, WALL_H, WALL_T) if along_x else Vector3(WALL_T, WALL_H, length + WALL_T)
	var c := Vector3(at.x, at.y + WALL_H / 2.0, at.z)
	_box(_nav, "Wall", c, size, color)
	if ceiling:
		_note_wall(c, size)


## A railing along x at floor height `y`, from x1 to x2 (ascending), leaving `gaps` ([from, to] ascending) open.
func _rail_x(z: float, x1: float, x2: float, y: float, gaps: Array = []) -> void:
	var at := x1
	for g: Array in gaps:
		if g[0] - at > 0.05:
			_add_railing(Vector3(at, y, z), Vector3(g[0], y, z))
		at = g[1]
	if x2 - at > 0.05:
		_add_railing(Vector3(at, y, z), Vector3(x2, y, z))


## A railing along z at floor height `y`, from z1 to z2 (ascending), leaving `gaps` open.
func _rail_z(x: float, z1: float, z2: float, y: float, gaps: Array = []) -> void:
	var at := z1
	for g: Array in gaps:
		if g[0] - at > 0.05:
			_add_railing(Vector3(x, y, at), Vector3(x, y, g[0]))
		at = g[1]
	if z2 - at > 0.05:
		_add_railing(Vector3(x, y, at), Vector3(x, y, z2))


## A chain-link fence along x (outdoors, too tall to climb).
func _fence_x(z: float, x1: float, x2: float) -> void:
	_box(_nav, "Fence", Vector3((x1 + x2) / 2.0, 1.4, z), Vector3(x2 - x1, 2.8, 0.15), C_FENCE)


## A solid chest-high barrier (1.25 m: no jump clears it, unlike a 1.0 m rail;
## test_marina.gd jumps a player capsule at them)
## along x or z from floor point `from` to `to`, where a drop would skip a gate.
func _barrier(from: Vector3, to: Vector3) -> void:
	var along_x := absf(to.x - from.x) > absf(to.z - from.z)
	var c := (from + to) / 2.0
	var length := absf(to.x - from.x) if along_x else absf(to.z - from.z)
	var size := Vector3(length, 1.25, 0.2) if along_x else Vector3(0.2, 1.25, length)
	_box(_nav, "Barrier", Vector3(c.x, from.y + 0.625, c.z), size, C_WALL)


## Restricted (staff only) from storey k1 to k2 over x1..x2, z1..z2: a tall box
## that stops short of the storey above k2 (Storey.in_area).
func _restrict(x1: float, z1: float, x2: float, z2: float, k1: int, k2: int) -> void:
	var y1 := Storey.y(k1) - 1.0
	_add_restricted(AABB(Vector3(x1, y1, z1), Vector3(x2 - x1, Storey.y(k2) + 1.3 - y1, z2 - z1)))


## A camera at `pos` turned to look at `target` (both unmirrored).
func _cam(n: String, pos: Vector3, target: Vector3) -> void:
	var d := target - pos
	_add_camera(n, pos, atan2(-d.x, -d.z))


# --- The shore: the slip lane, the yard, the alley ------------------------------------

func _build_shore() -> void:
	# The property line on the street: the slip lane's gate, the clubhouse's
	# front, the yard fence and its gate, the boathouse; the alley is open.
	_fence_x(-4, -46, -44)
	_fence_x(-4, -42, -40)
	var slip := _add_scripted_obstacle(ChainedGate.new(), "slip_gate", "SlipGate", Vector3(-43, 1.4, -4),
		Vector3(1.9, 2.8, 0.15), Color(0.4, 0.42, 0.46))
	slip.set("lock_name", "slip gate")
	_fence_x(-4, -12, -2)
	_fence_x(-4, 2, 18)
	var gate := _add_scripted_obstacle(ChainedGate.new(), "marina_gate", "MarinaGate", Vector3(0, 1.4, -4),
		Vector3(3.9, 2.8, 0.15), Color(0.55, 0.55, 0.5))
	gate.set("lock_name", "yard gate")
	_visual_box(gate.get_node("Mesh"), Vector3(0, 0, 0.1), Vector3(0.5, 0.15, 0.06), Color(0.8, 0.75, 0.2))  # the chain
	# Boundary walls: west of the slip lane and east of the alley, to the quay.
	_wall_zd(-46, QUAY_S, -4, 0, [], false)
	_wall_zd(46, QUAY_S, -4, 0, [], false)

	# The dinghy slip: a ramp down from the lane to the catwalk under the
	# boardwalk. A wall across the lane at z -18 (the ramp passes under it).
	_add_stairs("SlipRamp", Vector3(-43, P, -20), Vector3(-43, 0, -12), 4.0)
	_slab("SlipFloor", AABB(Vector3(-45, P, QUAY_S), Vector3(4, 1, 10)))
	_floor(Vector3(-43, P + 0.01, -25), Vector3(4, 0.02, 10), Color(0.3, 0.32, 0.3), "concrete")
	for x in [-45.15, -40.85]:
		_box(_nav, "SlipSide", Vector3(x, (P - 0.5) / 2.0, -21), Vector3(0.3, -0.5 - P, 18), C_WALL)
	_box(_nav, "SlipWall", Vector3(-43, WALL_H / 2.0, -18), Vector3(6, WALL_H, 0.3), C_WALL)
	_box(_nav, "Dinghy", Vector3(-44.4, 0.35, -8), Vector3(1.0, 0.7, 2.6), Color(0.85, 0.5, 0.2))

	# The yard between the clubhouse and the boathouse: boats on cradles (cover),
	# a camera pole, the travel hoist.
	_floor(Vector3(3, 0.01, -17), Vector3(30, 0.02, 26), Color(0.33, 0.33, 0.32), "concrete")
	for b in [[Vector3(-6.3, 0, -14), 8.0], [Vector3(8.5, 0, -16), 7.0]]:
		var p: Vector3 = b[0]
		_box(_nav, "Cradle", p + Vector3(0, 0.6, 0), Vector3(2.2, 1.2, b[1]), C_STEEL)
		_box(_nav, "HullOnCradle", p + Vector3(0, 1.8, 0), Vector3(2.6, 1.2, b[1] + 0.6), C_HULL)
		_visual_box(self, p + Vector3(0, 5.0, 0), Vector3(0.15, 5.2, 0.15), C_STEEL)  # the mast
	_box(_nav, "CamPole", Vector3(4, 1.75, -6), Vector3(0.25, 3.5, 0.25), C_STEEL)
	for x in [12.5, 16.5]:
		_box(_nav, "HoistLeg", Vector3(x, 2.5, -24), Vector3(0.4, 5, 0.4), Color(0.2, 0.35, 0.6))
	_visual_box(self, Vector3(14.5, 5.2, -24), Vector3(4.4, 0.5, 0.5), Color(0.2, 0.35, 0.6))
	_add_prop("FuelCan", Vector3(-9, 0, -8), Vector3(0.4, 0.5, 0.3), Color(0.8, 0.15, 0.1), 0.0)
	_add_prop("BuoyStack", Vector3(14, 0, -8), Vector3(0.6, 0.9, 0.6), Color(0.95, 0.5, 0.15), PI / 2)

	# The alley: the kayak racks are a stair to the boathouse roof, a landing
	# halfway. Its north end is walled off from the quay.
	_add_stairs("RackStairs1", Vector3(43, 0, -8), Vector3(43, U, -15), 2.0)
	_slab("RackLanding1", AABB(Vector3(40.15, U, -17), Vector3(5.7, 1, 2)))
	_add_stairs("RackStairs2", Vector3(43, U, -17), Vector3(43, R, -24), 2.0)
	_slab("RackLanding2", AABB(Vector3(40, R, -27), Vector3(5.85, 1, 3)))
	_barrier(Vector3(40, R, -27), Vector3(45.85, R, -27))  # the quay's behind it: no jumping down
	_barrier(Vector3(45.85, R, -27), Vector3(45.85, R, -24))
	_rail_x(-24, 40, 45.85, R, [[42.0, 44.0]])
	_box(_nav, "AlleyWall", Vector3(43, 3.0, -28), Vector3(6, 6, 0.3), C_WALL)
	for i in 4:  # the kayaks the stairs are made of, racked beside them
		_box(_nav, "KayakRack", Vector3(45.1, 0.55 + 1.1 * i, -9 - i * 1.6), Vector3(1.2, 1.1, 1.4), Color(0.9, 0.75 - i * 0.1, 0.1))
	_box(_nav, "Dumpster", Vector3(45.0, 0.7, -5.4), Vector3(1.2, 1.4, 2.2), Color(0.2, 0.35, 0.25))


# --- The clubhouse ----------------------------------------------------------------------

func _build_clubhouse() -> void:
	_floor(Vector3(-26, 0.01, -9), Vector3(28, 0.02, 10), Color(0.55, 0.4, 0.3), "tile")  # the lounge
	_floor(Vector3(-26, 0.01, -20), Vector3(28, 0.02, 12), Color(0.2, 0.25, 0.4), "carpet")  # members' wing
	_floor(Vector3(-26, U + 0.01, -15), Vector3(28, 0.02, 22), Color(0.3, 0.2, 0.2), "carpet")
	_floor(Vector3(-26, 0.01, -28), Vector3(28, 0.02, 4), C_TEAK, "concrete")  # the members' terrace
	Storefront.add_entrance(self, Vector3(-26, 0, -4), Vector3.BACK, 3.0, "Marina Yacht Club")  # i18n-ignore (the Label3D translates it; extracted via display_name())

	# Ground floor: the front door, the terrace doors, the yard door (east) and
	# the members' door between the public lounge and the members' wing.
	_wall_xd(-4, -40, -12, 0, [[-26.0, 3.0]], true, C_CLUB)
	_wall_xd(-26, -40, -12, 0, [[-20.0, 2.0]], true, C_CLUB)
	_wall_zd(-40, -26, -4, 0, [], true, C_CLUB)
	_wall_zd(-12, -26, -4, 0, [[-23.0, 1.8]], true, C_CLUB)
	_wall_xd(-14, -40, -12, 0, [[-26.0, 2.0]])
	var members := _add_scripted_obstacle(KeycardDoor.new(), "members_door", "MembersDoor",
		Vector3(-26, 1.5, -14), Vector3(1.8, 3, 0.25), Color(0.35, 0.25, 0.15))
	members.lock_name = "members' door"
	# The lounge: the bar, its shelves, tables. The members' wing: lockers, the card table.
	_box(_nav, "Bar", Vector3(-36, 0.55, -9), Vector3(1, 1.1, 6), C_PROP)
	_box(_nav, "BarShelves", Vector3(-39.5, 1.1, -9), Vector3(0.5, 2.2, 6), C_PROP)
	for p in [Vector3(-30, 0, -10.5), Vector3(-18, 0, -8), Vector3(-15, 0, -11.5)]:
		_box(_nav, "LoungeTable", p + Vector3(0, 0.4, 0), Vector3(1.2, 0.8, 1.2), C_PROP)
	for x in [-33.0, -29.0]:
		_box(_nav, "Lockers", Vector3(x, 1.0, -25.5), Vector3(3, 2.0, 0.6), C_STEEL)
	_furnish(_box(_nav, "CardTable", Vector3(-32, 0.4, -19), Vector3(2, 0.8, 1.4), Color(0.1, 0.35, 0.2)), "kit_bank_desk")
	_add_prop("Umbrella", Vector3(-22, 0, -17), Vector3(0.3, 0.9, 0.3), Color(0.15, 0.2, 0.5), PI / 2)

	# The staff stairs (north-west): lane A up from the members' wing, lane B on to the roof.
	_add_stairs("ClubStairA", Vector3(-38.5, 0, -16), Vector3(-38.5, U, -22), 1.6)
	_add_stairs("ClubStairB", Vector3(-36.5, U, -22), Vector3(-36.5, R, -16), 1.6)
	_slab("ClubFloor1", AABB(Vector3(-40, U, -26), Vector3(28, 1, 22)), [AABB(Vector3(-39.3, U, -22), Vector3(1.6, 1, 6))])
	_rail_z(-37.7, -22, -16, U)
	_rail_x(-16, -39.3, -37.7, U)

	# Upstairs: the regatta room (south), the stairs, the commodore's office and
	# the harbourmaster's (north), a balcony over the terrace.
	_wall_xd(-4, -40, -12, U, [], true, C_CLUB)
	_wall_xd(-26, -40, -12, U, [[-16.0, 1.8]], true, C_CLUB)
	_wall_zd(-40, -26, -4, U, [], true, C_CLUB)
	_wall_zd(-12, -26, -4, U, [[-24.0, 1.8]], true, C_CLUB)
	_wall_xd(-14, -40, -12, U, [[-37.0, 1.8], [-29.0, 1.8], [-18.0, 1.8]])
	_wall_zd(-34, -26, -14, U, [[-24.5, 1.8]])
	_wall_zd(-24, -26, -14, U, [[-24.5, 1.8]])
	_furnish(_box(_nav, "CommodoreDesk", Vector3(-29, U + 0.5, -19.5), Vector3(2.4, 1, 1.2), C_PROP), "kit_bank_desk")
	_box(_nav, "ChartTable", Vector3(-18, U + 0.45, -20), Vector3(2.2, 0.9, 1.4), C_PROP)
	_add_prop("Globe", Vector3(-25.5, U, -16), Vector3(0.6, 1.0, 0.6), Color(0.3, 0.45, 0.6), 0.0)

	# The balcony and the east stairs: two flights from the yard to the balcony
	# and on to the roof terrace.
	_slab("Balcony", AABB(Vector3(-40, U, -29.5), Vector3(28, 1, 3.5)))
	_slab("EastLanding", AABB(Vector3(-12, U, -29.5), Vector3(3.6, 1, 9)))
	_rail_x(-29.5, -40, -8.4, U)
	_rail_z(-40, -29.5, -26, U)
	_rail_z(-8.4, -29.5, -20.5, U)
	_add_stairs("ClubStairE1", Vector3(-10.8, 0, -14.5), Vector3(-10.8, U, -20.5), 1.6)
	_add_stairs("ClubStairE2", Vector3(-9.2, U, -20.5), Vector3(-9.2, R, -14.5), 1.6)
	for z in [-22.0, -29.0]:  # posts under the landing
		_box(_nav, "Post", Vector3(-8.6, U / 2.0, z), Vector3(0.25, U - 0.2, 0.25), C_STEEL)

	# The roof terrace: the commodore's cocktail bar, loungers, a parapet round it.
	_slab("ClubRoof", AABB(Vector3(-40, R, -26), Vector3(28, 1, 22)), [AABB(Vector3(-37.3, R, -22), Vector3(1.6, 1, 6))])
	_slab("RoofLanding", AABB(Vector3(-12, R, -14.5), Vector3(3.6, 1, 3.5)))
	_floor(Vector3(-26, R + 0.01, -15), Vector3(28, 0.02, 22), C_TEAK, "concrete")
	_rail_z(-35.7, -22, -16, R)
	_rail_z(-37.3, -22, -16, R)
	_rail_x(-22, -37.3, -35.7, R)
	_rail_x(-14.5, -12, -10, R)
	_rail_z(-8.4, -14.5, -11, R)
	_rail_x(-11, -12, -8.4, R)
	_add_parapet(Vector3(-40, U, -4), Vector3(-12, U, -4))
	_add_parapet(Vector3(-40, U, -26), Vector3(-12, U, -26))
	_add_parapet(Vector3(-40, U, -26), Vector3(-40, U, -4))
	_add_parapet(Vector3(-12, U, -26), Vector3(-12, U, -14.5))
	_add_parapet(Vector3(-12, U, -11), Vector3(-12, U, -4))
	_box(_nav, "RoofBar", Vector3(-30, R + 0.55, -15), Vector3(1, 1.1, 5), C_PROP)
	for p in [Vector3(-30, R, -10), Vector3(-26, R, -10), Vector3(-22, R, -20)]:
		_box(_nav, "Lounger", p + Vector3(0, 0.25, 0), Vector3(0.8, 0.5, 2), C_SAIL)
	_box(_nav, "AirUnit", Vector3(-32, R + 0.7, -22), Vector3(2.4, 1.4, 1.6), C_STEEL)
	# The members' terrace under the balcony: tables and umbrellas.
	for x in [-36.0, -31.0]:
		_box(_nav, "TerraceTable", Vector3(x, 0.4, -28), Vector3(1.2, 0.8, 1.2), C_SAIL)


# --- The boathouse ----------------------------------------------------------------------

func _build_boathouse() -> void:
	_floor(Vector3(29, 0.01, -16), Vector3(22, 0.02, 24), Color(0.38, 0.38, 0.36), "concrete")
	_floor(Vector3(29, U + 0.01, -23), Vector3(22, 0.02, 10), C_TEAK, "concrete")
	# Double height over the workshop: the ground storey's walls carry no ceiling
	# (the loft and the roof are the only covers); the loft storey's do.
	_wall_xd(-4, 18, 40, 0, [], false)
	_wall_xd(-28, 18, 40, 0, [[29.0, 4.0]], false)
	_wall_zd(18, -28, -4, 0, [[-8.0, 1.8]], false)
	_wall_zd(40, -28, -4, 0, [], false)
	_wall_xd(-4, 18, 40, U)
	_wall_xd(-28, 18, 40, U)
	_wall_zd(18, -28, -4, U)
	_wall_zd(40, -28, -4, U)
	# The loft over the north half, two stairs up to it, a rail along its edge.
	_slab("Loft", AABB(Vector3(18, U, -28), Vector3(22, 1, 10)))
	_add_stairs("LoftStairW", Vector3(19.5, 0, -12), Vector3(19.5, U, -18), 1.6)
	_add_stairs("LoftStairE", Vector3(38.5, 0, -12), Vector3(38.5, U, -18), 1.6)
	_rail_x(-18, 20.3, 37.7, U)
	# The roof, with the skylight over the loft and a parapet (the kayak landing comes in from the east).
	_slab("BoatRoof", AABB(Vector3(18, R, -28), Vector3(22, 1, 24)), [AABB(Vector3(28, R, -24), Vector3(2, 1, 2))])
	_add_skylight("boat_skylight", "BoatSkylight", Vector3(29, U, -23), Vector2(2, 2))
	_add_parapet(Vector3(18, U, -4), Vector3(40, U, -4))
	_barrier(Vector3(18, R, -28), Vector3(40, R, -28))  # the quay and the yard below:
	_barrier(Vector3(18, R, -28), Vector3(18, R, -4))   # no dropping past the skylight
	_add_parapet(Vector3(40, U, -24), Vector3(40, U, -4))
	_add_parapet(Vector3(40, U, -28), Vector3(40, U, -27))
	# The workshop: two boats on trailers, a bench, a hoist chain.
	for x in [25.0, 33.0]:
		_box(_nav, "Trailer", Vector3(x, 0.4, -14), Vector3(2.0, 0.8, 7), C_STEEL)
		_box(_nav, "Speedboat", Vector3(x, 1.25, -14), Vector3(2.2, 0.9, 6.6), C_HULL if x < 30 else Color(0.75, 0.15, 0.15))
	_box(_nav, "Workbench", Vector3(29, 0.45, -4.6), Vector3(6, 0.9, 0.8), C_PROP)
	_visual_box(self, Vector3(29, 4.5, -14), Vector3(0.1, 2.6, 0.1), C_STEEL)
	# The loft: racks of sails, kayaks on the beams.
	for x in [22.0, 26.0, 32.0]:
		_box(_nav, "SailRack", Vector3(x, U + 0.9, -27.3), Vector3(2.6, 1.8, 0.9), C_SAIL)
	_box(_nav, "KayakPile", Vector3(23, U + 0.4, -21.5), Vector3(1.0, 0.8, 4.0), Color(0.9, 0.6, 0.1))
	_add_prop("Oars", Vector3(36.5, U, -21), Vector3(0.3, 1.6, 0.3), C_PROP, PI)


# --- The harbour: boardwalk, catwalk, piers, water --------------------------------------

func _build_harbour() -> void:
	# The boardwalk (street level) on stilts over the catwalk (the water's level).
	_slab("Boardwalk", AABB(Vector3(-46, 0, QUAY_N), Vector3(92, 1, QUAY_S - QUAY_N)))
	_floor(Vector3(0, 0.01, -33), Vector3(92, 0.02, 6), C_TEAK, "concrete")
	_slab("Catwalk", AABB(Vector3(-46, P, QUAY_N), Vector3(92, 1, QUAY_S - QUAY_N)))
	_floor(Vector3(0, P + 0.01, -33), Vector3(92, 0.02, 6), C_PONTOON, "concrete")
	# The quay wall under the street's edge (the slip comes through it).
	var qh := -0.5 - P
	_box(_nav, "QuayWall", Vector3(-45.5, P + qh / 2.0, -29.85), Vector3(1, qh, 0.3), C_WALL)
	_box(_nav, "QuayWall", Vector3(2.5, P + qh / 2.0, -29.85), Vector3(87, qh, 0.3), C_WALL)
	# Under the catwalk and the slip, down to the harbour floor: a crouched wader
	# can't crawl south under them off the map (review finding).
	var fh := P - 0.2 - WADE
	_box(_nav, "QuayFooting", Vector3(0, WADE + fh / 2.0, -29.85), Vector3(92, fh, 0.3), C_WALL)
	for x in [-40.0, -32.0, -24.0, -6.0, 6.0, 24.0, 32.0, 40.0]:  # the stilts
		_box(_nav, "Stilt", Vector3(x, (P + 0.0) / 2.0 - 0.1, -35.6), Vector3(0.4, -P - 0.2, 0.4), C_PROP)
	# Rails: the boardwalk's water edge (open at the pier ramps and a lowered
	# passerelle), the catwalk's (open at the piers), both ends.
	var gaps: Array = [[-PIER_OUT, -PIER_OUT + 2.5], [PIER_OUT - 2.5, PIER_OUT]]
	if gangway() == 0:
		gaps.append([yacht_x() - 0.8, yacht_x() + 0.8])
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_rail_x(QUAY_N, -46, 46, 0, gaps)
	_rail_x(QUAY_N, -46, 46, P, [[-30.7, -29.3], [-PIER_OUT, -PIER_IN], [PIER_IN, PIER_OUT], [29.3, 30.7]])
	for x in [-46.0, 46.0]:
		_rail_z(x, QUAY_N, QUAY_S, 0)
		_rail_z(x, QUAY_N, QUAY_S, P)

	# The piers and the cross pontoon at the far end (a loop round the yacht).
	for s in [-1.0, 1.0]:
		var x1 := minf(s * PIER_IN, s * PIER_OUT)
		_slab("Pier", AABB(Vector3(x1, P, PIER_END), Vector3(PIER_OUT - PIER_IN, 1, QUAY_N - PIER_END)))
		_floor(Vector3(s * (PIER_IN + PIER_OUT) / 2.0, P + 0.01, (PIER_END + QUAY_N) / 2.0),
			Vector3(PIER_OUT - PIER_IN, 0.02, QUAY_N - PIER_END), C_PONTOON, "concrete")
		# The ramp down from the boardwalk over the pier's outer half, a panel on its water side.
		_add_stairs("PierRamp", Vector3(s * RAMP_X, P, -42), Vector3(s * RAMP_X, 0, QUAY_N), 2.5)
		_box(_nav, "RampSide", Vector3(s * (PIER_OUT + 0.06), (P + 1.0) / 2.0, -39), Vector3(0.12, 1.0 - P, 6), C_STEEL)
		_rail_z(s * (PIER_OUT + 0.06), PIER_END - 3, -42, P)
		# The inner edge: open only at the yacht's crew door on the moored side.
		var door: Array = [[CREW_DOOR_Z - 0.8, CREW_DOOR_Z + 0.8]] if s == side() else []
		_rail_z(s * (PIER_IN + 0.06), PIER_END, QUAY_N, P, door)
		for z in [-46.0, -60.0]:  # mooring bollards
			_box(_nav, "Bollard", Vector3(s * 15.2, P + 0.3, z), Vector3(0.4, 0.6, 0.4), C_STEEL)
	_slab("CrossPontoon", AABB(Vector3(-PIER_OUT, P, PIER_END - 3), Vector3(2 * PIER_OUT, 1, 3)))
	_floor(Vector3(0, P + 0.01, PIER_END - 1.5), Vector3(2 * PIER_OUT, 0.02, 3), C_PONTOON, "concrete")
	_rail_x(PIER_END - 3, -PIER_OUT, PIER_OUT, P)
	_rail_x(PIER_END, -PIER_IN, PIER_IN, P, [[-8.7, -7.3], [7.3, 8.7]])
	# The owner's tender (the job), tied off the cross pontoon.
	_box(_nav, "Tender", Vector3(0, (WADE - 3.9) / 2.0, PIER_END - 5.1), Vector3(3.2, -3.9 - WADE, 1.4), C_HULL)
	_box(_nav, "Cleat", Vector3(0, P + 0.15, PIER_END - 2.6), Vector3(0.5, 0.3, 0.2), C_STEEL)

	# The water: wading depth over a walled harbour floor, with ladders up to the
	# catwalk (outside the piers) and the cross pontoon (the basin between them).
	_slab("HarbourFloor", AABB(Vector3(-46, WADE, -80), Vector3(92, 1, 50)))
	_floor(Vector3(0, WADE + 0.01, -55), Vector3(92, 0.02, 50), Color(0.3, 0.28, 0.22), "concrete")
	for x in [-46.15, 46.15]:
		_box(_nav, "SeaWall", Vector3(x, (WADE + 1.5) / 2.0, -55), Vector3(0.3, 1.5 - WADE, 50), C_WALL)
	_box(_nav, "Breakwater", Vector3(0, (WADE - 1.5) / 2.0, -80.15), Vector3(92.6, -1.5 - WADE, 0.3), C_WALL)
	for x in [-30.0, 30.0]:
		_add_stairs("Ladder", Vector3(x, WADE, -38.5), Vector3(x, P, QUAY_N), 1.2)
	for x in [-8.0, 8.0]:
		_add_stairs("Ladder", Vector3(x, WADE, PIER_END + 2.5), Vector3(x, P, PIER_END), 1.2)
	# Other boats in their berths, the breakwater beyond the map and its light.
	_visual_box(self, Vector3(0, -4.45, -75), Vector3(220, 0.1, 90), C_WATER)
	for b in [[Vector3(-19.5, 0, -46), C_HULL], [Vector3(-19.5, 0, -62), Color(0.15, 0.25, 0.5)],
			[Vector3(19.5, 0, -50), C_HULL], [Vector3(19.5, 0, -66), Color(0.6, 0.15, 0.15)],
			[Vector3(-37, 0, -46), C_HULL], [Vector3(37, 0, -46), C_HULL]]:
		var p: Vector3 = b[0]
		_box(_nav, "Berth", Vector3(p.x, (WADE - 3.3) / 2.0, p.z), Vector3(3, -3.3 - WADE, 9), b[1])
		_visual_box(self, Vector3(p.x, -2.9, p.z + 1), Vector3(2, 0.9, 3.5), C_SAIL)
	_visual_box(self, Vector3(-80, (WADE - 1.5) / 2.0, -80.15), Vector3(68, -1.5 - WADE, 0.3), C_WALL)
	_visual_box(self, Vector3(85, (WADE - 1.5) / 2.0, -80.15), Vector3(50, -1.5 - WADE, 0.3), C_WALL)
	_visual_box(self, Vector3(60.8, 1.5, -80.15), Vector3(1.6, 8, 1.6), C_SAIL)  # the light at the harbour mouth
	_visual_box(self, Vector3(60.8, 6.0, -80.15), Vector3(1.8, 1.0, 1.8), Color(0.85, 0.2, 0.15))


# --- The yacht ----------------------------------------------------------------------------

func _build_yacht() -> void:
	var xc := yacht_x()
	var s := side()
	var length := STERN - BOW
	# Lower deck (the water's level): the crew mess aft (the hull's crew door on
	# the moored side), a corridor between two aft cabins, a lobby, the owner's
	# suite forward behind a laser curtain.
	_slab("YachtLower", AABB(_y(-HALF_BEAM, P, BOW), Vector3(2 * HALF_BEAM, 1, length)))
	_floor(_y(0, P + 0.01, (STERN + BOW) / 2.0), Vector3(9.4, 0.02, 30), Color(0.35, 0.15, 0.2), "carpet")
	var crew_door: Array = [[CREW_DOOR_Z, 1.6]]
	_wall_zd(xc - HULL, -68, -38, P, crew_door if s < 0 else [], true, C_HULL)
	_wall_zd(xc + HULL, -68, -38, P, crew_door if s > 0 else [], true, C_HULL)
	_wall_xd(-38, xc - HULL, xc + HULL, P, [], true, C_HULL)
	_wall_xd(-68, xc - HULL, xc + HULL, P, [], true, C_HULL)
	_add_obstacle("office_door", "CrewDoor", _y(s * HULL, P + 1.5, CREW_DOOR_Z), Vector3(0.25, 3, 1.6), Color(0.3, 0.3, 0.35))
	var plank_x := minf(s * (PIER_IN + 0.1), s * (PIER_IN - 0.6))
	_slab("CrewPlank", AABB(Vector3(plank_x, P, CREW_DOOR_Z - 0.8), Vector3(0.7, 1, 1.6)))
	_wall_xd(-46, xc - HULL, xc + HULL, P, [[xc, 3.4]])
	_wall_zd(xc - 1.7, -53, -46, P, [[-48.0, 1.4]])
	_wall_zd(xc + 1.7, -53, -46, P, [[-48.0, 1.4]])
	_wall_xd(-53, xc - HULL, xc - 1.7, P)
	_wall_xd(-53, xc + 1.7, xc + HULL, P)
	_wall_xd(-58, xc - HULL, xc + HULL, P, [[xc - 0.6, 1.4]])
	_box(_nav, "MessTable", _y(2.6, P + 0.4, -41), Vector3(1.6, 0.8, 2.4), C_PROP)
	_box(_nav, "Galley", _y(-3.9, P + 0.5, -40.2), Vector3(1.4, 1.0, 3.6), C_STEEL)
	for u in [-3.2, 3.2]:  # the aft cabins' beds
		_box(_nav, "Bunk", _y(u, P + 0.3, -51.8), Vector3(2.6, 0.6, 2.0), C_SAIL)
	_box(_nav, "SuiteBed", _y(0, P + 0.3, -64), Vector3(3.2, 0.6, 2.4), Color(0.6, 0.15, 0.25))
	_add_prop("Vase", _y(3.8, P, -59), Vector3(0.4, 0.8, 0.4), Color(0.2, 0.5, 0.6), PI / 2)
	_add_laser_grid("SuiteLasers", AABB(_y(-4.7, P, -58), Vector3(9.4, 3, 1.4)))

	# Main deck: the aft deck (the passerelle comes aboard at the stern, the crew
	# stair goes down, a stair up to the sun deck), the salon, side decks, the foredeck.
	_slab("YachtMain", AABB(_y(-HALF_BEAM, 0, BOW), Vector3(2 * HALF_BEAM, 1, length)), [
		AABB(_y(-3.2, 0, -44), Vector3(1.6, 1, 5)), AABB(_y(0.5, 0, -56), Vector3(1.2, 1, 6))])
	_floor(_y(0, 0.01, (STERN + BOW) / 2.0), Vector3(10, 0.02, length), C_TEAK, "concrete")
	_add_stairs("CrewStair", _y(-2.4, P, -44), _y(-2.4, 0, -39), 1.6)
	_rail_z(xc - 3.2, -44, -39, 0)
	_rail_z(xc - 1.6, -44, -39, 0)
	_rail_x(-44, xc - 3.2, xc - 1.6, 0)
	_add_stairs("Companionway", _y(1.1, P, -50), _y(1.1, 0, -56), 1.2)
	_rail_z(xc + 0.5, -56, -50, 0)
	_rail_z(xc + 1.7, -56, -50, 0)
	_rail_x(-50, xc + 0.5, xc + 1.7, 0)
	_wall_zd(xc - 3, SALON_FWD, SALON_AFT, 0, [], true, C_SUPER)
	_wall_zd(xc + 3, SALON_FWD, SALON_AFT, 0, [], true, C_SUPER)
	_wall_xd(SALON_AFT, xc - 3, xc + 3, 0, [[xc, 2.0]], true, C_SUPER)
	_wall_xd(SALON_FWD, xc - 3, xc + 3, 0, [], true, C_SUPER)
	var salon := _add_scripted_obstacle(KeycardDoor.new(), "salon_door", "SalonDoor",
		_y(0, 1.5, SALON_AFT), Vector3(1.8, 3, 0.25), Color(0.55, 0.7, 0.8))
	salon.lock_name = "salon door"
	_box(_nav, "Sofa", _y(2.3, 0.4, -48), Vector3(1.1, 0.8, 2.4), Color(0.85, 0.82, 0.75))
	_box(_nav, "Sofa", _y(2.3, 0.4, -58.9), Vector3(1.1, 0.8, 1.6), Color(0.85, 0.82, 0.75))
	_box(_nav, "Sunpad", _y(0, 0.2, -66), Vector3(4, 0.4, 2), C_SAIL)
	_add_prop("Champagne", _y(-2.4, 0, -59), Vector3(0.6, 1.0, 0.5), Color(0.8, 0.75, 0.5), 0.0)  # i18n-ignore
	# The bulwark rails; open where a gangway is down.
	var side_gap: Array = [[-52.0, -50.0]] if gangway() == 1 else []
	_rail_z(xc - 4.94, BOW, STERN, 0, side_gap if s < 0 else [])
	_rail_z(xc + 4.94, BOW, STERN, 0, side_gap if s > 0 else [])
	_rail_x(STERN - 0.06, xc - HALF_BEAM, xc + HALF_BEAM, 0, [[xc - 0.8, xc + 0.8]] if gangway() == 0 else [])
	_rail_x(BOW, xc - HALF_BEAM, xc + HALF_BEAM, 0)
	if gangway() == 0:
		# The passerelle from the quay to the stern, rope rails each side.
		_slab("Passerelle", AABB(Vector3(xc - 0.8, 0, STERN - 0.1), Vector3(1.6, 1, 1.7)))
		_add_railing(Vector3(xc - 0.86, 0, QUAY_N), Vector3(xc - 0.86, 0, STERN))
		_add_railing(Vector3(xc + 0.86, 0, QUAY_N), Vector3(xc + 0.86, 0, STERN))
	else:
		# The side gangway: a stair on the pier up to a landing at the main deck.
		_add_stairs("SideGangway", Vector3(s * 11.8, P, -58), Vector3(s * 11.8, 0, -52), 1.6)
		_slab("GangwayLanding", AABB(Vector3(minf(s * 10.5, s * 12.6), 0, -52), Vector3(2.1, 1, 2)))
		_visual_box(self, _y(0, 1.2, -38.0), Vector3(1.6, 2.4, 0.1), C_STEEL)  # the passerelle, stowed upright

	# Sun deck (storey 1) over the salon: a stair up from the aft deck, the
	# bridge's stair inside the salon, a jacuzzi; the wheelhouse forward.
	_add_stairs("SunDeckStair", _y(2.3, 0, -39.5), _y(2.3, U, SALON_AFT), 1.4)
	_add_stairs("BridgeStair", _y(-2.2, 0, -51), _y(-2.2, U, -57), 1.4)
	_slab("SunDeck", AABB(_y(-3.3, U, SALON_FWD), Vector3(6.6, 1, SALON_AFT - SALON_FWD)), [AABB(_y(-2.9, U, -57), Vector3(1.4, 1, 5))])
	_floor(_y(0, U + 0.01, -53), Vector3(6.6, 0.02, 14), C_TEAK, "concrete")
	_rail_z(xc - 3.3, -52, SALON_AFT, U)
	_rail_z(xc + 3.3, -52, SALON_AFT, U)
	_rail_x(SALON_AFT, xc - 3.3, xc + 3.3, U, [[xc + 1.6, xc + 3.0]])
	_wall_zd(xc - 3, SALON_FWD, -52, U, [], true, C_SUPER)
	_wall_zd(xc + 3, SALON_FWD, -52, U, [], true, C_SUPER)
	_wall_xd(SALON_FWD, xc - 3, xc + 3, U, [], true, C_SUPER)
	_wall_xd(-52, xc - 3, xc + 3, U, [[xc + 0.8, 1.6]], true, C_SUPER)
	_rail_z(xc - 1.5, -57, -52, U)
	_box(_nav, "Jacuzzi", _y(0, U + 0.4, -48.5), Vector3(2.4, 0.8, 2.0), Color(0.3, 0.7, 0.8))
	_box(_nav, "Helm", _y(0, U + 0.5, -59.3), Vector3(2.4, 1.0, 0.6), C_STEEL)

	# The hull below the waterline and the bow (visual), the name board at the stern.
	_box(_nav, "Keel", _y(0, (WADE + P - 0.2) / 2.0, (STERN + BOW) / 2.0), Vector3(10, P - 0.2 - WADE, length), C_NAVY)
	_visual_box(self, _y(0, -2.0, BOW - 1.3), Vector3(7, 4.6, 2.6), C_HULL)
	_visual_box(self, _y(0, -1.5, BOW - 3.2), Vector3(3.4, 3.6, 1.4), C_HULL)
	_visual_box(self, _y(0, -1.2, STERN + 0.06), Vector3(4, 0.5, 0.05), Color(0.8, 0.65, 0.2))
	_visual_box(self, _y(0, 9.0, -56), Vector3(0.2, 3.0, 0.2), C_STEEL)  # the radar mast


# --- Security -----------------------------------------------------------------------------

func _build_security() -> void:
	# The harbourmaster's office (clubhouse, upstairs): the panel and the tapes.
	_add_obstacle("panel", "SecurityPanel", Vector3(-21, U + 1.3, -25.75), Vector3(1.4, 0.9, 0.2), Color(0.1, 0.55, 0.6))
	_add_tape_recorder(Vector3(-12.5, U + 0.6, -19), Vector3(0.6, 1.2, 1.0))
	_add_pay_phone(Vector3(-16, 1.3, -4.25), true)
	_add_hostage_area(AABB(Vector3(-32, -1, -13), Vector3(10, 4, 7)))
	# Casing: everything but the street and the clubhouse lounge.
	_restrict(-40, -26, -12, -14, 0, 0)
	_restrict(-40, -30, -12, -4, 1, 2)
	_restrict(-12, -30, -8.4, -11, 1, 2)
	_restrict(-46, -30, -12, -26, 0, 0)
	_restrict(-12, -30, 18, -4, 0, 0)
	_restrict(18, -30, 40, -4, 0, 2)
	_restrict(40, -30, 46, -4, 0, 2)
	_restrict(-46, -30, -40, -4, -1, 0)
	_restrict(-46, -80, 46, -30, -1, 1)
	_add_restricted(AABB(Vector3(-46, WADE - 0.5, -80), Vector3(92, 2.0, 50)))  # in the water
	for pos in [Vector3(-26, 3.0, -9), Vector3(-26, 3.0, -20), Vector3(-26, U + 3.0, -15), Vector3(4, 3.6, -6),
			Vector3(0, 3.0, -33), Vector3(29, 3.0, -16), _y(0, 3.0, -53), _y(0, P + 3.0, -50)]:
		_add_alarm_light(pos)
	_cam("CamLounge", Vector3(-12.6, 3.0, -4.6), Vector3(-30, 0, -12))
	_cam("CamMembers", Vector3(-39.4, 3.0, -14.6), Vector3(-20, 0, -24))
	_cam("CamYard", Vector3(4, 3.55, -6), Vector3(0, 0, -26))
	_cam("CamQuay", Vector3(18.4, 3.2, -28.4), Vector3(-10, 0, -33))
	_cam("CamYacht", _y(-2.5, 3.0, SALON_AFT + 0.4), _y(0, 0, -36))
	# Variant (#259, "guards"): a camera on the kayak racks, or one in the boathouse loft.
	if choice("guards", 2) == 0:
		_cam("CamAlley", Vector3(45.6, 3.0, -4.6), Vector3(43, 0, -18))
	else:
		_cam("CamLoft", Vector3(39.6, U + 3.0, -27.6), Vector3(24, U, -20))


# --- Loot ----------------------------------------------------------------------------------

## A trophy display case at floor point `p`: a base under alarmed glass, one light bag.
func _add_trophy_case(i: int, p: Vector3, value: int) -> void:
	_furnish(_box(_nav, "CaseBase%d" % i, p + Vector3(0, 0.175, 0), Vector3(1.4, 0.35, 0.8), C_PROP), "kit_display_base")
	var case := _add_scripted_obstacle(DisplayCaseScript.new(), "case:trophy%d" % i, "TrophyCase%d" % i,
		p + Vector3(0, 0.7, 0), Vector3(1.4, 0.7, 0.8), C_GLASS)
	case.locked_bags.append(_add_loot("Trophy%d" % i, p + Vector3(0, 0.6, 0), value, "jewelry", true, true))


## Where the safe stands in each cabin, and where you face it from (the yacht's u, z).
func _safe_spot() -> Array:
	match safe_cabin():
		1:
			return [_y(-4.2, P + 0.6, -49.5), Vector3(0.8, 1.2, 1.4)]
		2:
			return [_y(4.2, P + 0.6, -49.5), Vector3(0.8, 1.2, 1.4)]
		_:
			return [_y(0, P + 0.6, -67.3), Vector3(1.4, 1.2, 0.8)]


func _build_loot() -> void:
	# The owner's safe, in the seed's cabin: two bags of cash.
	var spot := _safe_spot()
	var safe := _add_scripted_obstacle(Safe.new(), "safe", "Safe", spot[0], spot[1], C_STEEL)
	safe.lock_name = "owner's safe"
	for i in 2:
		var off := Vector3(0, 0, 0.5 * (i * 2 - 1)) if safe_cabin() != 0 else Vector3(0.5 * (i * 2 - 1), 0, 0)
		safe.locked_bags.append(_add_loot("Safe%d" % i, spot[0] + off + Vector3(0, -0.2, 0), SAFE_VALUE, "safe", false, true))
	# The other cabins: the owner's watches and jewellery.
	if safe_cabin() != 1:
		_add_loot("Watches", _y(-3.0, P + 0.25, -46.8), 1500, "jewelry", true)
	if safe_cabin() != 2:
		_add_loot("Cufflinks", _y(3.0, P + 0.25, -46.8), 1500, "jewelry", true)
	if safe_cabin() != 0:
		_add_loot("Tiara", _y(-3.2, P + 0.25, -66.5), 2500, "jewelry", true)
	# The salon's painting; the regatta trophies upstairs in the clubhouse.
	_add_loot("Seascape", _y(2.4, 0.25, -53), 3000, "art", true)
	var turn := choice("guards", 2)
	for i in 3:
		_add_trophy_case(i, Vector3(-34 + i * 7, U, -8), TROPHY_VALUES[(i + turn) % TROPHY_VALUES.size()])
	_add_loot("PettyCash", Vector3(-31.5, U + 0.25, -24.5), 1000, "petty")
	_add_loot("LockerCash", Vector3(-36, 0.25, -24.5), 750, "petty")
	# The boathouse: two crated outboard engines (heavy).
	_add_loot("Outboard0", Vector3(22, 0.25, -24), 4000, "crate")
	_add_loot("Outboard1", Vector3(36, 0.25, -24), 4000, "crate")


# --- People ----------------------------------------------------------------------------------

## The deck guard (the frisk job's): the aft deck and round the side decks, or
## a post up on the sun deck (variant "deck").
func _deck_route() -> Array[Vector3]:
	if choice("deck", 2) == 0:
		return [_y(0, 0, -41), _y(4, 0, -47), _y(4, 0, -63), _y(-4, 0, -63), _y(-4, 0, -47)]
	return [_y(-2, U, -47.5), _y(-2, U, -50.8), _y(2, U, -50.8), _y(2, U, -47.5)]


func _build_people() -> void:
	# Guards: the clubhouse (both floors, up the staff stairs and down the east
	# ones), the quay and yard, the piers, the yacht's deck.
	_add_guard("GuardClub", [Vector3(-20, 0, -20), Vector3(-33, 0, -22), Vector3(-38.5, 0, -15.3),
		Vector3(-38.5, U, -23.5), Vector3(-30, U, -9), Vector3(-18, U, -22), Vector3(-10, U, -26),
		Vector3(-10.8, 0, -13.5)])
	if choice("guards", 2) == 0:
		_add_guard("GuardQuay", [Vector3(-34, 0, -33), Vector3(38, 0, -33), Vector3(10, 0, -26), Vector3(-6, 0, -24)])
		_add_guard("GuardPier", [Vector3(-38, P, -33), Vector3(12.5, P, -33), Vector3(13.5, P, -62),
			Vector3(0, P, -75.5), Vector3(-13.5, P, -62), Vector3(-12.5, P, -33)])
	else:
		_add_guard("GuardQuay", [Vector3(-25, 0, -28.5), Vector3(-8, 0, -33), Vector3(38, 0, -33), Vector3(12, 0, -27)])
		_add_guard("GuardPier", [Vector3(-13.5, P, -50), Vector3(-13.5, P, -75.5), Vector3(13.5, P, -75.5), Vector3(13.5, P, -50)])
	_add_guard("GuardDeck", _deck_route())
	# The club: a bartender, a member with a card (the guest's way through), a
	# guest, the harbourmaster upstairs; the yacht's steward on the foredeck.
	_add_civilian("Bartender", Vector3(-38, 0, -9), [Vector3(-38, 0, -11)] as Array[Vector3], Color(0.9, 0.9, 0.9), true)
	_add_civilian("Member", Vector3(-28, 0, -7), [Vector3(-22, 0, -10), Vector3(-27, 0, -12)] as Array[Vector3],
		Color(0.15, 0.2, 0.45), true)
	_add_civilian("Guest", Vector3(-20, 0, -6.5), [Vector3(-16, 0, -9.5)] as Array[Vector3], Color(0.6, 0.45, 0.3))
	_add_civilian("Harbourmaster", Vector3(-17, U, -18), [Vector3(-14, U, -23)] as Array[Vector3], Color(0.2, 0.25, 0.3), true)
	_add_civilian("Steward", _y(-2, 0, -63), [_y(2, 0, -63)] as Array[Vector3], Color(0.95, 0.95, 0.95), true)
	# The owner: a keyholder in the salon who opens the safe when escorted to it.
	owner_npc = TellerScript.new()
	owner_npc.name = "Owner"
	owner_npc.heist = heist
	owner_npc.interact_id = "owner"
	owner_npc.role_name = "owner"
	owner_npc.open_time = 15.0
	owner_npc.alarm_text = "The yacht's owner hit the panic button!"
	owner_npc.opens = obstacles["safe"]
	owner_npc.color = Color(0.95, 0.85, 0.6)
	owner_npc.position = _m(_y(-2.3, 0, -48))
	add_child(owner_npc)
	keyholder = owner_npc


# --- Ways in (#259) -------------------------------------------------------------------------

## From the corridor's south end on the lower deck to the safe.
func _to_safe(path: Array) -> void:
	path.append(_y(-0.6, P, -48))
	match safe_cabin():
		1:
			path.append(_y(-3.0, P, -48))
		2:
			path.append(_y(3.0, P, -48))
		_:
			path.append_array([_y(-0.6, P, -57.2), _y(-0.6, P, -59), _y(-3, P, -60.5), _y(-3, P, -66.2), _y(-0.5, P, -66.2)])


## From the boardwalk (`from`, y 0) aboard by whichever gangway is down, then
## down the crew stair or (`salon`) through the salon door and the companionway.
func _board(path: Array, from: Vector3, salon: bool) -> void:
	var s := side()
	path.append(from)
	if gangway() == 0:
		path.append_array([Vector3(yacht_x(), 0, -33), _y(0, 0, -36.5)])
	else:
		path.append_array([Vector3(s * RAMP_X, 0, -33), Vector3(s * RAMP_X, 0, QUAY_N), Vector3(s * RAMP_X, P, -42),
			Vector3(s * RAMP_X, P, -43), Vector3(s * 13.8, P, -59), Vector3(s * 11.8, P, -59), Vector3(s * 11.8, P, -58),
			Vector3(s * 11.8, 0, -52), Vector3(s * 11.8, 0, -51), _y(s * 4, 0, -51)])
	if salon:
		if gangway() == 1:
			path.append(_y(s * 4, 0, -45))
		path.append_array([_y(0, 0, -45), _y(0, 0, -47), _y(-0.5, 0, -50), _y(-0.5, 0, -57.5), _y(1.1, 0, -57.5),
			_y(1.1, 0, -56), _y(1.1, P, -50), _y(1.1, P, -49.3)])
	else:
		path.append(_y(0, 0, -38.5) if gangway() == 0 else _y(s * 4, 0, -38.5))
		path.append_array([_y(-2.4, 0, -38.5), _y(-2.4, 0, -39), _y(-2.4, P, -44), _y(-2.4, P, -44.6), _y(-0.6, P, -45.2)])
	_to_safe(path)


func approaches() -> Array[Dictionary]:
	var street := Vector3(0, 0, 3)
	var s := side()
	# Social: in by the front door as a member's guest, the members' door (a
	# cloned card), out on the terrace and aboard.
	var guest: Array = [street, Vector3(-26, 0, 0), Vector3(-26, 0, -6), Vector3(-26, 0, -13), Vector3(-26, 0, -15.5),
		Vector3(-20, 0, -24), Vector3(-20, 0, -25)]
	_board(guest, Vector3(-20, 0, -28), false)
	# Quiet: through the slip lane's gate, down the slip to the catwalk under the
	# boardwalk, along it and up the moored pier to the crew door.
	var pier: Array = [street, Vector3(-43, 0, 2), Vector3(-43, 0, -5), Vector3(-43, 0, -11.5), Vector3(-43, 0, -12),
		Vector3(-43, P, -20), Vector3(-43, P, -32.5), Vector3(s * 12.2, P, -32.5), Vector3(s * 12.2, P, CREW_DOOR_Z),
		_y(s * 3.9, P, CREW_DOOR_Z), _y(-0.6, P, -45.2)]
	_to_safe(pier)
	# Quiet: up the kayak racks to the boathouse roof, the skylight into the loft,
	# down through the workshop and out of the harbour doors.
	var loft: Array = [street, Vector3(43, 0, 2), Vector3(43, 0, -6), Vector3(43, 0, -8), Vector3(43, U, -15),
		Vector3(43, U, -17), Vector3(43, R, -24), Vector3(43, R, -25.5), Vector3(31, R, -25.5), Vector3(29, R, -24.6),
		[Vector3(29, R, -23), "drop"], [Vector3(29, U, -23), "drop"], Vector3(29, U, -20), Vector3(38.5, U, -19.2),
		Vector3(38.5, U, -18), Vector3(38.5, 0, -12), Vector3(38.5, 0, -8.5), Vector3(29, 0, -8.5), Vector3(29, 0, -27),
		Vector3(29, 0, -29.5)]
	_board(loft, Vector3(29, 0, -33), false)
	# Loud: force the yard gate, cross the yard and storm the salon.
	var loud: Array = [street, Vector3(0, 0, -2.5), Vector3(0, 0, -6), Vector3(0, 0, -29)]
	_board(loud, Vector3(0, 0, -31), true)
	return [
		{"id": "guest", "name": "Member's guest", "kind": "social", "gates": ["members_door"] as Array[String], "path": guest},
		{"id": "pier", "name": "Under the boardwalk", "kind": "quiet", "gates": ["slip_gate", "office_door"] as Array[String], "path": pier},
		{"id": "loft", "name": "Boathouse roof", "kind": "quiet", "gates": ["boat_skylight"] as Array[String], "path": loft},
		{"id": "storm", "name": "Storm the yacht", "kind": "loud", "gates": ["marina_gate", "salon_door"] as Array[String], "path": loud},
	]
