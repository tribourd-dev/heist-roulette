class_name DepotLevel
extends Level
## Ironclad Depot: the fourth target (#83). An open, fenced yard, three armoured
## trucks in the garage and only one of them loaded; the office knows which.
## Rules: docs/superpowers/specs/2026-11-29-content-complete-design.md
##
## Yard x -20..20, z -30..0 (north is -z). Street and van to the south.
##
##   z=-30 +---------------------------------------+
##         | GARAGE                  |   | OFFICE  |BREAK |
##         |  [A]   [B]   [C] trucks |   | panel   |ROOM  |
##   z=-14 +--   open front    ------+   | board   |(host)|
##         |            yard (guards, camera)             |
##         |                   [booth]                    |
##   z=0   +---------fence------[gate]------fence---------+
##                         [green zone] [VAN]

const TellerScript := preload("res://scripts/gameplay/teller.gd")
const TruckScript := preload("res://scripts/gameplay/obstacles/armored_truck.gd")
const BoardScript := preload("res://scripts/gameplay/obstacles/dispatch_board.gd")
const ChainedGateScript := preload("res://scripts/gameplay/obstacles/chained_gate.gd")

const BRIEF: Array[String] = [
	"YARD — chained gate",
	"TRUCKS — three, one loaded",
	"DISPATCH — the office knows which",
	"STAFF — a driver with keys",
]
const C_FENCE := Color(0.5, 0.52, 0.55)
const C_TRUCK := Color(0.32, 0.36, 0.3)
const TRUCK_X: Array[float] = [-14.0, -8.0, -2.0]
const TRUCK_NAMES: Array[String] = ["A", "B", "C"]
const CRATE_VALUE := 6000

var driver: Node3D
var loaded_index := 0


func level_id() -> String:
	return "depot"


func display_name() -> String:
	return I18n.pack("Ironclad Depot")  # translated where shown


## The job (#227): one marked crate in the loaded truck, the office, the break
## room, and the GPS tracker on the gate booth (an action).
func jobs() -> Array[Dictionary]:
	var truck_front := Vector3(0, 0, -18.5)
	for id: String in obstacles:
		var o = obstacles[id]
		if o is ArmoredTruck and o.loaded:
			truck_front = Vector3(o.global_position.x, 0, o.global_position.z + 1.5)
	return [
		{"id": "marked_crate", "name": "The marked crate", "where": "in the loaded truck", "kind": "crate",
			"pos": truck_front, "value": CRATE_VALUE, "light": false, "crate": "Crate0"},
		{"id": "manifest", "name": "The route manifest", "where": "office", "kind": "item",
			"pos": _m(Vector3(9, 0.25, -26)), "value": 0, "light": true},
		{"id": "driver_keys", "name": "The driver's keys", "where": "break room", "kind": "item",
			"pos": _m(Vector3(15, 0.25, -26)), "value": 0, "light": true},
		{"id": "gps_tracker", "name": "The GPS tracker", "where": "the gate booth", "kind": "action",
			"pos": _m(Vector3(5.6, 0, -3)), "value": 0, "light": true, "action": "Pull the GPS tracker"},
	]


## The police assault (#226): over the east and west fences, and the office.
func police_entries() -> Array[Vector3]:
	return [_m(Vector3(18.5, 0, -8)), _m(Vector3(-18.5, 0, -8)), _m(Vector3(10, 0, -22))]


func brief() -> Array[String]:
	return BRIEF


func objective_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in super.objective_ids():
		if not id in ["vault_cracker", "drawer_thief", "jewel_runner", "case_smasher", "card_shark"]:
			ids.append(id)
	return ids


## Hard: a guard in the office, by the dispatch board.
func extra_guard_route() -> Array[Vector3]:
	return [Vector3(7, 0, -26), Vector3(11, 0, -20)]


func build_target() -> void:
	_floor(Vector3(0, 0.01, -15), Vector3(40, 0.02, 30), Color(0.3, 0.3, 0.3), "concrete")  # asphalt

	# The fence, with the chained gate (x -1..1) to the street.
	_fence(Vector3(-10.5, 1.25, 0), Vector3(19, 2.5, 0.15))
	_fence(Vector3(10.5, 1.25, 0), Vector3(19, 2.5, 0.15))
	_fence(Vector3(0, 1.25, -30), Vector3(40, 2.5, 0.15))
	_fence(Vector3(-20, 1.25, -15), Vector3(0.15, 2.5, 30))
	_fence(Vector3(20, 1.25, -15), Vector3(0.15, 2.5, 30))
	var gate := _add_scripted_obstacle(ChainedGateScript.new(), "gate", "Gate",
		Vector3(0, 1.25, 0), Vector3(2.0, 2.5, 0.15), Color(0.35, 0.36, 0.4))
	_visual_box(gate.get_node("Mesh"), Vector3(0, 0, 0.1), Vector3(0.5, 0.15, 0.06), Color(0.8, 0.75, 0.2)).name = "Chain"

	# The guard booth by the gate.
	_furnish(_box(_nav, "Booth", Vector3(4, 1.2, -3), Vector3(2, 2.4, 2), Color(0.6, 0.6, 0.55)), "kit_guard_booth")
	# Casing: the whole fenced yard is private.
	_add_restricted(AABB(Vector3(-20, -1, -30), Vector3(40, 5, 30)))
	# Pay phone (#186) on the guard booth.
	_add_pay_phone(Vector3(2.85, 1.3, -3), false)

	# The garage: open to the yard on the south side (x -16..0).
	_wall_x(-28, -18, 2)
	_wall_z(-18, -28, -14)
	_wall_z(2, -28, -14)
	_wall_x(-14, -18, -16)
	_wall_x(-14, 0, 2)

	# Three trucks; the variant decides which one carries the shipment.
	loaded_index = choice("jackpot", 3)
	for i in 3:
		_add_truck(i, i == loaded_index)

	# The office and the break room: a second building (its own ceiling).
	_next_building()
	_wall_x(-28, 6, 18)
	_wall_z(6, -28, -18)
	_wall_z(18, -28, -18)
	_wall_x(-18, 6, 7)
	_wall_x(-18, 9, 18)
	_wall_z(12, -28, -24)
	_wall_z(12, -22, -18)
	# Wall decor (#70's models): a clock in the office, a painting in the break room.
	_decor("prop_wall_clock", Vector3(6.18, 2.35, -21), Vector3(0.04, 0.45, 0.45))
	_decor("prop_painting", Vector3(17.82, 1.9, -23), Vector3(0.04, 0.85, 1.3))
	_furnish(_box(_nav, "Desk", Vector3(9.5, 0.5, -23.5), Vector3(2.2, 1, 1), C_PROP), "kit_bank_desk")
	_add_obstacle("panel", "SecurityPanel", Vector3(10.8, 1.3, -27.75), Vector3(1.2, 0.9, 0.2), Color(0.1, 0.55, 0.6))
	# Security tapes (#203): the recorder against the office's west wall.
	_add_tape_recorder(Vector3(6.6, 0.6, -26.5), Vector3(0.6, 1.2, 1.0))
	var board: DispatchBoard = _add_scripted_obstacle(BoardScript.new(), "dispatch", "DispatchBoard",
		Vector3(7.8, 1.6, -27.85), Vector3(1.6, 1.0, 0.1), Color(0.15, 0.15, 0.18))
	board.answer = TRUCK_NAMES[loaded_index]
	# On the desk's free side: its monitor stands at the west end (#287).
	_add_loot("Petty0", Vector3(9.75, 1.25, -23.5), 1000, "petty")
	_add_loot("Petty1", Vector3(10.35, 1.25, -23.5), 1000, "petty")

	_add_hostage_area(AABB(Vector3(12.5, -1, -27.5), Vector3(5, 4, 9)))

	for pos in [Vector3(-8, 3.3, -21), Vector3(0, 3.3, -8), Vector3(12, 3.3, -23), Vector3(0, 3.0, 4)]:
		_add_alarm_light(pos)

	if choice("guards", 2) == 0:
		_add_guard("GuardBooth", [Vector3(3, 0, -1.5), Vector3(6, 0, -1.5)])
		_add_guard("GuardYard", [Vector3(-17, 0, -7), Vector3(17, 0, -7), Vector3(17, 0, -11), Vector3(-17, 0, -11)])
		_add_guard("GuardGarage", [Vector3(-15, 0, -17), Vector3(-1, 0, -17)])
	else:
		_add_guard("GuardBooth", [Vector3(6, 0, -1.5), Vector3(3, 0, -5)])
		_add_guard("GuardYard", [Vector3(17, 0, -11), Vector3(-17, 0, -11), Vector3(-17, 0, -7), Vector3(17, 0, -7)])
		_add_guard("GuardGarage", [Vector3(-1, 0, -18), Vector3(-15, 0, -18), Vector3(-15, 0, -15.5)])

	_add_camera("CamYard", Vector3(2.4, 3.0, -13.4), deg_to_rad(170))
	_add_camera("CamGarage", Vector3(-17.6, 3.0, -14.4), deg_to_rad(-48))

	_add_civilian("Mechanic1", Vector3(-12, 0, -18), [Vector3(-4, 0, -18)], Color(0.2, 0.3, 0.55), true)
	_add_civilian("Mechanic2", Vector3(-11, 0, -24), [Vector3(-5, 0, -24)], Color(0.2, 0.3, 0.55), true)

	# The driver: a keyholder who opens the loaded truck when escorted to it.
	driver = TellerScript.new()
	driver.name = "Driver"
	driver.heist = heist
	driver.interact_id = "driver"
	driver.role_name = "driver"
	driver.open_time = 10.0
	driver.alarm_text = "The driver hit the panic button!"
	driver.opens = obstacles["truck:" + TRUCK_NAMES[loaded_index]]
	driver.color = Color(0.45, 0.35, 0.2)
	driver.position = _m(Vector3(-6, 0, -16))
	add_child(driver)
	keyholder = driver


## A hollow truck (walls in the navmesh) with its rear doors as the obstacle.
func _add_truck(i: int, loaded: bool) -> void:
	var x: float = TRUCK_X[i]
	var n: String = TRUCK_NAMES[i]
	_box(_nav, "Truck%sL" % n, Vector3(x - 1.1, 1.3, -23), Vector3(0.2, 2.6, 6), C_TRUCK)
	_box(_nav, "Truck%sR" % n, Vector3(x + 1.1, 1.3, -23), Vector3(0.2, 2.6, 6), C_TRUCK)
	_box(_nav, "Truck%sF" % n, Vector3(x, 1.3, -26), Vector3(2.4, 2.6, 0.2), C_TRUCK)
	_box(_nav, "Truck%sRoof" % n, Vector3(x, 2.55, -23), Vector3(2.4, 0.1, 6), C_TRUCK)
	var doors: ArmoredTruck = _add_scripted_obstacle(TruckScript.new(), "truck:" + n, "Truck%sDoors" % n,
		Vector3(x, 1.25, -20), Vector3(2.2, 2.5, 0.2), Color(0.25, 0.28, 0.24))
	doors.loaded = loaded
	doors.lock_name = "truck"
	var tag := Label3D.new()
	tag.text = n
	tag.font_size = 160
	tag.outline_size = 20
	tag.position = _m(Vector3(x, 2.0, -19.85))
	add_child(tag)
	if loaded:
		for j in 4:
			var crate = _add_loot("Crate%d" % j, Vector3(x - 0.5 + (j % 2), 0.25, -22 - (j / 2) * 1.6), CRATE_VALUE, "crate", false, true)
			doors.locked_bags.append(crate)


func _fence(center: Vector3, size: Vector3) -> void:
	_box(_nav, "Fence", center, size, C_FENCE)
