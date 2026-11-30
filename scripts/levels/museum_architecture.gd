class_name MuseumArchitecture
extends RefCounted
## The City Museum's architecture (#259, Arch kit pass): a classical civic
## building. A two-storey columned portico on broad steps under a pediment with
## the museum's name; a facade of giant pilasters, arched windows, string
## courses and a cornice; a glazed drum and a coffered dome over the atrium; a
## banded atrium (balcony fascias, pilasters, a marble medallion under the dome);
## arched gallery doorways and an arcade down the sculpture hall; each gallery
## its own wall colour and floor; a plaza with trees, lamps and benches. The gala
## is an event: bunting across the atrium, banners on the facade and the
## balcony, a red carpet up the steps between rope lines, a sign over the stage.
##
## Gameplay stays as it was: every room, coordinate, way in and job is the
## museum's own (museum_level.gd). What's solid here is placed clear of the ways
## in, the guards' posts, the spawn points, the van zone and the tool rack
## (tests/unit/test_museum_arch.gd checks the distances); the rest is visual
## only, thin at walking height or above 2.75 m.

const B := MuseumLevel.B
const S1 := MuseumLevel.S1
const S2 := MuseumLevel.S2
const SR := MuseumLevel.SR

## The dome over the atrium: its drum stands on the atrium's glass roof (inside
## the void, x -7.5..7.5, z -32..-20), solid (players on the roof walk round it).
const DOME_AT := Vector3(0, SR, -26)
const DRUM_R := 5.8
const DRUM_H := 1.6
const DOME_H := 3.4
## The portico's columns (floor points, solid, radius PORTICO_R), two storeys tall.
const PORTICO_R := 0.42
const PORTICO_H := 7.2
const PORTICO_COLUMNS: Array[Vector3] = [Vector3(-8.9, 0, -2.4), Vector3(-5.6, 0, -2.4), Vector3(-2.3, 0, -2.4),
	Vector3(2.3, 0, -2.4), Vector3(5.6, 0, -2.4), Vector3(8.9, 0, -2.4)]
## The portico's footprint (x/z): the steps and the roof over them.
const PORTICO := Rect2(-10.0, -6.0, 20.0, 4.3)
## The plaza's solid furniture (floor points).
const TREES: Array[Vector3] = [Vector3(-25.5, 0, 1.0), Vector3(-19.0, 0, 1.0), Vector3(-12.5, 0, 1.0),
	Vector3(12.5, 0, 1.0), Vector3(19.0, 0, 1.0), Vector3(25.5, 0, 1.0),
	Vector3(-33.0, 0, 18.5), Vector3(-21.0, 0, 18.5), Vector3(-9.0, 0, 18.5), Vector3(9.0, 0, 18.5),
	Vector3(21.0, 0, 18.5), Vector3(33.0, 0, 18.5)]
const LAMPS: Array[Vector3] = [Vector3(-22.25, 0, 1.0), Vector3(-15.75, 0, 1.0), Vector3(15.75, 0, 1.0),
	Vector3(22.25, 0, 1.0), Vector3(-11.3, 0, -1.4), Vector3(11.3, 0, -1.4)]
const BENCHES: Array[Vector3] = [Vector3(-23.5, 0, -4.4), Vector3(-17.5, 0, -4.4), Vector3(17.5, 0, -4.4), Vector3(23.5, 0, -4.4)]
const PLANTERS: Array[Vector3] = [Vector3(-11.4, 0, -4.4), Vector3(11.4, 0, -4.4)]
## The sculpture hall's arcade (L2, west): solid columns from ARCADE_FROM to
## ARCADE_TO, ARCADE_BAYS arches, an aisle behind it along the west wall.
const ARCADE_FROM := Vector3(-25.5, S2, -27)
const ARCADE_TO := Vector3(-25.5, S2, -7)
const ARCADE_BAYS := 4
const ARCADE_R := 0.25
## The gala's rope lines either side of the red carpet in the lobby: solid (a
## low collider the length of each line), [from, to] floor points.
const ROPE_LINES := [[Vector3(-1.6, 0, -9.4), Vector3(-1.6, 0, -15.0)], [Vector3(1.6, 0, -9.4), Vector3(1.6, 0, -15.0)]]
## The collider is knee high: it stops feet and the navmesh, but no sight ray
## (a guard's eye at 1.6 m to a crouched player at 0.7 m) ever dips under it.
const ROPE_H := 0.5
const ROPE_W := 0.12

## The sign over the gala's stage (a translation key: the Label3D translates it).
const GALA_TEXT := "GALA TONIGHT"

const C_STONE := Color(0.84, 0.81, 0.74)
const C_STONE_DARK := Color(0.6, 0.57, 0.52)
const C_TRIM := Color(0.92, 0.9, 0.84)
const C_LEAD := Color(0.3, 0.43, 0.42)
const C_VELVET := Color(0.5, 0.06, 0.1)
const C_GOLD := Color(0.85, 0.66, 0.28)
const C_CREAM := Color(0.9, 0.84, 0.7)
const C_WOOD := Color(0.3, 0.18, 0.1)


static func build(lvl: MuseumLevel) -> void:
	_rooms(lvl)
	_floors(lvl)
	_facade(lvl)
	_portico(lvl)
	_plaza(lvl)
	_atrium(lvl)
	_dome(lvl)
	_galleries(lvl)
	_gala(lvl)
	_roof(lvl)


## The arcade's column positions (floor points).
static func arcade_columns() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in ARCADE_BAYS + 1:
		out.append(ARCADE_FROM.lerp(ARCADE_TO, float(i) / ARCADE_BAYS))
	return out


# --- Outside ---------------------------------------------------------------------------

## The four outside walls: a plinth, string courses at each floor, a cornice
## under the parapet; on the street front giant pilasters and arched windows in
## the bays either side of the portico; plainer windows round the sides and back.
static func _facade(lvl: MuseumLevel) -> void:
	var s := Vector3.BACK
	var e := Vector3.RIGHT
	var w := Vector3.LEFT
	var n := Vector3.FORWARD
	# Plinths (not across the front door, the fire door or the side door: a breach).
	Arch.band(lvl, Vector3(-28.27, 0, -6), Vector3(-2.05, 0, -6), s, 0.0, 0.7, 0.12, C_STONE_DARK)  # (wrapped by hand: not into the door)
	Arch.band(lvl, Vector3(2.05, 0, -6), Vector3(28.27, 0, -6), s, 0.0, 0.7, 0.12, C_STONE_DARK)
	Arch.band(lvl, Vector3(28, 0, -46), Vector3(28, 0, -11.75), e, 0.0, 0.7, 0.12, C_STONE_DARK)
	Arch.band(lvl, Vector3(28, 0, -10.25), Vector3(28, 0, -6), e, 0.0, 0.7, 0.12, C_STONE_DARK)
	Arch.band(lvl, Vector3(-28, 0, -46), Vector3(-28, 0, -12.1), w, 0.0, 0.7, 0.12, C_STONE_DARK)
	Arch.band(lvl, Vector3(-28, 0, -9.9), Vector3(-28, 0, -6), w, 0.0, 0.7, 0.12, C_STONE_DARK)
	Arch.band(lvl, Vector3(-28, 0, -46), Vector3(28, 0, -46), n, 0.0, 0.7, 0.12, C_STONE_DARK, Level.WALL_T / 2.0, true)
	# Ashlar: a warm stone skin on the street front (a hair proud: windows stand on it).
	var skin := Color(0.8, 0.76, 0.68)
	Arch.band(lvl, Vector3(-28, 0, -6), Vector3(-2.0, 0, -6), s, 0.7, SR - 0.5, 0.008, skin)
	Arch.band(lvl, Vector3(2.0, 0, -6), Vector3(28, 0, -6), s, 0.7, SR - 0.5, 0.008, skin)
	Arch.band(lvl, Vector3(-2.0, 0, -6), Vector3(2.0, 0, -6), s, Level.WALL_H, SR - 0.5, 0.008, skin)
	# String courses at the floors (thin: the fire escape's landings pass them),
	# the cornice at the roof line.
	for y in [3.5, 7.2]:
		Arch.band(lvl, Vector3(-28, 0, -6), Vector3(28, 0, -6), s, y, y + 0.22, 0.1, C_TRIM, Level.WALL_T / 2.0, true)
		Arch.band(lvl, Vector3(-28, 0, -46), Vector3(28, 0, -46), n, y, y + 0.22, 0.1, C_TRIM, Level.WALL_T / 2.0, true)
		Arch.band(lvl, Vector3(28, 0, -46), Vector3(28, 0, -6), e, y, y + 0.22, 0.1, C_TRIM)
		Arch.band(lvl, Vector3(-28, 0, -46), Vector3(-28, 0, -6), w, y, y + 0.22, 0.1, C_TRIM)
	var top := SR - 0.5
	Arch.cornice(lvl, Vector3(-28, 0, -6), Vector3(28, 0, -6), s, top, C_TRIM)
	Arch.cornice(lvl, Vector3(-28, 0, -46), Vector3(28, 0, -46), n, top, C_TRIM)
	Arch.cornice(lvl, Vector3(28, 0, -46), Vector3(28, 0, -6), e, top, C_TRIM)
	Arch.cornice(lvl, Vector3(-28, 0, -46), Vector3(-28, 0, -6), w, top, C_TRIM)
	# The street front: giant pilasters framing three bays each side of the portico.
	for x in [-27.65, -22.6, -16.6, -10.3, 10.3, 16.6, 22.6, 27.65]:
		Arch.pilaster(lvl, Vector3(x, 0.7, -6), s, 0.7, top - 0.7, 0.12, C_STONE)
	for x in [-25.15, -19.6, -13.45, 13.45, 19.6, 25.15]:
		Arch.window(lvl, Vector3(x, 0, -6), s, 1.4, 1.6, 1.0, true, C_WOOD, Color(0.14, 0.2, 0.26), C_TRIM)
		if absf(x) > 15.0:  # (the bays by the portico carry the gala's banners)
			Arch.window(lvl, Vector3(x, S1, -6), s, 1.4, 1.8, 0.9, true, C_WOOD, Color(0.14, 0.2, 0.26), C_TRIM)
			Arch.window(lvl, Vector3(x, S2, -6), s, 1.2, 1.2, 0.9, false, C_WOOD, Color(0.14, 0.2, 0.26), C_TRIM)
	# Behind the portico: the lobby's windows and the hall's above them.
	for x in [-7.25, -3.95, 3.95, 7.25]:
		Arch.window(lvl, Vector3(x, 0, -6), s, 1.2, 1.5, 1.0, true, C_WOOD, Color(0.14, 0.2, 0.26), C_TRIM)
		Arch.window(lvl, Vector3(x, S1, -6), s, 1.2, 1.7, 0.9, true, C_WOOD, Color(0.14, 0.2, 0.26), C_TRIM)
	# The sides and the back: plain upper windows (none by the fire escape's landings).
	for z in [-14.0, -22.0, -30.0, -38.0]:
		for k in [1, 2]:
			var y := Storey.y(k)
			Arch.window(lvl, Vector3(28, y, z), e, 1.2, 1.4, 0.9, k == 1, C_WOOD, Color(0.14, 0.2, 0.26), C_TRIM)
			if z > -21.0 or (k == 2 and z > -33.0):
				Arch.window(lvl, Vector3(-28, y, z), w, 1.2, 1.4, 0.9, k == 1, C_WOOD, Color(0.14, 0.2, 0.26), C_TRIM)
	for x in [-14.0, -6.0, 6.0, 14.0]:
		Arch.window(lvl, Vector3(x, S1, -46), n, 1.2, 1.4, 0.9, false, C_WOOD, Color(0.14, 0.2, 0.26), C_TRIM)
		Arch.window(lvl, Vector3(x, S2, -46), n, 1.2, 1.4, 0.9, false, C_WOOD, Color(0.14, 0.2, 0.26), C_TRIM)


## The portico: three broad steps (visual, 12 cm in all), six columns two storeys
## tall (solid), an entablature with the museum's name, a pediment, urns on its
## corners, and an arch over the front door.
static func _portico(lvl: MuseumLevel) -> void:
	var r := PORTICO
	# (Grown on the open sides only: never through the wall into the lobby.)
	Arch.pavement(lvl, r.grow_individual(0.4, -0.15, 0.4, 0.4), 0.0, 0.04, C_STONE_DARK)
	Arch.pavement(lvl, r.grow_individual(0.2, -0.15, 0.2, 0.2), 0.0, 0.08, C_STONE)
	Arch.pavement(lvl, r.grow_individual(0, -0.15, 0, 0), 0.0, 0.12, C_TRIM)
	for c in PORTICO_COLUMNS:
		Arch.column(lvl, c, PORTICO_R, PORTICO_H, C_TRIM, 16, true, "PorticoColumn")
	var front := r.end.y + 0.25
	var depth := front - r.position.y
	var parts := {}
	var stone := Arch.part(lvl, parts, Arch.mat(C_STONE, 0.6))
	stone.box(Vector3(0, PORTICO_H + 0.4, r.position.y + depth / 2.0), Vector3(r.size.x - 0.3, 0.8, depth))  # architrave, frieze
	stone.box(Vector3(0, PORTICO_H + 0.88, r.position.y + depth / 2.0 + 0.1), Vector3(r.size.x + 0.1, 0.16, depth + 0.2))  # cornice
	# Dentils under the cornice, along the front.
	var trim := Arch.part(lvl, parts, Arch.mat(C_TRIM, 0.6))
	var x := -r.size.x / 2.0 + 0.2
	while x < r.size.x / 2.0 - 0.2:
		trim.box(Vector3(x, PORTICO_H + 0.74, front + 0.04), Vector3(0.12, 0.12, 0.1))
		x += 0.3
	# Urns (acroteria) on the pediment's corners and apex.
	var eaves := PORTICO_H + 0.96
	var rise := 2.0
	for at in [Vector3(-r.size.x / 2.0 + 0.3, eaves, front - 0.3), Vector3(r.size.x / 2.0 - 0.3, eaves, front - 0.3),
			Vector3(0, eaves + rise - 0.1, front - 0.3)]:
		trim.cylinder(at, 0.22, 0.22, 0.12, 8)
		trim.cylinder(at + Vector3(0, 0.12, 0), 0.12, 0.3, 0.35, 10)
		trim.cylinder(at + Vector3(0, 0.47, 0), 0.3, 0.12, 0.3, 10)
		trim.cylinder(at + Vector3(0, 0.77, 0), 0.08, 0.02, 0.2, 6)
	Arch.emit(lvl, "Entablature", parts)  # i18n-ignore (node names)
	Arch.gable_roof(lvl, AABB(Vector3(r.position.x + 0.15, eaves, r.position.y + 0.2), Vector3(r.size.x - 0.3, 1, depth - 0.3)),
		rise, false, 0.2, C_LEAD, C_STONE)
	# The tympanum's moulding: a raking cornice up both slopes (visual, high up).
	parts = {}
	var rake := Arch.part(lvl, parts, Arch.mat(C_TRIM, 0.6))
	var half := r.size.x / 2.0
	for sgn in [-1.0, 1.0]:
		var a := Vector3(sgn * (half - 0.05), eaves, front + 0.02)
		var b := Vector3(0, eaves + rise, front + 0.02)
		var mid := (a + b) / 2.0
		var dir := (b - a).normalized()
		rake.box(mid, Vector3((b - a).length() + 0.2, 0.16, 0.2), Basis(dir, Vector3.BACK.cross(dir), Vector3.BACK))
	Arch.emit(lvl, "Rake", parts)  # i18n-ignore (node names)
	var name_sign := Arch.sign_board(lvl, Vector3(0, 0, front - Level.WALL_T / 2.0), Vector3.BACK, 7.0, PORTICO_H + 0.4, "City Museum", Color(0.2, 0.18, 0.15), C_GOLD)  # i18n-ignore (the Label3D translates it; extracted via display_name())
	name_sign.pixel_size = 0.0068  # read from the street
	Arch.door_arch(lvl, Vector3(0, 0, -6), Vector3.RIGHT, 4.0, 2.9, 3.4, Level.WALL_H, Level.WALL_T + 0.04, C_STONE, C_GOLD)


## The plaza: stone paving in a grid with a border, a pavement and kerb along
## the street (dropped where the van parks), trees and lamps in a row, benches
## and planters against the facade; across the road a far pavement with trees.
static func _plaza(lvl: MuseumLevel) -> void:
	var st := Arch.palette("street")
	var plaza := Rect2(-28, -6, 56, 6)
	Arch.checker(lvl, plaza, 0.0, 2.0, Color(0.64, 0.62, 0.58), Color(0.56, 0.54, 0.51), 0.9)
	Arch.border(lvl, plaza, 0.0, 0.5, Color(0.42, 0.4, 0.38), 0.9)
	Arch.pavement(lvl, Rect2(-44, 0, 88, 4), 0.0, 0.03, st.pavement)
	Arch.kerb(lvl, Vector3(-44, 0, 4.0), Vector3(-2.7, 0, 4.0), Vector3.BACK)
	Arch.kerb(lvl, Vector3(2.7, 0, 4.0), Vector3(44, 0, 4.0), Vector3.BACK)
	Arch.pavement(lvl, Rect2(-44, 17, 88, 3), 0.0, 0.03, st.pavement)
	Arch.kerb(lvl, Vector3(-44, 0, 17.0), Vector3(44, 0, 17.0), Vector3.FORWARD)
	var parts := {}
	var line := Arch.part(lvl, parts, Arch.mat(st.line, 0.8))
	for lx in range(-43, 43, 4):
		line.quad(Vector3(lx, 0.012, 10.4), Vector3(lx + 2, 0.012, 10.4), Vector3(lx + 2, 0.012, 10.6), Vector3(lx, 0.012, 10.6), Vector3.UP)
	Arch.emit(lvl, "RoadLine", parts, false)  # i18n-ignore (node names)
	for t in TREES:
		Arch.tree(lvl, t, 5.0, 1.8)
	for l in LAMPS:
		Arch.lamp_post(lvl, l)
	for b in BENCHES:
		Arch.bench(lvl, b, Vector3.RIGHT, Vector3.BACK)
	for p in PLANTERS:
		Arch.planter(lvl, p, Vector3(1.0, 0.6, 1.0), C_STONE_DARK)


# --- Inside ----------------------------------------------------------------------------

## Colour zones: each gallery and hall its own walls (thin panels on the room
## faces, never across a doorway). Before the solid dressing: paint reads walls.
static func _rooms(lvl: MuseumLevel) -> void:
	var stone_dado := Color(0.5, 0.46, 0.42)
	# L0: the lobby and atrium, the donors' hall, antiquities, kitchen, cloakroom.
	Arch.paint_room(lvl, Rect2(-10, -36, 20, 30), 0.0, C_CREAM, stone_dado, 1.0)
	Arch.paint_room(lvl, Rect2(-20, -46, 40, 10), 0.0, Color(0.48, 0.12, 0.14), C_WOOD, 1.0)
	Arch.paint_room(lvl, Rect2(-28, -36, 18, 30), 0.0, Color(0.76, 0.6, 0.42), Color(0.52, 0.3, 0.2), 0.9)
	Arch.paint_room(lvl, Rect2(10, -36, 18, 20), 0.0, Color(0.86, 0.88, 0.86), Color(0.3, 0.45, 0.5), 1.2)
	Arch.paint_room(lvl, Rect2(10, -16, 18, 10), 0.0, Color(0.56, 0.32, 0.3), C_WOOD, 1.0)
	# L1: the old masters (salon red), the modern wing (gallery white), the
	# north corridor, the balcony.
	Arch.paint_room(lvl, Rect2(-28, -36, 18, 30), S1, Color(0.52, 0.13, 0.13), C_WOOD, 0.9)
	Arch.paint_room(lvl, Rect2(10, -36, 18, 30), S1, Color(0.93, 0.93, 0.91))
	Arch.paint_room(lvl, Rect2(-20, -46, 40, 10), S1, Color(0.3, 0.43, 0.38), C_WOOD, 1.0)
	Arch.paint_room(lvl, Rect2(-10, -36, 20, 30), S1, C_CREAM, stone_dado, 1.0)
	# L2: the sculpture hall (stone blue), the lab, the curator's office, the balcony.
	Arch.paint_room(lvl, Rect2(-28, -36, 18, 30), S2, Color(0.64, 0.68, 0.72), Color(0.46, 0.49, 0.53), 1.0)
	Arch.paint_room(lvl, Rect2(10, -36, 18, 15), S2, Color(0.82, 0.87, 0.83))
	Arch.paint_room(lvl, Rect2(10, -21, 18, 15), S2, Color(0.24, 0.37, 0.3), C_WOOD, 1.0)
	Arch.paint_room(lvl, Rect2(-10, -36, 20, 30), S2, C_CREAM, stone_dado, 1.0)
	Arch.paint_room(lvl, Rect2(-20, -46, 40, 10), S2, C_CREAM)
	# The basement: the archive and the strongroom.
	Arch.paint_room(lvl, Rect2(-20, -46, 40, 10), B, Color(0.6, 0.56, 0.46), Color(0.4, 0.37, 0.32), 1.0)
	Arch.paint_room(lvl, Rect2(-10, -36, 20, 12), B, Color(0.45, 0.5, 0.56), Color(0, 0, 0, 0), 1.0, 0.5)


## Floor patterns per room (visual inlays over the level's own floors).
static func _floors(lvl: MuseumLevel) -> void:
	var marble_a := Color(0.86, 0.84, 0.79)
	var marble_b := Color(0.3, 0.32, 0.31)
	# The lobby: cream and rose; the atrium and donors' hall: the big marble checker.
	Arch.checker(lvl, Rect2(-10, -16, 20, 10), 0.0, 0.8, marble_a, Color(0.7, 0.55, 0.5))
	Arch.border(lvl, Rect2(-10, -16, 20, 10), 0.0, 0.4, Color(0.38, 0.16, 0.12))
	Arch.checker(lvl, Rect2(-10, -36, 20, 20), 0.0, 1.0, marble_a, marble_b)
	Arch.border(lvl, Rect2(-7.5, -32, 15, 12), 0.0, 0.5, Color(0.38, 0.16, 0.12))
	Arch.checker(lvl, Rect2(-20, -46, 40, 10), 0.0, 1.25, marble_a, Color(0.55, 0.45, 0.36))
	Arch.border(lvl, Rect2(-20, -46, 40, 10), 0.0, 0.5, Color(0.25, 0.12, 0.1))
	Arch.rug(lvl, Rect2(-6, -43, 12, 5), 0.0, C_VELVET, C_GOLD, 0.2)  # before the stage
	# Antiquities: sandstone and terracotta; the kitchen: small black and white.
	Arch.checker(lvl, Rect2(-28, -36, 18, 30), 0.0, 1.0, Color(0.78, 0.68, 0.5), Color(0.62, 0.36, 0.24), 0.6)
	Arch.border(lvl, Rect2(-27.85, -35.85, 17.7, 29.7), 0.0, 0.45, Color(0.3, 0.2, 0.14), 0.6)
	Arch.checker(lvl, Rect2(10, -36, 18, 20), 0.0, 0.5, Color(0.9, 0.9, 0.88), Color(0.12, 0.12, 0.13))
	Arch.rug(lvl, Rect2(12, -15, 14, 8), 0.0, Color(0.3, 0.12, 0.14), C_GOLD)  # the cloakroom
	# L1: parquet borders and a runner in the old masters, pale stone in the modern wing.
	Arch.border(lvl, Rect2(-27.85, -35.85, 17.7, 29.7), S1, 0.6, Color(0.42, 0.26, 0.14), 0.5)
	Arch.rug(lvl, Rect2(-20.4, -34.5, 2.8, 26), S1, Color(0.34, 0.08, 0.1), C_GOLD)
	Arch.checker(lvl, Rect2(10, -36, 18, 30), S1, 2.0, Color(0.7, 0.7, 0.68), Color(0.64, 0.64, 0.62), 0.5)
	Arch.border(lvl, Rect2(10.15, -35.85, 17.7, 29.7), S1, 0.3, Color(0.12, 0.12, 0.13), 0.5)
	# The balconies' marble; L2's sculpture hall: big grey and white slabs.
	for y in [S1, S2]:
		Arch.border(lvl, Rect2(-10, -36, 20, 30), y, 0.4, Color(0.38, 0.16, 0.12))
	Arch.checker(lvl, Rect2(-28, -36, 18, 30), S2, 1.5, marble_a, Color(0.55, 0.57, 0.6))
	Arch.border(lvl, Rect2(-27.85, -35.85, 17.7, 29.7), S2, 0.5, Color(0.3, 0.32, 0.36))
	Arch.rug(lvl, Rect2(12.5, -19.5, 10, 6), S2, Color(0.2, 0.3, 0.24), C_GOLD)  # the curator's office


## The atrium: a medallion inlaid under the dome, pilasters on its walls at
## every storey, and banded balcony fascias round the void at each floor and
## at the roof (above any head: the void's edges are railed).
static func _atrium(lvl: MuseumLevel) -> void:
	var c := Vector3(DOME_AT.x, 0, DOME_AT.z)
	var parts := {}
	var ring := Arch.part(lvl, parts, Arch.mat(Color(0.38, 0.16, 0.12), 0.3))
	var gold := Arch.part(lvl, parts, Arch.mat(C_GOLD, 0.3, 0.5))
	var pale := Arch.part(lvl, parts, Arch.mat(Color(0.92, 0.9, 0.85), 0.25))
	var h := 0.032
	var sides := 32
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var y := Vector3(0, h, 0)
		ring.quad(c + d0 * 4.0 + y, c + d1 * 4.0 + y, c + d1 * 4.6 + y, c + d0 * 4.6 + y, Vector3.UP)
		gold.quad(c + d0 * 3.75 + y, c + d1 * 3.75 + y, c + d1 * 4.0 + y, c + d0 * 4.0 + y, Vector3.UP)
		pale.tri(c + y, c + d0 * 3.75 + y, c + d1 * 3.75 + y, Vector3.UP)
	# An eight-point star in the middle.
	var star := Arch.part(lvl, parts, Arch.mat(Color(0.38, 0.16, 0.12), 0.3))
	for i in 8:
		var a := TAU * i / 8.0
		var tip := c + Vector3(cos(a), 0, sin(a)) * (3.2 if i % 2 == 0 else 2.2) + Vector3(0, h + 0.002, 0)
		var l := c + Vector3(cos(a - 0.35), 0, sin(a - 0.35)) * 0.8 + Vector3(0, h + 0.002, 0)
		var r := c + Vector3(cos(a + 0.35), 0, sin(a + 0.35)) * 0.8 + Vector3(0, h + 0.002, 0)
		star.tri(l, tip, r, Vector3.UP)
		star.tri(l, r, c + Vector3(0, h + 0.002, 0), Vector3.UP)
	Arch.emit(lvl, "Medallion", parts, false)  # i18n-ignore (node names)
	# Pilasters on the atrium's side walls, the same bays on every storey.
	for k in [0, 1, 2]:
		var y := Storey.y(k)
		for z in [-33.0, -29.5, -22.5, -19.0]:
			Arch.pilaster(lvl, Vector3(-10, y, z), Vector3.RIGHT, 0.5, Level.WALL_H, 0.1, C_TRIM)
			Arch.pilaster(lvl, Vector3(10, y, z), Vector3.LEFT, 0.5, Level.WALL_H, 0.1, C_TRIM)
	# Fascias on the void's edges, under each balcony and the roof.
	var v := MuseumLevel.VOID
	parts = {}
	var fascia := Arch.part(lvl, parts, Arch.mat(C_TRIM, 0.55))
	var line := Arch.part(lvl, parts, Arch.mat(C_GOLD, 0.35, 0.6))
	for y: float in [S1, S2, SR]:
		var y0 := y - 0.62
		var y1 := y - 0.04
		var edges := [[Vector3(v.position.x, 0, v.position.y), Vector3(v.end.x, 0, v.position.y), Vector3.FORWARD],
			[Vector3(v.position.x, 0, v.end.y), Vector3(v.end.x, 0, v.end.y), Vector3.BACK],
			[Vector3(v.position.x, 0, v.position.y), Vector3(v.position.x, 0, v.end.y), Vector3.LEFT],
			[Vector3(v.end.x, 0, v.position.y), Vector3(v.end.x, 0, v.end.y), Vector3.RIGHT]]
		for edge: Array in edges:
			var a: Vector3 = edge[0]
			var b: Vector3 = edge[1]
			var out: Vector3 = edge[2]
			# Each end runs 0.1 m on to meet its neighbour, but never over the grand
			# stair (x -7.5..-5.5, climbing from z -26 to the south edge): the L1
			# fascias stop short of it, out of reach of a head on the stair.
			var ext := Vector2(0.1, 0.1)
			if y == S1 and out == Vector3.BACK:
				a.x = -5.4  # (the stair's east side is x -5.5)
				ext.x = 0.0
			if y == S1 and out == Vector3.LEFT:
				b.z = -26.0
				ext.y = 0.0
			var along := (b - a)
			var dir := along.normalized()
			a -= dir * ext.x
			b += dir * ext.y
			along = b - a
			# The fascia hangs just inside the void (its face 0.14 m in from the edge).
			var mid := (a + b) / 2.0 - out * 0.1
			var basis := Basis(along.normalized(), Vector3.UP, along.normalized().cross(Vector3.UP))
			fascia.box(Vector3(mid.x, (y0 + y1) / 2.0, mid.z), Vector3(along.length(), y1 - y0, 0.08), basis)
			var g := mid - out * 0.045
			line.box(Vector3(g.x, y0 + 0.16, g.z), Vector3(along.length(), 0.06, 0.02), basis)
	Arch.emit(lvl, "Fascia", parts, false)  # i18n-ignore (node names)


## The dome over the atrium: a glazed drum on the glass roof, ribbed, under a
## lead dome with a small lantern; from below, through the glass, a coffered
## inner dome round a bright oculus. Solid (a convex body round drum and dome).
static func _dome(lvl: MuseumLevel) -> void:
	var c := DOME_AT
	var parts := {}
	var glass := Arch.part(lvl, parts, Arch.mat(Color(0.55, 0.68, 0.74), 0.08, 0.3, 0.15))
	var frame := Arch.part(lvl, parts, Arch.mat(Color(0.2, 0.22, 0.22), 0.4, 0.6))
	var stone := Arch.part(lvl, parts, Arch.mat(C_TRIM, 0.6))
	var sides := 24
	var up := Vector3(0, DRUM_H, 0)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var b0 := c + d0 * DRUM_R
		var b1 := c + d1 * DRUM_R
		glass.quad(b0, b1, b1 + up, b0 + up, d0 + d1)
		glass.quad(b0, b1, b1 + up, b0 + up, -(d0 + d1))
		frame.box(b0 + up / 2.0, Vector3(0.12, DRUM_H, 0.12), Basis(Vector3.UP, -a0))
	# Rings, not discs: a cap would hide the dome from the atrium (and the atrium from above).
	_ring(stone, c, DRUM_R - 0.1, DRUM_R + 0.2, 0.25, sides)  # the base ring
	_ring(stone, c + up, DRUM_R - 0.1, DRUM_R + 0.3, 0.14, sides)  # the drum's cornice
	var top := c + up + Vector3(0, 0.14, 0)
	# The outer dome (lead, with ribs), the lantern and its finial.
	var lead := Arch.part(lvl, parts, Arch.mat(C_LEAD, 0.45, 0.35))
	lead.dome(top, DRUM_R + 0.1, DOME_H, sides, 8)
	var rings := 8
	for i in 12:
		var a := TAU * i / 12.0
		for j in rings - 1:
			var p0 := PI / 2.0 * j / rings
			var p1 := PI / 2.0 * (j + 1) / rings
			var q0 := top + Vector3(cos(a) * cos(p0) * (DRUM_R + 0.16), sin(p0) * (DOME_H + 0.06), sin(a) * cos(p0) * (DRUM_R + 0.16))
			var q1 := top + Vector3(cos(a) * cos(p1) * (DRUM_R + 0.16), sin(p1) * (DOME_H + 0.06), sin(a) * cos(p1) * (DRUM_R + 0.16))
			var dir := (q1 - q0).normalized()
			var across := Vector3(-sin(a), 0, cos(a))
			stone.box((q0 + q1) / 2.0, Vector3(0.16, (q1 - q0).length() + 0.05, 0.1), Basis(across, dir, across.cross(dir)))
	var lantern_at := top + Vector3(0, DOME_H - 0.05, 0)
	stone.cylinder(lantern_at, 0.9, 0.9, 0.9, 12, false)
	lead.dome(lantern_at + Vector3(0, 0.9, 0), 1.05, 0.8, 12, 4)
	frame.cylinder(lantern_at + Vector3(0, 1.65, 0), 0.12, 0.03, 0.7, 8)
	# Inside: the coffered dome (seen through the atrium's glass), cream ribs and
	# gilt coffers, round an oculus that glows.
	var cream := Arch.part(lvl, parts, Arch.mat(C_CREAM, 0.6, 0.0, 0.35))
	var coffer := Arch.part(lvl, parts, Arch.mat(Color(0.62, 0.48, 0.3), 0.5, 0.2, 0.2))
	var oculus := Arch.part(lvl, parts, Arch.mat(Color(1.0, 0.95, 0.82), 0.4, 0.0, 1.6))
	var ri := DRUM_R - 0.05
	var hi := DOME_H - 0.1
	for j in rings:
		var p0 := PI / 2.0 * j / rings
		var p1 := PI / 2.0 * (j + 1) / rings
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var q := [_dp(top, ri, hi, a0, p0), _dp(top, ri, hi, a1, p0), _dp(top, ri, hi, a1, p1), _dp(top, ri, hi, a0, p1)]
			var m: Vector3 = (q[0] + q[1] + q[2] + q[3]) / 4.0
			var inward := (top + Vector3(0, hi * 0.3, 0)) - m
			if j == rings - 1:
				oculus.tri(q[0], q[1], q[2], inward)
				continue
			cream.quad(q[0], q[1], q[2], q[3], inward)
			if j < rings - 2:
				var k := 0.28
				var o := inward.normalized() * 0.03
				coffer.quad(q[0].lerp(m, k) + o, q[1].lerp(m, k) + o, q[2].lerp(m, k) + o, q[3].lerp(m, k) + o, inward)
	# No shadow: daylight still reaches the gala through the glass round the drum.
	Arch.emit(lvl, "Dome", parts, false)  # i18n-ignore (node names)
	var pts := PackedVector3Array()
	for i in 16:
		var a := TAU * i / 16.0
		for y in [0.0, DRUM_H + 0.14]:
			pts.append(Vector3(cos(a) * (DRUM_R + 0.3), y, sin(a) * (DRUM_R + 0.3)))
		pts.append(Vector3(cos(a) * DRUM_R * 0.7, DRUM_H + 0.14 + DOME_H * 0.7, sin(a) * DRUM_R * 0.7))
	pts.append(Vector3(0, DRUM_H + 0.14 + DOME_H, 0))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	Arch._solid(lvl, "DomeBody", Transform3D(Basis(), lvl._m(c)), shape)  # i18n-ignore (node names)


## A flat ring (an annulus `h` tall) on `base`, from radius r0 to r1: its outer
## and inner faces, its top and its underside.
static func _ring(b: Arch.Buf, base: Vector3, r0: float, r1: float, h: float, sides: int) -> void:
	var up := Vector3(0, h, 0)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		b.quad(base + d0 * r1, base + d1 * r1, base + d1 * r1 + up, base + d0 * r1 + up, d0 + d1)
		b.quad(base + d0 * r0, base + d1 * r0, base + d1 * r0 + up, base + d0 * r0 + up, -(d0 + d1))
		b.quad(base + d0 * r0 + up, base + d1 * r0 + up, base + d1 * r1 + up, base + d0 * r1 + up, Vector3.UP)
		b.quad(base + d0 * r0, base + d1 * r0, base + d1 * r1, base + d0 * r1, Vector3.DOWN)


static func _dp(base: Vector3, r: float, h: float, a: float, p: float) -> Vector3:
	return base + Vector3(cos(a) * cos(p) * r, sin(p) * h, sin(a) * cos(p) * r)


## The galleries: stone arches over their doorways, the sculpture hall's arcade
## (an aisle of arches down its west side), niches between the hall's paintings.
static func _galleries(lvl: MuseumLevel) -> void:
	var along_z := Vector3.BACK
	var along_x := Vector3.RIGHT
	# [doorway centre (floor point), along the wall]: plain doorways only (never
	# over a door that's an obstacle: it would clip the door).
	var doors := [[Vector3(-10, 0, -26), along_z], [Vector3(10, 0, -26), along_z], [Vector3(10, 0, -10), along_z],
		[Vector3(-15, 0, -36), along_x], [Vector3(-15, S1, -36), along_x], [Vector3(15, S1, -36), along_x],
		[Vector3(-10, S2, -13), along_z], [Vector3(10, S2, -13), along_z], [Vector3(-15, S2, -36), along_x],
		[Vector3(15, S2, -36), along_x], [Vector3(15, S2, -21), along_x]]
	for d: Array in doors:
		Arch.door_arch(lvl, d[0], d[1], 2.0, 2.9, 3.35, Level.WALL_H, Level.WALL_T + 0.04, C_STONE, C_GOLD)
	Arch.arcade(lvl, ARCADE_FROM, ARCADE_TO, ARCADE_BAYS, ARCADE_R, Level.WALL_H, 2.9, 3.3, Color(0.88, 0.87, 0.84), 0.4)
	# Shallow niches on the hall's east wall (painted recesses, visual).
	var parts := {}
	var niche := Arch.part(lvl, parts, Arch.mat(Color(0.48, 0.52, 0.58), 0.8))
	var rim := Arch.part(lvl, parts, Arch.mat(C_TRIM, 0.6))
	for z in [-31.0, -24.0, -17.0]:
		var at := Vector3(-10.15 - 0.02, S2, z)
		niche.box(at + Vector3(0, 1.7, 0), Vector3(0.01, 2.6, 1.4))
		rim.box(at + Vector3(0, 0.38, 0), Vector3(0.05, 0.06, 1.6))
		rim.box(at + Vector3(0, 3.02, 0), Vector3(0.05, 0.06, 1.6))
	Arch.emit(lvl, "Niche", parts, false)  # i18n-ignore (node names)
	# A picture rail under the ceiling round each gallery (above any head), and
	# gilt frames round the paintings on the gallery walls.
	var rail := Color(0.62, 0.5, 0.3)
	# [room, floor, doorways (centres) in its north, west and east walls]: the
	# rail breaks at each one (it would bar the arch over it).
	for room: Array in [[Rect2(-28, -36, 18, 30), 0.0, [-15.0], [-11.0], [-26.0]], [Rect2(-28, -36, 18, 30), S1, [-15.0], [], []],
			[Rect2(10, -36, 18, 30), S1, [15.0], [], []], [Rect2(-28, -36, 18, 30), S2, [-15.0], [], [-13.0]]]:
		var r: Rect2 = room[0]
		var y: float = room[1]
		var y0 := y + 3.05
		var y1 := y + 3.3
		_rail(lvl, Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), Vector3.BACK, y0, y1, room[2], rail)
		_rail(lvl, Vector3(r.position.x, 0, r.end.y), Vector3(r.end.x, 0, r.end.y), Vector3.FORWARD, y0, y1, [], rail)
		_rail(lvl, Vector3(r.position.x, 0, r.position.y), Vector3(r.position.x, 0, r.end.y), Vector3.RIGHT, y0, y1, room[3], rail)
		_rail(lvl, Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), Vector3.LEFT, y0, y1, room[4], rail)
	parts = {}
	var gilt := Arch.part(lvl, parts, Arch.mat(C_GOLD, 0.35, 0.6))
	for k in [1, 2]:
		var y := Storey.y(k) + 1.8
		for z in [-12.0, -20.0, -28.0]:
			for x in ([-27.78, 27.78] if k == 1 else [-27.78]):
				for s in [-1.0, 1.0]:
					gilt.box(Vector3(x, y + s * 0.76, z), Vector3(0.1, 0.12, 2.24))
					gilt.box(Vector3(x, y, z + s * 1.06), Vector3(0.1, 1.64, 0.12))
	Arch.emit(lvl, "Frames", parts)  # i18n-ignore (node names)


## A rail (a thin band) along a wall from `from` to `to`, broken for 2 m
## doorways centred at `gaps` (positions along the wall: x or z).
static func _rail(lvl: Level, from: Vector3, to: Vector3, out: Vector3, y0: float, y1: float, gaps: Array, color: Color) -> void:
	var along_x := absf(to.x - from.x) > absf(to.z - from.z)
	var at := from.x if along_x else from.z
	var cuts := gaps.duplicate()
	cuts.sort()
	cuts.append(INF)
	for g: float in cuts:
		var stop := minf(g - 1.0, to.x if along_x else to.z)
		if stop > at:
			var a := Vector3(at, 0, from.z) if along_x else Vector3(from.x, 0, at)
			var b := Vector3(stop, 0, from.z) if along_x else Vector3(from.x, 0, stop)
			Arch.band(lvl, a, b, out, y0, y1, 0.1, color)
		at = g + 1.0


## The gala: bunting strung across the atrium (over the void, above the
## balcony's heads), tall banners on the balcony's back wall and on the facade,
## a red carpet from the steps through the lobby between two rope lines, and a
## sign over the donors' hall's stage.
static func _gala(lvl: MuseumLevel) -> void:
	var v := MuseumLevel.VOID
	var parts := {}
	var colors := [C_VELVET, C_GOLD, C_CREAM]
	var cord := Arch.part(lvl, parts, Arch.mat(Color(0.2, 0.18, 0.15), 0.8))
	var flags := []
	for col in colors:
		flags.append(Arch.part(lvl, parts, Arch.mat(col, 0.8)))
	var k := 0
	for z in [-22.0, -24.7, -27.3, -30.0]:
		var n := 20
		for i in n:
			var x0 := v.position.x + v.size.x * i / n
			var x1 := v.position.x + v.size.x * (i + 1) / n
			var y0 := _sag(x0, v, 7.1)
			var y1 := _sag(x1, v, 7.1)
			cord.box(Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, z), Vector3(x1 - x0 + 0.02, 0.025, 0.025),
				Basis(Vector3(x1 - x0, y1 - y0, 0).normalized(), Vector3(-(y1 - y0), x1 - x0, 0).normalized(), Vector3.BACK))
			var mid := (x0 + x1) / 2.0
			var b: Arch.Buf = flags[k % colors.size()]
			b.tri(Vector3(x0 + 0.05, y0, z), Vector3(x1 - 0.05, y1, z), Vector3(mid, (y0 + y1) / 2.0 - 0.34, z), Vector3.BACK)
			b.tri(Vector3(x0 + 0.05, y0, z), Vector3(x1 - 0.05, y1, z), Vector3(mid, (y0 + y1) / 2.0 - 0.34, z), Vector3.FORWARD)
			k += 1
	Arch.emit(lvl, "Bunting", parts, false)  # i18n-ignore (node names)
	# Banners: on the L1 balcony's back wall (facing the void) and on the facade.
	for x in [-4.6, 4.6]:
		_banner(lvl, Vector3(x, 0, -36), Vector3.BACK, 1.5, S1 + 0.5, S1 + 3.3)
	for x in [-13.45, 13.45]:
		_banner(lvl, Vector3(x, 0, -6), Vector3.BACK, 1.6, 4.1, 10.1, 0.13)  # proud of the string course
	# The red carpet: through the lobby and up onto the portico.
	Arch.rug(lvl, Rect2(-1.2, -15.6, 2.4, 9.6), 0.0, Color(0.6, 0.06, 0.08), C_GOLD, 0.1)
	Arch.rug(lvl, Rect2(-1.2, PORTICO.position.y, 2.4, PORTICO.size.y), 0.12, Color(0.6, 0.06, 0.08), C_GOLD, 0.1)
	# The rope lines: brass stanchions and velvet swags (visual) on one low
	# collider per line (you can't step through between the posts).
	parts = {}
	var brass := Arch.part(lvl, parts, Arch.mat(C_GOLD, 0.3, 0.7))
	var rope := Arch.part(lvl, parts, Arch.mat(C_VELVET, 0.9))
	for ln: Array in ROPE_LINES:
		var a: Vector3 = ln[0]
		var b: Vector3 = ln[1]
		Arch._long_solid(lvl, "RopeLine", a, b, ROPE_H, ROPE_W, null, 0.0)  # i18n-ignore (node names)
		var posts := 5
		for i in posts:
			var p := a.lerp(b, float(i) / (posts - 1))
			brass.cylinder(p, 0.16, 0.16, 0.04, 10)
			brass.cylinder(p, 0.035, 0.035, 0.92, 8)
			brass.cylinder(p + Vector3(0, 0.92, 0), 0.06, 0.06, 0.06, 8)
			if i == posts - 1:
				continue
			var q := a.lerp(b, float(i + 1) / (posts - 1))
			var segs := 4
			for s in segs:
				var t0 := float(s) / segs
				var t1 := float(s + 1) / segs
				var r0 := p.lerp(q, t0) + Vector3(0, 0.86 - 0.18 * sin(PI * t0), 0)
				var r1 := p.lerp(q, t1) + Vector3(0, 0.86 - 0.18 * sin(PI * t1), 0)
				var dir := (r1 - r0).normalized()
				rope.box((r0 + r1) / 2.0, Vector3(0.04, 0.04, (r1 - r0).length() + 0.02), Basis(dir.cross(Vector3.UP).normalized(), Vector3.UP, dir).orthonormalized())
	Arch.emit(lvl, "Stanchions", parts)  # i18n-ignore (node names)
	# The stage: a backdrop of banners and the gala's sign over it.
	for x in [-5.2, 5.2]:
		_banner(lvl, Vector3(x, 0, -46), Vector3.BACK, 1.2, 0.5, 3.3)
	Arch.sign_board(lvl, Vector3(0, 0, -46), Vector3.BACK, 4.6, 2.95, GALA_TEXT, C_VELVET, C_GOLD)


## The bunting's height at x across the void: a shallow sag from `top`.
static func _sag(x: float, v: Rect2, top: float) -> float:
	var t := (x - v.position.x) / v.size.x
	return top - 0.4 * sin(PI * t)


## A hanging banner on a wall's face (a few centimetres proud): velvet with a
## gold border, a gold roundel and a fringed point at the bottom.
static func _banner(lvl: Level, at: Vector3, out: Vector3, width: float, y0: float, y1: float, proud := 0.03) -> void:
	var parts := {}
	var cloth := Arch.part(lvl, parts, Arch.mat(C_VELVET, 0.9))
	var gold := Arch.part(lvl, parts, Arch.mat(C_GOLD, 0.35, 0.6))
	var o := out.normalized()
	var x := Vector3(-o.z, 0, o.x)
	var f := at + o * (Level.WALL_T / 2.0 + proud)
	var basis := Basis(x, Vector3.UP, o)
	var tail := 0.4
	cloth.box(f + Vector3(0, (y0 + tail + y1) / 2.0 - at.y, 0), Vector3(width, y1 - y0 - tail, 0.02), basis)
	var bl := f + x * (-width / 2.0) + Vector3(0, y0 + tail - at.y, 0) + o * 0.011
	var br := f + x * (width / 2.0) + Vector3(0, y0 + tail - at.y, 0) + o * 0.011
	cloth.tri(bl, br, f + Vector3(0, y0 - at.y, 0) + o * 0.011, o)
	gold.box(f + o * 0.015 + Vector3(0, y1 - 0.1 - at.y, 0), Vector3(width + 0.2, 0.08, 0.03), basis)  # the rod
	for s in [-1.0, 1.0]:
		gold.box(f + o * 0.013 + x * s * (width / 2.0 - 0.1) + Vector3(0, (y0 + tail + y1) / 2.0 - at.y, 0),
			Vector3(0.05, y1 - y0 - tail - 0.3, 0.01), basis)
	var hub := f + o * 0.014 + Vector3(0, y1 - (y1 - y0) * 0.32 - at.y, 0)
	var r := width * 0.28
	for i in 16:
		var a0 := TAU * i / 16.0
		var a1 := TAU * (i + 1) / 16.0
		gold.tri(hub, hub + x * cos(a0) * r + Vector3(0, sin(a0) * r, 0), hub + x * cos(a1) * r + Vector3(0, sin(a1) * r, 0), o)
	Arch.emit(lvl, "Banner", parts, false)  # i18n-ignore (node names)


# --- The roof --------------------------------------------------------------------------

## Copings on the parapets (on top of them), leaving the fire escape's way in.
static func _roof(lvl: MuseumLevel) -> void:
	var y0 := SR + Level.EDGE_H
	for seg in [[Vector3(-28, 0, -6), Vector3(28, 0, -6)], [Vector3(-28, 0, -46), Vector3(28, 0, -46)],
			[Vector3(28, 0, -46), Vector3(28, 0, -6)], [Vector3(-28, 0, -46), Vector3(-28, 0, -27)],
			[Vector3(-28, 0, -24), Vector3(-28, 0, -6)]]:
		var along_x := absf(seg[0].x - seg[1].x) > 1.0
		Arch.band(lvl, seg[0], seg[1], Vector3.BACK if along_x else Vector3.RIGHT, y0, y0 + 0.08, 0.36, C_TRIM, -0.18, along_x)
