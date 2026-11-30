class_name DepotLevel
extends Level
## Ironclad Depot: the fourth target (#83), expanded into a big map (#259, big
## maps spec §4 + revision 2): four storeys and six ways in (approaches()).
## Three armoured trucks in the garage and only one of them loaded; the office
## knows which. Rules: docs/superpowers/specs/2026-11-29-content-complete-design.md
##
## The compound x -44..44, z -50..0 (north is -z) inside a long fence; the
## street and the van to the south. The original yard (x -20..20, z -30..0) is
## unchanged at its heart: the gate, the booth, the garage and the office.
##
## Ground floor (storey 0). g: the chained gate, T: the truck gate, s: the
## staff turnstile, c: the culvert under the fence, w/e: the fence's weak
## stretch (one or the other, by layout), r: the rail gate.
##          x=-44     -30   -18          2  6     18   24      33     42 44
##   z=-50   +----------------------- north fence -----------------------+
##           r==rail spur====[ BOXCAR ]=====                              |
##           |   NORTH LOT (pallets)   [maint. stairs]                   e
##   z=-28   |  +WASH-+ tanker +GARAGE----------+ al+OFFICE|BREAK+  +LOCKER|CANTEEN+
##           |  | BAY |        | [A]  [B]  [C]  | ley panel|room |  | stairs |      |
##   z=-14   w  +-----+  FUEL  +-- open front --+  +board---+-----+  +--------+------+ (z -20)
##           |      [pumps]        YARD (guards, camera)      [ramp down]  [TOWER]
##           |                       [booth]                  [to vault]          |
##   z=0     +-------------T-------g--------------------------s----c-------------+
##                                [green zone] [VAN]
##
## Upstairs (storey 1, y 3.7): the catwalk round the garage's north and west
## walls over the truck noses (stairs down to the bays, the roof stair up to a
## padlocked hatch), the alley landing (outdoor stairs up from the alley), the
## control room over the office (an open window over the yard, the roof stair
## to a second hatch, the outdoor staff stairs on its east side), the guard
## tower's deck, and the maintenance stairs' half landing behind the garage.
## Basement (storey -1, y -3.7): down the vehicle ramp from the east yard to the
## ramp bay, the counting room (stairs up to the locker room) and the coin vault.
## Roof (storey 2, y 7.4): the garage roof (comms mast and dish; the
## maintenance stairs come up at its north edge), a plank bridge over the alley,
## the office roof.

const TellerScript := preload("res://scripts/gameplay/teller.gd")
const TruckScript := preload("res://scripts/gameplay/obstacles/armored_truck.gd")
const BoardScript := preload("res://scripts/gameplay/obstacles/dispatch_board.gd")
const ChainedGateScript := preload("res://scripts/gameplay/obstacles/chained_gate.gd")
const KeycardDoorScript := preload("res://scripts/gameplay/obstacles/keycard_door.gd")
const AlarmedDoorScript := preload("res://scripts/gameplay/obstacles/alarmed_door.gd")
const HatchScript := preload("res://scripts/gameplay/obstacles/hatch.gd")

## Job brief shown at staging (#47). Never names a tool.
const BRIEF: Array[String] = [
	"YARD — chained gate",
	"TRUCKS — three, one loaded",
	"DISPATCH — the office knows which",
	"STAFF — a driver with keys",
	"FENCE — a long perimeter, one weak stretch, a culvert under it",
	"UPSTAIRS — the control room, a catwalk over the bays, a guard tower",
	"BASEMENT — the coin vault, down the vehicle ramp",
	"ROOF — comms gear and two padlocked hatches",
]
const C_FENCE := Color(0.5, 0.52, 0.55)
const C_TRUCK := Color(0.32, 0.36, 0.3)
const C_CONCRETE := Color(0.4, 0.4, 0.42)
const C_ASPHALT := Color(0.3, 0.3, 0.3)
const C_YELLOW := Color(0.85, 0.7, 0.15)
## Each zone's own palette (owner, 2026-11-30: "add some character"): the
## shed's corrugated green over a dark plinth, the office's brick under the
## control room's cream, the staff block's teal, the wash bay's tiled white,
## the parts store's rust, raw concrete below ground, the neighbours' brick.
const C_SHED := Color(0.4, 0.5, 0.43)
const C_PLINTH := Color(0.3, 0.32, 0.33)
const C_BRICK := Color(0.55, 0.33, 0.26)
const C_CREAM := Color(0.82, 0.79, 0.68)
const C_TEAL := Color(0.33, 0.52, 0.52)
const C_WASH := Color(0.86, 0.86, 0.8)
const C_RUST := Color(0.58, 0.36, 0.24)
const C_RAW := Color(0.47, 0.47, 0.49)
const C_NEIGHBOUR := Color(0.36, 0.26, 0.23)
const TRUCK_X: Array[float] = [-14.0, -8.0, -2.0]
const TRUCK_NAMES: Array[String] = ["A", "B", "C"]
const CRATE_VALUE := 6000
const COIN_VALUE := 3000
const BOXCAR_VALUE := 2500

## Storey heights (Storey.y): the basement, upstairs and the roofs.
const B := -Storey.HEIGHT
const U := Storey.HEIGHT
const T := 2.0 * Storey.HEIGHT
## The garage is a double-height hall: its walls run from the floor to the roof.
const GARAGE_TOP := 2.0 * WALL_H + 0.2
## The perimeter fence: too tall to jump (a running jump clears about 0.9 m).
const FENCE_H := 2.5
## Chest-high: no running jump clears it (a 1.0 m rail it does).
const BARRIER_H := 1.25

## Stair flights (unmirrored floor points, low end first): every peer builds
## them the same, and approaches() walks them.
const GARAGE_STAIRS := [Vector3(-16.9, 0, -15.4), Vector3(-16.9, U, -21.4)]
const GARAGE_ROOF_STAIRS := [Vector3(-12.4, U, -27.0), Vector3(-6.4, T, -27.0)]
const CONTROL_ROOF_STAIRS := [Vector3(10.4, U, -27.0), Vector3(16.4, T, -27.0)]
const ALLEY_STAIRS := [Vector3(2.95, 0, -18.4), Vector3(2.95, U, -24.4)]
const STAFF_STAIRS := [Vector3(19.2, 0, -18.6), Vector3(19.2, U, -24.6)]
const MAINT_1 := [Vector3(-4.0, 0, -29.0), Vector3(-10.0, U, -29.0)]
const MAINT_2 := [Vector3(-10.0, U, -30.8), Vector3(-4.0, T, -30.8)]
const TOWER_STAIRS := [Vector3(37.0, 0, -2.6), Vector3(37.0, U, -8.0)]
const LOCKER_STAIRS := [Vector3(25.2, B, -31.0), Vector3(31.2, 0, -31.0)]
const RAMP := [Vector3(25.0, B, -16.0), Vector3(25.0, 0, -4.0)]

## Openings in the roofs (unmirrored, y = the roof): over each roof stair's
## upper part, where there's no headroom under the roof; a hatch lies in each.
const HOLE_GARAGE := AABB(Vector3(-9.9, T, -27.7), Vector3(3.5, 1, 1.4))
const HOLE_OFFICE := AABB(Vector3(12.9, T, -27.7), Vector3(3.5, 1, 1.4))
## In front of the trucks: where the ways in to the garage end.
const BAYS := Vector3(-8, 0, -17.5)

var driver: Node3D
var loaded_index := 0


func level_id() -> String:
	return "depot"


func display_name() -> String:
	return I18n.pack("Ironclad Depot")  # translated where shown


# --- Variants (#259) ------------------------------------------------------------------

## Where the fence's weak stretch is: 0 = the west fence by the fuel yard,
## 1 = the east fence behind the staff block (the other side is sound).
func weak_fence() -> int:
	return choice("fence", 2)


## The coin vault's door: 0 = a chained grille, 1 = a badge door.
func vault_lock() -> int:
	return choice("vault", 2)


## The roving post: 0 = the north lot, 1 = the basement, 2 = the roofs.
func roving_post() -> int:
	return choice("post", 3)


## The job (#227): one marked crate in the loaded truck, the route manifest
## upstairs in the control room, the driver's keys in the locker room, and the
## GPS tracker on the gate booth (an action).
func jobs() -> Array[Dictionary]:
	var truck_front := Vector3(0, 0, -18.5)
	for id: String in obstacles:
		var o = obstacles[id]
		if o is ArmoredTruck and o.loaded:
			truck_front = Vector3(o.global_position.x, 0, o.global_position.z + 1.5)
	return [
		{"id": "marked_crate", "name": "The marked crate", "where": "in the loaded truck", "kind": "crate",
			"pos": truck_front, "value": CRATE_VALUE, "light": false, "crate": "Crate0"},
		{"id": "manifest", "name": "The route manifest", "where": "the control room, upstairs", "kind": "item",
			"pos": _m(Vector3(9.3, U + 0.95, -20)), "value": 0, "light": true},
		{"id": "driver_keys", "name": "The driver's keys", "where": "the locker room", "kind": "item",
			"pos": _m(Vector3(29.5, 0.25, -23)), "value": 0, "light": true},
		{"id": "gps_tracker", "name": "The GPS tracker", "where": "the gate booth", "kind": "action",
			"pos": _m(Vector3(5.6, 0, -3)), "value": 0, "light": true, "action": "Pull the GPS tracker"},
	]


## The police assault (#226): over the east and west of the yard, the office,
## and the north lot by the rail spur.
func police_entries() -> Array[Vector3]:
	return [_m(Vector3(18.5, 0, -8)), _m(Vector3(-18.5, 0, -8)), _m(Vector3(10, 0, -22)), _m(Vector3(-20, 0, -40))]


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


func ground() -> AABB:
	return AABB(Vector3(-50, -0.5, -56), Vector3(100, 0.5, 76))


## The vehicle ramp down to the basement, and the locker room's stairs.
func ground_holes() -> Array[Rect2]:
	return [Rect2(22, -16, 6, 12), Rect2(25.2, -31.75, 6.0, 1.5)]


func build_target() -> void:
	_build_perimeter()
	_build_yard()
	_build_garage()
	_build_office()
	_build_staff_block()
	_build_basement()
	_build_roofs()
	_build_outside()
	_build_people()


# --- The perimeter: the fence, its gates, the culvert ---------------------------------

func _build_perimeter() -> void:
	_floor_cut(Rect2(-44, -50, 88, 50), 0.0, ground_holes(), C_ASPHALT, "concrete")
	# South, on the street: the truck gate (x -11..-7), the chained gate
	# (x -1..1, the original), the staff turnstile (x 29..31) and the culvert (x 33).
	_fence_x(0, -44, -11)
	_fence_x(0, -7, -1)
	_fence_x(0, 1, 29)
	_fence_x(0, 31, 33 - VENT_W / 2.0)
	_fence_x(0, 33 + VENT_W / 2.0, 44)
	var gate := _add_scripted_obstacle(ChainedGateScript.new(), "gate", "Gate",
		Vector3(0, 1.25, 0), Vector3(2.0, 2.5, 0.15), Color(0.35, 0.36, 0.4))
	_visual_box(gate.get_node("Mesh"), Vector3(0, 0, 0.1), Vector3(0.5, 0.15, 0.06), Color(0.8, 0.75, 0.2)).name = "Chain"
	var trucks: AlarmedDoor = _add_scripted_obstacle(AlarmedDoorScript.new(), "truck_gate", "TruckGate",
		Vector3(-9, 1.25, 0), Vector3(4.0, 2.5, 0.2), Color(0.55, 0.5, 0.2))
	trucks.lock_name = "truck gate"
	trucks.alarm_text = "Someone barged the truck gate: the door alarm went off!"
	trucks.smash_text = "Barge the truck gate open (alarm)"
	var turnstile: KeycardDoor = _add_scripted_obstacle(KeycardDoorScript.new(), "staff_gate", "StaffGate",
		Vector3(30, 1.25, 0), Vector3(2.0, 2.5, 0.15), Color(0.3, 0.45, 0.35))
	turnstile.lock_name = "staff gate"
	# The drainage culvert: a crawl under the fence from the street (its grate
	# on the street side) into the east yard, by the guard tower.
	_add_vent("Culvert", Vector3(33, 0, 2.6), Vector3(33, 0, -2.6))
	_box(_nav, "CulvertFence", Vector3(33, (VENT_H + 0.1 + FENCE_H) / 2.0, 0),
		Vector3(VENT_W + 0.2, FENCE_H - VENT_H - 0.1, 0.15), C_FENCE)
	_add_vent_grate("culvert_grate", "CulvertGrate", Vector3(33, 0, 2.6), true)

	# West: the rail gate (z -48..-44) where the spur comes in; east: sound, or
	# the weak stretch (by layout). North: sound.
	_fence_z(-44, -50, -48)
	var rail := _add_scripted_obstacle(ChainedGateScript.new(), "rail_gate", "RailGate",
		Vector3(-44, 1.25, -46), Vector3(0.15, 2.5, 4.0), Color(0.35, 0.36, 0.4))
	_visual_box(rail.get_node("Mesh"), Vector3(0.1, 0, 0), Vector3(0.06, 0.15, 0.5), Color(0.8, 0.75, 0.2)).name = "Chain"
	var weak_z := -13.0 if weak_fence() == 0 else -37.0
	var weak_x := -44.0 if weak_fence() == 0 else 44.0
	if weak_fence() == 0:
		_fence_z(-44, -44, weak_z - 1)
		_fence_z(-44, weak_z + 1, 0)
		_fence_z(44, -50, 0)
	else:
		_fence_z(-44, -44, 0)
		_fence_z(44, -50, weak_z - 1)
		_fence_z(44, weak_z + 1, 0)
	var weak := _add_scripted_obstacle(ChainedGateScript.new(), "fence_cut", "WeakFence",
		Vector3(weak_x, 1.25, weak_z), Vector3(0.15, 2.5, 2.0), Color(0.45, 0.47, 0.5))
	_visual_box(weak.get_node("Mesh"), Vector3(0.1, 0, 0), Vector3(0.06, 0.15, 0.5), Color(0.8, 0.75, 0.2)).name = "Chain"
	_fence_x(-50, -44, 44)

	# Casing: everything inside the fence is private, on every storey.
	_add_restricted(AABB(Vector3(-44, B - 1.0, -50), Vector3(88, T + 1.3 - (B - 1.0), 50)))
	# The neighbours' walls round the outside strip: nobody walks off the map.
	var mark := _nav.get_child_count()
	_wall_z(-50, -56, 20, false)
	_wall_z(50, -56, 20, false)
	_wall_x(-56, -50, 50, false)
	_paint_from(mark, C_NEIGHBOUR)


# --- The yard (storey 0): the booth, the fuel yard, the ramp, the tower ----------------

func _build_yard() -> void:
	# The guard booth by the gate.
	_furnish(_box(_nav, "Booth", Vector3(4, 1.2, -3), Vector3(2, 2.4, 2), Color(0.6, 0.6, 0.55)), "kit_guard_booth")
	# Pay phone (#186) on the guard booth.
	_add_pay_phone(Vector3(2.85, 1.3, -3), false)

	# The fuel yard (west): the pump island under its canopy, the tanker, on a
	# pale concrete pad.
	_floor(Vector3(-32, 0.02, -10), Vector3(14, 0.02, 10), Color(0.5, 0.5, 0.47), "concrete")
	for x in [-34.0, -30.0]:
		_box(_nav, "Pump", Vector3(x, 0.8, -10), Vector3(0.8, 1.6, 0.6), Color(0.75, 0.2, 0.15))
	for x in [-36.5, -27.5]:
		_box(_nav, "CanopyPost", Vector3(x, 2.1, -10), Vector3(0.3, 4.2, 0.3), C_STEEL)
	_visual_box(self, Vector3(-32, 4.35, -10), Vector3(11, 0.3, 6), Color(0.8, 0.8, 0.78))
	_visual_box(self, Vector3(-32, 0.05, -10), Vector3(7, 0.1, 1.6), C_CONCRETE)  # the island's curb
	_box(_nav, "Tanker", Vector3(-24, 1.4, -24), Vector3(2.4, 2.8, 8.0), Color(0.75, 0.75, 0.7))

	# The wash bay: an open-fronted shed, the brush gantry inside.
	_next_building()
	_floor(Vector3(-36, 0.02, -24), Vector3(12, 0.02, 8), Color(0.55, 0.6, 0.66), "tile")
	var wash := _nav.get_child_count()
	_wall_x(-28, -42, -30)
	_wall_z(-42, -28, -20)
	_wall_z(-30, -28, -20)
	_paint_from(wash, C_WASH)
	for x in [-40.6, -31.4]:
		_box(_nav, "WashGantry", Vector3(x, 1.6, -24), Vector3(0.4, 3.2, 0.6), C_YELLOW)
	_visual_box(self, Vector3(-36, 3.1, -24), Vector3(9.6, 0.3, 0.6), C_YELLOW)
	for x in [-38.0, -34.0]:
		_visual_box(self, Vector3(x, 1.6, -24), Vector3(0.9, 2.6, 0.9), Color(0.25, 0.4, 0.8))  # the brushes
	_visual_box(self, Vector3(-36, 0.02, -24), Vector3(1.2, 0.02, 1.2), Color(0.1, 0.1, 0.1))  # the drain

	# The vehicle ramp (east yard) down to the basement: barriers round its
	# sides and head, so nobody walks off the edge into it.
	_add_stairs("VehicleRamp", RAMP[0], RAMP[1], 6.0)
	var ramp := _nav.get_child_count()
	_wall_z(22, -16, -4, false, B)
	_wall_z(28, -16, -4, false, B)
	_paint_from(ramp, C_RAW)
	_barrier(Vector3(22, 0, -16), Vector3(22, 0, -4))
	_barrier(Vector3(28, 0, -16), Vector3(28, 0, -4))
	_barrier(Vector3(22, 0, -16), Vector3(28, 0, -16))
	_visual_box(self, Vector3(25, 0.02, -3.5), Vector3(6, 0.02, 0.4), C_YELLOW)  # the ramp's hatched lip

	# The guard tower (east yard): a deck one storey up on four posts.
	_slab("TowerDeck", AABB(Vector3(36, U, -12), Vector3(6, 1, 4)))
	for p in [Vector3(36.3, 0, -11.7), Vector3(41.7, 0, -11.7), Vector3(41.7, 0, -8.3), Vector3(39.0, 0, -8.3)]:
		_box(_nav, "TowerPost", p + Vector3(0, (U - 0.2) / 2.0, 0), Vector3(0.3, U - 0.2, 0.3), C_STEEL)
	_add_stairs("TowerStairs", TOWER_STAIRS[0], TOWER_STAIRS[1], 1.6)
	# Chest-high barriers, not rails: the deck is 2 m from the fence, and a
	# running jump over a 1.0 m rail would land outside it.
	_barrier(Vector3(37.9, U, -8.1), Vector3(41.9, U, -8.1))
	_barrier(Vector3(36.1, U, -11.9), Vector3(36.1, U, -8.1))
	_barrier(Vector3(36.1, U, -11.9), Vector3(41.9, U, -11.9))
	_barrier(Vector3(41.9, U, -11.9), Vector3(41.9, U, -8.1))
	_visual_box(self, Vector3(39, U + 2.6, -10), Vector3(6.2, 0.15, 4.2), Color(0.45, 0.35, 0.25))  # its canopy
	for p in [Vector3(36.1, U + 1.3, -11.9), Vector3(41.9, U + 1.3, -11.9), Vector3(41.9, U + 1.3, -8.1)]:
		_visual_box(self, p, Vector3(0.12, 2.6, 0.12), C_STEEL)


# --- The garage (storeys 0 and 1): the trucks, the catwalk ----------------------------

func _build_garage() -> void:
	_next_building()
	# The bays: open to the yard on the south side (x -16..0). The walls run up
	# to the roof (a double-height hall), so they don't make a ceiling at the
	# first storey: the upper half is a building of its own, one storey up.
	_floor(Vector3(-8, 0.02, -21), Vector3(20, 0.02, 14), Color(0.4, 0.43, 0.42), "concrete")
	for x in [-17.0, -11.0, -5.0, 1.0]:
		_visual_box(self, Vector3(x, 0.035, -22), Vector3(0.15, 0.02, 9.6), C_YELLOW)  # bay lines
	var lower := _nav.get_child_count()
	_wall_x(-28, -18, 2, false)
	_wall_z(-18, -28, -14, false)
	_wall_z(2, -28, -14, false)
	_wall_x(-14, -18, -16, false)
	_wall_x(-14, 0, 2, false)
	_paint_from(lower, C_PLINTH)
	var upper := _nav.get_child_count()
	_upper(Vector3(-8, 0, -28), 20.0, true)
	_upper(Vector3(-18, 0, -21), 14.0, false)
	_upper(Vector3(-8, 0, -14), 20.0, true)
	# The east wall's upper half: a door at the catwalk's east end (z -26.6..-24.8)
	# out to the alley landing.
	_upper(Vector3(2, 0, -27.3), 1.4, false)
	_upper(Vector3(2, 0, -19.4), 10.8, false)
	_box(_nav, "Lintel", Vector3(2, (U + 2.4 + GARAGE_TOP) / 2.0, -25.7), Vector3(WALL_T, GARAGE_TOP - U - 2.4, 1.8), C_WALL)
	_paint_from(upper, C_SHED)

	# Three trucks; the variant decides which one carries the shipment.
	loaded_index = choice("jackpot", 3)
	for i in 3:
		_add_truck(i, i == loaded_index)

	# The catwalk: along the north wall over the trucks' noses, and down the
	# west wall to the stairs from the bays.
	_slab("Catwalk", AABB(Vector3(-18, U, -28), Vector3(20, 1, 3.4)))
	_slab("CatwalkWest", AABB(Vector3(-18, U, -24.6), Vector3(2.4, 1, 3.2)))
	_add_stairs("GarageStairs", GARAGE_STAIRS[0], GARAGE_STAIRS[1], 1.6)
	_add_railing(Vector3(-15.6, U, -24.6), Vector3(1.85, U, -24.6))
	_add_railing(Vector3(-15.6, U, -24.6), Vector3(-15.6, U, -21.4))
	_add_railing(Vector3(-16.1, U, -21.46), Vector3(-15.6, U, -21.46))
	# The roof stair up from the catwalk to the garage hatch.
	_add_stairs("GarageRoofStairs", GARAGE_ROOF_STAIRS[0], GARAGE_ROOF_STAIRS[1], 1.4)
	_box(_nav, "Toolboard", Vector3(-17.75, U + 1.4, -26.5), Vector3(0.1, 1.6, 2.0), Color(0.3, 0.32, 0.36))
	_visual_box(self, Vector3(-8, GARAGE_TOP - 0.4, -21), Vector3(0.3, 0.3, 14), C_YELLOW)  # the gantry crane's rail
	_visual_box(self, Vector3(-8, GARAGE_TOP - 0.7, -22), Vector3(1.2, 0.5, 1.2), C_YELLOW)  # its hoist

	# The parts store: a one-storey lean-to against the shed's west wall, so the
	# hall's outline steps down (its door on the fuel yard side, x -20.6..-19).
	_next_building()
	var store := _nav.get_child_count()
	_wall_x(-25, -21.5, -18)
	_wall_z(-21.5, -25, -17)
	_wall_x(-17, -21.5, -20.6)
	_wall_x(-17, -19, -18)
	_paint_from(store, C_RUST)
	_furnish(_box(_nav, "PartsShelves", Vector3(-21.0, 1.0, -21.5), Vector3(0.6, 2.0, 5.0), C_PROP), "kit_shelves_stocked")
	_furnish(_box(_nav, "PartsCrate", Vector3(-18.8, 0.6, -24.0), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	_floor(Vector3(-19.75, 0.02, -21), Vector3(3.5, 0.02, 8), Color(0.35, 0.33, 0.3), "concrete")


## The upper half of a garage wall (from the first storey to the roof) along x
## or z, centred on floor point `at`, `length` long. Part of the storey-1 building.
func _upper(at: Vector3, length: float, along_x: bool) -> void:
	var h := GARAGE_TOP - WALL_H
	var size := Vector3(length + WALL_T, h, WALL_T) if along_x else Vector3(WALL_T, h, length + WALL_T)
	var c := Vector3(at.x, WALL_H + h / 2.0, at.z)
	_box(_nav, "Wall", c, size, C_WALL)
	_note_wall(c, size)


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


# --- The office (storey 0) and the control room over it (storey 1) ---------------------

func _build_office() -> void:
	# The office and the break room: a second building (its own ceiling).
	_next_building()
	var office := _nav.get_child_count()
	_wall_x(-28, 6, 18)
	_wall_z(6, -28, -18)
	_wall_z(18, -28, -18)
	_wall_x(-18, 6, 7)
	_wall_x(-18, 9, 18)
	_wall_z(12, -28, -24)
	_wall_z(12, -22, -18)
	_paint_from(office, C_BRICK)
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

	# The control room upstairs: doors west (the alley landing) and east (the
	# staff stairs), an open window over the yard, the roof stair to the hatch.
	var u := U
	var control := _nav.get_child_count()
	_slab("ControlFloor", AABB(Vector3(6, u, -28), Vector3(12, 1, 10)))
	_floor(Vector3(12, u + 0.01, -23), Vector3(12, 0.02, 10), Color(0.32, 0.34, 0.38), "tile")
	_wall_x(-28, 6, 18, true, u)
	_wall_zd(6, -28, -18, u, [[-25.7, 1.8]])
	_wall_zd(18, -28, -18, u, [[-25.7, 1.8]])
	_wall_x(-18, 6, 8, true, u)
	_wall_x(-18, 16, 18, true, u)
	_box(_nav, "WindowSill", Vector3(12, u + BARRIER_H / 2.0, -18), Vector3(8, BARRIER_H, WALL_T), C_WALL)
	_box(_nav, "WindowHead", Vector3(12, u + 2.95, -18), Vector3(8, 1.1, WALL_T), C_WALL)
	_paint_from(control, C_CREAM)
	_add_stairs("ControlRoofStairs", CONTROL_ROOF_STAIRS[0], CONTROL_ROOF_STAIRS[1], 1.4)
	# The landmark: the wall of monitors and the radio desk (the manifest on it).
	_box(_nav, "MonitorWall", Vector3(8, u + 1.4, -27.6), Vector3(3.6, 1.8, 0.5), Color(0.12, 0.13, 0.16))
	for i in 6:
		_visual_box(self, Vector3(6.9 + (i % 3) * 1.1, u + 1.0 + (i / 3) * 0.8, -27.33), Vector3(0.9, 0.6, 0.04), Color(0.3, 0.6, 0.65))
	_furnish(_box(_nav, "RadioDesk", Vector3(8.4, u + 0.4, -20), Vector3(2.4, 0.8, 1.0), C_PROP), "kit_bank_desk")
	_furnish(_add_prop("ControlChair", Vector3(8.4, u, -21.1), Vector3(0.6, 0.9, 0.6), Color(0.2, 0.2, 0.22), PI), "prop_office_chair")
	_box(_nav, "Lockbox", Vector3(16.8, u + 0.5, -19), Vector3(1.4, 1.0, 1.4), C_STEEL)


# --- The staff block (storey 0): the locker room and the canteen ----------------------

func _build_staff_block() -> void:
	_next_building()
	var staff := _nav.get_child_count()
	_floor(Vector3(33, 0.02, -26), Vector3(18, 0.02, 12), Color(0.38, 0.36, 0.33), "tile")
	_wall_x(-32, 24, 42)
	_wall_z(24, -32, -20)
	_wall_z(42, -32, -20)
	_wall_x(-20, 24, 27)
	_wall_x(-20, 29, 37)
	_wall_x(-20, 39, 42)
	_wall_z(33, -32, -27)
	_wall_z(33, -25, -20)
	_paint_from(staff, C_TEAL)
	# The locker room: lockers, a bench, the stairs down to the counting room.
	_furnish(_box(_nav, "Lockers", Vector3(24.6, 1.0, -24), Vector3(0.6, 2.0, 4.0), C_STEEL), "kit_lockers")
	_box(_nav, "Bench", Vector3(28, 0.25, -25.5), Vector3(3.0, 0.5, 0.5), C_PROP)
	_add_stairs("LockerStairs", LOCKER_STAIRS[0], LOCKER_STAIRS[1], 1.5)
	_add_railing(Vector3(25.2, 0, -30.2), Vector3(31.2, 0, -30.2))
	_add_railing(Vector3(25.14, 0, -31.75), Vector3(25.14, 0, -30.25))
	# The canteen: tables, the counter (a till), a vending machine.
	for p in [Vector3(35.5, 0, -28), Vector3(38.5, 0, -28), Vector3(35.5, 0, -24.5)]:
		_furnish(_box(_nav, "CanteenTable", p + Vector3(0, 0.4, 0), Vector3(1.2, 0.8, 1.2), Color(0.5, 0.36, 0.25)), "kit_cafe_table")
	_furnish(_box(_nav, "CanteenCounter", Vector3(41.3, 0.55, -26), Vector3(0.8, 1.1, 4.0), C_PROP), "kit_bank_counter", -PI / 2)
	_add_loot("Till", Vector3(41.3, 1.25, -25), 800, "petty")
	_add_prop("Vending", Vector3(41.3, 0, -21.2), Vector3(0.8, 1.9, 0.8), Color(0.7, 0.15, 0.2), -PI / 2)


# --- The basement (storey -1): the ramp bay, the counting room, the coin vault ---------

func _build_basement() -> void:
	var b := B
	_next_building()
	_slab("BasementFloor", AABB(Vector3(20, b, -34), Vector3(22, 1, 18)))
	roofs.append(AABB(Vector3(20, 0, -34), Vector3(22, 1, 18)))  # the ground is its ceiling
	_floor_cut(Rect2(20, -34, 22, 18), b, [], C_CONCRETE, "concrete")
	var basement := _nav.get_child_count()
	_wall_x(-34, 20, 42, true, b)
	_wall_z(20, -34, -16, true, b)
	_wall_z(42, -34, -16, true, b)
	_wall_x(-16, 20, 22, true, b)  # the ramp comes in at x 22..28
	_wall_x(-16, 28, 42, true, b)
	_wall_x(-26, 23, 32, true, b)  # ramp bay | counting room: open x 20..23
	_wall_z(32, -34, -22, true, b)  # | the coin vault: its door z -21.85..-20.15
	_wall_z(32, -20, -16, true, b)
	_paint_from(basement, C_RAW)
	var door_at := Vector3(32, b + 1.5, -21)
	if vault_lock() == 0:
		var grille := _add_scripted_obstacle(ChainedGateScript.new(), "coin_cage", "CoinGrille",
			door_at, Vector3(0.2, 3, 1.7), C_FENCE)
		_visual_box(grille.get_node("Mesh"), Vector3(-0.12, -0.2, 0), Vector3(0.06, 0.15, 0.5), Color(0.8, 0.75, 0.2)).name = "Chain"
	else:
		var door: KeycardDoor = _add_scripted_obstacle(KeycardDoorScript.new(), "coin_cage", "CoinDoor",
			door_at, Vector3(0.25, 3, 1.7), C_STEEL)
		door.lock_name = "coin vault"
	var cage: Node = obstacles["coin_cage"]
	# The coin vault: sacks on pallets along its east wall.
	for i in 3:
		_box(_nav, "CoinPallet", Vector3(41.0, b + 0.3, -19.5 - i * 4.0), Vector3(1.4, 0.6, 2.4), C_PROP)
		cage.locked_bags.append(_add_loot("Coins%d" % i, Vector3(39.6, b + 0.25, -19.5 - i * 4.0), COIN_VALUE, "cage", false, true))
	_box(_nav, "CoinStack", Vector3(37, b + 0.6, -32.6), Vector3(4.0, 1.2, 1.4), Color(0.6, 0.55, 0.3))
	# The counting room: the coin sorter (the landmark), the stairs' foot.
	_box(_nav, "CoinSorter", Vector3(29.5, b + 0.8, -28), Vector3(3.0, 1.6, 1.4), Color(0.35, 0.5, 0.45))
	_visual_box(self, Vector3(29.5, b + 2.0, -28), Vector3(1.0, 0.8, 1.0), Color(0.75, 0.7, 0.3))  # its hopper
	_box(_nav, "CountTable", Vector3(22.0, b + 0.45, -32.6), Vector3(2.6, 0.9, 1.2), C_PROP)
	# The ramp bay: pallets by the wall.
	_box(_nav, "RampPallets", Vector3(30.8, b + 0.6, -17.2), Vector3(1.2, 1.2, 1.2), C_PROP)
	_visual_box(self, Vector3(31, b + 3.1, -25), Vector3(22, 0.25, 0.25), C_STEEL)  # pipes


# --- The roofs (storey 2) -------------------------------------------------------------

func _build_roofs() -> void:
	var u := U
	_add_roof("GarageRoof", AABB(Vector3(-18, u, -28), Vector3(20, 1, 14)), [HOLE_GARAGE])
	_add_roof("OfficeRoof", AABB(Vector3(6, u, -28), Vector3(12, 1, 10)), [HOLE_OFFICE])
	_slab("RoofBridge", AABB(Vector3(2, T, -28), Vector3(4, 1, 2.4)))
	# Barriers, not rails: nobody hops off the bridge on to the alley landing
	# (and the catwalk door) to skip the hatch.
	_barrier(Vector3(2.1, T, -27.9), Vector3(5.9, T, -27.9))
	_barrier(Vector3(2.1, T, -25.7), Vector3(5.9, T, -25.7))
	for hole: AABB in [HOLE_GARAGE, HOLE_OFFICE]:
		var c := hole.get_center()
		var id := "roof_hatch" if hole == HOLE_GARAGE else "office_hatch"
		_add_scripted_obstacle(HatchScript.new(), id, "RoofHatch" if id == "roof_hatch" else "OfficeHatch",
			Vector3(c.x, T - 0.06, c.z), Vector3(hole.size.x, 0.12, hole.size.z), C_STEEL)
		_nav_block(Vector3(c.x, U + 1.6, c.z), Vector2(hole.size.x, hole.size.z))
	# Parapets round both roofs; gaps for the maintenance stairs' top landing
	# (x -4..-1.6 on the garage's north edge) and the plank bridge (z -28..-25.6).
	_add_parapet(Vector3(-18, u, -28), Vector3(-4.0, u, -28))
	_add_parapet(Vector3(-1.6, u, -28), Vector3(2, u, -28))
	_add_parapet(Vector3(-18, u, -28), Vector3(-18, u, -14))
	_add_parapet(Vector3(-18, u, -14), Vector3(2, u, -14))
	_add_parapet(Vector3(2, u, -25.6), Vector3(2, u, -14))
	_add_parapet(Vector3(6, u, -25.6), Vector3(6, u, -18))
	_add_parapet(Vector3(6, u, -28), Vector3(18, u, -28))
	_add_parapet(Vector3(18, u, -28), Vector3(18, u, -18))
	_add_parapet(Vector3(6, u, -18), Vector3(18, u, -18))
	# The comms gear (the roof's landmark): a mast, a dish, cabinets to hide behind.
	var t := T
	_box(_nav, "CommsMast", Vector3(-14, t + 3.0, -24), Vector3(0.3, 6.0, 0.3), C_STEEL)
	for h in [2.5, 4.0, 5.5]:
		_visual_box(self, Vector3(-14, t + h, -24), Vector3(1.2, 0.08, 0.08), C_STEEL)
	_box(_nav, "DishMount", Vector3(-10, t + 0.6, -18), Vector3(0.6, 1.2, 0.6), C_STEEL)
	_visual_box(self, Vector3(-10, t + 1.6, -18.2), Vector3(2.0, 2.0, 0.2), Color(0.85, 0.85, 0.85))  # the dish
	for p in [Vector3(-14, t, -17), Vector3(-4, t, -21), Vector3(12, t, -21)]:
		_box(_nav, "CommsCabinet", p + Vector3(0, 0.7, 0), Vector3(2.0, 1.4, 1.2), Color(0.4, 0.42, 0.4))
	# The depot's name along the garage's front, seen from the street.
	var sign := Label3D.new()
	sign.name = "RoofSign"
	sign.text = "Ironclad Depot"  # i18n-ignore (a translation key: extracted via display_name())
	sign.font_size = 110
	sign.outline_size = 14
	sign.pixel_size = 0.01
	sign.modulate = C_YELLOW
	sign.position = _m(Vector3(-8, t + 1.0, -13.8))
	add_child(sign)


# --- Outside the buildings: the alley, the staff stairs, the north lot ------------------

func _build_outside() -> void:
	# The alley between the garage and the office: outdoor stairs up to a landing
	# with doors into the catwalk (west) and the control room (east).
	_add_stairs("AlleyStairs", ALLEY_STAIRS[0], ALLEY_STAIRS[1], 1.6)
	_slab("AlleyLanding", AABB(Vector3(2, U, -28), Vector3(4, 1, 3.6)))
	_add_railing(Vector3(3.75, U, -24.46), Vector3(5.85, U, -24.46))
	_add_railing(Vector3(2.15, U, -27.94), Vector3(5.85, U, -27.94))
	# The staff stairs up the office's east side to the control room.
	_add_stairs("StaffStairs", STAFF_STAIRS[0], STAFF_STAIRS[1], 1.6)
	_slab("StaffLanding", AABB(Vector3(18, U, -27.2), Vector3(2.6, 1, 2.6)))
	_add_railing(Vector3(20.54, U, -27.2), Vector3(20.54, U, -24.6))
	_add_railing(Vector3(18.15, U, -27.14), Vector3(20.6, U, -27.14))
	_add_railing(Vector3(20.0, U, -24.66), Vector3(20.6, U, -24.66))

	# The maintenance stairs behind the garage: up to a half landing, then on to
	# the garage roof's north edge.
	_add_stairs("MaintStairs1", MAINT_1[0], MAINT_1[1], 1.6)
	_slab("MaintLanding", AABB(Vector3(-12, U, -31.6), Vector3(2, 1, 3.45)))
	_add_stairs("MaintStairs2", MAINT_2[0], MAINT_2[1], 1.6)
	_slab("MaintTop", AABB(Vector3(-4.0, T, -31.6), Vector3(2.4, 1, 3.6)))
	_add_railing(Vector3(-12, U, -31.54), Vector3(-10, U, -31.54))
	_add_railing(Vector3(-11.94, U, -31.6), Vector3(-11.94, U, -28.2))
	_add_railing(Vector3(-4.0, T, -31.54), Vector3(-1.6, T, -31.54))
	_add_railing(Vector3(-1.66, T, -31.6), Vector3(-1.66, T, -28))
	_add_railing(Vector3(-3.94, T, -30.0), Vector3(-3.94, T, -28))
	_box(_nav, "MaintPost", Vector3(-11.8, (U - 0.2) / 2.0, -31.4), Vector3(0.25, U - 0.2, 0.25), C_STEEL)

	# The rail spur: the tracks in through the rail gate, the parked boxcar
	# (bonus loot behind its chained door).
	for z in [-46.7, -45.3]:
		_visual_box(self, Vector3(-19, 0.07, z), Vector3(62, 0.12, 0.12), Color(0.45, 0.4, 0.35))
	var bc := Color(0.55, 0.25, 0.18)
	_box(_nav, "BoxcarN", Vector3(-2, 1.6, -47.4), Vector3(12, 3.2, 0.2), bc)
	_box(_nav, "BoxcarW", Vector3(-8, 1.6, -46), Vector3(0.2, 3.2, 3.0), bc)
	_box(_nav, "BoxcarE", Vector3(4, 1.6, -46), Vector3(0.2, 3.2, 3.0), bc)
	_box(_nav, "BoxcarS", Vector3(-5.5, 1.6, -44.6), Vector3(5, 3.2, 0.2), bc)
	_box(_nav, "BoxcarS", Vector3(1.5, 1.6, -44.6), Vector3(5, 3.2, 0.2), bc)
	_box(_nav, "BoxcarTop", Vector3(-2, 3.0, -44.6), Vector3(2, 0.4, 0.2), bc)
	_box(_nav, "BoxcarRoof", Vector3(-2, 3.3, -46), Vector3(12.2, 0.2, 3.0), bc)
	var boxcar := _add_scripted_obstacle(ChainedGateScript.new(), "boxcar", "BoxcarDoor",
		Vector3(-2, 1.4, -44.6), Vector3(2.0, 2.8, 0.2), Color(0.45, 0.2, 0.15))
	_visual_box(boxcar.get_node("Mesh"), Vector3(0, 0, 0.12), Vector3(0.5, 0.15, 0.06), Color(0.8, 0.75, 0.2)).name = "Chain"
	for i in 2:
		boxcar.locked_bags.append(_add_loot("Boxcar%d" % i, Vector3(-3.0 + i * 2.0, 0.25, -46.2), BOXCAR_VALUE, "crate", false, true))
	# The north lot: pallets and a dumpster to hide behind.
	_furnish(_box(_nav, "LotCrate", Vector3(-26, 0.6, -36), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	_furnish(_box(_nav, "LotCrate", Vector3(14, 0.6, -40), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	_box(_nav, "Dumpster", Vector3(30, 0.7, -42), Vector3(2.2, 1.4, 1.4), Color(0.2, 0.35, 0.25))
	_box(_nav, "PalletStack", Vector3(-36, 0.75, -42), Vector3(2.4, 1.5, 2.4), C_PROP)


# --- People and cameras ---------------------------------------------------------------

func _build_people() -> void:
	for pos in [Vector3(-8, 3.3, -21), Vector3(0, 3.3, -8), Vector3(12, 3.3, -23), Vector3(0, 3.0, 4),
			Vector3(12, U + 3.0, -23), Vector3(31, B + 3.0, -24), Vector3(33, 3.0, -26), Vector3(-36, 3.0, -24)]:
		_add_alarm_light(pos)

	# The original three: the booth, the yard and the garage (two routes each, #81).
	if choice("guards", 2) == 0:
		_add_guard("GuardBooth", [Vector3(3, 0, -1.5), Vector3(6, 0, -1.5)])
		_add_guard("GuardYard", [Vector3(-17, 0, -7), Vector3(17, 0, -7), Vector3(17, 0, -11), Vector3(-17, 0, -11)])
		_add_guard("GuardGarage", [Vector3(-15, 0, -17), Vector3(-1, 0, -17)])
	else:
		_add_guard("GuardBooth", [Vector3(6, 0, -1.5), Vector3(3, 0, -5)])
		_add_guard("GuardYard", [Vector3(17, 0, -11), Vector3(-17, 0, -11), Vector3(-17, 0, -7), Vector3(17, 0, -7)])
		_add_guard("GuardGarage", [Vector3(-1, 0, -18), Vector3(-15, 0, -18), Vector3(-15, 0, -15.5)])
	# The tower: he watches the east yard, the ramp and the culvert from above.
	_add_guard("GuardTower", [Vector3(37.5, U, -10.5), Vector3(40.5, U, -9.5)])
	# Upstairs: the control room, across the alley landing and along the catwalk.
	_add_guard("GuardControl", [Vector3(8, U, -22.6), Vector3(16.5, U, -22.6), Vector3(16.5, U, -25.2),
		Vector3(4, U, -25.6), Vector3(-14, U, -25.6), Vector3(4, U, -25.6)])
	# Variant (#259): the roving post, on a different storey each time.
	match roving_post():
		0:
			_add_guard("GuardLot", [Vector3(-30, 0, -38), Vector3(16, 0, -38), Vector3(16, 0, -33), Vector3(-30, 0, -33)])
		1:
			_add_guard("GuardVault", [Vector3(22, B, -18), Vector3(28.5, B, -18.5), Vector3(30, B, -23.5),
				Vector3(21.5, B, -23.5), Vector3(21.5, B, -29), Vector3(26, B, -29), Vector3(21.5, B, -29), Vector3(21.5, B, -23.5)])
		_:
			_add_guard("GuardRoof", [Vector3(-16.5, T, -15.2), Vector3(0, T, -16), Vector3(0, T, -27.2), Vector3(10, T, -22)])

	_add_camera("CamYard", Vector3(2.4, 3.0, -13.4), deg_to_rad(170))
	_add_camera("CamGarage", Vector3(-17.6, 3.0, -14.4), deg_to_rad(-48))
	_cam("CamFuel", Vector3(-18.4, 3.0, -14.4), Vector3(-36, 0, -8))
	_cam("CamBack", Vector3(-17.6, 3.0, -28.4), Vector3(-30, 0, -40))
	_cam("CamRamp", Vector3(20.4, B + 3.0, -16.4), Vector3(32, B, -21))

	# Civilians (#54): the mechanics in the garage, a cook in the canteen, a
	# trucker on his tea break out on the street by the turnstile (staff: a
	# card to clone). Mechanic2 stays last: seed 0's phone carrier.
	_add_civilian("Mechanic1", Vector3(-12, 0, -18), [Vector3(-4, 0, -18)], Color(0.2, 0.3, 0.55), true)
	_add_civilian("Cook", Vector3(38, 0, -22.5), [Vector3(36, 0, -26), Vector3(40, 0, -23)], Color(0.85, 0.85, 0.8), true)
	_add_civilian("Trucker", Vector3(27, 0, 2.2), [Vector3(24, 0, 2.2), Vector3(31, 0, 1.6)], Color(0.45, 0.35, 0.2), true)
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


# --- Helpers --------------------------------------------------------------------------

## The perimeter fence along x at `z`, from x1 to x2 (outdoors: no ceiling).
func _fence_x(z: float, x1: float, x2: float) -> void:
	_box(_nav, "Fence", Vector3((x1 + x2) / 2.0, FENCE_H / 2.0, z), Vector3(absf(x2 - x1), FENCE_H, 0.15), C_FENCE)


## The perimeter fence along z at `x`, from z1 to z2.
func _fence_z(x: float, z1: float, z2: float) -> void:
	_box(_nav, "Fence", Vector3(x, FENCE_H / 2.0, (z1 + z2) / 2.0), Vector3(0.15, FENCE_H, absf(z2 - z1)), C_FENCE)


## A wall along z at `x` from z1 to z2 (ascending) on the floor at `base`, with
## door gaps (each [centre z, width]) and a lintel over each door.
func _wall_zd(x: float, z1: float, z2: float, base: float, doors: Array) -> void:
	var at := z1
	for d: Array in doors:
		var lo: float = d[0] - d[1] / 2.0
		_wall_z(x, at, lo, true, base)
		_box(_nav, "Lintel", Vector3(x, base + (2.4 + WALL_H) / 2.0, d[0]), Vector3(WALL_T, WALL_H - 2.4, d[1]), C_WALL)
		at = d[0] + d[1] / 2.0
	_wall_z(x, at, z2, true, base)


## A solid chest-high barrier (BARRIER_H: no running jump clears it) from floor
## point `from` to `to` (unmirrored, axis-aligned).
func _barrier(from: Vector3, to: Vector3) -> void:
	var along_x := absf(to.x - from.x) > absf(to.z - from.z)
	var c := (from + to) / 2.0
	var length := absf(to.x - from.x) if along_x else absf(to.z - from.z)
	var size := Vector3(length + 0.2, BARRIER_H, 0.2) if along_x else Vector3(0.2, BARRIER_H, length + 0.2)
	_box(_nav, "Barrier", Vector3(c.x, from.y + BARRIER_H / 2.0, c.z), size, C_YELLOW)


## Repaint the walls, lintels and window pieces added to the navmesh region
## since child `from` (a zone's palette; the wall builders all use C_WALL).
func _paint_from(from: int, color: Color) -> void:
	for i in range(from, _nav.get_child_count()):
		var n := _nav.get_child(i)
		if not (n.name.begins_with("Wall") or n.name.begins_with("Lintel") or n.name.begins_with("Window")):
			continue
		for c in n.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh:
				((c as MeshInstance3D).mesh as BoxMesh).material = _mat(color)


## A camera at `pos` turned to look at `target` (both unmirrored).
func _cam(n: String, pos: Vector3, target: Vector3) -> void:
	var d := target - pos
	_add_camera(n, pos, atan2(-d.x, -d.z))


## A visual floor over `rect` (unmirrored x/z) at height `y`, cut round `holes`.
func _floor_cut(rect: Rect2, y: float, holes: Array[Rect2], color: Color, surface: String) -> void:
	for r in cut_rects(rect, holes):
		var c := r.get_center()
		_floor(Vector3(c.x, y + 0.01, c.y), Vector3(r.size.x, 0.02, r.size.y), color, surface)


# --- Ways in (#259) -------------------------------------------------------------------

## From the catwalk's east end, along it and down the stairs to the bays: the
## end of the ways in from upstairs. Unmirrored.
const CATWALK_TO_BAYS: Array = [
	Vector3(-16.9, U, -25.6), Vector3(-16.9, U, -21.4), Vector3(-16.9, 0, -15.4), Vector3(-16.9, 0, -14.7),
	Vector3(-15, 0, -15.2), BAYS,
]


## The ways in (#259): the classic chained gate, the truck gate (loud), the
## fence's weak stretch (by layout, west or east), the culvert down the ramp
## to the coin vault, over the rail spur to the comms roof and down through
## the hatch, and the staff turnstile on a cloned card up through the control
## room. Unmirrored.
func approaches() -> Array[Dictionary]:
	var street := Vector3(0, 0, 3)
	var fence: Array
	if weak_fence() == 0:
		fence = [street, Vector3(-47, 0, 3), Vector3(-47, 0, -13), Vector3(-41, 0, -13), Vector3(-24, 0, -13),
			Vector3(-15, 0, -12.5), BAYS]
	else:
		fence = [street, Vector3(47, 0, 4.2), Vector3(47, 0, -37), Vector3(41, 0, -37), Vector3(4.8, 0, -37),
			Vector3(4.8, 0, -12.5), Vector3(-1, 0, -12.5), BAYS]
	var culvert: Array = [street, Vector3(33, 0, 4.2), [Vector3(33, 0, 2.2), "crouch"], [Vector3(33, 0, -2.2), "crouch"],
		Vector3(33, 0, -3.4), Vector3(25, 0, -2.8), RAMP[1], RAMP[0], Vector3(25, B, -19.5), Vector3(34, B, -21),
		Vector3(37, B, -25)]
	var roof: Array = [street, Vector3(-47, 0, 3), Vector3(-47, 0, -46), Vector3(-41, 0, -46), Vector3(-20, 0, -38),
		Vector3(-2.5, 0, -33), Vector3(-2.5, 0, -29), MAINT_1[0], MAINT_1[1], Vector3(-11, U, -29), Vector3(-11, U, -30.8),
		MAINT_2[0], MAINT_2[1], Vector3(-3, T, -30.8), Vector3(-3, T, -25.5), Vector3(-5.4, T, -27),
		GARAGE_ROOF_STAIRS[1], GARAGE_ROOF_STAIRS[0], Vector3(-13.2, U, -27), Vector3(-13.2, U, -25.6)]
	roof.append_array(CATWALK_TO_BAYS)
	var shift: Array = [street, Vector3(30, 0, 3), Vector3(30, 0, -2), Vector3(30, 0, -17.5), Vector3(19.2, 0, -17.5),
		STAFF_STAIRS[0], STAFF_STAIRS[1], Vector3(19.2, U, -25.6), Vector3(16.8, U, -25.6), Vector3(4, U, -25.6),
		Vector3(0.8, U, -25.6)]
	shift.append_array(CATWALK_TO_BAYS)
	var coins: Array[String] = ["culvert_grate", "coin_cage"]
	return [
		{"id": "front_gate", "name": "Cut the yard gate", "kind": "quiet", "gates": ["gate"] as Array[String],
			"path": [street, Vector3(0, 0, -2), Vector3(0, 0, -12.5), BAYS]},
		{"id": "fence", "name": "The fence's weak stretch", "kind": "quiet", "gates": ["fence_cut"] as Array[String], "path": fence},
		{"id": "culvert", "name": "The culvert to the coin vault", "kind": "quiet", "gates": coins, "path": culvert},
		{"id": "roof", "name": "Rail spur and the comms roof", "kind": "quiet", "gates": ["rail_gate", "roof_hatch"] as Array[String],
			"path": roof},
		{"id": "shift", "name": "Shift change: the staff turnstile", "kind": "social", "gates": ["staff_gate"] as Array[String],
			"path": shift},
		{"id": "ram", "name": "Barge the truck gate", "kind": "loud", "gates": ["truck_gate"] as Array[String],
			"path": [street, Vector3(-9, 0, 3), Vector3(-9, 0, -2), Vector3(-9, 0, -12), BAYS]},
	]
