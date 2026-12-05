class_name HSPopulation
extends Node
## The High Street Branch's guards and their rounds (#614; spec sections 1 and
## 4): ten on Normal with a crew of four, each round on the navmesh (#598), the
## rounds together covering every route's rooms (HSVaultRoutes): the hall, the
## staff side, the antechamber at the vault stair's head, the checkpoint at its
## foot (HSLayers', 2.2: the day-gate key on him), the offices upstairs, the
## security room, the deposit hall, the vault level, the yard and the roof.
## The staff and twelve customers stand at their posts (#615); cameras (#616)
## join this node later.
##
## Fewer players, fewer guards (as on the Grand Bank): with three, the roof
## stays home; with one or two, the yard and the office round too. Hard adds a
## second hall guard. Off duty is Guard.retire; Play again brings them back.
##
## Who (Normal, four players):
## | Where | Guard | Round |
## |---|---|---|
## | G, the hall | GuardHall | the hall's floor, round the grand stair's foot, a look into loans |
## | G, the staff side | GuardStaff | tellers' line, staff corridor, lockers, break room, cash office |
## | G, the antechamber | GuardAnte | stands at the vault stair's head |
## | B1, the checkpoint | CheckpointGuard | HSLayers' (2.2): stands his post with the day-gate key |
## | 1, the offices | GuardOffices (crew 3) | mezzanine, the staff door, the office corridor, the records, the manager's office, the meeting room, the canteen, the lounge |
## | 1, security | GuardSecurity | stands at the console |
## | B1, deposits | GuardDeposit | the deposit hall, the service corridor, the archive, the counting room |
## | B2, the vault level | GuardVault | the vault lobby, up the staff stair to the boiler room |
## | G, outside | GuardYard (crew 3) | the yard, a look down the back lane, the alley |
## | roof | GuardRoof (crew 4) | the roof round the skylight, into the plant room |
##
## Not on any round, by design: the rooms behind the vault's layers (the coal
## store, the gate hall, the vault, the box room: the vault level's guard keeps
## the lobby), the café next door (not the bank's: its kitchen, storeroom and
## cellar, the coal tunnel's end), and the stairs (rounds cross them). A guard
## can still walk to any room but the tunnel and the coal store at its far end
## (an alarm, a noise): they're on the navmesh from a round. Small crews get
## fewer guards and so thinner cover (a crew of two: one or two of a route's
## steps in guarded rooms, not three).
##
## Staff and customers (#615; every tier, every crew): the head teller is the
## tellers' gate's keyholder (HSLayers, 2.1); a second teller on the line; the
## cash officer; the branch manager at his desk upstairs; the deposit clerk in
## the deposit hall; the barista and the cook in the café. Twelve customers:
## five in the hall, two at loans, three in the café, one on the mezzanine, one
## downstairs at a deposit appointment. Customers (and the café's staff) leave
## by the front, or the café's door, when the alarm goes; the bank's staff stay. The keyholders'
## walks past the checkpoint (the clerk, 2.2) and to the vault door (the
## manager, 2.4) are those stages': they turn STAFF's "keyholder" entries into
## a Teller (as HSLayers does for the head teller).

const B1 := -3.7
const B2 := -7.4
const ONE := 3.7
const ROOF := 7.4

## Guards: {name, route (unmirrored floor points), crew (on duty with at least
## that many players, 1 by default), hard (Hard only), stand (he keeps to a
## couple of metres at his post)}. The checkpoint guard is HSLayers' (2.2, with
## the day-gate key on him): LAYER_GUARDS counts him.
## The guards the vault's layers build themselves (HSLayers), on duty for every crew: [name, post].
const LAYER_GUARDS := [["CheckpointGuard", HSLayers.CHECKPOINT_GUARD]]
const GUARDS := [
	{"name": "GuardHall", "route": [Vector3(-18, 0, -3), Vector3(9, 0, -3), Vector3(16, 0, -6), Vector3(16, 0, -14), Vector3(7, 0, -15), Vector3(-2, 0, -5)]},
	{"name": "GuardStaff", "route": [Vector3(-18, 0, -15), Vector3(-10, 0, -20), Vector3(-18, 0, -28), Vector3(-10, 0, -28),
		Vector3(-2, 0, -28), Vector3(-2, 0, -20)]},
	{"name": "GuardAnte", "route": [Vector3(5.5, 0, -20), Vector3(3.5, 0, -20)], "stand": true},
	{"name": "GuardOffices", "crew": 3, "route": [Vector3(-19, ONE, -16), Vector3(-6, ONE, -16), Vector3(-6, ONE, -20), Vector3(-17, ONE, -20), Vector3(-17, ONE, -28), Vector3(-17, ONE, -20),
		Vector3(-7, ONE, -28), Vector3(-7, ONE, -20), Vector3(1, ONE, -20), Vector3(1, ONE, -28), Vector3(1, ONE, -20), Vector3(19.5, ONE, -20), Vector3(19.5, ONE, -28), Vector3(19.5, ONE, -20), Vector3(17, ONE, -20), Vector3(17, ONE, -9), Vector3(5, ONE, -2), Vector3(-19, ONE, -2)]},
	{"name": "GuardSecurity", "route": [Vector3(8, ONE, -28), Vector3(10, ONE, -28)], "stand": true},
	{"name": "GuardDeposit", "route": [Vector3(-15, B1, -10), Vector3(6, B1, -10), Vector3(6, B1, -20), Vector3(-15, B1, -20),
		Vector3(-14, B1, -28), Vector3(-15, B1, -20), Vector3(-2, B1, -20), Vector3(-2, B1, -28), Vector3(-2, B1, -20)]},
	{"name": "GuardVault", "route": [Vector3(4, B2, -36), Vector3(4, B2, -24), Vector3(13, B2, -33), Vector3(24, B1, -26),
		Vector3(13, B2, -33)]},
	{"name": "GuardYard", "crew": 3, "route": [Vector3(27, 0, -30), Vector3(26, 0, -36), Vector3(27, 0, -30), Vector3(27, 0, -17), Vector3(25, 0, -5), Vector3(27, 0, -17)]},
	{"name": "GuardRoof", "crew": 4, "route": [Vector3(-15, ROOF, -28), Vector3(5, ROOF, -28), Vector3(18, ROOF, -22), Vector3(19, ROOF, -30), Vector3(18, ROOF, -22),
		Vector3(10, ROOF, -6), Vector3(-15, ROOF, -6)]},
	{"name": "GuardHall2", "hard": true, "route": [Vector3(7, 0, -15), Vector3(-2, 0, -5), Vector3(-18, 0, -3), Vector3(9, 0, -3)]},
]

## Staff: {name, role, at, wander (unmirrored), keyholder (the gate a later
## stage makes them walk you through)}.
const STAFF := [
	{"name": "Teller2", "role": "cashier", "at": Vector3(-14, 0, -16), "wander": [Vector3(-6, 0, -16)]},
	{"name": "CashOfficer", "role": "cash officer", "at": Vector3(-2, 0, -30), "wander": [Vector3(-4, 0, -25)]},  # i18n-ignore (role names: _role_texts)
	{"name": "BranchManager", "role": "branch manager", "at": Vector3(-7, ONE, -31), "wander": [Vector3(-9, ONE, -25)], "keyholder": "vault door (2.4)"},  # i18n-ignore (role names: _role_texts)
	{"name": "DepositClerk", "role": "deposit clerk", "at": Vector3(8, B1, -6), "wander": [Vector3(0, B1, -6)], "keyholder": "checkpoint (2.2)"},  # i18n-ignore (role names: _role_texts)
	{"name": "Barista", "role": "barista", "at": Vector3(-26, 0, -12), "wander": [Vector3(-29, 0, -12)]},
	{"name": "Cook", "role": "chef", "at": Vector3(-27, 0, -20), "wander": [Vector3(-27, 0, -27)]},
]
## Customers: {name, at, wander}.
const CUSTOMERS := [
	{"name": "Customer1", "at": Vector3(-12, 0, -4), "wander": [Vector3(-4, 0, -8)]},
	{"name": "Customer2", "at": Vector3(0, 0, -6), "wander": [Vector3(6, 0, -9)]},
	{"name": "Customer3", "at": Vector3(-18, 0, -8), "wander": [Vector3(-13, 0, -7)]},
	{"name": "Customer4", "at": Vector3(-8, 0, -11), "wander": [Vector3(-14, 0, -11)]},
	{"name": "Customer5", "at": Vector3(-6, 0, -3), "wander": [Vector3(4, 0, -3)]},
	{"name": "Customer6", "at": Vector3(16, 0, -14), "wander": [Vector3(14, 0, -8)]},
	{"name": "Customer7", "at": Vector3(19, 0, -4), "wander": [Vector3(15, 0, -10)]},
	{"name": "Customer8", "at": Vector3(-28, 0, -6), "wander": [Vector3(-25, 0, -4)]},
	{"name": "Customer9", "at": Vector3(-25, 0, -9), "wander": [Vector3(-29, 0, -9)]},
	{"name": "Customer10", "at": Vector3(-30, 0, -3), "wander": [Vector3(-27, 0, -2)]},
	{"name": "Customer11", "at": Vector3(-10, ONE, -16), "wander": [Vector3(4, ONE, -16)]},
	{"name": "Customer12", "at": Vector3(-10, B1, -10), "wander": [Vector3(-2, B1, -14)]},
]
## Where people leave by when the alarm goes: the front door; the café's door
## for anyone in the café (HSWaysIn).
const EXIT := Vector3(-5.5, 0, 4)
const CAFE_EXIT := Vector3(-27, 0, 4)
const STAFF_COLOR := Color(0.25, 0.4, 0.32)

var lvl: Level
var heist: Node
## Guard name -> the fewest players he's on duty for.
var crew_min := {}


## Every peer, the same way: the guards for this tier.
static func build(level: Level) -> HSPopulation:
	var pop := HSPopulation.new()
	pop.name = "Population"
	pop.lvl = level
	pop.heist = level.heist
	var tier := Difficulty.of(level.heist)
	for g: Dictionary in GUARDS:
		if g.get("hard", false) and tier != "hard":
			continue
		var route: Array[Vector3] = []
		route.assign(g.route)
		level._add_guard(g.name, route)
		pop.crew_min[g.name] = int(g.get("crew", 1))
	for st: Dictionary in STAFF:
		pop._civilian(st, true)
	for c: Dictionary in CUSTOMERS:
		pop._civilian(c, false)
	level.add_child(pop, true)
	return pop


## One of the staff or a customer, at their post. In the alarm customers leave
## by the nearest door, and so do the café's staff (their own door); the bank's
## staff stay put (the staff side's doors open for players, not for them).
func _civilian(s: Dictionary, is_staff: bool) -> void:
	var wander: Array[Vector3] = []
	wander.assign(s.wander)
	var tint := Color(0.5, 0.42, 0.35).lerp(Color(0.35, 0.45, 0.55), float(hash(s.name) % 7) / 6.0)
	lvl._add_civilian(s.name, s.at, wander, STAFF_COLOR if is_staff else tint, is_staff)
	var c: Civilian = lvl.civilians[-1]
	c.role_name = str(s.get("role", "customer"))
	if not is_staff or exit_for(s.at) == CAFE_EXIT:
		c.exit_point = lvl._m(exit_for(s.at))
		c.evacuates = true


## The door someone at `at` (unmirrored) leaves by. Pure.
static func exit_for(at: Vector3) -> Vector3:
	var room := HSRooms.room_at(Storey.of(at.y), at.x, at.z)
	return CAFE_EXIT if room in ["CAF", "CAK"] else EXIT


func _ready() -> void:
	if heist != null and heist.has_signal("heist_started"):
		heist.heist_started.connect(on_started)


## Host, the heist starts: who's on duty for this crew.
func on_started() -> void:
	if not is_inside_tree() or not multiplayer.is_server():
		return
	apply_crew(heist.crew())


## Host: guards whose crew_min is above `crew` go home (back on Play again with a bigger crew).
func apply_crew(crew: int) -> void:
	for g in lvl.guards:
		if not is_instance_valid(g) or g.reserve:
			continue
		if int(crew_min.get(str(g.name), 1)) > crew:
			g.retire()
		elif g.off_duty:
			g.reset()


## How many guards are on duty for a tier and crew. Pure.
static func planned_guards(tier: String, crew: int) -> int:
	var n := LAYER_GUARDS.size()
	for g: Dictionary in GUARDS:
		if g.get("hard", false) and tier != "hard":
			continue
		if int(g.get("crew", 1)) <= crew:
			n += 1
	return n


## For the extractor: the role names the staff go by (Civilian.role_name).
func _role_texts() -> Array[String]:
	return [tr("cashier"), tr("cash officer"), tr("branch manager"), tr("deposit clerk"), tr("barista"), tr("chef"), tr("customer")]
