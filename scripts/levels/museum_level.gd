class_name MuseumLevel
extends Level
## City Museum, night gala (#259, big maps spec §6): a five-level building, a
## basement to the roof. A gala fills the atrium; the galleries around it are
## closed for the night. The prize is a marked painting in one of three sealed
## cases (the seed picks which gallery) and the gallery pieces in the others.
##
## Building x -28..28, z -46..-6 (north is -z); storey k's floor at Storey.y(k).
## The west alley (fire escape to the roof) and the east loading-bay ramp (down
## to the basement) are outdoors. Street and van south, as everywhere.
##
##           x=-28      -20      -10        0        10       20       28
##   z=-46  +--------+--------+-----------------+--------+--------+
##          | WEST   | DONORS' HALL (L0) / NORTH CORRIDOR  | EAST   |
##          | STAIRS | (L1, L2) / ARCHIVE (basement)       | STAIRS |
##   z=-36  +--------+--------+----[staff door L1]----+-----+--------+
##          |  L0 antiquities |   . . . . . . . . . .   | L0 kitchen       |
##          |  L1 old masters |   :  ATRIUM (3 storeys) | L1 modern wing   |
##          |  L2 sculpture   |   :  gala, glass roof   | L2 lab / office  |
##   z=-16  |     hall        |   : . . . . . . . . .   +------------------+
##          |  (lasers, roof  |   lobby (L0)            | L0 cloakroom     |
##   z=-6   +--skylight)------+------[front door]-------+------------------+
##          ^ fire door (L0) + fire escape (alley)       loading ramp > (basement)
##
##   Basement (z -46..-24): archive, security office (panel, tapes), the
##   strongroom (reserve collection), receiving (the loading bay's door).
##   Atrium void x -7.5..7.5, z -32..-20, ringed by balconies on L1 and L2.

const TellerScript := preload("res://scripts/gameplay/teller.gd")
const ChainedGateScript := preload("res://scripts/gameplay/obstacles/chained_gate.gd")
const DisplayCaseScript := preload("res://scripts/gameplay/obstacles/display_case.gd")
const KeycardDoorScript := preload("res://scripts/gameplay/obstacles/keycard_door.gd")

## Job brief shown at staging (#47). Never names a tool.
const BRIEF: Array[String] = [
	"GALA — the atrium is packed: guests, waiters, the curator",
	"GALLERIES — closed tonight; a badge door off the balcony",
	"CASES — alarmed glass; the paintings are upstairs",
	"SCULPTURE HALL — lasers, wired to the cameras",
	"BASEMENT — a chained loading bay and the strongroom",
	"STAFF — a registrar who opens the strongroom",
]

const B := -3.7  # Storey.y(-1)
const S1 := 3.7  # Storey.y(1)
const S2 := 7.4
const SR := 11.1  # the roof
## The atrium's void through L1, L2 and the roof (x/z; y is set per slab).
const VOID := Rect2(-7.5, -32, 15, 12)
const C_MARBLE := Color(0.72, 0.7, 0.66)
const C_GALLERY := Color(0.42, 0.3, 0.24)
const C_GLASS := Color(0.7, 0.9, 1.0, 0.35)
const C_ROOF_GLASS := Color(0.6, 0.8, 0.95, 0.3)
const C_FENCE := Color(0.5, 0.52, 0.55)
const C_ART := Color(0.75, 0.6, 0.3)
## The three galleries the marked painting can hang in: [case spot, where].
const PAINTING_SPOTS: Array = [
	[Vector3(-19, S1, -24), "old masters gallery"],
	[Vector3(19, S1, -24), "modern wing"],
	[Vector3(-19, S2, -32), "sculpture hall"],
]
const PAINTING_VALUE := 4000
const ANTIQUITY_SPOTS: Array[Vector3] = [
	Vector3(-23, 0, -15), Vector3(-15, 0, -15), Vector3(-23, 0, -22),
	Vector3(-15, 0, -22), Vector3(-23, 0, -29), Vector3(-15, 0, -29),
]
const ANTIQUITY_VALUES: Array[int] = [1500, 2500, 2000, 3000, 1500, 2000]
const CRATE_VALUE := 5000
const PAINTING_TEXT := "THE PAINTING"  # the marked case's label

var registrar: Node3D


func level_id() -> String:
	return "museum"


func display_name() -> String:
	return I18n.pack("City Museum")  # translated where shown


func brief() -> Array[String]:
	return BRIEF


## No vault, cash drawers, safe or trucks here.
func objective_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in super.objective_ids():
		if not id in ["vault_cracker", "drawer_thief", "safecracker", "dispatcher", "wrong_truck"]:
			ids.append(id)
	return ids


func ground() -> AABB:
	return AABB(Vector3(-44, -0.5, -58), Vector3(88, 0.5, 78))


## The two stairwells' flights down to the basement, and the loading bay's ramp and apron.
func ground_holes() -> Array[Rect2]:
	return [Rect2(-23, -44, 2, 6), Rect2(21, -44, 2, 6), Rect2(30, -22, 4, 10), Rect2(28, -34, 7, 12)]


## Variant (#259): which gallery holds the marked painting (0..2).
func painting() -> int:
	return choice("painting", 3)


## Variant: which stairwell's L1 door is locked (0 = west, 1 = east).
func locked_stairwell() -> int:
	return choice("stairwell", 2)


## Hard: a guard walking the L1 galleries through the north corridor.
func extra_guard_route() -> Array[Vector3]:
	return [Vector3(-19, S1, -14), Vector3(-15, S1, -40), Vector3(15, S1, -40), Vector3(19, S1, -14)]


## The job (#227): the marked painting (a sealed case: cut it, don't smash it),
## the curator's catalogue upstairs, the loan papers in the basement, and the
## master key on the balcony guard's belt. Four storeys.
func jobs() -> Array[Dictionary]:
	var p: Array = PAINTING_SPOTS[painting()]
	return [
		{"id": "painting", "name": "The marked painting", "where": p[1], "kind": "case",
			"pos": _m(p[0] + Vector3(0, 0, 0.9)), "value": 0, "light": true, "case": "case:painting%d" % painting()},
		{"id": "catalogue", "name": "The curator's catalogue", "where": "curator's office", "kind": "item",
			"pos": _m(Vector3(22, S2 + 0.25, -10)), "value": 0, "light": true},
		{"id": "loan_papers", "name": "The loan papers", "where": "basement receiving", "kind": "item",
			"pos": _m(Vector3(26, B + 0.25, -26)), "value": 0, "light": true},
		{"id": "master_key", "name": "The master key", "where": "on the balcony guard", "kind": "frisk",
			"pos": _m(_balcony_route()[0]), "value": 0, "light": true, "guard": "GuardBalcony"},
	]


## The police assault (#226): the lobby (the front door is open), and two
## breaches kicked in when the assault starts: the cloakroom's side door and
## the receiving room's door off the loading bay.
func police_entries() -> Array[Vector3]:
	return [_m(Vector3(0, 0, -10)), _m(Vector3(26.5, 0, -11)), _m(Vector3(26.5, B, -26))]


func build_target() -> void:
	_build_basement()
	_build_ground_floor()
	_build_upper(1)
	_build_upper(2)
	_build_stairwells()
	_build_roof()
	_build_outside()
	_build_galleries()
	_build_security()
	_build_people()
	MuseumArchitecture.build(self)


# --- Structure ----------------------------------------------------------------------

## A wall along x at `z` from x1 to x2 with door gaps: each [centre, width].
func _wall_xd(z: float, x1: float, x2: float, base: float, doors: Array = [], ceiling := true) -> void:
	var at := x1
	for d: Array in doors:
		_wall_x(z, at, d[0] - d[1] / 2.0, ceiling, base)
		at = d[0] + d[1] / 2.0
	_wall_x(z, at, x2, ceiling, base)


func _wall_zd(x: float, z1: float, z2: float, base: float, doors: Array = [], ceiling := true) -> void:
	var at := z1
	for d: Array in doors:
		_wall_z(x, at, d[0] - d[1] / 2.0, ceiling, base)
		at = d[0] + d[1] / 2.0
	_wall_z(x, at, z2, ceiling, base)


## Restricted (staff only) from storey k1 to k2 over x1..x2, z1..z2: a tall box
## that stops short of the storey above k2 (Storey.in_area).
func _restrict(x1: float, z1: float, x2: float, z2: float, k1: int, k2: int) -> void:
	var y1 := Storey.y(k1) - 1.0
	_add_restricted(AABB(Vector3(x1, y1, z1), Vector3(x2 - x1, Storey.y(k2) + 1.3 - y1, z2 - z1)))


func _void(y: float) -> AABB:
	return AABB(Vector3(VOID.position.x, y, VOID.position.y), Vector3(VOID.size.x, 1, VOID.size.y))


## Railings round the atrium void on floor `y`, leaving `gap` (x1, x2) open on its south edge.
func _void_rails(y: float, gap := Vector2.ZERO) -> void:
	var x1 := VOID.position.x
	var x2 := VOID.end.x
	var zs := VOID.end.y
	var zn := VOID.position.y
	if gap == Vector2.ZERO:
		_add_railing(Vector3(x1, y, zs), Vector3(x2, y, zs))
	else:
		_add_railing(Vector3(gap.y, y, zs), Vector3(x2, y, zs))
	_add_railing(Vector3(x1, y, zn), Vector3(x2, y, zn))
	_add_railing(Vector3(x1, y, zn), Vector3(x1, y, zs))
	_add_railing(Vector3(x2, y, zn), Vector3(x2, y, zs))


func _build_basement() -> void:
	_floor(Vector3(0, B + 0.01, -35), Vector3(56, 0.02, 22), Color(0.4, 0.4, 0.42), "concrete")
	_slab("FloorB", AABB(Vector3(-28, B, -46), Vector3(56, 1, 22)))
	# The ground over the basement is its ceiling: no visual one under it.
	roofs.append(AABB(Vector3(-28, 0, -46), Vector3(56, 1, 22)))
	_wall_xd(-46, -28, 28, B)
	_wall_xd(-24, -28, 28, B)
	_wall_zd(-28, -46, -24, B)
	# The loading bay's roller door (x 28, z -32..-28), chained shut.
	_wall_zd(28, -46, -24, B, [[-30.0, 4.0], [-26.0, 1.2]])
	_add_breach("BayDoor", Vector3(28, B + WALL_H / 2, -26), Vector3(WALL_T, WALL_H, 1.2))
	var dock := _add_scripted_obstacle(ChainedGateScript.new(), "dock_gate", "DockGate",
		Vector3(28, B + 1.5, -30), Vector3(0.15, 3.0, 3.7), Color(0.4, 0.42, 0.46))
	_visual_box(dock.get_node("Mesh"), Vector3(0, -0.2, 0), Vector3(0.2, 0.15, 0.5), Color(0.8, 0.75, 0.2))  # the chain
	# Stairwell sides (doors at their north ends), and the rooms off the archive.
	_wall_zd(-20, -46, -36, B, [[-45.0, 2.0]])
	_wall_zd(20, -46, -36, B, [[-45.0, 2.0]])
	_wall_xd(-36, -28, -20, B)
	_wall_xd(-36, -20, -10, B, [[-15.0, 2.0]])
	_wall_xd(-36, -10, 10, B, [[0.0, 2.0]])
	_wall_xd(-36, 10, 20, B, [[15.0, 2.0]])
	_wall_xd(-36, 20, 28, B)
	_wall_zd(-10, -36, -24, B)
	_wall_zd(10, -36, -24, B)
	var strong := _add_scripted_obstacle(KeycardDoorScript.new(), "strongroom", "StrongroomDoor",
		Vector3(0, B + 1.5, -36), Vector3(1.8, 3, 0.25), C_STEEL)
	strong.lock_name = "strongroom"
	# Archive stacks, the receiving room's crates.
	for x in [-14.0, -6.0, 4.0]:
		_box(_nav, "Stacks", Vector3(x, B + 1.1, -45.2), Vector3(3, 2.2, 0.8), C_PROP)
	_box(_nav, "Stacks", Vector3(-4, B + 1.1, -40.5), Vector3(5, 2.2, 0.8), C_PROP)
	for p in [Vector3(20, B, -26), Vector3(13, B, -26.5), Vector3(24, B, -34.5)]:
		_box(_nav, "BayCrate", p + Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 1.2), C_PROP)
	_add_prop("ArchiveCart", Vector3(8, B, -42), Vector3(0.8, 1.0, 0.5), C_STEEL, PI / 2)


func _build_ground_floor() -> void:
	_floor(Vector3(0, 0.01, -26), Vector3(20, 0.02, 40), C_MARBLE, "tile")  # lobby, atrium, donors' hall
	_floor(Vector3(-15, 0.01, -41), Vector3(10, 0.02, 10), C_MARBLE, "tile")
	_floor(Vector3(15, 0.01, -41), Vector3(10, 0.02, 10), C_MARBLE, "tile")
	_floor(Vector3(-19, 0.01, -21), Vector3(18, 0.02, 30), Color(0.55, 0.5, 0.42), "tile")  # antiquities
	_floor(Vector3(19, 0.01, -26), Vector3(18, 0.02, 20), Color(0.5, 0.5, 0.5), "tile")  # kitchen
	_floor(Vector3(19, 0.01, -11), Vector3(18, 0.02, 10), Color(0.35, 0.2, 0.22), "carpet")  # cloakroom
	# Outer walls: the front door (x -2..2) and the antiquities' fire door (west, z -12..-10).
	_wall_xd(-6, -28, 28, 0, [[0.0, 4.0]])
	_wall_xd(-46, -28, 28, 0)
	_wall_zd(-28, -46, -6, 0, [[-11.0, 2.0]])
	_wall_zd(28, -46, -6, 0, [[-11.0, 1.2]])
	_add_breach("SideDoor", Vector3(28, WALL_H / 2, -11), Vector3(WALL_T, WALL_H, 1.2))
	var fire := _add_scripted_obstacle(KeycardDoorScript.new(), "fire_door", "FireDoor",
		Vector3(-28, 1.5, -11), Vector3(0.25, 3, 1.8), Color(0.6, 0.15, 0.12))
	fire.lock_name = "fire door"
	# The atrium's sides: doorways to the antiquities and the kitchen (z -27..-25),
	# the lobby's to the cloakroom (z -11..-9).
	_wall_zd(-10, -36, -6, 0, [[-26.0, 2.0]])
	_wall_zd(10, -36, -6, 0, [[-26.0, 2.0], [-10.0, 2.0]])
	_wall_xd(-36, -20, -10, 0, [[-15.0, 2.0]])
	_wall_xd(-36, 10, 20, 0)
	_wall_xd(-16, 10, 28, 0)
	# The lobby: the ticket desk and the cloakroom counter.
	_box(_nav, "TicketDesk", Vector3(-6, 0.55, -10), Vector3(3, 1.1, 0.8), C_PROP)
	_box(_nav, "CloakCounter", Vector3(19, 0.55, -12), Vector3(6, 1.1, 0.8), C_PROP)
	# The donors' hall: the speech stage and the bar.
	_box(_nav, "Stage", Vector3(0, 0.2, -44.5), Vector3(8, 0.4, 2.5), Color(0.3, 0.12, 0.12))
	_box(_nav, "Lectern", Vector3(0, 0.95, -44), Vector3(0.6, 1.1, 0.5), C_PROP)
	_box(_nav, "Bar", Vector3(-15, 0.55, -44.6), Vector3(6, 1.1, 0.8), C_PROP)
	# The gala's high tables (cover), clear of the grand stair.
	for p in [Vector3(3, 0, -24), Vector3(4, 0, -29), Vector3(-2, 0, -31.5)]:
		_box(_nav, "GalaTable", p + Vector3(0, 0.55, 0), Vector3(0.8, 1.1, 0.8), Color(0.85, 0.85, 0.8))
	_add_prop("FlowersW", Vector3(-9, 0, -17), Vector3(0.5, 1.2, 0.5), Color(0.6, 0.25, 0.4), 0.0)
	_add_prop("FlowersE", Vector3(9, 0, -17), Vector3(0.5, 1.2, 0.5), Color(0.6, 0.25, 0.4), 0.0)
	_add_prop("Champagne", Vector3(6, 0, -34), Vector3(0.7, 1.0, 0.5), Color(0.8, 0.75, 0.5), PI / 2)  # i18n-ignore
	# The kitchen's counters, clear of the hostage area (x 12..20, z -34..-26).
	_box(_nav, "KitchenCounter", Vector3(24, 0.45, -24), Vector3(5, 0.9, 1), C_STEEL)
	_box(_nav, "KitchenCounter", Vector3(15, 0.45, -19), Vector3(6, 0.9, 1), C_STEEL)
	# The grand staircase: up from the atrium floor to the L1 balcony, in the void.
	_add_stairs("GrandStair", Vector3(-6.5, 0, -26), Vector3(-6.5, S1, -20), 2.0)


## Storey 1 or 2 over the whole building: the slab (holes: the atrium void and
## the stairwell flights coming up through it), walls, the void's railings.
func _build_upper(k: int) -> void:
	var y := Storey.y(k)
	# L1's holes: the flights up from the ground (lane A); L2's: from L1 (lane B).
	var lane := Rect2(-27, -44, 2, 6) if k == 1 else Rect2(-23, -44, 2, 6)
	var holes: Array[AABB] = [_void(y),
		AABB(Vector3(lane.position.x, y, lane.position.y), Vector3(2, 1, 6)),
		AABB(Vector3(-lane.end.x, y, lane.position.y), Vector3(2, 1, 6))]
	_slab("Floor%d" % k, AABB(Vector3(-28, y, -46), Vector3(56, 1, 40)), holes)
	var galleries := C_GALLERY if k == 1 else Color(0.5, 0.48, 0.46)
	_floor(Vector3(-19, y + 0.01, -21), Vector3(18, 0.02, 30), galleries, "carpet")
	_floor(Vector3(19, y + 0.01, -21), Vector3(18, 0.02, 30), galleries, "carpet")
	_floor(Vector3(0, y + 0.01, -41), Vector3(40, 0.02, 10), C_MARBLE, "tile")
	_floor(Vector3(0, y + 0.01, -13), Vector3(20, 0.02, 14), C_MARBLE, "tile")
	_floor(Vector3(0, y + 0.01, -34), Vector3(20, 0.02, 4), C_MARBLE, "tile")
	_floor(Vector3(-8.75, y + 0.01, -26), Vector3(2.5, 0.02, 12), C_MARBLE, "tile")
	_floor(Vector3(8.75, y + 0.01, -26), Vector3(2.5, 0.02, 12), C_MARBLE, "tile")
	_wall_xd(-6, -28, 28, y)
	_wall_xd(-46, -28, 28, y)
	_wall_zd(-28, -46, -6, y)
	_wall_zd(28, -46, -6, y)
	if k == 1:
		# L1: the galleries open only onto the north corridor; the corridor onto
		# the public balcony through the staff door (a badge).
		_wall_zd(-10, -36, -6, y)
		_wall_zd(10, -36, -6, y)
		_wall_xd(-36, -20, -10, y, [[-15.0, 2.0]])
		_wall_xd(-36, -10, 10, y, [[0.0, 2.0]])
		_wall_xd(-36, 10, 20, y, [[15.0, 2.0]])
		var staff := _add_scripted_obstacle(KeycardDoorScript.new(), "staff_door", "StaffDoor",
			Vector3(0, y + 1.5, -36), Vector3(1.8, 3, 0.25), Color(0.55, 0.5, 0.42))
		staff.lock_name = "staff door"
		_void_rails(y, Vector2(-7.5, -5.5))  # the grand stair comes up at x -7.5..-5.5
	else:
		# L2: the sculpture hall (west) and the restoration lab and curator's
		# office (east), round a closed balcony.
		_wall_zd(-10, -36, -6, y, [[-13.0, 2.0]])
		_wall_zd(10, -36, -6, y, [[-13.0, 2.0]])
		_wall_xd(-36, -20, -10, y, [[-15.0, 2.0]])
		_wall_xd(-36, 10, 20, y, [[15.0, 2.0]])
		_wall_xd(-21, 10, 28, y, [[15.0, 2.0]])
		_void_rails(y)


## The two stairwells (x -28..-20 and 20..28, z -46..-36), basement to L2 (and
## the east one to the roof): two lanes of flights each, A (x ∓26) and B (∓22).
## B→0 and 1→2 run in lane B, 0→1 and 2→roof in lane A; each storey's door:
## basement, L1 and L2 at the north end of the inner wall, L0 in the south wall.
func _build_stairwells() -> void:
	for s: float in [-1.0, 1.0]:
		var a := 26.0 * s
		var b := 22.0 * s
		var inner := 20.0 * s
		var n := "W" if s < 0 else "E"
		_add_stairs("Stair%sB0" % n, Vector3(b, B, -44), Vector3(b, 0, -38), 2.0)
		_add_stairs("Stair%sA01" % n, Vector3(a, 0, -38), Vector3(a, S1, -44), 2.0)
		_add_stairs("Stair%sB12" % n, Vector3(b, S1, -44), Vector3(b, S2, -38), 2.0)
		for y in [S1, S2]:
			_wall_zd(inner, -46, -36, y, [[-45.0, 2.0]])
			_wall_xd(-36, minf(inner, 28 * s), maxf(inner, 28 * s), y)
		_wall_zd(inner, -46, -36, 0)
		_wall_xd(-36, minf(inner, 28 * s), maxf(inner, 28 * s), 0, [[23.0 * s, 2.0]])
		# The ground floor's stairwell doors are the only way from the public
		# floor to the stairs: badge doors (a cloned card, or forced, loud).
		var stair := _add_scripted_obstacle(KeycardDoorScript.new(), "stair_door_%s" % n.to_lower(), "StairDoor%s" % n,
			Vector3(23.0 * s, 1.5, -36), Vector3(1.8, 3, 0.25), Color(0.5, 0.45, 0.4))
		stair.lock_name = "stairwell"
		# Rails round the holes: L0 over lane B (the flight down), L1 over lane A,
		# L2 over lane B. Each flight's top end stays open.
		for rail in [[0.0, b, -44.0], [S1, a, -38.0], [S2, b, -44.0]]:
			var y: float = rail[0]
			var x: float = rail[1]
			_add_railing(Vector3(x - 1, y, -44), Vector3(x - 1, y, -38))
			_add_railing(Vector3(x + 1, y, -44), Vector3(x + 1, y, -38))
			_add_railing(Vector3(x - 1, y, rail[2]), Vector3(x + 1, y, rail[2]))
	# The east stairwell's last flight: L2 up to the roof (a staff hatch).
	_add_stairs("StairEA2R", Vector3(26, S2, -38), Vector3(26, SR, -44), 2.0)
	_add_railing(Vector3(25, SR, -44), Vector3(25, SR, -38))
	_add_railing(Vector3(27, SR, -44), Vector3(27, SR, -38))
	_add_railing(Vector3(25, SR, -38), Vector3(27, SR, -38))


func _build_roof() -> void:
	_slab("Roof", AABB(Vector3(-28, SR, -46), Vector3(56, 1, 40)), [_void(SR),  # i18n-ignore
		AABB(Vector3(25, SR, -44), Vector3(2, 1, 6)), AABB(Vector3(-20, SR, -13), Vector3(2, 1, 2))])
	# The atrium's glass lantern: walkable, see-through, not on the guards' navmesh.
	_box(self, "AtriumGlass", Vector3(VOID.get_center().x, SR - 0.1, VOID.get_center().y),
		Vector3(VOID.size.x, 0.2, VOID.size.y), C_ROOF_GLASS)
	for x in [-7.5, 7.5]:
		_box(_nav, "LanternFrame", Vector3(x, SR + 0.15, -26), Vector3(0.2, 0.3, 12), C_STEEL)
	# The skylight over the sculpture hall's south end.
	_add_skylight("skylight", "Skylight", Vector3(-19, S2, -12), Vector2(2, 2))  # i18n-ignore
	# Parapets round the edge; the fire escape's top landing comes in at x -28, z -27..-24.
	_add_parapet(Vector3(-28, S2, -6), Vector3(28, S2, -6))
	_add_parapet(Vector3(-28, S2, -46), Vector3(28, S2, -46))
	_add_parapet(Vector3(28, S2, -46), Vector3(28, S2, -6))
	_add_parapet(Vector3(-28, S2, -46), Vector3(-28, S2, -27))
	_add_parapet(Vector3(-28, S2, -24), Vector3(-28, S2, -6))
	# Roof plant: cover up here.
	for p in [Vector3(10, SR, -40), Vector3(-12, SR, -40), Vector3(16, SR, -14), Vector3(-2, SR, -12)]:
		_box(_nav, "AirUnit", p + Vector3(0, 0.7, 0), Vector3(2.4, 1.4, 1.6), C_STEEL)


## Outdoors: the west alley with the fire escape (behind a chained gate) up to
## the roof, and the east loading bay's ramp down to the basement.
func _build_outside() -> void:
	_next_building()
	_wall_zd(-36, -50, -6, 0, [], false)
	_wall_xd(-50, -36, -28, 0, [], false)
	_wall_zd(-28, -50, -46, 0, [], false)
	for seg in [[-36.0, -32.0], [-30.0, -28.0]]:
		_box(_nav, "Fence", Vector3((seg[0] + seg[1]) / 2.0, 1.25, -14), Vector3(seg[1] - seg[0], 2.5, 0.15), C_FENCE)
	var gate := _add_scripted_obstacle(ChainedGateScript.new(), "fire_gate", "FireGate",
		Vector3(-31, 1.25, -14), Vector3(1.9, 2.5, 0.15), Color(0.35, 0.36, 0.4))
	_visual_box(gate.get_node("Mesh"), Vector3(0, 0, 0.1), Vector3(0.5, 0.15, 0.06), Color(0.8, 0.75, 0.2))
	# Three flights: two north up the alley (x -31), the last back south (x -34).
	_add_stairs("FireStairs1", Vector3(-31, 0, -16), Vector3(-31, S1, -24), 2.0)
	_slab("FireLanding1", AABB(Vector3(-33, S1, -27), Vector3(4.85, 1, 3)))
	_add_stairs("FireStairs2", Vector3(-31, S1, -27), Vector3(-31, S2, -35), 2.0)
	_slab("FireLanding2", AABB(Vector3(-35, S2, -38), Vector3(6.85, 1, 3)))
	_add_stairs("FireStairs3", Vector3(-34, S2, -35), Vector3(-34, SR, -27), 2.0)
	_slab("FireLanding3", AABB(Vector3(-35, SR, -27), Vector3(7, 1, 3)))
	# The loading bay: a ramp down (x 30..34) to an apron at basement level.
	_add_stairs("BayRamp", Vector3(32, B, -22), Vector3(32, 0, -12), 4.0)
	_slab("BayApron", AABB(Vector3(28, B, -34), Vector3(7, 1, 12)))
	var h := 4.7  # basement floor to a waist-high kerb above the street
	var cy := B + h / 2.0
	_box(_nav, "BayWall", Vector3(35.15, cy, -28), Vector3(0.3, h, 12.3), C_WALL)
	_box(_nav, "BayWall", Vector3(31.5, cy, -34.15), Vector3(7.3, h, 0.3), C_WALL)
	_box(_nav, "BayWall", Vector3(29, cy, -21.85), Vector3(2, h, 0.3), C_WALL)
	_box(_nav, "BayWall", Vector3(34.65, cy, -21.85), Vector3(1.3, h, 0.3), C_WALL)
	_box(_nav, "BayWall", Vector3(29.85, cy, -17), Vector3(0.3, h, 10), C_WALL)
	_box(_nav, "BayWall", Vector3(34.15, cy, -17), Vector3(0.3, h, 10), C_WALL)
	_box(_nav, "Dumpster", Vector3(-34.5, 0.7, -8), Vector3(1.6, 1.4, 2.4), Color(0.2, 0.35, 0.25))


# --- The collection -------------------------------------------------------------------

## A display case at floor point `p`: a base in the navmesh under alarmed glass, one bag.
func _add_case(id: String, p: Vector3, value: int, kind: String) -> Node3D:
	var n := id.capitalize().replace(" ", "")
	_box(_nav, "Base" + n, p + Vector3(0, 0.175, 0), Vector3(1.4, 0.35, 0.8), C_PROP)
	var case := _add_scripted_obstacle(DisplayCaseScript.new(), "case:" + id, "Case" + n,
		p + Vector3(0, 0.7, 0), Vector3(1.4, 0.7, 0.8), C_GLASS)
	case.tag_text = PAINTING_TEXT
	case.locked_bags.append(_add_loot("Loot" + n, p + Vector3(0, 0.6, 0), value, kind, true, true))  # i18n-ignore
	return case


func _build_galleries() -> void:
	# L0, the antiquities hall: six cases of small treasures (light, like jewelry).
	var turn := choice("cases", 3)
	for i in ANTIQUITY_SPOTS.size():
		_add_case("antiquity%d" % i, ANTIQUITY_SPOTS[i], ANTIQUITY_VALUES[(i + 2 * turn) % ANTIQUITY_VALUES.size()], "jewelry")
	# The three painting cases (one is the job's, by the seed), and a piece in each gallery.
	for i in PAINTING_SPOTS.size():
		_add_case("painting%d" % i, PAINTING_SPOTS[i][0], PAINTING_VALUE, "art")
	_add_case("sketches", Vector3(-23, S1, -14), 2000, "art")
	_add_case("sculpture", Vector3(23, S1, -14), 2500, "art")
	# Paintings on the gallery walls (greybox frames).
	for k in [1, 2]:
		var y := Storey.y(k) + 1.8
		for z in [-12.0, -20.0, -28.0]:
			_visual_box(self, Vector3(-27.8, y, z), Vector3(0.08, 1.4, 2.0), C_ART)
			if k == 1:
				_visual_box(self, Vector3(27.8, y, z), Vector3(0.08, 1.4, 2.0), C_ART)
	_box(_nav, "Bench", Vector3(-19, S1 + 0.25, -17.5), Vector3(2.4, 0.5, 0.6), C_PROP)
	_box(_nav, "Bench", Vector3(19, S1 + 0.25, -17.5), Vector3(2.4, 0.5, 0.6), C_PROP)
	# L2, the sculpture hall: statues on plinths in the south, the lasers across the north.
	for p in [Vector3(-24, S2, -16), Vector3(-14, S2, -16.5), Vector3(-24, S2, -23), Vector3(-14, S2, -23)]:
		_box(_nav, "Statue", p + Vector3(0, 1.1, 0), Vector3(1, 2.2, 1), Color(0.85, 0.85, 0.82))
	_add_laser_grid("SculptureLasers", AABB(Vector3(-27.8, S2, -35.8), Vector3(17.6, 3, 7.8)))
	# L2 east: the restoration lab (a canvas on the easel) and the curator's office.
	_box(_nav, "WorkTable", Vector3(17, S2 + 0.45, -30), Vector3(3, 0.9, 1.2), C_PROP)
	_box(_nav, "Easel", Vector3(23, S2 + 0.9, -31), Vector3(1.2, 1.8, 0.3), C_PROP)
	_add_loot("Canvas", Vector3(23, S2 + 0.25, -29.5), 3000, "art", true)  # i18n-ignore
	_box(_nav, "CuratorDesk", Vector3(22, S2 + 0.5, -12.5), Vector3(2.5, 1, 1.2), C_PROP)
	_add_prop("LabStool", Vector3(14, S2, -27), Vector3(0.45, 0.7, 0.45), C_STEEL, 0.0)
	# The basement strongroom: the reserve collection, crated.
	for i in 4:
		_add_loot("Crate%d" % i, Vector3(-6 + i * 4, B + 0.25, -29), CRATE_VALUE, "crate")


func _build_security() -> void:
	# The security office (basement, west): the panel (cameras and the lasers) and the tapes.
	_add_obstacle("panel", "SecurityPanel", Vector3(-27.75, B + 1.3, -30), Vector3(0.2, 0.9, 1.4), Color(0.1, 0.55, 0.6))
	_add_tape_recorder(Vector3(-27.5, B + 0.6, -26.5), Vector3(0.6, 1.2, 1.0))
	_box(_nav, "MonitorDesk", Vector3(-23.5, B + 0.5, -30), Vector3(1.2, 1, 3), C_PROP)
	# The locked stairwell door (#259 variant): one stairwell's L1 door, lockpicked or forced.
	var sx := -20.0 if locked_stairwell() == 0 else 20.0
	_add_obstacle("office_door", "StairDoor", Vector3(sx, S1 + 1.5, -45), Vector3(0.25, 3, 1.8), Color(0.42, 0.3, 0.22))
	_add_pay_phone(Vector3(-9.75, 1.3, -10), false)
	_add_hostage_area(AABB(Vector3(12, -1, -34), Vector3(8, 4, 8)))
	# Casing: the closed galleries, the staff rooms, both stairwells, the basement,
	# the roof and the outdoor service areas. Public: the lobby, the atrium, the
	# donors' hall, the cloakroom and the L1 balconies.
	_restrict(-28, -36, -10, -6, 0, 0)
	_restrict(10, -36, 28, -16, 0, 0)
	_restrict(-28, -46, -20, -36, -1, 3)
	_restrict(20, -46, 28, -36, -1, 3)
	_restrict(-28, -46, 28, -24, -1, -1)
	_restrict(28, -34, 35.3, -12, -1, 0)
	_restrict(-28, -36, -10, -6, 1, 2)
	_restrict(10, -36, 28, -6, 1, 2)
	_restrict(-20, -46, 20, -36, 1, 2)
	_restrict(-10, -36, 10, -6, 2, 2)
	_restrict(-28, -46, 28, -6, 3, 3)
	_restrict(-36, -50, -28, -14, 0, 3)
	for pos in [Vector3(0, 9.0, -26), Vector3(-19, 3.0, -21), Vector3(19, S1 + 3.0, -21),
			Vector3(-19, S2 + 3.0, -21), Vector3(0, B + 3.0, -41), Vector3(0, 3.0, 4)]:
		_add_alarm_light(pos)
	_cam("CamLobby", Vector3(9.4, 3.0, -6.6), Vector3(0, 0, -16))
	_cam("CamAntiquities", Vector3(-27.4, 3.0, -6.6), Vector3(-19, 0, -24))
	_cam("CamOldMasters", Vector3(-27.4, S1 + 3.0, -35.4), Vector3(-17, S1, -18))
	_cam("CamModern", Vector3(27.4, S1 + 3.0, -35.4), Vector3(17, S1, -18))
	_cam("CamSculpture", Vector3(-10.6, S2 + 3.0, -6.6), Vector3(-20, S2, -22))
	_cam("CamArchive", Vector3(-19.4, B + 3.0, -36.6), Vector3(10, B, -42))
	_cam("CamBay", Vector3(34.6, -0.9, -22.6), Vector3(29, B, -30))


## A camera at `pos` turned to look at `target` (both unmirrored).
func _cam(n: String, pos: Vector3, target: Vector3) -> void:
	var d := target - pos
	_add_camera(n, pos, atan2(-d.x, -d.z))


## Where the balcony guard walks (the frisk job's guard): a post on the south
## balcony, or a walk round the ring (variant).
func _balcony_route() -> Array[Vector3]:
	if choice("balcony", 2) == 0:
		return [Vector3(-6, S1, -12), Vector3(6, S1, -12)]
	return [Vector3(-8.75, S1, -18), Vector3(-8.75, S1, -34), Vector3(8.75, S1, -34), Vector3(8.75, S1, -18)]


func _build_people() -> void:
	# Guards: the gala floor, the balcony, upstairs (or the roof), the basement.
	if choice("guards", 2) == 0:
		_add_guard("GuardGala", [Vector3(-8, 0, -8), Vector3(8, 0, -8), Vector3(8.5, 0, -34), Vector3(0, 0, -41.5), Vector3(-8.5, 0, -34)])
		_add_guard("GuardArchive", [Vector3(-19, B, -30), Vector3(-15, B, -41), Vector3(15, B, -41), Vector3(19, B, -30)])
	else:
		_add_guard("GuardGala", [Vector3(0, 0, -41.5), Vector3(8.5, 0, -34), Vector3(8, 0, -8), Vector3(-8, 0, -8), Vector3(-8.5, 0, -34)])
		_add_guard("GuardArchive", [Vector3(15, B, -41), Vector3(24, B, -30), Vector3(15, B, -29), Vector3(-15, B, -41), Vector3(-20, B, -30)])
	_add_guard("GuardBalcony", _balcony_route())
	if choice("upper", 2) == 0:
		_add_guard("GuardUpper", [Vector3(-19, S2, -14), Vector3(-8.75, S2, -30), Vector3(15, S2, -40), Vector3(19, S2, -28), Vector3(19, S2, -14)])
	else:  # the roof beat: the skylight is the hard way in, upstairs is quiet
		_add_guard("GuardUpper", [Vector3(-22, SR, -16), Vector3(20, SR, -16), Vector3(20, SR, -36), Vector3(-22, SR, -36)])
	# The gala (variant: in the atrium, or up on the balcony and in the donors' hall).
	var guests: Array = [
		[Vector3(-3, 0, -24), [Vector3(3, 0, -27.5), Vector3(0, 0, -20)], Color(0.6, 0.2, 0.25)],
		[Vector3(4, 0, -21), [Vector3(-2, 0, -28.5)], Color(0.2, 0.25, 0.5)],
		[Vector3(-1, 0, -29.5), [Vector3(5.5, 0, -31), Vector3(1.5, 0, -25)], Color(0.55, 0.5, 0.3)],
		[Vector3(5, 0, -18), [Vector3(-4, 0, -18)], Color(0.45, 0.3, 0.5)],
	]
	var curator := [Vector3(0, 0, -41), [Vector3(0, 0, -35), Vector3(-4, 0, -38)]]
	if choice("crowd", 2) == 1:
		guests[0][0] = Vector3(-4, S1, -12)
		guests[0][1] = [Vector3(4, S1, -14)]
		guests[1][0] = Vector3(3, S1, -9)
		guests[1][1] = [Vector3(-3, S1, -16)]
		guests[2][0] = Vector3(-4, 0, -40)
		guests[2][1] = [Vector3(4, 0, -40.5)]
		guests[3][0] = Vector3(5, 0, -38.5)
		guests[3][1] = [Vector3(-5, 0, -42)]
		curator = [Vector3(0, S1, -14), [Vector3(-5, S1, -9.5), Vector3(5, S1, -16)]]
	for i in guests.size():
		var wander: Array[Vector3] = []
		wander.assign(guests[i][1])
		_add_civilian("Guest%d" % (i + 1), guests[i][0], wander, guests[i][2])
	# The curator's staff badge is the gala guest's way through the staff door.
	var cw: Array[Vector3] = []
	cw.assign(curator[1])
	_add_civilian("Curator", curator[0], cw, Color(0.12, 0.12, 0.15), true)  # i18n-ignore
	_add_civilian("Waiter1", Vector3(15, 0, -30), [Vector3(2, 0, -26), Vector3(-3, 0, -21)], Color(0.9, 0.9, 0.9), true)
	_add_civilian("Waiter2", Vector3(6, 0, -40), [Vector3(-6, 0, -41), Vector3(0, 0, -33)], Color(0.9, 0.9, 0.9), true)
	# The registrar: a keyholder in the archive who opens the strongroom when escorted.
	registrar = TellerScript.new()
	registrar.name = "Registrar"
	registrar.heist = heist
	registrar.interact_id = "registrar"
	registrar.role_name = "registrar"
	registrar.open_time = 12.0
	registrar.alarm_text = "The registrar hit the panic button!"
	registrar.opens = obstacles["strongroom"]
	registrar.color = Color(0.35, 0.3, 0.25)
	registrar.position = _m(Vector3(-16, B, -43))  # the archive's far end: an escort, not a step
	add_child(registrar)
	keyholder = registrar


# --- Ways in (#259) -------------------------------------------------------------------

## From the north corridor on L1 (`from`, x/z) to the marked painting.
func _to_painting(from: Vector3, path: Array) -> void:
	path.append(from)
	match painting():
		0:
			path.append_array([Vector3(-15, S1, -40), Vector3(-15, S1, -37), Vector3(-15, S1, -34), Vector3(-19, S1, -25.2)])
		1:
			path.append_array([Vector3(15, S1, -40), Vector3(15, S1, -37), Vector3(15, S1, -34), Vector3(19, S1, -25.2)])
		_:
			# Up whichever stairwell isn't locked, then along the L2 corridor.
			var s := 1.0 if locked_stairwell() == 0 else -1.0
			path.append_array([Vector3(17 * s, S1, -45), Vector3(22 * s, S1, -45), Vector3(22 * s, S1, -44)])
			_to_sculpture_hall(s, path)


## From the bottom of stairwell `s`'s L1→L2 flight to the painting case in the sculpture hall.
func _to_sculpture_hall(s: float, path: Array) -> void:
	path.append_array([Vector3(22 * s, S2, -38), Vector3(22 * s, S2, -37), Vector3(24 * s, S2, -37),
		Vector3(24 * s, S2, -45), Vector3(17 * s, S2, -45), Vector3(-15, S2, -40), Vector3(-15, S2, -37),
		Vector3(-15, S2, -34), Vector3(-19, S2, -33.2)])


func approaches() -> Array[Dictionary]:
	var street := Vector3(0, 0, 3)
	var west_locked := locked_stairwell() == 0
	# Social: in by the front door with the gala, up the grand stair, through the staff door.
	var social: Array = [street, Vector3(0, 0, -4), Vector3(0, 0, -14), Vector3(-3, 0, -28), Vector3(-6.5, 0, -27),
		Vector3(-6.5, 0, -26), Vector3(-6.5, S1, -20), Vector3(-6.5, S1, -18), Vector3(-8.75, S1, -18),
		Vector3(-8.75, S1, -34), Vector3(0, S1, -34), Vector3(0, S1, -38)]
	_to_painting(Vector3(0, S1, -40), social)
	# Quiet: up the fire escape, through the skylight into the sculpture hall.
	var roof: Array = [street, Vector3(-31, 0, 3), Vector3(-31, 0, -13), Vector3(-31, 0, -15), Vector3(-31, 0, -16),
		Vector3(-31, S1, -24), Vector3(-31, S1, -25.5), Vector3(-31, S1, -27), Vector3(-31, S2, -35),
		Vector3(-31, S2, -36.5), Vector3(-34, S2, -36.5), Vector3(-34, S2, -35), Vector3(-34, SR, -27),
		Vector3(-34, SR, -25.5), Vector3(-27, SR, -25.5), Vector3(-19, SR, -14.5),
		[Vector3(-19, SR, -12), "drop"], [Vector3(-19, S2, -12), "drop"]]
	if painting() == 2:
		roof.append(Vector3(-19, S2, -30.8))  # straight on through the lasers (cameras off)
	else:
		# Round the closed L2 balcony and down whichever stairwell isn't locked.
		var s := 1.0 if west_locked else -1.0
		roof.append_array([Vector3(-15, S2, -13), Vector3(-9, S2, -13), Vector3(-8.75, S2, -18), Vector3(-8.75, S2, -34),
			Vector3(-8.75, S2, -38), Vector3(17 * s, S2, -45), Vector3(24 * s, S2, -45), Vector3(24 * s, S2, -37),
			Vector3(22 * s, S2, -37), Vector3(22 * s, S2, -38), Vector3(22 * s, S1, -44), Vector3(22 * s, S1, -45)])
		_to_painting(Vector3(17 * s, S1, -45), roof)
	# Quiet: down the loading bay ramp, through the chained roller door, up the east stairwell.
	var bay: Array = [street, Vector3(32, 0, 3), Vector3(32, 0, -11), Vector3(32, 0, -12), Vector3(32, B, -22),
		Vector3(31, B, -30), Vector3(26.5, B, -30), Vector3(15, B, -34), Vector3(15, B, -38), Vector3(15, B, -45),
		Vector3(22, B, -45), Vector3(22, B, -44), Vector3(22, 0, -38), Vector3(22, 0, -37), Vector3(26, 0, -37),
		Vector3(26, 0, -38), Vector3(26, S1, -44), Vector3(26, S1, -45)]
	var bay_gates: Array[String] = ["dock_gate"]
	if painting() == 2:
		bay.append_array([Vector3(22, S1, -45), Vector3(22, S1, -44)])  # straight on up, no L1 door
		_to_sculpture_hall(1.0, bay)
	else:
		if not west_locked:
			bay_gates.append("office_door")
		_to_painting(Vector3(17, S1, -45), bay)
	# Loud: force the antiquities' fire door, smash the cases next to the gala, up the west stairwell.
	var loud: Array = [street, Vector3(-32, 0, 3), Vector3(-32, 0, -11), Vector3(-26, 0, -11), Vector3(-19, 0, -12),
		Vector3(-19, 0, -34), Vector3(-23, 0, -35), Vector3(-23, 0, -37), Vector3(-26, 0, -37), Vector3(-26, 0, -38),
		Vector3(-26, S1, -44), Vector3(-26, S1, -45)]
	var loud_gates: Array[String] = ["fire_door", "stair_door_w"]
	if painting() == 2:
		loud.append_array([Vector3(-22, S1, -45), Vector3(-22, S1, -44)])
		_to_sculpture_hall(-1.0, loud)
	else:
		if west_locked:
			loud_gates.append("office_door")
		_to_painting(Vector3(-17, S1, -45), loud)
	return [
		{"id": "gala", "name": "Gala guest: staff door", "kind": "social", "gates": ["staff_door"] as Array[String], "path": social},
		{"id": "skylight", "name": "Roof skylight", "kind": "quiet", "gates": ["fire_gate", "skylight"] as Array[String], "path": roof},
		{"id": "bay", "name": "Loading bay", "kind": "quiet", "gates": bay_gates, "path": bay},
		{"id": "fire_door", "name": "Fire door", "kind": "loud", "gates": loud_gates, "path": loud},
	]
