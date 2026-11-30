class_name JewelryLevel
extends Level
## Lumière Jewellers: the second target (#56). Small, fast and light: the loot is
## jewelry in alarmed glass cases (light bags: no slowdown), and the noise is
## the risk, not the weight. See docs/superpowers/specs/2026-11-28-levels-hostages-design.md.
##
## Footprint x -10..10, z -18..-4 (north is -z), with a fenced back yard south of
## it facing the shared street, and the front door on the east side.
##
##   z=-18 +--------------+--------------+
##         | stock room   | manager's    |   office: SAFE + security panel
##         |              | office       |   office door: locked
##   z=-12 +-- doorway ---+--- door -----+
##         |   [case] [case] [case]      |== front door (east, side street)
##         |   [case] [case] [case]      |
##   z=-4  +--------- back door ---------+
##         |   back yard                 |
##   z=0   +------ chained gate ---------+
##                    [green zone] [VAN]

const TellerScript := preload("res://scripts/gameplay/teller.gd")
const ChainedGateScript := preload("res://scripts/gameplay/obstacles/chained_gate.gd")
const DisplayCaseScript := preload("res://scripts/gameplay/obstacles/display_case.gd")
const SafeScript := preload("res://scripts/gameplay/obstacles/safe.gd")

## Job brief shown at staging. Never names a tool.
const BRIEF: Array[String] = [
	"GATE — back yard chained shut",
	"CASES — alarmed glass",
	"SAFE — in the manager's office",
	"OFFICE — keyed lock",
	"STAFF — a manager who knows the safe",
]

const C_GLASS := Color(0.7, 0.9, 1.0, 0.35)
const C_FENCE := Color(0.5, 0.52, 0.55)
const CASE_SPOTS: Array[Vector3] = [
	Vector3(-6, 0, -7), Vector3(0, 0, -7.5), Vector3(6, 0, -7),
	Vector3(-6, 0, -10), Vector3(0, 0, -10.5), Vector3(6, 0, -10),
]
const CASE_VALUES: Array[int] = [1500, 2000, 3000, 2500, 2000, 1500]
const SAFE_VALUE := 4000

var manager: Node3D


## Hard: a guard inside the manager's office, by the safe.
func extra_guard_route() -> Array[Vector3]:
	return [Vector3(9, 0, -14), Vector3(3, 0, -16)]


func level_id() -> String:
	return "jewelry"


func display_name() -> String:
	return I18n.pack("Lumière Jewellers")  # translated where shown


## The job (#227): the stock room, the manager's office, the marked case (the
## Star: cut it, don't smash it) and a courier's package out on the side street.
func jobs() -> Array[Dictionary]:
	return [
		{"id": "tiara", "name": "The tiara", "where": "stock room", "kind": "item",
			"pos": _m(Vector3(-6, 0.25, -16)), "value": 0, "light": true},
		{"id": "client_list", "name": "The client list", "where": "manager's office", "kind": "item",
			"pos": _m(Vector3(3, 0.25, -16.5)), "value": 0, "light": true},
		{"id": "star", "name": "The Star", "where": "the marked display case", "kind": "case",
			"pos": _m(CASE_SPOTS[1] + Vector3(0, 0, 0.9)), "value": 0, "light": true, "case": "case:1"},
		{"id": "courier", "name": "The courier's package", "where": "outside the front door", "kind": "item",
			"pos": _m(Vector3(11.5, 0.25, -10)), "value": 0, "light": true},
	]


## The police assault (#226): in through the front door, and the stock room.
func police_entries() -> Array[Vector3]:
	return [_m(Vector3(9.0, 0, -10)), _m(Vector3(-8, 0, -16))]


func brief() -> Array[String]:
	return BRIEF


## No vault and no cash drawers here.
func objective_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in super.objective_ids():
		if not id in ["vault_cracker", "drawer_thief", "card_shark", "dispatcher", "wrong_truck"]:
			ids.append(id)
	return ids


func build_target() -> void:
	_floor(Vector3(0, 0.01, -11), Vector3(20, 0.02, 14), Color(0.45, 0.42, 0.48), "carpet")

	# The fenced back yard, with the chained gate (x -1..1) facing the street.
	_fence_x(0, -10, -1)
	_fence_x(0, 1, 10)
	_box(_nav, "Fence", Vector3(-10, 1.25, -2), Vector3(0.15, 2.5, 4), C_FENCE)
	_box(_nav, "Fence", Vector3(10, 1.25, -2), Vector3(0.15, 2.5, 4), C_FENCE)
	var gate := _add_scripted_obstacle(ChainedGateScript.new(), "gate", "Gate",
		Vector3(0, 1.25, 0), Vector3(2.0, 2.5, 0.15), Color(0.35, 0.36, 0.4))
	_visual_box(gate.get_node("Mesh"), Vector3(0, 0, 0.1), Vector3(0.5, 0.15, 0.06), Color(0.8, 0.75, 0.2)).name = "Chain"

	# The building: back door (x -1..1) to the yard, front door (z -11..-9) on the east.
	_wall_x(-4, -10, -1)
	_wall_x(-4, 1, 10)
	_wall_x(-18, -10, 10)
	_wall_z(-10, -18, -4)
	_wall_z(10, -18, -11)
	_wall_z(10, -9, -4)
	# Showroom | back rooms: an open doorway to the stock room (x -6..-4) and the
	# locked office door (x 4..6). Stock room | office.
	_wall_x(-12, -10, -6)
	_wall_x(-12, -4, 4)
	_wall_x(-12, 6, 10)
	_wall_z(0, -18, -12)
	_add_obstacle("office_door", "OfficeDoor", Vector3(5, 1.5, -12), Vector3(1.8, 3, 0.25), Color(0.42, 0.3, 0.22))
	# Casing: the stock room and the manager's office, and the fenced back yard.
	_add_restricted(AABB(Vector3(-10, -1, -18), Vector3(20, 5, 6)))
	_add_restricted(AABB(Vector3(-10, -1, -4), Vector3(20, 5, 4)))
	# Pay phone (#186) outside, by the front door on the side street.
	_add_pay_phone(Vector3(10.25, 1.3, -7), false)
	# The shop front on the side street (#118): awning and name over the front
	# door, a display window by the office. Wall decor inside (#70's models).
	Storefront.add_entrance(self, Vector3(10, 0, -10), Vector3.RIGHT, 2.0, "Lumière Jewellers")  # i18n-ignore (the Label3D translates it; extracted via display_name())
	Storefront.add_window(self, Vector3(10, 0, -14.5), Vector3.RIGHT, 2.4)
	_decor("prop_wall_clock", Vector3(0, 2.35, -11.82), Vector3(0.45, 0.45, 0.04))
	_decor("prop_painting", Vector3(-9.82, 1.9, -8), Vector3(0.04, 0.85, 1.3))
	_decor("prop_painting", Vector3(9.82, 1.9, -15), Vector3(0.04, 0.85, 1.3))

	# Cover and props.
	_furnish(_box(_nav, "Counter", Vector3(8.2, 0.55, -5.6), Vector3(2.4, 1.1, 0.8), C_PROP), "kit_bank_counter", PI)  # its front faces the showroom
	_furnish(_box(_nav, "Shelves", Vector3(-9.4, 1.0, -15), Vector3(0.6, 2.0, 4.0), C_PROP), "kit_shelves_stocked")
	_furnish(_box(_nav, "Boxes", Vector3(-2.0, 0.5, -16.5), Vector3(1.2, 1.0, 1.2), C_PROP), "kit_boxes")
	_furnish(_box(_nav, "Desk", Vector3(3.5, 0.5, -14.5), Vector3(2.0, 1.0, 1.0), C_PROP), "kit_bank_desk")

	var jackpot := choice("cases", 3)
	# Display cases: a wooden base (in the navmesh) under alarmed glass, one bag each.
	for i in CASE_SPOTS.size():
		var p: Vector3 = CASE_SPOTS[i]
		_furnish(_box(_nav, "CaseBase%d" % i, p + Vector3(0, 0.175, 0), Vector3(1.4, 0.35, 0.8), C_PROP), "kit_display_base")
		var case := _add_scripted_obstacle(DisplayCaseScript.new(), "case:%d" % i, "Case%d" % i,
			p + Vector3(0, 0.7, 0), Vector3(1.4, 0.7, 0.8), C_GLASS)
		var value: int = CASE_VALUES[(i + 2 * jackpot) % CASE_VALUES.size()]  # which case is the jackpot (#81)
		case.locked_bags.append(_add_loot("Jewel%d" % i, p + Vector3(0, 0.6, 0), value, "jewelry", true, true))

	# The safe, in the manager's office, with two bags of cash inside.
	var safe := _add_scripted_obstacle(SafeScript.new(), "safe", "Safe",
		Vector3(8, 0.6, -17.1), Vector3(1.6, 1.2, 1.0), C_STEEL)
	for i in 2:
		safe.locked_bags.append(_add_loot("Safe%d" % i, Vector3(7.6 + i * 0.8, 0.4, -17.1), SAFE_VALUE, "safe", false, true))

	# Security panel on the office's north wall (laptop, the generic rules).
	_add_obstacle("panel", "SecurityPanel", Vector3(3, 1.3, -17.75), Vector3(1.4, 0.9, 0.2), Color(0.1, 0.55, 0.6))
	# Security tapes (#203): the recorder in the office corner.
	_add_tape_recorder(Vector3(1.2, 0.6, -17.5), Vector3(1.0, 1.2, 0.6))

	for pos in [Vector3(0, 3.3, -8), Vector3(-5, 3.3, -15), Vector3(5, 3.3, -15), Vector3(0, 3.0, 4)]:
		_add_alarm_light(pos)

	# One guard: the showroom and the stock room.
	# Variant (#81): two patrol routes for the guard.
	if choice("guards", 2) == 0:
		_add_guard("GuardShop", [Vector3(-8, 0, -5.5), Vector3(8, 0, -8.5), Vector3(-5, 0, -11), Vector3(-5, 0, -15),
			Vector3(-8, 0, -15), Vector3(-5, 0, -11)])
	else:
		_add_guard("GuardShop", [Vector3(8, 0, -5.5), Vector3(-8, 0, -8.5), Vector3(-5, 0, -11), Vector3(-8, 0, -16),
			Vector3(-3, 0, -16), Vector3(-5, 0, -11), Vector3(3, 0, -11)])

	# Cameras: the front door from the side street, and the showroom.
	_add_camera("CamFront", Vector3(14.5, 3.0, -14.0), deg_to_rad(140))
	_add_camera("CamShowroom", Vector3(-9.6, 3.0, -11.6), deg_to_rad(-120))

	# Hostage area (#55): the stock room.
	_add_hostage_area(AABB(Vector3(-8.8, -1, -17.6), Vector3(6.4, 4, 5.2)))

	# Civilians (#54): clerks and customers in the showroom, window-shoppers on the side street.
	_add_civilian("Clerk1", Vector3(-3, 0, -5.4), [Vector3(3, 0, -5.4)], Color(0.15, 0.15, 0.2), true)
	_add_civilian("Clerk2", Vector3(8, 0, -6.6), [Vector3(4, 0, -8.8)], Color(0.15, 0.15, 0.2), true)
	_add_civilian("Customer1", Vector3(-8, 0, -8.5), [Vector3(-3, 0, -8.8), Vector3(-8, 0, -11)], Color(0.6, 0.35, 0.4))
	_add_civilian("Customer2", Vector3(3, 0, -9), [Vector3(8.5, 0, -11), Vector3(3, 0, -11.2)], Color(0.4, 0.5, 0.35))
	_add_civilian("Customer3", Vector3(-2.5, 0, -11.2), [Vector3(2.5, 0, -6), Vector3(-2.5, 0, -6.2)], Color(0.55, 0.5, 0.3))
	_add_civilian("Shopper1", Vector3(12.5, 0, -13), [Vector3(13, 0, -6)], Color(0.45, 0.35, 0.5))
	_add_civilian("Shopper2", Vector3(13.5, 0, -8), [Vector3(12.5, 0, -15)], Color(0.5, 0.45, 0.4))

	# The manager: a keyholder who opens the safe when escorted there (teller.gd).
	manager = TellerScript.new()
	manager.name = "Manager"
	manager.heist = heist
	manager.interact_id = "manager"
	manager.role_name = "manager"
	manager.open_time = 15.0
	manager.alarm_text = "The manager hit the panic button!"
	manager.opens = safe
	manager.color = Color(0.2, 0.2, 0.25)
	manager.position = _m(Vector3(6.5, 0, -14.5))
	add_child(manager)
	keyholder = manager


func _fence_x(z: float, x1: float, x2: float) -> void:
	_box(_nav, "Fence", Vector3((x1 + x2) / 2, 1.25, z), Vector3(absf(x2 - x1), 2.5, 0.15), C_FENCE)

