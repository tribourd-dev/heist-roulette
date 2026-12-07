class_name HSPopulation
extends Node
## The High Street Branch's guards and their rounds (#614; spec sections 1 and
## 4): ten on Normal with a crew of four, each round on the navmesh (#598), the
## rounds together covering every route's rooms (HSVaultRoutes): the hall, the
## staff side, the antechamber at the vault stair's head, the checkpoint at its
## foot (HSLayers', 2.2: the day-gate key on him), the offices upstairs, the
## security room, the deposit hall, the vault level, the yard and the roof.
## The staff and twelve customers stand at their posts (#615); eleven
## cameras, the security room's camera panel and tapes, and the operator (#616).
##
## Fewer players, fewer guards (as on the Grand Bank): with three, the roof
## stays home; with one or two, the yard and the office round too. Hard adds a
## second hall guard. Off duty is Guard.retire; Play again brings them back.
##
## Who (Normal, four players):
## | Where | Guard | Round |
## |---|---|---|
## | G, the hall | GuardHall | the hall's floor, the front of the counter, a look into loans |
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
## Not on any round, by design: the rooms behind the vault's layers (the gate
## hall, the vault, the box room: the vault level's guard keeps the lobby; he hears a drill under the vault, #830),
## the café next door (not the bank's: its kitchen, its walk-in
## freezer, and under the freezer's hatch the old wine cellar and the coal
## workings, #823), and the stairs (rounds cross them). A guard can still walk
## to any room (an alarm, a noise) but those under the hatch (a ladder: the
## cellar, the workings and the old mine under the vault, #830). Small crews get
## fewer guards and so thinner cover (a crew of two: one or two of a route's
## steps in guarded rooms, not three).
##
## Staff and customers (#615; every tier, every crew): the head teller (the
## tellers' gate, 2.1), the deposit clerk (the deposit desk, 2.2) and the
## branch manager (the vault door, 2.4) are HSLayers' keyholders; here a
## cashier on the line, the cash officer, the barista and the chef in the café.
## Twelve customers: five in the hall, two at loans, three in the café, one on
## the mezzanine, one downstairs at a deposit appointment. Customers and the
## café's staff leave by the front, or the café's door, when the alarm goes;
## the bank's staff stay.
##
## Cameras (#616): eleven, on the staff side (the tellers' line, the staff
## corridor, the cash office), the vault stair (its head in the antechamber,
## its foot at the checkpoint), the hall and its door, the yard, the mezzanine,
## the office corridor and the deposit hall. The security room upstairs has the
## camera panel (a laptop turns them off, as at the Branch Office) and the tape
## recorder. GuardSecurity is the operator: with him down, tied or held up, a
## camera still warns and records but nobody calls it in (cameras_watched, as on
## the Grand Bank). The plant room's breaker (3.7, #613) blacks them out for a
## minute with GBLever.blind_cameras.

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
	{"name": "GuardHall", "route": [Vector3(-18, 0, -2.5), Vector3(9, 0, -2.5), Vector3(16, 0, -6), Vector3(16, 0, -14), Vector3(7, 0, -15), Vector3(-2, 0, -11.5),
		Vector3(-16, 0, -11.5)]},  # #847: along the counter's front, round the grand stair's top by the pay phone
	{"name": "GuardStaff", "route": [Vector3(-18, 0, -15), Vector3(-10, 0, -20), Vector3(-18, 0, -28), Vector3(-10, 0, -28),
		Vector3(-2, 0, -28), Vector3(-2, 0, -20)]},
	{"name": "GuardAnte", "route": [Vector3(5.5, 0, -20), Vector3(3.5, 0, -20)], "stand": true},
	{"name": "GuardOffices", "crew": 3, "route": [Vector3(-19, ONE, -16), Vector3(-6, ONE, -16), Vector3(-6, ONE, -20), Vector3(-17, ONE, -20), Vector3(-17, ONE, -28), Vector3(-17, ONE, -20),
		Vector3(-7, ONE, -28), Vector3(-7, ONE, -20), Vector3(1, ONE, -20), Vector3(1, ONE, -25.5), Vector3(1, ONE, -20), Vector3(19.5, ONE, -20), Vector3(20, ONE, -26.6), Vector3(19.5, ONE, -20), Vector3(17, ONE, -20), Vector3(17, ONE, -9), Vector3(5, ONE, -2), Vector3(-19, ONE, -2)]},
	{"name": "GuardSecurity", "route": [Vector3(8, ONE, -28), Vector3(10, ONE, -28)], "stand": true},
	{"name": "GuardDeposit", "route": [Vector3(-15, B1, -10), Vector3(6, B1, -10), Vector3(6, B1, -20), Vector3(-15, B1, -20),
		Vector3(-14, B1, -28), Vector3(-15, B1, -20), Vector3(-2, B1, -20), Vector3(-2, B1, -28), Vector3(-2, B1, -20)]},
	{"name": "GuardVault", "route": [Vector3(4, B2, -36), Vector3(4, B2, -24), Vector3(13, B2, -33), Vector3(24, B1, -26),
		Vector3(13, B2, -33)]},
	{"name": "GuardYard", "crew": 3, "route": [Vector3(27, 0, -30), Vector3(26, 0, -36), Vector3(27, 0, -30), Vector3(27, 0, -17), Vector3(25, 0, -5), Vector3(27, 0, -17)]},
	{"name": "GuardRoof", "crew": 4, "route": [Vector3(-15, ROOF, -28), Vector3(5, ROOF, -28), Vector3(18, ROOF, -22), Vector3(19, ROOF, -30), Vector3(18, ROOF, -22),
		Vector3(10, ROOF, -2), Vector3(-15, ROOF, -2)]},  # south of the atrium's lantern (#618)
	{"name": "GuardHall2", "hard": true, "route": [Vector3(7, 0, -15), Vector3(-2, 0, -5), Vector3(-18, 0, -2.5), Vector3(9, 0, -2.5)]},
]

## Staff: {name, role, at, wander (unmirrored)}.
const STAFF := [
	{"name": "Teller2", "role": "cashier", "at": Vector3(-14, 0, -16), "wander": [Vector3(-6, 0, -16)]},
	{"name": "CashOfficer", "role": "cash officer", "at": Vector3(-2, 0, -30), "wander": [Vector3(-4, 0, -25)]},  # i18n-ignore (role names: _role_texts)
	{"name": "Barista", "role": "barista", "at": Vector3(-30.4, 0, -10.5), "wander": [Vector3(-30.4, 0, -12.6)]},  # behind the counter (#855)
	{"name": "Cook", "role": "chef", "at": Vector3(-29.5, 0, -19), "wander": [Vector3(-28.5, 0, -24)]},  # the cooking line, the back passage (#823)
]
## Customers: {name, at, wander}.
const CUSTOMERS := [
	{"name": "Customer1", "at": Vector3(-12, 0, -4), "wander": [Vector3(-4, 0, -8)]},
	{"name": "Customer2", "at": Vector3(0, 0, -6), "wander": [Vector3(4, 0, -9)]},
	{"name": "Customer3", "at": Vector3(-12, 0, -12.2), "wander": [Vector3(-9, 0, -12.2)]},  # queueing at the counter (#847)
	{"name": "Customer4", "at": Vector3(-18.5, 0, -12.4), "wander": [Vector3(-21, 0, -12.4)]},  # at the tellers' counter, past the grand stair (#618)
	{"name": "Customer5", "at": Vector3(-6, 0, -3), "wander": [Vector3(4, 0, -3)]},
	{"name": "Customer6", "at": Vector3(16, 0, -14), "wander": [Vector3(14, 0, -8)]},
	{"name": "Customer7", "at": Vector3(19, 0, -4), "wander": [Vector3(15, 0, -10)]},
	{"name": "Customer8", "at": Vector3(-28, 0, -6), "wander": [Vector3(-25, 0, -4)]},
	{"name": "Customer9", "at": Vector3(-25, 0, -9), "wander": [Vector3(-28.1, 0, -9.6)]},  # to the counter (#855)
	{"name": "Customer10", "at": Vector3(-30, 0, -3), "wander": [Vector3(-27, 0, -2)]},
	{"name": "Customer11", "at": Vector3(-10, ONE, -16), "wander": [Vector3(4, ONE, -16)]},
	{"name": "Customer12", "at": Vector3(-10, B1, -10), "wander": [Vector3(-2, B1, -14)]},
]
## Where people leave by when the alarm goes: the front door; the café's door
## for anyone in the café (HSWaysIn).
const EXIT := Vector3(-5.5, 0, 4)
const CAFE_EXIT := Vector3(-27, 0, 4)
const STAFF_COLOR := Color(0.25, 0.4, 0.32)
## Cameras: [name, where (unmirrored, on the wall near the ceiling), what it looks at].
const CAMERAS := [
	["CamTellers", Vector3(1.5, 3.0, -17.5), Vector3(-12, 0, -16)],
	["CamCorridor", Vector3(1.5, 3.0, -21.5), Vector3(-12, 0, -20)],
	["CamCashOffice", Vector3(1.5, 3.0, -22.5), Vector3(-4, 0, -32)],
	["CamVaultStair", Vector3(6.5, 3.0, -18.6), Vector3(6.5, -1.5, -26)],
	["CamHall", Vector3(11.5, 3.0, -0.5), Vector3(2, 0, -8)],
	["CamEntrance", Vector3(-21.5, 3.0, -0.5), Vector3(-10, 0, -8)],
	["CamYard", Vector3(31.5, 3.0, -14.5), Vector3(26, 0, -28)],
	["CamMezzanine", Vector3(11.5, ONE + 3.0, -17.5), Vector3(-10, ONE, -16)],
	["CamOffices", Vector3(5.5, ONE + 3.0, -21.5), Vector3(-12, ONE, -20)],
	["CamDeposit", Vector3(11.5, B1 + 2.78, -6.5), Vector3(-4, B1, -12)],  # the hall's south-east corner (#836)
	["CamCheckpoint", Vector3(2.5, B1 + 2.78, -33.5), Vector3(6.5, B1, -30)],
]
## The security room's camera panel and tape recorder (unmirrored centres).
const PANEL_AT := Vector3(5.5, ONE + 1.3, -33.75)  # beside HSLayers' security console (2.3, at x 8)
const TAPES_AT := Vector3(11.4, ONE + 0.6, -31)
## The guard at the console (GUARDS).
const OPERATOR := "GuardSecurity"
## Guards and staff on their rounds swing HSDoors' doors open within this of them (the Grand Bank's GBPopulation), every STEP_EVERY.
const DOOR_REACH := 1.6
const STEP_EVERY := 0.2

var lvl: Level
var heist: Node
## Guard name -> the fewest players he's on duty for.
var crew_min := {}
## The camera operator (OPERATOR).
var operator: Node3D
## HSDoors' doors (#847), swung open for the staff on their rounds.
var _doors: Array[Node3D] = []
var _t := 0.0


## Every peer, the same way: the guards for this tier.
## The hall's pay phone (#624), on its west wall by the café: a customer who
## sees too much runs for it (#186).
const PAY_PHONE := Vector3(-21.68, 1.3, -7.0)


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
	# The deposit clerk is HSLayers' (2.2: the deposit desk's keyholder); she goes by her job.
	for c in level.civilians:
		if str(c.name) == HSDepositDesk.CLERK:
			c.role_name = "deposit clerk"  # i18n-ignore (_role_texts)
	for cam: Array in CAMERAS:
		level._add_camera(cam[0], cam[1], yaw_to(cam[1], cam[2]))
	level._add_obstacle("panel", "SecurityPanel", PANEL_AT, Vector3(1.4, 0.9, 0.2), Color(0.1, 0.55, 0.6))
	level._add_tape_recorder(TAPES_AT, Vector3(0.6, 1.2, 1.0))
	level._add_pay_phone(PAY_PHONE, false)  # #624: every target has one (a civilian's call, the phone tap)
	for g in level.guards:
		if str(g.name) == OPERATOR:
			pop.operator = g
	for id: String in HSDoors.ids():
		if level.obstacles.has(id):
			pop._doors.append(level.obstacles[id])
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


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = STEP_EVERY
	staff_doors()


## Host: guards and staff on their rounds swing a door of HSDoors' open as they
## reach it; it swings shut behind them (GBDoor.open_for_staff). Tests call it.
func staff_doors() -> void:
	for d in _doors:
		if not is_instance_valid(d) or d.open:
			continue
		for n in _walkers():
			if Storey.near(n.global_position, d.global_position, DOOR_REACH):
				d.open_for_staff()
				break


func _walkers() -> Array:
	var out: Array = []
	for g in lvl.guards:
		if is_instance_valid(g) and not g.is_out() and not g.sleeping and not g.surrendered and not g.off_duty:
			out.append(g)
	for c in lvl.civilians:
		if is_instance_valid(c) and c.staff and not c.is_released() and not c.is_restrained() and not c.is_out() and not c.sleeping:
			out.append(c)
	return out


## Is anyone watching the cameras? The operator, unless he's down, tied, held
## up or off duty.
func cameras_watched() -> bool:
	return not is_instance_valid(operator) or not (operator.is_out() or operator.surrendered or operator.off_duty)


## The yaw that faces from `from` towards `to` (the guards' convention). Pure.
static func yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(-(to.x - from.x), -(to.z - from.z))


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
	return [tr("cashier"), tr("cash officer"), tr("deposit clerk"), tr("barista"), tr("chef"), tr("customer")]
