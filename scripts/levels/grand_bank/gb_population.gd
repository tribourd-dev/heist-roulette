class_name GBPopulation
extends Node
## The Grand Bank's people and their security (stage 3, #353; spec section 6,
## "Population and security"): the guards and their patrols across storeys, the
## staff and their keys, the customers, the cameras and their operator, the
## keyholders, crew-size scaling, closing time and the night guards.
##
## Who (Normal, four players; ROSTER below has every one):
## | District | Guards | Staff | Customers | Cameras |
## |---|---|---|---|---|
## | hall, portico | G1 hall, G2 front | head teller (a keyholder), teller | 4 | teller line, entrance |
## | west public | | barista, loan officer | 1 | ATM lobby, loans |
## | staff west | G3 the tea round (G <-> 1) | mail clerk | | mail door |
## | east ground | G4 desk, G5 bay (G <-> B1) | | | security lobby, bay, dock |
## | trading floor | (G3 passes) | trader | | trading floor |
## | security wing | G6 the operator, G7 wing | | | mezzanine north |
## | executive | G8 gallery and bridge | secretary, the president (Hard, some seeds), the branch manager (1, a keyholder) | | gallery |
## | lower ground | G9 deposit hall, G10 checkpoint | vault clerk, archivist | 1 | deposit hall, vault lobby |
## | vault, plant | G11 booth, G12 rover (B2 <-> B1) | plant engineer | | gate hall, rotunda |
## | lanes | G13: the alley, the back lane or the terraces, by seed | | | |
## 13 guards, 11 staff and 6 customers: 30, the budget (BUDGET). The spec's
## table has 12 staff; the cook stays home (a design call: 31 is over the
## budget). Hard adds a rotunda sentry and a second hall guard, takes the
## trader and a customer out, and on some seeds the president is in (32).
## Fewer players, fewer guards: three, G13 stays home; one or two, G5, G8 and
## G13 do (off duty: Guard.retire). Two night guards come on at closing time
## (BankClock's CLOSING), when the customers leave; they're on the roster but
## off duty until then, so the count of people *on duty* is what the budget caps.
##
## The rules that live here (host, a few times a second):
## - staff swing doors: a staff door (GBDoor) opens for staff and guards who
##   walk through it, and swings shut behind them: follow them through;
## - keys on people: the checkpoint guard (the day gate), the plant engineer
##   (a staff badge for the man-trap), the vault clerk (the cage), the
##   president (his vault key, and the signet stamp when it's the job): frisk
##   them (GrandBankLevel.frisked);
## - the booth guard held up keeps a hand on the man-trap's override;
## - the operator is the cameras' brain: with him out, a camera's warning never
##   becomes an alarm (cameras_watched);
## - the master clock wound: for a minute, guards who see a wall clock go and
##   look at it;
## - closing time: customers walk out, tellers take their drawers to the cash
##   office, the night guards arrive at the staff entrance.
## The keyholders (Teller) are the head teller (stage 2) and the branch manager:
## walk him to the day gate, or to the vault door on a combination night.

const B1 := -3.7
const B2 := -7.4
const ONE := 3.7
const TWO := 7.4
## The NPC budget on duty at once (spec section 6): Normal, Easy; Hard.
const BUDGET := 30
const BUDGET_HARD := 32
## Staff and guards this close to a staff door open it as they pass.
const DOOR_REACH := 1.6
## After the master clock is wound, guards notice clocks this long.
const CLOCK_SUSPICION_TIME := 60.0
const CLOCK_LOOK_RANGE := 9.0
const STEP_EVERY := 0.2
const STAFF_COLOR := Color(0.32, 0.36, 0.5)

## Where the people leave by: the front steps.
const EXIT := Vector3(0, 0, 3.2)
## The night guards come in by the staff entrance.
const STAFF_ENTRANCE := Vector3(25.5, 0, -15.5)

## Guards: {name, route (unmirrored floor points), role}. `crew`: on duty only
## with at least that many players; `hard`: Hard only; `night`: a night guard;
## `carries`: a key on him; `stand`: he mostly stands at his post.
const GUARDS := [
	{"name": "GuardHall", "route": [Vector3(-9, 0, -4), Vector3(9, 0, -4), Vector3(9, 0, -16.5), Vector3(-9, 0, -16.5)]},
	{"name": "GuardFront", "route": [Vector3(-6, 0, -2), Vector3(-14, 0, -7), Vector3(-6, 0, -2), Vector3(6, 0, -2), Vector3(20, 0, -6), Vector3(6, 0, -2)]},
	{"name": "GuardTea", "route": [Vector3(-22, 0, -42), Vector3(-14, 0, -40), Vector3(-9.5, 0, -33.5), Vector3(-22, ONE, -30),
		Vector3(-24, ONE, -12), Vector3(-22, ONE, -30), Vector3(-10.5, ONE, -33.5), Vector3(-14, 0, -38)]},
	{"name": "GuardDesk", "route": [Vector3(14, 0, -15), Vector3(24, 0, -15)], "stand": true},
	{"name": "GuardBay", "crew": 3, "route": [Vector3(19, 0, -31), Vector3(18, 0, -45), Vector3(14, 0, -42), Vector3(10.5, 0, -33),
		Vector3(14, B1, -40), Vector3(22, B1, -31), Vector3(14, B1, -40), Vector3(9.5, 0, -33), Vector3(14, 0, -30)]},
	{"name": "GuardOperator", "route": [Vector3(23.4, ONE, -22.4), Vector3(26.0, ONE, -22.4)], "stand": true},
	{"name": "GuardWing", "route": [Vector3(14, ONE, -44), Vector3(14, ONE, -18), Vector3(10, ONE, -10), Vector3(20, ONE, -4),
		Vector3(10, ONE, -10), Vector3(14, ONE, -18)]},
	{"name": "GuardExec", "crew": 3, "route": [Vector3(-10, TWO, -6), Vector3(-6, TWO, -2), Vector3(6, TWO, -2),
		Vector3(10, TWO, -6), Vector3(5, TWO, -11), Vector3(-5, TWO, -11)]},  # the gallery's drops cut its sides: the south loop and the bridge
	{"name": "GuardDeposit", "route": [Vector3(15, B1, -3), Vector3(15, B1, -21), Vector3(25, B1, -21), Vector3(25, B1, -13), Vector3(19, B1, -13)]},
	{"name": "CheckpointGuard", "route": [Vector3(1.5, B1, -37.5), Vector3(5.5, B1, -37.5)], "carries": "day_gate_key", "stand": true},
	{"name": "GuardBooth", "route": [Vector3(-6.5, B2, -35), Vector3(-4, B2, -35)], "stand": true},
	{"name": "GuardRover", "route": [Vector3(4, B2, -44), Vector3(20, B2, -44), Vector3(4, B2, -44), Vector3(-16, B2, -40),
		Vector3(-4, B2, -46), Vector3(4, B1, -44), Vector3(6, B1, -41.5), Vector3(-2, B1, -42), Vector3(4, B1, -46.5)]},  # up the vault stair to the vault lobby: inside the day gate, never through it (QA)
	{"name": "GuardLane", "crew": 4, "lane": true, "route": []},
	{"name": "GuardRotunda", "hard": true, "route": [Vector3(-4, B2, -28), Vector3(4, B2, -28)], "stand": true},
	{"name": "GuardHall2", "hard": true, "route": [Vector3(9, 0, -16.5), Vector3(-9, 0, -16.5), Vector3(-9, 0, -4), Vector3(9, 0, -4)]},
	# The night guards' rounds cross storeys (#429; stage 3 left them on the ground floor): A up the
	# grand stairs to the mezzanine and back down the other flight; B down Stair B to the lower ground.
	{"name": "NightGuardA", "night": true, "route": [Vector3(24, 0, -15), Vector3(9, 0, -4), Vector3(-9, 0, -4), Vector3(-6.8, 0, -13),
		Vector3(-6.8, ONE, -2), Vector3(6.8, ONE, -2), Vector3(6.8, 0, -13), Vector3(-9, 0, -16.5), Vector3(14, 0, -15)]},
	{"name": "NightGuardB", "night": true, "route": [Vector3(14, 0, -18), Vector3(14, 0, -28), Vector3(-8, 0, -28), Vector3(8, 0, -28),
		Vector3(10.5, 0, -33), Vector3(14, B1, -40), Vector3(22, B1, -31), Vector3(9.5, 0, -33), Vector3(14, 0, -40)]},
]
## G13's lane, by seed: the alley, the back lane, the terraces.
const LANES := [
	[Vector3(-31, 0, -6), Vector3(-31, 0, -40), Vector3(-31, 0, -14)],
	[Vector3(-20, 0, -51), Vector3(14, 0, -51), Vector3(-4, 0, -51)],
	[Vector3(-24, TWO, -8), Vector3(-24, TWO, -44), Vector3(-24, TWO, -20)],
]

## Staff (civilians): {name, role, at, wander, carries, hard_out}. The head
## teller and the branch manager are Tellers (keyholders), built apart.
const STAFF := [
	{"name": "Teller", "role": "teller", "at": Vector3(-4, 0, -22), "wander": [Vector3(-9, 0, -22), Vector3(2, 0, -22)]},
	{"name": "Barista", "role": "barista", "at": Vector3(-24, 0, -6), "wander": [Vector3(-20, 0, -4), Vector3(-25, 0, -9)]},
	{"name": "LoanOfficer", "role": "loan officer", "at": Vector3(-24, 0, -16), "wander": [Vector3(-24, 0, -21), Vector3(-18, 0, -14)]},  # i18n-ignore (role names: _role_texts)
	{"name": "MailClerk", "role": "mail clerk", "at": Vector3(-22, 0, -30), "wander": [Vector3(-18, 0, -33), Vector3(-26, 0, -27)]},  # i18n-ignore
	{"name": "Trader", "role": "trader", "at": Vector3(-24, ONE, -8), "wander": [Vector3(-16, ONE, -10), Vector3(-25, ONE, -18)], "hard_out": true},
	{"name": "Secretary", "role": "secretary", "at": Vector3(16, TWO, -6), "wander": [Vector3(18, TWO, -6.5), Vector3(14, TWO, -5.5)]},
	{"name": "VaultClerk", "role": "vault clerk", "at": Vector3(22, B1, -32), "wander": [Vector3(26, B1, -28), Vector3(20, B1, -36)], "carries": "clerk_key"},  # i18n-ignore
	{"name": "Archivist", "role": "archivist", "at": Vector3(-4, B1, -10), "wander": [Vector3(4, B1, -18), Vector3(-8, B1, -20)]},
	{"name": "PlantEngineer", "role": "plant engineer", "at": Vector3(20, B2, -44), "wander": [Vector3(20, B2, -30), Vector3(14, B2, -46)], "carries": "badge"},  # i18n-ignore
]
## The president (Hard, on seeds whose "president" choice is 1).
const PRESIDENT := {"name": "President", "role": "president", "at": Vector3(17, TWO, -12), "wander": [Vector3(18.5, TWO, -15), Vector3(14, TWO, -10)], "carries": "president_key"}
## Customers: {name, at, wander}. The last is out on Hard.
const CUSTOMERS := [
	{"name": "Customer1", "at": Vector3(-6, 0, -6), "wander": [Vector3(-3, 0, -17), Vector3(-8, 0, -12)]},
	{"name": "Customer2", "at": Vector3(5, 0, -5), "wander": [Vector3(7, 0, -17), Vector3(3, 0, -9)]},
	{"name": "Customer3", "at": Vector3(-3, 0, -3), "wander": [Vector3(3, 0, -3), Vector3(0, 0, -14)]},
	{"name": "Customer4", "at": Vector3(8, 0, -10), "wander": [Vector3(4, 0, -14), Vector3(10, 0, -3)]},
	# Mr Fennimore, a VIP dozing in the private banking lounge (vault routes #481:
	# roles/pvt_fennimore.gd keeps him asleep and offers his bowler hat). He was
	# Customer5, the ATM lobby's wanderer, so the budget stays the same.
	{"name": "MrFennimore", "at": Vector3(22, ONE, -3.5), "wander": [Vector3(24, ONE, -2), Vector3(18, ONE, -6)]},  # i18n-ignore (a node name)
	{"name": "Customer6", "at": Vector3(18, B1, -6), "wander": [Vector3(18, B1, -16), Vector3(15, B1, -4)], "hard_out": true},
]
## Cameras: [name, position, what it looks at] (unmirrored), 15: the spec's
## fifteen less the dock's, which the bay's covers, plus the archives' (stage 6,
## K42: the deposit appointment walked through them unwatched).
const CAMERAS := [
	["CamTellers", Vector3(-11.5, 3.0, -1.0), Vector3(0, 0, -18)],
	["CamEntrance", Vector3(11.5, 3.0, -0.5), Vector3(0, 0, -6)],
	["CamATM", Vector3(-15.5, 3.0, -11.5), Vector3(-14, 0, -1)],
	["CamLoans", Vector3(-27.5, 3.0, -23.5), Vector3(-22, 0, -14)],
	["CamMail", Vector3(-16.5, 3.0, -35.5), Vector3(-27, 0, -30)],
	["CamSecurity", Vector3(15.5, 3.0, -23.5), Vector3(20, 0, -15)],
	["CamBay", Vector3(27.5, 3.0, -28.5), Vector3(20, 0, -36)],
	["CamDock", Vector3(27.5, 3.0, -47.5), Vector3(20, 0, -42)],
	["CamTrading", Vector3(-12.5, ONE + 3.0, -0.5), Vector3(-22, ONE, -14)],
	["CamMezzanine", Vector3(11.5, ONE + 3.0, -23.5), Vector3(0, ONE, -22)],
	["CamGallery", Vector3(-11.5, TWO + 3.0, -23.5), Vector3(-10, TWO, -8)],
	["CamDeposit", Vector3(12.5, B1 + 3.0, -23.5), Vector3(18, B1, -14)],  # stage 6: on the staff grille, not the public hall (the appointment was the free way in)
	["CamVaultLobby", Vector3(7.5, B1 + 3.0, -47.5), Vector3(0, B1, -42)],
	["CamArchives", Vector3(6.5, B1 + 3.0, -23.5), Vector3(4, B1, -10)],  # stage 6 (K42): the archives' way through to the reading room
	["CamRotunda", Vector3(7.5, B2 + 3.0, -24.5), Vector3(0, B2, -30)],
]
## The cash office, where the tellers take their drawers at closing time.
const CASH_OFFICE := [Vector3(-4, 0, -28), Vector3(4, 0, -28)]

var lvl: GrandBankLevel
var heist: Node
## The guard at the monitors and the one in the control booth.
var operator: Node3D
var booth_guard: Node3D
var manager: Node3D
var president: Node3D
var night_guards: Array[Node3D] = []
## Guard name -> the fewest players he's on duty for (crew scaling).
var crew_min := {}
var _doors: Array[Node3D] = []
var _t := 0.0
var _closed := false
var _clock_left := 0.0
var _clock_seen := {}


# --- Building (every peer, the same way) ----------------------------------------------------

static func build(level: GrandBankLevel) -> GBPopulation:
	var pop := GBPopulation.new()
	pop.name = "Population"
	pop.lvl = level
	pop.heist = level.heist
	var tier := Difficulty.of(level.heist)
	for g: Dictionary in GUARDS:
		if g.get("hard", false) and tier != "hard":
			continue
		var route: Array[Vector3] = []
		for p: Vector3 in (LANES[level.choice("lane_guard", LANES.size())] if g.get("lane", false) else g.route):
			route.append(p)
		if level.choice("shift", 2) == 1 and not g.get("stand", false) and route.size() > 2:
			var rest := route.slice(1)
			rest.reverse()
			route = [route[0]] as Array[Vector3]
			route.append_array(rest)  # stage 6's `shift`: the same round from the same post, walked the other way (GBVariants)
		level._add_guard(g.name, route)
		var guard: Node3D = level.guards[-1]
		if g.has("carries"):
			guard.set_meta("carries", g.carries)
		if g.get("night", false):
			guard.reserve = true
			guard.retire()  # not on shift until closing time
			pop.night_guards.append(guard)
		pop.crew_min[g.name] = int(g.get("crew", 1))
		match g.name:
			"GuardOperator":
				pop.operator = guard
			"GuardBooth":
				pop.booth_guard = guard
	var staff: Array = STAFF.duplicate()
	if president_in(level, tier):
		staff.append(PRESIDENT)
	for s: Dictionary in staff:
		if s.get("hard_out", false) and tier == "hard":
			continue
		pop._civilian(s, true)
	for c: Dictionary in CUSTOMERS:
		if c.get("hard_out", false) and tier == "hard":
			continue
		if c.name == MAKES_ROOM and _room_for_president(level, tier):
			continue
		pop._civilian(c, false)
	for cam: Array in CAMERAS:
		level._add_camera(cam[0], cam[1], yaw_to(cam[1], cam[2]))
	pop._keyholders()
	level._add_pay_phone(Vector3(-15.75, 1.3, -4.0), false)
	level._add_obstacle("panel", "SecurityPanel", Vector3(24.8, ONE + 1.3, -23.75), Vector3(1.4, 0.9, 0.2), Color(0.1, 0.55, 0.6))
	level._add_tape_recorder(Vector3(22.9, ONE + 0.6, -23.55), Vector3(1.0, 1.2, 0.6))
	level._add_scripted_obstacle(FalseAlarmDesk.new(), "false_alarm_desk", "FalseAlarmDesk", Vector3(20, ONE + 0.5, -12.6), Vector3(1.6, 1.0, 0.8), Color(0.55, 0.2, 0.18))
	level._add_hostage_area(AABB(Vector3(-9, -1, -15), Vector3(5, 4, 3)))
	level.add_child(pop, true)
	return pop


## Is the president in tonight? Hard, on seeds whose "president" choice is 1:
## on Normal he'd make 31, one over the budget. Pure (given the level's seed).
static func president_in(level: Level, tier: String) -> bool:
	return tier == "hard" and level.choice("president", 2) == 1 or night_of(level) == "president_in"


## Tonight's bank night for `level`'s layout ("" for none): planned before the
## level builds (BankNights.plan), so the roster can make room for it.
static func night_of(level: Level) -> String:
	var h = level.heist
	var nights = h.get_nights() if h != null and h.has_method("get_nights") else null
	return nights.night_id() if nights != null else ""


## The customer who stays home so the president fits the budget on his night
## (on Hard his own seeds already leave room: the trader and a customer are out).
const MAKES_ROOM := "Customer6"


## Does a customer stay home to make room for the president? On his night,
## unless Hard's own roster already has him (and room for him).
static func _room_for_president(level: Level, tier: String) -> bool:
	return night_of(level) == "president_in" and not (tier == "hard" and level.choice("president", 2) == 1)


## The yaw that faces from `from` towards `to` (the guards' convention). Pure.
static func yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(-(to.x - from.x), -(to.z - from.z))


func _civilian(s: Dictionary, is_staff: bool) -> void:
	var wander: Array[Vector3] = []
	for p: Vector3 in s.wander:
		wander.append(p)
	lvl._add_civilian(s.name, s.at, wander, STAFF_COLOR if is_staff else Color(0.5, 0.42, 0.35).lerp(Color(0.35, 0.45, 0.55), float(hash(s.name) % 7) / 6.0), is_staff)
	var c: Civilian = lvl.civilians[-1]
	c.role_name = str(s.get("role", "customer"))
	if s.has("carries"):
		c.set_meta("carries", s.carries)
	if s.name == "President":  # i18n-ignore (a node name)
		president = c
	if not is_staff:
		c.exit_point = lvl._m(EXIT)
		c.evacuates = true
	elif s.at.y >= 0.0:
		c.exit_point = lvl._m(EXIT)  # staff above ground leave in the alarm too
		c.evacuates = true


## The branch manager: a keyholder in his office upstairs. Walk him to the day
## gate (two floors down), or on a combination night to the vault door.
func _keyholders() -> void:
	var t: Teller = load("res://scripts/gameplay/teller.gd").new()
	t.name = "BranchManager"
	t.heist = heist
	t.interact_id = "branch_manager"
	t.role_name = "branch manager"
	t.open_time = 6.0
	t.alarm_text = "The branch manager pressed the panic button under his desk!"
	t.color = Color(0.25, 0.25, 0.3)
	t.opens = lvl.obstacles["day_gate"]
	if lvl.vault_door != null and lvl.vault_door.lock == "dial":
		t.opens_also.append(lvl.vault_door)
		t.lock_text = "day gate or the vault door"  # i18n-ignore (_role_texts)
	t.position = lvl._m(Vector3(-6, ONE, -28))
	lvl.add_child(t, true)
	manager = t


# --- The host ----------------------------------------------------------------------------

func _ready() -> void:
	for id in ["teller_gate_w", "teller_gate_e", "staff_hall_sec", "staff_sdr_sec", "staff_mez_trd", "staff_mez_mgr",
			"staff_mez_brk", "staff_mez_eco"]:  # layer 1 only: the day gate never swings for staff (QA)
		if lvl.obstacles.has(id):
			_doors.append(lvl.obstacles[id])
	if heist != null and heist.has_signal("heist_started"):
		heist.heist_started.connect(on_started)
		heist.heist_event.connect(_on_event)


## Host, the heist starts: who's on duty for this crew, and the president's pockets.
func on_started() -> void:
	if not is_inside_tree() or not multiplayer.is_server():  # a level being swapped out
		return
	_closed = false
	_clock_left = 0.0
	_clock_seen.clear()
	_shift_t = 0.0
	_shift_state = 0
	for g in _on_break:  # Play again mid-break: their own rounds back
		if is_instance_valid(g):
			_set_route(g, _on_break[g])
	_on_break.clear()
	end_round()  # Play again mid-round: back at the monitors
	_round_t = 0.0
	shift_at = SHIFT_AT[lvl.choice("shift_change", SHIFT_AT.size())]
	apply_crew(heist.crew())
	if president != null:
		_pocket_signet()


## Host: guards whose crew_min is above `crew` go home (they come back on Play again).
func apply_crew(crew: int) -> void:
	for g in lvl.guards:
		if not is_instance_valid(g) or g.reserve:
			continue
		if int(crew_min.get(str(g.name), 1)) > crew:
			g.retire()
		elif g.off_duty:
			g.reset()  # a bigger crew than last time: back at his post


## People on duty right now (guards not off duty, civilians not gone, keyholders). Pure over the level.
func on_duty_count() -> int:
	var n := 0
	for g in lvl.guards:
		if is_instance_valid(g) and not g.off_duty:
			n += 1
	for c in lvl.civilians:
		if is_instance_valid(c) and not c.is_released():
			n += 1
	for t in [lvl.keyholder, manager]:
		if t != null:
			n += 1
	return n


## How many people the roster puts on duty for this layout, tier and crew,
## before closing time or after it (customers gone, night guards on). Pure
## (given the level's seed): the budget test runs it over seeds.
static func planned_count(level: Level, tier: String, crew: int, closed := false) -> int:
	var n := 2  # the head teller and the branch manager
	for g: Dictionary in GUARDS:
		if g.get("hard", false) and tier != "hard":
			continue
		if g.get("night", false):
			n += 1 if closed else 0
			continue
		if int(g.get("crew", 1)) <= crew:
			n += 1
	for s: Dictionary in STAFF:
		if not (s.get("hard_out", false) and tier == "hard"):
			n += 1
	if president_in(level, tier):
		n += 1
	if not closed:
		for c: Dictionary in CUSTOMERS:
			if not (c.get("hard_out", false) and tier == "hard") and not (c.name == MAKES_ROOM and _room_for_president(level, tier)):
				n += 1
	return n


## The budget for a tier.
static func budget(tier: String) -> int:
	return BUDGET_HARD if tier == "hard" else BUDGET


## Host: the signet stamp is in the president's pocket when it's the job: it
## drops at his feet when he's frisked.
func _pocket_signet() -> void:
	var job = heist.get_job() if heist.has_method("get_job") else null
	if job == null or job.current.get("id", "") != "signet_stamp" or job.bag == null:
		return
	job.bag.locked = true
	job.bag.global_position = Vector3(president.global_position.x, -40.0, president.global_position.z)


## Host (GrandBankLevel.frisked): `npc` was searched by `by`.
func frisked(npc: Node3D, by: int) -> void:
	if npc != president:
		return
	var job = heist.get_job() if heist.has_method("get_job") else null
	if job != null and job.current.get("id", "") == "signet_stamp" and job.bag != null and job.bag.locked:
		job.bag.locked = false
		job.bag.global_position = npc.global_position + Vector3(0.4, 0.25, 0.4)
		job.bag.home = job.bag.position
		heist.heist_event.emit("job_frisked", {"by": by, "guard": str(npc.name)})


## Is anyone watching the monitors? The operator, awake, not held up and not
## away on his round.
func cameras_watched() -> bool:
	return operator == null or not (operator.is_out() or operator.surrendered or on_round)


func _on_event(kind: String, _data: Dictionary) -> void:
	if not is_inside_tree() or not multiplayer.is_server():
		return
	if kind == "clock_wound":
		_clock_left = CLOCK_SUSPICION_TIME
		_clock_seen.clear()


func _physics_process(delta: float) -> void:
	if heist == null or not multiplayer.is_server() or not heist.is_active():
		return
	_t -= delta
	if _t > 0.0:
		return
	step(STEP_EVERY)
	_t = STEP_EVERY


## Host: one round of the rules (tests call it).
func step(dt: float) -> void:
	_shift_change(dt)
	_operator_round(dt)
	_staff_doors()
	if booth_guard != null and lvl.man_trap != null:
		lvl.man_trap.set_guard_override(booth_guard.surrendered and not booth_guard.off_duty)
	if _clock_left > 0.0:
		_clock_left -= dt
		_clock_looks()
	if not _closed and lvl.clock != null and lvl.clock.phase() != BankClock.Phase.OPEN:
		closing_time()


## The shift change (spec section 6): at minute 5 or 7 by seed, the desk guard
## and the checkpoint guard walk up to the guards' break room for SHIFT_TIME:
## the security lobby and the checkpoint stand empty, and two guards are on
## the stairs. Then they walk back to their posts.
const SHIFT_AT := [300.0, 420.0]
const SHIFT_TIME := 40.0
const SHIFT_GUARDS := ["GuardDesk", "CheckpointGuard"]
const BREAK_ROOM: Array[Vector3] = [Vector3(17.2, ONE, -46.5), Vector3(17.5, ONE, -42)]
## Host: seconds into this heist, when the shift changes, and who's on a break.
var shift_at := 300.0
var _shift_t := 0.0
var _shift_state := 0  # 0 before, 1 on the break, 2 back
var _on_break := {}  # guard -> his own waypoints


func _shift_change(dt: float) -> void:
	_shift_t += dt
	if _shift_state == 0 and _shift_t >= shift_at:
		_shift_state = 1
		for g in lvl.guards:
			if str(g.name) in SHIFT_GUARDS and not g.is_out() and not g.alerted:
				_on_break[g] = g.waypoints
				var pts: Array[Vector3] = []
				for p in BREAK_ROOM:
					pts.append(lvl._m(p))
				_set_route(g, pts)
		print("[population] shift change: %d guards to the break room" % _on_break.size())
	elif _shift_state == 1 and _shift_t >= shift_at + SHIFT_TIME:
		_shift_state = 2
		for g in _on_break:
			if is_instance_valid(g):
				_set_route(g, _on_break[g])
		_on_break.clear()
		print("[population] shift change over: back to their posts")


## The operator's round (spec section 6, #429): every ROUND_EVERY s he leaves
## the monitors and walks the security wing's corridor for ROUND_TIME s, then
## goes back. While he's away nobody watches the cameras (cameras_watched): a
## window a crew can time.
const ROUND_EVERY := 180.0
const ROUND_TIME := 35.0
const OPERATOR_ROUND: Array[Vector3] = [Vector3(14, ONE, -22.5), Vector3(14, ONE, -36), Vector3(14, ONE, -18)]
var _round_t := 0.0
var on_round := false
var _post: Array[Vector3] = []


func _operator_round(dt: float) -> void:
	if operator == null or not is_instance_valid(operator):
		return
	_round_t += dt
	if not on_round and _round_t >= ROUND_EVERY:
		_round_t = 0.0
		if operator.is_out() or operator.surrendered or operator.alerted or operator.off_duty:
			return
		on_round = true
		_post = operator.waypoints
		var pts: Array[Vector3] = []
		for p in OPERATOR_ROUND:
			pts.append(lvl._m(p))
		_set_route(operator, pts)
		print("[population] the operator leaves the monitors for his round")
	elif on_round and _round_t >= ROUND_TIME:
		end_round()


## Host: the operator back to his monitors (his round's over, or Play again).
func end_round() -> void:
	if not on_round:
		return
	on_round = false
	_round_t = 0.0
	if operator != null and is_instance_valid(operator) and not _post.is_empty():
		_set_route(operator, _post)
	print("[population] the operator's back at the monitors")


func _set_route(g: Node3D, pts: Array[Vector3]) -> void:
	g.set_sleeping(false)
	g.waypoints = pts
	g._wp = 0
	g._rail = PackedVector3Array()  # his rail is rebuilt from the new route
	g._rail_wp = PackedInt32Array()


## Staff and guards on their rounds swing a staff door open as they reach it.
func _staff_doors() -> void:
	for d in _doors:
		if d.open:
			continue
		for n in _walkers():
			if Storey.near(n.global_position, d.global_position, DOOR_REACH):
				d.open_for_staff()
				break


func _walkers() -> Array:
	var out: Array = []
	for g in lvl.guards:
		if is_instance_valid(g) and not g.is_out() and not g.sleeping and not g.surrendered:
			out.append(g)
	for c in lvl.civilians:
		if is_instance_valid(c) and c.staff and not c.is_released() and not c.is_restrained() and not c.is_out() and not c.sleeping:
			out.append(c)
	return out


## The master clock was wound: a guard who sees a wall clock goes to look at it ("is that the time?").
func _clock_looks() -> void:
	if lvl.clock == null:
		return
	for g in lvl.guards:
		if not is_instance_valid(g) or g.is_out() or g.alerted or g.sleeping or _clock_seen.has(g):
			continue
		for f: Label3D in lvl.clock.faces:
			if g.global_position.distance_to(f.global_position) <= CLOCK_LOOK_RANGE and g.sees(f.global_position):
				_clock_seen[g] = true
				g.investigate(Vector3(f.global_position.x, Storey.y(Storey.of(g.global_position.y)), f.global_position.z))
				print("[population] %s looked at a clock: is that the time?" % g.name)
				break


## Host: 5:00. Customers go home, the tellers take their drawers to the cash
## office, and the night guards come in by the staff entrance.
func closing_time() -> void:
	_closed = true
	var left := 0
	for c in lvl.civilians:
		if not is_instance_valid(c):
			continue
		if not c.staff:
			c.leave()
			left += 1
		elif c.role_name == "teller":
			var route: Array[Vector3] = []
			for p in CASH_OFFICE:
				route.append(lvl._m(p))
			c.send_to(route)
	var i := 0
	for g in night_guards:
		g.report_for_duty(lvl._m(STAFF_ENTRANCE) + Vector3(0, 0, -1.5 * i))
		i += 1
	print("[population] closing time: %d customers leaving, %d night guards on" % [left, night_guards.size()])


## Never called: the role names and lock words above, for the translation
## catalogue (tools/i18n/extract.py). They're stored untranslated and shown
## through tr() (Teller.hold_status, the takedown prompts).
func _role_texts() -> Array[String]:
	return [tr("teller"), tr("barista"), tr("loan officer"), tr("mail clerk"), tr("trader"), tr("secretary"),
		tr("vault clerk"), tr("archivist"), tr("plant engineer"), tr("president"), tr("customer"),
		tr("branch manager"), tr("day gate or the vault door")]
