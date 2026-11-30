class_name CasinoLevel
extends Level
## The Golden Ace: the third target (#82). Crowded and watched: lots of
## civilians on the floor, keycard doors, and lasers in the count room.
## Rules: docs/superpowers/specs/2026-11-29-content-complete-design.md
##
## Footprint x -17..17, z -24..0 (north is -z). Street and van to the south.
##
##   z=-24 +-----------+---------+------------------------+
##         | security  | staff   |  COUNT ROOM            |
##         | office    | room    |  ~~~~ lasers ~~~~       |
##         | [panel]   |(hostage)|  [cart] [cart]         |
##   z=-14 +--door-----+--door---+--[keycard]--+----------+
##         |  gaming floor: tables, slots,     | CASH     |
##         |  dealers, gamblers, pit boss      | CAGE     |
##         |                                [keycard]     |
##   z=0   +--[staff door]------[ entrance ]---+----------+
##                         [green zone] [VAN]

const TellerScript := preload("res://scripts/gameplay/teller.gd")
const KeycardDoorScript := preload("res://scripts/gameplay/obstacles/keycard_door.gd")

const BRIEF: Array[String] = [
	"CAGE — keycard access",
	"COUNT ROOM — keycard, then lasers",
	"FLOOR — crowded and watched",
	"STAFF DOOR — keyed lock",
	"STAFF — a pit boss with access",
]
const C_FELT := Color(0.1, 0.4, 0.2)
const C_SLOT := Color(0.55, 0.15, 0.5)
const CAGE_VALUE := 2500
const CART_VALUE := 8000

var pit_boss: Node3D


func level_id() -> String:
	return "casino"


func display_name() -> String:
	return I18n.pack("The Golden Ace")  # translated where shown


## The job (#227): past the lasers in the count room, the staff room lockers,
## inside the cash cage, and the security office desk.
func jobs() -> Array[Dictionary]:
	return [
		{"id": "chip_plates", "name": "Chip plates", "where": "count room", "kind": "item",
			"pos": _m(Vector3(14, 0.25, -22)), "value": 0, "light": true},
		{"id": "marker", "name": "The high-roller's marker", "where": "staff room lockers", "kind": "item",
			"pos": _m(Vector3(-4.4, 0.25, -20)), "value": 0, "light": true},
		{"id": "cage_ledger", "name": "The cage ledger", "where": "cash cage", "kind": "item",
			"pos": _m(Vector3(15.5, 0.25, -3.5)), "value": 0, "light": true},
		{"id": "rigged_deck", "name": "The rigged deck", "where": "security office", "kind": "item",
			"pos": _m(Vector3(-11, 1.15, -19)), "value": 0, "light": true},
	]


## The police assault (#226): the staff door and the security office (the main
## entrance is too close to the van).
func police_entries() -> Array[Vector3]:
	return [_m(Vector3(-11, 0, -1.5)), _m(Vector3(-15, 0, -19))]


func brief() -> Array[String]:
	return BRIEF


## No vault, no drawers, no jewelry here.
func objective_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in super.objective_ids():
		if not id in ["vault_cracker", "drawer_thief", "jewel_runner", "case_smasher", "safecracker", "wrong_truck", "dispatcher", "big_score"]:
			ids.append(id)
	return ids


## Hard: a guard pacing the count room, in front of the lasers.
func extra_guard_route() -> Array[Vector3]:
	return [Vector3(3, 0, -16), Vector3(16, 0, -16)]


func build_target() -> void:
	_floor(Vector3(0, 0.01, -12), Vector3(34, 0.02, 24), Color(0.4, 0.12, 0.14), "carpet")  # red carpet

	# Outer walls: the staff door (x -12..-10, locked) and the public entrance (x -2..2).
	_wall_x(0, -17, -12)
	_wall_x(0, -10, -2)
	_wall_x(0, 2, 17)
	_add_obstacle("office_door", "StaffDoor", Vector3(-11, 1.5, 0), Vector3(1.8, 3, 0.25), Color(0.42, 0.3, 0.22))
	_wall_x(-24, -17, 17)
	_wall_z(-17, -24, 0)
	_wall_z(17, -24, 0)
	# Floor | back rooms: doorways to the office (x -12..-10), staff room (x -4..-2),
	# and the count room's keycard door (x 4..6).
	_wall_x(-14, -17, -12)
	_wall_x(-14, -10, -4)
	_wall_x(-14, -2, 4)
	_wall_x(-14, 6, 17)
	# Wall decor (#70's models): paintings either side of the entrance, a clock
	# over the floor.
	_decor("prop_painting", Vector3(-7, 1.9, -0.18), Vector3(1.3, 0.85, 0.04))
	_decor("prop_painting", Vector3(7, 1.9, -0.18), Vector3(1.3, 0.85, 0.04))
	_decor("prop_wall_clock", Vector3(-7, 2.35, -13.82), Vector3(0.45, 0.45, 0.04))
	_wall_z(-6, -24, -14)
	_wall_z(1, -24, -14)
	var count_door := _add_scripted_obstacle(KeycardDoorScript.new(), "count_door", "CountDoor",
		Vector3(5, 1.5, -14), Vector3(1.8, 3, 0.25), Color(0.55, 0.55, 0.6))
	count_door.lock_name = "count room"
	# The cash cage: x 9..17 on the floor, its keycard door at z -7..-5.
	_wall_z(9, -14, -7)
	_wall_z(9, -5, 0)
	var cage_door := _add_scripted_obstacle(KeycardDoorScript.new(), "cage_door", "CageDoor",
		Vector3(9, 1.5, -6), Vector3(0.25, 3, 1.8), Color(0.8, 0.7, 0.3))
	cage_door.lock_name = "cage"

	# The gaming floor: card tables and slot machines (cover).
	for p in [Vector3(-12, 0, -5), Vector3(-5, 0, -5), Vector3(-12, 0, -10), Vector3(-5, 0, -10)]:
		_furnish(_box(_nav, "Table", p + Vector3(0, 0.45, 0), Vector3(3, 0.9, 1.6), C_FELT), "kit_card_table")
	for i in 5:
		_furnish(_box(_nav, "Slots", Vector3(-16.4, 0.8, -2.5 - i * 2.3), Vector3(0.8, 1.6, 1.0), C_SLOT), "kit_slot_machine")
	_furnish(_box(_nav, "Bar", Vector3(3.5, 0.55, -12.2), Vector3(5, 1.1, 0.8), C_PROP), "kit_bank_counter")
	# Casing: the back rooms and the cash cage are staff only.
	_add_restricted(AABB(Vector3(-17, -1, -24), Vector3(34, 5, 10)))
	_add_restricted(AABB(Vector3(9, -1, -14), Vector3(8, 5, 14)))
	# Pay phone (#186) on the wall by the bar.
	_add_pay_phone(Vector3(8, 1.3, -13.75), true)
	_furnish(_box(_nav, "CageCounter", Vector3(13, 0.55, -7), Vector3(5, 1.1, 0.6), C_PROP), "kit_bank_counter")
	_furnish(_box(_nav, "OfficeDesk", Vector3(-11, 0.5, -19), Vector3(3, 1, 1.2), C_PROP), "kit_bank_desk")
	_furnish(_box(_nav, "Lockers", Vector3(-5.4, 1, -20), Vector3(0.6, 2, 3), C_STEEL), "kit_lockers")
	_furnish(_box(_nav, "Cart1", Vector3(7, 0.4, -22.8), Vector3(1.6, 0.8, 1.0), C_STEEL), "kit_cash_cart")
	_furnish(_box(_nav, "Cart2", Vector3(11, 0.4, -22.8), Vector3(1.6, 0.8, 1.0), C_STEEL), "kit_cash_cart")

	# The security panel (laptop): cameras off *and* the count room's lasers.
	_add_obstacle("panel", "SecurityPanel", Vector3(-11.5, 1.3, -23.75), Vector3(1.4, 0.9, 0.2), Color(0.1, 0.55, 0.6))
	# Security tapes (#203): the recorder by the panel.
	_add_tape_recorder(Vector3(-14.5, 0.6, -23.5), Vector3(1.0, 1.2, 0.6))
	# The lasers across the count room, between the door and the carts.
	_add_laser_grid("CountLasers", AABB(Vector3(1.5, 0, -19.5), Vector3(15, 3, 1.2)))

	# Loot: the cage (light enough to run with? no: cash bags) and the count carts.
	var cage_spots: Array[Vector3] = [Vector3(11, 0.25, -2), Vector3(14, 0.25, -2), Vector3(11, 0.25, -11), Vector3(14, 0.25, -11)]
	if choice("cage", 2) == 1:  # variant: the bags sit at the back of the cage
		cage_spots = [Vector3(11, 0.25, -12.5), Vector3(14, 0.25, -12.5), Vector3(15.5, 0.25, -9), Vector3(15.5, 0.25, -4)]
	for i in cage_spots.size():
		_add_loot("Cage%d" % i, cage_spots[i], CAGE_VALUE, "cage")
	_add_loot("Cart0", Vector3(7, 0.25, -21.5), CART_VALUE, "count")
	_add_loot("Cart1", Vector3(11, 0.25, -21.5), CART_VALUE, "count")

	_add_hostage_area(AABB(Vector3(-5.5, -1, -23.5), Vector3(6, 4, 9)))

	for pos in [Vector3(-6, 3.3, -7), Vector3(12, 3.3, -7), Vector3(9, 3.3, -19), Vector3(-11, 3.3, -19), Vector3(0, 3.0, 4)]:
		_add_alarm_light(pos)

	# Guards (variant: two route sets).
	if choice("guards", 2) == 0:
		_add_guard("GuardFloor", [Vector3(-15, 0, -1.5), Vector3(7, 0, -1.5), Vector3(7, 0, -12.8), Vector3(-15, 0, -12.8)])
		_add_guard("GuardBack", [Vector3(-15, 0, -16), Vector3(-8, 0, -22), Vector3(-15, 0, -22)])
	else:
		_add_guard("GuardFloor", [Vector3(7, 0, -12.8), Vector3(-15, 0, -12.8), Vector3(-15, 0, -1.5), Vector3(7, 0, -1.5)])
		_add_guard("GuardBack", [Vector3(-8, 0, -16), Vector3(-15, 0, -22), Vector3(-3, 0, -22), Vector3(-3, 0, -16)])

	# Cameras: the floor, the cage, the count room.
	_add_camera("CamFloor", Vector3(-16.5, 3.0, -0.6), deg_to_rad(-68))
	_add_camera("CamCage", Vector3(16.5, 3.0, -0.6), deg_to_rad(35))
	_add_camera("CamCount", Vector3(16.4, 3.0, -14.6), deg_to_rad(54))

	# Civilians: dealers (staff, so their keycards can be cloned) and gamblers.
	_add_civilian("Dealer1", Vector3(-12, 0, -3.6), [] as Array[Vector3], Color(0.1, 0.1, 0.12), true)
	_add_civilian("Dealer2", Vector3(-5, 0, -8.6), [] as Array[Vector3], Color(0.1, 0.1, 0.12), true)
	_add_civilian("Gambler1", Vector3(-14, 0, -7.5), [Vector3(-8, 0, -7.5), Vector3(-8, 0, -12)], Color(0.6, 0.4, 0.3))
	_add_civilian("Gambler2", Vector3(-3, 0, -2), [Vector3(5, 0, -3), Vector3(-2, 0, -7.5)], Color(0.35, 0.5, 0.6))
	_add_civilian("Gambler3", Vector3(-9, 0, -12.5), [Vector3(-1, 0, -12), Vector3(-9, 0, -7.5)], Color(0.55, 0.55, 0.3))
	_add_civilian("Gambler4", Vector3(5, 0, -8), [Vector3(5, 0, -4), Vector3(0, 0, -10)], Color(0.6, 0.3, 0.5))
	_add_civilian("Gambler5", Vector3(-14.8, 0, -3), [Vector3(-14.8, 0, -11)], Color(0.4, 0.55, 0.35))
	_add_civilian("Gambler6", Vector3(1, 0, -5), [Vector3(-6, 0, -2.5), Vector3(6, 0, -10)], Color(0.5, 0.45, 0.6))

	# The pit boss: a keyholder who opens the cage when escorted there (12 s, alarm).
	pit_boss = TellerScript.new()
	pit_boss.name = "PitBoss"
	pit_boss.heist = heist
	pit_boss.interact_id = "pit_boss"
	pit_boss.role_name = "pit boss"
	pit_boss.open_time = 12.0
	pit_boss.alarm_text = "The pit boss hit the panic button!"
	pit_boss.opens = cage_door
	pit_boss.color = Color(0.25, 0.1, 0.1)
	pit_boss.position = _m(Vector3(2, 0, -7))
	add_child(pit_boss)
	keyholder = pit_boss
