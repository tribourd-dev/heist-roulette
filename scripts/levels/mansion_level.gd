class_name MansionLevel
extends Level
## Hillside Mansion (#259, big maps revision 2): a private collector's party on
## a terraced hillside, five storeys from the wine cellar to the sun deck.
##
## The street and van stay south (+z); the estate climbs north (-z), x -40..40,
## z 0..-70. Storey k's floor is at k × 3.7 m (Storey):
##
##   -1  wine cellar (under the garage) and the pool's pump room, one crawl duct apart
##    0  lower terrace: the drive, fountain and valet; the garage and the pool
##       house cut into the hill; the pool; guest parking
##    1  main terrace: the house's main floor (foyer, double-height ballroom,
##       kitchen, servery, dining room, gallery, security room), the garden
##       (east), the service yard (west) and the back lawn (north)
##    2  upper floor: the mezzanine round the ballroom, the master bedroom, the
##       study (keyed lock, wall safe), library, guest room, two candidate safe
##       rooms, and the balcony along the garden side
##    3  roof: the sun deck, a skylight over the study
##
##   z=-70 +------------------------------ back lawn ------------------------------+
##         | west  +-----------+-----------------+-----------+ . . garden . . . .  |
##   z=-56 | yard  | dining    |     GALLERY (cases)         |balc  gazebo         |
##   z=-48 |       |           +--servery--+   BALLROOM      |ony   hedges         |
##         |       +--kitchen--+  (stairs) |  (grand stair,  |      fountain       |
##   z=-34 |       | (garage   +--foyer----+---atrium)-------+ <- balcony stairs   |
##         |       |  stairs)  |           |  security       |                     |
##   z=-26 +-------+-----------+--[front doors]--------------+---------------------+
##   z=-22 ===[pool house]=[garage]====== front stairs ====================[stairs]==
##         |  pool          valet   (fountain)          guest parking              |
##   z=0   +------------------------- gate -----------------------------------------+
##                                   [green zone] [VAN]
##
## Ways in (approaches()): the valet's garage card (social), the cellar vent
## (quiet, crouched), the garden and balcony (quiet), the sun-deck skylight
## (quiet) and the front doors through the party (loud). Layout seeds vary which
## room is the safe room, which balcony door was left open, the party's layout,
## the guards' loops and where the cellar guard walks.

const TellerScript := preload("res://scripts/gameplay/teller.gd")
const KeycardDoorScript := preload("res://scripts/gameplay/obstacles/keycard_door.gd")
const DisplayCaseScript := preload("res://scripts/gameplay/obstacles/display_case.gd")
const SafeScript := preload("res://scripts/gameplay/obstacles/safe.gd")

## Floor heights (Storey.y(k)).
const YB := -Storey.HEIGHT
const Y1 := Storey.HEIGHT
const Y2 := Storey.HEIGHT * 2.0
const Y3 := Storey.HEIGHT * 3.0
## Half a doorway: wall ends this far either side of a door's centre (the
## walls' own thickness leaves a 1.7 m gap, wide enough for a guard).
const DOOR_HALF := 1.0

## Job brief shown at staging (#47). Never names a tool.
const BRIEF: Array[String] = [
	"SAFE ROOM — the collector's prize, behind a steel door upstairs",
	"STUDY — keyed lock, a wall safe inside",
	"GALLERY — alarmed display cases",
	"CAMERAS & LASERS — wired to the security room",
	"STAFF — a valet with garage access; the collector upstairs",
]

const C_GRASS := Color(0.24, 0.38, 0.2)
const C_STONE := Color(0.58, 0.55, 0.48)
const C_HEDGE := Color(0.13, 0.3, 0.14)
const C_WATER := Color(0.16, 0.42, 0.66)
const C_WOOD := Color(0.42, 0.3, 0.22)
const C_DARK_WOOD := Color(0.28, 0.19, 0.14)
const C_MARBLE := Color(0.78, 0.76, 0.72)
const C_CARPET := Color(0.45, 0.16, 0.2)
const C_GLASS := Color(0.7, 0.9, 1.0, 0.35)
const C_CAR := Color(0.2, 0.22, 0.3)
const C_GOLD := Color(0.85, 0.7, 0.25)

## The gallery's display cases (main floor), one jewelry bag each.
const CASE_SPOTS: Array[Vector3] = [Vector3(-4, Y1, -53), Vector3(0, Y1, -53), Vector3(4, Y1, -53), Vector3(8, Y1, -53)]
const CASE_VALUES: Array[int] = [1200, 1200, 2500, 1200]

var collector: Node3D


func level_id() -> String:
	return "mansion"


func display_name() -> String:
	return I18n.pack("Hillside Mansion")  # translated where shown


func brief() -> Array[String]:
	return BRIEF


## No dispatch board and no trucks here.
func objective_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in super.objective_ids():
		if not id in ["dispatcher", "wrong_truck"]:
			ids.append(id)
	return ids


## Hard: a guard pacing the gallery, between the cases and the ballroom doors.
func extra_guard_route() -> Array[Vector3]:
	return [Vector3(-6, Y1, -50), Vector3(12, Y1, -50)]


## The estate is bigger than the default ground: x -44..44, z -74..20.
func ground() -> AABB:
	return AABB(Vector3(-44, -0.5, -74), Vector3(88, 0.5, 94))


## The cellar is dug under the garage and the pool house.
func ground_holes() -> Array[Rect2]:
	return [Rect2(-38, -36, 30, 14)]


## Seeded rooms. The safe room: 0 = north, at the top of the grand stair;
## 1 = south, off the mezzanine's south strip.
func safe_north() -> bool:
	return choice("safe", 2) == 0


## Which balcony door was left open: 0 = the master bedroom, 1 = the
## mezzanine, 2 = the study.
func open_balcony_door() -> int:
	return choice("balcony", 3)


## The job (#227): one per storey, on different ways in.
func jobs() -> Array[Dictionary]:
	return [
		{"id": "car_keys", "name": "The vintage car keys", "where": "garage key cabinet", "kind": "item",
			"pos": _m(Vector3(-23.4, 1.15, -24)), "value": 0, "light": true},
		{"id": "vintage", "name": "The '62 Château Fauxbourg", "where": "wine cellar", "kind": "item",
			"pos": _m(Vector3(-15, YB + 1.15, -34.2)), "value": 0, "light": true},
		{"id": "lanyard", "name": "The head of security's lanyard", "where": "on the garden guard", "kind": "frisk",
			"pos": _m(Vector3(22, Y1, -26)), "value": 0, "light": true, "guard": "GuardGarden"},
		{"id": "provenance", "name": "The forged provenance papers", "where": "the study", "kind": "item",
			"pos": _m(Vector3(7, Y2 + 1.15, -55)), "value": 0, "light": true},
	]


## The police assault (#226): the garden's back gate and the service yard's gate.
func police_entries() -> Array[Vector3]:
	return [_m(Vector3(37, Y1, -67)), _m(Vector3(-38, Y1, -45))]


# --- Building --------------------------------------------------------------------

## A wall along x at `z` from x1 to x2 (x1 < x2), with doorways centred on `doors`
## (each a centre x, or [centre, half width]).
func _wx(z: float, x1: float, x2: float, doors: Array = [], base := 0.0, ceiling := true) -> void:
	var a := x1
	for d in doors:
		var c: float = d[0] if d is Array else d
		var h: float = d[1] if d is Array else DOOR_HALF
		_wall_x(z, a, c - h, ceiling, base)
		a = c + h
	_wall_x(z, a, x2, ceiling, base)


## A wall along z at `x` from z1 to z2 (z1 < z2), with doorways centred on `doors`.
func _wz(x: float, z1: float, z2: float, doors: Array = [], base := 0.0, ceiling := true) -> void:
	var a := z1
	for d in doors:
		var c: float = d[0] if d is Array else d
		var h: float = d[1] if d is Array else DOOR_HALF
		_wall_z(x, a, c - h, ceiling, base)
		a = c + h
	_wall_z(x, a, z2, ceiling, base)


func build_target() -> void:
	_build_grounds()
	_next_building()
	_build_underhill()
	_next_building()
	_build_cellar()
	_next_building()
	_build_main_floor()
	_build_upper_floor()
	_build_roof()
	_build_security()
	_build_people()
	MansionArchitecture.build(self)


## The lower terrace, the hill under the main terrace, the estate walls, the
## stairs up, the garden, the service yard and the back lawn.
func _build_grounds() -> void:
	# The front fence with its gate (low: you see the house from the street).
	_add_railing(Vector3(-40, 0, 0), Vector3(-3, 0, 0))
	_add_railing(Vector3(3, 0, 0), Vector3(40, 0, 0))
	for gx in [-3.0, 3.0]:
		_box(_nav, "GatePost", Vector3(gx, 1.2, 0), Vector3(0.5, 2.4, 0.5), C_STONE)
	# Estate walls: the lower terrace's sides, then the main terrace's.
	_wall_z(-40, -22, 0, false)
	_wall_z(40, -22, 0, false)
	_wall_z(-40, -70, -22, false, Y1)
	_wall_z(40, -70, -22, false, Y1)
	_wall_x(-70, -40, 40, false, Y1)
	# The gates the police come in by (shut; drawn on the walls).
	_visual_box(self, Vector3(37, Y1 + 1.3, -69.8), Vector3(2.4, 2.6, 0.12), C_DARK_WOOD)
	_visual_box(self, Vector3(-39.8, Y1 + 1.3, -45), Vector3(0.12, 2.6, 2.4), C_DARK_WOOD)

	# The hill: the main terrace is solid ground 3.7 m up, except where the
	# garage and the pool house are cut into it (_build_underhill).
	var under := Rect2(-38, -36, 30, 14)
	var k := 0
	for part in cut_rects(Rect2(-40, -70, 80, 48), [under] as Array[Rect2]):
		var c := part.get_center()
		_box(_nav, "Terrace%d" % k, Vector3(c.x, Y1 / 2.0, c.y), Vector3(part.size.x, Y1, part.size.y), C_GRASS)
		k += 1
	# The retaining wall's stone face along the lower terrace.
	_visual_box(self, Vector3(16, Y1 / 2.0, -21.98), Vector3(48, Y1 - 0.05, 0.04), C_STONE)
	_visual_box(self, Vector3(-39, Y1 / 2.0, -21.98), Vector3(2, Y1 - 0.05, 0.04), C_STONE)

	# Lower terrace: the drive, the fountain (the landmark), the valet's podium.
	_visual_box(self, Vector3(0, 0.01, -9), Vector3(9, 0.02, 18), Color(0.5, 0.47, 0.42))
	_box(_nav, "Fountain", Vector3(0, 0.45, -7), Vector3(3, 0.9, 3), C_STONE)
	_visual_box(self, Vector3(0, 0.92, -7), Vector3(2.4, 0.04, 2.4), C_WATER)
	_visual_box(self, Vector3(0, 1.7, -7), Vector3(0.6, 1.6, 0.6), C_MARBLE)  # a statue of the collector
	_box(_nav, "ValetPodium", Vector3(-5, 0.55, -16.4), Vector3(0.8, 1.1, 0.6), C_DARK_WOOD)
	# Guest parking (east): the valet's cars, cover all the way to the garden stairs.
	for p in [Vector3(14, 0, -7), Vector3(18, 0, -7), Vector3(22, 0, -7), Vector3(26, 0, -7), Vector3(30, 0, -7),
			Vector3(14, 0, -14), Vector3(22, 0, -14), Vector3(30, 0, -14)]:
		_box(_nav, "Car", p + Vector3(0, 0.7, 0), Vector3(2, 1.4, 4.4), C_CAR)
	# The pool (west) with its loungers.
	_box(_nav, "Pool", Vector3(-31, 0.3, -10), Vector3(12, 0.6, 8), C_WATER)
	_visual_box(self, Vector3(-31, 0.01, -10), Vector3(13, 0.02, 9), C_MARBLE)
	for lx in [-36.0, -33.0, -28.0]:
		_box(_nav, "Lounger", Vector3(lx, 0.25, -16.5), Vector3(0.7, 0.5, 1.9), Color(0.85, 0.85, 0.8))
	# Things to knock over (#229): off the routes.
	_add_prop("PlantDrive", Vector3(-3.5, 0, -20.5), Vector3(0.6, 1.2, 0.6), Color(0.2, 0.5, 0.25), PI / 2)
	_add_prop("PlantPool", Vector3(-24.5, 0, -20.5), Vector3(0.6, 1.2, 0.6), Color(0.2, 0.5, 0.25), PI / 2)

	# Up to the main terrace: the front stairs, the garden stairs (east) and the
	# service stairs (west). The garage stairs inside make a fourth.
	_add_stairs("FrontStairs", Vector3(0, 0, -14), Vector3(0, Y1, -22), 5.0)
	_add_stairs("GardenStairs", Vector3(35, 0, -14), Vector3(35, Y1, -22), 2.0)
	_add_stairs("ServiceStairs", Vector3(-38.8, 0, -14), Vector3(-38.8, Y1, -22))
	# The terrace's balustrade, open where the stairs arrive.
	_add_railing(Vector3(-38, Y1, -22.1), Vector3(-2.5, Y1, -22.1))
	_add_railing(Vector3(2.5, Y1, -22.1), Vector3(34, Y1, -22.1))
	_add_railing(Vector3(36, Y1, -22.1), Vector3(39.8, Y1, -22.1))

	# The garden (east, public): hedges, a fountain, a gazebo, statues. The
	# guards walk it like a dog walk; the hedges are the cover.
	_visual_box(self, Vector3(27, Y1 + 0.01, -46), Vector3(26, 0.02, 48), Color(0.27, 0.42, 0.22))
	for h in [[Vector3(24, Y1, -30), Vector3(6, 1.6, 0.8)], [Vector3(33, Y1, -46), Vector3(6, 1.6, 0.8)],
			[Vector3(36, Y1, -60), Vector3(0.8, 1.6, 8)], [Vector3(26, Y1, -66), Vector3(6, 1.6, 0.8)],
			[Vector3(33.5, Y1, -36), Vector3(0.8, 1.6, 4)]]:
		_box(_nav, "Hedge", h[0] + Vector3(0, h[1].y / 2.0, 0), h[1], C_HEDGE)
	_box(_nav, "GardenFountain", Vector3(22, Y1 + 0.45, -52), Vector3(2.4, 0.9, 2.4), C_STONE)
	_visual_box(self, Vector3(22, Y1 + 0.92, -52), Vector3(1.9, 0.04, 1.9), C_WATER)
	for gp in [Vector3(30.4, 0, -52.4), Vector3(33.6, 0, -52.4), Vector3(30.4, 0, -55.6), Vector3(33.6, 0, -55.6)]:
		_box(_nav, "GazeboPost", Vector3(gp.x, Y1 + 1.3, gp.z), Vector3(0.3, 2.6, 0.3), Color(0.9, 0.9, 0.88))
	_visual_box(self, Vector3(32, Y1 + 2.7, -54), Vector3(4.2, 0.2, 4.2), Color(0.9, 0.9, 0.88))
	_box(_nav, "Statue", Vector3(20, Y1 + 0.9, -34), Vector3(0.6, 1.8, 0.6), C_MARBLE)
	_add_prop("GardenUrn", Vector3(38, Y1, -40), Vector3(0.6, 1.0, 0.6), C_STONE, PI / 2)

	# The service yard (west, staff): bins and crates by the kitchen door.
	_visual_box(self, Vector3(-32, Y1 + 0.01, -39), Vector3(16, 0.02, 34), Color(0.48, 0.46, 0.42))
	_box(_nav, "Bins", Vector3(-27, Y1 + 0.6, -36), Vector3(2.4, 1.2, 1.0), Color(0.2, 0.3, 0.22))
	_box(_nav, "Crates", Vector3(-28, Y1 + 0.6, -52), Vector3(1.2, 1.2, 2.4), C_PROP)
	# The back lawn (north, staff): a greenhouse to hide behind.
	_box(_nav, "Greenhouse", Vector3(-12, Y1 + 1.2, -66.5), Vector3(8, 2.4, 3), Color(0.6, 0.75, 0.7))


## The pool house and the garage, cut into the hill under the main terrace
## (storey 0), and the stairs up to the kitchen and down to the cellar.
func _build_underhill() -> void:
	# The main terrace over them, with the garage stairs' opening.
	_slab("UnderhillRoof", AABB(Vector3(-38, Y1, -36), Vector3(30, 1, 14)), [AABB(Vector3(-11.4, Y1, -35), Vector3(1.8, 1, 8))])
	# Their floor: the cellar's ceiling, with both stair openings down.
	_slab("UnderhillFloor", AABB(Vector3(-38, 0, -36), Vector3(30, 1, 14)),
		[AABB(Vector3(-37.4, 0, -33), Vector3(1.8, 1, 8)), AABB(Vector3(-21.9, 0, -34), Vector3(1.8, 1, 8))])
	_box(_nav, "HillSeam", Vector3(-25, 1.75, -29), Vector3(2, 3.5, 14), C_GRASS)

	# The pool house (public): changing rooms and a bar; stairs down to the pump room.
	_floor(Vector3(-32, 0.01, -29), Vector3(12, 0.02, 14), C_MARBLE, "tile")
	_wx(-22, -38, -26, [-32])
	_wx(-36, -38, -26)
	_wz(-38, -36, -22)
	_wz(-26, -36, -22)
	_box(_nav, "PoolBar", Vector3(-28, 0.55, -30), Vector3(0.8, 1.1, 4), C_WOOD)
	_add_stairs("PumpStairs", Vector3(-36.5, YB, -33), Vector3(-36.5, 0, -25))
	_add_railing(Vector3(-35.6, 0, -25), Vector3(-35.6, 0, -33))
	_add_railing(Vector3(-37.85, 0, -33), Vector3(-35.6, 0, -33))

	# The garage (staff): the valet's keycard door, the collector's cars, the
	# key cabinet; stairs up to the kitchen and down to the wine cellar.
	_floor(Vector3(-16, 0.01, -29), Vector3(16, 0.02, 14), Color(0.4, 0.4, 0.4), "concrete")
	_wx(-22, -24, -8, [-11])
	var door := _add_scripted_obstacle(KeycardDoorScript.new(), "garage_door", "GarageDoor",
		Vector3(-11, 1.5, -22), Vector3(1.8, 3, 0.25), Color(0.55, 0.55, 0.6))
	door.lock_name = "garage"
	_visual_box(self, Vector3(-18, 1.4, -21.82), Vector3(5.6, 2.8, 0.06), Color(0.5, 0.5, 0.52))  # the roller door (shut)
	_wx(-36, -24, -8)
	_wz(-24, -36, -22)
	_wz(-8, -36, -22)
	for cx in [-18.0, -14.0]:
		_box(_nav, "VintageCar", Vector3(cx, 0.7, -31), Vector3(2.2, 1.4, 4.6), Color(0.55, 0.1, 0.1) if cx < -16 else Color(0.15, 0.3, 0.2))
	_box(_nav, "KeyCabinet", Vector3(-23.4, 0.5, -24), Vector3(0.8, 1.0, 1.2), C_STEEL)
	_add_stairs("GarageStairs", Vector3(-10.5, 0, -27), Vector3(-10.5, Y1, -35))
	_add_stairs("CellarStairs", Vector3(-21, YB, -34), Vector3(-21, 0, -26))
	_add_railing(Vector3(-21.9, 0, -26), Vector3(-21.9, 0, -34))
	_add_railing(Vector3(-20.1, 0, -26), Vector3(-20.1, 0, -34))
	_add_railing(Vector3(-21.9, 0, -34), Vector3(-20.1, 0, -34))
	_add_prop("OilCan", Vector3(-9, 0, -30), Vector3(0.4, 0.7, 0.4), Color(0.6, 0.3, 0.1), PI / 2)


## The wine cellar and the pump room (storey -1), one crawl duct apart through
## the old foundations.
func _build_cellar() -> void:
	_slab("CellarFloor", AABB(Vector3(-38, YB, -36), Vector3(30, 1, 14)))
	_floor(Vector3(-36.5, YB + 0.01, -29), Vector3(3, 0.02, 14), Color(0.35, 0.35, 0.35), "concrete")
	_floor(Vector3(-17.5, YB + 0.01, -29), Vector3(19, 0.02, 14), Color(0.42, 0.33, 0.26), "tile")
	_wx(-22, -38, -8, [], YB)
	_wx(-36, -38, -8, [], YB)
	_wz(-38, -36, -22, [], YB)
	_wz(-8, -36, -22, [], YB)
	# The foundations between them: a wall each side, the duct through both.
	for wx in [-32.0, -27.0]:
		_wall_z(wx, -36, -29.7, true, YB)
		_wall_z(wx, -28.3, -22, true, YB)
		_add_lintel(Vector3(wx, YB, -29), false)
	_add_vent("CellarVent", Vector3(-32, YB, -29), Vector3(-27, YB, -29))
	_add_vent_grate("vent_pump", "VentPump", Vector3(-32, YB, -29), false)
	_add_vent_grate("vent_cellar", "VentCellar", Vector3(-27, YB, -29), false)
	# The pump room: the pool's pump and filter.
	_box(_nav, "Pump", Vector3(-34, YB + 0.6, -23.6), Vector3(1.2, 1.2, 1.2), C_STEEL)
	_box(_nav, "Filter", Vector3(-37, YB + 0.75, -23.2), Vector3(1.0, 1.5, 1.0), Color(0.3, 0.45, 0.55))
	# The wine cellar: racks (cover), the tasting table.
	for rx in [-17.0, -14.0, -11.0]:
		_box(_nav, "WineRack", Vector3(rx, YB + 1.0, -28), Vector3(0.6, 2.0, 7), C_DARK_WOOD)
	_box(_nav, "TastingTable", Vector3(-15, YB + 0.45, -34.2), Vector3(2, 0.9, 1), C_WOOD)
	_add_prop("WineBarrel", Vector3(-9, YB, -24), Vector3(0.7, 0.9, 0.7), C_WOOD, PI)


## The house's main floor (storey 1).
func _build_main_floor() -> void:
	_floor(Vector3(-16, Y1 + 0.01, -33), Vector3(16, 0.02, 14), Color(0.7, 0.7, 0.68), "tile")  # kitchen
	_floor(Vector3(-2, Y1 + 0.01, -30), Vector3(12, 0.02, 8), C_MARBLE, "tile")  # foyer
	_floor(Vector3(9, Y1 + 0.01, -30), Vector3(10, 0.02, 8), Color(0.3, 0.3, 0.35), "carpet")  # security
	_floor(Vector3(6, Y1 + 0.01, -41), Vector3(16, 0.02, 14), Color(0.55, 0.4, 0.26), "tile")  # ballroom parquet
	_floor(Vector3(-5, Y1 + 0.01, -41), Vector3(6, 0.02, 14), Color(0.6, 0.6, 0.58), "tile")  # servery
	_floor(Vector3(-16, Y1 + 0.01, -48), Vector3(16, 0.02, 16), C_CARPET, "carpet")  # dining
	_floor(Vector3(3, Y1 + 0.01, -52), Vector3(22, 0.02, 8), C_MARBLE, "tile")  # gallery
	_visual_box(self, Vector3(-5, Y1 + 0.01, -24), Vector3(38, 0.02, 4), C_STONE)  # the porch

	# Outer walls: the front doors (wide open: it's a party), the kitchen's
	# back door and the dining room's to the yard, the gallery's to the back
	# lawn, and the ballroom's and gallery's French doors onto the garden.
	_wx(-26, -24, 14, [[0, 1.5]], Y1)
	_wz(-24, -56, -26, [-50, -31], Y1)
	_wx(-56, -24, 14, [6], Y1)
	_wz(14, -56, -26, [-52, -44, -39], Y1)
	# Inside.
	_wz(-8, -56, -26, [-52, -45, -37], Y1)
	_wx(-40, -24, -8, [-16], Y1)
	_wx(-34, -8, 14, [-6, [1, 2.0]], Y1)
	_wz(-2, -48, -34, [-46], Y1)
	_wz(4, -34, -26, [-31], Y1)
	_wx(-48, -8, 14, [1, 11], Y1)

	# The kitchen: the garage stairs arrive here.
	_add_railing(Vector3(-11.4, Y1, -27), Vector3(-11.4, Y1, -35))
	_add_railing(Vector3(-9.6, Y1, -27), Vector3(-9.6, Y1, -35))
	_add_railing(Vector3(-11.4, Y1, -27), Vector3(-9.6, Y1, -27))
	_box(_nav, "KitchenIsland", Vector3(-17, Y1 + 0.5, -32), Vector3(5, 1, 1.4), C_MARBLE)
	_box(_nav, "KitchenCounter", Vector3(-20, Y1 + 0.5, -39.3), Vector3(6, 1, 0.8), C_MARBLE)
	_box(_nav, "Fridge", Vector3(-23.4, Y1 + 1, -27), Vector3(0.8, 2, 1), C_STEEL)
	_add_prop("KitchenBin", Vector3(-12.5, Y1, -38.8), Vector3(0.45, 0.8, 0.45), Color(0.25, 0.3, 0.28), PI / 2)
	# The servery: the back stairs up to the hall.
	_add_stairs("BackStairs", Vector3(-3, Y1, -36), Vector3(-3, Y2, -44))
	_box(_nav, "ServeryShelf", Vector3(-7.6, Y1 + 1, -41), Vector3(0.6, 2, 2.4), C_WOOD)
	# The foyer: the pay phone, plants.
	_add_pay_phone(Vector3(-7.75, Y1 + 1.3, -28), false)
	_add_prop("PlantFoyerW", Vector3(-6.5, Y1, -27), Vector3(0.6, 1.2, 0.6), Color(0.2, 0.5, 0.25), 0.0)
	_add_prop("PlantFoyerE", Vector3(3, Y1, -27), Vector3(0.6, 1.2, 0.6), Color(0.2, 0.5, 0.25), 0.0)

	# The ballroom (the landmark): double height, the grand stair up the middle
	# to the mezzanine, a chandelier, the party. Variant: the party's layout.
	_add_stairs("GrandStairs", Vector3(6, Y1, -38), Vector3(6, Y2, -46), 2.4)
	# (The chandelier, the coffers and the columns: MansionArchitecture.)
	if choice("party", 2) == 0:
		_box(_nav, "Bar", Vector3(10, Y1 + 0.55, -36.2), Vector3(4, 1.1, 0.8), C_DARK_WOOD)
		_box(_nav, "BandStage", Vector3(1.5, Y1 + 0.25, -42), Vector3(3, 0.5, 4), C_DARK_WOOD)
		_box(_nav, "Buffet", Vector3(11, Y1 + 0.45, -42), Vector3(1, 0.9, 4), Color(0.9, 0.9, 0.88))
	else:
		_box(_nav, "Bar", Vector3(1, Y1 + 0.55, -42), Vector3(0.8, 1.1, 4), C_DARK_WOOD)
		_box(_nav, "BandStage", Vector3(10.5, Y1 + 0.25, -42), Vector3(3, 0.5, 4), C_DARK_WOOD)
		_box(_nav, "Buffet", Vector3(10, Y1 + 0.45, -36.2), Vector3(4, 0.9, 0.8), Color(0.9, 0.9, 0.88))
	# The dining room.
	_box(_nav, "DiningTable", Vector3(-16, Y1 + 0.4, -48), Vector3(8, 0.8, 1.6), C_WOOD)
	_box(_nav, "Sideboard", Vector3(-23.5, Y1 + 0.5, -44), Vector3(0.8, 1, 3), C_DARK_WOOD)
	_add_prop("DiningChair", Vector3(-12, Y1, -46.4), Vector3(0.5, 0.9, 0.5), C_WOOD, PI)
	# The gallery: paintings, and alarmed display cases (variant: the jackpot).
	for p in [Vector3(-5, Y1 + 2, -48.2), Vector3(7, Y1 + 2, -48.2), Vector3(-3, Y1 + 2, -55.8), Vector3(10, Y1 + 2, -55.8)]:
		_visual_box(self, p, Vector3(1.8, 1.2, 0.05), Color(0.6, 0.35, 0.2))
	var jackpot := choice("cases", 3)
	for i in CASE_SPOTS.size():
		var p: Vector3 = CASE_SPOTS[i]
		_box(_nav, "CaseBase%d" % i, p + Vector3(0, 0.175, 0), Vector3(1.4, 0.35, 0.8), C_DARK_WOOD)
		var case := _add_scripted_obstacle(DisplayCaseScript.new(), "case:%d" % i, "Case%d" % i,
			p + Vector3(0, 0.7, 0), Vector3(1.4, 0.7, 0.8), C_GLASS)
		var value: int = CASE_VALUES[(i + jackpot) % CASE_VALUES.size()]
		case.locked_bags.append(_add_loot("Jewel%d" % i, p + Vector3(0, 0.6, 0), value, "jewelry", true, true))


## The upper floor (storey 2) and the balcony.
func _build_upper_floor() -> void:
	# The floor: open over the ballroom (the atrium) and the back stairs.
	_slab("UpperFloor", AABB(Vector3(-24, Y2, -56), Vector3(38, 1, 30)),
		[AABB(Vector3(0, Y2, -46), Vector3(12, 1, 10)), AABB(Vector3(-3.9, Y2, -44), Vector3(1.8, 1, 8))])
	_floor(Vector3(-5, Y2 + 0.01, -41), Vector3(6, 0.02, 30), C_CARPET, "carpet")  # the hall
	_floor(Vector3(-16, Y2 + 0.01, -41), Vector3(16, 0.02, 30), Color(0.35, 0.3, 0.4), "carpet")  # guest room, library
	_floor(Vector3(6, Y2 + 0.01, -30), Vector3(16, 0.02, 8), Color(0.5, 0.45, 0.55), "carpet")  # master, S room
	_floor(Vector3(6, Y2 + 0.01, -52), Vector3(16, 0.02, 8), Color(0.3, 0.25, 0.2), "carpet")  # study, N room
	for strip in [[Vector3(-1, 0, -41), Vector3(2, 0, 10)], [Vector3(13, 0, -41), Vector3(2, 0, 10)],
			[Vector3(6, 0, -35), Vector3(16, 0, 2)], [Vector3(6, 0, -47), Vector3(16, 0, 2)]]:
		_floor(Vector3(strip[0].x, Y2 + 0.01, strip[0].z), Vector3(strip[1].x, 0.02, strip[1].z), C_CARPET, "carpet")  # mezzanine

	# Outer walls: three French doors onto the balcony (one left open: variant).
	_wx(-26, -24, 14, [], Y2)
	_wz(-24, -56, -26, [], Y2)
	_wx(-56, -24, 14, [], Y2)
	_wz(14, -56, -26, [-52, -41, -30], Y2)
	var doors := [-30.0, -41.0, -52.0]
	var open := open_balcony_door()
	for i in doors.size():
		if i != open:
			var shut := _box(_nav, "BalconyDoor%d" % i, Vector3(14, Y2 + WALL_H / 2.0, doors[i]), Vector3(0.25, WALL_H, 1.8), C_DARK_WOOD)
			shut.set_meta("no_paint", true)  # a door, not wall: room paint leaves it be (MansionArchitecture)
	# Inside: the hall's doors, the mezzanine's walls with the two candidate
	# safe rooms (S at z -34, N at z -48) and the master bedroom and study.
	_wz(-8, -56, -26, [-44, -31], Y2)
	_wx(-40, -24, -8, [], Y2)
	_wz(-2, -56, -26, [-46], Y2)
	_wz(2, -34, -26, [], Y2)
	_wz(4, -56, -48, [], Y2)
	_wx(-34, -2, 14, [0, 7], Y2)
	_wx(-48, -2, 14, [1, 9], Y2)
	# The mezzanine's railings round the atrium, open where the grand stair arrives.
	_add_railing(Vector3(0, Y2, -36), Vector3(12, Y2, -36))
	_add_railing(Vector3(0, Y2, -36), Vector3(0, Y2, -46))
	_add_railing(Vector3(12, Y2, -36), Vector3(12, Y2, -46))
	_add_railing(Vector3(0, Y2, -46), Vector3(4.8, Y2, -46))
	_add_railing(Vector3(7.2, Y2, -46), Vector3(12, Y2, -46))
	# Round the back stairs' opening in the hall.
	_add_railing(Vector3(-3.9, Y2, -36), Vector3(-3.9, Y2, -44))
	_add_railing(Vector3(-3.9, Y2, -36), Vector3(-2.1, Y2, -36))
	# The attic stairs up to the sun deck.
	_add_stairs("AtticStairs", Vector3(-6.2, Y2, -54.8), Vector3(-6.2, Y3, -46.8))

	# The study: the keyed door, a wall safe, the desk with two cash drawers.
	_add_obstacle("office_door", "StudyDoor", Vector3(9, Y2 + 1.5, -48), Vector3(1.8, 3, 0.25), C_DARK_WOOD)
	_box(_nav, "StudyDesk", Vector3(7, Y2 + 0.5, -55), Vector3(2.4, 1, 1), C_DARK_WOOD)
	_box(_nav, "StudyShelf", Vector3(4.5, Y2 + 1, -50.5), Vector3(0.6, 2, 2.4), C_WOOD)
	var safe := _add_scripted_obstacle(SafeScript.new(), "safe", "Safe",
		Vector3(13.35, Y2 + 0.6, -54.8), Vector3(1.0, 1.2, 1.4), C_STEEL)
	for i in 2:
		safe.locked_bags.append(_add_loot("Safe%d" % i, Vector3(13.35, Y2 + 0.4, -54.4 - i * 0.8), 3000, "safe", false, true))
	_add_loot("Drawer0", Vector3(6.1, Y2 + 1.25, -55), 1000, "drawer")
	_add_loot("Drawer1", Vector3(7.9, Y2 + 1.25, -55), 1000, "drawer")
	_add_prop("StudyChair", Vector3(7, Y2, -53.8), Vector3(0.5, 0.9, 0.5), Color(0.15, 0.15, 0.18), PI / 2)
	# The master bedroom: the bed, a dresser with the jewel box.
	_box(_nav, "MasterBed", Vector3(8, Y2 + 0.3, -27.6), Vector3(3, 0.6, 2.4), Color(0.85, 0.82, 0.78))
	_box(_nav, "Dresser", Vector3(12.5, Y2 + 0.4, -26.6), Vector3(2, 0.8, 0.5), C_WOOD)
	_add_loot("JewelBox", Vector3(12.5, Y2 + 1.05, -26.6), 1500, "jewelry", true)
	# The guest room and the library.
	_box(_nav, "GuestBed", Vector3(-16, Y2 + 0.3, -27.5), Vector3(2.2, 0.6, 2.2), Color(0.8, 0.8, 0.85))
	for lz in [-44.0, -50.0]:
		_box(_nav, "Bookcase", Vector3(-23.5, Y2 + 1.1, lz), Vector3(0.6, 2.2, 4), C_WOOD)
	_box(_nav, "ReadingTable", Vector3(-15, Y2 + 0.4, -48), Vector3(2, 0.8, 1.2), C_WOOD)

	# The safe room (variant: N or S) behind the steel door, its lasers and the
	# collector's prize; the other room is a closet with its door open.
	var north := safe_north()
	var at := Vector3(1, Y2 + 1.5, -48) if north else Vector3(0, Y2 + 1.5, -34)
	var vault := _add_obstacle("vault", "SafeRoomDoor", at, Vector3(2.2, 3, 0.5), C_STEEL)
	var wheel := _visual_box(vault, Vector3(0, 0, 0.3 if north else -0.3), Vector3(0.7, 0.7, 0.1), C_GOLD)
	wheel.set_meta("dress_hides", true)  # the model has its own wheel (#271)
	if north:
		_add_laser_grid("SafeLasers", AABB(Vector3(-1.85, Y2 - 1, -51.2), Vector3(5.7, 4, 1.4)))
		_add_loot("PrizeBag", Vector3(1, Y2 + 0.25, -55), 12000, "vault")
		_add_loot("Vault0", Vector3(-1, Y2 + 0.25, -54.5), 5000, "vault")
		_add_loot("Vault1", Vector3(3, Y2 + 0.25, -54.5), 5000, "vault")
		_add_loot("ClosetBag", Vector3(-1, Y2 + 0.25, -27.5), 1500, "jewelry", true)
	else:
		_add_laser_grid("SafeLasers", AABB(Vector3(-1.85, Y2 - 1, -32.4), Vector3(3.7, 4, 1.4)))
		_add_loot("PrizeBag", Vector3(0, Y2 + 0.25, -27.2), 12000, "vault")
		_add_loot("Vault0", Vector3(-1.2, Y2 + 0.25, -28), 5000, "vault")
		_add_loot("Vault1", Vector3(1.2, Y2 + 0.25, -28), 5000, "vault")
		_add_loot("ClosetBag", Vector3(-1, Y2 + 0.25, -54.5), 1500, "jewelry", true)
	_visual_box(self, Vector3(1, Y2 + 1.2, -55.6) if north else Vector3(0, Y2 + 1.2, -26.4), Vector3(1.2, 1.2, 0.3), C_GOLD)  # the pedestal's glow

	# The balcony along the garden side: stairs down to the garden and up to the
	# sun deck's pergola.
	_slab("BalconyFloor", AABB(Vector3(14, Y2, -56), Vector3(4, 1, 30)))
	_floor(Vector3(16, Y2 + 0.01, -41), Vector3(4, 0.02, 30), C_STONE, "tile")
	_add_railing(Vector3(18, Y2, -26), Vector3(18, Y2, -39.2))
	_add_railing(Vector3(18, Y2, -40.8), Vector3(18, Y2, -56))
	_add_railing(Vector3(14, Y2, -26.06), Vector3(18, Y2, -26.06))
	_add_railing(Vector3(14, Y2, -55.94), Vector3(18, Y2, -55.94))
	_add_stairs("BalconyStairs", Vector3(26, Y1, -40), Vector3(18, Y2, -40))
	_add_stairs("DeckStairs", Vector3(16.8, Y2, -42), Vector3(16.8, Y3, -50))


## The roof (storey 3): the sun deck, the skylight over the study, the pergola
## over the balcony's north end.
func _build_roof() -> void:
	_add_roof("Roof", AABB(Vector3(-24, Y2, -56), Vector3(38, 1, 30)),
		[AABB(Vector3(-7.1, Y2, -54.8), Vector3(1.8, 1, 8)), AABB(Vector3(8.2, Y2, -53.8), Vector3(1.6, 1, 1.6))])
	_add_skylight("skylight", "Skylight", Vector3(9, Y2, -53), Vector2(1.6, 1.6))
	_slab("PergolaDeck", AABB(Vector3(14, Y3, -56), Vector3(4, 1, 6)))
	_floor(Vector3(-5, Y3 + 0.01, -41), Vector3(38, 0.02, 30), Color(0.62, 0.5, 0.36), "tile")
	_floor(Vector3(16, Y3 + 0.01, -53), Vector3(4, 0.02, 6), Color(0.62, 0.5, 0.36), "tile")  # the pergola deck
	# Railings round the deck's edges and the attic stairs' opening.
	_add_railing(Vector3(-24, Y3, -26.06), Vector3(14, Y3, -26.06))
	_add_railing(Vector3(-23.94, Y3, -26), Vector3(-23.94, Y3, -56))
	_add_railing(Vector3(-24, Y3, -55.94), Vector3(18, Y3, -55.94))
	_add_railing(Vector3(13.94, Y3, -26), Vector3(13.94, Y3, -50))
	_add_railing(Vector3(17.94, Y3, -50), Vector3(17.94, Y3, -56))
	_add_railing(Vector3(14, Y3, -50), Vector3(16, Y3, -50))
	_add_railing(Vector3(-7.1, Y3, -46.8), Vector3(-7.1, Y3, -54.8))
	_add_railing(Vector3(-5.3, Y3, -46.8), Vector3(-5.3, Y3, -54.8))
	_add_railing(Vector3(-7.1, Y3, -54.8), Vector3(-5.3, Y3, -54.8))
	# The sun deck: a hot tub, loungers, a bar cart (and someone's forgotten tiara).
	_box(_nav, "HotTub", Vector3(-14, Y3 + 0.45, -40), Vector3(3, 0.9, 3), C_WATER)
	for lx in [-19.0, -17.0, -11.0, -9.0]:
		_box(_nav, "DeckLounger", Vector3(lx, Y3 + 0.25, -32), Vector3(0.7, 0.5, 1.9), Color(0.9, 0.9, 0.85))
	_box(_nav, "DeckBar", Vector3(-2, Y3 + 0.55, -30), Vector3(3, 1.1, 0.8), C_WOOD)
	_add_loot("TiaraBag", Vector3(-12, Y3 + 0.25, -38.2), 1200, "jewelry", true)
	_visual_box(self, Vector3(16, Y3 + 2.6, -53), Vector3(4.2, 0.15, 6.2), Color(0.9, 0.9, 0.88))  # the pergola's slats


## The security room (the panel, the tapes), cameras, alarm lights, the
## restricted areas and the hostage area.
func _build_security() -> void:
	_box(_nav, "SecurityDesk", Vector3(9, Y1 + 0.5, -28), Vector3(3, 1, 1), C_STEEL)
	_add_obstacle("panel", "SecurityPanel", Vector3(13.8, Y1 + 1.3, -31), Vector3(0.2, 0.9, 1.4), Color(0.1, 0.55, 0.6))
	_add_tape_recorder(Vector3(13.5, Y1 + 0.6, -27.3), Vector3(0.6, 1.2, 1.0))

	_add_camera("CamDrive", Vector3(-16, 3.0, -21.6), deg_to_rad(-120))
	_add_camera("CamFoyer", Vector3(3.6, Y1 + 3.0, -26.4), deg_to_rad(45))
	_add_camera("CamGarden", Vector3(39.4, Y1 + 3.0, -22.6), deg_to_rad(45))
	_add_camera("CamMezzanine", Vector3(13.6, Y2 + 3.0, -34.4), deg_to_rad(45))
	_add_camera("CamCellar", Vector3(-8.4, YB + 3.0, -22.4), deg_to_rad(45))
	_add_camera("CamBackLawn", Vector3(-39.4, Y1 + 3.0, -69.4), deg_to_rad(-135))

	for pos in [Vector3(6, Y1 + 3.3, -41), Vector3(-2, Y1 + 3.0, -30), Vector3(-16, 3.0, -29), Vector3(-17, YB + 3.0, -29),
			Vector3(-5, Y2 + 3.0, -40), Vector3(0, 3.0, 4)]:
		_add_alarm_light(pos)

	# Casing: staff only. Tall boxes span the storeys they cover (Storey.in_area).
	_add_restricted(AABB(Vector3(-38, YB - 1, -36), Vector3(30, 4, 14)))  # the cellar and pump room
	_add_restricted(AABB(Vector3(-24, -1, -36), Vector3(16, 4, 14)))  # the garage
	_add_restricted(AABB(Vector3(-24, Y1 - 1, -40), Vector3(16, 4, 14)))  # the kitchen
	_add_restricted(AABB(Vector3(-8, Y1 - 1, -48), Vector3(6, 4, 14)))  # the servery
	_add_restricted(AABB(Vector3(4, Y1 - 1, -34), Vector3(10, 4, 8)))  # the security room
	_add_restricted(AABB(Vector3(-40, Y1 - 1, -56), Vector3(16, 4, 34)))  # the service yard
	_add_restricted(AABB(Vector3(-40, Y1 - 1, -70), Vector3(54, 4, 14)))  # the back lawn
	_add_restricted(AABB(Vector3(-24, Y2 - 1, -56), Vector3(42, 8, 30)))  # upstairs, the balcony and the roof

	# Hostages (#55): the dance floor at the foot of the grand stair.
	_add_hostage_area(AABB(Vector3(7.5, Y1 - 1, -47.6), Vector3(5, 4, 3)))


## Guards, staff, guests and the collector.
func _build_people() -> void:
	# Variant (#81): two sets of patrol loops.
	if choice("guards", 2) == 0:
		_add_guard("GuardDoor", [Vector3(-6, Y1, -24), Vector3(6, Y1, -24)])
		_add_guard("GuardGarden", [Vector3(22, Y1, -26), Vector3(37, Y1, -26), Vector3(37, Y1, -66), Vector3(20, Y1, -66), Vector3(20, Y1, -44)])
		_add_guard("GuardUpstairs", [Vector3(-5, Y2, -28), Vector3(-4, Y2, -50), Vector3(-1, Y2, -47), Vector3(13, Y2, -47), Vector3(13, Y2, -35), Vector3(3, Y2, -35)])
		_add_guard("GuardBack", [Vector3(-36, Y1, -26), Vector3(-36, Y1, -64), Vector3(10, Y1, -64)])
	else:
		_add_guard("GuardDoor", [Vector3(-3, Y1, -30), Vector3(-3, Y1, -24.5), Vector3(3, Y1, -24.5), Vector3(3, Y1, -30)])
		_add_guard("GuardGarden", [Vector3(37, Y1, -66), Vector3(37, Y1, -26), Vector3(22, Y1, -26), Vector3(20, Y1, -44), Vector3(20, Y1, -66)])
		_add_guard("GuardUpstairs", [Vector3(13, Y2, -35), Vector3(13, Y2, -47), Vector3(-1, Y2, -47), Vector3(-4, Y2, -52), Vector3(-5, Y2, -28)])
		_add_guard("GuardBack", [Vector3(10, Y1, -64), Vector3(-30, Y1, -62), Vector3(-36, Y1, -26)])
	# Variant: the cellar guard walks the garage and the cellar, or the pump
	# room and the pool house (then the vent is the hard way in).
	if choice("cellar", 2) == 0:
		_add_guard("GuardCellar", [Vector3(-16, 0, -24.5), Vector3(-11, YB, -34.6), Vector3(-24, YB, -34.6)])
	else:
		_add_guard("GuardCellar", [Vector3(-34, YB, -25.2), Vector3(-34, YB, -34.5), Vector3(-30, 0, -27)])

	# The valet (staff: his keycard opens the garage) and the waiter.
	_add_civilian("Valet", Vector3(-5, 0, -15), [Vector3(16, 0, -10.5), Vector3(-9, 0, -19.5)], Color(0.15, 0.15, 0.2), true)
	if choice("party", 2) == 0:
		_add_civilian("Guest1", Vector3(2, Y1, -39), [Vector3(4, Y1, -44.5), Vector3(9, Y1, -40)], Color(0.6, 0.2, 0.3))
		_add_civilian("Guest2", Vector3(11, Y1, -45.5), [Vector3(8.5, Y1, -46.8), Vector3(12.5, Y1, -38)], Color(0.2, 0.35, 0.55))
		_add_civilian("Guest3", Vector3(-0.5, Y1, -45.5), [Vector3(3, Y1, -36), Vector3(-0.5, Y1, -38)], Color(0.55, 0.5, 0.25))
	else:
		_add_civilian("Guest1", Vector3(24, Y1, -34), [Vector3(28, Y1, -44), Vector3(22, Y1, -47)], Color(0.6, 0.2, 0.3))
		_add_civilian("Guest2", Vector3(0, Y1, -51), [Vector3(10, Y1, -50.5), Vector3(-5, Y1, -50.5)], Color(0.2, 0.35, 0.55))
		_add_civilian("Guest3", Vector3(9, Y1, -44.5), [Vector3(3, Y1, -39), Vector3(9, Y1, -38.5)], Color(0.55, 0.5, 0.25))
	_add_civilian("Waiter", Vector3(-5, Y1, -42), [Vector3(9, Y1, -38.5), Vector3(-14, Y1, -37)], Color(0.92, 0.92, 0.9), true)

	# The collector: a keyholder who opens the safe room when escorted to it
	# (teller.gd: heist.gd's vault rules), watching his party from the mezzanine.
	collector = TellerScript.new()
	collector.name = "Collector"
	collector.heist = heist
	collector.interact_id = "collector"
	collector.role_name = "collector"
	collector.open_time = 18.0
	collector.alarm_text = "The collector hit the panic button!"
	collector.vault_lock_name = "safe room"
	collector.color = Color(0.35, 0.12, 0.35)
	collector.position = _m(Vector3(10, Y2, -35))
	add_child(collector)
	keyholder = collector


# --- Ways in (#259) ----------------------------------------------------------------

## From the mezzanine's north strip at `x` to the safe room's prize.
func _tail_north_strip(x: float) -> Array:
	if safe_north():
		return [Vector3(x, Y2, -47), Vector3(1, Y2, -47), Vector3(1, Y2, -49.5), Vector3(1, Y2, -52.5)]
	return [Vector3(x, Y2, -47), Vector3(-1, Y2, -47), Vector3(-1, Y2, -35), Vector3(0, Y2, -35),
		Vector3(0, Y2, -32.5), Vector3(0, Y2, -30.5)]


## From the mezzanine's east strip at `z` to the prize.
func _tail_east_strip(z: float) -> Array:
	if safe_north():
		return [Vector3(13, Y2, z), Vector3(13, Y2, -47)] + _tail_north_strip(13)
	return [Vector3(13, Y2, z), Vector3(13, Y2, -35), Vector3(0, Y2, -35), Vector3(0, Y2, -32.5), Vector3(0, Y2, -30.5)]


## From inside the master bedroom, out by its door to the mezzanine, to the prize.
func _tail_master_bedroom() -> Array:
	var out := [Vector3(7, Y2, -31.5), Vector3(7, Y2, -35)]
	if safe_north():
		return out + [Vector3(-1, Y2, -35), Vector3(-1, Y2, -47), Vector3(1, Y2, -47), Vector3(1, Y2, -49.5), Vector3(1, Y2, -52.5)]
	return out + [Vector3(0, Y2, -35), Vector3(0, Y2, -32.5), Vector3(0, Y2, -30.5)]


## From inside the study, out by its keyed door, to the prize.
func _tail_study() -> Array:
	return [Vector3(9, Y2, -50.5), Vector3(9, Y2, -47)] + _tail_north_strip(9)


## The staff way up: the garage stairs into the kitchen, the servery's back
## stairs to the hall, the hall's door onto the mezzanine.
func _staff_way_up() -> Array:
	return [Vector3(-10.5, 0, -26), Vector3(-10.5, 0, -27), Vector3(-10.5, Y1, -35), Vector3(-10.5, Y1, -37),
		Vector3(-9.2, Y1, -37), Vector3(-6.5, Y1, -37), Vector3(-5.5, Y1, -35), Vector3(-3, Y1, -35), Vector3(-3, Y1, -36),
		Vector3(-3, Y2, -44), Vector3(-3, Y2, -45.5), Vector3(-1, Y2, -46.2)]


## The garden way up to the balcony (from the garden at `from`).
func _to_balcony(from: Vector3) -> Array:
	return [from, Vector3(26, Y1, -40), Vector3(18, Y2, -40)]


## The gates every way in shares at the end: the safe room, and the study's
## door when the way goes through it.
func _end_gates(through_study: bool) -> Array:
	return (["office_door"] if through_study else []) + ["vault"]


## The ways in (#259): social, two quiet ones on the ground, one quiet one up
## the garden, the roof, and loud. Unmirrored; they follow the layout seed.
func approaches() -> Array[Dictionary]:
	var street := [Vector3(0, 0, 3), Vector3(0, 0, -2)]
	# The garden and the balcony: in by whichever French door was left open.
	var garden := street + [Vector3(12, 0, -2), Vector3(35, 0, -2), Vector3(35, 0, -12.5), Vector3(35, 0, -14),
		Vector3(35, Y1, -22), Vector3(35, Y1, -24)] + _to_balcony(Vector3(28, Y1, -40)) + [Vector3(16.5, Y2, -40)]
	var through_study := false
	match open_balcony_door():
		0:
			garden += [Vector3(15.5, Y2, -30), Vector3(12, Y2, -30)] + _tail_master_bedroom()
		1:
			garden += [Vector3(15.5, Y2, -41)] + _tail_east_strip(-41)
		_:
			garden += [Vector3(15, Y2, -41.5), Vector3(15, Y2, -52), Vector3(12, Y2, -52)] + _tail_study()
			through_study = true
	var aps: Array[Dictionary] = [
		{"id": "valet", "name": "Valet: the garage card", "kind": "social", "gates": ["garage_door"] + _end_gates(false),
			"path": street + [Vector3(-6, 0, -4), Vector3(-11, 0, -19), Vector3(-11, 0, -23.5)] + _staff_way_up()
				+ _tail_north_strip(-1)},
		{"id": "cellar", "name": "Wine cellar vent", "kind": "quiet", "gates": ["vent_pump", "vent_cellar"] + _end_gates(false),
			"path": street + [Vector3(-22, 0, -3), Vector3(-22, 0, -18), Vector3(-32, 0, -20), Vector3(-32, 0, -23.5),
				Vector3(-36.5, 0, -24.2), Vector3(-36.5, 0, -25), Vector3(-36.5, YB, -33), Vector3(-36.5, YB, -34.8),
				Vector3(-34, YB, -34.8), Vector3(-34, YB, -29), [Vector3(-32.7, YB, -29), "crouch"],
				[Vector3(-27.4, YB, -29), "crouch"], [Vector3(-26.3, YB, -29), "crouch"], Vector3(-25, YB, -29),
				Vector3(-24, YB, -35), Vector3(-21, YB, -35.2), Vector3(-21, YB, -34), Vector3(-21, 0, -26),
				Vector3(-21, 0, -24.8)] + _staff_way_up() + _tail_north_strip(-1)},
		{"id": "garden", "name": "Garden and balcony", "kind": "quiet", "gates": _end_gates(through_study), "path": garden},
		{"id": "skylight", "name": "Sun deck skylight", "kind": "quiet", "gates": ["skylight"] + _end_gates(true),
			"path": street + [Vector3(-38.8, 0, -2), Vector3(-38.8, 0, -12.5), Vector3(-38.8, 0, -14), Vector3(-38.8, Y1, -22),
				Vector3(-38.8, Y1, -24), Vector3(-36, Y1, -62), Vector3(24, Y1, -62)] + _to_balcony(Vector3(27.5, Y1, -40))
				+ [Vector3(16.8, Y2, -41), Vector3(16.8, Y2, -42), Vector3(16.8, Y3, -50), Vector3(16.8, Y3, -51),
				Vector3(10.5, Y3, -52), [Vector3(9, Y3, -53), "drop"], [Vector3(9, Y2, -53), "drop"]] + _tail_study()},
		{"id": "front", "name": "Front doors, through the party", "kind": "loud", "gates": _end_gates(false),
			"path": street + [Vector3(3.2, 0, -5), Vector3(3.2, 0, -10), Vector3(0, 0, -12.5), Vector3(0, 0, -14),
				Vector3(0, Y1, -22), Vector3(0, Y1, -24), Vector3(0, Y1, -28), Vector3(1, Y1, -35.5), Vector3(6, Y1, -37),
				Vector3(6, Y1, -38), Vector3(6, Y2, -46)] + _tail_north_strip(6)},
	]
	for a in aps:
		a.path = _dedupe(a.path)
	return aps


## A path without repeated points (tails start where the way before them ends).
static func _dedupe(path: Array) -> Array:
	var out := []
	for item in path:
		if not out.is_empty() and str(out[-1]) == str(item):
			continue
		out.append(item)
	return out
