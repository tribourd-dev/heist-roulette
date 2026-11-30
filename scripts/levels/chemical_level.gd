class_name ChemicalLevel
extends Level
## Desert Chemical Supply (big maps #259, section 5 of
## docs/superpowers/specs/2026-11-29-big-maps-design.md): the owner's homage to a
## TV heist, a two-person night break-in at a chemical supply warehouse. It
## borrows only the shape of it: burn through the loading door's lock, wheel a
## heavy drum out on a hand truck, past the night watchman. The cargo is a
## fictional catalyst ("Blue Ember"); the thermal charge is a game tool with no
## recipe. No names, characters or lines from the show.
##
## Four levels: the basement tank room (storey -1, y -3.7), the warehouse floor
## and the fenced yard (0), the mezzanine, catwalks and the cage roof (1, y 3.7),
## and the warehouse roof (2, y 7.4). North is -z; the street and van are south.
##
##   z=-60 +----------------- north fence ------------------------+
##         |  pallet yard                   [fire exit]           |   lane
##   z=-48 |        +-----------------------------------------+   | pallets
##         |  west  | HAZMAT  |  racks  racks  racks  racks | M  |   up to
##         |  yard  |  CAGE   |    (catwalk over z=-33)     | E  |   the
##         |cellar  |=========+                             | Z  |   roof
##         | steps  side door  [stairs down]       [stairs] | Z  |
##   z=-16 |        +--[roll-up W]------[roll-up E]--[front office]+
##         |  forecourt        (camera pole)                       |
##   z=-2  +-[culvert]--[GATEHOUSE]--[gate]--------[loose]---------+ (lane open)
##          ditch       watchman      van                fence
##
## The basement (x -30..0, z -30..-6) lies under the west of the warehouse and
## the forecourt: the culvert crawls in from a storm ditch on the street, the
## cellar steps come down from the west yard, and stairs climb into the warehouse.

## Storey heights (Storey.y).
const B := -3.7
const UP := 3.7
const ROOF := 7.4
const FENCE_H := 2.8
## The warehouse walls run from the floor to the roof's top in one piece.
const TALL := ROOF
const C_FENCE := Color(0.5, 0.52, 0.5)
const C_RACK := Color(0.75, 0.45, 0.15)
const C_PALLET := Color(0.55, 0.42, 0.26)
const C_TANK := Color(0.7, 0.72, 0.74)
const C_EMBER := Color(0.12, 0.35, 0.85)
const DRUM_VALUE := 5000
const RESERVE_VALUE := 7500

## Job brief shown at staging (#47). Never names a tool.
const BRIEF: Array[String] = [
	"DRUMS — Blue Ember catalyst, caged on the warehouse floor. Heavy: there's a hand truck",
	"LOADING DOORS — padlocked, no key on site. The lock is the weak point",
	"GATEHOUSE — one night watchman, one TV, one phone",
	"CAMERAS — wired to the security office on the mezzanine",
]


func level_id() -> String:
	return "chemical"


func display_name() -> String:
	return I18n.pack("Desert Chemical Supply")


func brief() -> Array[String]:
	return BRIEF


## No vault, cases, safe, trucks or dispatch board; one civilian (the watchman),
## so nothing that needs two or three of them.
func objective_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in super.objective_ids():
		if not id in ["vault_cracker", "jewel_runner", "case_smasher", "safecracker", "dispatcher", "wrong_truck",
				"drawer_thief", "hostage_taker", "crowd_control"]:
			ids.append(id)
	return ids


## Hard: a second guard inside, on the floor and up on the mezzanine.
func extra_guard_route() -> Array[Vector3]:
	return [Vector3(3.5, 0, -24), Vector3(14, 0, -33), Vector3(8, 0, -46), Vector3(24, UP, -30),
		Vector3(24, UP, -44), Vector3(24, UP, -21)]


func ground() -> AABB:
	return AABB(Vector3(-42, -0.5, -62), Vector3(86, 0.5, 81))


## The storm ditch on the street, the cellar steps in the west yard, and the
## stairs down inside the warehouse.
func ground_holes() -> Array[Rect2]:
	return [Rect2(-21.5, 1.0, 3.0, 8.5), Rect2(-24.0, -36.5, 1.6, 6.5), Rect2(-5.0, -28.0, 1.6, 6.5)]


## The job (#227): the lab notebook on the mezzanine, the batch-tagged drum in
## the cage, the pump room's pressure log in the basement, the yard guard's keys.
func jobs() -> Array[Dictionary]:
	return [
		{"id": "lab_notebook", "name": "The lab notebook", "where": "mezzanine lab", "kind": "item",
			"pos": _m(Vector3(33, UP + 1.15, -46.6)), "value": 0, "light": true},
		{"id": "tagged_drum", "name": "The batch-tagged drum", "where": "hazmat cage", "kind": "crate",
			"pos": _m(Vector3(-4.2, 0.25, -46.4)), "value": DRUM_VALUE, "light": false, "crate": "Drum1"},
		{"id": "pressure_log", "name": "The pump room's pressure log", "where": "basement pump room", "kind": "action",
			"pos": _m(Vector3(-28.4, B, -16)), "value": 0, "light": true, "action": "Fake the pressure log"},
		{"id": "yard_keys", "name": "The yard guard's key ring", "where": "on the yard guard", "kind": "frisk",
			"pos": guards[0].waypoints[0] if not guards.is_empty() else _m(Vector3(28, 0, -11)), "value": 0,
			"light": true, "guard": "GuardYard"},
	]


## The police assault (#226): the fire exit behind the racks, the west yard by
## the side door, and the forecourt.
func police_entries() -> Array[Vector3]:
	return [_m(Vector3(10.6, 0, -46.5)), _m(Vector3(-11, 0, -29.2)), _m(Vector3(16, 0, -10))]


func build_target() -> void:
	_build_yard()
	_build_gatehouse()
	_build_warehouse()
	_build_mezzanine()
	_build_roof()
	_build_basement()
	_build_npcs()
	_build_loot()
	ChemicalArchitecture.build(self)


# --- The yard, the street's storm ditch and the lane ---------------------------------

func _build_yard() -> void:
	# The fence: corrugated sheet, no climbing. The south side has the gate, the
	# gatehouse and a loose panel you can crawl under.
	_fence_x(-2, -40, -12.15)
	_fence_x(-2, -5.85, -2.0)
	_fence_x(-2, 2.0, 30.0)
	_fence_x(-2, 31.2, 36.0)
	_box(_nav, "LooseFence", Vector3(30.6, (Level.VENT_H + FENCE_H) / 2.0, -2), Vector3(1.2, FENCE_H - Level.VENT_H, 0.2), C_FENCE.darkened(0.2))
	_visual_box(self, Vector3(30.6, 0.9, -1.75), Vector3(1.1, 0.3, 0.05), C_FENCE.darkened(0.35))  # its bent-up corner
	_fence_z(-40, -60, -2)
	_fence_x(-60, -40, 36)
	_fence_z(36, -60, -48)
	_fence_z(36, -16, -2)
	var gate := _add_scripted_obstacle(ChainedGate.new(), "yard_gate", "YardGate", Vector3(0, FENCE_H / 2.0, -2),
		Vector3(4.0, FENCE_H, 0.2), Color(0.55, 0.55, 0.5))
	gate.set("lock_name", "yard gate")

	# The lane east of the fence: the neighbour's blank wall, and a stack of
	# pallets up to a canopy and on to the warehouse roof (the quiet roof route).
	_wall_z(42, -60, 0, false)
	_wall_x(-60, 36, 42, false)
	_add_stairs("PalletsLow", Vector3(39, 0, -22.5), Vector3(39, UP, -29.0))
	_slab("Canopy", AABB(Vector3(36.15, UP, -33.0), Vector3(5.7, 1, 4.0)))
	_add_stairs("PalletsHigh", Vector3(39, UP, -32.5), Vector3(39, ROOF, -39.0))
	_slab("RoofStep", AABB(Vector3(36.0, ROOF, -41.0), Vector3(4.0, 1, 2.0)))
	_add_railing(Vector3(36.2, ROOF, -41.0), Vector3(40, ROOF, -41.0))
	_add_railing(Vector3(36.2, ROOF, -39.0), Vector3(38.2, ROOF, -39.0))
	_add_railing(Vector3(40.0, ROOF, -41.0), Vector3(40.0, ROOF, -39.0))
	for i in 3:  # the pallets the stairs are made of, stacked beside them
		_box(_nav, "PalletStack", Vector3(40.9, 0.6 + 1.2 * i, -24 - i * 1.7), Vector3(1.4, 1.2, 1.4), C_PALLET)
	# Variant (#259, "dock"): half the layouts chain the lane off from the street
	# (and the dock camera watches the east door); the others watch the lane with
	# a camera (and the dock camera watches the west door).
	if choice("dock", 2) == 1:
		var lane := _add_scripted_obstacle(ChainedGate.new(), "lane_gate", "LaneGate", Vector3(39, FENCE_H / 2.0, -1),
			Vector3(5.7, FENCE_H, 0.2), Color(0.55, 0.55, 0.5))
		lane.set("lock_name", "lane gate")
	else:
		_add_camera("CamLane", Vector3(41.6, 3.0, -10), deg_to_rad(10))

	# The storm ditch on the street: steps down to a culvert under the yard.
	_floor(Vector3(-20, B + 0.01, 5.25), Vector3(3.0, 0.02, 8.5), Color(0.25, 0.27, 0.27), "concrete")
	_slab("DitchFloor", AABB(Vector3(-21.5, B, 1.0), Vector3(3.0, 1, 8.5)))
	_add_stairs("DitchSteps", Vector3(-20, B, 3.0), Vector3(-20, 0, 9.5))
	_wall_z(-21.65, 0.85, 9.65, false, B)
	_wall_z(-18.35, 0.85, 9.65, false, B)
	_wall_x(9.65, -21.65, -18.35, false, B)
	_wall_x(0.85, -21.65, -20.8, false, B)
	_wall_x(0.85, -19.2, -18.35, false, B)
	_add_lintel(Vector3(-20, B, 0.85), true)
	_add_railing(Vector3(-21.5, 0, 1.0), Vector3(-21.5, 0, 9.5))
	_add_railing(Vector3(-18.5, 0, 1.0), Vector3(-18.5, 0, 9.5))
	_add_railing(Vector3(-21.5, 0, 1.0), Vector3(-18.5, 0, 1.0))
	# The culvert: a crawl from the ditch to the basement's pump room.
	_slab("CulvertFloor", AABB(Vector3(-20.7, B, -6.0), Vector3(1.4, 1, 6.85)))
	_add_vent("Culvert", Vector3(-20, B, 0.85), Vector3(-20, B, -6.0))
	_add_vent_grate("culvert_grate", "CulvertGrate", Vector3(-20, B, 1.25), true)

	# The yard: a camera pole in the forecourt, pallets, empty drums, a forklift.
	var cam_x := 3.5 if choice("dock", 2) == 0 else 17.5
	_box(_nav, "CamPole", Vector3(cam_x, 1.7, -6), Vector3(0.25, 3.4, 0.25), C_STEEL)
	_add_camera("CamDock", Vector3(cam_x, 3.55, -6), deg_to_rad(19))
	_add_camera("CamForecourt", Vector3(-7.6, 3.2, -15.6), deg_to_rad(135))
	for p in [Vector3(-30, 0, -44), Vector3(-30, 0, -46.5), Vector3(-27.5, 0, -44), Vector3(-14, 0, -52),
			Vector3(-11.5, 0, -52), Vector3(6, 0, -54), Vector3(20, 0, -54), Vector3(22.5, 0, -54)]:
		_box(_nav, "Pallets", p + Vector3(0, 0.6, 0), Vector3(1.4, 1.2, 1.4), C_PALLET)
	_box(_nav, "Forklift", Vector3(-16, 1.0, -22), Vector3(1.4, 2.0, 2.6), Color(0.85, 0.7, 0.1))
	_box(_nav, "Dumpster", Vector3(28, 0.75, -56.5), Vector3(3.0, 1.5, 1.6), Color(0.2, 0.4, 0.25))
	_box(_nav, "EmptyDrums", Vector3(-34, 0.45, -24), Vector3(2.0, 0.9, 1.4), C_EMBER.darkened(0.4))
	_add_prop("ConeA", Vector3(-4.5, 0, -12.5), Vector3(0.4, 0.7, 0.4), Color(1.0, 0.45, 0.1), 0.0)
	_add_prop("ConeB", Vector3(9, 0, -12.5), Vector3(0.4, 0.7, 0.4), Color(1.0, 0.45, 0.1), PI / 2)
	_add_prop("Bucket", Vector3(-12.5, 0, -21), Vector3(0.45, 0.6, 0.45), Color(0.3, 0.35, 0.4), 0.0)
	# The cellar steps down from the west yard (under the ground: walls so you
	# can't step off the stairs into the earth).
	_add_stairs("CellarSteps", Vector3(-23.2, B, -30.0), Vector3(-23.2, 0, -36.5), 1.5)
	_wall_z(-24.15, -36.65, -30.0, false, B)
	_wall_z(-22.25, -36.65, -30.0, false, B)
	_wall_x(-36.65, -24.15, -22.25, false, B)
	_add_railing(Vector3(-24.0, 0, -36.5), Vector3(-24.0, 0, -30.0))
	_add_railing(Vector3(-22.4, 0, -36.5), Vector3(-22.4, 0, -30.0))


func _fence_x(z: float, x1: float, x2: float) -> void:
	_box(_nav, "Fence", Vector3((x1 + x2) / 2.0, FENCE_H / 2.0, z), Vector3(absf(x2 - x1), FENCE_H, 0.2), C_FENCE)


func _fence_z(x: float, z1: float, z2: float) -> void:
	_box(_nav, "Fence", Vector3(x, FENCE_H / 2.0, (z1 + z2) / 2.0), Vector3(0.2, FENCE_H, absf(z2 - z1)), C_FENCE)


# --- The gatehouse ----------------------------------------------------------------

## The night watchman's booth by the gate: a public hatch at the front, his TV
## and the site's pay phone, a door out into the yard.
func _build_gatehouse() -> void:
	_floor(Vector3(-9, 0.01, -5), Vector3(6, 0.02, 6), Color(0.4, 0.38, 0.33), "tile")
	_wall_x(-2, -12, -10.35)
	_wall_x(-2, -8.35, -6)
	_wall_x(-8, -12, -9.35)
	_wall_x(-8, -7.35, -6)
	_wall_z(-12, -8, -2)
	_wall_z(-6, -8, -2)
	_box(_nav, "Hatch", Vector3(-10.25, 0.55, -5), Vector3(3.5, 1.1, 0.6), C_PROP)
	_box(_nav, "WatchDesk", Vector3(-10.5, 0.4, -7.2), Vector3(2.0, 0.8, 0.9), C_PROP)
	_visual_box(self, Vector3(-10.5, 1.05, -7.45), Vector3(0.8, 0.5, 0.15), Color(0.05, 0.05, 0.08))  # the TV
	_visual_box(self, Vector3(-10.5, 1.05, -7.37), Vector3(0.7, 0.4, 0.02), Color(0.35, 0.6, 0.9))  # a late film
	_add_pay_phone(Vector3(-11.75, 1.3, -3.5), false)
	_next_building()


# --- The warehouse floor ------------------------------------------------------------

func _build_warehouse() -> void:
	# The floor, cut round the stairs down to the basement.
	var holes: Array[Rect2] = [Rect2(-5.0, -28.0, 1.6, 6.5)]
	for r in cut_rects(Rect2(-8, -48, 44, 32), holes):
		var c := r.get_center()
		_floor(Vector3(c.x, 0.01, c.y), Vector3(r.size.x, 0.02, r.size.y), Color(0.38, 0.37, 0.35), "concrete")

	# Outer walls, floor to roof. South: the two roll-up doors and the front office's glass door.
	_tall_x(-16, -8, -2.0)
	_tall_x(-16, 2.0, 12.0)
	_tall_x(-16, 16.0, 29.0)
	_tall_x(-16, 30.7, 36.15)
	_header_x(-16, -2.0, 2.0, Level.WALL_H)
	_header_x(-16, 12.0, 16.0, Level.WALL_H)
	_header_x(-16, 29.0, 30.7, 3.0)
	var west := _add_scripted_obstacle(RollUpDoor.new(), "rollup_w", "RollUpWest", Vector3(0, Level.WALL_H / 2.0, -16),
		Vector3(4.0, Level.WALL_H, 0.25), Color(0.6, 0.58, 0.45))
	var east := _add_scripted_obstacle(RollUpDoor.new(), "rollup_e", "RollUpEast", Vector3(14, Level.WALL_H / 2.0, -16),
		Vector3(4.0, Level.WALL_H, 0.25), Color(0.6, 0.58, 0.45))
	for d in [west, east]:
		for k in 5:  # the door's slats, painted on
			_visual_box(d, Vector3(0, -1.4 + k * 0.7, 0.14), Vector3(3.9, 0.05, 0.02), Color(0.45, 0.43, 0.33)).reparent(d.get_node("Mesh"))
	var front := _add_scripted_obstacle(AlarmedDoor.new(), "front_door", "FrontDoor", Vector3(29.85, 1.5, -16),
		Vector3(1.7, 3.0, 0.25), Color(0.55, 0.75, 0.85, 0.7))
	front.set("lock_name", "front door")
	# North: a fire exit (the police's way in, #226).
	_tall_x(-48, -8, 10.0)
	_tall_x(-48, 11.2, 36.15)
	_header_x(-48, 10.0, 11.2, Level.WALL_H)
	_add_breach("FireExit", Vector3(10.6, Level.WALL_H / 2.0, -48), Vector3(1.2, Level.WALL_H, 0.3))
	# West: the side door onto the yard (a keycard: the watchman's).
	_tall_z(-8, -48.15, -30.0)
	_tall_z(-8, -28.3, -15.85)
	_header_z(-8, -30.0, -28.3, 3.0)
	var side := _add_scripted_obstacle(KeycardDoor.new(), "side_door", "SideDoor", Vector3(-8, 1.5, -29.15),
		Vector3(0.25, 3.0, 1.7), Color(0.5, 0.42, 0.3))
	side.set("lock_name", "side door")
	# East: on the property line (the lane outside).
	_tall_z(36, -48.15, -15.85)

	# The caged hazmat room (north-west): Blue Ember lives here. Its roof is part
	# of the catwalk level above.
	_cage_x(-38, -8.15, -4.7)
	_cage_x(-38, -3.0, 2.15)
	_cage_z(2, -48, -38)
	_box(_nav, "CageGateHead", Vector3(-3.85, 3.15, -38), Vector3(1.7, 0.7, 0.15), C_STEEL)
	var cage := _add_scripted_obstacle(ChainedGate.new(), "hazmat_cage", "HazmatCage", Vector3(-3.85, 1.4, -38),
		Vector3(1.7, 2.8, 0.15), Color(0.6, 0.65, 0.4))
	cage.set("lock_name", "hazmat cage")
	_slab("CageTop", AABB(Vector3(-8, UP, -48), Vector3(10, 1, 10)))
	_sign("HAZMAT — AUTHORISED STAFF ONLY", Vector3(-3, 3.0, -37.9), 0.0, Color(1, 0.85, 0.2))

	# The high shelving: four rows of racks, split by a cross aisle under the catwalk.
	for x in [6.0, 10.0, 14.0, 18.0]:
		_box(_nav, "Rack", Vector3(x, 1.6, -39.25), Vector3(1.2, 3.2, 9.5), C_RACK)
		_box(_nav, "Rack", Vector3(x, 1.6, -26.75), Vector3(1.2, 3.2, 9.5), C_RACK)
		for z in [-42.0, -37.0, -29.0, -24.0]:
			_visual_box(self, Vector3(x, 3.45, z), Vector3(1.0, 0.5, 1.6), Color(0.3, 0.3, 0.32))  # boxes up top

	# The packing area under the mezzanine, and the front office in its corner.
	for z in [-46.0, -38.0, -30.0]:
		_box(_nav, "Column", Vector3(22.3, Level.WALL_H / 2.0, z), Vector3(0.4, Level.WALL_H, 0.4), C_STEEL)
	_box(_nav, "PackingTable", Vector3(29, 0.5, -34), Vector3(4.0, 1.0, 1.4), C_PROP)
	_box(_nav, "Sacks", Vector3(31, 0.6, -44), Vector3(3.0, 1.2, 2.0), Color(0.75, 0.72, 0.6))
	_wall_x(-22, 26, 26.85, false)
	_wall_x(-22, 28.85, 36, false)
	_wall_z(26, -22, -16, false)
	_box(_nav, "DispatchDesk", Vector3(31, 0.5, -19.5), Vector3(2.4, 1.0, 1.0), C_PROP)
	_floor(Vector3(31, 0.03, -19), Vector3(10, 0.02, 6), Color(0.42, 0.4, 0.36), "tile")
	_add_prop("OfficeBin", Vector3(34.8, 0, -17), Vector3(0.45, 0.8, 0.45), Color(0.25, 0.3, 0.28), 0.0)

	# The stairs down to the basement, railed round.
	_add_stairs("BasementStairs", Vector3(-4.2, B, -21.5), Vector3(-4.2, 0, -28.0))
	_add_railing(Vector3(-5.0, 0, -28.0), Vector3(-5.0, 0, -21.5))
	_add_railing(Vector3(-3.4, 0, -28.0), Vector3(-3.4, 0, -21.5))
	_add_railing(Vector3(-5.0, 0, -21.5), Vector3(-3.4, 0, -21.5))

	# The hand truck: on the loading bay by the west door (or by the cage).
	var truck := HandTruck.new()
	truck.name = "HandTruck"
	truck.heist = heist
	truck.position = _m(Vector3(3.5, 0, -19) if choice("dock", 2) == 0 else Vector3(-1, 0, -36))
	add_child(truck, true)
	obstacles["hand_truck"] = truck

	_add_camera("CamCage", Vector3(5.2, 3.0, -36), deg_to_rad(80))
	_sign("DESERT CHEMICAL SUPPLY", Vector3(14, 5.6, -15.8), 0.0, Color(0.95, 0.95, 0.9), 0.016)


func _tall_x(z: float, x1: float, x2: float) -> void:
	_box(_nav, "Wall", Vector3((x1 + x2) / 2.0, TALL / 2.0, z), Vector3(absf(x2 - x1), TALL, WALL_T), C_WALL)


func _tall_z(x: float, z1: float, z2: float) -> void:
	_box(_nav, "Wall", Vector3(x, TALL / 2.0, (z1 + z2) / 2.0), Vector3(WALL_T, TALL, absf(z2 - z1)), C_WALL)


## The wall above a door from `from_y` up to the roof.
func _header_x(z: float, x1: float, x2: float, from_y: float) -> void:
	_box(_nav, "Header", Vector3((x1 + x2) / 2.0, (from_y + TALL) / 2.0, z), Vector3(absf(x2 - x1), TALL - from_y, WALL_T), C_WALL)


func _header_z(x: float, z1: float, z2: float, from_y: float) -> void:
	_box(_nav, "Header", Vector3(x, (from_y + TALL) / 2.0, (z1 + z2) / 2.0), Vector3(WALL_T, TALL - from_y, absf(z2 - z1)), C_WALL)


## The hazmat cage's walls: steel mesh panels (greybox: solid).
func _cage_x(z: float, x1: float, x2: float) -> void:
	_box(_nav, "Cage", Vector3((x1 + x2) / 2.0, Level.WALL_H / 2.0, z), Vector3(absf(x2 - x1), Level.WALL_H, 0.15), Color(0.48, 0.52, 0.45))


func _cage_z(x: float, z1: float, z2: float) -> void:
	_box(_nav, "Cage", Vector3(x, Level.WALL_H / 2.0, (z1 + z2) / 2.0), Vector3(0.15, Level.WALL_H, absf(z2 - z1)), Color(0.48, 0.52, 0.45))


## A painted sign, readable from +z (south) when `yaw` is 0; mirrored like everything else.
func _sign(text: String, pos: Vector3, yaw: float, color: Color, pixel := 0.005) -> void:
	var l := Label3D.new()
	l.name = "Sign"
	l.text = text
	l.pixel_size = pixel
	l.font_size = 72
	l.outline_size = 10
	l.modulate = color
	l.position = _m(pos)
	l.rotation.y = -yaw if mirrored else yaw
	add_child(l)


# --- The mezzanine and catwalks (storey 1) ---------------------------------------------

func _build_mezzanine() -> void:
	_slab("Mezzanine", AABB(Vector3(22, UP, -48), Vector3(14, 1, 32)))
	_floor(Vector3(32, UP + 0.01, -21), Vector3(8, 0.02, 10), Color(0.42, 0.4, 0.36), "tile")
	_floor(Vector3(32, UP + 0.01, -44), Vector3(8, 0.02, 8), Color(0.5, 0.52, 0.52), "tile")
	# The main stairs up from the floor, onto a landing at the mezzanine's edge.
	_add_stairs("MezzStairs", Vector3(20.4, 0, -19.0), Vector3(20.4, UP, -25.5))
	_slab("MezzLanding", AABB(Vector3(19.4, UP, -27.5), Vector3(2.6, 1, 2.0)))
	_add_railing(Vector3(22, UP, -48), Vector3(22, UP, -34))
	_add_railing(Vector3(22, UP, -32), Vector3(22, UP, -27.5))
	_add_railing(Vector3(22, UP, -25.5), Vector3(22, UP, -16.15))
	_add_railing(Vector3(19.4, UP, -27.5), Vector3(22, UP, -27.5))
	_add_railing(Vector3(19.4, UP, -27.5), Vector3(19.4, UP, -25.5))
	_add_railing(Vector3(21.2, UP, -25.5), Vector3(22, UP, -25.5))
	# The catwalks: one across the racks to the cage roof, one down the west wall
	# to a second flight of stairs (two ways between the floor and storey 1).
	_slab("CatwalkCross", AABB(Vector3(-6, UP, -34), Vector3(28, 1, 2)))
	_slab("CatwalkWest", AABB(Vector3(-8, UP, -38), Vector3(2, 1, 14)))
	_add_stairs("CatwalkStairs", Vector3(-7, 0, -17.5), Vector3(-7, UP, -24.0))
	_add_railing(Vector3(-6, UP, -34), Vector3(22, UP, -34))
	_add_railing(Vector3(-4, UP, -32), Vector3(22, UP, -32))
	_add_railing(Vector3(-6, UP, -32), Vector3(-6, UP, -24))
	_add_railing(Vector3(-6, UP, -38), Vector3(2, UP, -38))
	_add_railing(Vector3(2, UP, -48), Vector3(2, UP, -38))
	_add_railing(Vector3(-6, UP, -38), Vector3(-6, UP, -34))
	_add_railing(Vector3(-6, UP, -32), Vector3(-4, UP, -32))

	# The security office over the front office: the panel, the tapes, the skylight.
	_wall_z(28, -26, -24.15, false, UP)
	_wall_z(28, -22.15, -16, false, UP)
	_wall_x(-26, 28, 36, false, UP)
	_add_obstacle("panel", "SecurityPanel", Vector3(32, UP + 1.3, -25.75), Vector3(1.4, 0.9, 0.2), Color(0.1, 0.55, 0.6))
	_add_tape_recorder(Vector3(34.6, UP + 0.6, -25.55), Vector3(1.0, 1.2, 0.6))
	_box(_nav, "GuardDesk", Vector3(30.5, UP + 0.5, -18.5), Vector3(2.4, 1.0, 1.0), C_PROP)
	_visual_box(self, Vector3(30.5, UP + 1.3, -18.8), Vector3(1.6, 0.6, 0.1), Color(0.1, 0.1, 0.12))  # the monitors
	_add_prop("OfficeChair", Vector3(30.5, UP, -20.2), Vector3(0.5, 0.9, 0.5), Color(0.15, 0.15, 0.18), PI / 2)
	# The lab store at the north end: samples, and the lab notebook on the bench.
	_wall_x(-40, 28, 28.85, false, UP)
	_wall_x(-40, 30.85, 36, false, UP)
	_wall_z(28, -48, -40, false, UP)
	_box(_nav, "LabBench", Vector3(33, UP + 0.5, -46.6), Vector3(4.0, 1.0, 1.0), Color(0.85, 0.85, 0.82))
	_box(_nav, "LabShelf", Vector3(35.4, UP + 1.0, -43), Vector3(0.6, 2.0, 3.0), C_STEEL)
	_box(_nav, "MezzSacks", Vector3(25, UP + 0.5, -42), Vector3(2.0, 1.0, 3.0), Color(0.75, 0.72, 0.6))
	# Up to the roof: a hatch at the mezzanine's north-east.
	_add_stairs("RoofStairs", Vector3(34.4, UP, -28.5), Vector3(34.4, ROOF, -35.0))


# --- The roof (storey 2) ------------------------------------------------------------

func _build_roof() -> void:
	var skylight_hole := AABB(Vector3(31, 0, -21.6), Vector3(1.6, 1, 1.6))
	var hatch := AABB(Vector3(33.4, 0, -35), Vector3(2.0, 1, 6.0))
	_add_roof("Roof", AABB(Vector3(-8, UP, -48), Vector3(44, 1, 32)), [skylight_hole, hatch])
	_add_skylight("skylight", "Skylight", Vector3(31.8, UP, -20.8), Vector2(1.6, 1.6))
	_add_railing(Vector3(33.4, ROOF, -35), Vector3(33.4, ROOF, -29))
	_add_railing(Vector3(35.4, ROOF, -35), Vector3(35.4, ROOF, -29))
	_add_railing(Vector3(33.4, ROOF, -29), Vector3(35.4, ROOF, -29))
	# Parapets round the edge, open where the pallet stairs arrive.
	_add_parapet(Vector3(-8, UP, -16), Vector3(36, UP, -16))
	_add_parapet(Vector3(-8, UP, -48), Vector3(36, UP, -48))
	_add_parapet(Vector3(-8, UP, -48), Vector3(-8, UP, -16))
	_add_parapet(Vector3(36, UP, -48), Vector3(36, UP, -41.2))
	_add_parapet(Vector3(36, UP, -38.8), Vector3(36, UP, -16))
	# Roof clutter: cover from the lane camera, and a landmark.
	_box(_nav, "AirCon1", Vector3(20, ROOF + 0.6, -24), Vector3(2.4, 1.2, 1.6), C_STEEL)
	_box(_nav, "AirCon2", Vector3(8, ROOF + 0.6, -40), Vector3(2.4, 1.2, 1.6), C_STEEL)
	_box(_nav, "WaterTank", Vector3(-2, ROOF + 1.4, -30), Vector3(3.0, 2.8, 3.0), C_TANK)


# --- The basement (storey -1) -------------------------------------------------------

func _build_basement() -> void:
	_slab("Basement", AABB(Vector3(-30, B, -30), Vector3(30, 1, 24)))
	_wall_z(-30, -30, -6, false, B)
	_wall_z(0, -30, -6, false, B)
	_wall_x(-6, -30, -20.8, false, B)
	_wall_x(-6, -19.2, 0, false, B)
	_add_lintel(Vector3(-20, B, -6.0), true)
	_wall_x(-30, -30, -24.15, false, B)
	_wall_x(-30, -22.25, 0, false, B)
	_box(_nav, "CellarHead", Vector3(-23.2, B + 2.8 + 0.35, -30), Vector3(1.6, 0.7, WALL_T), C_WALL)
	var cellar := _add_scripted_obstacle(ChainedGate.new(), "cellar_gate", "CellarGate", Vector3(-23.2, B + 1.4, -30.0),
		Vector3(1.6, 2.8, 0.15), Color(0.5, 0.5, 0.45))
	cellar.set("lock_name", "cellar gate")
	# The pump room (west) and the tank hall (east): two doorways between them.
	_wall_z(-18, -30, -26.15, false, B)
	_wall_z(-18, -24.15, -12.15, false, B)
	_wall_z(-18, -10.15, -6, false, B)
	_box(_nav, "Pump1", Vector3(-26, B + 0.75, -11), Vector3(2.0, 1.5, 1.5), Color(0.25, 0.45, 0.35))
	_box(_nav, "Pump2", Vector3(-26, B + 0.75, -22), Vector3(2.0, 1.5, 1.5), Color(0.25, 0.45, 0.35))
	_box(_nav, "GaugePanel", Vector3(-29.6, B + 1.3, -16), Vector3(0.4, 1.6, 2.0), C_STEEL)
	# The three tanks: the basement's landmark.
	for t in [Vector3(-12, 0, -24), Vector3(-12, 0, -15), Vector3(-6, 0, -10)]:
		_box(_nav, "Tank", Vector3(t.x, B + 1.6, t.z), Vector3(2.6, 3.2, 2.6), C_TANK)
		var mi := _visual_box(self, Vector3(t.x, B + 1.6, t.z + 1.31), Vector3(1.8, 0.4, 0.02), C_EMBER)
		mi.name = "TankBand"
	# Lights down here: the sun doesn't reach.
	for p in [Vector3(-24, B + 3.0, -12), Vector3(-24, B + 3.0, -24), Vector3(-9, B + 3.0, -12), Vector3(-9, B + 3.0, -24), Vector3(-20, B + 2.5, 4)]:
		var l := OmniLight3D.new()
		l.position = _m(p)
		l.omni_range = 11.0
		l.light_energy = 1.2
		l.light_color = Color(0.85, 0.9, 1.0)
		add_child(l)


# --- People ---------------------------------------------------------------------------

func _build_npcs() -> void:
	# The yard guard. Variant (#81): the forecourt and west yard, or the pallet yard.
	if choice("guards", 2) == 0:
		_add_guard("GuardYard", [Vector3(28, 0, -11), Vector3(-14, 0, -11), Vector3(-20, 0, -40), Vector3(-34, 0, -54),
			Vector3(-34, 0, -11)])
	else:
		_add_guard("GuardYard", [Vector3(30, 0, -54), Vector3(-34, 0, -54), Vector3(-34, 0, -20), Vector3(-14, 0, -12),
			Vector3(-14, 0, -34)])
	# The night watchman: staff (his key card can be cloned), at his TV by the phone.
	_add_civilian("Watchman", Vector3(-10.4, 0, -6.3), [Vector3(-7.4, 0, -6.6), Vector3(-9, 0, -4.2)], Color(0.3, 0.32, 0.45), true)

	# Casing: everything inside the fence is staff only, bar the gatehouse's front hatch.
	_add_restricted(AABB(Vector3(-40, -5, -60), Vector3(76, 14, 52)))
	_add_restricted(AABB(Vector3(-40, -5, -8), Vector3(28, 14, 6)))
	_add_restricted(AABB(Vector3(-6, -5, -8), Vector3(42, 14, 6)))
	_add_restricted(AABB(Vector3(-12, -1, -8), Vector3(6, 5, 3)))
	_add_restricted(AABB(Vector3(-12, -5, -8), Vector3(6, 3.5, 3)))
	_add_restricted(AABB(Vector3(36, 1.0, -45), Vector3(6, 8.5, 25)))  # up the lane's pallets
	# Hostages (#55): the front office.
	_add_hostage_area(AABB(Vector3(27, -1, -21.5), Vector3(8.5, 4, 5)))
	for pos in [Vector3(0, 3.3, -30), Vector3(30, 3.3, -19), Vector3(31, UP + 3.0, -21), Vector3(-15, B + 3.0, -18),
			Vector3(0, 3.0, -8), Vector3(-9, 3.2, -5)]:
		_add_alarm_light(pos)


func _build_loot() -> void:
	# Blue Ember: four drums in the cage, a reserve drum down in the basement.
	var drums := [Vector3(-6.4, 0.25, -46.4), Vector3(-4.2, 0.25, -46.4), Vector3(-2.0, 0.25, -46.4), Vector3(-6.4, 0.25, -43.8)]
	# Variant ("loot"): the purest batch (one cage drum worth more) and the
	# reserve drum's corner of the basement.
	var alt := choice("loot", 2) == 1
	for i in drums.size():
		_add_loot("Drum%d" % i, drums[i], DRUM_VALUE + (2500 if alt and i == 2 else 0), "drum")
	var reserve := Vector3(-28, B + 0.25, -27) if alt else Vector3(-15, B + 0.25, -8)
	_add_loot("Drum4", reserve, RESERVE_VALUE, "drum")
	# Petty cash in both offices, and two sample cases in the lab (light).
	_add_loot("Drawer0", Vector3(31, 1.25, -19.5), 1500, "drawer")
	_add_loot("Drawer1", Vector3(30.5, UP + 1.25, -18.5), 1000, "drawer")
	_add_loot("Sample0", Vector3(35.4, UP + 2.25, -43.6), 1200, "sample", true)
	_add_loot("Sample1", Vector3(35.4, UP + 2.25, -42.4), 1200, "sample", true)


# --- The ways in -----------------------------------------------------------------------

## Five ways in across three levels (#259). Unmirrored; gates per layout.
func approaches() -> Array[Dictionary]:
	var lane: Array = ["lane_gate"] if obstacles.has("lane_gate") else []
	var to_cage := [Vector3(3.5, 0, -36), Vector3(-3.85, 0, -36), Vector3(-3.85, 0, -42)]
	var out: Array[Dictionary] = [
		{"id": "burn", "name": "Burn the loading door", "kind": "quiet", "gates": ["rollup_e", "hazmat_cage"],
			"path": [Vector3(0, 0, 3), Vector3(30.6, 0, 0), [Vector3(30.6, 0, -1.2), "crouch"], [Vector3(30.6, 0, -2.8), "crouch"],
				Vector3(30.6, 0, -6), Vector3(14, 0, -12), Vector3(14, 0, -20), Vector3(3.5, 0, -20)] + to_cage},
		{"id": "skylight", "name": "The mezzanine skylight", "kind": "quiet", "gates": lane + ["skylight", "hazmat_cage"],
			"path": [Vector3(0, 0, 3), Vector3(39, 0, 3), Vector3(39, 0, -22.5), Vector3(39, UP, -29.0), Vector3(39, UP, -32.5),
				Vector3(39, ROOF, -39.0), Vector3(39, ROOF, -40), Vector3(31.8, ROOF, -40), Vector3(31.8, ROOF, -22.2),
				[Vector3(31.8, ROOF, -20.8), "drop"], [Vector3(31.8, UP, -20.8), "drop"], Vector3(29.5, UP, -23.15),
				Vector3(26, UP, -23.15), Vector3(24, UP, -26.5), Vector3(20.4, UP, -26.0), Vector3(20.4, UP, -25.5),
				Vector3(20.4, 0, -19.0), Vector3(20.4, 0, -17.6), Vector3(3.5, 0, -17.6)] + to_cage},
		{"id": "culvert", "name": "The storm culvert", "kind": "quiet", "gates": ["culvert_grate", "hazmat_cage"],
			"path": [Vector3(0, 0, 3), Vector3(-20, 0, 11), Vector3(-20, 0, 9.5), Vector3(-20, B, 3.0), Vector3(-20, B, 1.8),
				[Vector3(-20, B, 0.6), "crouch"], [Vector3(-20, B, -5.6), "crouch"], [Vector3(-20, B, -6.6), "crouch"],
				Vector3(-19.5, B, -11.15), Vector3(-16, B, -11.15), Vector3(-8, B, -14), Vector3(-4.2, B, -20.5),
				Vector3(-4.2, B, -21.5), Vector3(-4.2, 0, -28.0), Vector3(-4.2, 0, -30), Vector3(-3.85, 0, -36), Vector3(-3.85, 0, -42)]},
		{"id": "delivery", "name": "The late delivery", "kind": "social", "gates": ["side_door", "hazmat_cage"],
			"path": [Vector3(0, 0, 3), Vector3(-9.35, 0, 1), Vector3(-9.35, 0, -3.5), Vector3(-7.2, 0, -4), Vector3(-7.2, 0, -6.5),
				Vector3(-8.35, 0, -7), Vector3(-8.35, 0, -10), Vector3(-10, 0, -29.15), Vector3(-6, 0, -29.15),
				Vector3(-3.85, 0, -32), Vector3(-3.85, 0, -36), Vector3(-3.85, 0, -42)]},
		{"id": "smash", "name": "Smash and run", "kind": "loud", "gates": ["yard_gate", "front_door", "hazmat_cage"],
			"path": [Vector3(0, 0, 3), Vector3(0, 0, -0.5), Vector3(0, 0, -4), Vector3(29.85, 0, -12), Vector3(29.85, 0, -17.5),
				Vector3(27.85, 0, -20.5), Vector3(27.85, 0, -23.5), Vector3(23, 0, -23.5), Vector3(23, 0, -17.6),
				Vector3(3.5, 0, -17.6)] + to_cage},
	]
	return out
