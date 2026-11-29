class_name BankLevel
extends Level
## First National Bank: the first target (M2), with the M4 tool gates.
##
## Footprint x -15..15, z -22..0 (north is -z). Street and van to the south.
##
##   z=-22 +---------------+-----------------------------+
##         | security      | . . |  VAULT (loot)   | . . |
##         | office        |     +-------[door]----+     |
##         |   [panel]     |  antechamber (guard)        |
##   z=-10 +----+ door +---+--------------+ door +-------+
##         |          main hall (guard, camera)          |
##   z=0   +----------------------+ back door +----------+
##                         [green zone]  [VAN]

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
	# North wall, with a fire exit behind the vault's east side (x 13.4..14.6) that
	# the police kick in during the assault (#226).
	_wall_x(-22, -15, 13.4)
	_wall_x(-22, 14.6, 15)
	_add_breach("FireExit", Vector3(14, WALL_H / 2, -22), Vector3(1.2, WALL_H, WALL_T))
	_wall_z(-15, -22, 0)
	# East wall, with a side door into the hall (z -5.6..-4.4), also a breach.
	_wall_z(15, -22, -5.6)
	_wall_z(15, -4.4, 0)
	_add_breach("SideDoor", Vector3(15, WALL_H / 2, -5), Vector3(WALL_T, WALL_H, 1.2))
	# Hall | back rooms, with doorways to the office (x -9..-7) and antechamber (x 6..8).
	_wall_x(-10, -15, -9)
	_wall_x(-10, -7, 6)
	_wall_x(-10, 8, 15)
	# Office | antechamber.
	_wall_z(-2, -22, -10)
	# Vault room x 3..13, z -22..-14, door opening x 7..9.
	_wall_z(3, -22, -14)
	_wall_z(13, -22, -14)
	_wall_x(-14, 3, 7)
	_wall_x(-14, 9, 13)

	# Cover.
	_box(_nav, "DeskW", Vector3(-7, 0.5, -5), Vector3(3, 1, 1), C_PROP)
	_box(_nav, "DeskE", Vector3(7, 0.5, -5), Vector3(3, 1, 1), C_PROP)
	_box(_nav, "Counter", Vector3(0, 0.6, -6.5), Vector3(6, 1.2, 0.8), C_PROP)
	_box(_nav, "PillarW", Vector3(-10, WALL_H / 2, -6), Vector3(0.8, WALL_H, 0.8), C_WALL)
	_box(_nav, "PillarE", Vector3(10, WALL_H / 2, -6), Vector3(0.8, WALL_H, 0.8), C_WALL)
	_box(_nav, "OfficeDesk1", Vector3(-10, 0.5, -15), Vector3(2.5, 1, 1.2), C_PROP)
	_box(_nav, "OfficeDesk2", Vector3(-6, 0.5, -17), Vector3(2.5, 1, 1.2), C_PROP)
	_box(_nav, "Lockers", Vector3(-14.4, 1, -18), Vector3(0.6, 2, 3), C_STEEL)
	# Things to knock over (#229): off the guards' routes, where you might cut a corner.
	_add_prop("BinHall", Vector3(4.5, 0, -4.6), Vector3(0.45, 0.8, 0.45), Color(0.25, 0.3, 0.28), PI / 2)
	_add_prop("PlantWest", Vector3(-10, 0, -4.7), Vector3(0.5, 1.1, 0.5), Color(0.2, 0.5, 0.25), 0.0)
	_add_prop("PlantEast", Vector3(10, 0, -4.7), Vector3(0.5, 1.1, 0.5), Color(0.2, 0.5, 0.25), 0.0)
	_add_prop("OfficeChair", Vector3(-5.5, 0, -13.5), Vector3(0.5, 0.9, 0.5), Color(0.15, 0.15, 0.18), PI / 2)
	_add_prop("BinVault", Vector3(6, 0, -10.8), Vector3(0.45, 0.8, 0.45), Color(0.25, 0.3, 0.28), -PI / 2)
	_box(_nav, "Crate1", Vector3(0, 0.6, -18), Vector3(1.2, 1.2, 1.2), C_PROP)
	_box(_nav, "Crate2", Vector3(0.6, 0.6, -20), Vector3(1.2, 1.2, 1.2), C_PROP)

	# Vault door (not part of the navmesh: guards never need to go in).
	var vault := _add_obstacle("vault", "VaultDoor", Vector3(8, 1.5, -14), Vector3(2.2, 3, 0.5), C_STEEL)
	_visual_box(vault, Vector3(0, 0, 0.3), Vector3(0.7, 0.7, 0.1), Color(0.85, 0.7, 0.2))

	# Locked office door in the hall -> office doorway (x -9..-7). Not part of the
	# navmesh, like the vault door. Opened by lockpicks (quiet) or force (loud).
	_add_obstacle("office_door", "OfficeDoor", Vector3(-8, 1.5, -10), Vector3(1.8, 3, 0.25), Color(0.42, 0.3, 0.22))
	# Casing: the back rooms (office, vault, antechamber) are staff only.
	_add_restricted(AABB(Vector3(-15, -1, -22), Vector3(30, 5, 12)))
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
		_add_guard("GuardOffice", [Vector3(-13, 0, -12), Vector3(-13, 0, -20.5), Vector3(-4, 0, -20.5), Vector3(-4, 0, -12)])
	else:
		_add_guard("GuardHall", [Vector3(12, 0, -8.6), Vector3(-12, 0, -8.6), Vector3(-12, 0, -3), Vector3(12, 0, -3)])
		_add_guard("GuardVault", [Vector3(14, 0, -12), Vector3(7, 0, -12), Vector3(7, 0, -8.6), Vector3(14, 0, -8.6)])
		_add_guard("GuardOffice", [Vector3(-4, 0, -20.5), Vector3(-13, 0, -20.5), Vector3(-13, 0, -12), Vector3(-4, 0, -12)])

	# Security cameras (position, facing yaw).
	_add_camera("CamHall", Vector3(14.4, 3.0, -9.4), deg_to_rad(135))
	_add_camera("CamVault", Vector3(-1.4, 3.0, -13.4), deg_to_rad(-90))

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
