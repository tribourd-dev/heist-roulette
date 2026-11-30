class_name BankLevel
extends Level
## First National Bank: the first target (M2), with the M4 tool gates, expanded
## into the big-maps reference (#259): five ways in (approaches()).
##
## Bank x -15..15, z -22..0 (north is -z); the cafe next door x -27..-15; the
## alley x 15..21 and the back lane z -26..-22 are outdoors. Street and van south.
##
##   z=-26 . . . . . . . . . . . back lane . . . . . . . . . . . . . . +
##   z=-22 +-----------+---------------+-----------------------------+ .
##         | cafe      #drill  office  | . . |  VAULT (loot)   | . . | a
##         | stockroom #wall  vent|    |     +-------[door]----+     | l
##   z=-12 +---door----+      [panel]  |  antechamber   *skylight*   D l
##         | cafe      |    duct|      |  (roof above)       dock door e
##         | (public)  +--[closet]+door+--------------+ door +-------+ y
##         |           |          main hall (guard, camera)          | stairs
##   z=0   +--door-----+----------------------+ back door +----------+ up
##                                   [green zone]  [VAN]

const TellerScript := preload("res://scripts/gameplay/teller.gd")

## Job brief shown at staging (#47). Never names a tool: mapping it is the crew's job.
const BRIEF: Array[String] = [
	"VAULT — thermal-locked door",
	"OFFICE — keyed lock",
	"CAMERAS — wired to the office panel",
	"STAFF — one teller at the counter",
]

var teller: Node3D


## Every objective the bank makes possible (no cases, safe, keycards or trucks).
func objective_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in super.objective_ids():
		if not id in ["jewel_runner", "case_smasher", "safecracker", "card_shark", "dispatcher", "wrong_truck"]:
			ids.append(id)
	return ids


## Hard: a guard walking the front of the hall, right by the back door.
func extra_guard_route() -> Array[Vector3]:
	return [Vector3(-12, 0, -1.5), Vector3(12, 0, -1.5)]


func level_id() -> String:
	return "bank"


func display_name() -> String:
	return I18n.pack("First National Bank")  # translated where shown


## The job (#227): the vault (the classic), the security office, behind the
## teller counter, and the antechamber guard's belt.
func jobs() -> Array[Dictionary]:
	return [
		{"id": "deposit_box", "name": "The marked deposit box", "where": "vault", "kind": "item",
			"pos": _m(Vector3(11, 0.25, -20.5)), "value": 0, "light": true},
		{"id": "ledger", "name": "The manager's ledger", "where": "security office", "kind": "item",
			"pos": _m(Vector3(-10, 1.15, -15)), "value": 0, "light": true},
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


func build_target() -> void:
	_floor(Vector3(0, 0.01, -11), Vector3(30, 0.02, 22), C_FLOOR, "tile")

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
	_decor("prop_painting", Vector3(6.5, 1.9, -0.18), Vector3(1.3, 0.85, 0.04))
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
	_furnish(_box(_nav, "Crate1", Vector3(0, 0.6, -18), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	_furnish(_box(_nav, "Crate2", Vector3(0.6, 0.6, -20), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")

	# Vault door (not part of the navmesh: guards never need to go in).
	var vault := _add_obstacle("vault", "VaultDoor", Vector3(8, 1.5, -14), Vector3(2.2, 3, 0.5), C_STEEL)
	var wheel := _visual_box(vault, Vector3(0, 0, 0.3), Vector3(0.7, 0.7, 0.1), Color(0.85, 0.7, 0.2))
	wheel.set_meta("dress_hides", true)  # the model has its own wheel (#271)

	# Locked office door in the hall -> office doorway (x -9..-7). Not part of the
	# navmesh, like the vault door. Opened by lockpicks (quiet) or force (loud).
	_add_obstacle("office_door", "OfficeDoor", Vector3(-8, 1.5, -10), Vector3(1.8, 3, 0.25), Color(0.42, 0.3, 0.22))
	# Casing: the back rooms (office, vault, antechamber) and their roof are staff
	# only, and so are the janitor's closet, the alley and the back lane.
	_add_restricted(AABB(Vector3(-15, -1, -22), Vector3(30, 5, 12)))
	_add_restricted(AABB(Vector3(-15, -1, -10), Vector3(2.5, 5, 2.5)))
	_add_restricted(AABB(Vector3(15, -1, -26), Vector3(6, 6, 26)))
	_add_restricted(AABB(Vector3(-15, -1, -26), Vector3(36, 6, 4)))

	# The roof over the back rooms (#259), with a skylight over the antechamber,
	# reached by stairs up from the alley to a landing.
	_add_roof("Roof", AABB(Vector3(-15, 0, -22), Vector3(30, 1, 12)), [AABB(Vector3(10.2, 0, -12.8), Vector3(1.6, 1, 1.6))])
	_add_skylight("skylight", "Skylight", Vector3(11, 0, -12), Vector2(1.6, 1.6))
	# Parapets where the roof meets the hall's and the cafe's ceilings (you
	# can't walk off onto them); the alley and lane sides are a drop.
	_add_parapet(Vector3(-15, 0, -10), Vector3(15, 0, -10))
	_add_parapet(Vector3(-15, 0, -22), Vector3(-15, 0, -10))
	# Pay phone (#186) on the hall's east wall.
	_add_pay_phone(Vector3(14.75, 1.3, -5), false)

	# Security panel on the office's north wall.
	_add_obstacle("panel", "SecurityPanel", Vector3(-8, 1.3, -21.75), Vector3(1.4, 0.9, 0.2), Color(0.1, 0.55, 0.6))

	# Security tapes (#203): the recorder by the panel.
	_add_tape_recorder(Vector3(-11, 0.6, -21.6), Vector3(1.0, 1.2, 0.6))

	# Alarm lights (dark until the alarm goes off).
	for pos in [Vector3(0, 3.3, -5), Vector3(8, 3.3, -12), Vector3(-8, 3.3, -16), Vector3(0, 3.0, 4)]:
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
	# Variant (#259): half the layouts post a guard on the alley and the back lane,
	# which makes the dock and the roof the hard ways in.
	if choice("alley", 2) == 1:
		# He walks the back lane and comes up the alley only as far as the stairs,
		# so the street end is a timing gap, not a wall.
		_add_guard("GuardAlley", [Vector3(17.5, 0, -24), Vector3(-12, 0, -24), Vector3(17.5, 0, -24), Vector3(17.5, 0, -6)])

	# Security cameras (position, facing yaw).
	_add_camera("CamHall", Vector3(14.4, 3.0, -9.4), deg_to_rad(135))
	_add_camera("CamVault", Vector3(-1.4, 3.0, -13.4), deg_to_rad(-90))
	_add_camera("CamAlley", Vector3(20.6, 3.0, -14), deg_to_rad(90))

	# The teller, behind the hall counter (#46).
	teller = TellerScript.new()
	teller.name = "Teller"
	teller.heist = heist
	teller.position = _m(Vector3(0, 0, -7.6))
	add_child(teller)
	keyholder = teller

	# Hostage area (#55): the corridor behind the counter.
	_add_hostage_area(AABB(Vector3(-5.5, -1, -9.6), Vector3(4.5, 4, 2.6)))

	# Customers in the hall (#54).
	_add_civilian("Customer1", Vector3(-4, 0, -2.5), [Vector3(-2, 0, -4.2), Vector3(4, 0, -2.0)], Color(0.55, 0.4, 0.3))
	_add_civilian("Customer2", Vector3(5, 0, -8.5), [Vector3(9, 0, -8.0), Vector3(3.5, 0, -7.5)], Color(0.35, 0.45, 0.55))

	# Loot: the vault, plus two cash drawers on the office desks (the last two).
	var loot := [
		[Vector3(5, 0.25, -20.5), 2500], [Vector3(7, 0.25, -20.5), 5000], [Vector3(9, 0.25, -20.5), 7500],
		[Vector3(11, 0.25, -20.5), 5000], [Vector3(5, 0.25, -17), 2500], [Vector3(11, 0.25, -17), 2500],
		[Vector3(-10, 1.25, -15), 1000], [Vector3(-6, 1.25, -17), 1000],
	]
	# Variant (#81): where the vault's biggest bags sit.
	if choice("loot", 2) == 1:
		var values: Array[int] = [7500, 2500, 5000, 2500, 5000, 2500]
		for i in values.size():
			loot[i][1] = values[i]
	for i in loot.size():
		_add_loot("Loot%d" % i, loot[i][0], loot[i][1], "drawer" if i >= 6 else "vault")

	# Last, so the bank's own NPCs and loot keep their order (#259).
	_build_neighbours()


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
	_furnish(_box(_nav, "DockCrate1", Vector3(20, 0.6, -16), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	_furnish(_box(_nav, "DockCrate2", Vector3(20, 0.6, -18), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	_add_stairs("AlleyStairs", Vector3(19.5, 0, -1), Vector3(19.5, ROOF_Y, -9))
	_add_roof("Landing", AABB(Vector3(15, 0, -12), Vector3(6, 1, 3)))


## The ways in (#259): social, quiet (roof, vent, cafe) and loud. Unmirrored.
func approaches() -> Array[Dictionary]:
	return [
		{"id": "inside", "name": "Inside job: the teller", "kind": "social", "gates": ["vault"],
			"path": [Vector3(0, 0, 3), Vector3(0, 0, -1.5), Vector3(3.8, 0, -3), Vector3(3.8, 0, -8.6), Vector3(7, 0, -8.6),
				Vector3(7, 0, -11), Vector3(8, 0, -12.5), Vector3(8, 0, -17)]},
		{"id": "roof", "name": "Roof skylight", "kind": "quiet", "gates": ["skylight", "vault"],
			"path": [Vector3(0, 0, 3), Vector3(17.5, 0, 3), Vector3(19.5, 0, 0.5), Vector3(19.5, 0, -1),
				Vector3(19.5, ROOF_Y, -9), Vector3(17, ROOF_Y, -10.8), Vector3(11, ROOF_Y, -10.8), [Vector3(11, ROOF_Y, -12), "drop"],
				[Vector3(11, 0, -12), "drop"], Vector3(8.5, 0, -12.5), Vector3(8, 0, -17)]},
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
	]
