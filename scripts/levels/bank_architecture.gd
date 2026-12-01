class_name BankArchitecture
extends RefCounted
## The Prosperous & Unassailable Bank's architecture (#259, the Arch kit's showcase): a
## columned portico with a pediment and steps, a classical facade (plinth,
## pilasters, arched windows, string course, cornice), a marble hall with
## engaged columns and a coffered ceiling under a glazed lantern dome, colour
## zones per room, and a street with trees, lamps, benches and kerbs.
##
## Gameplay stays as it was: every room, coordinate, way in and job is the
## bank's own (bank_level.gd). What's solid here is placed clear of the ways
## in, the spawn points, the van zone and the tool rack (tests/unit/test_bank_arch.gd
## checks the distances); everything else is visual only.

## The lantern over the hall's atrium: its hole in the roof (unmirrored; the
## drum, 2.9 m round, covers it), the drum's radius and height.
const LANTERN_AT := Vector3(0, BankLevel.TOP, -4)
const LANTERN_HOLE := AABB(Vector3(-1.8, BankLevel.UP, -5.8), Vector3(3.6, 1, 3.6))
const LANTERN_R := 2.9
const DRUM_H := 1.3
## The portico's columns (floor points) and the street's solid furniture: the
## bank's tests keep these clear of the ways in and the spawn points.
const PORTICO_COLUMNS: Array[Vector3] = [Vector3(-3.9, 0, 2.0), Vector3(-1.7, 0, 2.0), Vector3(1.7, 0, 2.0), Vector3(3.9, 0, 2.0)]
const TREES: Array[Vector3] = [Vector3(-23, 0, 5.0), Vector3(-10, 0, 5.0), Vector3(10, 0, 5.0), Vector3(23, 0, 5.0)]
const LAMPS: Array[Vector3] = [Vector3(-27.5, 0, 4.6), Vector3(-16.5, 0, 4.6), Vector3(-6, 0, 4.6), Vector3(6, 0, 4.6),
	Vector3(16.5, 0, 4.6), Vector3(27.5, 0, 4.6)]
const BENCHES: Array[Vector3] = [Vector3(-9, 0, 0.8), Vector3(9, 0, 0.8)]
const PLANTERS: Array[Vector3] = [Vector3(-5.7, 0, 1.4), Vector3(5.7, 0, 1.4)]
## The hall's engaged columns: on the wall faces, half sunk in the walls.
## (West, z -5.3: clear of the janitor's closet door, which a guard must fit through.)
const HALL_COLUMNS: Array[Vector3] = [Vector3(-14.85, 0, -1.6), Vector3(-14.85, 0, -5.3), Vector3(14.85, 0, -1.6),
	Vector3(14.85, 0, -6.6), Vector3(-11.5, 0, -9.85), Vector3(11.5, 0, -9.85)]
const CAFE_TABLES: Array[Vector3] = [Vector3(-24.5, 0.4, 1.7), Vector3(-17.5, 0.4, 1.7)]

const UP := BankLevel.UP
const TOP := BankLevel.TOP


static func build(lvl: BankLevel) -> void:
	var p := Arch.palette("bank")
	_facade(lvl, p)
	_portico(lvl, p)
	_street(lvl)
	_hall(lvl, p)
	_rooms(lvl, p)
	_roof(lvl, p)
	_cafe(lvl)


## The bank's outside walls: south (the street), east (the alley, south of the
## alley stairs' landing), north (the back lane) and west above the cafe.
static func _facade(lvl: BankLevel, p: Dictionary) -> void:
	var s := Vector3.BACK
	# Plinth either side of the door, and round the corner into the alley.
	Arch.band(lvl, Vector3(-15, 0, 0), Vector3(-1.05, 0, 0), s, 0.0, 0.7, 0.12, p.stone_dark)
	Arch.band(lvl, Vector3(1.05, 0, 0), Vector3(15, 0, 0), s, 0.0, 0.7, 0.12, p.stone_dark)
	# (Not across the side door: it's a breach the police kick in, #226.)
	Arch.band(lvl, Vector3(15, 0, -8.8), Vector3(15, 0, -5.75), Vector3.RIGHT, 0.0, 0.7, 0.12, p.stone_dark)
	Arch.band(lvl, Vector3(15, 0, -4.25), Vector3(15, 0, 0), Vector3.RIGHT, 0.0, 0.7, 0.12, p.stone_dark, Level.WALL_T / 2.0, true)
	# String course at the first floor, cornice at the roof line.
	Arch.band(lvl, Vector3(-15, 0, 0), Vector3(15, 0, 0), s, 3.5, 3.75, 0.16, p.trim, Level.WALL_T / 2.0, true)
	Arch.band(lvl, Vector3(15, 0, -8.8), Vector3(15, 0, 0), Vector3.RIGHT, 3.5, 3.75, 0.16, p.trim)
	Arch.band(lvl, Vector3(-15, 0, -22), Vector3(15, 0, -22), Vector3.FORWARD, 3.5, 3.75, 0.16, p.trim, Level.WALL_T / 2.0, true)
	Arch.cornice(lvl, Vector3(-15, 0, 0), Vector3(15, 0, 0), s, 6.9, p.trim)
	Arch.cornice(lvl, Vector3(15, 0, -8.8), Vector3(15, 0, 0), Vector3.RIGHT, 6.9, p.trim)
	Arch.cornice(lvl, Vector3(-15, 0, -22), Vector3(15, 0, -22), Vector3.FORWARD, 6.9, p.trim)
	Arch.cornice(lvl, Vector3(-15, 0, -22), Vector3(-15, 0, 0), Vector3.LEFT, 6.9, p.trim)
	# Pilasters between the bays, the corners included.
	for x in [-14.8, -11.0, -7.05, 7.05, 11.0, 14.8]:
		Arch.pilaster(lvl, Vector3(x, 0.7, 0), s, 0.6, 6.2, 0.12, p.stone)
	# Arched windows, ground and first floor, in the three bays each side.
	for x in [-12.9, -9.0, -5.1, 5.1, 9.0, 12.9]:
		Arch.window(lvl, Vector3(x, 0, 0), s, 1.5, 1.5, 1.0, true, p.frame, p.glass, p.trim)
		Arch.window(lvl, Vector3(x, 0, 0), s, 1.5, 1.3, 4.6, true, p.frame, p.glass, p.trim)
	for z in [-2.6, -7.6]:
		Arch.window(lvl, Vector3(15, 0, z), Vector3.RIGHT, 1.3, 1.5, 1.0, true, p.frame, p.glass, p.trim)
		Arch.window(lvl, Vector3(15, 0, z), Vector3.RIGHT, 1.3, 1.3, 4.6, true, p.frame, p.glass, p.trim)
	# The back lane: plain first-floor windows and air-conditioning units up high.
	for x in [-11.0, -6.0, 6.0, 11.0]:
		Arch.window(lvl, Vector3(x, 0, -22), Vector3.FORWARD, 1.2, 1.3, 4.7, false, p.frame, p.glass, p.trim)
	for x in [-5.0, 4.0]:
		Arch.ac_unit(lvl, Vector3(x, 2.9, -22.5), Vector3.FORWARD, false)


## The entrance: steps (visual, 12 cm in all), four columns (solid), an
## entablature with the bank's name, a pediment, and an arch over the door.
static func _portico(lvl: BankLevel, p: Dictionary) -> void:
	Arch.pavement(lvl, Rect2(-4.9, 0.15, 9.8, 2.75), 0.0, 0.04, p.stone_dark)
	Arch.pavement(lvl, Rect2(-4.75, 0.15, 9.5, 2.5), 0.0, 0.08, p.stone)
	Arch.pavement(lvl, Rect2(-4.6, 0.15, 9.2, 2.25), 0.0, 0.12, p.trim)
	for c in PORTICO_COLUMNS:
		Arch.column(lvl, c, 0.3, Level.WALL_H, p.trim, 12, true, "PorticoColumn")
	var parts := {}
	var stone := Arch.part(lvl, parts, Arch.mat(p.stone, 0.6))
	stone.box(Vector3(0, 3.85, 1.3), Vector3(9.7, 0.7, 2.3))  # architrave and frieze
	stone.box(Vector3(0, 4.26, 1.38), Vector3(10.1, 0.12, 2.5))  # its cornice
	Arch.emit(lvl, "Entablature", parts)  # i18n-ignore (node names)
	Arch.gable_roof(lvl, AABB(Vector3(-4.85, 4.32, 0.15), Vector3(9.7, 1, 2.3)), 1.25, false, 0.2, p.roof, p.trim)
	Arch.sign_board(lvl, Vector3(0, 0, 2.3), Vector3.BACK, 6.4, 3.85, "The Prosperous & Unassailable Bank", Color(0.1, 0.2, 0.16), p.brass)  # i18n-ignore (the Label3D translates it; extracted via display_name())
	Arch.door_arch(lvl, Vector3(0, 0, 0), Vector3.RIGHT, 2.1, 2.9, 3.3, Level.WALL_H, Level.WALL_T + 0.04, p.stone, p.brass)


## The street in front: a pavement with a kerb (dropped where the van parks),
## trees and lamps along the kerb, benches and planters by the bank, a centre line.
static func _street(lvl: BankLevel) -> void:
	var st := Arch.palette("street")
	Arch.pavement(lvl, Rect2(-30, 0.15, 60, 3.85), 0.0, 0.03, st.pavement)
	Arch.kerb(lvl, Vector3(-30, 0, 4.0), Vector3(-2.7, 0, 4.0), Vector3.BACK)
	Arch.kerb(lvl, Vector3(2.7, 0, 4.0), Vector3(30, 0, 4.0), Vector3.BACK)
	var parts := {}
	var line := Arch.part(lvl, parts, Arch.mat(st.line, 0.8))
	for x in range(-29, 29, 4):
		line.quad(Vector3(x, 0.012, 15.4), Vector3(x + 2, 0.012, 15.4), Vector3(x + 2, 0.012, 15.6), Vector3(x, 0.012, 15.6), Vector3.UP)
	Arch.emit(lvl, "RoadLine", parts, false)
	for t in TREES:
		Arch.tree(lvl, t)
	for l in LAMPS:
		Arch.lamp_post(lvl, l)
	for b in BENCHES:
		Arch.bench(lvl, b, Vector3.RIGHT, Vector3.BACK)
	for pl in PLANTERS:
		Arch.planter(lvl, pl, Vector3(0.9, 0.55, 0.9))


## The banking hall: a marble checker floor with a border, engaged columns round
## the walls under a cornice, cream walls over a wood dado, and a coffered
## ceiling under the roof over the atrium, framing the lantern.
static func _hall(lvl: BankLevel, p: Dictionary) -> void:
	var hall := Rect2(-14.85, -9.85, 29.7, 9.7)
	Arch.checker(lvl, hall, 0.0, 1.0, p.marble_a, p.marble_b)
	Arch.border(lvl, hall, 0.0, 0.45, p.border)
	for c in HALL_COLUMNS:
		Arch.column(lvl, c, 0.3, Level.WALL_H, p.marble_a, 12, true, "HallColumn")
	Arch.band(lvl, Vector3(-15, 0, -10), Vector3(-15, 0, 0), Vector3.RIGHT, 3.25, 3.5, 0.14, p.trim)
	Arch.band(lvl, Vector3(15, 0, -10), Vector3(15, 0, 0), Vector3.LEFT, 3.25, 3.5, 0.14, p.trim)
	Arch.band(lvl, Vector3(-15, 0, -10), Vector3(15, 0, -10), Vector3.BACK, 3.25, 3.5, 0.14, p.trim)
	Arch.band(lvl, Vector3(-15, 0, 0), Vector3(2.5, 0, 0), Vector3.FORWARD, 3.25, 3.5, 0.14, p.trim)  # not over the grand stair
	# Coffers: beams under the roof over the atrium (x -9..9, z -8..0), clear of
	# the light fittings (on a 4 m grid at x 0, ±4, ±8) and of the lantern's hole.
	var parts := {}
	var beam := Arch.part(lvl, parts, Arch.mat(p.cream, 0.7))
	var gold := Arch.part(lvl, parts, Arch.mat(p.brass, 0.35, 0.6))
	var y := Level.ROOF_Y + Storey.HEIGHT - 0.2  # the roof slab's underside
	for x in [-9.0, -6.0, -2.0, 2.0, 6.0, 9.0]:
		beam.box(Vector3(x, y - 0.2, -4.075), Vector3(0.3, 0.4, 7.85))
	for z in [-8.0, -6.0, -2.0]:
		beam.box(Vector3(0, y - 0.2, z), Vector3(18.3, 0.4, 0.3))
	var h := LANTERN_HOLE
	for z in [h.position.z, h.end.z]:
		gold.box(Vector3(0, y - 0.05, z), Vector3(h.size.x + 0.2, 0.1, 0.1))
	for x in [h.position.x, h.end.x]:
		gold.box(Vector3(x, y - 0.05, h.get_center().z), Vector3(0.1, 0.1, h.size.z + 0.2))
	Arch.emit(lvl, "Coffers", parts, false)  # i18n-ignore (node names)


## Colour zones: each room its own wall colour (thin panels on the walls' room
## faces, never across a doorway).
static func _rooms(lvl: BankLevel, p: Dictionary) -> void:
	Arch.paint_room(lvl, Rect2(-15, -10, 30, 10), 0.0, p.cream, p.wood, 1.0)  # the hall
	Arch.paint_room(lvl, Rect2(-15, -22, 13, 12), 0.0, Color(0.62, 0.66, 0.60), Color(0.42, 0.46, 0.42), 1.0)  # office
	Arch.paint_room(lvl, Rect2(3, -22, 10, 8), 0.0, Color(0.45, 0.48, 0.52), Color(0, 0, 0, 0), 1.0, 0.5)  # vault
	Arch.paint_room(lvl, Rect2(-2, -14, 17, 4), 0.0, Color(0.66, 0.63, 0.58))  # antechamber
	Arch.paint_room(lvl, Rect2(-15, -10, 30, 10), UP, p.cream, p.wood, 1.0)  # mezzanine
	Arch.paint_room(lvl, Rect2(-15, -22, 9, 12), UP, Color(0.55, 0.6, 0.66))  # records
	Arch.paint_room(lvl, Rect2(-6, -22, 3, 8), UP, Color(0.36, 0.39, 0.45))  # security room
	Arch.paint_room(lvl, Rect2(3, -22, 12, 8), UP, Color(0.25, 0.38, 0.30), p.wood, 1.0)  # manager's office


## The roof: the lantern (a glazed drum and a dome, solid, over a hole that
## lights the hall), parapet copings, chimneys and AC units for cover, all
## south of the roof's way in (it runs at z -12.5 and north).
static func _roof(lvl: BankLevel, p: Dictionary) -> void:
	var c := LANTERN_AT
	var parts := {}
	var glass := Arch.part(lvl, parts, Arch.mat(Color(0.55, 0.68, 0.74), 0.08, 0.3, 0.12))
	var frame := Arch.part(lvl, parts, Arch.mat(p.frame, 0.4, 0.6))
	var sides := 16
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var b0 := c + d0 * LANTERN_R
		var b1 := c + d1 * LANTERN_R
		var up := Vector3(0, DRUM_H, 0)
		glass.quad(b0, b1, b1 + up, b0 + up, d0 + d1)
		glass.quad(b0, b1, b1 + up, b0 + up, -(d0 + d1))
		frame.box(b0 + up / 2.0, Vector3(0.1, DRUM_H, 0.1), Basis(Vector3.UP, a0))
	frame.cylinder(c + Vector3(0, DRUM_H, 0), LANTERN_R + 0.15, LANTERN_R + 0.15, 0.12, sides, true, true)
	frame.cylinder(c, LANTERN_R + 0.1, LANTERN_R + 0.1, 0.15, sides, false, false)
	var top := c + Vector3(0, DRUM_H + 0.12, 0)
	Arch.part(lvl, parts, Arch.mat(p.roof, 0.45, 0.35)).dome(top, LANTERN_R, 1.7, 16, 6)
	Arch.part(lvl, parts, Arch.mat(p.cream, 0.6, 0.0, 0.35)).dome(top - Vector3(0, 0.02, 0), LANTERN_R - 0.06, 1.62, 16, 6, true)
	frame.cylinder(top + Vector3(0, 1.66, 0), 0.25, 0.06, 0.6, 8)  # the finial
	# No shadow: the sun comes in through the lantern and lights the hall floor.
	Arch.emit(lvl, "Lantern", parts, false)  # i18n-ignore (node names)
	var pts := PackedVector3Array()
	for i in sides:
		var a := TAU * i / sides
		for y in [0.0, DRUM_H + 0.12]:
			pts.append(Vector3(cos(a) * (LANTERN_R + 0.15), y, sin(a) * (LANTERN_R + 0.15)))
		pts.append(Vector3(cos(a) * LANTERN_R * 0.6, DRUM_H + 0.12 + 1.3, sin(a) * LANTERN_R * 0.6))
	pts.append(Vector3(0, DRUM_H + 0.12 + 1.7, 0))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	Arch._solid(lvl, "Lantern", Transform3D(Basis(), lvl._m(c)), shape)  # i18n-ignore (node names)
	# Copings on the parapets (visual, on top).
	for seg in [[Vector3(-15, 0, 0), Vector3(15, 0, 0)], [Vector3(-15, 0, -22), Vector3(15, 0, -22)],
			[Vector3(-15, 0, -22), Vector3(-15, 0, 0)], [Vector3(15, 0, -18), Vector3(15, 0, 0)]]:
		Arch.band(lvl, seg[0], seg[1], Vector3.BACK if absf(seg[0].x - seg[1].x) > 1.0 else Vector3.RIGHT,
			TOP + Level.EDGE_H, TOP + Level.EDGE_H + 0.08, 0.36, p.trim, -0.18, true)
	Arch.chimney(lvl, Vector3(-12, TOP, -3), Vector2(0.9, 0.9), 1.6, Color(0.5, 0.3, 0.24))
	Arch.chimney(lvl, Vector3(12, TOP, -8.5), Vector2(1.1, 0.8), 1.4, Color(0.5, 0.3, 0.24))
	Arch.ac_unit(lvl, Vector3(-8, TOP, -7.5), Vector3.BACK)
	Arch.ac_unit(lvl, Vector3(10.5, TOP, -2.5), Vector3.LEFT)


## The cafe next door: an awning and name board over its door, shop windows and
## two tables out front (off the ways in).
static func _cafe(lvl: BankLevel) -> void:
	Storefront.add_entrance(lvl, Vector3(-21, 0, 0), Vector3.BACK, 1.7, "Café Crema")  # i18n-ignore (a brand name)
	for x in [-24.6, -17.6]:
		Arch.window(lvl, Vector3(x, 0, 0), Vector3.BACK, 2.4, 1.6, 0.6, false, Color(0.25, 0.14, 0.1), Color(0.2, 0.25, 0.28))
	Arch.band(lvl, Vector3(-27, 0, 0), Vector3(-15, 0, 0), Vector3.BACK, 3.48, 3.7, 0.15, Color(0.25, 0.14, 0.1))
	Arch.paint_room(lvl, Rect2(-27, -12, 12, 12), 0.0, Color(0.72, 0.45, 0.32), Color(0.85, 0.82, 0.72), 1.1)
	for t in CAFE_TABLES:
		lvl._furnish(lvl._box(lvl._nav, "PavementTable", t, Vector3(1, 0.8, 1), Color(0.5, 0.36, 0.25)), "kit_cafe_table")
