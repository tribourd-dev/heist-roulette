class_name HSPopulation
extends Node
## The High Street Branch's guards and their rounds (#614; spec sections 1 and
## 4): ten on Normal with a crew of four, each round on the navmesh (#598), the
## rounds together covering every route's rooms (HSVaultRoutes): the hall, the
## staff side, the antechamber at the vault stair's head, the checkpoint at its
## foot (carrying the day-gate key for a frisk, 2.2), the offices upstairs, the
## security room, the deposit hall, the vault level, the yard and the roof.
## Staff, customers (#615) and cameras (#616) join this node later.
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
## | B1, the checkpoint | CheckpointGuard | stands at the vault stair's foot; the day-gate key |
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
## (an alarm, a noise): they're on the navmesh from a round. Small crews get fewer guards and so thinner cover
## (a crew of two: one or two of a route's steps in guarded rooms, not three).

const B1 := -3.7
const B2 := -7.4
const ONE := 3.7
const ROOF := 7.4

## Guards: {name, route (unmirrored floor points), crew (on duty with at least
## that many players, 1 by default), hard (Hard only), carries (a key on him),
## stand (he mostly stands at his post)}.
const GUARDS := [
	{"name": "GuardHall", "route": [Vector3(-18, 0, -3), Vector3(9, 0, -3), Vector3(16, 0, -6), Vector3(16, 0, -14), Vector3(7, 0, -15), Vector3(-2, 0, -5)]},
	{"name": "GuardStaff", "route": [Vector3(-18, 0, -15), Vector3(-10, 0, -20), Vector3(-18, 0, -28), Vector3(-10, 0, -28),
		Vector3(-2, 0, -28), Vector3(-2, 0, -20)]},
	{"name": "GuardAnte", "route": [Vector3(5.5, 0, -20), Vector3(3.5, 0, -20)], "stand": true},
	{"name": "CheckpointGuard", "route": [Vector3(4, B1, -27), Vector3(4, B1, -25)], "carries": "day_gate_key", "stand": true},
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
		var guard: Node3D = level.guards[-1]
		# The key on him only once the level can frisk him (2.2 adds frisked
		# and the day gate); before that, Frisk would take nothing, forever.
		if g.has("carries") and level.has_method("frisked"):
			guard.set_meta("carries", g.carries)
		pop.crew_min[g.name] = int(g.get("crew", 1))
	level.add_child(pop, true)
	return pop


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
	var n := 0
	for g: Dictionary in GUARDS:
		if g.get("hard", false) and tier != "hard":
			continue
		if int(g.get("crew", 1)) <= crew:
			n += 1
	return n
