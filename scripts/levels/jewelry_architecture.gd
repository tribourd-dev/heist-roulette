class_name JewelryArchitecture
extends RefCounted
## Lumière Jewellers' architecture (#259, the Arch kit): an upscale boutique
## street. Lumière is black lacquer and gold at street level under an ivory
## upper storey (pilasters, a gold string course, a corniced parapet with
## copings, framed shop windows under striped awnings, its name over the yard);
## the tailor's next door, Fitwell & Sons, is red brick with cream quoins, a
## green shopfront, an oriel bay upstairs and a painted wall sign on the alley.
## The side street's fire escape reads as wrought iron; the roof has chimneys,
## a stair kiosk over the hatch and a water tank on the tailor's side; the rear lane
## and the side street are cobbled, with lamps. Inside: a black-and-white marble
## showroom with a gold-edged border and plinths under the cases, the gem
## workshop's bench mats, pegboards and task lamps, the manager's panelled
## office, a riveted steel strongroom, and every room its own paint.
##
## Gameplay stays as it was: every room, coordinate, way in and job is the
## shop's own (jewelry_level.gd). What's solid here (street trees and lamps,
## chimneys, the tank's legs, the hatch kiosk's posts) is placed clear of the ways
## in, the guards' routes, the spawn points, the van zone and the tool rack
## (tests/unit/test_jewelry_arch.gd checks the distances); everything else is
## visual only: thin on the walls and floors, or above 2.75 m. The one change
## for play is a little cover on the roof: the chimneys and the tank's legs.

const UP := JewelryLevel.UP
const TOP := JewelryLevel.TOP
const DOWN := JewelryLevel.DOWN

const ONYX := Color(0.07, 0.07, 0.08)
const GOLD := Color(0.83, 0.65, 0.28)
const IVORY := Color(0.86, 0.82, 0.72)
const BRICK := Color(0.52, 0.25, 0.18)
const MORTAR := Color(0.70, 0.64, 0.56)
const CREAM := Color(0.88, 0.84, 0.74)
const FITWELL := Color(0.10, 0.27, 0.19)
const IRON := Color(0.07, 0.07, 0.08)
const COBBLE_A := Color(0.36, 0.35, 0.34)
const COBBLE_B := Color(0.44, 0.42, 0.40)
const GLASS := Color(0.14, 0.18, 0.22)

## Solid pieces on the ground: [floor point, radius] (the tests keep them clear).
const STREET_TREES: Array[Vector3] = [Vector3(-19.0, 0, 2.6), Vector3(7.0, 0, 1.2)]
const STREET_LAMPS: Array[Vector3] = [Vector3(-24.0, 0, 0.6), Vector3(-12.0, 0, 0.6), Vector3(8.6, 0, 0.8)]
const LANE_LAMPS: Array[Vector3] = [Vector3(-20.5, 0, -27.55), Vector3(-10.5, 0, -27.55), Vector3(0.5, 0, -27.55),
	Vector3(10.0, 0, -27.55)]
## Solid pieces on the roof: chimneys (floor point, size) and the water tank's legs.
const CHIMNEYS: Array = [[Vector3(-8.5, TOP, -16.0), Vector2(0.9, 0.9)], [Vector3(8.6, TOP, -11.5), Vector2(1.0, 0.8)],
	[Vector3(-21.0, TOP, -16.8), Vector2(1.0, 1.0)]]
const TANK_AT := Vector3(-18.0, TOP, -9.0)
const TANK_LEG := 1.0
const LEG_R := 0.1
## The stair kiosk over the roof hatch: four thin iron posts (solid) round the
## hole, clear of the open lid, under a little pitched roof above the lid's
## swing (the lid is HOLE_HATCH.size.z long, hinged on its north edge). Open on
## every side: the hatch stays as exposed, and as reachable, as it was.
const KIOSK_POSTS: Array[Vector3] = [Vector3(-0.15, TOP, -18.3), Vector3(2.15, TOP, -18.3), Vector3(-0.15, TOP, -14.95),
	Vector3(2.15, TOP, -14.95)]
const KIOSK_R := 0.08
const KIOSK_H := 3.2


static func build(lvl: JewelryLevel) -> void:
	_lumiere(lvl)
	_tailor(lvl)
	_fire_escape(lvl)
	_roof(lvl)
	_streets(lvl)
	_showroom(lvl)
	_workshop(lvl)
	_office(lvl)
	_strongroom(lvl)
	_rooms(lvl)


# --- Walls: dressing that follows the level's own walls --------------------------------------

## The four sides of `rect` (wall centre lines) as [line point, run direction,
## run length, the normal of the faces to dress]: the room's side, or (`outside`)
## the street's.
static func _sides(rect: Rect2, base: float, outside := false) -> Array:
	var s := -1.0 if outside else 1.0
	return [
		[Vector3(rect.position.x, base, rect.position.y), Vector3.RIGHT, rect.size.x, Vector3.BACK * s],
		[Vector3(rect.position.x, base, rect.end.y), Vector3.RIGHT, rect.size.x, Vector3.FORWARD * s],
		[Vector3(rect.position.x, base, rect.position.y), Vector3.BACK, rect.size.y, Vector3.RIGHT * s],
		[Vector3(rect.end.x, base, rect.position.y), Vector3.BACK, rect.size.y, Vector3.LEFT * s],
	]


## Panels between heights y0 and y1 on the wall faces round `rect` (storey
## `base`), only where a wall really is (doorways, doors and breaches stay
## clear, like Arch.paint_room). `only` limits it to those sides (0 north,
## 1 south, 2 west, 3 east). Visual: `proud` thick.
static func _on_walls(lvl: Level, parts: Dictionary, rect: Rect2, base: float, y0: float, y1: float, color: Color,
		outside := false, proud := 0.02, roughness := 0.6, only: Array = [0, 1, 2, 3]) -> void:
	var boxes := Arch.wall_boxes(lvl, base)
	var sides := _sides(rect, base, outside)
	for k: int in only:
		var s: Array = sides[k]
		var n: Vector3 = s[3]
		for run: Array in Arch.wall_runs(boxes, s[0], s[1], s[2], base, base + Level.WALL_H):
			var face: float = run[4] if n.x + n.z > 0.0 else run[3]
			for iv: Vector2 in run[2]:
				var a := maxf(iv.x, y0)
				var b := minf(iv.y, y1)
				if b - a > 0.01:
					Arch._panel(lvl, parts, s, run, face, a, b, color, roughness, proud)


## Brick on the outside of `rect`'s walls (storey `base`): a skin with mortar
## courses every 0.3 m.
static func _brick(lvl: Level, parts: Dictionary, rect: Rect2, base: float, only: Array) -> void:
	_on_walls(lvl, parts, rect, base, base, base + Level.WALL_H, BRICK, true, 0.03, 0.95, only)
	var y := base + 0.3
	while y < base + Level.WALL_H - 0.05:
		_on_walls(lvl, parts, rect, base, y, y + 0.025, MORTAR, true, 0.04, 0.95, only)
		y += 0.3


# --- Lumière's facades ------------------------------------------------------------------------

## The shop's outside: black lacquer at street level, ivory stone above, a gold
## string course between, black pilasters with gold capitals, framed windows,
## a cornice and a parapet with copings, its name over the yard.
static func _lumiere(lvl: JewelryLevel) -> void:
	var parts := {}
	var shop := Rect2(-10, -18, 20, 14)
	var back := Rect2(-10, -23, 22, 5)
	# The skins: south (the yard) and east (the side street) of the shop; north,
	# east and west of the extension, and its short south face by the side street.
	_on_walls(lvl, parts, shop, 0.0, 0.0, Level.WALL_H, ONYX, true, 0.03, 0.3, [1, 3])
	_on_walls(lvl, parts, shop, UP, UP, UP + Level.WALL_H, IVORY, true, 0.03, 0.8, [1, 3])
	_on_walls(lvl, parts, back, 0.0, 0.0, Level.WALL_H, ONYX, true, 0.03, 0.3, [0, 2, 3])
	_on_walls(lvl, parts, back, UP, UP, UP + Level.WALL_H, IVORY, true, 0.03, 0.8, [0, 2, 3])
	_on_walls(lvl, parts, Rect2(10, -23, 2, 5), 0.0, 0.0, Level.WALL_H, ONYX, true, 0.03, 0.3, [1])
	_on_walls(lvl, parts, Rect2(10, -23, 2, 5), UP, UP, UP + Level.WALL_H, IVORY, true, 0.03, 0.8, [1])
	Arch.emit(lvl, "LumiereSkin", parts)  # i18n-ignore (node names)
	var s := Vector3.BACK
	var e := Vector3.RIGHT
	var n := Vector3.FORWARD
	var w := Vector3.LEFT
	# Gold string course over the floor slab's edge, all the way round.
	Arch.band(lvl, Vector3(-10, 0, -4), Vector3(10, 0, -4), s, 3.45, 3.75, 0.08, GOLD, Level.WALL_T / 2.0, true)
	Arch.band(lvl, Vector3(10, 0, -18), Vector3(10, 0, -4), e, 3.45, 3.75, 0.08, GOLD, Level.WALL_T / 2.0, true)
	Arch.band(lvl, Vector3(10, 0, -18), Vector3(12, 0, -18), s, 3.45, 3.75, 0.08, GOLD)
	Arch.band(lvl, Vector3(12, 0, -23), Vector3(12, 0, -18), e, 3.45, 3.75, 0.08, GOLD, Level.WALL_T / 2.0, true)
	Arch.band(lvl, Vector3(-10, 0, -23), Vector3(12, 0, -23), n, 3.45, 3.75, 0.08, GOLD, Level.WALL_T / 2.0, true)
	Arch.band(lvl, Vector3(-10, 0, -23), Vector3(-10, 0, -18), w, 3.45, 3.75, 0.08, GOLD, Level.WALL_T / 2.0, true)
	# The cornice at the roof line (not where the fire escape's top landing meets the extension).
	# (Not wrapped: extended by hand round the outside corners only, so no end
	# pokes into a room upstairs or under the landing.)
	var c := 0.6
	var f := Level.WALL_T / 2.0
	Arch.cornice(lvl, Vector3(-10, 0, -4), Vector3(10 + c, 0, -4), s, 6.9, IVORY, f, false)
	Arch.cornice(lvl, Vector3(10, 0, -18), Vector3(10, 0, -4 + c), e, 6.9, IVORY, f, false)
	Arch.cornice(lvl, Vector3(-10 - c, 0, -23), Vector3(12 + c, 0, -23), n, 6.9, IVORY, f, false)
	Arch.cornice(lvl, Vector3(12, 0, -23 - c), Vector3(12, 0, -21.2), e, 6.9, IVORY, f, false)
	Arch.cornice(lvl, Vector3(-10, 0, -23 - c), Vector3(-10, 0, -18), w, 6.9, IVORY, f, false)
	Arch.band(lvl, Vector3(-10, 0, -4), Vector3(10, 0, -4), s, 6.84, 6.92, 0.1, GOLD, Level.WALL_T / 2.0, true)
	Arch.band(lvl, Vector3(10, 0, -18), Vector3(10, 0, -4), e, 6.84, 6.92, 0.1, GOLD, Level.WALL_T / 2.0, true)
	# Pilasters: black, gold-capped, framing the bays (the yard and the side street).
	for x: float in [-9.75, -5.0, 5.0, 9.75]:
		_pilaster(lvl, Vector3(x, 0, -4), s)
	for z: float in [-17.75, -12.25, -7.75, -4.25]:
		_pilaster(lvl, Vector3(10, 0, z), e)
	# Framed shop windows: gold frames, dark glass, black sills; awnings over them.
	for x: float in [-6.9, 6.9]:
		Arch.window(lvl, Vector3(x, 0, -4), s, 2.2, 1.7, 0.7, false, GOLD, GLASS, ONYX)
		Arch.awning(lvl, Vector3(x, 0, -4), s, 2.8, 3.4, 0.9, ONYX, CREAM, 7)
	Arch.window(lvl, Vector3(10, 0, -5.6), e, 1.4, 1.7, 0.7, false, GOLD, GLASS, ONYX)
	Arch.awning(lvl, Vector3(10, 0, -14.5), e, 3.0, 3.4, 0.9, ONYX, CREAM, 7)
	# Upstairs: arched windows with gold keystones (the one by the fire escape's landing included).
	for x: float in [-7.5, -3.5, 3.5, 7.5]:
		Arch.window(lvl, Vector3(x, 0, -4), s, 1.3, 1.5, UP + 0.9, true, GOLD, GLASS, GOLD)
	for z: float in [-15.5, -10.5, -6.0]:
		Arch.window(lvl, Vector3(10, 0, z), e, 1.3, 1.5, UP + 0.9, true, GOLD, GLASS, GOLD)
	for x: float in [-4.0, 3.0, 8.0]:
		Arch.window(lvl, Vector3(x, 0, -23), n, 1.2, 1.4, UP + 1.0, false, ONYX, GLASS, IVORY)
	# The name over the yard (the shop's face to the street), a black threshold
	# at the front door, wall lanterns, the air conditioning out the back.
	Arch.sign_board(lvl, Vector3(0, 0, -4), s, 5.2, 3.12, "Lumière Jewellers", ONYX, GOLD)  # i18n-ignore (the Label3D translates it; extracted via display_name())
	Arch.pavement(lvl, Rect2(10.15, -11.1, 0.7, 2.2), 0.0, 0.05, ONYX)
	for at: Array in [[Vector3(10, 0, -16.6), e], [Vector3(10, 0, -6.75), e], [Vector3(-3.6, 0, -4), s],
			[Vector3(3.6, 0, -4), s], [Vector3(-2.0, 0, -23), n], [Vector3(6.0, 0, -23), n]]:
		_wall_lantern(lvl, at[0], at[1])
	Arch.ac_unit(lvl, Vector3(-5.5, 2.9, -23.45), n, false)
	_yard_fence(lvl)


## The yard's board fence painted to match the shop: black boards (2 cm on its
## faces), gold battens, a cap. Never across the gate (x -1..1).
static func _yard_fence(lvl: JewelryLevel) -> void:
	var t := 0.075  # the fence's half thickness
	var parts := {}
	var gold := Arch.part(lvl, parts, Arch.mat(GOLD, 0.35, 0.6))
	for seg: Array in [[Vector3(-10, 0, 0), Vector3(-1, 0, 0), Vector3.BACK], [Vector3(1, 0, 0), Vector3(10, 0, 0), Vector3.BACK],
			[Vector3(-10, 0, -4), Vector3(-10, 0, 0), Vector3.RIGHT], [Vector3(10, 0, -4), Vector3(10, 0, 0), Vector3.RIGHT]]:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var o: Vector3 = seg[2]
		for side: Vector3 in [o, -o]:
			Arch.band(lvl, a, b, side, 0.0, 2.5, 0.02, ONYX, t)
			var length := a.distance_to(b)
			var dir := (b - a) / length
			var i := 1
			while i < length:
				gold.box(a + dir * i + side * (t + 0.03) + Vector3(0, 1.25, 0), Vector3(0.05, 2.2, 0.05))
				i += 1
		Arch.band(lvl, a, b, o, 2.5, 2.56, 0.25, GOLD, -0.125, true)
	Arch.emit(lvl, "FenceBattens", parts)  # i18n-ignore (node names)


## A black pilaster on a wall's face with a gold base and capital (at
## walking height nothing stands out more than 0.12 m).
static func _pilaster(lvl: Level, at: Vector3, out: Vector3) -> void:
	Arch.pilaster(lvl, at, out, 0.45, 3.4, 0.06, ONYX)
	var parts := {}
	var o := out.normalized()
	var f := at + o * (Level.WALL_T / 2.0)
	var size := o.abs() * 0.1 + Vector3(0, 0.25, 0) + o.cross(Vector3.UP).abs() * 0.55
	var gold := Arch.part(lvl, parts, Arch.mat(GOLD, 0.35, 0.6))
	gold.box(f + o * 0.05 + Vector3(0, 0.125, 0), size)
	gold.box(f + o * 0.09 + Vector3(0, 3.25, 0), size + o.abs() * 0.08 + Vector3(0, 0.05, 0) + o.cross(Vector3.UP).abs() * 0.12)
	Arch.emit(lvl, "PilasterGold", parts)  # i18n-ignore (node names)


## A lantern on a bracket high on a wall (visual: above 2.75 m).
static func _wall_lantern(lvl: Level, at: Vector3, out: Vector3) -> void:
	var parts := {}
	var o := Vector3(out.x, 0, out.z).normalized()
	var f := at + o * (Level.WALL_T / 2.0)
	var iron := Arch.part(lvl, parts, Arch.mat(IRON, 0.5, 0.6))
	iron.box(f + o * 0.2 + Vector3(0, 3.3, 0), Vector3(0.05, 0.05, 0.05) + o.abs() * 0.35)
	iron.box(f + o * 0.03 + Vector3(0, 3.15, 0), Vector3(0.12, 0.4, 0.12))
	iron.cylinder(f + o * 0.36 + Vector3(0, 3.18, 0), 0.13, 0.13, 0.04, 6)
	iron.cylinder(f + o * 0.36 + Vector3(0, 3.42, 0), 0.15, 0.02, 0.14, 6)
	Arch.part(lvl, parts, Arch.mat(Color(1.0, 0.86, 0.55), 0.4, 0.0, 1.2)).cylinder(f + o * 0.36 + Vector3(0, 3.22, 0), 0.1, 0.12, 0.2, 6)
	Arch.emit(lvl, "WallLantern", parts, false)  # i18n-ignore (node names)


# --- Fitwell & Sons ---------------------------------------------------------------------------

## The tailor's: red brick with cream quoins and string course, a green
## shopfront fascia, an oriel bay over the shop, a painted sign on the alley.
static func _tailor(lvl: JewelryLevel) -> void:
	var parts := {}
	var r := Rect2(-22, -18, 12, 14)
	for base: float in [0.0, UP]:
		_brick(lvl, parts, r, base, [0, 1, 2])
	Arch.emit(lvl, "TailorBrick", parts)  # i18n-ignore (node names)
	var s := Vector3.BACK
	var w := Vector3.LEFT
	var n := Vector3.FORWARD
	Arch.band(lvl, Vector3(-22, 0, -4), Vector3(-10, 0, -4), s, 3.45, 3.75, 0.07, CREAM, Level.WALL_T / 2.0, true)
	Arch.band(lvl, Vector3(-22, 0, -18), Vector3(-22, 0, -4), w, 3.45, 3.75, 0.07, CREAM, Level.WALL_T / 2.0, true)
	Arch.band(lvl, Vector3(-22, 0, -18), Vector3(-10, 0, -18), n, 3.45, 3.75, 0.07, CREAM, Level.WALL_T / 2.0, true)
	# A dentil course under the parapet, in cream.
	for seg: Array in [[Vector3(-22, 0, -4), Vector3(-10, 0, -4), s], [Vector3(-22, 0, -18), Vector3(-22, 0, -4), w],
			[Vector3(-22, 0, -18), Vector3(-10, 0, -18), n]]:
		Arch.band(lvl, seg[0], seg[1], seg[2], 6.95, 7.4, 0.14, CREAM, Level.WALL_T / 2.0, true)
	var dentils := {}
	var cream := Arch.part(lvl, dentils, Arch.mat(CREAM, 0.8))
	for x in range(0, 24):
		cream.box(Vector3(-21.75 + x * 0.5, 6.82, -3.75), Vector3(0.22, 0.14, 0.2))
	Arch.emit(lvl, "Dentils", dentils)  # i18n-ignore (node names)
	# Quoins at the west corners: alternating long and short blocks on both faces.
	var quoins := {}
	var q := Arch.part(lvl, quoins, Arch.mat(CREAM, 0.8))
	var y := 0.0
	var k := 0
	while y < 7.0:
		var long := 0.55 if k % 2 == 0 else 0.3
		var short := 0.3 if k % 2 == 0 else 0.55
		var cy := y + 0.15
		q.box(Vector3(-22.0 + long / 2.0 - 0.15, cy, -3.81), Vector3(long, 0.28, 0.08))
		q.box(Vector3(-22.19, cy, -4.0 - short / 2.0 + 0.15), Vector3(0.08, 0.28, short))
		q.box(Vector3(-22.0 + short / 2.0 - 0.15, cy, -18.19), Vector3(short, 0.28, 0.08))
		q.box(Vector3(-22.19, cy, -18.0 + long / 2.0 - 0.15), Vector3(0.08, 0.28, long))
		y += 0.32
		k += 1
	Arch.emit(lvl, "Quoins", quoins)  # i18n-ignore (node names)
	# The green shopfront: a fascia over the shop (and a lintel over its door,
	# above head height), pilasters, the shop windows with mannequins behind.
	Arch.band(lvl, Vector3(-22, 0, -4), Vector3(-10, 0, -4), s, 2.85, 3.42, 0.045, FITWELL, Level.WALL_T / 2.0)
	for x: float in [-21.75, -17.25, -14.75, -10.3]:
		Arch.pilaster(lvl, Vector3(x, 0, -4), s, 0.35, 2.85, 0.06, FITWELL)
	Arch.window(lvl, Vector3(-19.6, 0, -4), s, 2.6, 1.8, 0.6, false, FITWELL, GLASS, CREAM)
	Arch.window(lvl, Vector3(-12.5, 0, -4), s, 2.6, 1.8, 0.6, false, FITWELL, GLASS, CREAM)
	_oriel(lvl, -19.5, 3.4)
	Arch.window(lvl, Vector3(-13.0, 0, -4), s, 1.3, 1.6, UP + 0.9, false, Color(0.92, 0.9, 0.86), GLASS, CREAM)
	for z: float in [-7.0, -15.0]:
		Arch.window(lvl, Vector3(-22, 0, z), w, 1.2, 1.6, UP + 0.9, false, Color(0.92, 0.9, 0.86), GLASS, CREAM)
	for x: float in [-19.0, -13.0]:
		Arch.window(lvl, Vector3(x, 0, -18), n, 1.2, 1.5, UP + 1.0, false, Color(0.92, 0.9, 0.86), GLASS, CREAM)
	# The painted sign on the alley wall, faded into the brick.
	Arch.sign_board(lvl, Vector3(-22, 0, -11), w, 7.0, 5.9, "Fitwell & Sons, Tailors", Color(0.42, 0.22, 0.16), Color(0.93, 0.88, 0.74))  # i18n-ignore (the tailor's name, already a key: jewelry_level.gd)
	# A drainpipe down the corner by the yard (above the reach of a jumping head
	# at the bottom it's flush with the wall: 4 cm).
	var pipe := {}
	Arch.part(lvl, pipe, Arch.mat(IRON, 0.5, 0.4)).box(Vector3(-22.2, 3.6, -17.6), Vector3(0.06, 7.2, 0.06))
	Arch.emit(lvl, "Drainpipe", pipe)  # i18n-ignore (node names)


## A canted oriel bay on the tailor's south wall, centred at `x`, `width` wide
## at the wall: corbelled out over the shop (all of it above 3 m: visual).
static func _oriel(lvl: Level, x: float, width: float) -> void:
	var parts := {}
	var z0 := -4.0 + Level.WALL_T / 2.0
	var d := 0.8
	var cant := 0.5
	var pts: Array[Vector3] = [Vector3(x - width / 2.0, 0, z0), Vector3(x - width / 2.0 + cant, 0, z0 + d),
		Vector3(x + width / 2.0 - cant, 0, z0 + d), Vector3(x + width / 2.0, 0, z0)]
	var green := Arch.part(lvl, parts, Arch.mat(FITWELL, 0.6))
	var cream := Arch.part(lvl, parts, Arch.mat(CREAM, 0.8))
	var glass := Arch.part(lvl, parts, Arch.mat(GLASS, 0.1, 0.3))
	var lead := Arch.part(lvl, parts, Arch.mat(Color(0.32, 0.34, 0.36), 0.6, 0.3))
	# Corbels (stepped in), the sill, the glazing, the head, the lead cap.
	_prism(cream, _inset(pts, 0.45), 3.05, 3.35)
	_prism(cream, _inset(pts, 0.2), 3.35, 3.65)
	_prism(cream, pts, 3.65, UP + 0.6)
	_prism(glass, _inset(pts, 0.04), UP + 0.6, UP + 2.4)
	_prism(green, pts, UP + 2.4, UP + 2.75)
	_prism(lead, _inset(pts, -0.08), UP + 2.75, UP + 2.85)
	_prism(lead, _inset(pts, 0.15), UP + 2.85, UP + 2.95)
	# Mullions at the corners and the middle of each face, a transom.
	for i in pts.size():
		green.box(pts[i] + Vector3(0, UP + 1.5, 0), Vector3(0.09, 1.8, 0.09))
		if i + 1 < pts.size():
			var m := (pts[i] + pts[i + 1]) / 2.0
			green.box(m + Vector3(0, UP + 1.5, 0), Vector3(0.06, 1.8, 0.06))
	_prism(green, _inset(pts, -0.02), UP + 1.85, UP + 1.92)
	Arch.emit(lvl, "Oriel", parts)  # i18n-ignore (node names)


## `pts` (a bay's outline: its ends on the wall) moved in by `by` (out if negative).
static func _inset(pts: Array[Vector3], by: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var depth := pts[1].z - pts[0].z
	var k := clampf((depth - by) / depth, 0.0, 2.0) if depth > 0.0 else 1.0
	for i in pts.size():
		var p := pts[i]
		var dz := (p.z - pts[0].z) * k
		var dx := 0.0
		if i == 0:
			dx = by
		elif i == pts.size() - 1:
			dx = -by
		elif i == 1:
			dx = by * 0.6
		else:
			dx = -by * 0.6
		out.append(Vector3(p.x + dx, 0, pts[0].z + dz))
	return out


## A prism over the outline `pts` (open on the wall side, from the last point
## back to the first) between heights y0 and y1: sides, top and bottom.
static func _prism(b: Arch.Buf, pts: Array[Vector3], y0: float, y1: float) -> void:
	var c := Vector3.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	for i in pts.size() - 1:
		var p := pts[i]
		var q := pts[i + 1]
		var nrm := Vector3(q.z - p.z, 0, -(q.x - p.x)).normalized()
		if nrm.dot((p + q) / 2.0 - c) < 0.0:
			nrm = -nrm
		b.quad(p + Vector3(0, y0, 0), q + Vector3(0, y0, 0), q + Vector3(0, y1, 0), p + Vector3(0, y1, 0), nrm)
	for i in range(1, pts.size() - 1):
		var a := pts[0]
		var p := pts[i]
		var q := pts[i + 1]
		b.tri(a + Vector3(0, y1, 0), p + Vector3(0, y1, 0), q + Vector3(0, y1, 0), Vector3.UP)
		b.tri(a + Vector3(0, y0, 0), p + Vector3(0, y0, 0), q + Vector3(0, y0, 0), Vector3.DOWN)


# --- The fire escape: wrought iron ------------------------------------------------------------

## The side street's fire escape in black iron: its flights get stringers and
## tread nosings, its landings iron railings (the level's own colliders stay;
## only their plain boxes are swapped for balusters), and brackets to the wall.
static func _fire_escape(lvl: JewelryLevel) -> void:
	for n in ["FireStairs1", "FireStairs2"]:
		var st := lvl.find_child(n, true, false)
		if st != null:
			for mi: MeshInstance3D in st.find_children("*", "MeshInstance3D", false, false):
				mi.material_override = Arch.mat(IRON, 0.55, 0.5)
	var parts := {}
	var iron := Arch.part(lvl, parts, Arch.mat(IRON, 0.55, 0.5))
	for flight: Array in [JewelryLevel.FIRE_1, JewelryLevel.FIRE_2]:
		var a: Vector3 = flight[0]
		var b: Vector3 = flight[1]
		var half := 0.8
		var dir := (b - a).normalized()
		var flat := Vector3(dir.x, 0, dir.z).normalized()
		var side := flat.cross(Vector3.UP)
		var basis := Basis.looking_at(dir, Vector3.UP)
		var length := a.distance_to(b)
		for sgn: float in [-1.0, 1.0]:
			# Stringers: 8 cm over the treads at most, deep below.
			var c := (a + b) / 2.0 + side * sgn * (half + 0.03) + basis.y * -0.12
			iron.box(c, Vector3(0.05, 0.4, length), basis)
		# Nosings: thin bars across the ramp every step.
		var steps := int(length / 0.3)
		for i in range(1, steps):
			var p := a + (b - a) * (float(i) / steps) + basis.y * 0.01
			iron.box(p, Vector3(half * 2.0, 0.02, 0.04), basis)
	# Brackets under the landings (above head height: the landing is 3.7 m up).
	# (The first landing stands off the wall: a beam and a strut tie it back, from 2.85 m up.)
	for z: float in [-11.7, -9.3]:
		iron.box(Vector3(11.0, UP - 0.13, z), Vector3(1.8, 0.08, 0.08))
		iron.box(Vector3(11.15, 3.175, z), Vector3(2.15, 0.06, 0.06), Basis(Vector3.BACK, 0.31))
	for z: float in [-20.7, -18.3]:
		iron.box(Vector3(12.97, TOP - 0.6, z), Vector3(1.85, 0.06, 0.06), Basis(Vector3.BACK, 0.45))
	Arch.emit(lvl, "FireIron", parts)  # i18n-ignore (node names)
	# The landings' railings: iron balusters on the level's own railing colliders.
	var rails := {}
	var r := Arch.part(lvl, rails, Arch.mat(IRON, 0.55, 0.5))
	for body in lvl._nav.get_children():
		if not (body is StaticBody3D and str(body.name).begins_with("Railing")):  # i18n-ignore (node names)
			continue
		var p := lvl._m((body as Node3D).position)  # unmirror
		if p.x < 11.8:
			continue
		var cs := body.get_child(0) as CollisionShape3D
		if cs == null or not cs.shape is BoxShape3D:
			continue
		var size: Vector3 = (cs.shape as BoxShape3D).size
		for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", false, false):
			mi.visible = false
		_iron_railing(r, p, size)
	Arch.emit(lvl, "FireRailing", rails)  # i18n-ignore (node names)


## Balusters, rails and finials filling a railing box `size` centred at `c`.
static func _iron_railing(r: Arch.Buf, c: Vector3, size: Vector3) -> void:
	var along_x := size.x > size.z
	var length := size.x if along_x else size.z
	var axis := Vector3.RIGHT if along_x else Vector3.BACK
	var bottom := c.y - size.y / 2.0
	var top := c.y + size.y / 2.0
	var rail := Vector3(0.05, 0.05, 0.05) + axis * (length - 0.05)
	r.box(Vector3(c.x, top - 0.03, c.z), rail)
	r.box(Vector3(c.x, bottom + 0.12, c.z), rail)
	r.box(Vector3(c.x, top - 0.3, c.z), Vector3(0.03, 0.03, 0.03) + axis * (length - 0.05))
	var n := maxi(2, int(length / 0.13))
	for i in n + 1:
		var t := -length / 2.0 + 0.03 + (length - 0.06) * i / n
		var p := Vector3(c.x, (bottom + top) / 2.0, c.z) + axis * t
		r.box(p, Vector3(0.022, size.y - 0.04, 0.022))
		if i % 4 == 0:
			r.box(Vector3(p.x, top - 0.3, p.z), Vector3(0.07, 0.07, 0.07), Basis(axis, PI / 4.0))  # a twist


# --- The roof ---------------------------------------------------------------------------------

## Copings on the parapets (ivory on Lumière, cream on the tailor's), the
## parapets' outer faces, chimneys, the hatch's kiosk and the water tank.
static func _roof(lvl: JewelryLevel) -> void:
	# [from, to, the street's side, the tailor's?]
	var segs := [
		[Vector3(-10, 0, -4), Vector3(10, 0, -4), Vector3.BACK, false],
		[Vector3(10, 0, -18), Vector3(10, 0, -4), Vector3.RIGHT, false],
		[Vector3(-10, 0, -23), Vector3(12, 0, -23), Vector3.FORWARD, false],
		[Vector3(12, 0, -23), Vector3(12, 0, -21), Vector3.RIGHT, false],
		[Vector3(-10, 0, -23), Vector3(-10, 0, -18), Vector3.LEFT, false],
		[Vector3(10, 0, -18), Vector3(11.85, 0, -18), Vector3.BACK, false],
		[Vector3(-22, 0, -4), Vector3(-10, 0, -4), Vector3.BACK, true],
		[Vector3(-22, 0, -18), Vector3(-22, 0, -4), Vector3.LEFT, true],
		[Vector3(-22, 0, -18), Vector3(-10, 0, -18), Vector3.FORWARD, true],
	]
	for seg: Array in segs:
		var tailor: bool = seg[3]
		Arch.band(lvl, seg[0], seg[1], seg[2], TOP + Level.EDGE_H, TOP + Level.EDGE_H + 0.08, 0.36, CREAM if tailor else IVORY, -0.18, true)
		# The parapet's outer face (3 cm), ivory or brick.
		Arch.band(lvl, seg[0], seg[1], seg[2], TOP, TOP + Level.EDGE_H, 0.03, BRICK if tailor else IVORY, 0.1)
	for c: Array in CHIMNEYS:
		var at: Vector3 = c[0]
		Arch.chimney(lvl, at, c[1], 1.6, BRICK if at.x < -10.0 else IVORY)
	_kiosk(lvl)
	_tank(lvl)


## The stair kiosk over the roof hatch: iron posts at its corners and a
## pitched slate roof with a gold fascia, all of it above the open lid.
static func _kiosk(lvl: JewelryLevel) -> void:
	for p in KIOSK_POSTS:
		Arch.post(lvl, p, KIOSK_R, KIOSK_H, IRON)
	var a := KIOSK_POSTS[0]
	var b := KIOSK_POSTS[3]
	var area := AABB(Vector3(a.x, TOP + KIOSK_H, a.z), Vector3(b.x - a.x, 1, b.z - a.z))
	var parts := {}
	var gold := Arch.part(lvl, parts, Arch.mat(GOLD, 0.35, 0.6))
	var c := area.get_center()
	for z: float in [area.position.z, area.end.z]:
		gold.box(Vector3(c.x, TOP + KIOSK_H - 0.08, z), Vector3(area.size.x + 0.1, 0.16, 0.06))
	for x: float in [area.position.x, area.end.x]:
		gold.box(Vector3(x, TOP + KIOSK_H - 0.08, c.z), Vector3(0.06, 0.16, area.size.z + 0.1))
	Arch.emit(lvl, "KioskFascia", parts)  # i18n-ignore (node names)
	Arch.gable_roof(lvl, area, 0.7, false, 0.25, Color(0.2, 0.21, 0.24), IVORY)


## A wooden water tank on four steel legs on the tailor's roof: the legs are
## solid, the tank, its hoops and its conical lid are overhead (visual).
static func _tank(lvl: JewelryLevel) -> void:
	var t := TANK_AT
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Arch.post(lvl, t + Vector3(sx * TANK_LEG, 0, sz * TANK_LEG), LEG_R, 3.0, IRON)
	var parts := {}
	var wood := Arch.part(lvl, parts, Arch.mat(Color(0.42, 0.3, 0.2), 0.95))
	var steel := Arch.part(lvl, parts, Arch.mat(IRON, 0.5, 0.5))
	steel.box(t + Vector3(0, 2.95, 0), Vector3(2.3, 0.1, 2.3))
	wood.cylinder(t + Vector3(0, 3.0, 0), 1.25, 1.25, 2.2, 14, false, true)
	for yy: float in [3.3, 3.9, 4.5, 5.0]:
		steel.cylinder(t + Vector3(0, yy, 0), 1.28, 1.28, 0.05, 14, false)
	wood.cylinder(t + Vector3(0, 5.2, 0), 1.35, 0.1, 0.8, 14, true)
	Arch.emit(lvl, "WaterTank", parts)  # i18n-ignore (node names)


# --- Outdoors ---------------------------------------------------------------------------------

## Cobbles on the rear lane and the side street (round the cellar hatch), flags
## in the yard, a pavement and kerb along the street front, trees and lamps.
static func _streets(lvl: JewelryLevel) -> void:
	var hatch := lvl.ground_holes()[2].grow(0.15)
	var stair := Rect2(JewelryLevel.CELLAR[0].x, JewelryLevel.CELLAR[0].z - 0.75, JewelryLevel.CELLAR[1].x - JewelryLevel.CELLAR[0].x + 0.1, 1.5)
	var holes: Array[Rect2] = [hatch, stair]
	for rect in [Rect2(-26, -28, 42, 4.85), Rect2(10.15, -18, 5.85, 18), Rect2(12.15, -23.15, 3.85, 5.15)]:
		for c in Level.cut_rects(rect, holes):
			Arch.checker(lvl, c, 0.0, 0.45, COBBLE_A, COBBLE_B, 0.95)
	Arch.checker(lvl, Rect2(-9.9, -3.85, 19.8, 3.8), 0.0, 1.0, Color(0.6, 0.58, 0.54), Color(0.55, 0.53, 0.5), 0.9)
	var st := Arch.palette("street")
	Arch.pavement(lvl, Rect2(-26, -3.85, 16, 7.45), 0.0, 0.03, st.pavement)
	Arch.pavement(lvl, Rect2(-10, 0.1, 26, 3.5), 0.0, 0.03, st.pavement)
	Arch.kerb(lvl, Vector3(-26, 0, 3.6), Vector3(-2.7, 0, 3.6), Vector3.BACK)
	Arch.kerb(lvl, Vector3(2.7, 0, 3.6), Vector3(16, 0, 3.6), Vector3.BACK)
	for t in STREET_TREES:
		Arch.tree(lvl, t, 4.4, 1.5)
	for l in STREET_LAMPS + LANE_LAMPS:
		Arch.lamp_post(lvl, l, 3.8)


# --- Inside -----------------------------------------------------------------------------------

## The showroom: black-and-white marble with a black border and a gold fillet,
## the cases on black marble plinths with gold trim, a gold picture rail.
static func _showroom(lvl: JewelryLevel) -> void:
	var p := Arch.palette("luxury")
	var floor := Rect2(-9.85, -11.85, 19.7, 7.7)
	Arch.checker(lvl, floor.grow(-0.5), 0.0, 0.7, p.marble_a, Color(0.16, 0.16, 0.18))
	Arch.border(lvl, floor, 0.0, 0.5, ONYX)
	Arch.border(lvl, floor.grow(-0.5), 0.002, 0.06, GOLD, 0.3)
	var parts := {}
	var plinth := Arch.part(lvl, parts, Arch.mat(ONYX, 0.15))
	var gold := Arch.part(lvl, parts, Arch.mat(GOLD, 0.3, 0.7))
	for c: Vector3 in JewelryLevel.CASE_SPOTS:
		plinth.box(c + Vector3(0, 0.05, 0), Vector3(1.7, 0.06, 1.1))
		gold.box(c + Vector3(0, 0.085, 0), Vector3(1.6, 0.012, 1.0))
		gold.box(c + Vector3(0, 0.335, 0), Vector3(1.43, 0.03, 0.83))  # the trim round the base's top
	Arch.emit(lvl, "Plinths", parts)  # i18n-ignore (node names)
	var rail := {}
	_on_walls(lvl, rail, Rect2(-10, -12, 20, 8), 0.0, 3.1, 3.18, GOLD, false, 0.03, 0.3)
	Arch.emit(lvl, "PictureRail", rail, false)  # i18n-ignore (node names)
	Arch.rug(lvl, Rect2(6.6, -6.9, 3.2, 1.0), 0.0, Color(0.4, 0.07, 0.12), GOLD, 0.08)  # before the counter


## The gem workshop: bench mats, pegboards over the side benches, task lamps
## hanging over them, a yellow safety square round the cutting wheel.
static func _workshop(lvl: JewelryLevel) -> void:
	var mat := Color(0.16, 0.3, 0.28)
	var trim := Color(0.1, 0.18, 0.17)
	Arch.rug(lvl, Rect2(-9.85, -11.4, 3.0, 3.8), UP, mat, trim)
	Arch.rug(lvl, Rect2(6.85, -10.9, 3.0, 3.8), UP, mat, trim)
	Arch.rug(lvl, Rect2(2.2, -5.95, 3.6, 1.75), UP, mat, trim)
	Arch.border(lvl, Rect2(1.4, -9.1, 2.2, 2.2), UP, 0.1, Color(0.85, 0.7, 0.12), 0.6)
	var parts := {}
	var board := Arch.part(lvl, parts, Arch.mat(Color(0.62, 0.5, 0.36), 0.9))
	var tools := Arch.part(lvl, parts, Arch.mat(Color(0.35, 0.37, 0.4), 0.4, 0.7))
	for side: Array in [[-10.0, 1.0, -9.5], [10.0, -1.0, -9.0]]:
		var x: float = side[0] + side[1] * (Level.WALL_T / 2.0 + 0.015)
		var zc: float = side[2]
		board.box(Vector3(x, UP + 1.65, zc), Vector3(0.03, 1.0, 2.6))
		for i in 7:
			var z := zc - 1.05 + i * 0.35
			tools.box(Vector3(x + side[1] * 0.03, UP + 1.5 + (i % 3) * 0.15, z), Vector3(0.03, 0.3 - (i % 2) * 0.1, 0.05))
	Arch.emit(lvl, "Pegboard", parts)  # i18n-ignore (node names)
	var lamps := {}
	var cord := Arch.part(lvl, lamps, Arch.mat(IRON, 0.6))
	var shade := Arch.part(lvl, lamps, Arch.mat(Color(0.14, 0.32, 0.3), 0.5, 0.3))
	var bulb := Arch.part(lvl, lamps, Arch.mat(Color(1.0, 0.92, 0.75), 0.4, 0.0, 1.5))
	for at: Vector3 in [Vector3(-8.9, UP, -10.2), Vector3(-8.9, UP, -8.8), Vector3(8.9, UP, -9.7), Vector3(8.9, UP, -8.3),
			Vector3(3.2, UP, -4.9), Vector3(4.8, UP, -4.9), Vector3(2.5, UP, -8.0)]:
		cord.box(at + Vector3(0, 3.2, 0), Vector3(0.015, 0.6, 0.015))
		shade.cylinder(at + Vector3(0, 2.8, 0), 0.24, 0.07, 0.2, 8, true, false)
		bulb.cylinder(at + Vector3(0, 2.78, 0), 0.1, 0.1, 0.03, 8, false, true)
	Arch.emit(lvl, "TaskLamps", lamps, false)  # i18n-ignore (node names)


## The manager's office: wood panelling to 2.3 m with stiles every 0.8 m and a
## moulded top rail, a velvet rug under his desk.
static func _office(lvl: JewelryLevel) -> void:
	var wood := Color(0.3, 0.17, 0.1)
	var r := Rect2(0, -18, 10, 6)
	var parts := {}
	_on_walls(lvl, parts, r, UP, UP + 2.22, UP + 2.36, wood.darkened(0.3), false, 0.04, 0.5)
	_on_walls(lvl, parts, r, UP, UP + 0.05, UP + 0.2, wood.darkened(0.35), false, 0.03, 0.5)
	# Stiles: short panels on the faces, every 0.8 m along each wall.
	var boxes := Arch.wall_boxes(lvl, UP)
	var stile := Arch.part(lvl, parts, Arch.mat(wood.darkened(0.2), 0.5))
	for s: Array in _sides(r, UP):
		var n: Vector3 = s[3]
		var dir: Vector3 = s[1]
		for run: Array in Arch.wall_runs(boxes, s[0], s[1], s[2], UP, UP + Level.WALL_H):
			var face: float = run[4] if n.x + n.z > 0.0 else run[3]
			var t: float = run[0] + 0.1
			while t < run[1] - 0.05:
				var p: Vector3 = s[0] + dir * t
				if absf(n.z) > 0.5:
					p.z = face + n.z * 0.02
				else:
					p.x = face + n.x * 0.02
				stile.box(Vector3(p.x, UP + 1.2, p.z), Vector3(0.06, 2.1, 0.06) * (dir.abs() + Vector3.UP) + n.abs() * 0.035)
				t += 0.8
	Arch.emit(lvl, "Panelling", parts, false)  # i18n-ignore (node names)
	Arch.rug(lvl, Rect2(4.6, -17.6, 3.8, 3.4), UP, Color(0.34, 0.08, 0.16), GOLD)


## The strongroom: steel plate walls, riveted at every seam, and a steel
## chequer-plate floor.
static func _strongroom(lvl: JewelryLevel) -> void:
	var b := DOWN
	var r := Rect2(3, -23.5, 9, 9.5)
	Arch.checker(lvl, r.grow(-0.15), b, 0.5, Color(0.3, 0.32, 0.34), Color(0.36, 0.38, 0.4), 0.5)
	var parts := {}
	_on_walls(lvl, parts, r, b, b, b + Level.WALL_H, Color(0.4, 0.43, 0.46), false, 0.015, 0.45)
	Arch.emit(lvl, "SteelPlate", parts, false)  # i18n-ignore (node names)
	var rivets := {}
	var rv := Arch.part(lvl, rivets, Arch.mat(Color(0.5, 0.52, 0.55), 0.35, 0.8))
	var seam := Arch.part(lvl, rivets, Arch.mat(Color(0.3, 0.32, 0.35), 0.4, 0.7))
	var boxes := Arch.wall_boxes(lvl, b)
	for s: Array in _sides(r, b):
		var n: Vector3 = s[3]
		var dir: Vector3 = s[1]
		for run: Array in Arch.wall_runs(boxes, s[0], s[1], s[2], b, b + Level.WALL_H):
			var face: float = run[4] if n.x + n.z > 0.0 else run[3]
			for iv: Vector2 in run[2]:
				var on := func(t: float, y: float) -> Vector3:
					var p: Vector3 = s[0] + dir * t
					if absf(n.z) > 0.5:
						p.z = face + n.z * 0.025
					else:
						p.x = face + n.x * 0.025
					return Vector3(p.x, y, p.z)
				# Horizontal seams with a rivet row each.
				for y: float in [b + 0.15, b + 1.75, b + 3.3]:
					if y < iv.x or y > iv.y:
						continue
					seam.box(on.call((run[0] + run[1]) / 2.0, y), (dir * (run[1] - run[0] - 0.04)) + Vector3(0, 0.05, 0) + n.abs() * 0.012)
					var t: float = run[0] + 0.12
					while t < run[1] - 0.08:
						rv.box(on.call(t, y + 0.07), Vector3(0.035, 0.035, 0.035))
						t += 0.25
				# Vertical seams every 1.5 m, riveted.
				var u: float = run[0] + 1.5
				while u < run[1] - 0.3:
					seam.box(on.call(u, (iv.x + iv.y) / 2.0), dir.abs() * 0.05 + Vector3(0, iv.y - iv.x - 0.04, 0) + n.abs() * 0.012)
					var y2 := iv.x + 0.3
					while y2 < iv.y - 0.2:
						rv.box(on.call(u + 0.07, y2), Vector3(0.035, 0.035, 0.035))
						y2 += 0.3
					u += 1.5
	Arch.emit(lvl, "Rivets", rivets, false)  # i18n-ignore (node names)


## Colour zones: each room its own paint (Arch.paint_room keeps doorways,
## doors and breaches clear).
static func _rooms(lvl: JewelryLevel) -> void:
	var wood := Color(0.3, 0.17, 0.1)
	# Ground floor.
	Arch.paint_room(lvl, Rect2(-10, -12, 20, 8), 0.0, Color(0.9, 0.85, 0.74), ONYX, 1.0)  # the showroom
	Arch.paint_room(lvl, Rect2(-10, -18, 10, 6), 0.0, Color(0.66, 0.68, 0.7), Color(0.45, 0.47, 0.5), 1.0)  # stock room
	Arch.paint_room(lvl, Rect2(0, -18, 10, 6), 0.0, Color(0.62, 0.68, 0.6), wood, 1.0)  # back office
	Arch.paint_room(lvl, Rect2(-10, -23, 10, 5), 0.0, Color(0.72, 0.68, 0.6), Color(0.45, 0.42, 0.38), 1.0)  # back hall
	Arch.paint_room(lvl, Rect2(0, -23, 12, 5), 0.0, Color(0.28, 0.38, 0.32), wood, 1.0)  # private stairwell
	# Upstairs.
	Arch.paint_room(lvl, Rect2(-10, -12, 20, 8), UP, Color(0.84, 0.88, 0.84), Color(0.4, 0.48, 0.46), 1.2)  # workshop
	Arch.paint_room(lvl, Rect2(-10, -18, 10, 6), UP, Color(0.7, 0.7, 0.72), Color(0.48, 0.48, 0.5), 1.0)  # stock landing
	Arch.paint_room(lvl, Rect2(-10, -23, 10, 5), UP, Color(0.7, 0.7, 0.72), Color(0.48, 0.48, 0.5), 1.0)  # back stairs' head
	Arch.paint_room(lvl, Rect2(0, -18, 10, 6), UP, Color(0.22, 0.33, 0.27), wood, 2.3)  # the manager's office: panelled
	Arch.paint_room(lvl, Rect2(0, -23, 12, 5), UP, Color(0.22, 0.33, 0.27), wood, 1.0)  # his private stairs
	# The basement.
	Arch.paint_room(lvl, Rect2(-10, -23.5, 13, 9.5), DOWN, Color(0.74, 0.7, 0.62), Color(0.42, 0.38, 0.32), 1.0)  # cellar hall
	Arch.paint_room(lvl, Rect2(-10, -28, 22, 4.5), DOWN, Color(0.74, 0.7, 0.62), Color(0.42, 0.38, 0.32), 1.0)  # the passage
	# The tailor's.
	Arch.paint_room(lvl, Rect2(-22, -12, 12, 8), 0.0, Color(0.24, 0.36, 0.28), Color(0.32, 0.18, 0.1), 1.0)  # his shop
	Arch.paint_room(lvl, Rect2(-22, -18, 12, 6), 0.0, Color(0.8, 0.74, 0.62), Color(0.5, 0.42, 0.32), 1.0)  # back room
	Arch.paint_room(lvl, Rect2(-22, -18, 12, 14), UP, Color(0.74, 0.58, 0.52), Color(0.88, 0.84, 0.74), 1.0)  # the flat
	Arch.checker(lvl, Rect2(-21.85, -11.85, 11.7, 7.7), 0.0, 0.5, Color(0.42, 0.28, 0.17), Color(0.5, 0.35, 0.22), 0.6)  # parquet
	Arch.rug(lvl, Rect2(-18.5, -9.5, 3.4, 2.4), 0.0, Color(0.5, 0.12, 0.14), CREAM)
