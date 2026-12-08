class_name BankLevel
extends Level
## The Prosperous & Unassailable Bank (the small bank, formerly "First National Bank"): the first target (M2), with the M4 tool gates, expanded
## into the big-maps reference (#259): four storeys and seven ways in
## (approaches()).
##
## Bank x -15..15, z -22..0 (north is -z); the cafe next door x -27..-15; the
## alley x 15..21 and the back lane z -26..-22 are outdoors. Street and van south.
##
## Ground floor (storey 0), as it always was, plus the staff stairwell:
##   z=-26 . . . . . . . . . . . back lane . . . . . . . . . . . . . . +
##   z=-22 +-----------+---------------+--+--+------------------+--+  .
##         | cafe      #drill  office  |dn|up|  VAULT (loot)    |  |  a [shed:
##         | stockroom #wall  vent|    |  |  |hatch  [door]    |  |  l  steps
##   z=-12 +---door----+      [panel]  | antechamber  (light-well) D  l  down]
##         | cafe      |    duct|      |                      dock door e
##         | (public)  +--[closet]+door+--------------+ door +---+  y
##         |           |  main hall (atrium above; grand stair) | stairs
##   z=0   +--door-----+----------------------+ back door +----+  up (2 flights)
##                                   [green zone]  [VAN]
##
## Basement (storey -1), x -2..21, z -22..-10: the stairwell's foot, the
## safe-deposit annex under the vault (a grille), the hatch shaft up into the
## vault (a concrete plug to blow), a service corridor, and the boiler room under
## the alley with the utility steps down from the alley shed (chained).
##
## Executive floor (storey 1): a mezzanine (public) round the hall's atrium,
## reached by the grand stair; behind a staff door, a corridor with a
## light-well down to the antechamber, the records room, the security room
## (the tapes) and the manager's office (a safe). The staff stairwell links
## basement, ground, this floor and the roof.
##
## Roof (storey 2): the skylight (over the records room or the manager's
## office) and the stairwell's bulkhead (a keycard door), reached by the alley
## stairs: two flights with a landing.

const TellerScript := preload("res://scripts/gameplay/teller.gd")
const SafeScript := preload("res://scripts/gameplay/obstacles/safe.gd")
const ChainedGateScript := preload("res://scripts/gameplay/obstacles/chained_gate.gd")

## Floor heights: the basement, the executive floor and the roof.
const DOWN := -Storey.HEIGHT
const UP := Storey.HEIGHT
const TOP := 2.0 * Storey.HEIGHT

## Job brief shown at staging (#47). Never names a tool: mapping it is the crew's job.
const BRIEF: Array[String] = [
	"VAULT — thermal-locked door; what cuts it runs hot",
	"OFFICE — keyed lock",
	"CAMERAS — wired to the office panel",
	"STAFF — one teller at the counter",
	"UPSTAIRS — the tape room; the manager's safe (its dial talks, if it's quiet)",
	"BASEMENT — deposit boxes; a plug under the vault that wants a bang",
]

## The lobby's staff posts (#383; unmirrored). The concierge stands by the front
## door facing the queue for the counter (east), with the Founder's Statue
## behind him; the janitor mops the hall's west side, facing the statue's
## plinth from the north-west, more than 8 m from where people talk to the
## concierge or the teller (out of earshot). #843: neither may see the front
## doorway, the front wall's strip or the hall's east side up to the counter:
## every way in on foot comes through that door, and a post never looks away,
## so a post watching it made carrying a tool in always a witnessed act
## (test_bank.gd checks the sightlines).
const CONCIERGE_AT := Vector3(1.6, 0, -1.8)
const CONCIERGE_YAW := -PI / 2.0
const JANITOR_AT := Vector3(-9.0, 0, -5.0)
const JANITOR_YAW := -2.251
## Customer1's stroll (#848): up and down between the grand stair's foot (clear
## of its underside) and the east desk, away from the front door's strip.
const C1_AT := Vector3(7.3, 0, -2.3)
const C1_TO := Vector3(7.0, 0, -3.9)

const C_CARPET := Color(0.36, 0.22, 0.2)
const C_CONCRETE := Color(0.4, 0.4, 0.4)
const C_SCREEN := Color(0.35, 0.85, 1.0, 0.92)
const C_BOILER := Color(0.55, 0.22, 0.16)

## The staff stairwell's flights, lane centres (x) and ends (z): every peer
## builds them the same; approaches() walks them.
const STAIR_DOWN_X := -1.05
## The flight from the executive floor to the roof: wider, so guards fit
## between its walls (the bulkhead) on the way up.
const ROOF_FLIGHT_X := -1.95
const STAIR_UP_X := 2.05
const HATCH_X := 3.85

var teller: Node3D
## Where the roof skylight opens (unmirrored; its floor point upstairs): over
## the records room, or (a variant) over the manager's office.
var skylight_at := Vector3(-10.5, UP, -16)


## Every objective the bank makes possible (no cases, keycard cages or trucks;
## the manager's safe upstairs counts for the safecracker).
func objective_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in super.objective_ids():
		if not id in ["jewel_runner", "case_smasher", "card_shark", "dispatcher", "wrong_truck"]:
			ids.append(id)
	return ids


## Hard: a guard walking the front of the hall, right by the back door (clear
## of the grand stair along the front wall).
func extra_guard_route() -> Array[Vector3]:
	return [Vector3(-12, 0, -2.4), Vector3(12, 0, -2.4)]


func level_id() -> String:
	return "bank"


func display_name() -> String:
	return I18n.pack("The Prosperous & Unassailable Bank: Branch Office")  # translated where shown (stage 6: the quick job)


## The job (#227), one per storey where it can be: the deposit annex in the
## basement, behind the teller counter, the antechamber guard's belt, and the
## manager's office upstairs.
func jobs() -> Array[Dictionary]:
	return [
		{"id": "deposit_box", "name": "The marked deposit box", "where": "the basement deposit annex", "kind": "item",
			"pos": _m(Vector3(11, DOWN + 0.25, -20.5)), "value": 0, "light": true},
		{"id": "ledger", "name": "The manager's ledger", "where": "the manager's office, upstairs", "kind": "item",
			"pos": _m(Vector3(9, UP + 0.95, -19.2)), "value": 0, "light": true},
		{"id": "bonds", "name": "Bearer bonds", "where": "behind the teller counter", "kind": "item",
			"pos": _m(Vector3(1.5, 0.25, -7.6)), "value": 0, "light": true},
		{"id": "key_card", "name": "The vault key card", "where": "on the antechamber guard", "kind": "frisk",
			"pos": _m(Vector3(-0.5, 0, -12)), "value": 0, "light": true, "guard": "GuardVault"},
	]


## The police assault (#226): the fire exit behind the vault and the hall's side door.
func police_entries() -> Array[Vector3]:
	return [_m(Vector3(14, 0, -21)), _m(Vector3(14.2, 0, -5))]


func brief() -> Array[String]:
	return BRIEF


## Stair openings in the ground (unmirrored): the staff stairs down, the vault
## hatch, and the utility steps in the alley shed.
func ground_holes() -> Array[Rect2]:
	return [Rect2(-1.75, -19.8, 1.4, 5.2), Rect2(3.15, -19.5, 1.4, 5.2), Rect2(19.3, -20.0, 1.55, 6.0)]


func build_target() -> void:
	var holes := ground_holes()
	_floor_cut(Rect2(-15, -22, 30, 22), 0.0, holes, C_FLOOR, "tile")

	# Outer walls, with the back door in the south wall.
	_wall_x(0, -15, -1.2)
	_wall_x(0, 1.2, 15)
	# The security office's west wall: thin enough near the north end for the
	# drill (#259), from the cafe's stockroom next door.
	# North wall, with a fire exit behind the vault's east side (x 13.4..14.6) that
	# the police kick in during the assault (#226).
	_wall_x(-22, -15, 13.4)
	_wall_x(-22, 14.6, 15)
	_add_breach("FireExit", Vector3(14, WALL_H / 2, -22), Vector3(1.2, WALL_H, WALL_T))
	_wall_z(-15, -22, -21.15)
	_wall_z(-15, -18.85, 0)
	_add_drill_wall("cafe_wall", "CafeWall", Vector3(-15, 0, -20), false)
	# East wall: the loading-dock staff door into the antechamber (z -12.85..-11.15,
	# keycard), and a side door into the hall (z -5.6..-4.4), a breach.
	_wall_z(15, -22, -13.0)
	_wall_z(15, -11.0, -5.6)
	var dock := _add_scripted_obstacle(KeycardDoor.new(), "dock_door", "DockDoor", Vector3(15, 1.5, -12), Vector3(0.25, 3, 1.7), Color(0.5, 0.42, 0.3))
	dock.set("lock_name", "dock door")
	_wall_z(15, -4.4, 0)
	_add_breach("SideDoor", Vector3(15, WALL_H / 2, -5), Vector3(WALL_T, WALL_H, 1.2))
	# Hall | back rooms, with doorways to the office (x -9..-7) and antechamber (x 6..8),
	# and the vent's mouth from the janitor's closet (x -14.85..-13.75).
	_wall_x(-10, -13.6, -9)
	_add_lintel(Vector3(-14.3, 0, -10), true)
	# The janitor's closet in the hall's north-west corner (door x -14.6..-12.9:
	# 1.7 m, wide enough for a guard's navmesh agent to follow you in).
	_wall_z(-12.5, -10, -7.5)
	_wall_x(-7.5, -15, -14.75)
	_wall_x(-7.5, -12.75, -12.5)
	# The vent (#259): a crawl duct from the closet into the security office.
	_add_vent("Vent", Vector3(-14.3, 0, -10), Vector3(-14.3, 0, -14.6))
	_add_vent_grate("vent_hall", "VentHall", Vector3(-14.3, 0, -10), true)
	_add_vent_grate("vent_office", "VentOffice", Vector3(-14.3, 0, -14.6), true)
	_wall_x(-10, -7, 6)
	_wall_x(-10, 8, 15)
	# Office | antechamber.
	_wall_z(-2, -22, -10)
	# Vault room x 3..13, z -22..-14, door opening x 7..9.
	_wall_z(3, -22, -14)
	_wall_z(13, -22, -14)
	_wall_x(-14, 3, 7)
	_wall_x(-14, 9, 13)

	# Wall decor (#70): the bank's emblem behind the tellers, a clock, paintings.
	# Flat on the walls' room faces (walls are WALL_T thick, centred on their line).
	_decor("prop_bank_emblem", Vector3(0, 2.15, -9.82), Vector3(0.9, 0.9, 0.04))
	_decor("prop_wall_clock", Vector3(3.6, 2.35, -9.82), Vector3(0.45, 0.45, 0.04))
	_decor("prop_painting", Vector3(-6, 1.9, -0.18), Vector3(1.3, 0.85, 0.04))
	_decor("prop_painting", Vector3(12, 1.9, -0.18), Vector3(1.3, 0.85, 0.04))  # past the grand stair
	_decor("prop_painting", Vector3(-14.82, 1.9, -3.5), Vector3(0.04, 0.85, 1.3))
	_decor("prop_painting", Vector3(-2.18, 1.9, -16), Vector3(0.04, 0.85, 1.3))

	# Cover.
	_furnish(_box(_nav, "DeskW", Vector3(-7, 0.5, -5), Vector3(3, 1, 1), C_PROP), "kit_bank_desk")
	_furnish(_box(_nav, "DeskE", Vector3(7, 0.5, -5), Vector3(3, 1, 1), C_PROP), "kit_bank_desk")
	_furnish(_box(_nav, "Counter", Vector3(0, 0.6, -6.5), Vector3(6, 1.2, 0.8), C_PROP), "kit_bank_counter")
	_furnish(_box(_nav, "PillarW", Vector3(-10, WALL_H / 2, -6), Vector3(0.8, WALL_H, 0.8), C_WALL), "kit_pillar")
	_furnish(_box(_nav, "PillarE", Vector3(10, WALL_H / 2, -6), Vector3(0.8, WALL_H, 0.8), C_WALL), "kit_pillar")
	_furnish(_box(_nav, "OfficeDesk1", Vector3(-10, 0.5, -15), Vector3(2.5, 1, 1.2), C_PROP), "kit_bank_desk")
	_furnish(_box(_nav, "OfficeDesk2", Vector3(-6, 0.5, -17), Vector3(2.5, 1, 1.2), C_PROP), "kit_bank_desk")
	_furnish(_box(_nav, "Lockers", Vector3(-13, 1, -21.55), Vector3(3, 2, 0.6), C_STEEL), "kit_lockers")
	# Things to knock over (#229): off the guards' routes, where you might cut a corner.
	_furnish(_add_prop("BinHall", Vector3(4.5, 0, -4.6), Vector3(0.45, 0.8, 0.45), Color(0.25, 0.3, 0.28), PI / 2), "prop_bin")
	_furnish(_add_prop("PlantWest", Vector3(-10, 0, -4.7), Vector3(0.5, 1.1, 0.5), Color(0.2, 0.5, 0.25), 0.0), "prop_plant")
	_furnish(_add_prop("PlantEast", Vector3(10, 0, -4.7), Vector3(0.5, 1.1, 0.5), Color(0.2, 0.5, 0.25), 0.0), "prop_plant")
	_furnish(_add_prop("OfficeChair", Vector3(-5.5, 0, -13.5), Vector3(0.5, 0.9, 0.5), Color(0.15, 0.15, 0.18), PI / 2), "prop_office_chair")
	_furnish(_add_prop("BinVault", Vector3(6, 0, -10.8), Vector3(0.45, 0.8, 0.45), Color(0.25, 0.3, 0.28), -PI / 2), "prop_bin")
	# A crate in the nook between the staff flights: somewhere to duck.
	_furnish(_box(_nav, "Crate1", Vector3(0.5, 0.6, -21.2), Vector3(1.2, 1.2, 1.1), C_PROP), "crate")

	# Vault door (not part of the navmesh: guards never need to go in).
	var vault := _add_obstacle("vault", "VaultDoor", Vector3(8, 1.5, -14), Vector3(2.2, 3, 0.5), C_STEEL)
	var wheel := _visual_box(vault, Vector3(0, 0, 0.3), Vector3(0.7, 0.7, 0.1), Color(0.85, 0.7, 0.2))
	wheel.set_meta("dress_hides", true)  # the model has its own wheel (#271)

	# Locked office door in the hall -> office doorway (x -9..-7). Not part of the
	# navmesh, like the vault door. Opened by lockpicks (quiet) or force (loud).
	# It's set back in a recess (#384): the door stands 0.9 m into the office and
	# two wing walls jut 0.85 m into the hall, so whoever picks the lock stands
	# deep in the recess, out of the hall's long sightline (a guard turning onto
	# the hall at its east end saw a picker 17 m away). A guard on the hall patrol
	# sees in only from about 1.5 m either side of straight in front. The wings
	# stop 0.5 m short of that patrol (z -8.6), the guards' agent radius, and the
	# doorway stays 2 m wide so guards still walk through it. The door is turned
	# round so it swings into the office (its hinge at the east end), clear of the
	# wings.
	var office_door := _add_obstacle("office_door", "OfficeDoor", Vector3(-8, 1.5, -10.9), Vector3(1.8, 3, 0.25), Color(0.42, 0.3, 0.22))
	office_door.rotation.y = PI
	for wx in [-9.15, -6.85]:
		_box(_nav, "OfficeAlcove%s" % ("W" if wx < -8.0 else "E"), Vector3(wx, WALL_H / 2, -10.09), Vector3(WALL_T, WALL_H, 1.88), C_WALL)
	# Casing: the back rooms (office, vault, antechamber) and the executive
	# offices above them are staff only, and so are the janitor's closet (not
	# the mezzanine over it), the alley and the back lane, the basement and the roof.
	# The office door's recess (#384) is the hall's side of the door: public up to the door.
	_add_restricted(AABB(Vector3(-15, -1, -22), Vector3(6, 5, 12)))
	_add_restricted(AABB(Vector3(-9, -1, -22), Vector3(2, 5, 11.1)))
	_add_restricted(AABB(Vector3(-7, -1, -22), Vector3(22, 5, 12)))
	# (and their own box upstairs, so standing on the safe or a cabinet, or
	# half-way up the roof flight, still counts)
	_add_restricted(AABB(Vector3(-15, UP - 1, -22), Vector3(30, 5, 12)))
	_add_restricted(AABB(Vector3(-15, -1, -10), Vector3(2.5, 4, 2.5)))
	_add_restricted(AABB(Vector3(15, -1, -26), Vector3(6, 6, 26)))
	_add_restricted(AABB(Vector3(-15, -1, -26), Vector3(36, 6, 4)))
	_add_restricted(AABB(Vector3(-2, DOWN - 1, -22), Vector3(23, 3, 12)))
	_add_restricted(AABB(Vector3(-15, TOP - 1, -22), Vector3(33, 3, 22)))

	# Pay phone (#186) on the hall's east wall.
	_add_pay_phone(Vector3(14.75, 1.3, -5), false)

	# Security panel on the office's north wall (the cameras' power).
	_add_obstacle("panel", "SecurityPanel", Vector3(-8, 1.3, -21.75), Vector3(1.4, 0.9, 0.2), Color(0.1, 0.55, 0.6))

	# Alarm lights (dark until the alarm goes off).
	for pos in [Vector3(0, 3.3, -5), Vector3(8, 3.3, -12), Vector3(-8, 3.3, -16), Vector3(0, 3.0, 4),
			Vector3(0, UP + 3.3, -12), Vector3(8, DOWN + 3.0, -12)]:
		_add_alarm_light(pos)

	# Guards with patrol routes.
	# Variant (#81): two sets of patrol routes.
	if choice("guards", 2) == 0:
		_add_guard("GuardHall", [Vector3(-12, 0, -3), Vector3(12, 0, -3), Vector3(12, 0, -8.6), Vector3(-12, 0, -8.6)])
		_add_guard("GuardVault", [Vector3(-0.5, 0, -12), Vector3(14, 0, -12)])
		_add_guard("GuardOffice", [Vector3(-12.4, 0, -12), Vector3(-12.4, 0, -20.5), Vector3(-4, 0, -20.5), Vector3(-4, 0, -12)])
	else:
		_add_guard("GuardHall", [Vector3(12, 0, -8.6), Vector3(-12, 0, -8.6), Vector3(-12, 0, -3), Vector3(12, 0, -3)])
		_add_guard("GuardVault", [Vector3(14, 0, -12), Vector3(7, 0, -12), Vector3(7, 0, -8.6), Vector3(14, 0, -8.6)])
		_add_guard("GuardOffice", [Vector3(-4, 0, -20.5), Vector3(-12.4, 0, -20.5), Vector3(-12.4, 0, -12), Vector3(-4, 0, -12)])
	# Variant: the executive floor's guard walks the offices (he looks in on the
	# safe), or stands over the hall on the mezzanine, where casing crews linger.
	if choice("upper", 2) == 0:
		_add_guard("GuardUpper", [Vector3(-4.5, UP, -12.6), Vector3(7, UP, -12.6), Vector3(7, UP, -17.2),
			Vector3(12, UP, -17.2), Vector3(7, UP, -17.2), Vector3(7, UP, -12.6), Vector3(13.5, UP, -12.6)])
	else:
		_add_guard("GuardUpper", [Vector3(12, UP, -3), Vector3(12, UP, -9), Vector3(-12, UP, -9), Vector3(-12, UP, -3)])
	# Variant (#259): half the layouts post a guard on the alley and the back lane,
	# which makes the dock, the roof and the utility steps the hard ways in; some
	# of the rest put one in the basement instead (never both: the NPC budget).
	if choice("alley", 2) == 1:
		# He walks the back lane and comes up the alley only as far as the stairs,
		# so the street end is a timing gap, not a wall.
		_add_guard("GuardAlley", [Vector3(17.5, 0, -24), Vector3(-12, 0, -24), Vector3(17.5, 0, -24), Vector3(17.5, 0, -6)])
	elif choice("basement", 2) == 1:
		_add_guard("GuardBasement", [Vector3(0.5, DOWN, -12), Vector3(14, DOWN, -12), Vector3(14, DOWN, -20.8), Vector3(14, DOWN, -12)])

	# Security cameras (position, facing yaw).
	_add_camera("CamHall", Vector3(14.4, 3.0, -9.4), deg_to_rad(135))
	_add_camera("CamVault", Vector3(-1.4, 3.0, -13.4), deg_to_rad(-90))
	_add_camera("CamAlley", Vector3(20.6, 3.0, -12.6), deg_to_rad(90))
	# Upstairs, down the corridor from its east end; downstairs, down the service
	# corridor. Both have a blind spot right under them (the boiler room's way in).
	_add_camera("CamUpper", Vector3(14.6, UP + 3.0, -10.6), deg_to_rad(90))
	_add_camera("CamBasement", Vector3(14.6, DOWN + 3.0, -10.4), deg_to_rad(90))

	# The teller, behind the hall counter (#46).
	# Into the vault through its floor: the door swings open from inside, as
	# if the crew had cracked it (the HUD, the teller and the bags agree).
	if heist != null and heist.has_signal("heist_event"):
		heist.heist_event.connect(_on_heist_event)

	teller = TellerScript.new()
	teller.name = "Teller"
	teller.heist = heist
	teller.position = _m(Vector3(0, 0, -7.6))
	add_child(teller)
	keyholder = teller

	# Hostage area (#55): the corridor behind the counter.
	_add_hostage_area(AABB(Vector3(-5.5, -1, -9.6), Vector3(4.5, 4, 2.6)))

	# Customers in the hall (#54), and one who wandered up to the mezzanine
	# (before the second, so the phone carrier stays the hall's on layout 0).
	# Customer1 strolls to the east desk and back (#848), north-south, so
	# whichever way he walks or stops, the front door and the hall's west
	# (the way to the office door) sit outside his view; more than the chat
	# range from the concierge, so a chat doesn't turn him towards the door.
	_add_civilian("Customer1", C1_AT, [C1_TO], Color(0.55, 0.4, 0.3))
	# The lobby's staff (#383, talk to anyone): the concierge by the front door,
	# facing the counter's queue with the statue behind him, and the janitor
	# mopping the hall's west side, facing the statue. Each stays at a post.
	_add_post("Concierge", CONCIERGE_AT, CONCIERGE_YAW, Color(0.2, 0.22, 0.35))
	_add_post("Janitor", JANITOR_AT, JANITOR_YAW, Color(0.3, 0.42, 0.32))
	_add_civilian("Customer4", Vector3(12, UP, -3), [Vector3(12, UP, -9), Vector3(5, UP, -9)], Color(0.45, 0.3, 0.5))
	_add_civilian("Customer2", Vector3(5, 0, -8.5), [Vector3(9, 0, -8.0), Vector3(3.5, 0, -7.5)], Color(0.35, 0.45, 0.55))

	# Loot: the vault, plus two cash drawers on the office desks (the last two).
	var loot := [
		[Vector3(5.6, 0.25, -19.4), 2500], [Vector3(7, 0.25, -20.5), 5000], [Vector3(9, 0.25, -20.5), 7500],
		[Vector3(11, 0.25, -20.5), 5000], [Vector3(5.6, 0.25, -16.6), 2500], [Vector3(11, 0.25, -17), 2500],
		[Vector3(-10, 1.25, -15), 1000], [Vector3(-6, 1.25, -17), 1000],
	]
	# Variant (#81): where the vault's biggest bags sit.
	if choice("loot", 2) == 1:
		var values: Array[int] = [7500, 2500, 5000, 2500, 5000, 2500]
		for i in values.size():
			loot[i][1] = values[i]
	for i in loot.size():
		_add_loot("Loot%d" % i, loot[i][0], loot[i][1], "drawer" if i >= 6 else "vault")

	_build_stairwell()
	_build_basement()
	_build_upper()
	_build_roof()
	# Last, so the bank's own NPCs and loot keep their order (#259).
	_build_neighbours()
	# Tonight's bank night (bank_nights.gd): after everything it rearranges,
	# before the navmesh bakes.
	var nights = heist.get_nights() if heist != null and heist.has_method("get_nights") else null
	if nights != null:
		nights.build_into(self)
	# Its character (the Arch kit): portico, facade, hall, street. Visual, or solid
	# clear of every way in; after the walls, which it paints.
	BankArchitecture.build(self)
	# The two-person gold cart in the vault (#339).
	GoldCart.add_to(self)
	# "One More Thing": the Founder's Statue by the front door (last in `bags`).
	FounderStatue.add_to(self)
	_build_furniture()


## Light furniture (#414): loose physical things to shove, pick up and throw.
## Nobody collides with them, so they block no way in. Unmirrored, floor points.
func _build_furniture() -> void:
	# Cafe chairs: two by each cafe table.
	var i := 0
	for t: Vector3 in [Vector3(-17.5, 0, -4), Vector3(-17.5, 0, -8.5), Vector3(-20, 0, -8)]:
		for side: float in [-1.0, 1.0]:
			if i < 8:
				_add_furniture("CafeChair%d" % i, t + Vector3(side * 0.85, 0, 0), "chair", -side * PI / 2.0)
			i += 1
	_add_furniture("CafeChair6", Vector3(-17.5, 0, -2.9), "chair", PI)
	_add_furniture("CafeChair7", Vector3(-17.5, 0, -9.6), "chair", 0.0)
	# The office: a chair at each desk.
	_add_furniture("DeskChair1", Vector3(-10, 0, -13.9), "office_chair", PI)
	_add_furniture("DeskChair2", Vector3(-6, 0, -15.9), "office_chair", PI)
	# Queue posts across the east end of the hall.
	for k in 4:
		_add_furniture("QueueCone%d" % k, Vector3(9.0 + 1.2 * k, 0, -7.5), "cone")
	# Traffic cones by the loading dock.
	_add_furniture("DockCone1", Vector3(17.6, 0, -14.4), "cone")
	_add_furniture("DockCone2", Vector3(18.4, 0, -15.2), "cone")
	_add_furniture("DockCone3", Vector3(17.8, 0, -19.6), "cone")
	# Parcels left in the alley and the back lane.
	_add_furniture("Parcel1", Vector3(17.3, 0, -2.6), "parcel", 0.3)
	_add_furniture("Parcel2", Vector3(17.6, 0, -3.3), "parcel", -0.2)
	_add_furniture("Parcel3", Vector3(16.2, 0, -23.8), "parcel", 0.9)
	_add_furniture("Parcel4", Vector3(-4.0, 0, -24.4), "parcel", 0.1)


## A member of staff standing at a post (one wander point), facing `yaw`
## (unmirrored; the layout mirrors it). Its role is its name.
func _add_post(n: String, at: Vector3, yaw: float, color: Color) -> void:
	_add_civilian(n, at, [], color, true)
	var c: Civilian = civilians[-1]
	c.home_yaw = -yaw if mirrored else yaw
	c.rotation.y = c.home_yaw


## Host: the vault's floor plug was blown: the vault counts as open.
func _on_heist_event(kind: String, data: Dictionary) -> void:
	if kind == "plug_blown" and data.get("wall", "") == "vault_floor" and is_inside_tree() and multiplayer.is_server():
		heist.set("vault_open", true)


## A visual floor over `rect` (unmirrored x/z) at height `y`, cut round `holes`.
func _floor_cut(rect: Rect2, y: float, holes: Array[Rect2], color: Color, surface: String) -> void:
	for r in cut_rects(rect, holes):
		var c := r.get_center()
		_floor(Vector3(c.x, y + 0.01, c.y), Vector3(r.size.x, 0.02, r.size.y), color, surface)


## The staff stairwell in the antechamber's west bay (x -2..3, z -22..-14): side
## by side, a flight down to the basement and a flight up to the executive
## floor; upstairs, a third flight climbs to the roof's bulkhead. Plus the
## vault's hatch: a flight up from the basement through the vault floor.
func _build_stairwell() -> void:
	_add_stairs("StaffStairsDown", Vector3(STAIR_DOWN_X, DOWN, -19.8), Vector3(STAIR_DOWN_X, 0, -14.6), 1.4)
	_add_stairs("StaffStairsUp", Vector3(STAIR_UP_X, 0, -14.6), Vector3(STAIR_UP_X, UP, -19.8), 1.4)
	_add_stairs("StaffStairsRoof", Vector3(ROOF_FLIGHT_X, UP, -14.0), Vector3(ROOF_FLIGHT_X, TOP, -19.2), 1.8)
	# Round the stair hole on the ground, and beside the flight up.
	_add_railing(Vector3(-0.3, 0, -14.6), Vector3(-0.3, 0, -19.8))
	_add_railing(Vector3(-1.85, 0, -19.8), Vector3(-0.3, 0, -19.8))
	_add_railing(Vector3(1.3, 0, -16.0), Vector3(1.3, 0, -19.8))
	# The hatch: from the basement's service corridor up into the vault's
	# north-west corner, behind a concrete plug (the thermal charge). A railing keeps the vault's
	# bags out of it.
	_add_stairs("VaultHatchStairs", Vector3(HATCH_X, DOWN, -14.3), Vector3(HATCH_X, 0, -19.5), 1.4)
	_add_railing(Vector3(4.6, 0, -14.3), Vector3(4.6, 0, -19.5))


## The basement (storey -1). Its ceiling is the ground's underside: the walls
## don't register for one (ceiling false), so the stair holes stay open.
func _build_basement() -> void:
	var b := DOWN
	_slab("BasementFloor", AABB(Vector3(-2, b, -22), Vector3(17, 1, 12)))
	_slab("BoilerFloor", AABB(Vector3(15, b, -22), Vector3(6, 1, 8)))
	_floor_cut(Rect2(-2, -22, 17, 12), b, [], C_CONCRETE, "concrete")
	_floor_cut(Rect2(15, -22, 6, 8), b, [], C_CONCRETE, "concrete")
	# Outer walls.
	_wall_x(-22, -2, 21, false, b)
	_wall_z(-2, -22, -10, false, b)
	_wall_x(-10, -2, 15, false, b)
	_wall_z(15, -14, -10, false, b)
	_wall_x(-14, 15, 21, false, b)
	_wall_z(21, -22, -14, false, b)
	# The service corridor's north side (z -14): the stairwell's foot opens on
	# it; the hatch shaft (x 3..4.7) is plugged by the thin wall; the annex has
	# a grille (x 8.1..9.9). East of x 13 it opens into the boiler room.
	_wall_x(-14, -2, -0.5, false, b)
	_wall_z(3, -22, -14, false, b)
	_wall_z(4.7, -22, -14, false, b)
	# The plug: thermal charge only (ChargePlug), a fuse and a bang.
	_nav_block(Vector3(HATCH_X, b, -14), Vector2(1.4, WALL_T))
	_add_scripted_obstacle(ChargePlug.new(), "vault_floor", "VaultFloorPlug", Vector3(HATCH_X, b + WALL_H / 2.0, -14),
		Vector3(1.4, WALL_H, WALL_T), Color(0.55, 0.5, 0.46))
	_wall_x(-14, 4.7, 7.95, false, b)
	_wall_x(-14, 10.05, 13, false, b)
	_wall_z(13, -22, -14, false, b)
	_add_scripted_obstacle(ChainedGateScript.new(), "annex_gate", "AnnexGrille",
		Vector3(9, b + 1.5, -14), Vector3(1.8, 3, 0.2), Color(0.5, 0.52, 0.55))

	# The safe-deposit annex: walls of boxes, a viewing table, and the bags.
	_visual_box(self, Vector3(8.9, b + 1.4, -21.75), Vector3(8.0, 2.6, 0.2), C_STEEL)
	_visual_box(self, Vector3(12.75, b + 1.4, -18), Vector3(0.2, 2.6, 7.4), C_STEEL)
	_furnish(_box(_nav, "ViewingTable", Vector3(8.5, b + 0.45, -18), Vector3(2.4, 0.9, 1.0), C_PROP), "kit_bank_desk")
	var deposit: Array[int] = [2000, 1500, 1500]
	if choice("annex", 2) == 1:
		deposit = [1500, 1500, 2000]
	var spots: Array[Vector3] = [Vector3(6.2, b + 0.25, -21.0), Vector3(8.6, b + 0.25, -21.0), Vector3(11.8, b + 0.25, -16.0)]
	for i in spots.size():
		_add_loot("Deposit%d" % i, spots[i], deposit[i], "vault")

	# The boiler room: the boiler, its pipes, a crate.
	_box(_nav, "Boiler", Vector3(17, b + 1.25, -18.5), Vector3(2.4, 2.5, 2.4), C_BOILER)
	_visual_box(self, Vector3(8, b + 3.0, -10.4), Vector3(17, 0.25, 0.25), C_STEEL)  # pipes down the corridor
	_visual_box(self, Vector3(17, b + 3.0, -15), Vector3(0.25, 0.25, 6), C_STEEL)
	_furnish(_box(_nav, "Crate2", Vector3(16.6, b + 0.6, -15.0), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	_add_prop("MopBucket", Vector3(-1.5, b, -10.6), Vector3(0.45, 0.6, 0.45), Color(0.65, 0.6, 0.2), PI)
	# Work lights: no windows down here (always on, no shadows). Spots aimed
	# down, so they don't glow through the floors above (lights ignore walls).
	for p in [Vector3(0.5, b + 3.0, -18), Vector3(6, b + 3.0, -12), Vector3(8.5, b + 3.0, -18), Vector3(17, b + 3.0, -20.5)]:
		var light := SpotLight3D.new()
		light.name = "WorkLight"
		light.position = _m(p)
		light.rotation.x = -PI / 2.0
		light.light_color = Color(1, 0.9, 0.75)
		light.spot_range = 6.0
		light.spot_angle = 70.0
		light.light_energy = 1.6
		light.shadow_enabled = false
		add_child(light, true)


## The executive floor (storey 1): the mezzanine round the atrium (public), and
## behind the staff door the offices over the back rooms.
func _build_upper() -> void:
	var u := UP
	var atrium := AABB(Vector3(-9, u, -8), Vector3(18, 1, 8))
	var lightwell := AABB(Vector3(10.2, u, -11.8), Vector3(1.6, 1, 1.6))
	var stair_up := AABB(Vector3(1.35, u, -19.8), Vector3(1.4, 1, 5.2))
	_slab("UpperFloor", AABB(Vector3(-15, u, -22), Vector3(30, 1, 22)), [atrium, lightwell, stair_up])
	var holes: Array[Rect2] = []
	for h in [atrium, lightwell, stair_up]:
		holes.append(Rect2(h.position.x, h.position.z, h.size.x, h.size.z))
	_floor_cut(Rect2(-15, -10, 30, 10), u, holes, C_CARPET, "carpet")
	_floor_cut(Rect2(-15, -22, 30, 12), u, holes, C_FLOOR, "tile")
	# Over the front door, where the atrium meets the front wall.
	_box(_nav, "AtriumBeam", Vector3(0, WALL_H + 0.1, 0), Vector3(18.3, 0.2, WALL_T), C_WALL)

	# The grand stair: up the hall's front wall from beside the door to the
	# mezzanine's east wing (a hiding spot under its top end).
	_add_stairs("GrandStairs", Vector3(3.0, 0, -0.95), Vector3(9.0, u, -0.95), 1.5)
	_add_railing(Vector3(-9, u, -8), Vector3(9, u, -8))
	_add_railing(Vector3(-9, u, -8), Vector3(-9, u, -0.15))
	_add_railing(Vector3(9, u, -8), Vector3(9, u, -1.8))

	# Outer walls.
	_wall_x(0, -15, 15, true, u)
	_wall_x(-22, -15, 15, true, u)
	_wall_z(-15, -22, 0, true, u)
	_wall_z(15, -22, 0, true, u)
	# Mezzanine | offices, with the staff door (x -0.85..0.85).
	_wall_x(-10, -15, -1.0, true, u)
	_wall_x(-10, 1.0, 15, true, u)
	# Variant: some days the staff door is locked (keycard).
	if choice("exec", 2) == 1:
		var door := _add_scripted_obstacle(KeycardDoor.new(), "exec_door", "StaffDoor", Vector3(0, u + 1.5, -10), Vector3(1.7, 3, 0.25), Color(0.42, 0.3, 0.22))
		door.set("lock_name", "staff door")
	# The records room (x -15..-6), door at z -12.85..-11.15.
	_wall_z(-6, -22, -13.0, true, u)
	_wall_z(-6, -11.0, -10, true, u)
	# The corridor's north side (z -14): the security room's door (x -4.85..-3.15),
	# the stairwell's opening (x -2.85..1.2), the manager's door (x 6.15..7.85).
	_wall_x(-14, -6, -5.0, true, u)
	# (the stairwell is wider upstairs: its west wall is at x -3)
	_wall_x(-14, 1.35, 6.0, true, u)
	_wall_x(-14, 8.0, 15, true, u)
	_wall_z(-3, -22, -14, true, u)
	_wall_z(3, -22, -14, true, u)
	# Round the stair hole and the light-well (a drop to the antechamber below).
	_add_railing(Vector3(1.3, u, -14.6), Vector3(1.3, u, -19.8))
	_add_railing(Vector3(1.3, u, -14.6), Vector3(2.85, u, -14.6))
	_add_railing(Vector3(10.14, u, -11.86), Vector3(10.14, u, -10.15))
	_add_railing(Vector3(11.86, u, -11.86), Vector3(11.86, u, -10.15))
	_add_railing(Vector3(10.14, u, -11.86), Vector3(11.86, u, -11.86))

	# Mezzanine: a waiting lounge on the east wing, a bench on the west.
	_box(_nav, "Sofa", Vector3(13.9, u + 0.4, -5), Vector3(0.9, 0.8, 2.4), C_CARPET)
	_box(_nav, "Bench", Vector3(-13.9, u + 0.4, -4), Vector3(0.9, 0.8, 2.4), C_PROP)
	_furnish(_add_prop("PlantMezzE", Vector3(14.2, u, -9.3), Vector3(0.5, 1.1, 0.5), Color(0.2, 0.5, 0.25), PI / 2), "prop_plant")
	_furnish(_add_prop("PlantMezzW", Vector3(-14.2, u, -9.3), Vector3(0.5, 1.1, 0.5), Color(0.2, 0.5, 0.25), -PI / 2), "prop_plant")
	_visual_box(self, Vector3(-5, u + 2.0, -9.82), Vector3(1.6, 1.1, 0.04), Color(0.6, 0.45, 0.2))  # the founder's portrait
	# Corridor: a water cooler to knock over.
	_add_prop("WaterCooler", Vector3(-5.2, u, -10.6), Vector3(0.45, 1.2, 0.45), Color(0.7, 0.8, 0.9), PI / 2)

	# The records room: filing cabinets and a reading table (petty cash).
	_furnish(_box(_nav, "Files1", Vector3(-11, u + 0.9, -21.45), Vector3(7, 1.8, 0.6), C_STEEL), "kit_lockers")
	_furnish(_box(_nav, "Files2", Vector3(-13.4, u + 0.9, -18.5), Vector3(2.6, 1.8, 0.6), C_STEEL), "kit_lockers")
	_furnish(_box(_nav, "Files3", Vector3(-14.55, u + 0.9, -13.5), Vector3(0.6, 1.8, 3.0), C_STEEL), "kit_lockers")
	_furnish(_box(_nav, "ReadingTable", Vector3(-8.5, u + 0.45, -18.5), Vector3(1.6, 0.9, 0.9), C_PROP), "kit_bank_desk")
	_add_loot("Petty0", Vector3(-8.5, u + 1.15, -18.5), 750, "petty")

	# The security room: server racks, the monitor wall, and the tapes.
	_furnish(_box(_nav, "Racks", Vector3(-5.55, u + 1.0, -18.5), Vector3(0.6, 2.0, 3.0), C_STEEL), "kit_lockers")
	_furnish(_box(_nav, "MonitorDesk", Vector3(-3.5, u + 0.4, -17.5), Vector3(0.6, 0.8, 2.4), C_PROP), "kit_bank_desk")
	for k in 3:
		_visual_box(self, Vector3(-3.18, u + 1.5 + (k % 2) * 0.55, -18.4 + k * 0.9), Vector3(0.05, 0.45, 0.8), C_SCREEN)
	# Security tapes (#203): the recorder upstairs, by the monitors; the cameras'
	# power (the panel) stays in the office downstairs.
	_add_tape_recorder(Vector3(-4.2, u + 0.6, -21.55), Vector3(1.0, 1.2, 0.6))

	# The manager's office: a desk (the ledger), an armchair, and the safe.
	_furnish(_box(_nav, "ManagerDesk", Vector3(9, u + 0.4, -19.2), Vector3(2.4, 0.8, 1.2), C_PROP), "kit_bank_desk")
	_furnish(_add_prop("Armchair", Vector3(9, u, -20.6), Vector3(0.7, 0.9, 0.7), Color(0.3, 0.15, 0.12), PI), "prop_office_chair")
	var safe := _add_scripted_obstacle(SafeScript.new(), "safe", "Safe",
		Vector3(12, u + 0.6, -21.35), Vector3(1.6, 1.2, 1.0), C_STEEL)
	for i in 2:
		safe.locked_bags.append(_add_loot("Safe%d" % i, Vector3(11.6 + i * 0.8, u + 0.4, -21.35), 2000, "safe", false, true))


## The roof (storey 2) over the whole bank: the skylight and the stairwell's
## bulkhead, parapets round the edge (a gap for the alley stairs' top landing).
func _build_roof() -> void:
	var u := UP
	if choice("skylight", 2) == 1:
		skylight_at = Vector3(12, u, -18)  # over the manager's office
	var s := skylight_at
	var sky := AABB(Vector3(s.x - 0.8, u, s.z - 0.8), Vector3(1.6, 1, 1.6))
	var hatch := AABB(Vector3(ROOF_FLIGHT_X - 0.9, u, -19.2), Vector3(1.8, 1, 5.2))
	# The lantern over the hall (BankArchitecture) lights the atrium through its own hole.
	_add_roof("Roof", AABB(Vector3(-15, u, -22), Vector3(30, 1, 22)), [sky, hatch, BankArchitecture.LANTERN_HOLE])
	_add_skylight("skylight", "Skylight", s, Vector2(1.6, 1.6))
	_add_parapet(Vector3(-15, u, 0), Vector3(15, u, 0))
	_add_parapet(Vector3(-15, u, -22), Vector3(-15, u, 0))
	_add_parapet(Vector3(-15, u, -22), Vector3(15, u, -22))
	_add_parapet(Vector3(15, u, -18), Vector3(15, u, 0))
	_add_parapet(Vector3(15, u, -22), Vector3(15, u, -21))
	# The bulkhead round the flight from the stairwell: 2.1 m walls (too high
	# to jump), a lid, and a keycard door on its east side at the top.
	var t := TOP
	_box(_nav, "BulkheadW", Vector3(-3.0, t + 1.05, -18.0), Vector3(0.3, 2.1, 8.3), C_WALL)
	_box(_nav, "BulkheadS", Vector3(-1.95, t + 1.05, -14.0), Vector3(2.4, 2.1, 0.3), C_WALL)
	_box(_nav, "BulkheadE", Vector3(-0.9, t + 1.05, -17.05), Vector3(0.3, 2.1, 6.1), C_WALL)
	_box(_nav, "BulkheadN", Vector3(-1.95, t + 1.05, -22.0), Vector3(2.4, 2.1, 0.3), C_WALL)
	_box(self, "BulkheadLid", Vector3(-1.95, t + 2.2, -18.0), Vector3(2.7, 0.2, 8.4), C_CEILING)
	# Variant: the roof door is propped open on some days (an easy way down).
	if choice("roof_door", 3) < 2:
		var door := _add_scripted_obstacle(KeycardDoor.new(), "roof_door", "RoofDoor", Vector3(-0.9, t + 1.0, -20.975), Vector3(0.25, 2.0, 1.75), Color(0.45, 0.45, 0.5))
		door.set("lock_name", "roof door")
	# Rooftop clutter: an air handler to hide behind.
	_box(_nav, "AirHandler", Vector3(6, t + 0.7, -6), Vector3(2.4, 1.4, 1.6), C_STEEL)


## The cafe next door (public; its stockroom shares the office's drill wall),
## and the outdoor alley and back lane (#259).
func _build_neighbours() -> void:
	_next_building()
	_floor(Vector3(-21, 0.01, -11), Vector3(12, 0.02, 22), Color(0.4, 0.33, 0.27), "tile")
	_wall_x(-22, -27, -15)
	_wall_z(-27, -22, 0)
	_wall_x(0, -27, -22.0)  # the cafe's front door, x -21.85..-20.15
	_wall_x(0, -20.0, -15)
	_wall_x(-12, -27, -24.15)  # the stockroom door, x -24..-22
	_wall_x(-12, -21.85, -15)
	_furnish(_box(_nav, "CafeCounter", Vector3(-25.5, 0.55, -6.5), Vector3(1, 1.1, 7), C_PROP), "kit_bank_counter")
	for t in [Vector3(-17.5, 0.4, -4), Vector3(-17.5, 0.4, -8.5), Vector3(-20, 0.4, -8)]:
		_furnish(_box(_nav, "CafeTable", t, Vector3(1, 0.8, 1), Color(0.5, 0.36, 0.25)), "kit_cafe_table")
	_furnish(_box(_nav, "StockCrate1", Vector3(-25, 0.6, -20), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	_furnish(_box(_nav, "StockCrate2", Vector3(-25.5, 0.6, -17), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	_add_restricted(AABB(Vector3(-27, -1, -22), Vector3(12, 5, 10)))
	_add_civilian("Barista", Vector3(-24.5, 0, -7), [Vector3(-24.5, 0, -4), Vector3(-24.5, 0, -9.5)], Color(0.3, 0.25, 0.22), true)
	_add_civilian("Customer3", Vector3(-19, 0, -6), [Vector3(-22.5, 0, -3), Vector3(-19, 0, -10)], Color(0.5, 0.5, 0.35))
	neighbours.append_array([civilians[-2], civilians[-1]])  # not the bank's phone carrier
	_next_building()
	# Outdoors: no ceiling over these.
	_wall_z(21, -26, 0, false)
	_wall_x(-26, -15, 21, false)
	_wall_z(-15, -26, -22, false)
	_furnish(_box(_nav, "DockCrate1", Vector3(16.2, 0.6, -16), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	_furnish(_box(_nav, "DockCrate2", Vector3(16.2, 0.6, -18), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	# The alley stairs: a flight up to a landing by the bank's east wall, then a
	# second flight to a top landing level with the roof.
	_add_stairs("AlleyStairs", Vector3(19.5, 0, -1), Vector3(19.5, ROOF_Y, -9))
	_add_roof("Landing", AABB(Vector3(15, 0, -12), Vector3(6, 1, 3)))
	_add_stairs("AlleyStairs2", Vector3(16.5, UP, -12), Vector3(16.5, TOP, -18))
	_slab("RoofLanding", AABB(Vector3(15, TOP, -21), Vector3(3, 1, 3)))
	# The utility shed against the alley's east wall: steps down to the boiler
	# room, behind a chained door. Roofed, so nobody drops in from the stairs.
	_wall_z(19.15, -20.15, -13.85, false)
	_wall_x(-20.15, 19.15, 21, false)
	_box(self, "ShedRoof", Vector3(20.075, WALL_H + 0.1, -17.0), Vector3(2.1, 0.2, 6.6), C_STEEL)
	_add_stairs("UtilityStairs", Vector3(20.075, DOWN, -20.0), Vector3(20.075, 0, -14.0), 1.5)
	_add_scripted_obstacle(ChainedGateScript.new(), "utility_gate", "ShedDoor",
		Vector3(20.075, 1.5, -13.85), Vector3(1.55, 3, 0.2), Color(0.5, 0.52, 0.55))


## The stairwell from the executive floor down to the antechamber, then the
## vault: the end of the ways in that come from upstairs. Unmirrored.
const STAIRS_TO_VAULT: Array = [
	Vector3(0.45, UP, -21.2), Vector3(STAIR_UP_X, UP, -21.2), Vector3(STAIR_UP_X, UP, -19.8),
	Vector3(STAIR_UP_X, 0, -14.6), Vector3(STAIR_UP_X, 0, -13.2), Vector3(8, 0, -12.5), Vector3(8, 0, -17),
]


## The ways in (#259): social (the teller, the mezzanine), quiet (roof, vent,
## cafe, utility steps) and loud (the dock), across all four storeys. Unmirrored.
func approaches() -> Array[Dictionary]:
	var roof: Array = [Vector3(0, 0, 3), Vector3(17.5, 0, 3), Vector3(19.5, 0, 0.5), Vector3(19.5, 0, -1),
		Vector3(19.5, ROOF_Y, -9), Vector3(16.5, UP, -11), Vector3(16.5, UP, -12), Vector3(16.5, TOP, -18),
		Vector3(16.5, TOP, -19.5), Vector3(13.5, TOP, -19.5)]
	var s := skylight_at
	if s.x > 0:  # over the manager's office
		roof.append_array([Vector3(13.5, TOP, -16.4), Vector3(s.x, TOP, -16.4), [Vector3(s.x, TOP, s.z), "drop"],
			[Vector3(s.x, UP, s.z), "drop"], Vector3(7, UP, -16.5), Vector3(7, UP, -13), Vector3(0.45, UP, -12.5)])
	else:  # over the records room
		roof.append_array([Vector3(13.5, TOP, -12.5), Vector3(s.x, TOP, -12.5), Vector3(s.x, TOP, s.z + 0.9),
			[Vector3(s.x, TOP, s.z), "drop"], [Vector3(s.x, UP, s.z), "drop"], Vector3(-8.5, UP, -12), Vector3(0.45, UP, -12)])
	roof.append_array(STAIRS_TO_VAULT)
	var mezz: Array = [Vector3(0, 0, 3), Vector3(0, 0, -1.0), Vector3(3.0, 0, -0.95), Vector3(9.0, UP, -0.95),
		Vector3(12, UP, -1.5), Vector3(12, UP, -9), Vector3(0.45, UP, -9), Vector3(0.45, UP, -12)]
	mezz.append_array(STAIRS_TO_VAULT)
	var mezz_gates: Array[String] = ["vault"]
	if obstacles.has("exec_door"):
		mezz_gates.push_front("exec_door")
	return [
		{"id": "inside", "name": "Inside job: the teller", "kind": "social", "gates": ["vault"],
			"path": [Vector3(0, 0, 3), Vector3(0, 0, -1.5), Vector3(3.8, 0, -3), Vector3(3.8, 0, -8.6), Vector3(7, 0, -8.6),
				Vector3(7, 0, -11), Vector3(8, 0, -12.5), Vector3(8, 0, -17)]},
		{"id": "roof", "name": "Roof skylight", "kind": "quiet", "gates": ["skylight", "vault"], "path": roof},
		{"id": "vent", "name": "Janitor's vent", "kind": "quiet", "gates": ["vent_hall", "vent_office"],
			"path": [Vector3(0, 0, 3), Vector3(0, 0, -1.5), Vector3(-13.6, 0, -1.5), Vector3(-13.6, 0, -6.5), Vector3(-13.6, 0, -8.6),
				[Vector3(-14.3, 0, -9.3), "crouch"], [Vector3(-14.3, 0, -14.2), "crouch"], [Vector3(-14.3, 0, -15.3), "crouch"],
				Vector3(-12, 0, -16), Vector3(-8, 0, -20.5)]},
		{"id": "cafe", "name": "Through the cafe", "kind": "quiet", "gates": ["cafe_wall"],
			"path": [Vector3(0, 0, 3), Vector3(-21, 0, 3), Vector3(-21, 0, -1), Vector3(-23, 0, -11), Vector3(-23, 0, -13),
				Vector3(-17, 0, -20), Vector3(-13, 0, -20), Vector3(-10, 0, -19)]},
		{"id": "dock", "name": "Loading dock", "kind": "loud", "gates": ["dock_door", "vault"],
			"path": [Vector3(0, 0, 3), Vector3(17.5, 0, 3), Vector3(17.5, 0, -12), Vector3(14, 0, -12), Vector3(8.5, 0, -12.5),
				Vector3(8, 0, -17)]},
		{"id": "utility", "name": "Utility steps and the vault floor", "kind": "loud", "gates": ["utility_gate", "vault_floor"],
			"path": [Vector3(0, 0, 3), Vector3(17.5, 0, 3), Vector3(18.2, 0, -12.9), Vector3(20.075, 0, -13.0),
				Vector3(20.075, 0, -14.0), Vector3(20.075, DOWN, -20.0), Vector3(20.075, DOWN, -21.0), Vector3(14, DOWN, -21.0),
				Vector3(14, DOWN, -12.0), Vector3(HATCH_X, DOWN, -12.0), Vector3(HATCH_X, DOWN, -14.3), Vector3(HATCH_X, 0, -19.5),
				Vector3(HATCH_X, 0, -21.1), Vector3(6.2, 0, -21.1), Vector3(6.2, 0, -17.5)]},
		{"id": "mezzanine", "name": "Mezzanine and the staff stairs", "kind": "social", "gates": mezz_gates, "path": mezz},
	]
