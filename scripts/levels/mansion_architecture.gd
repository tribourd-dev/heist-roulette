class_name MansionArchitecture
extends RefCounted
## Hillside Mansion's architecture (#259, the Arch kit's mansion pass): a grand
## hillside villa. A slate mansard with dormers and chimney stacks round the sun
## deck, a stuccoed facade with pilasters, arched windows, arched French doors
## onto the garden and a cornice, a columned portico on the fountain drive
## carrying a balustraded balcony, stone
## balustrades along every terrace, deck and balcony edge, and a colonnade
## under the garden balcony. Inside: a parquet ballroom with columns, a coffered
## ceiling over the atrium, a tiered chandelier and the grand stair's
## balustrade; marble foyer and gallery, each room its own paint, and the wine
## cellar's brick and brick arches. Outside: the garage and pool house in the
## same stucco and stone, a pergola over the pool's loungers, topiary, lamp
## posts, flower planters, gravel walks and a roofed gazebo.
##
## Gameplay stays as it was: every room, way in and job is the mansion's own
## (mansion_level.gd). What's solid here is placed clear of the ways in, the
## guards' and guests' routes, the spawn points, the van zone and the tool rack
## (tests/unit/test_mansion_arch.gd checks the distances); everything else is
## visual: thin at walking height, or above 2.75 m. Solid pieces under 1 m are
## at most 0.5 m (the planters), so none hides a crouched player.

const YB := MansionLevel.YB
const Y1 := MansionLevel.Y1
const Y2 := MansionLevel.Y2
const Y3 := MansionLevel.Y3
const WT := Level.WALL_T / 2.0

const STUCCO := Color(0.90, 0.84, 0.72)
const STONE := Color(0.80, 0.76, 0.67)
const STONE_DARK := Color(0.55, 0.52, 0.46)
const TRIM := Color(0.95, 0.93, 0.87)
const SLATE := Color(0.24, 0.27, 0.32)
const FRAME := Color(0.16, 0.2, 0.18)
const PANE := Color(0.17, 0.24, 0.3)
const GOLD := Color(0.83, 0.66, 0.3)
const BRICK := Color(0.55, 0.27, 0.19)
const HEDGE := Color(0.15, 0.32, 0.15)

## The house's footprint (wall centre lines), main floor and upper floor.
const HOUSE := Rect2(-24, -56, 38, 30)
## The mansard round the upper floor (south, west and north; the east side is
## the garden balcony): its foot sticks out SKIRT_OUT past the wall's face at
## SKIRT_Y, its top meets the wall's face at the sun deck.
const SKIRT_Y := Y2 + 0.3
const SKIRT_OUT := 1.1

## Solid pieces [floor point, collider radius] (unmirrored); the tests keep them
## clear of every way in, the NPCs' routes, the spawns, the van and the rack.
## The portico on the fountain drive's terrace (flanking the front doors).
const PORTICO_COLUMNS: Array[Vector3] = [Vector3(-4.1, Y1, -22.75), Vector3(-1.9, Y1, -22.75),
	Vector3(1.9, Y1, -22.75), Vector3(4.1, Y1, -22.75)]
const PORTICO_R := 0.28
## The colonnade under the garden balcony.
const BALCONY_COLUMNS: Array[Vector3] = [Vector3(17.55, Y1, -26.6), Vector3(17.55, Y1, -33.5),
	Vector3(17.55, Y1, -47.5), Vector3(17.55, Y1, -55.4)]
const BALCONY_R := 0.24
## The ballroom: two free columns by the mezzanine's south corners (clear of the
## bar and buffet on both party layouts), and
## columns engaged in the east and west walls (half sunk in them).
const BALLROOM_COLUMNS: Array[Vector3] = [Vector3(-0.4, Y1, -35.6), Vector3(12.4, Y1, -35.6)]
const ENGAGED_COLUMNS: Array[Vector3] = [Vector3(13.85, Y1, -36.5), Vector3(13.85, Y1, -41.5), Vector3(13.85, Y1, -46.5),
	Vector3(-1.85, Y1, -36.5), Vector3(-1.85, Y1, -44.0)]
const COLUMN_R := 0.26
## The grand stair (mansion_level.gd: (6, Y1, -38) up to (6, Y2, -46), 2.4 m
## wide): its balustrades run up both sides from STAIR_RAIL_FROM (z), solid.
const STAIR_RAIL_FROM := -39.0
const STAIR_RAIL_X: Array[float] = [4.74, 7.26]
## Topiary in pots (solid, as tall as a hedge).
const TOPIARY: Array[Vector3] = [Vector3(-3.6, 0, -11.8), Vector3(3.6, 0, -11.8),
	Vector3(27.0, Y1, -58.0), Vector3(29.2, Y1, -51.2), Vector3(29.2, Y1, -56.8)]
const TOPIARY_R := 0.45
## Lamp posts on the drive and in the garden.
const LAMPS: Array[Vector3] = [Vector3(-5.6, 0, -9.5), Vector3(5.6, 0, -9.5),
	Vector3(18.8, Y1, -37.0), Vector3(28.5, Y1, -24.5), Vector3(30.0, Y1, -62.5)]
## Flower planters along the main terrace's balustrade: 0.45 m (low: no cover).
const PLANTERS: Array[Vector3] = [Vector3(-20, Y1, -22.75), Vector3(-9, Y1, -22.75), Vector3(9, Y1, -22.75), Vector3(20, Y1, -22.75)]
const PLANTER_SIZE := Vector3(1.0, 0.45, 0.6)
## The pergola's posts over the pool's loungers.
const PERGOLA_POSTS: Array[Vector3] = [Vector3(-37.4, 0, -15.1), Vector3(-34.5, 0, -15.1), Vector3(-31.0, 0, -15.1),
	Vector3(-37.4, 0, -17.9), Vector3(-34.5, 0, -17.9), Vector3(-31.0, 0, -17.9)]
const PERGOLA_R := 0.1
## Chimney stacks on the sun deck (cover up there).
const CHIMNEYS: Array[Vector3] = [Vector3(-22.9, Y3, -31.0), Vector3(-22.9, Y3, -50.5), Vector3(-14.0, Y3, -55.0),
	Vector3(-8.0, Y3, -26.9), Vector3(4.5, Y3, -55.0)]
const CHIMNEY_SIZE := Vector2(1.3, 0.8)


static func build(lvl: MansionLevel) -> void:
	_facades(lvl)
	_mansard(lvl)
	_portico(lvl)
	_balustrades(lvl)
	_garden_side(lvl)
	_underhill(lvl)
	_ballroom(lvl)
	_rooms(lvl)
	_cellar(lvl)
	_grounds(lvl)
	_garden(lvl)
	_pool(lvl)


## Every solid piece as [floor point, collider radius] (unmirrored), for tests.
static func solids() -> Array:
	var out := []
	for c in PORTICO_COLUMNS:
		out.append([c, PORTICO_R * 1.2])
	for c in BALCONY_COLUMNS:
		out.append([c, BALCONY_R * 1.2])
	for c in BALLROOM_COLUMNS + ENGAGED_COLUMNS:
		out.append([c, COLUMN_R * 1.2])
	for t in TOPIARY:
		out.append([t, TOPIARY_R])
	for l in LAMPS:
		out.append([l, 0.16])
	for p in PLANTERS:
		out.append([p, Vector2(PLANTER_SIZE.x, PLANTER_SIZE.z).length() / 2.0])
	for p in PERGOLA_POSTS:
		out.append([p, 0.1])
	for c in CHIMNEYS:
		out.append([c, CHIMNEY_SIZE.length() / 2.0])
	return out


# --- The house --------------------------------------------------------------------

## The main floor's outside: stucco over a stone plinth, pilasters, arched
## windows, arches over every doorway (the garden's French doors among them),
## a cornice at the upper floor; the garden side's upper floor too (the
## balcony's wall).
static func _facades(lvl: MansionLevel) -> void:
	var plinth := 0.6
	Arch.paint_room(lvl, Rect2(-24, -26, 38, 1), Y1, STUCCO, STONE_DARK, plinth)  # south
	Arch.paint_room(lvl, Rect2(-25, -56, 1, 30), Y1, STUCCO, STONE_DARK, plinth)  # west
	Arch.paint_room(lvl, Rect2(-24, -57, 38, 1), Y1, STUCCO, STONE_DARK, plinth)  # north
	Arch.paint_room(lvl, Rect2(14, -56, 1, 30), Y1, STUCCO, STONE_DARK, plinth)  # east, under the balcony
	Arch.paint_room(lvl, Rect2(14, -56, 1, 30), Y2, STUCCO, STONE, 0.3)  # east, on the balcony
	var s := Vector3.BACK
	var n := Vector3.FORWARD
	var w := Vector3.LEFT
	var e := Vector3.RIGHT
	# The south front: tall arched windows in bays between pilasters.
	for x in [-20.0, -15.0, -10.0, -5.8, 5.8, 10.0]:
		Arch.window(lvl, Vector3(x, Y1, -26), s, 1.2, 1.6, 0.9, true, FRAME, PANE, TRIM)
	for x in [-23.55, -17.5, -12.5, -7.5, -1.9, 1.9, 7.75, 13.55]:
		Arch.pilaster(lvl, Vector3(x, Y1, -26), s, 0.55, Level.WALL_H, 0.1, STONE)
	Arch.door_arch(lvl, Vector3(0, Y1, -26), Vector3.RIGHT, 2.7, 2.9, 3.35, Level.WALL_H, Level.WALL_T + 0.04, STUCCO, TRIM)
	# The service yard (west) and the back lawn (north): arched windows.
	for z in [-28.2, -35.5, -44.5, -54.0]:
		Arch.window(lvl, Vector3(-24, Y1, z), w, 1.1, 1.5, 1.0, true, FRAME, PANE, TRIM)
	for z in [-31.0, -50.0]:
		Arch.door_arch(lvl, Vector3(-24, Y1, z), Vector3.BACK, 1.7, 2.9, 3.3, Level.WALL_H, Level.WALL_T + 0.04, STUCCO, TRIM)
	for x in [-20.0, -15.0, -11.0, -4.0, 1.0, 10.5]:
		Arch.window(lvl, Vector3(x, Y1, -56), n, 1.1, 1.5, 1.0, true, FRAME, PANE, TRIM)
	Arch.door_arch(lvl, Vector3(6, Y1, -56), Vector3.RIGHT, 1.7, 2.9, 3.3, Level.WALL_H, Level.WALL_T + 0.04, STUCCO, TRIM)
	# The garden side: arches over the ballroom's and gallery's French doors,
	# windows in the security room; upstairs the balcony doors and windows.
	for z in [-52.0, -44.0, -39.0]:
		Arch.door_arch(lvl, Vector3(14, Y1, z), Vector3.BACK, 1.7, 2.9, 3.3, Level.WALL_H, Level.WALL_T + 0.04, STUCCO, TRIM)
	for z in [-28.5, -32.0]:
		Arch.window(lvl, Vector3(14, Y1, z), e, 1.1, 1.5, 1.0, true, FRAME, PANE, TRIM)
	for z in [-52.0, -41.0, -30.0]:
		Arch.door_arch(lvl, Vector3(14, Y2, z), Vector3.BACK, 1.7, 2.9, 3.3, Level.WALL_H, Level.WALL_T + 0.04, STUCCO, TRIM)
	for z in [-35.5, -46.5]:
		Arch.window(lvl, Vector3(14, Y2, z), e, 1.1, 1.3, 0.9, true, FRAME, PANE, TRIM)
	# The cornice at the upper floor, round the three mansard sides, and under
	# the deck on the garden side (over the balcony: 3 m up).
	Arch.cornice(lvl, Vector3(-24, Y1, -26), Vector3(14, Y1, -26), s, Y2 - 0.2, TRIM)
	Arch.cornice(lvl, Vector3(-24, Y1, -56), Vector3(-24, Y1, -26), w, Y2 - 0.2, TRIM)
	Arch.cornice(lvl, Vector3(-24, Y1, -56), Vector3(14, Y1, -56), n, Y2 - 0.2, TRIM)
	Arch.cornice(lvl, Vector3(14, Y2, -56), Vector3(14, Y2, -26), e, Y2 + 3.0, TRIM, WT, false)


## The mansard: steep slate slopes from the cornice up to the sun deck on the
## south, west and north, dormers with arched windows and little gables, and
## chimney stacks on the deck. (The deck itself is the flat top.)
static func _mansard(lvl: MansionLevel) -> void:
	var parts := {}
	var r := Arch.part(lvl, parts, Arch.mat(SLATE, 0.55, 0.25))
	var f := WT
	var xe := HOUSE.end.x + f  # the east end: the garden wall's face
	var lo := [Vector3(xe, SKIRT_Y, HOUSE.end.y + f + SKIRT_OUT), Vector3(HOUSE.position.x - f - SKIRT_OUT, SKIRT_Y, HOUSE.end.y + f + SKIRT_OUT),
		Vector3(HOUSE.position.x - f - SKIRT_OUT, SKIRT_Y, HOUSE.position.y - f - SKIRT_OUT), Vector3(xe, SKIRT_Y, HOUSE.position.y - f - SKIRT_OUT)]
	var t := 0.04
	var hi := [Vector3(xe, Y3, HOUSE.end.y + f + t), Vector3(HOUSE.position.x - f - t, Y3, HOUSE.end.y + f + t),
		Vector3(HOUSE.position.x - f - t, Y3, HOUSE.position.y - f - t), Vector3(xe, Y3, HOUSE.position.y - f - t)]
	var wall := [Vector3(xe, SKIRT_Y, HOUSE.end.y + f), Vector3(HOUSE.position.x - f, SKIRT_Y, HOUSE.end.y + f),
		Vector3(HOUSE.position.x - f, SKIRT_Y, HOUSE.position.y - f), Vector3(xe, SKIRT_Y, HOUSE.position.y - f)]
	var outs := [Vector3(0, 0.35, 1), Vector3(-1, 0.35, 0), Vector3(0, 0.35, -1)]
	for i in 3:
		r.quad(lo[i], lo[i + 1], hi[i + 1], hi[i], outs[i])
		r.quad(lo[i], lo[i + 1], wall[i + 1], wall[i], Vector3.DOWN)  # the soffit
	# The ends against the balcony's wall.
	r.tri(lo[0], hi[0], wall[0], Vector3.RIGHT)
	r.tri(lo[3], hi[3], wall[3], Vector3.RIGHT)
	var lead := Arch.part(lvl, parts, Arch.mat(Color(0.35, 0.37, 0.4), 0.4, 0.5))
	for i in 3:  # a lead roll along the foot
		var a: Vector3 = lo[i]
		var b: Vector3 = lo[i + 1]
		lead.box((a + b) / 2.0 + Vector3(0, 0.05, 0), Vector3(absf(b.x - a.x) + 0.12, 0.1, absf(b.z - a.z) + 0.12))
	Arch.emit(lvl, "Mansard", parts)  # i18n-ignore (node names)
	for x in [-20.0, -15.0, -10.0, -5.8, 0.0, 5.8, 10.0]:
		_dormer(lvl, Vector3(x, Y2, HOUSE.end.y), Vector3.BACK, x == 0.0)
	for x in [-20.0, -15.0, -10.0, -4.0, 1.0, 6.0, 10.5]:
		_dormer(lvl, Vector3(x, Y2, HOUSE.position.y), Vector3.FORWARD)
	for z in [-30.0, -36.0, -46.0, -52.0]:
		_dormer(lvl, Vector3(HOUSE.position.x, Y2, z), Vector3.LEFT)
	for c in CHIMNEYS:
		Arch.chimney(lvl, c, CHIMNEY_SIZE, 2.0, Color(0.6, 0.55, 0.48))


## A dormer on the mansard over wall point `at` (the wall's centre line, the
## upper floor), facing `out`: stucco cheeks, an arched window, a gable.
## `door`: down to the portico's deck, a glazed door onto its balcony.
static func _dormer(lvl: MansionLevel, at: Vector3, out: Vector3, door := false) -> void:
	var parts := {}
	var x := Arch._along(out)
	var basis := Arch._face_basis(x, out)
	var depth := SKIRT_OUT + 0.12
	var y0 := 0.4 if door else 0.85
	Arch.part(lvl, parts, Arch.mat(STUCCO)).box(at + out * (WT + depth / 2.0) + Vector3(0, (y0 + 3.2) / 2.0, 0), Vector3(1.6, 3.2 - y0, depth), basis)
	Arch.emit(lvl, "Dormer", parts)  # i18n-ignore (node names)
	if door:
		Arch.window(lvl, at, out, 0.9, 1.55, 0.45, true, FRAME, PANE, TRIM, WT + depth)
	else:
		Arch.window(lvl, at, out, 0.8, 0.95, 1.0, true, FRAME, PANE, TRIM, WT + depth)
	var p0 := at + x * 0.8
	var p1 := at - x * 0.8 + out * (WT + depth)
	var area := AABB(Vector3(minf(p0.x, p1.x), at.y + 3.2, minf(p0.z, p1.z)), Vector3(absf(p1.x - p0.x), 1, absf(p1.z - p0.z)))
	Arch.gable_roof(lvl, area, 0.5, absf(out.x) > 0.5, 0.1, SLATE, TRIM)


## The entrance: four columns on the terrace in front of the doors, carrying
## an entablature and a balustraded balcony in front of the mansard.
static func _portico(lvl: MansionLevel) -> void:
	for c in PORTICO_COLUMNS:
		Arch.column(lvl, c, PORTICO_R, Level.WALL_H, TRIM, 12, true, "PorticoColumn")  # i18n-ignore (node names)
	var parts := {}
	var stone := Arch.part(lvl, parts, Arch.mat(STONE, 0.6))
	var trim := Arch.part(lvl, parts, Arch.mat(TRIM, 0.5))
	var z0 := HOUSE.end.y + WT
	var z1 := -22.35
	stone.box(Vector3(0, Y2 - 0.2 + 0.22, (z0 + z1) / 2.0), Vector3(9.4, 0.44, z1 - z0))  # entablature
	trim.box(Vector3(0, Y2 + 0.32, (z0 + z1) / 2.0 + 0.08), Vector3(9.8, 0.16, z1 - z0 + 0.16))  # its cornice / the deck
	Arch.emit(lvl, "Portico", parts)  # i18n-ignore (node names)
	var bp := {}
	var y := Y2 + 0.4
	_balustrade(lvl, bp, Vector3(-4.7, y, z1), Vector3(4.7, y, z1), 1.0)
	# The sides start where the mansard's foot meets the deck.
	var zs := z0 + SKIRT_OUT
	_balustrade(lvl, bp, Vector3(-4.7, y, zs), Vector3(-4.7, y, z1), 1.0)
	_balustrade(lvl, bp, Vector3(4.7, y, zs), Vector3(4.7, y, z1), 1.0)
	Arch.emit(lvl, "Balustrade", bp, false)  # i18n-ignore (node names)


## A stone balustrade (visual) along an axis-aligned line from `from` to `to`
## (y = its foot), `height` tall: a plinth, vase balusters, a coping. Over a
## level railing it wraps the railing's collider, a few centimetres proud.
static func _balustrade(lvl: MansionLevel, parts: Dictionary, from: Vector3, to: Vector3, height := Level.EDGE_H,
		color := STONE, shade := Color(0.44, 0.42, 0.38)) -> void:
	var st := Arch.part(lvl, parts, Arch.mat(color, 0.7))
	var dk := Arch.part(lvl, parts, Arch.mat(shade, 0.9))
	var along_x := absf(to.x - from.x) > absf(to.z - from.z)
	var length := absf(to.x - from.x) if along_x else absf(to.z - from.z)
	var mid := (from + to) / 2.0
	var dims := func(l: float, h: float, d: float) -> Vector3: return Vector3(l, h, d) if along_x else Vector3(d, h, l)
	st.box(mid + Vector3(0, 0.07, 0), dims.call(length, 0.14, 0.26))
	st.box(mid + Vector3(0, height - 0.06, 0), dims.call(length + 0.08, 0.12, 0.3))
	dk.box(mid + Vector3(0, height / 2.0, 0), dims.call(length, height - 0.26, 0.14))
	var dir := (to - from).normalized()
	var count := maxi(1, int(length / 0.28))
	var bh := height - 0.26
	for i in count:
		var p := from + dir * (length * (i + 0.5) / count) + Vector3(0, 0.14, 0)
		st.cylinder(p, 0.07, 0.115, bh * 0.4, 6, false)
		st.cylinder(p + Vector3(0, bh * 0.4, 0), 0.115, 0.06, bh * 0.6, 6, false)


## Every terrace, deck, balcony and mezzanine edge: stone (or white and gold
## in the ballroom) balustrades over the level's railings.
static func _balustrades(lvl: MansionLevel) -> void:
	var parts := {}
	var lines := [
		# The main terrace's edge over the drive.
		[Vector3(-38, Y1, -22.1), Vector3(-2.5, Y1, -22.1)], [Vector3(2.5, Y1, -22.1), Vector3(34, Y1, -22.1)],
		[Vector3(36, Y1, -22.1), Vector3(39.8, Y1, -22.1)],
		# The garden balcony.
		[Vector3(18, Y2, -26), Vector3(18, Y2, -39.2)], [Vector3(18, Y2, -40.8), Vector3(18, Y2, -56)],
		[Vector3(14, Y2, -26.06), Vector3(18, Y2, -26.06)], [Vector3(14, Y2, -55.94), Vector3(18, Y2, -55.94)],
		# The sun deck's edges and the attic stairs' well.
		[Vector3(-24, Y3, -26.06), Vector3(14, Y3, -26.06)], [Vector3(-23.94, Y3, -26), Vector3(-23.94, Y3, -56)],
		[Vector3(-24, Y3, -55.94), Vector3(18, Y3, -55.94)], [Vector3(13.94, Y3, -26), Vector3(13.94, Y3, -50)],
		[Vector3(17.94, Y3, -50), Vector3(17.94, Y3, -56)], [Vector3(14, Y3, -50), Vector3(16, Y3, -50)],
		[Vector3(-7.1, Y3, -46.8), Vector3(-7.1, Y3, -54.8)], [Vector3(-5.3, Y3, -46.8), Vector3(-5.3, Y3, -54.8)],
		[Vector3(-7.1, Y3, -54.8), Vector3(-5.3, Y3, -54.8)],
	]
	for l in lines:
		_balustrade(lvl, parts, l[0], l[1])
	Arch.emit(lvl, "Balustrade", parts, false)  # i18n-ignore (node names)
	# The mezzanine round the ballroom: white and gold.
	var mp := {}
	for l in [[Vector3(0, Y2, -36), Vector3(12, Y2, -36)], [Vector3(0, Y2, -36), Vector3(0, Y2, -46)],
			[Vector3(12, Y2, -36), Vector3(12, Y2, -46)], [Vector3(0, Y2, -46), Vector3(4.8, Y2, -46)],
			[Vector3(7.2, Y2, -46), Vector3(12, Y2, -46)], [Vector3(-3.9, Y2, -36), Vector3(-3.9, Y2, -44)],
			[Vector3(-3.9, Y2, -36), Vector3(-2.1, Y2, -36)]]:
		_balustrade(lvl, mp, l[0], l[1], Level.EDGE_H, TRIM, Color(0.36, 0.1, 0.13))
	Arch.emit(lvl, "MezzBalustrade", mp, false)  # i18n-ignore (node names)


## The garden side: the colonnade under the balcony, the balcony's fascia, and
## the pergola deck's beams.
static func _garden_side(lvl: MansionLevel) -> void:
	for c in BALCONY_COLUMNS:
		Arch.column(lvl, c, BALCONY_R, Level.WALL_H, TRIM, 12, true, "BalconyColumn")  # i18n-ignore (node names)
	# (Split where the balcony stairs arrive.)
	Arch.band(lvl, Vector3(18, Y2, -56), Vector3(18, Y2, -40.8), Vector3.RIGHT, Y2 - 0.5, Y2 + 0.02, 0.1, TRIM, 0.0)
	Arch.band(lvl, Vector3(18, Y2, -39.2), Vector3(18, Y2, -26), Vector3.RIGHT, Y2 - 0.5, Y2 + 0.02, 0.1, TRIM, 0.0)
	Arch.band(lvl, Vector3(14, Y2, -26), Vector3(18, Y2, -26), Vector3.BACK, Y2 - 0.5, Y2 + 0.02, 0.1, TRIM, 0.0)
	Arch.band(lvl, Vector3(14, Y2, -56), Vector3(18, Y2, -56), Vector3.FORWARD, Y2 - 0.5, Y2 + 0.02, 0.1, TRIM, 0.0)


# --- The garage and the pool house -------------------------------------------------

## Their fronts on the drive, cut into the hill: the same stucco and stone,
## pilasters, arched windows, arches over the doors, a stone pier between.
static func _underhill(lvl: MansionLevel) -> void:
	Arch.paint_room(lvl, Rect2(-38, -22, 30, 1), 0.0, STUCCO, STONE_DARK, 0.6)
	var s := Vector3.BACK
	for x in [-37.55, -34.5, -29.5, -26.45, -23.55, -21.1, -14.6, -12.8, -9.2, -8.45]:
		Arch.pilaster(lvl, Vector3(x, 0, -22), s, 0.45, 3.2, 0.08, STONE)
	for x in [-36.0, -28.0]:
		Arch.window(lvl, Vector3(x, 0, -22), s, 1.1, 1.3, 1.0, true, FRAME, PANE, TRIM)
	Arch.window(lvl, Vector3(-22.3, 0, -22), s, 0.9, 1.3, 1.0, true, FRAME, PANE, TRIM)
	Arch.door_arch(lvl, Vector3(-32, 0, -22), Vector3.RIGHT, 1.7, 2.9, 3.3, Level.WALL_H, Level.WALL_T + 0.04, STUCCO, TRIM)
	Arch.door_arch(lvl, Vector3(-11, 0, -22), Vector3.RIGHT, 1.7, 3.0, 3.35, Level.WALL_H, Level.WALL_T + 0.04, STUCCO, TRIM)
	Arch.door_arch(lvl, Vector3(-18, 0, -22), Vector3.RIGHT, 5.6, 2.9, 3.35, Level.WALL_H, Level.WALL_T + 0.04, STUCCO, TRIM)
	var parts := {}
	var st := Arch.part(lvl, parts, Arch.mat(STONE, 0.8))
	st.box(Vector3(-25, 1.75, -21.9), Vector3(2.1, 3.5, 0.2))  # the pier over the hill's seam
	Arch.emit(lvl, "Pier", parts)  # i18n-ignore (node names)
	# A thin band at the top (the drive camera hangs just under it).
	Arch.band(lvl, Vector3(-38, 0, -22), Vector3(-8, 0, -22), s, 3.25, 3.5, 0.08, TRIM)


# --- Inside -------------------------------------------------------------------------

## The ballroom: parquet, columns, a coffered ceiling over the atrium and a
## band round the mezzanine's edge, the chandelier, the grand stair's balustrades.
static func _ballroom(lvl: MansionLevel) -> void:
	var fl := Rect2(-1.85, -47.85, 15.7, 13.7)
	Arch.checker(lvl, fl, Y1, 0.7, Color(0.56, 0.38, 0.22), Color(0.42, 0.27, 0.15), 0.45)
	Arch.border(lvl, fl, Y1, 0.4, Color(0.25, 0.15, 0.09), 0.4)
	for c in BALLROOM_COLUMNS:
		Arch.column(lvl, c, COLUMN_R, Level.WALL_H, TRIM, 12, true, "BallroomColumn")  # i18n-ignore (node names)
	for c in ENGAGED_COLUMNS:
		Arch.column(lvl, c, COLUMN_R, Level.WALL_H, TRIM, 12, true, "EngagedColumn")  # i18n-ignore (node names)
	# The arch from the foyer (the opening runs x -1..3 in the wall at z -34).
	Arch.door_arch(lvl, Vector3(1, Y1, -34), Vector3.RIGHT, 3.7, 2.9, 3.4, Level.WALL_H, Level.WALL_T + 0.04, Color(0.93, 0.9, 0.82), GOLD)
	var parts := {}
	var cream := Arch.part(lvl, parts, Arch.mat(Color(0.93, 0.9, 0.82), 0.6))
	var gold := Arch.part(lvl, parts, Arch.mat(GOLD, 0.35, 0.6))
	# The coffers under the roof over the atrium (x 0..12, z -46..-36).
	var top := Y3 - 0.2
	for i in 7:
		var x := float(i) * 2.0
		cream.box(Vector3(x, top - 0.2, -41), Vector3(0.3 if i % 6 != 0 else 0.6, 0.4, 10.6))
	for j in 6:
		var z := -46.0 + j * 2.0
		cream.box(Vector3(6, top - 0.2, z), Vector3(12.6, 0.4, 0.3 if j % 5 != 0 else 0.6))
	for i in 6:
		for j in 5:
			gold.box(Vector3(1 + i * 2.0, top - 0.02, -45 + j * 2.0), Vector3(0.5, 0.04, 0.5))  # rosettes
	# The band round the atrium's edge, under the mezzanine.
	for b in [[Vector3(6, Y2 - 0.45, -36.05), Vector3(12.3, 0.5, 0.2)], [Vector3(6, Y2 - 0.45, -45.95), Vector3(12.3, 0.5, 0.2)],
			[Vector3(0.05, Y2 - 0.45, -41), Vector3(0.2, 0.5, 10.1)], [Vector3(11.95, Y2 - 0.45, -41), Vector3(0.2, 0.5, 10.1)]]:
		cream.box(b[0], b[1])
		gold.box(b[0] + Vector3(0, -0.27, 0), b[1] + Vector3(0.06, -0.44, 0.06))
	Arch.emit(lvl, "Coffers", parts, false)  # i18n-ignore (node names)
	_chandelier(lvl, Vector3(6, Y1, -41))
	_stair_rails(lvl)
	# A dance-floor medallion at the stair's foot, and the bandstand's rug.
	Arch.rug(lvl, Rect2(4.4, -37.4, 3.2, 1.2), Y1, Color(0.45, 0.08, 0.14), GOLD, 0.1)


## A tiered chandelier over the atrium (all of it above 8.5 m: out of reach
## even from the grand stair).
static func _chandelier(lvl: MansionLevel, c: Vector3) -> void:
	var parts := {}
	var gold := Arch.part(lvl, parts, Arch.mat(GOLD, 0.3, 0.7))
	var glow := Arch.part(lvl, parts, Arch.mat(Color(1.0, 0.95, 0.84), 0.1, 0.0, 1.8))
	var top := Y3 - 0.2
	gold.cylinder(Vector3(c.x, Y2 + 2.2, c.z), 0.05, 0.05, top - (Y2 + 2.2), 8, false)
	for tier in [[1.6, Y2 + 1.55, 18], [1.1, Y2 + 2.05, 12], [0.6, Y2 + 2.5, 8]]:
		var r: float = tier[0]
		var y: float = tier[1]
		var k: int = tier[2]
		gold.cylinder(Vector3(c.x, y - 0.04, c.z), r, r, 0.08, k, false, false)
		for i in k:
			var a := TAU * i / k
			var d := Vector3(c.x + cos(a) * r, y, c.z + sin(a) * r)
			glow.box(d + Vector3(0, 0.14, 0), Vector3(0.06, 0.2, 0.06))  # a candle
			glow.box(d - Vector3(0, 0.25, 0), Vector3(0.05, 0.3, 0.05))  # a drop
	glow.cylinder(Vector3(c.x, Y2 + 1.1, c.z), 0.08, 0.45, 0.45, 12)  # the crystal bowl
	Arch.emit(lvl, "Chandelier", parts, false)  # i18n-ignore (node names)


## The grand stair's balustrades: solid, up both sides from a newel post (so
## nobody steps off the side), white with a gold handrail and vase balusters.
static func _stair_rails(lvl: MansionLevel) -> void:
	var z0 := STAIR_RAIL_FROM
	var z1 := -46.0
	var rise := Y2 - Y1
	var parts := {}
	var white := Arch.part(lvl, parts, Arch.mat(TRIM, 0.5))
	var gold := Arch.part(lvl, parts, Arch.mat(GOLD, 0.3, 0.6))
	var h := 1.0
	for x in STAIR_RAIL_X:
		var a := Vector3(x, Y1 + rise * (-38.0 - z0) / 8.0, z0)
		var b := Vector3(x, Y1 + rise * (-38.0 - z1) / 8.0, z1)
		var dir := (b - a).normalized()
		var length := a.distance_to(b)
		# The collider: a slab of the rail's height over the ramp, along it.
		var ma := lvl._m(a)
		var mb := lvl._m(b)
		var basis := Basis.looking_at((mb - ma).normalized(), Vector3.UP)
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.1, h, length)
		var mid := (ma + mb) / 2.0 + Vector3(0, h / 2.0, 0)
		Arch._solid(lvl, "StairRail", Transform3D(basis, mid), shape)  # i18n-ignore (node names)
		# The look: a handrail, a string, balusters and a newel post.
		var rb := Basis.looking_at(dir, Vector3.UP)
		gold.box((a + b) / 2.0 + Vector3(0, h - 0.04, 0), Vector3(0.12, 0.08, length + 0.1), rb)
		white.box((a + b) / 2.0 + Vector3(0, 0.07, 0), Vector3(0.12, 0.14, length), rb)
		var n := int(length / 0.3)
		for i in n:
			var p := a.lerp(b, (i + 0.5) / n)
			white.cylinder(p + Vector3(0, 0.1, 0), 0.035, 0.06, (h - 0.2) * 0.45, 6, false)
			white.cylinder(p + Vector3(0, 0.1 + (h - 0.2) * 0.45, 0), 0.06, 0.035, (h - 0.2) * 0.55, 6, false)
		white.box(a + Vector3(0, 0.6, 0), Vector3(0.2, 1.2, 0.2))
		gold.cylinder(a + Vector3(0, 1.2, 0), 0.1, 0.1, 0.16, 8)
	Arch.emit(lvl, "StairBalustrade", parts)  # i18n-ignore (node names)


## Colour zones and floors: each room its own walls; marble in the foyer and
## the gallery, tiles in the kitchen, rugs in the dining room and upstairs.
static func _rooms(lvl: MansionLevel) -> void:
	var cream := Color(0.93, 0.9, 0.82)
	var walnut := Color(0.3, 0.2, 0.13)
	# The main floor.
	Arch.paint_room(lvl, Rect2(-2, -48, 16, 14), Y1, Color(0.86, 0.82, 0.7), Color(0.62, 0.5, 0.28), 1.0)  # ballroom
	var foyer := Rect2(-7.85, -33.85, 11.7, 7.7)
	Arch.checker(lvl, foyer, Y1, 1.0, Color(0.92, 0.9, 0.86), Color(0.2, 0.2, 0.22))
	Arch.border(lvl, foyer, Y1, 0.35, Color(0.45, 0.4, 0.34))
	Arch.rug(lvl, Rect2(-0.8, -33.6, 1.6, 7.2), Y1, Color(0.5, 0.1, 0.14), GOLD, 0.1)
	Arch.paint_room(lvl, Rect2(-8, -34, 12, 8), Y1, cream, Color(0.5, 0.46, 0.4), 1.0)
	var gallery := Rect2(-7.85, -55.85, 21.7, 7.7)
	Arch.checker(lvl, gallery, Y1, 1.2, Color(0.9, 0.89, 0.86), Color(0.5, 0.52, 0.5))
	Arch.border(lvl, gallery, Y1, 0.4, Color(0.18, 0.2, 0.2))
	Arch.paint_room(lvl, Rect2(-8, -56, 22, 8), Y1, Color(0.22, 0.34, 0.3), walnut, 1.0)
	for r in Level.cut_rects(Rect2(-23.85, -39.85, 15.7, 13.7), [Rect2(-11.5, -35.1, 2.0, 8.2)] as Array[Rect2]):
		Arch.checker(lvl, r, Y1, 0.6, Color(0.93, 0.93, 0.9), Color(0.15, 0.15, 0.16), 0.4)
	Arch.paint_room(lvl, Rect2(-24, -40, 16, 14), Y1, Color(0.92, 0.92, 0.88), Color(0.36, 0.5, 0.58), 1.3)  # kitchen
	Arch.paint_room(lvl, Rect2(-24, -56, 16, 16), Y1, Color(0.62, 0.22, 0.24), walnut, 1.0)  # dining
	Arch.rug(lvl, Rect2(-21, -50, 10, 4), Y1, Color(0.3, 0.12, 0.14), GOLD, 0.15)
	Arch.paint_room(lvl, Rect2(-8, -48, 6, 14), Y1, Color(0.82, 0.8, 0.74), Color(0.45, 0.45, 0.42), 1.0)  # servery
	Arch.paint_room(lvl, Rect2(4, -34, 10, 8), Y1, Color(0.55, 0.6, 0.66), Color(0.3, 0.32, 0.36), 1.0)  # security
	# The upper floor.
	Arch.paint_room(lvl, Rect2(-2, -48, 16, 14), Y2, Color(0.86, 0.82, 0.7), Color(0.62, 0.5, 0.28), 1.0)  # mezzanine
	Arch.paint_room(lvl, Rect2(-8, -56, 6, 30), Y2, Color(0.78, 0.7, 0.58), walnut, 1.0)  # hall
	Arch.paint_room(lvl, Rect2(-24, -40, 16, 14), Y2, Color(0.66, 0.6, 0.72), cream, 1.0)  # guest room
	Arch.paint_room(lvl, Rect2(-24, -56, 16, 16), Y2, Color(0.2, 0.32, 0.24), walnut, 1.2)  # library
	Arch.rug(lvl, Rect2(-18, -50, 6, 4), Y2, Color(0.4, 0.14, 0.12), GOLD, 0.12)
	Arch.paint_room(lvl, Rect2(2, -34, 12, 8), Y2, Color(0.8, 0.66, 0.66), cream, 1.0)  # master bedroom
	Arch.rug(lvl, Rect2(5.5, -32.6, 5, 2.4), Y2, Color(0.55, 0.5, 0.62), cream, 0.12)
	Arch.paint_room(lvl, Rect2(4, -56, 10, 8), Y2, Color(0.25, 0.3, 0.24), walnut, 1.3)  # study
	Arch.paint_room(lvl, Rect2(-2, -56, 6, 8), Y2, Color(0.5, 0.52, 0.55), Color(0.3, 0.3, 0.32), 1.0)  # north room
	Arch.paint_room(lvl, Rect2(-2, -34, 4, 8), Y2, Color(0.5, 0.52, 0.55), Color(0.3, 0.3, 0.32), 1.0)  # south room
	# The garage and the pool house.
	Arch.paint_room(lvl, Rect2(-24, -36, 16, 14), 0.0, Color(0.72, 0.72, 0.7), Color(0.32, 0.33, 0.35), 1.2)
	Arch.paint_room(lvl, Rect2(-38, -36, 12, 14), 0.0, Color(0.7, 0.86, 0.86), Color(0.9, 0.92, 0.92), 1.4)


## The wine cellar: brick walls, a brick floor and brick arches across the
## vault (above 2.8 m); the pump room in plain concrete.
static func _cellar(lvl: MansionLevel) -> void:
	Arch.paint_room(lvl, Rect2(-27, -36, 19, 14), YB, BRICK, Color(0.4, 0.2, 0.15), 0.5)
	Arch.paint_room(lvl, Rect2(-38, -36, 6, 14), YB, Color(0.6, 0.6, 0.58), Color(0.42, 0.42, 0.4), 1.0)
	for r in Level.cut_rects(Rect2(-26.85, -35.85, 18.7, 13.7), [Rect2(-22.0, -34.2, 2.0, 8.4)] as Array[Rect2]):
		Arch.checker(lvl, r, YB, 0.5, Color(0.58, 0.32, 0.22), Color(0.5, 0.27, 0.19), 0.9)
	for x in [-24.5, -19.5, -15.5, -12.5, -9.5]:
		Arch.door_arch(lvl, Vector3(x, YB, -29), Vector3.BACK, 13.7, 2.85, 3.3, Level.WALL_H, 0.35, BRICK, Color(0.5, 0.26, 0.18))


# --- Grounds ----------------------------------------------------------------------

## The lower terrace: kerbs along the drive, lamps, topiary at the stairs' foot.
static func _grounds(lvl: MansionLevel) -> void:
	Arch.kerb(lvl, Vector3(-4.5, 0, -0.5), Vector3(-4.5, 0, -14), Vector3.LEFT, 0.08)
	Arch.kerb(lvl, Vector3(4.5, 0, -0.5), Vector3(4.5, 0, -14), Vector3.RIGHT, 0.08)
	for l in LAMPS:
		Arch.lamp_post(lvl, l, 3.6)
	for t in TOPIARY:
		_topiary(lvl, t, t.z > -20.0)
	for p in PLANTERS:
		_planter(lvl, p)
	# The terrace's retaining wall: a coping and piers (a few cm proud).
	for seg in [[-8.0, -2.6], [2.6, 33.8], [36.2, 40.0]]:
		Arch.band(lvl, Vector3(seg[0], 0, -22), Vector3(seg[1], 0, -22), Vector3.BACK, Y1 - 0.3, Y1 - 0.02, 0.08, TRIM, 0.02)
	for x in [-5.0, 6.0, 12.0, 18.0, 24.0, 30.0, 38.0]:
		Arch.pilaster(lvl, Vector3(x, 0, -22), Vector3.BACK, 0.7, Y1 - 0.4, 0.07, STONE_DARK, 0.02)
	# Gate piers' caps (visual: above the posts' 2.4 m).
	var parts := {}
	var st := Arch.part(lvl, parts, Arch.mat(STONE, 0.6))
	for gx in [-3.0, 3.0]:
		st.box(Vector3(gx, 2.5, 0), Vector3(0.7, 0.2, 0.7))
		st.cylinder(Vector3(gx, 2.6, 0), 0.22, 0.05, 0.5, 8)
	Arch.emit(lvl, "GateCap", parts)  # i18n-ignore (node names)


## A clipped yew in a stone pot: solid all the way up (like a hedge).
static func _topiary(lvl: MansionLevel, at: Vector3, ball := false) -> void:
	var parts := {}
	var pot := Arch.part(lvl, parts, Arch.mat(STONE, 0.75))
	var leaf := Arch.part(lvl, parts, Arch.mat(HEDGE, 0.95))
	pot.cylinder(at, 0.36, 0.45, 0.5, 10)
	if ball:
		Arch.part(lvl, parts, Arch.mat(Color(0.3, 0.22, 0.15), 0.9)).cylinder(at + Vector3(0, 0.5, 0), 0.06, 0.06, 0.7, 6)
		leaf.blob(at + Vector3(0, 1.45, 0), 0.5, 0.95, Arch._rng(at))
	else:
		leaf.cylinder(at + Vector3(0, 0.5, 0), 0.42, 0.04, 1.7, 10, false)
	var shape := CylinderShape3D.new()
	shape.radius = TOPIARY_R
	shape.height = 2.0
	var body := Arch._solid(lvl, "Topiary", Transform3D(Basis(), lvl._m(at + Vector3(0, 1.0, 0))), shape)  # i18n-ignore (node names)
	for mi in Arch.emit(lvl, "Mesh", parts, true, body):  # i18n-ignore (node names)
		mi.transform = body.transform.affine_inverse()


## A low stone planter of flowers: 0.45 m solid, the flowers a thin layer on top.
static func _planter(lvl: MansionLevel, at: Vector3) -> void:
	var parts := {}
	var s := PLANTER_SIZE
	Arch.part(lvl, parts, Arch.mat(STONE, 0.75)).box(at + Vector3(0, s.y / 2.0, 0), s)
	var soil := Arch.part(lvl, parts, Arch.mat(Color(0.2, 0.36, 0.17), 0.95))
	soil.box(at + Vector3(0, s.y + 0.03, 0), Vector3(s.x - 0.12, 0.06, s.z - 0.12))
	var rng := Arch._rng(at)
	var cols := [Color(0.85, 0.2, 0.3), Color(0.95, 0.85, 0.3), Color(0.9, 0.9, 0.95)]
	for i in 9:
		var p := at + Vector3(rng.randf_range(-0.38, 0.38), s.y + 0.08, rng.randf_range(-0.2, 0.2))
		Arch.part(lvl, parts, Arch.mat(cols[i % 3], 0.8)).box(p, Vector3(0.09, 0.05, 0.09))
	var shape := BoxShape3D.new()
	shape.size = s
	var body := Arch._solid(lvl, "Planter", Transform3D(Basis(), lvl._m(at + Vector3(0, s.y / 2.0, 0))), shape)  # i18n-ignore (node names)
	for mi in Arch.emit(lvl, "Mesh", parts, true, body):  # i18n-ignore (node names)
		mi.transform = body.transform.affine_inverse()


## The garden: gravel walks (the garden guard's own walk among them), flower
## beds, a roof on the gazebo, a glass roof on the greenhouse, and the hedges' clipped tops.
static func _garden(lvl: MansionLevel) -> void:
	var gravel := Color(0.72, 0.68, 0.58)
	for r in [Rect2(19.3, -66.5, 1.4, 41.0), Rect2(20.7, -40.7, 15.6, 1.4), Rect2(20.7, -26.7, 16.6, 1.4),
			Rect2(36.3, -66.5, 1.4, 40.0), Rect2(20.7, -66.7, 15.6, 1.4)]:
		Arch.pavement(lvl, r, Y1, 0.03, gravel)
	var beds := Color(0.5, 0.2, 0.35)
	for r in [Rect2(23.0, -37.5, 3.2, 1.0), Rect2(30.0, -37.5, 3.2, 1.0), Rect2(23.0, -43.8, 4.0, 1.0),
			Rect2(21.0, -60.5, 1.0, 4.0), Rect2(25.0, -64.8, 6.0, 0.8)]:
		Arch.pavement(lvl, r, Y1, 0.08, Color(0.25, 0.18, 0.12))
		var rng := Arch._rng(Vector3(r.position.x, Y1, r.position.y))
		var parts := {}
		for i in int(r.size.x * r.size.y * 4):
			var p := Vector3(r.position.x + rng.randf() * r.size.x, Y1 + 0.1, r.position.y + rng.randf() * r.size.y)
			Arch.part(lvl, parts, Arch.mat(beds if i % 2 == 0 else Color(0.95, 0.9, 0.9), 0.8)).box(p, Vector3(0.1, 0.04, 0.1))
		Arch.emit(lvl, "Flowers", parts, false)  # i18n-ignore (node names)
	# The gazebo's pyramid roof and finial (over its slab at 2.7 m).
	Arch.hip_roof(lvl, AABB(Vector3(29.9, Y1 + 2.8, -56.1), Vector3(4.2, 1, 4.2)), 1.3, 0.15, Color(0.3, 0.45, 0.42))
	var fp := {}
	Arch.part(lvl, fp, Arch.mat(GOLD, 0.3, 0.6)).cylinder(Vector3(32, Y1 + 4.05, -54), 0.08, 0.02, 0.5, 6)
	Arch.emit(lvl, "Finial", fp)  # i18n-ignore (node names)
	# The greenhouse (back lawn): a glazed ridge roof on its 2.4 m box.
	Arch.gable_roof(lvl, AABB(Vector3(-16, Y1 + 2.4, -68), Vector3(8, 1, 3)), 0.9, true, 0.1, Color(0.55, 0.72, 0.7), Color(0.6, 0.75, 0.7))


## The pool: a marble coping, striped cushions on the loungers, and a pergola
## over them (posts solid; beams and slats above 2.8 m).
static func _pool(lvl: MansionLevel) -> void:
	var parts := {}
	var marble := Arch.part(lvl, parts, Arch.mat(Color(0.92, 0.9, 0.86), 0.35))
	for b in [[Vector3(-31, 0.62, -6.1), Vector3(12.2, 0.04, 0.3)], [Vector3(-31, 0.62, -13.9), Vector3(12.2, 0.04, 0.3)],
			[Vector3(-36.9, 0.62, -10), Vector3(0.3, 0.04, 8.0)], [Vector3(-25.1, 0.62, -10), Vector3(0.3, 0.04, 8.0)]]:
		marble.box(b[0], b[1])
	for lx in [-36.0, -33.0, -28.0]:
		for k in 4:
			var c := Color(0.2, 0.42, 0.62) if k % 2 == 0 else Color(0.95, 0.95, 0.92)
			Arch.part(lvl, parts, Arch.mat(c, 0.9)).box(Vector3(lx, 0.53, -17.2 + k * 0.45), Vector3(0.66, 0.06, 0.45))
	Arch.emit(lvl, "PoolDress", parts)  # i18n-ignore (node names)
	var wood := Color(0.9, 0.88, 0.82)
	for p in PERGOLA_POSTS:
		Arch.post(lvl, p, PERGOLA_R, 3.0, wood)
	var pp := {}
	var w := Arch.part(lvl, pp, Arch.mat(wood, 0.7))
	for z in [-15.1, -17.9]:
		w.box(Vector3(-34.2, 3.05, z), Vector3(7.2, 0.2, 0.14))
	for i in 16:
		w.box(Vector3(-37.6 + i * 0.45, 3.22, -16.5), Vector3(0.08, 0.14, 3.6))
	Arch.emit(lvl, "Pergola", pp)  # i18n-ignore (node names)
	var vine := {}
	var rng := Arch._rng(Vector3(-34, 0, -16))
	for i in 7:
		Arch.part(lvl, vine, Arch.mat(Color(0.25, 0.42, 0.2), 0.9)).blob(Vector3(-37.2 + i * 1.0, 3.35, -16.5 + rng.randf_range(-1.0, 1.0)), 0.5, 0.4, rng)
	Arch.emit(lvl, "Vines", vine, false)  # i18n-ignore (node names)
