class_name CasinoLevel
extends Level
## The Golden Ace: the third target (#82), expanded into a big map (#259, big
## maps spec §3 + revision 2): four storeys and five ways in (approaches()).
## Crowded and watched: civilians on the floor, keycard doors, lasers in the
## count room; now a hotel, a high-roller salon over the cage, a basement
## reserve and a parking structure up to the count room's roof.
## Rules: docs/superpowers/specs/2026-11-29-content-complete-design.md
##
## The casino x -17..17, z -24..0 (north is -z), exactly as it always was; the
## hotel west of it (x -30..-17), the kitchen behind the hotel, the service yard
## behind the casino, the parking structure east (x 17..32). Outdoors: the west
## alley and the rear lane (a loop round the back to the parking).
##
## Ground floor (storey 0) (K: keycard door, G: chained gate, dw: doorway):
##        x=-36  -30      -17         -6    1             17        32
##   z=-44 . . . . . . . . . rear lane . . . . . . . . . . . . . . . +
##   z=-34 . alley +--G----------------+ . . service yard . . +---  |
##         .       | kitchen [stairs down]  (the reserve is   :park |
##   z=-24 .       +--K------+---------+-----+--- under here) :ing  |
##         .       | hotel   | security| staff | COUNT ROOM    : up |
##         .       | lobby   | office  | room  | ~~ lasers ~~  : ramp
##         .       | [grand  |  [panel]|[stair]|               : down
##   z=-14 .       |  stairs]+--dw-----+--dw---+--K--+---------: ramp
##         .       |        arch  gaming floor      | CASH CAGE:    |
##         .       |         (atrium over the middle)K [stair] :    |
##   z=0   .       +-door----+-staff door-[entrance]+----------+-valet
##                                [green zone] [VAN]
##
## Upstairs (storey 1): the hotel corridor and a suite (the grand stairs come up
## here; the hotel's service stair goes on to the roof), the balcony round the
## atrium over the gaming floor, the high-roller salon over the cage (keycard;
## its private stair goes down into the cage), the eye in the sky (surveillance)
## and the staff corridor (the staff stair from the staff room; a door out to
## the terrace). The terrace is the count room's roof, with a skylight into it,
## and joins the parking structure's upper deck.
## Basement (storey -1): the service tunnel (the kitchen stairs come down into
## it), the reserve (the house's chips, under the count room) and the valet
## garage (the parking's down ramp).
## Roof (storey 2): the helipad over the hotel, the AC plant, the glass dome
## over the atrium; the hotel's service stair and the parking's fire stair.

const TellerScript := preload("res://scripts/gameplay/teller.gd")
const KeycardDoorScript := preload("res://scripts/gameplay/obstacles/keycard_door.gd")
const ChainedGateScript := preload("res://scripts/gameplay/obstacles/chained_gate.gd")

## Floor heights: the basement, upstairs and the roof.
const DOWN := -Storey.HEIGHT
const UP := Storey.HEIGHT
const TOP := 2.0 * Storey.HEIGHT

## Job brief shown at staging. Never names a tool.
const BRIEF: Array[String] = [
	"CAGE — keycard access",
	"COUNT ROOM — keycard, then lasers; a skylight above",
	"FLOOR — crowded and watched from the balcony",
	"STAFF DOOR — keyed lock",
	"STAFF — a pit boss with access; the dealers and the valet carry cards",
	"UPSTAIRS — the high-roller salon, right over the cage",
	"BASEMENT — the reserve: the house's own chips",
]
const C_FELT := Color(0.1, 0.4, 0.2)
const C_SLOT := Color(0.55, 0.15, 0.5)
const C_GLASS := Color(0.7, 0.9, 1.0, 0.35)
const C_FENCE := Color(0.5, 0.52, 0.55)
const C_WOOD := Color(0.42, 0.3, 0.22)
const C_CONCRETE := Color(0.4, 0.4, 0.42)
const C_CARPET := Color(0.4, 0.12, 0.14)
const C_VELVET := Color(0.35, 0.12, 0.4)
const C_GOLD := Color(0.85, 0.68, 0.25)
## Each zone's walls and parapets (owner's note, 2026-11-30: give the maps
## character): the casino's warm cream and gold, the hotel's cool grey-blue, the
## kitchen's white tile, the salon's plum, the back of house's grey, the
## basement's concrete, the outside's brick.
const W_CASINO := Color(0.80, 0.70, 0.52)
const W_HOTEL := Color(0.66, 0.70, 0.76)
const W_KITCHEN := Color(0.88, 0.88, 0.84)
const W_SALON := Color(0.52, 0.28, 0.42)
const W_STAFF := Color(0.55, 0.58, 0.64)
const W_BASEMENT := Color(0.42, 0.42, 0.44)
const W_RESERVE := Color(0.36, 0.40, 0.46)
const W_GARAGE := Color(0.50, 0.49, 0.42)
const W_BRICK := Color(0.52, 0.30, 0.24)
const C_MARBLE := Color(0.86, 0.82, 0.74)
const CAGE_VALUE := 2500
const CART_VALUE := 8000
## The reserve's bags: heavy cash, and the long way up.
const RESERVE_VALUE := 4000
## The salon's chips and the odd pocketable: light.
const CHIP_VALUE := 1500

## Stair flights (unmirrored floor points, low end first): every peer builds
## them the same, and approaches() walks them.
const GRAND := [Vector3(-27.6, 0, -4.5), Vector3(-27.6, UP, -10.5)]
const STAFF_UP := [Vector3(0.1, 0, -16.5), Vector3(0.1, UP, -21.7)]
const CAGE_UP := [Vector3(10.4, 0, -13.15), Vector3(15.6, UP, -13.15)]
const KITCHEN_DOWN := [Vector3(-9.8, DOWN, -32.9), Vector3(-15.0, 0, -32.9)]
const ROOF_STAIR := [Vector3(-19.2, UP, -15.5), Vector3(-19.2, TOP, -21.5)]
const RAMP_DOWN := [Vector3(30.4, DOWN, -18.0), Vector3(30.4, 0, -4.0)]
const RAMP_UP := [Vector3(22.3, 0, -4.0), Vector3(22.3, UP, -18.0)]
const FIRE := [Vector3(18.0, UP, -5.5), Vector3(18.0, TOP, -11.5)]

## Openings (unmirrored AABBs on their floor, y = that floor).
const HOLE_GRAND := AABB(Vector3(-28.8, UP, -10.5), Vector3(2.4, 1, 6.0))
const HOLE_STAFF := AABB(Vector3(-0.6, UP, -21.7), Vector3(1.4, 1, 5.2))
const HOLE_CAGE := AABB(Vector3(10.4, UP, -13.85), Vector3(5.2, 1, 1.4))
## The atrium: open from the gaming floor up to the glass dome.
const HOLE_ATRIUM := AABB(Vector3(-13, UP, -10.5), Vector3(18, 1, 7))
const HOLE_DOME := AABB(Vector3(-13, TOP, -10.5), Vector3(18, 1, 7))
## Over the whole roof stair (guards use it: no low headroom at the hole's edge).
const HOLE_ROOF_STAIR := AABB(Vector3(-20.1, TOP, -21.5), Vector3(1.8, 1, 6.0))
const HOLE_RAMP_UP := AABB(Vector3(21.0, UP, -18.0), Vector3(2.6, 1, 14.0))
## Where the count room's skylight can be (choice "skylight", floor points):
## between the lasers and the carts, or by the door (the lasers in between).
const SKY_SPOTS: Array[Vector3] = [Vector3(15.2, 0, -20.8), Vector3(15.2, 0, -16.4)]
## Where the drill goes through the reserve's wall on a time-lock night (x).
const DRILL_X := 12.0

var pit_boss: Node3D


func level_id() -> String:
	return "casino"


func display_name() -> String:
	return I18n.pack("The Golden Ace")  # translated where shown


## The ground, out to the rear lane and past the parking structure.
func ground() -> AABB:
	return AABB(Vector3(-38, -0.5, -46), Vector3(76, 0.5, 65))


## Stair openings in the ground (unmirrored): the kitchen stairs down to the
## service tunnel, and the parking's ramp down to the valet garage.
func ground_holes() -> Array[Rect2]:
	return [Rect2(-15.0, -33.6, 5.2, 1.4), Rect2(29.1, -18.0, 2.6, 14.0)]


## The count room's skylight (a layout option): 0 between the lasers and the
## carts, 1 by the door (the lasers still in the way).
func skylight_spot() -> Vector3:
	return SKY_SPOTS[choice("skylight", SKY_SPOTS.size())]


## The reserve's lock (a layout option): 0 a badge door, 1 a door on a time lock
## (the drill goes through the wall beside it), 2 a chained grille.
func reserve_lock() -> int:
	return choice("reserve", 3)


## The job (#227), one per storey: past the lasers in the count room, the
## high-roller salon upstairs, the reserve in the basement and the helipad.
func jobs() -> Array[Dictionary]:
	return [
		{"id": "chip_plates", "name": "Chip plates", "where": "count room", "kind": "item",
			"pos": _m(Vector3(14, 0.25, -22)), "value": 0, "light": true},
		{"id": "marker", "name": "The high-roller's marker", "where": "the high-roller salon, upstairs", "kind": "item",
			"pos": _m(Vector3(14.0, UP + 1.15, -7.3)), "value": 0, "light": true},
		{"id": "cage_ledger", "name": "The cage ledger", "where": "the reserve, in the basement", "kind": "item",
			"pos": _m(Vector3(8, DOWN + 1.15, -24.5)), "value": 0, "light": true},
		{"id": "rigged_deck", "name": "The rigged deck", "where": "the helipad, on the roof", "kind": "item",
			"pos": _m(Vector3(-24, TOP + 0.25, -11)), "value": 0, "light": true},
	]


## The police assault (#226): the staff door, the security office and the rear
## lane (the main entrance is too close to the van; the lane comes round by the
## alley, the kitchen's doors stay shut to them).
func police_entries() -> Array[Vector3]:
	return [_m(Vector3(-11, 0, -1.5)), _m(Vector3(-15, 0, -19)), _m(Vector3(-24, 0, -38))]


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
	_build_casino()
	_build_hotel()
	_build_kitchen()
	_build_upstairs()
	_build_terrace()
	_build_roof()
	_build_basement()
	_build_parking()
	_build_outside()
	_build_people()


# --- The casino (storey 0): the rooms it always had -----------------------------------

func _build_casino() -> void:
	var mark := _nav.get_child_count()
	_floor(Vector3(0, 0.01, -12), Vector3(34, 0.02, 24), C_CARPET, "carpet")  # red carpet

	# Outer walls: the staff door (x -12..-10, locked) and the public entrance (x -2..2).
	_wall_x(0, -17, -12)
	_wall_x(0, -10, -2)
	_wall_x(0, 2, 17)
	_add_obstacle("office_door", "StaffDoor", Vector3(-11, 1.5, 0), Vector3(1.8, 3, 0.25), C_WOOD)
	# West: the security office's wall, then the arch into the hotel lobby
	# (z -13.85..-11.25).
	_wall_x(-24, -17, 17)
	_wall_z(-17, -24, -14)
	_wall_z(-17, -11.1, 0)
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
	_build_marquee()

	# The gaming floor: card tables and slot machines (cover). The slots stand
	# along the west wall, clear of the arch to the hotel lobby.
	for p in [Vector3(-12, 0, -5), Vector3(-5, 0, -5), Vector3(-12, 0, -10), Vector3(-5, 0, -10)]:
		_furnish(_box(_nav, "Table", p + Vector3(0, 0.45, 0), Vector3(3, 0.9, 1.6), C_FELT), "kit_card_table")
	for i in 5:
		_furnish(_box(_nav, "Slots", Vector3(-16.4, 0.8, -1.6 - i * 2.1), Vector3(0.8, 1.6, 1.0), C_SLOT), "kit_slot_machine")
	_furnish(_box(_nav, "Bar", Vector3(3.5, 0.55, -12.2), Vector3(5, 1.1, 0.8), C_PROP), "kit_bank_counter")
	# The roulette pit under the chandelier (kit pass: a round table and wheel).
	_box(_nav, "Roulette", Vector3(-0.8, 0.45, -9.5), Vector3(1.8, 0.9, 1.8), C_FELT)
	_visual_box(self, Vector3(-0.8, 0.95, -9.5), Vector3(0.9, 0.1, 0.9), C_GOLD)
	# Casing: the back rooms and the cash cage are staff only (this floor; the
	# rooms over them have their own boxes).
	_add_restricted(AABB(Vector3(-17, -1, -24), Vector3(34, 4, 10)))
	_add_restricted(AABB(Vector3(9, -1, -14), Vector3(8, 4, 14)))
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

	# Loot: the cage (cash bags) and the count carts.
	var cage_spots: Array[Vector3] = [Vector3(11, 0.25, -2), Vector3(14, 0.25, -2), Vector3(11, 0.25, -11), Vector3(14, 0.25, -11)]
	if choice("cage", 2) == 1:  # variant: the bags sit at the back of the cage, clear of its stair
		cage_spots = [Vector3(15.5, 0.25, -11.5), Vector3(12.5, 0.25, -9.5), Vector3(15.5, 0.25, -9), Vector3(15.5, 0.25, -4)]
	for i in cage_spots.size():
		_add_loot("Cage%d" % i, cage_spots[i], CAGE_VALUE, "cage")
	_add_loot("Cart0", Vector3(7, 0.25, -21.5), CART_VALUE, "count")
	_add_loot("Cart1", Vector3(11, 0.25, -21.5), CART_VALUE, "count")

	# Hostage area (#55): the staff room, beside its stair.
	_add_hostage_area(AABB(Vector3(-5.5, -1, -23.5), Vector3(4.5, 4, 9)))

	for pos in [Vector3(-6, 3.3, -7), Vector3(12, 3.3, -7), Vector3(9, 3.3, -19), Vector3(-11, 3.3, -19), Vector3(0, 3.0, 4),
			Vector3(-23, 3.3, -12), Vector3(-18, 3.3, -29), Vector3(-6, UP + 3.3, -1.8), Vector3(13, UP + 3.3, -7),
			Vector3(0, DOWN + 3.0, -32), Vector3(8, DOWN + 3.0, -25), Vector3(25, DOWN + 3.0, -18)]:
		_add_alarm_light(pos)

	# The staff stair: up the staff room's east wall to the staff corridor (its
	# head by the terrace door). A railing on its open side (no walking under
	# its high end).
	_add_stairs("StaffStairs", STAFF_UP[0], STAFF_UP[1], 1.4)
	_add_railing(Vector3(-0.66, 0, -21.7), Vector3(-0.66, 0, -18.5))
	# The cashier's stair: up the cage's north wall to the high-roller salon.
	_add_stairs("CageStairs", CAGE_UP[0], CAGE_UP[1], 1.4)
	_add_railing(Vector3(12.4, 0, -12.39), Vector3(15.6, 0, -12.39))
	_tint(mark, W_CASINO)


## The grand entrance: a marquee canopy on four columns over the doors, the
## name in lights on its fascia, a red carpet out to the kerb. Visual, but for
## the columns (kit pass: round columns, a curved canopy, bulb lights).
func _build_marquee() -> void:
	_visual_box(self, Vector3(0, 3.15, 1.3), Vector3(9.0, 0.25, 2.6), Color(0.12, 0.08, 0.1))
	_visual_box(self, Vector3(0, 3.15, 2.62), Vector3(9.2, 0.7, 0.08), C_GOLD)
	for x in [-4.2, -1.6, 1.6, 4.2]:
		_box(_nav, "MarqueeColumn", Vector3(x, 1.5, 2.2), Vector3(0.4, 3.0, 0.4), C_GOLD)
	for x in [-2.15, 2.15]:
		_visual_box(self, Vector3(x, 1.5, 0.18), Vector3(0.14, 3.0, 0.06), C_GOLD)  # the door frame
	_visual_box(self, Vector3(0, 0.015, 1.3), Vector3(2.2, 0.02, 2.6), C_CARPET)  # the red carpet
	var name_sign := Label3D.new()
	name_sign.name = "MarqueeName"
	name_sign.text = "The Golden Ace"  # i18n-ignore (a translation key: extracted via display_name())
	name_sign.font_size = 72
	name_sign.outline_size = 10
	name_sign.pixel_size = 0.008
	name_sign.modulate = Color(1.0, 0.95, 0.8)
	name_sign.position = _m(Vector3(0, 3.15, 2.68))
	add_child(name_sign)


## Paint the walls and parapets built since child `from` of the navmesh region.
func _tint(from: int, color: Color) -> void:
	for i in range(from, _nav.get_child_count()):
		var body := _nav.get_child(i)
		var n := String(body.name)
		if n.begins_with("Wall") or n.begins_with("Parapet"):
			for m in body.get_children():
				if m is MeshInstance3D:
					(m as MeshInstance3D).material_override = _mat(color)


# --- The hotel lobby (storey 0) -------------------------------------------------------

## The public way upstairs: the grand stairs to the hotel corridor and the
## balcony. An arch into the gaming floor; a badge door into the kitchen.
func _build_hotel() -> void:
	var mark := _nav.get_child_count()
	_floor(Vector3(-23.5, 0.01, -13.25), Vector3(13, 0.02, 21.5), C_MARBLE, "tile")
	_visual_box(self, Vector3(-22.5, 0.025, -9.5), Vector3(4.0, 0.02, 4.0), C_GOLD)  # the inlay under the sofas
	# The front is set back 2.5 m: the floor above overhangs a covered drop-off
	# (the porte-cochere) on two columns. The hotel door is x -26..-22.
	_wall_x(-2.5, -30, -26)
	_wall_x(-2.5, -22, -17)
	_wall_z(-30, -24, -2.5)
	for x in [-29.3, -18.0]:
		_box(_nav, "PorchColumn", Vector3(x, 1.75, -0.4), Vector3(0.5, 3.5, 0.5), W_HOTEL)
	_visual_box(self, Vector3(-23.5, 0.012, -1.25), Vector3(13, 0.02, 2.5), Color(0.3, 0.3, 0.32))  # its paving
	# The north wall: the kitchen's service door (x -21..-19).
	_wall_x(-24, -30, -21)
	_wall_x(-24, -19, -17)
	var service := _add_scripted_obstacle(KeycardDoorScript.new(), "service_door", "ServiceDoor",
		Vector3(-20, 1.5, -24), Vector3(1.8, 3, 0.25), C_WOOD)
	service.lock_name = "kitchen door"
	Storefront.add_entrance(self, Vector3(-24, 0, -2.5), Vector3.BACK, 4.0, "The Golden Ace Hotel")
	# Reception (its back is staff only), sofas, the lifts (out of order: greybox).
	_furnish(_box(_nav, "Reception", Vector3(-21.5, 0.55, -17.0), Vector3(5.0, 1.1, 0.8), C_PROP), "kit_bank_counter", 0.0)
	_add_restricted(AABB(Vector3(-24, -1, -24), Vector3(7, 4, 6.6)))
	_box(_nav, "LobbySofa", Vector3(-22.5, 0.4, -7.5), Vector3(2.6, 0.8, 0.9), C_VELVET)
	_box(_nav, "LobbySofa", Vector3(-22.5, 0.4, -11.5), Vector3(2.6, 0.8, 0.9), C_VELVET)
	_furnish(_box(_nav, "LobbyTable", Vector3(-22.5, 0.4, -9.5), Vector3(1.2, 0.8, 1.2), C_WOOD), "kit_cafe_table")
	for x in [-28.6, -26.4]:
		_visual_box(self, Vector3(x, 1.2, -23.82), Vector3(1.4, 2.4, 0.04), C_STEEL)  # lift doors
	# The grand stairs up the lobby's west side; a railing under their high end.
	_add_stairs("GrandStairs", GRAND[0], GRAND[1], 2.4)
	_add_railing(Vector3(-26.34, 0, -10.5), Vector3(-26.34, 0, -7.0))
	_tint(mark, W_HOTEL)


# --- The kitchen (storey 0) -----------------------------------------------------------

## Behind the hotel: the loading door on the rear lane (chained), the badge door
## to the lobby, and the service stairs down to the tunnel.
func _build_kitchen() -> void:
	_next_building()
	var mark := _nav.get_child_count()
	_floor_cut(Rect2(-30, -34, 24, 10), 0.0, [ground_holes()[0]], Color(0.75, 0.75, 0.72), "tile")
	_wall_z(-30, -34, -24)
	_wall_x(-34, -30, -22)
	_wall_x(-34, -20, -6)
	_wall_z(-6, -34, -24)
	var gate := _add_scripted_obstacle(ChainedGateScript.new(), "kitchen_gate", "KitchenGate",
		Vector3(-21, 1.5, -34), Vector3(2.0, 3.0, 0.15), Color(0.35, 0.36, 0.4))
	_visual_box(gate.get_node("Mesh"), Vector3(0, -0.3, 0.1), Vector3(0.5, 0.15, 0.06), Color(0.8, 0.75, 0.2)).name = "Chain"
	_add_restricted(AABB(Vector3(-30, -1, -34), Vector3(24, 4, 10)))
	# The cooking lines and the pass (cover), clear of the way from the loading
	# door to the stairs.
	_box(_nav, "Range", Vector3(-25, 0.5, -29), Vector3(6, 1.0, 1.2), C_STEEL)
	_box(_nav, "Range", Vector3(-13, 0.5, -28.5), Vector3(6, 1.0, 1.2), C_STEEL)
	_box(_nav, "PrepTable", Vector3(-20, 0.45, -26.2), Vector3(3.0, 0.9, 1.0), C_STEEL)
	_furnish(_box(_nav, "PantryShelves", Vector3(-29.4, 1.0, -30.5), Vector3(0.6, 2.0, 4.0), C_PROP), "kit_shelves_stocked")
	_add_prop("StockPot", Vector3(-8.0, 0, -26.0), Vector3(0.6, 0.7, 0.6), C_STEEL, PI)
	# The service stairs down, along the north wall; railings round the opening.
	_add_stairs("KitchenStairs", KITCHEN_DOWN[0], KITCHEN_DOWN[1], 1.4)
	_add_railing(Vector3(-15.0, 0, -32.14), Vector3(-9.8, 0, -32.14))
	_add_railing(Vector3(-9.74, 0, -33.6), Vector3(-9.74, 0, -32.2))
	_tint(mark, W_KITCHEN)


# --- Upstairs (storey 1) --------------------------------------------------------------

func _build_upstairs() -> void:
	var u := UP
	# The hotel wing, the eye in the sky and the staff corridor (one building:
	# the terrace east of them keeps its sky).
	_next_building()
	var mark := _nav.get_child_count()
	_slab("HotelUpper", AABB(Vector3(-30, u, -24), Vector3(13, 1, 24)), [HOLE_GRAND])
	_floor_cut(Rect2(-30, -24, 13, 24), u, [_rect(HOLE_GRAND)], Color(0.3, 0.12, 0.2), "carpet")
	_wall_x(0, -30, -17, true, u)
	_wall_z(-30, -24, 0, true, u)
	_wall_x(-24, -30, 1, true, u)
	# Hotel | balcony: a doorway (z -5.85..-3.55); hotel | the eye in the sky: solid.
	_wall_z(-17, -24, -6, true, u)
	_wall_z(-17, -3.4, 0, true, u)
	# Round the grand stairs' opening (its north end, the top, stays open).
	_add_railing(Vector3(-26.34, u, -10.5), Vector3(-26.34, u, -4.5))
	_add_railing(Vector3(-28.86, u, -10.5), Vector3(-28.86, u, -4.5))
	_add_railing(Vector3(-28.8, u, -4.44), Vector3(-26.4, u, -4.44))
	# Suite 1 (x -30..-23, z -24..-14): a high roller's things, a door on the corridor.
	_wall_x(-14, -30, -23, true, u)
	_wall_z(-23, -24, -17.5, true, u)
	_wall_z(-23, -15.5, -14, true, u)
	_box(_nav, "SuiteBed", Vector3(-27.5, u + 0.3, -20.5), Vector3(2.0, 0.6, 2.4), Color(0.75, 0.7, 0.6))
	_furnish(_box(_nav, "Nightstand", Vector3(-29.3, u + 0.45, -18.6), Vector3(0.8, 0.9, 0.8), C_WOOD), "kit_bank_desk")
	_add_loot("Watch", Vector3(-29.3, u + 1.15, -18.6), 1000, "jewelry", true)
	_add_restricted(AABB(Vector3(-30, u - 1, -24), Vector3(7, 3, 10)))  # a guest's room: not for wandering in
	_add_prop("SuiteLamp", Vector3(-24.0, u, -15.0), Vector3(0.4, 1.5, 0.4), C_GOLD, PI / 2)
	# The hotel's service stair to the roof, in the corridor's north-east corner.
	_add_stairs("RoofStairs", ROOF_STAIR[0], ROOF_STAIR[1], 1.8)
	_add_railing(Vector3(-20.16, u, -21.5), Vector3(-20.16, u, -18.5))
	_add_railing(Vector3(-18.24, u, -21.5), Vector3(-18.24, u, -18.5))
	_visual_box(self, Vector3(-28.5, u + 1.2, -0.18), Vector3(1.4, 2.4, 0.04), C_STEEL)  # the lift, upstairs

	_tint(mark, W_HOTEL)
	mark = _nav.get_child_count()
	# The eye in the sky (x -17..-6): screens, desks, a doorway to the staff corridor.
	_slab("StaffUpper", AABB(Vector3(-17, u, -24), Vector3(18, 1, 10)), [HOLE_STAFF])
	_floor_cut(Rect2(-17, -24, 18, 10), u, [_rect(HOLE_STAFF)], Color(0.3, 0.32, 0.36), "carpet")
	_wall_z(-6, -24, -17, true, u)
	_wall_z(-6, -15, -14, true, u)
	_visual_box(self, Vector3(-11.5, u + 1.9, -23.8), Vector3(9.0, 1.6, 0.06), Color(0.08, 0.2, 0.26))  # the screens
	_furnish(_box(_nav, "WatchDesk", Vector3(-11.5, u + 0.5, -22.2), Vector3(6.0, 1.0, 1.0), C_PROP), "kit_bank_desk")
	_furnish(_box(_nav, "EvidenceDesk", Vector3(-15.8, u + 0.5, -16.5), Vector3(1.2, 1.0, 2.4), C_PROP), "kit_bank_desk")
	_add_loot("Confiscated", Vector3(-15.8, u + 1.15, -16.5), 1200, "chips", true)  # cheats' winnings, bagged
	# The staff corridor (x -6..1): the staff stair's head (railed; its top,
	# north, open), and right by it the door out to the terrace (z -23.85..-22.15).
	_wall_z(1, -22, -14, true, u)
	_add_railing(Vector3(-0.66, u, -21.7), Vector3(-0.66, u, -16.5))
	_add_railing(Vector3(-0.6, u, -16.44), Vector3(0.8, u, -16.44))
	_furnish(_box(_nav, "LockersUp", Vector3(-5.4, u + 1.0, -20.0), Vector3(0.6, 2.0, 2.4), C_STEEL), "kit_lockers")
	_tint(mark, W_STAFF)
	_add_restricted(AABB(Vector3(-17, u - 1, -24), Vector3(18, 3, 10)))

	# The balcony round the atrium and the high-roller salon (keycard) over the cage.
	_next_building()
	_slab("Balcony", AABB(Vector3(-17, u, -14), Vector3(26, 1, 14)), [HOLE_ATRIUM])
	_floor_cut(Rect2(-17, -14, 26, 14), u, [_rect(HOLE_ATRIUM)], C_CARPET, "carpet")
	_slab("SalonFloor", AABB(Vector3(9, u, -14), Vector3(8, 1, 14)), [HOLE_CAGE])
	_floor_cut(Rect2(9, -14, 8, 14), u, [_rect(HOLE_CAGE)], C_VELVET, "carpet")
	_wall_x(0, -17, 17, true, u)
	_wall_z(17, -14, 0, true, u)
	# The north wall: a doorway into the staff corridor (x -3..-1); the terrace beyond the rest.
	_wall_x(-14, -17, -3, true, u)
	_wall_x(-14, -1, 17, true, u)
	_wall_z(9, -14, -6, true, u)
	_wall_z(9, -4, 0, true, u)
	var salon := _add_scripted_obstacle(KeycardDoorScript.new(), "salon_door", "SalonDoor",
		Vector3(9, u + 1.5, -5), Vector3(0.25, 3, 1.8), C_GOLD)
	salon.lock_name = "salon"
	_add_restricted(AABB(Vector3(9, u - 1, -14), Vector3(8, 3, 14)))
	# Round the atrium: waist-high railings (guards up here see the floor below).
	_add_railing(Vector3(-13, u, -10.56), Vector3(5, u, -10.56))
	_add_railing(Vector3(-13, u, -3.44), Vector3(5, u, -3.44))
	_add_railing(Vector3(-13.06, u, -10.5), Vector3(-13.06, u, -3.5))
	_add_railing(Vector3(5.06, u, -10.5), Vector3(5.06, u, -3.5))
	# The chandelier (the landmark from the floor), hanging in the atrium.
	_visual_box(self, Vector3(-4, u + 2.0, -7), Vector3(2.4, 0.8, 2.4), C_GOLD)
	_visual_box(self, Vector3(-4, u + 2.9, -7), Vector3(0.08, 1.0, 0.08), C_GOLD)
	# The balcony lounge along the front wall.
	_box(_nav, "BalconySofa", Vector3(-9, u + 0.4, -0.55), Vector3(2.6, 0.8, 0.8), C_VELVET)
	_box(_nav, "BalconySofa", Vector3(-1, u + 0.4, -0.55), Vector3(2.6, 0.8, 0.8), C_VELVET)
	_furnish(_box(_nav, "BalconyTable", Vector3(-15.4, u + 0.4, -9.0), Vector3(1.2, 0.8, 1.2), C_WOOD), "kit_cafe_table")
	# The salon: the high-roller table (the marker, the chips), a sofa, the
	# cashier's stair head (railed; its top, east, open).
	_furnish(_box(_nav, "HighTable", Vector3(13, u + 0.45, -7), Vector3(3, 0.9, 1.6), C_FELT), "kit_card_table")
	_add_loot("Chips0", Vector3(12.0, u + 1.15, -6.8), CHIP_VALUE, "chips", true)
	_add_loot("Chips1", Vector3(13.0, u + 1.15, -6.7), CHIP_VALUE, "chips", true)
	_box(_nav, "SalonSofa", Vector3(10.0, u + 0.4, -1.5), Vector3(0.9, 0.8, 2.4), C_VELVET)
	_add_railing(Vector3(10.4, u, -12.39), Vector3(15.6, u, -12.39))
	_add_railing(Vector3(10.34, u, -13.85), Vector3(10.34, u, -12.45))
	_tint(mark, W_SALON)


# --- The terrace (storey 1, open): the count room's roof ---------------------------

func _build_terrace() -> void:
	var s := skylight_spot()
	var hole := AABB(Vector3(s.x - 0.8, UP, s.z - 0.8), Vector3(1.6, 1, 1.6))
	_add_roof("Terrace", AABB(Vector3(1, 0, -24), Vector3(16, 1, 10)), [hole])
	_add_skylight("count_skylight", "CountSkylight", s, Vector2(1.6, 1.6))
	_add_parapet(Vector3(1, 0, -24), Vector3(17, 0, -24))
	for p in [Vector3(5, UP, -21.5), Vector3(8.5, UP, -16.0)]:
		_box(_nav, "AirUnit", p + Vector3(0, 0.7, 0), Vector3(2.4, 1.4, 1.6), C_STEEL)
	_add_restricted(AABB(Vector3(1, UP - 1, -24), Vector3(16, 3, 10)))


# --- The roof (storey 2) --------------------------------------------------------------

## Over the hotel and the casino (not the terrace): the helipad, the AC plant,
## the glass dome over the atrium. The hotel's service stair comes up here, the
## parking's fire stair to its east edge.
func _build_roof() -> void:
	var u := UP
	var t := TOP
	_add_roof("Roof", AABB(Vector3(-30, u, -14), Vector3(47, 1, 14)), [HOLE_DOME])
	_add_roof("RoofBack", AABB(Vector3(-30, u, -24), Vector3(31, 1, 10)), [HOLE_ROOF_STAIR])
	# The dome: walkable glass over the atrium (light from above, a long look down).
	var d := HOLE_DOME.get_center()
	_box(_nav, "Dome", Vector3(d.x, t - 0.1, d.z), Vector3(HOLE_DOME.size.x, 0.2, HOLE_DOME.size.z), C_GLASS)
	# Its lantern: a glass box with a gold cap and gold ribs along the dome's
	# edges (kit pass: a real dome).
	_box(_nav, "Lantern", Vector3(d.x, t + 1.0, d.z), Vector3(2.4, 2.0, 2.4), C_GLASS)
	_visual_box(self, Vector3(d.x, t + 2.1, d.z), Vector3(2.8, 0.2, 2.8), C_GOLD)
	for dz in [-3.5, 3.5]:
		_visual_box(self, Vector3(d.x, t + 0.05, d.z + dz), Vector3(18.0, 0.1, 0.15), C_GOLD)
	var mark := _nav.get_child_count()
	_add_parapet(Vector3(-30, u, 0), Vector3(-17, u, 0))
	_add_parapet(Vector3(-30, u, -24), Vector3(-30, u, 0))
	_add_parapet(Vector3(-30, u, -24), Vector3(1, u, -24))
	_add_parapet(Vector3(1, u, -24), Vector3(1, u, -14))
	_add_parapet(Vector3(1, u, -14), Vector3(17, u, -14))
	_add_parapet(Vector3(17, u, -11.5), Vector3(17, u, 0))
	_tint(mark, W_HOTEL)
	# The stair tower: a hut over the service stair's head, its door north (the
	# hotel wing's tallest point; kit pass: a pitched cap).
	for x in [-20.25, -18.15]:
		_box(_nav, "TowerWall", Vector3(x, t + 1.5, -18.4), Vector3(0.2, 3.0, 6.2), W_HOTEL)
	_box(_nav, "TowerWall", Vector3(-19.2, t + 1.5, -15.35), Vector3(2.3, 3.0, 0.2), W_HOTEL)
	_box(_nav, "TowerRoof", Vector3(-19.2, t + 3.1, -18.4), Vector3(2.6, 0.2, 6.6), Color(0.3, 0.32, 0.38))
	_visual_box(self, Vector3(-19.2, t + 3.4, -16.0), Vector3(0.3, 0.4, 0.3), Color(0.9, 0.15, 0.1))  # the aircraft beacon
	# The casino's front: a gold-trimmed crown, stepped up over the entrance, the
	# name on it (taller than the hotel's plain parapet: the roofline steps).
	_box(_nav, "Crown", Vector3(0, t + 1.1, 0), Vector3(34.3, 2.2, 0.3), W_CASINO)
	_box(_nav, "Crown", Vector3(0, t + 2.6, 0), Vector3(12.0, 0.8, 0.3), W_CASINO)
	_visual_box(self, Vector3(0, t + 3.05, 0), Vector3(12.2, 0.12, 0.36), C_GOLD)
	_visual_box(self, Vector3(0, t + 2.25, 0), Vector3(34.4, 0.12, 0.36), C_GOLD)
	# The helipad over the hotel (the landmark up here).
	_visual_box(self, Vector3(-24, t + 0.02, -11), Vector3(8.0, 0.03, 8.0), Color(0.16, 0.17, 0.19))
	_visual_box(self, Vector3(-24, t + 0.04, -11), Vector3(6.0, 0.03, 6.0), Color(0.85, 0.75, 0.2))
	_visual_box(self, Vector3(-24, t + 0.05, -11), Vector3(5.4, 0.03, 5.4), Color(0.16, 0.17, 0.19))
	var h := Label3D.new()
	h.name = "HelipadH"
	h.text = "H"  # i18n-ignore (a marking, not text)
	h.font_size = 400
	h.pixel_size = 0.01
	h.modulate = Color(0.95, 0.95, 0.9)
	h.position = _m(Vector3(-24, t + 0.08, -11))
	h.rotation.x = deg_to_rad(-90)
	add_child(h)
	# The AC plant over the back rooms (cover), clear of the patrol along the north edge.
	_box(_nav, "AirUnit", Vector3(-6, t + 0.7, -19.5), Vector3(2.4, 1.4, 1.6), C_STEEL)
	_box(_nav, "AirUnit", Vector3(-10, t + 0.7, -16.5), Vector3(2.4, 1.4, 1.6), C_STEEL)
	_box(_nav, "CoolingTower", Vector3(-13.5, t + 1.2, -19.5), Vector3(2.4, 2.4, 2.4), C_STEEL)
	# The name on the crown (seen from the street).
	var sign := Label3D.new()
	sign.name = "RoofSign"
	sign.text = "The Golden Ace"  # i18n-ignore (a translation key: extracted via display_name())
	sign.font_size = 110
	sign.outline_size = 12
	sign.pixel_size = 0.008
	sign.modulate = Storefront.GOLD
	sign.position = _m(Vector3(0, t + 1.6, 0.17))
	add_child(sign)
	_add_restricted(AABB(Vector3(-30, t - 1, -24), Vector3(50, 3, 24)))


# --- The basement (storey -1) ---------------------------------------------------------

## The service tunnel (the kitchen stairs come down at its west end), the
## reserve off it, and the valet garage (the parking's ramp) through a badge
## door at its east end. The ground over them is their ceiling.
func _build_basement() -> void:
	var b := DOWN
	_next_building()
	var mark := _nav.get_child_count()
	_slab("TunnelFloor", AABB(Vector3(-16, b, -34), Vector3(33, 1, 4)))
	roofs.append(AABB(Vector3(-16, 0, -34), Vector3(33, 1, 4)))
	_floor(Vector3(0.5, b + 0.01, -32), Vector3(33, 0.02, 4), C_CONCRETE, "concrete")
	_wall_x(-34, -16, 17, true, b)
	_wall_z(-16, -34, -30, true, b)
	# Tunnel | reserve: the reserve's door (x 7..9); on a time-lock night, the
	# drill's thin stretch beside it (x 11.1..12.9).
	_wall_x(-30, -16, 7, true, b)
	if reserve_lock() == 1:
		_wall_x(-30, 9, DRILL_X - 0.9, true, b)
		_wall_x(-30, DRILL_X + 0.9, 17, true, b)
	else:
		_wall_x(-30, 9, 17, true, b)
	var door_at := Vector3(8, b + 1.5, -30)
	match reserve_lock():
		0:
			var door := _add_scripted_obstacle(KeycardDoorScript.new(), "reserve", "ReserveDoor",
				door_at, Vector3(1.8, 3, 0.25), C_STEEL)
			door.lock_name = "reserve"
		1:
			# On a time lock tonight: the door stays shut for good (baked into the
			# navmesh, so nobody paths to a door that never opens) and the drill
			# goes through the wall. The reserve is then a room guards don't enter,
			# like the count room behind its lasers.
			_box(_nav, "ReserveDoor", door_at, Vector3(1.8, 3, 0.35), C_STEEL)
			_add_drill_wall("reserve", "ReserveWall", Vector3(DRILL_X, b, -30), true, 1.8)
		_:
			var grille := _add_scripted_obstacle(ChainedGateScript.new(), "reserve", "ReserveGrille",
				door_at, Vector3(2.0, 3, 0.2), C_FENCE)
			_visual_box(grille.get_node("Mesh"), Vector3(0, -0.2, 0.12), Vector3(0.5, 0.15, 0.06), Color(0.8, 0.75, 0.2)).name = "Chain"
	# Pipes and crates along the tunnel (cover).
	_visual_box(self, Vector3(0.5, b + 3.1, -33.6), Vector3(33, 0.25, 0.25), C_STEEL)
	_furnish(_box(_nav, "TunnelCrate", Vector3(-3, b + 0.6, -33.3), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	_furnish(_box(_nav, "TunnelCrate", Vector3(14.5, b + 0.6, -33.3), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	_add_railing(Vector3(-15.0, b, -32.14), Vector3(-12.0, b, -32.14))  # under the kitchen stairs' top
	_tint(mark, W_BASEMENT)
	mark = _nav.get_child_count()

	# The reserve (x 2..14, z -30..-20), under the count room: racks of the
	# house's chips, the counting table (the cage ledger), heavy bags of cash.
	_next_building()
	_slab("ReserveFloor", AABB(Vector3(2, b, -30), Vector3(12, 1, 10)))
	roofs.append(AABB(Vector3(2, 0, -30), Vector3(12, 1, 10)))
	_floor(Vector3(8, b + 0.01, -25), Vector3(12, 0.02, 10), Color(0.3, 0.3, 0.32), "concrete")
	_wall_z(2, -30, -20, true, b)
	_wall_z(14, -30, -20, true, b)
	_wall_x(-20, 2, 14, true, b)
	_furnish(_box(_nav, "ChipRacks", Vector3(8, b + 1.0, -20.5), Vector3(8.0, 2.0, 0.6), C_PROP), "kit_shelves_stocked")
	_furnish(_box(_nav, "CountingTable", Vector3(8, b + 0.45, -24.5), Vector3(3.0, 0.9, 1.4), C_STEEL), "kit_bank_desk")
	var spots: Array[Vector3] = [Vector3(4, b + 0.25, -22), Vector3(12, b + 0.25, -22), Vector3(4, b + 0.25, -27.6)]
	for i in spots.size():
		_add_loot("Reserve%d" % i, spots[i], RESERVE_VALUE, "vault")
	_add_restricted(AABB(Vector3(-16, b - 1, -34), Vector3(48, 3, 32)))
	_tint(mark, W_RESERVE)
	mark = _nav.get_child_count()

	# The valet garage (x 17..32, z -34..-2): the guests' cars, the key board.
	_next_building()
	_slab("GarageFloor", AABB(Vector3(17, b, -34), Vector3(15, 1, 32)))
	roofs.append(AABB(Vector3(17, 0, -34), Vector3(15, 1, 32)))
	_floor(Vector3(24.5, b + 0.01, -18), Vector3(15, 0.02, 32), C_CONCRETE, "concrete")
	_wall_x(-34, 17, 32, true, b)
	_wall_z(32, -34, -2, true, b)
	_wall_x(-2, 17, 32, true, b)
	_wall_z(17, -34, -33, true, b)
	_wall_z(17, -31, -2, true, b)
	var garage := _add_scripted_obstacle(KeycardDoorScript.new(), "garage_door", "GarageDoor",
		Vector3(17, b + 1.5, -32), Vector3(0.25, 3, 1.8), C_STEEL)
	garage.lock_name = "garage door"
	for p in [Vector3(20.5, b, -26), Vector3(24.5, b, -26), Vector3(20.5, b, -12), Vector3(24.5, b, -12), Vector3(20.5, b, -6)]:
		_box(_nav, "Car", p + Vector3(0, 0.7, 0), Vector3(2.0, 1.4, 4.4), Color(0.25, 0.28, 0.4))
	_visual_box(self, Vector3(31.8, b + 1.6, -26), Vector3(0.06, 1.2, 1.6), C_WOOD)  # the key board
	for z in [-30.0, -22.0, -16.0, -8.0]:
		_visual_box(self, Vector3(22.5, b + 0.02, z), Vector3(5.0, 0.02, 0.12), Color(0.9, 0.8, 0.2))  # bay lines
	_tint(mark, W_GARAGE)


# --- The parking structure (storeys 0 and 1, open) -----------------------------------

## The street deck (the valet stand; ramps down to the garage and up to the
## upper deck), the upper deck (staff parking; the terrace west of it, the fire
## stair to the roof).
func _build_parking() -> void:
	_next_building()
	var u := UP
	# The ramp down: railed round its opening on the street deck.
	_add_stairs("RampDown", RAMP_DOWN[0], RAMP_DOWN[1], 2.6)
	_add_railing(Vector3(29.04, 0, -18.0), Vector3(29.04, 0, -4.0))
	_add_railing(Vector3(29.1, 0, -18.06), Vector3(31.7, 0, -18.06))
	# The ramp up, and railings under its high end.
	_add_stairs("RampUp", RAMP_UP[0], RAMP_UP[1], 2.6)
	_add_railing(Vector3(20.94, 0, -18.0), Vector3(20.94, 0, -11.0))
	_add_railing(Vector3(23.66, 0, -18.0), Vector3(23.66, 0, -11.0))
	# The valet stand at the entrance, cars on the street deck.
	_box(_nav, "ValetStand", Vector3(26.5, 0.6, -1.5), Vector3(1.0, 1.2, 0.8), C_WOOD)
	for p in [Vector3(26.3, 0, -10), Vector3(26.3, 0, -16), Vector3(26.3, 0, -28), Vector3(19.5, 0, -28)]:
		_box(_nav, "Car", p + Vector3(0, 0.7, 0), Vector3(2.0, 1.4, 4.4), Color(0.4, 0.2, 0.2))
	# The upper deck: over the street deck, its ramp's opening railed (the top,
	# north, open); parapets round the edge, open to the terrace (x 17, z -24..-14).
	_slab("UpperDeck", AABB(Vector3(17, u, -34), Vector3(15, 1, 30)), [HOLE_RAMP_UP])
	_add_railing(Vector3(20.94, u, -18.0), Vector3(20.94, u, -4.0))
	_add_railing(Vector3(23.66, u, -18.0), Vector3(23.66, u, -4.0))
	_add_parapet(Vector3(17, 0, -34), Vector3(32, 0, -34))
	_add_parapet(Vector3(32, 0, -34), Vector3(32, 0, -4))
	_add_parapet(Vector3(17, 0, -4), Vector3(21, 0, -4))
	_add_parapet(Vector3(23.6, 0, -4), Vector3(32, 0, -4))
	_add_parapet(Vector3(17, 0, -34), Vector3(17, 0, -24))
	for p in [Vector3(27.5, u, -10), Vector3(27.5, u, -22), Vector3(21, u, -29.5)]:
		_box(_nav, "Car", p + Vector3(0, 0.7, 0), Vector3(2.0, 1.4, 4.4), Color(0.2, 0.3, 0.25))
	# The fire stair up the salon's outside wall to a landing at the roof's edge.
	_add_stairs("FireStairs", FIRE[0], FIRE[1], 1.4)
	_slab("FireTop", AABB(Vector3(16.9, TOP, -14), Vector3(2.3, 1, 2.5)))
	_add_railing(Vector3(19.14, TOP, -14), Vector3(19.14, TOP, -11.5))
	_add_railing(Vector3(17.0, TOP, -13.94), Vector3(19.2, TOP, -13.94))
	_add_railing(Vector3(18.7, TOP, -11.44), Vector3(19.2, TOP, -11.44))
	_add_restricted(AABB(Vector3(17, u - 1, -34), Vector3(15, 3, 30)))


# --- Outdoors: the west alley, the rear lane, the service yard -----------------------

func _build_outside() -> void:
	_next_building()
	var mark := _nav.get_child_count()
	_wall_z(-36, -44, 0, false)
	_wall_x(-44, -36, 32, false)
	_wall_z(32, -44, 0, false)
	_wall_x(-34, 22, 32, false)  # the parking's back wall; x 17..22 open to the lane
	# The yard behind the casino: the cash truck's bay; bins in the lane.
	_box(_nav, "CashTruck", Vector3(6, 1.1, -29.5), Vector3(5.5, 2.2, 2.4), Color(0.3, 0.33, 0.3))
	_box(_nav, "Dumpster", Vector3(-12, 0.7, -42.9), Vector3(2.2, 1.4, 1.4), Color(0.2, 0.35, 0.25))
	_box(_nav, "Dumpster", Vector3(-26, 0.7, -42.9), Vector3(2.2, 1.4, 1.4), Color(0.2, 0.35, 0.25))
	_furnish(_box(_nav, "YardCrate", Vector3(-4.5, 0.6, -25.0), Vector3(1.2, 1.2, 1.2), C_PROP), "crate")
	# The lane and the yard are private.
	_add_restricted(AABB(Vector3(-36, -1, -44), Vector3(68, 4, 10)))
	_add_restricted(AABB(Vector3(-6, -1, -34), Vector3(23, 4, 10)))
	_tint(mark, W_BRICK)


# --- People and cameras ---------------------------------------------------------------

func _build_people() -> void:
	# Guards (variant: two route sets): the floor and the back rooms, as ever.
	if choice("guards", 2) == 0:
		_add_guard("GuardFloor", [Vector3(-15, 0, -1.5), Vector3(7, 0, -1.5), Vector3(7, 0, -12.8), Vector3(-15, 0, -12.8)])
		_add_guard("GuardBack", [Vector3(-15, 0, -16), Vector3(-8, 0, -22), Vector3(-15, 0, -22)])
	else:
		_add_guard("GuardFloor", [Vector3(7, 0, -12.8), Vector3(-15, 0, -12.8), Vector3(-15, 0, -1.5), Vector3(7, 0, -1.5)])
		_add_guard("GuardBack", [Vector3(-8, 0, -16), Vector3(-15, 0, -22), Vector3(-3, 0, -22), Vector3(-3, 0, -16)])
	# Variant (#259): the third post. Upstairs (the balcony, the staff corridor and
	# the eye in the sky), the basement tunnel (the reserve's door), or the roof.
	match choice("posts", 3):
		0:
			_add_guard("GuardUpper", [Vector3(-15, UP, -12.2), Vector3(-2, UP, -12.2), Vector3(-2, UP, -16), Vector3(-11, UP, -16),
				Vector3(-2, UP, -16), Vector3(-2, UP, -12.2), Vector3(7, UP, -12.2), Vector3(7, UP, -1.8), Vector3(-15, UP, -1.8)])
		1:
			_add_guard("GuardBasement", [Vector3(-8, DOWN, -31.2), Vector3(16, DOWN, -32)])
		_:
			_add_guard("GuardRoof", [Vector3(-26, TOP, -3), Vector3(14, TOP, -3), Vector3(14, TOP, -12.6), Vector3(-3, TOP, -12.6),
				Vector3(-3, TOP, -22.8), Vector3(-26, TOP, -22.8)])

	# Cameras: the floor, the cage, the count room (and its skylight), the
	# balcony, the rear lane (the kitchen's loading door), the tunnel (the
	# reserve's door) and the garage (its badge door).
	_add_camera("CamFloor", Vector3(-16.5, 3.0, -0.6), deg_to_rad(-68))
	_add_camera("CamCage", Vector3(16.5, 3.0, -0.6), deg_to_rad(35))
	_add_camera("CamCount", Vector3(16.4, 3.0, -14.6), deg_to_rad(54))
	_add_camera("CamBalcony", Vector3(-16.6, UP + 3.0, -13.6), deg_to_rad(-135))
	_add_camera("CamLane", Vector3(-29.6, 3.0, -34.4), deg_to_rad(-80))
	_add_camera("CamTunnel", Vector3(16.6, DOWN + 3.0, -30.4), deg_to_rad(85))
	_add_camera("CamGarage", Vector3(31.6, DOWN + 3.0, -33.6), deg_to_rad(95))

	# Civilians: dealers (staff, so their keycards can be cloned), the valet
	# (staff: his card opens the garage), a high roller on the balcony and the
	# gamblers on the floor (last: one of them carries the phone on seed 0).
	_add_civilian("Dealer1", Vector3(-12, 0, -3.6), [] as Array[Vector3], Color(0.1, 0.1, 0.12), true)
	_add_civilian("Dealer2", Vector3(-5, 0, -8.6), [] as Array[Vector3], Color(0.1, 0.1, 0.12), true)
	_add_civilian("Valet", Vector3(25, 0, -2.5), [Vector3(27.8, 0, -2.5)], Color(0.55, 0.1, 0.12), true)
	_add_civilian("Gambler4", Vector3(-10, UP, -1.8), [Vector3(3, UP, -1.8), Vector3(7, UP, -8)], Color(0.7, 0.6, 0.2))  # the high roller
	_add_civilian("Gambler1", Vector3(-14, 0, -7.5), [Vector3(-8, 0, -7.5), Vector3(-8, 0, -12)], Color(0.6, 0.4, 0.3))
	_add_civilian("Gambler2", Vector3(-3, 0, -2), [Vector3(5, 0, -3), Vector3(-2, 0, -7.5)], Color(0.35, 0.5, 0.6))
	_add_civilian("Gambler3", Vector3(-9, 0, -12.5), [Vector3(-1, 0, -12), Vector3(-9, 0, -7.5)], Color(0.55, 0.55, 0.3))

	# The pit boss: a keyholder who opens the cage when escorted there (12 s, alarm).
	pit_boss = TellerScript.new()
	pit_boss.name = "PitBoss"
	pit_boss.heist = heist
	pit_boss.interact_id = "pit_boss"
	pit_boss.role_name = "pit boss"
	pit_boss.open_time = 12.0
	pit_boss.alarm_text = "The pit boss hit the panic button!"
	pit_boss.opens = obstacles["cage_door"]
	pit_boss.color = Color(0.25, 0.1, 0.1)
	pit_boss.position = _m(Vector3(2, 0, -7))
	add_child(pit_boss)
	keyholder = pit_boss


## A visual floor over `rect` (unmirrored x/z) at height `y`, cut round `holes`.
func _floor_cut(rect: Rect2, y: float, holes: Array[Rect2], color: Color, surface: String) -> void:
	for r in cut_rects(rect, holes):
		var c := r.get_center()
		_floor(Vector3(c.x, y + 0.01, c.y), Vector3(r.size.x, 0.02, r.size.y), color, surface)


## An opening's x/z rect.
static func _rect(a: AABB) -> Rect2:
	return Rect2(a.position.x, a.position.z, a.size.x, a.size.z)


# --- Ways in (#259) -------------------------------------------------------------------

## From the tunnel (just east of the kitchen stairs' foot, or the garage door)
## into the reserve: by its door, or (time lock) through the drilled wall. Unmirrored.
func _into_reserve() -> Array:
	var x := DRILL_X if reserve_lock() == 1 else 8.0
	return [Vector3(x, DOWN, -31.0), Vector3(x, DOWN, -28.6), Vector3(8, DOWN, -26.6)]


## The way down from the count room's roof through its skylight. Unmirrored.
func _through_skylight() -> Array:
	var s := skylight_spot()
	if s.z < -18.0:  # between the lasers and the carts
		return [Vector3(s.x, UP, s.z + 1.0), [Vector3(s.x, UP, s.z), "drop"], [Vector3(s.x, 0, s.z), "drop"],
			Vector3(12.5, 0, -21.0)]
	return [Vector3(s.x, UP, s.z - 1.0), [Vector3(s.x, UP, s.z), "drop"], [Vector3(s.x, 0, s.z), "drop"],
		Vector3(12.5, 0, -17.0), Vector3(12.5, 0, -21.0)]


## The ways in (#259): the high roller up the hotel to the salon and down its
## private stair into the cage; the valet's garage or the kitchen's loading door
## to the reserve; the parking ramp to the count room's skylight; and the front
## doors to the cage. Unmirrored.
func approaches() -> Array[Dictionary]:
	var street := Vector3(0, 0, 3)
	var reserve: Array[String] = ["reserve"]
	var high: Array = [street, Vector3(-24, 0, 3), Vector3(-24, 0, -1.5), Vector3(-24, 0, -3.6), Vector3(-27.6, 0, -3.6),
		GRAND[0], GRAND[1], Vector3(-27.6, UP, -11.4), Vector3(-25.4, UP, -11.4), Vector3(-25.4, UP, -4.7), Vector3(-15, UP, -4.7),
		Vector3(-15, UP, -1.8), Vector3(7, UP, -1.8), Vector3(7, UP, -5.0), Vector3(10.5, UP, -5.0), Vector3(16.25, UP, -5.0),
		Vector3(16.25, UP, -13.15), CAGE_UP[1], CAGE_UP[0], Vector3(10.0, 0, -13.15), Vector3(10.0, 0, -11.5), Vector3(12.5, 0, -11.2)]
	var sky: Array = [street, Vector3(22.3, 0, 3), Vector3(22.3, 0, -3.4), RAMP_UP[0], RAMP_UP[1], Vector3(22.3, UP, -19.2),
		Vector3(16.0, UP, -19.2)]
	sky.append_array(_through_skylight())
	var valet: Array = [street, Vector3(30.4, 0, 3), Vector3(30.4, 0, -3.4), RAMP_DOWN[1], RAMP_DOWN[0],
		Vector3(30.4, DOWN, -32.0), Vector3(18.4, DOWN, -32.0), Vector3(15.8, DOWN, -32.0)]
	valet.append_array(_into_reserve())
	var kitchen: Array = [street, Vector3(-33, 0, 3), Vector3(-33, 0, -38), Vector3(-21, 0, -38), Vector3(-21, 0, -35.0),
		Vector3(-21, 0, -32.9), Vector3(-15.6, 0, -32.9), KITCHEN_DOWN[1], KITCHEN_DOWN[0], Vector3(-9.0, DOWN, -32.9),
		Vector3(-9.0, DOWN, -31.2)]
	kitchen.append_array(_into_reserve())
	return [
		{"id": "high_roller", "name": "High roller: the salon's private stair", "kind": "social", "gates": ["salon_door"], "path": high},
		{"id": "skylight", "name": "Parking deck to the count room skylight", "kind": "quiet", "gates": ["count_skylight"], "path": sky},
		{"id": "valet", "name": "Valet garage to the reserve", "kind": "social", "gates": ["garage_door"] + reserve, "path": valet},
		{"id": "kitchen", "name": "Kitchen loading door", "kind": "quiet", "gates": ["kitchen_gate"] + reserve, "path": kitchen},
		{"id": "front", "name": "Front doors: straight for the cage", "kind": "loud", "gates": ["cage_door"],
			"path": [street, Vector3(0, 0, -1.5), Vector3(6.5, 0, -6.0), Vector3(9.8, 0, -6.0), Vector3(9.8, 0, -10.5), Vector3(12.5, 0, -11.2)]},
	]
