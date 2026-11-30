class_name JewelryLevel
extends Level
## Lumière Jewellers: the second target (#56), expanded into a big map (#259,
## big maps spec §2 + revision 2): four storeys and six ways in (approaches()).
## Small, fast and light: the loot is jewelry (light bags: no slowdown), and the
## noise is the risk, not the weight. See also
## docs/superpowers/specs/2026-11-28-levels-hostages-design.md.
##
## The shop x -10..10, z -18..-4 (north is -z) with its back extension
## x -10..12, z -23..-18; the tailor's next door x -22..-10. Outdoors: the
## fenced back yard (south, on the street), the side street east (the fire
## escape), the rear lane north (the cellar hatch) and the alley west.
##
## Ground floor (storey 0), the shop as it always was, plus the extension
## (D: a badge door, dw: a doorway, #: the drill wall):
##          x=-22        -10           0              10 12      16
##   z=-28 . . . . . . . rear lane . . . . [cellar hatch] . . . . +
##   z=-23 . tailor's  . +---D--------+---------------+--+  side
##         . yard      . | back hall: | manager's      |   street
##         .           . | stairs     | private stairs |   .
##   z=-18 +-------------+--dw--------+---------------+--+  .
##         | back room   # stock room | back office:      |  . fire
##         | (stairs up) # (hostages) | SAFE, panel, tapes|  . escape
##   z=-12 +--dw---------+--dw--------+--office door------+  .
##         | tailor's    | showroom: six cases  [counter] |== front door
##         | shop        | [front stairs along the wall]  |  .
##   z=-4  +--door-------+---------- back door -----------+  .
##                       |   back yard                    |
##   z=0                 +------ chained gate ------------+
##                              [green zone] [VAN]
##
## Upstairs (storey 1): the gem-cutting workshop over the showroom (the front
## stairs come up in it), the stock landing (the back stairs) and the manager's
## office (badge door; his private stairs down past a landing to the
## strongroom; the roof hatch's stair). The tailor's flat over his shop: stairs
## up from his back room, stairs on to the roof.
## Basement (storey -1): the cellar hall (the back stairs' foot), the passage
## under the lane (the cellar hatch's stairs) and the strongroom (the best
## pieces; the private stairs come down into it).
## Roof (storey 2): over both shops; the hatch, the tailor's stair head, the
## fire escape's top landing, the shop's sign.

const TellerScript := preload("res://scripts/gameplay/teller.gd")
const ChainedGateScript := preload("res://scripts/gameplay/obstacles/chained_gate.gd")
const DisplayCaseScript := preload("res://scripts/gameplay/obstacles/display_case.gd")
const SafeScript := preload("res://scripts/gameplay/obstacles/safe.gd")
const KeycardDoorScript := preload("res://scripts/gameplay/obstacles/keycard_door.gd")
const HatchScript := preload("res://scripts/gameplay/obstacles/hatch.gd")

## Floor heights: the basement, upstairs and the roof.
const DOWN := -Storey.HEIGHT
const UP := Storey.HEIGHT
const TOP := 2.0 * Storey.HEIGHT

## Job brief shown at staging. Never names a tool.
const BRIEF: Array[String] = [
	"GATE — back yard chained shut",
	"CASES — alarmed glass",
	"SAFE — in the back office, keyed door",
	"STAFF — a manager who knows the safe",
	"UPSTAIRS — the manager's office, the cutting workshop",
	"BASEMENT — the strongroom: the best pieces",
	"NEXT DOOR — a tailor's, one thin wall from the stock room",
]

const C_GLASS := Color(0.7, 0.9, 1.0, 0.35)
const C_FENCE := Color(0.5, 0.52, 0.55)
const C_WOOD := Color(0.42, 0.3, 0.22)
const C_CONCRETE := Color(0.4, 0.4, 0.42)
const C_TAILOR := Color(0.38, 0.4, 0.46)
const C_VELVET := Color(0.35, 0.12, 0.4)
const CASE_SPOTS: Array[Vector3] = [
	Vector3(-6, 0, -7), Vector3(0, 0, -7.5), Vector3(6, 0, -7),
	Vector3(-6, 0, -10), Vector3(0, 0, -10.5), Vector3(6, 0, -10),
]
const CASE_VALUES: Array[int] = [1500, 2000, 3000, 2500, 2000, 1500]
const SAFE_VALUE := 4000
## The cases the Star can be in (choice "star"): by the back door, or a back-row corner.
const STAR_CASES: Array[int] = [1, 3, 5]
## The strongroom's best pieces: light, and worth the trip down.
const STRONG_VALUES: Array[int] = [5000, 3500, 3500]

## Stair flights (unmirrored floor points, low end first): every peer builds
## them the same, and approaches() walks them.
const BACK_DOWN := [Vector3(-2.3, DOWN, -22.1), Vector3(-7.5, 0, -22.1)]
const BACK_UP := [Vector3(-7.5, 0, -20.55), Vector3(-2.3, UP, -20.55)]
const PRIVATE_UP := [Vector3(4.6, 0, -22.1), Vector3(9.8, UP, -22.1)]
const PRIVATE_DOWN := [Vector3(9.8, DOWN, -20.55), Vector3(4.6, 0, -20.55)]
const CELLAR := [Vector3(2.0, DOWN, -25.5), Vector3(7.2, 0, -25.5)]
const FRONT := [Vector3(-8.4, 0, -4.95), Vector3(-3.2, UP, -4.95)]
const TAILOR := [Vector3(-15.0, 0, -17.0), Vector3(-20.2, UP, -17.0)]
const TERRACE := [Vector3(-11.0, UP, -6.0), Vector3(-11.0, TOP, -11.2)]
const ROOF_STAIR := [Vector3(1.0, UP, -13.1), Vector3(1.0, TOP, -18.1)]
const FIRE_1 := [Vector3(15.0, 0, -2.0), Vector3(15.0, UP, -9.0)]
const FIRE_2 := [Vector3(13.0, UP, -12.0), Vector3(13.0, TOP, -18.0)]

## Openings (unmirrored AABBs on their floor, y = that floor): the stair holes
## upstairs and on the roof, and the two hatches.
const HOLE_FRONT := AABB(Vector3(-8.4, UP, -5.65), Vector3(5.2, 1, 1.4))
const HOLE_BACK := AABB(Vector3(-7.5, UP, -21.3), Vector3(5.2, 1, 1.5))
const HOLE_PRIVATE := AABB(Vector3(4.6, UP, -22.85), Vector3(5.2, 1, 1.5))
const HOLE_TAILOR := AABB(Vector3(-20.2, UP, -17.8), Vector3(5.2, 1, 1.6))
## Over the roof stair's upper part only: lower down there's headroom under the roof.
const HOLE_HATCH := AABB(Vector3(0.3, TOP, -18.1), Vector3(1.4, 1, 2.9))
const HOLE_TERRACE := AABB(Vector3(-11.8, TOP, -11.2), Vector3(1.6, 1, 5.2))

var manager: Node3D


## Hard: a guard inside the back office, by the safe.
func extra_guard_route() -> Array[Vector3]:
	return [Vector3(9, 0, -14), Vector3(3, 0, -16)]


func level_id() -> String:
	return "jewelry"


func display_name() -> String:
	return I18n.pack("Lumière Jewellers")  # translated where shown


## Which case holds the Star (a layout option, #259).
func star_case() -> int:
	return STAR_CASES[choice("star", STAR_CASES.size())]


## The strongroom's lock (a layout option): 0 a chained grille, 1 a badge door,
## 2 a door on a time lock (the drill goes through the wall beside it).
func strongroom_lock() -> int:
	return choice("strongroom", 3)


## Which stair is locked at the top (a badge door): 0 the back stairs, 1 the front stairs.
func locked_stair() -> int:
	return choice("stair", 2)


## The job (#227), one per storey where it can be: the strongroom (basement),
## the marked case (the Star: cut it, don't smash it), a courier's package on
## the side street, and the manager's office upstairs.
func jobs() -> Array[Dictionary]:
	var star := star_case()
	return [
		{"id": "tiara", "name": "The tiara", "where": "the basement strongroom", "kind": "item",
			"pos": _m(Vector3(6.1, DOWN + 1.15, -14.75)), "value": 0, "light": true},
		{"id": "client_list", "name": "The client list", "where": "the manager's office, upstairs", "kind": "item",
			"pos": _m(Vector3(6.5, UP + 0.95, -15.5)), "value": 0, "light": true},
		{"id": "star", "name": "The Star", "where": "the marked display case", "kind": "case",
			"pos": _m(CASE_SPOTS[star] + Vector3(0, 0, 0.9)), "value": 0, "light": true, "case": "case:%d" % star},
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


## Stair openings in the ground (unmirrored): the back stairs and the private
## stairs down, and the cellar hatch in the lane (over the flight's top part).
func ground_holes() -> Array[Rect2]:
	return [Rect2(-7.5, -22.85, 5.2, 1.5), Rect2(4.6, -21.3, 5.2, 1.5), Rect2(3.5, -26.2, 3.7, 1.4)]


func build_target() -> void:
	_build_shop()
	_build_extension()
	_build_upstairs()
	_build_basement()
	_build_roof()
	_build_tailor()
	_build_outside()
	_build_people()
	JewelryArchitecture.build(self)


# --- The shop (storey 0): the rooms the store always had ------------------------------

func _build_shop() -> void:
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
	# North wall: a doorway from the stock room into the back hall (x -9.4..-7.4).
	# The back office's only door stays the locked office door.
	_wall_x(-18, -10, -9.4)
	_wall_x(-18, -7.4, 10)
	# West wall: the stock room's thin stretch is the tailor's way in (#259).
	_wall_z(-10, -18, -16.5)
	_wall_z(-10, -14.5, -4)
	_add_drill_wall("tailor_wall", "TailorWall", Vector3(-10, 0, -15.5), false)
	_wall_z(10, -18, -11)
	_wall_z(10, -9, -4)
	# Showroom | back rooms: an open doorway to the stock room (x -6..-4) and the
	# locked office door (x 4..6). Stock room | back office.
	_wall_x(-12, -10, -6)
	_wall_x(-12, -4, 4)
	_wall_x(-12, 6, 10)
	_wall_z(0, -18, -12)
	_add_obstacle("office_door", "OfficeDoor", Vector3(5, 1.5, -12), Vector3(1.8, 3, 0.25), Color(0.42, 0.3, 0.22))
	# Casing: the stock room and the back office, and the fenced back yard.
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

	# Cover and props. (The stock room's shelves stand on its east wall: its
	# west wall is the tailor's way in.)
	_furnish(_box(_nav, "Counter", Vector3(8.2, 0.55, -5.6), Vector3(2.4, 1.1, 0.8), C_PROP), "kit_bank_counter", PI)  # its front faces the showroom
	_furnish(_box(_nav, "Shelves", Vector3(-0.7, 1.0, -15), Vector3(0.6, 2.0, 4.0), C_PROP), "kit_shelves_stocked")
	_furnish(_box(_nav, "Boxes", Vector3(-2.3, 0.5, -17.0), Vector3(1.2, 1.0, 1.2), C_PROP), "kit_boxes")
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

	# The safe, in the back office, with two bags of cash inside.
	var safe := _add_scripted_obstacle(SafeScript.new(), "safe", "Safe",
		Vector3(8, 0.6, -17.1), Vector3(1.6, 1.2, 1.0), C_STEEL)
	for i in 2:
		safe.locked_bags.append(_add_loot("Safe%d" % i, Vector3(7.6 + i * 0.8, 0.4, -17.1), SAFE_VALUE, "safe", false, true))

	# Security panel on the office's north wall (laptop, the generic rules).
	_add_obstacle("panel", "SecurityPanel", Vector3(3, 1.3, -17.75), Vector3(1.4, 0.9, 0.2), Color(0.1, 0.55, 0.6))
	# Security tapes (#203): the recorder in the office corner.
	_add_tape_recorder(Vector3(1.2, 0.6, -17.5), Vector3(1.0, 1.2, 0.6))

	for pos in [Vector3(0, 3.3, -8), Vector3(-5, 3.3, -15), Vector3(5, 3.3, -15), Vector3(0, 3.0, 4),
			Vector3(0, UP + 3.3, -8), Vector3(0, DOWN + 3.0, -19)]:
		_add_alarm_light(pos)

	# Hostage area (#55): the stock room.
	_add_hostage_area(AABB(Vector3(-8.8, -1, -17.6), Vector3(6.4, 4, 5.2)))

	# The front stairs: up the showroom's south wall from beside the painting to
	# the workshop. A railing on their open side (no stepping on half-way).
	_add_stairs("FrontStairs", FRONT[0], FRONT[1], 1.4)
	_add_railing(Vector3(-8.4, 0, -5.75), Vector3(-5.0, 0, -5.75))


# --- The back extension (storey 0) ---------------------------------------------------

## The back hall (x -10..0: the back stairs up and down, the lane door) and the
## manager's private stairwell (x 0..12: from his office down past a landing to
## the strongroom; no door on to the shop floor).
func _build_extension() -> void:
	_next_building()
	_floor_cut(Rect2(-10, -23, 22, 5), 0.0, ground_holes(), C_FLOOR, "tile")
	_wall_x(-23, -10, -9.8)
	_wall_x(-23, -7.8, 12)
	_wall_z(-10, -23, -18)
	_wall_z(12, -23, -18)
	_wall_x(-18, 10, 12)
	_wall_z(0, -23, -18)
	var lane := _add_scripted_obstacle(KeycardDoorScript.new(), "lane_door", "LaneDoor",
		Vector3(-8.8, 1.5, -23), Vector3(1.8, 3, 0.25), Color(0.5, 0.42, 0.3))
	lane.lock_name = "lane door"
	_add_restricted(AABB(Vector3(-10, -1, -23), Vector3(22, 5, 5)))

	# The back hall: the flights side by side, both entered from the west end.
	_add_stairs("BackStairsDown", BACK_DOWN[0], BACK_DOWN[1], 1.5)
	_add_stairs("BackStairsUp", BACK_UP[0], BACK_UP[1], 1.5)
	_add_railing(Vector3(-7.5, 0, -21.325), Vector3(-2.3, 0, -21.325))
	_add_railing(Vector3(-2.24, 0, -22.85), Vector3(-2.24, 0, -21.35))
	_furnish(_box(_nav, "Lockers", Vector3(-1.2, 1.0, -18.5), Vector3(1.8, 2.0, 0.6), C_STEEL), "kit_lockers")

	# The private stairwell: up (north lane) and down (south lane), entered from the west.
	_add_stairs("PrivateStairsUp", PRIVATE_UP[0], PRIVATE_UP[1], 1.5)
	_add_stairs("PrivateStairsDown", PRIVATE_DOWN[0], PRIVATE_DOWN[1], 1.5)
	_add_railing(Vector3(4.6, 0, -21.325), Vector3(9.8, 0, -21.325))
	_add_railing(Vector3(4.6, 0, -19.74), Vector3(9.8, 0, -19.74))
	_add_railing(Vector3(9.86, 0, -21.3), Vector3(9.86, 0, -19.8))
	_furnish(_box(_nav, "Crate1", Vector3(1.0, 0.6, -22.2), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")


# --- Upstairs (storey 1) -------------------------------------------------------------

func _build_upstairs() -> void:
	var u := UP
	_next_building()
	_slab("UpperFloor", AABB(Vector3(-10, u, -18), Vector3(20, 1, 14)), [HOLE_FRONT])
	_floor_cut(Rect2(-10, -12, 20, 8), u, [_rect(HOLE_FRONT)], C_FLOOR, "tile")
	_floor_cut(Rect2(-10, -18, 20, 6), u, [], C_WOOD, "carpet")
	_wall_x(-4, -10, 10, true, u)
	_wall_z(10, -18, -4, true, u)
	_wall_z(-10, -18, -4, true, u)
	# Workshop | stock landing (doorway x -6..-4) and the manager's office (badge door x 4..6).
	_wall_x(-12, -10, -6, true, u)
	_wall_x(-12, -4, 4, true, u)
	_wall_x(-12, 6, 10, true, u)
	_wall_z(0, -18, -12, true, u)
	var door := _add_scripted_obstacle(KeycardDoorScript.new(), "manager_door", "ManagerDoor",
		Vector3(5, u + 1.5, -12), Vector3(1.8, 3, 0.25), C_WOOD)
	door.lock_name = "manager's door"
	# Round the front stairs' hole (their top end, east, stays open).
	_add_railing(Vector3(-8.4, u, -5.72), Vector3(-3.2, u, -5.72))
	_add_railing(Vector3(-8.46, u, -5.65), Vector3(-8.46, u, -4.25))

	_next_building()
	_slab("UpperBack", AABB(Vector3(-10, u, -23), Vector3(22, 1, 5)), [HOLE_BACK, HOLE_PRIVATE])
	_floor_cut(Rect2(-10, -23, 22, 5), u, [_rect(HOLE_BACK), _rect(HOLE_PRIVATE)], C_WOOD, "carpet")
	_wall_x(-23, -10, 12, true, u)
	_wall_z(-10, -23, -18, true, u)
	_wall_z(12, -23, -18, true, u)
	_wall_x(-18, 10, 12, true, u)
	_wall_z(0, -23, -18, true, u)
	_add_railing(Vector3(-7.5, u, -21.36), Vector3(-2.3, u, -21.36))
	_add_railing(Vector3(-7.5, u, -19.74), Vector3(-2.3, u, -19.74))
	_add_railing(Vector3(-7.56, u, -21.3), Vector3(-7.56, u, -19.8))
	_add_railing(Vector3(4.6, u, -21.29), Vector3(9.8, u, -21.29))
	_add_railing(Vector3(4.54, u, -22.85), Vector3(4.54, u, -21.35))
	# Variant (#259): one of the two staff stairs is locked at the top (a badge door).
	if locked_stair() == 0:
		var back := _add_scripted_obstacle(KeycardDoorScript.new(), "landing_door", "LandingDoor",
			Vector3(-2.05, u + 1.5, -20.55), Vector3(0.25, 3, 1.5), C_WOOD)
		back.lock_name = "landing door"
	else:
		var front := _add_scripted_obstacle(KeycardDoorScript.new(), "workshop_door", "WorkshopDoor",
			Vector3(-2.95, u + 1.5, -4.95), Vector3(0.25, 3, 1.4), C_WOOD)
		front.lock_name = "workshop door"
	_add_restricted(AABB(Vector3(-22, u - 1, -23), Vector3(34, 3, 19)))

	# The gem-cutting workshop (landmark: the cutting wheel), over the showroom.
	_furnish(_box(_nav, "BenchW", Vector3(-8.9, u + 0.45, -9.5), Vector3(1.2, 0.9, 3.0), C_PROP), "kit_bank_desk")
	_furnish(_box(_nav, "BenchE", Vector3(8.9, u + 0.45, -9.0), Vector3(1.2, 0.9, 3.0), C_PROP), "kit_bank_desk")
	_furnish(_box(_nav, "BenchS", Vector3(4.0, u + 0.45, -4.75), Vector3(3.0, 0.9, 0.9), C_PROP), "kit_bank_desk")
	_box(_nav, "CuttingWheel", Vector3(2.5, u + 0.6, -8.0), Vector3(1.4, 1.2, 1.4), C_STEEL)
	_visual_box(self, Vector3(2.5, u + 1.6, -8.0), Vector3(0.1, 0.8, 0.8), Color(0.55, 0.58, 0.62))  # the wheel
	_add_loot("Gems0", Vector3(-8.9, u + 1.15, -9.0), 1200, "jewelry", true)
	_add_loot("Gems1", Vector3(8.9, u + 1.15, -9.5), 1200, "jewelry", true)

	# The stock landing: the sorting table, lockers by the back stairs' head.
	_furnish(_box(_nav, "SortingTable", Vector3(-8.0, u + 0.45, -15.0), Vector3(2.4, 0.9, 1.2), C_PROP), "kit_bank_desk")
	_furnish(_box(_nav, "LockersUp", Vector3(-1.2, u + 1.0, -22.5), Vector3(1.8, 2.0, 0.6), C_STEEL), "kit_lockers")
	_add_prop("WaterCooler", Vector3(-9.4, u, -12.7), Vector3(0.45, 1.2, 0.45), Color(0.7, 0.8, 0.9), PI / 2)

	# The manager's office: his desk (the client list), a sofa, the roof stair.
	_furnish(_box(_nav, "ManagerDesk", Vector3(6.5, u + 0.4, -15.5), Vector3(2.4, 0.8, 1.2), C_PROP), "kit_bank_desk")
	_furnish(_add_prop("Armchair", Vector3(6.5, u, -16.9), Vector3(0.7, 0.9, 0.7), Color(0.3, 0.15, 0.12), PI), "prop_office_chair")
	_box(_nav, "Sofa", Vector3(9.4, u + 0.4, -14.5), Vector3(0.9, 0.8, 2.4), C_VELVET)
	_add_stairs("RoofStairs", ROOF_STAIR[0], ROOF_STAIR[1], 1.4)
	_add_railing(Vector3(1.76, u, -18.1), Vector3(1.76, u, -15.6))


# --- The basement (storey -1) ---------------------------------------------------------

## The cellar hall, the passage under the lane and the strongroom. The ground
## over it is its ceiling (light fittings under it, none under the stair holes).
func _build_basement() -> void:
	var b := DOWN
	_next_building()
	_slab("BasementFloor", AABB(Vector3(-10, b, -28), Vector3(22, 1, 14)))
	roofs.append(AABB(Vector3(-10, 0, -28), Vector3(22, 1, 14)))
	_floor_cut(Rect2(-10, -28, 22, 14), b, [], C_CONCRETE, "concrete")
	_wall_x(-28, -10, 12, true, b)
	_wall_x(-14, -10, 12, true, b)
	_wall_z(-10, -28, -14, true, b)
	_wall_z(12, -28, -14, true, b)
	# Hall | passage: two openings (x -9.35..-7.65 and x 0.55..2.45). The
	# strongroom's north wall is solid.
	_wall_x(-23.5, -10, -9.5, true, b)
	_wall_x(-23.5, -7.5, 0.4, true, b)
	_wall_x(-23.5, 2.6, 12, true, b)
	# Hall | strongroom: the strongroom door (z -17.1..-15.1); on a time-lock
	# night, the drill's thin stretch by the back stairs (z -22.4..-20.6).
	_wall_z(3, -15.1, -14, true, b)
	if strongroom_lock() == 2:
		_wall_z(3, -23.5, -22.4, true, b)
		_wall_z(3, -20.6, -17.1, true, b)
	else:
		_wall_z(3, -23.5, -17.1, true, b)
	var door_at := Vector3(3, b + 1.5, -16.1)
	match strongroom_lock():
		0:
			var grille := _add_scripted_obstacle(ChainedGateScript.new(), "strongroom", "StrongroomGrille",
				door_at, Vector3(0.2, 3, 2.0), C_FENCE)
			_visual_box(grille.get_node("Mesh"), Vector3(-0.12, -0.2, 0), Vector3(0.06, 0.15, 0.5), Color(0.8, 0.75, 0.2)).name = "Chain"
		1:
			var door := _add_scripted_obstacle(KeycardDoorScript.new(), "strongroom", "StrongroomDoor",
				door_at, Vector3(0.25, 3, 2.0), C_STEEL)
			door.lock_name = "strongroom"
		_:
			# On a time lock tonight: the door stays shut, and the drill goes
			# through the old brick beside it. (Like any shut door, not baked into
			# the navmesh.)
			_box(self, "StrongroomDoor", door_at, Vector3(0.35, 3, 2.0), C_STEEL)
			_add_drill_wall("strongroom", "StrongroomWall", Vector3(3, b, DRILL_Z), false, 1.8)
	_add_restricted(AABB(Vector3(-10, b - 1, -28), Vector3(22, 3, 14)))

	# The strongroom: velvet trays of the best pieces (the private stairs come
	# down in its north-east corner).
	_furnish(_box(_nav, "TrayW", Vector3(5.5, b + 0.45, -14.75), Vector3(2.4, 0.9, 0.8), C_VELVET), "kit_display_base")
	_furnish(_box(_nav, "TrayE", Vector3(9.0, b + 0.45, -14.75), Vector3(2.4, 0.9, 0.8), C_VELVET), "kit_display_base")
	_furnish(_box(_nav, "TrayN", Vector3(11.3, b + 0.45, -17.5), Vector3(0.8, 0.9, 2.4), C_VELVET), "kit_display_base")
	var spots: Array[Vector3] = [Vector3(4.9, b + 1.15, -14.75), Vector3(9.6, b + 1.15, -14.75), Vector3(11.3, b + 1.15, -18.2)]
	for i in spots.size():
		_add_loot("Strong%d" % i, spots[i], STRONG_VALUES[i], "jewelry", true)

	# The hall and the passage: old cellar clutter, the boiler.
	_box(_nav, "Boiler", Vector3(-8.2, b + 1.2, -15.6), Vector3(2.4, 2.4, 2.4), Color(0.55, 0.22, 0.16))
	_furnish(_box(_nav, "CellarCrate1", Vector3(-4.0, b + 0.6, -14.9), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	_furnish(_box(_nav, "CellarCrate2", Vector3(10.6, b + 0.6, -27.1), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	_furnish(_box(_nav, "CellarShelves", Vector3(-6.5, b + 1.0, -27.45), Vector3(4.0, 2.0, 0.6), C_PROP), "kit_shelves_stocked")
	_add_prop("MopBucket", Vector3(-1.0, b, -14.6), Vector3(0.45, 0.6, 0.45), Color(0.65, 0.6, 0.2), PI)
	_visual_box(self, Vector3(1, b + 3.1, -23.0), Vector3(22, 0.25, 0.25), C_STEEL)  # pipes along the passage


# --- The roof (storey 2) --------------------------------------------------------------

func _build_roof() -> void:
	var u := UP
	_add_roof("Roof", AABB(Vector3(-10, u, -18), Vector3(20, 1, 14)), [HOLE_HATCH])
	_add_roof("RoofBack", AABB(Vector3(-10, u, -23), Vector3(22, 1, 5)), [HOLE_HATCH])
	_add_roof("RoofTailor", AABB(Vector3(-22, u, -18), Vector3(12, 1, 14)), [HOLE_TERRACE])
	# The roof hatch over the manager's office: a padlocked steel lid on the
	# stair's head. Guards don't path through it (it's a lid, not a door).
	var c := HOLE_HATCH.get_center()
	_add_scripted_obstacle(HatchScript.new(), "roof_hatch", "RoofHatch", Vector3(c.x, TOP - 0.06, c.z),
		Vector3(HOLE_HATCH.size.x, 0.12, HOLE_HATCH.size.z), C_STEEL)
	_nav_block(Vector3(c.x, UP + 1.6, c.z), Vector2(HOLE_HATCH.size.x, HOLE_HATCH.size.z))
	# Parapets round the edge; the fire escape's top landing comes in at x 12, z -21..-18.
	_add_parapet(Vector3(-22, u, -4), Vector3(10, u, -4))
	_add_parapet(Vector3(-22, u, -18), Vector3(-22, u, -4))
	_add_parapet(Vector3(-22, u, -18), Vector3(-10, u, -18))
	_add_parapet(Vector3(-10, u, -23), Vector3(-10, u, -18))
	_add_parapet(Vector3(-10, u, -23), Vector3(12, u, -23))
	_add_parapet(Vector3(12, u, -23), Vector3(12, u, -21))
	_add_parapet(Vector3(10, u, -18), Vector3(10, u, -4))
	_add_parapet(Vector3(10, u, -18), Vector3(11.85, u, -18))
	# Round the tailor's stair head (its north end open).
	var t := TOP
	_add_railing(Vector3(-11.86, t, -11.2), Vector3(-11.86, t, -6.0))
	_add_railing(Vector3(-10.14, t, -11.2), Vector3(-10.14, t, -6.0))
	_add_railing(Vector3(-11.8, t, -5.94), Vector3(-10.2, t, -5.94))
	# The shop's sign along the front (the landmark from the street), air units to hide behind.
	for x in [-3.6, 3.6]:
		_box(_nav, "SignPost", Vector3(x, t + 1.0, -4.5), Vector3(0.2, 2.0, 0.2), C_STEEL)
	_visual_box(self, Vector3(0, t + 1.6, -4.5), Vector3(8.0, 1.2, 0.12), Color(0.08, 0.1, 0.16))
	var sign := Label3D.new()
	sign.name = "RoofSign"
	sign.text = "Lumière Jewellers"  # i18n-ignore (a translation key: extracted via display_name())
	sign.font_size = 96
	sign.outline_size = 12
	sign.pixel_size = 0.008
	sign.modulate = Storefront.GOLD
	sign.position = _m(Vector3(0, t + 1.6, -4.42))
	add_child(sign)
	for p in [Vector3(-3, t, -14), Vector3(4, t, -9), Vector3(-17, t, -14)]:
		_box(_nav, "AirUnit", p + Vector3(0, 0.7, 0), Vector3(2.4, 1.4, 1.6), C_STEEL)
	_add_restricted(AABB(Vector3(-22, t - 1, -23), Vector3(38, 3, 19)))


# --- Next door: the tailor's (public shop, back room, flat upstairs) -------------------

func _build_tailor() -> void:
	_next_building()
	_floor(Vector3(-16, 0.01, -11), Vector3(12, 0.02, 14), Color(0.4, 0.36, 0.3), "tile")
	_wall_x(-4, -22, -17)  # the shop door, x -17..-15, on the street
	_wall_x(-4, -15, -10)
	_wall_z(-22, -18, -4)
	_wall_x(-18, -22, -10)
	_wall_x(-12, -22, -14.2)  # the back room's doorway, x -14.2..-12.2
	_wall_x(-12, -12.2, -10)
	Storefront.add_entrance(self, Vector3(-16, 0, -4), Vector3.BACK, 2.0, "Fitwell & Sons, Tailors")
	_add_restricted(AABB(Vector3(-22, -1, -18), Vector3(12, 5, 6)))
	# The shop: a counter, rails of suits, mannequins (knock them over: noise).
	_furnish(_box(_nav, "TailorCounter", Vector3(-20.9, 0.55, -8.0), Vector3(1.0, 1.1, 4.0), C_PROP), "kit_bank_counter", PI / 2)
	_box(_nav, "SuitRail", Vector3(-16.5, 0.8, -10.9), Vector3(4.0, 1.6, 0.5), C_TAILOR)
	_add_prop("Mannequin1", Vector3(-12.0, 0, -6.0), Vector3(0.5, 1.8, 0.4), Color(0.85, 0.8, 0.72), PI / 2)
	_add_prop("Mannequin2", Vector3(-19.5, 0, -5.2), Vector3(0.5, 1.8, 0.4), Color(0.85, 0.8, 0.72), -PI / 2)
	# The back room: the cutting table, bolts of cloth, the stairs up to the flat.
	_furnish(_box(_nav, "CuttingTable", Vector3(-17.0, 0.5, -14.0), Vector3(2.4, 1.0, 1.2), C_PROP), "kit_bank_desk")
	_furnish(_box(_nav, "ClothShelves", Vector3(-21.5, 1.0, -14.5), Vector3(0.6, 2.0, 3.0), C_PROP), "kit_shelves_stocked")
	_add_stairs("TailorStairs", TAILOR[0], TAILOR[1], 1.6)
	_add_railing(Vector3(-15.0, 0, -16.14), Vector3(-17.5, 0, -16.14))

	# The flat upstairs: home, and the way on to the roof.
	var u := UP
	_next_building()
	_slab("TailorFlat", AABB(Vector3(-22, u, -18), Vector3(12, 1, 14)), [HOLE_TAILOR])
	_floor_cut(Rect2(-22, -18, 12, 14), u, [_rect(HOLE_TAILOR)], Color(0.45, 0.35, 0.3), "carpet")
	_wall_x(-4, -22, -10, true, u)
	_wall_z(-22, -18, -4, true, u)
	_wall_x(-18, -22, -10, true, u)
	_add_railing(Vector3(-20.2, u, -16.14), Vector3(-15.0, u, -16.14))
	_add_railing(Vector3(-14.94, u, -17.8), Vector3(-14.94, u, -16.2))
	_add_stairs("TerraceStairs", TERRACE[0], TERRACE[1], 1.6)
	_box(_nav, "Bed", Vector3(-20.6, u + 0.3, -6.5), Vector3(1.6, 0.6, 2.2), Color(0.6, 0.55, 0.7))
	_furnish(_box(_nav, "FlatTable", Vector3(-16.0, u + 0.4, -9.0), Vector3(1.2, 0.8, 1.2), Color(0.5, 0.36, 0.25)), "kit_cafe_table")
	_furnish(_box(_nav, "Wardrobe", Vector3(-21.5, u + 1.0, -12.0), Vector3(0.6, 2.0, 2.4), C_WOOD), "kit_lockers")
	_add_prop("DressForm", Vector3(-14.0, u, -12.5), Vector3(0.5, 1.6, 0.4), Color(0.85, 0.8, 0.72), 0.0)


# --- Outdoors: the side street, the rear lane, the west alley -------------------------

func _build_outside() -> void:
	_next_building()
	_wall_z(16, -28, 0, false)
	_wall_x(-28, -26, 16, false)
	_wall_z(-26, -28, 0, false)
	# The rear lane: the cellar hatch (a padlocked lid over the stairs down), bins.
	_add_stairs("CellarStairs", CELLAR[0], CELLAR[1], 1.4)
	var hole := ground_holes()[2]
	var c := hole.get_center()
	_add_scripted_obstacle(HatchScript.new(), "cellar_hatch", "CellarHatch", Vector3(c.x, -0.06, c.y),
		Vector3(hole.size.x, 0.12, hole.size.y), C_STEEL)
	_nav_block(Vector3(c.x, -1.6, c.y), hole.size)
	_box(_nav, "Dumpster", Vector3(-4.0, 0.7, -27.1), Vector3(2.2, 1.4, 1.4), Color(0.2, 0.35, 0.25))
	_box(_nav, "Dumpster", Vector3(-18.0, 0.7, -27.1), Vector3(2.2, 1.4, 1.4), Color(0.2, 0.35, 0.25))
	_furnish(_box(_nav, "LaneCrate", Vector3(-14.0, 0.6, -19.0), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	# The lane and the tailor's yard behind the shops are private.
	_add_restricted(AABB(Vector3(-26, -1, -28), Vector3(42, 4, 5)))
	_add_restricted(AABB(Vector3(-22, -1, -23), Vector3(12, 4, 5)))
	# The fire escape up the side street: a flight to a landing at the first
	# floor, a second flight to a top landing by the roof's edge (x 12, z -21..-18).
	_add_stairs("FireStairs1", FIRE_1[0], FIRE_1[1], 1.6)
	_slab("FireLanding", AABB(Vector3(11.9, UP, -12), Vector3(4.1, 1, 3)))
	_add_stairs("FireStairs2", FIRE_2[0], FIRE_2[1], 1.6)
	_slab("FireTop", AABB(Vector3(12.0, TOP, -21), Vector3(2.4, 1, 3)))
	var u := UP
	_add_railing(Vector3(15.94, u, -12), Vector3(15.94, u, -9))
	_add_railing(Vector3(13.8, u, -11.94), Vector3(16, u, -11.94))
	_add_railing(Vector3(11.9, u, -9.06), Vector3(14.2, u, -9.06))
	_add_railing(Vector3(11.96, u, -12), Vector3(11.96, u, -9))
	_add_railing(Vector3(14.34, TOP, -21), Vector3(14.34, TOP, -18))
	_add_railing(Vector3(12.0, TOP, -20.94), Vector3(14.4, TOP, -20.94))
	_add_restricted(AABB(Vector3(12, u - 1, -21), Vector3(4, 3, 12)))


# --- People and cameras ---------------------------------------------------------------

func _build_people() -> void:
	# The shop floor's guard: the showroom and the stock room (two patrol routes, #81).
	if choice("guards", 2) == 0:
		_add_guard("GuardShop", [Vector3(-8, 0, -6.6), Vector3(8, 0, -8.5), Vector3(-5, 0, -11), Vector3(-5, 0, -15),
			Vector3(-8, 0, -15), Vector3(-5, 0, -11)])
	else:
		_add_guard("GuardShop", [Vector3(8, 0, -5.5), Vector3(-8, 0, -8.5), Vector3(-5, 0, -11), Vector3(-8, 0, -16),
			Vector3(-3, 0, -16), Vector3(-5, 0, -11)])
	# Upstairs: the stock landing and both ends of the workshop (he crosses its
	# north side, so the showroom below isn't under his feet all the time).
	_add_guard("GuardUpper", [Vector3(-5, UP, -16), Vector3(-5, UP, -11), Vector3(-7.5, UP, -8.5), Vector3(-7.5, UP, -6.6),
		Vector3(-5, UP, -11), Vector3(7, UP, -11), Vector3(7.2, UP, -6.4), Vector3(7, UP, -11)])
	# Variant (#259): the third post. The basement (the strongroom's door), the
	# roof (the hatch), or the rear lane and the side street (the cellar hatch,
	# the fire escape's foot).
	match choice("posts", 3):
		0:
			_add_guard("GuardBasement", [Vector3(-4, DOWN, -18.5), Vector3(1.5, DOWN, -18.5), Vector3(1.5, DOWN, -26.5),
				Vector3(-8.5, DOWN, -26.5), Vector3(-8.5, DOWN, -18.5)])
		1:
			_add_guard("GuardRoof", [Vector3(-6, TOP, -8), Vector3(6, TOP, -6.5), Vector3(6, TOP, -21), Vector3(-6, TOP, -21)])
		_:
			_add_guard("GuardLane", [Vector3(13.5, 0, -24.0), Vector3(-24, 0, -24.0), Vector3(13.5, 0, -24.0), Vector3(13.5, 0, -14)])

	# Cameras: the front door from the side street, the showroom, the workshop,
	# the strongroom's door, and the rear lane (the cellar hatch).
	_add_camera("CamFront", Vector3(14.5, 3.0, -14.0), deg_to_rad(140))
	_add_camera("CamShowroom", Vector3(-9.6, 3.0, -11.6), deg_to_rad(-120))
	_add_camera("CamWorkshop", Vector3(9.6, UP + 3.0, -11.6), deg_to_rad(115))
	_add_camera("CamStrongroom", Vector3(-9.6, DOWN + 3.0, -14.4), deg_to_rad(-82))
	_add_camera("CamLane", Vector3(15.6, 3.0, -27.6), deg_to_rad(100))

	# Civilians (#54): clerks and customers in the showroom, a window-shopper on
	# the side street, the tailor next door (last: never the shop's phone carrier).
	_add_civilian("Clerk1", Vector3(-3, 0, -5.4), [Vector3(3, 0, -5.4)], Color(0.15, 0.15, 0.2), true)
	_add_civilian("Clerk2", Vector3(8, 0, -6.6), [Vector3(4, 0, -8.8)], Color(0.15, 0.15, 0.2), true)
	_add_civilian("Customer1", Vector3(-8, 0, -8.5), [Vector3(-3, 0, -8.8), Vector3(-8, 0, -11)], Color(0.6, 0.35, 0.4))
	_add_civilian("Customer2", Vector3(3, 0, -9), [Vector3(8.5, 0, -11), Vector3(3, 0, -11.2)], Color(0.4, 0.5, 0.35))
	_add_civilian("Customer3", Vector3(-2.5, 0, -11.2), [Vector3(2.5, 0, -6), Vector3(-2.5, 0, -6.2)], Color(0.55, 0.5, 0.3))
	_add_civilian("Shopper1", Vector3(12.5, 0, -13), [Vector3(13, 0, -6)], Color(0.45, 0.35, 0.5))
	# (Not staff: he carries no badge, so nobody clones the jewellers' doors off him.)
	_add_civilian("Tailor", Vector3(-18.5, 0, -7.0), [Vector3(-13.5, 0, -8.5), Vector3(-17.5, 0, -10.0)], Color(0.3, 0.3, 0.38))
	neighbours.append(civilians[-1])

	# The manager: a keyholder who opens the safe when escorted there (teller.gd).
	manager = TellerScript.new()
	manager.name = "Manager"
	manager.heist = heist
	manager.interact_id = "manager"
	manager.role_name = "manager"
	manager.open_time = 15.0
	manager.alarm_text = "The manager hit the panic button!"
	manager.opens = obstacles["safe"]
	manager.color = Color(0.2, 0.2, 0.25)
	manager.position = _m(Vector3(6.5, 0, -14.5))
	add_child(manager)
	keyholder = manager


func _fence_x(z: float, x1: float, x2: float) -> void:
	_box(_nav, "Fence", Vector3((x1 + x2) / 2, 1.25, z), Vector3(absf(x2 - x1), 2.5, 0.15), C_FENCE)


## A visual floor over `rect` (unmirrored x/z) at height `y`, cut round `holes`.
func _floor_cut(rect: Rect2, y: float, holes: Array[Rect2], color: Color, surface: String) -> void:
	for r in cut_rects(rect, holes):
		var c := r.get_center()
		_floor(Vector3(c.x, y + 0.01, c.y), Vector3(r.size.x, 0.02, r.size.y), color, surface)


## An opening's x/z rect.
static func _rect(a: AABB) -> Rect2:
	return Rect2(a.position.x, a.position.z, a.size.x, a.size.z)


# --- Ways in (#259) -------------------------------------------------------------------

## From the manager's office (just inside, by the roof stair's foot) down his
## private stairs to the strongroom: the end of the ways in from upstairs. Unmirrored.
const OFFICE_TO_STRONGROOM: Array = [
	Vector3(2.6, UP, -12.7), Vector3(2.6, UP, -20.6), Vector3(11, UP, -20.6), Vector3(11, UP, -22.1),
	Vector3(9.8, UP, -22.1), Vector3(4.6, 0, -22.1), Vector3(3.6, 0, -22.1), Vector3(3.6, 0, -20.55),
	Vector3(4.6, 0, -20.55), Vector3(9.8, DOWN, -20.55), Vector3(10.8, DOWN, -20.55), Vector3(10.4, DOWN, -19.3),
	Vector3(6.5, DOWN, -16.0),
]
## Where the drill goes through the strongroom's wall on a time-lock night (z).
const DRILL_Z := -21.5


## From the back stairs' foot in the basement hall into the strongroom, by
## its door or (time lock) through the drilled wall. Unmirrored.
func _into_strongroom() -> Array:
	if strongroom_lock() == 2:
		return [Vector3(1.5, DOWN, DRILL_Z), Vector3(4.2, DOWN, DRILL_Z), Vector3(6.5, DOWN, -16.0)]
	return [Vector3(1.5, DOWN, -16.1), Vector3(5.0, DOWN, -16.1), Vector3(6.5, DOWN, -16.0)]


## The ways in (#259): the classic back gate and smash-and-grab on the shop
## floor; to the strongroom through the tailor's or the cellar hatch (its own
## lock), or from the manager's office (the roof hatch, or a borrowed badge
## upstairs) down his private stairs. Unmirrored.
func approaches() -> Array[Dictionary]:
	var street := Vector3(0, 0, 3)
	var strong: Array[String] = ["strongroom"]
	var tailor: Array = [street, Vector3(-16, 0, 3), Vector3(-16, 0, -6), Vector3(-13.2, 0, -10), Vector3(-13.2, 0, -13),
		Vector3(-11.0, 0, -15.5), Vector3(-8.5, 0, -15.5), Vector3(-8.4, 0, -17.2), Vector3(-8.4, 0, -19.2),
		Vector3(-8.4, 0, -22.1), BACK_DOWN[1], BACK_DOWN[0], Vector3(1.5, DOWN, -22.1)]
	tailor.append_array(_into_strongroom())
	var cellar: Array = [street, Vector3(13, 0, 3), Vector3(13, 0, -25.5), CELLAR[1], CELLAR[0], Vector3(1.5, DOWN, -25.5),
		Vector3(1.5, DOWN, -22.1)]
	cellar.append_array(_into_strongroom())
	var roof: Array = [street, Vector3(15, 0, 3), FIRE_1[0], FIRE_1[1], Vector3(15, UP, -10.5), Vector3(13, UP, -10.5),
		FIRE_2[0], FIRE_2[1], Vector3(13, TOP, -19.6), Vector3(1.0, TOP, -19.6), ROOF_STAIR[1], ROOF_STAIR[0],
		Vector3(1.0, UP, -12.6)]
	roof.append_array(OFFICE_TO_STRONGROOM)
	# Social: unmasked in at the front door with the customers, up whichever
	# staff stair is open, and the manager's door on a cloned badge.
	var social: Array = [street, Vector3(11.5, 0, 3), Vector3(11.5, 0, -10), Vector3(8.5, 0, -10)]
	var social_gates: Array[String] = ["manager_door"]
	if locked_stair() == 0:  # the front stairs are open
		social.append_array([Vector3(7.5, 0, -8.5), Vector3(-9.2, 0, -8.5), Vector3(-9.2, 0, -4.95), FRONT[0], FRONT[1], Vector3(-1.0, UP, -6.5),
			Vector3(-1.0, UP, -10.8), Vector3(5.0, UP, -10.8)])
	else:  # the back stairs: through the stock room and the back hall
		social.append_array([Vector3(7.5, 0, -11.4), Vector3(-5, 0, -11.4), Vector3(-5, 0, -13), Vector3(-8.4, 0, -17.2),
			Vector3(-8.4, 0, -20.55), BACK_UP[0], BACK_UP[1], Vector3(-1.0, UP, -20.55), Vector3(-1.6, UP, -19.4),
			Vector3(-2.6, UP, -13.0), Vector3(-5.0, UP, -13.0), Vector3(-5.0, UP, -10.8), Vector3(5.0, UP, -10.8)])
	social.append(Vector3(5.0, UP, -13.0))
	social.append_array(OFFICE_TO_STRONGROOM)
	return [
		{"id": "back_gate", "name": "Back gate to the cases", "kind": "quiet", "gates": ["gate"],
			"path": [street, Vector3(0, 0, -2), Vector3(0, 0, -6.3)]},
		{"id": "tailor", "name": "Through the tailor's", "kind": "quiet", "gates": ["tailor_wall"] + strong, "path": tailor},
		{"id": "roof", "name": "Roof hatch to the strongroom", "kind": "quiet", "gates": ["roof_hatch"], "path": roof},
		{"id": "cellar", "name": "Rear-lane cellar hatch", "kind": "quiet", "gates": ["cellar_hatch"] + strong, "path": cellar},
		{"id": "smash", "name": "Smash-and-grab", "kind": "loud", "gates": [],
			"path": [street, Vector3(12, 0, 3), Vector3(12, 0, -10), Vector3(8.5, 0, -10), Vector3(6, 0, -8.5)]},
		{"id": "upstairs", "name": "Upstairs on a borrowed badge", "kind": "social", "gates": social_gates, "path": social},
	]
