class_name DepotArchitecture
extends RefCounted
## Ironclad Depot's architecture (#259, the Arch kit pass the depot's big-map PR
## left): a gritty industrial compound. Security fencing (posts, rails, razor
## wire, a sign gantry over the yard gate) and floodlight masts; a corrugated
## garage with clerestory windows, a roller-shutter box, steel portal frames
## inside and a sawtooth north-light block on its roof; a lean-to on the parts
## store, a sawtooth over the wash bay, a pitched roof on the staff block, a hip
## roof on the guard tower; the fuel canopy with its fascia; a brick office with
## a framed control-room window; curved wing walls and concrete ribs on the
## vehicle ramp down to the coin vault; and a street with lamps and trees.
##
## Gameplay stays as it was: every room, coordinate, way in and job is the
## depot's own (depot_level.gd). What's solid here is placed clear of the ways
## in, the guards' posts, the spawn points, the van zone and the tool rack
## (tests/unit/test_depot_arch.gd checks the distances); the rest is visual
## only, thin at walking height or above 2.75 m.

const U := DepotLevel.U
const T := DepotLevel.T
const B := DepotLevel.B
const GARAGE_TOP := DepotLevel.GARAGE_TOP

## Floodlight masts (solid, radius MAST_R): the compound's corners and the north lot.
const MAST_R := 0.14
const MASTS: Array[Vector3] = [Vector3(-41.5, 0, -2.5), Vector3(41.5, 0, -2.5), Vector3(-41.5, 0, -48.5),
	Vector3(41.5, 0, -48.5), Vector3(16.0, 0, -48.5)]
## Street lamps (solid) along the pavement, trees (solid trunks) across the road
## and behind the north fence, a smokers' bench by the canteen.
const LAMPS: Array[Vector3] = [Vector3(-42, 0, 4.9), Vector3(-29, 0, 4.9), Vector3(-16, 0, 4.9), Vector3(16, 0, 4.9),
	Vector3(29, 0, 4.9), Vector3(42, 0, 4.9)]
const TREES: Array[Vector3] = [Vector3(-34, 0, 17.6), Vector3(-12, 0, 17.6), Vector3(12, 0, 17.6), Vector3(34, 0, 17.6),
	Vector3(-24, 0, -53.2), Vector3(26, 0, -53.2)]
const BENCHES: Array[Vector3] = [Vector3(40.9, 0, -18.7)]
## The north-light block on the garage roof (solid: a plinth under six glazed
## teeth, too tall to climb): its footprint (x/z) and height.
const NORTH_LIGHT := Rect2(-12.5, -25.0, 6.0, 5.0)
const NORTH_LIGHT_H := 1.4
const NORTH_LIGHT_TEETH := 6
## The dish on the comms roof: solid (it was a walk-through box).
const DISH_AT := Vector3(-10, T + 2.0, -18.1)
const DISH_R := 1.0
## The vehicle ramp's curved walls (solid, barrier height), [centre, radius,
## from°, to°]: a wing flaring out of its mouth to the south-west, and on the
## east (where the culvert's path passes the mouth) a tight fillet rounding the
## barrier's end, too small to hide in.
const WINGS := [[Vector3(20.4, 0, -4.0), 1.6, 0.0, 90.0], [Vector3(28.0, 0, -4.8), 0.8, 0.0, 90.0]]
## Concrete ribs over the ramp's lower half (visual; a head on the ramp never
## reaches them): their z.
const RIBS: Array[float] = [-10.5, -13.0, -15.6]

## The signs' texts (translation keys: each Label3D translates its own).
const FUEL_TEXT := "FUEL"
const CANTEEN_TEXT := "CANTEEN"
const VAULT_TEXT := "COIN VAULT"

const C_STEEL := Color(0.36, 0.39, 0.42)
const C_DARK := Color(0.16, 0.17, 0.18)
const C_RUST := Color(0.45, 0.25, 0.15)
const C_GRIME := Color(0.2, 0.2, 0.19)
const C_HAZARD := Color(0.85, 0.68, 0.12)
const C_CONCRETE := Color(0.55, 0.55, 0.52)
const C_ROOF := Color(0.28, 0.3, 0.31)
const C_GLOW := Color(1.0, 0.95, 0.8)


static func build(lvl: DepotLevel) -> void:
	_street(lvl)
	_fence(lvl)
	_floodlights(lvl)
	_garage(lvl)
	_garage_roof(lvl)
	_sheds(lvl)
	_fuel(lvl)
	_tower(lvl)
	_ramp(lvl)
	_office(lvl)
	_staff_block(lvl)
	_basement(lvl)
	_yard(lvl)


# --- The street -------------------------------------------------------------------

## A pavement along the fence with a kerb (dropped where the van parks), lamps on
## it, a road line, and a far pavement with trees.
static func _street(lvl: DepotLevel) -> void:
	var st := Arch.palette("street")
	Arch.pavement(lvl, Rect2(-50, 0.1, 100, 5.2), 0.0, 0.025, Color(0.47, 0.47, 0.45))
	Arch.kerb(lvl, Vector3(-50, 0, 5.3), Vector3(-3.2, 0, 5.3), Vector3.BACK)
	Arch.kerb(lvl, Vector3(3.2, 0, 5.3), Vector3(50, 0, 5.3), Vector3.BACK)
	Arch.pavement(lvl, Rect2(-50, 16.4, 100, 3.6), 0.0, 0.03, Color(0.47, 0.47, 0.45))
	Arch.kerb(lvl, Vector3(-50, 0, 16.4), Vector3(50, 0, 16.4), Vector3.FORWARD)
	var parts := {}
	var line := Arch.part(lvl, parts, Arch.mat(st.line, 0.8))
	for x in range(-48, 48, 4):
		line.quad(Vector3(x, 0.012, 13.9), Vector3(x + 2, 0.012, 13.9), Vector3(x + 2, 0.012, 14.1), Vector3(x, 0.012, 14.1), Vector3.UP)
	Arch.emit(lvl, "RoadLine", parts, false)  # i18n-ignore (node names)
	for l in LAMPS:
		Arch.lamp_post(lvl, l, 4.6)
	for t in TREES:
		Arch.tree(lvl, t, 4.8, 1.6, Color(0.3, 0.4, 0.2))


# --- Security fencing ----------------------------------------------------------------

## The perimeter fence (depot_level's 2.5 m boxes, read back from the level so
## both fence layouts match): posts every 3 m, rails, warning plates, razor wire
## along the top, posts at every gate and a sign gantry over the yard gate.
static func _fence(lvl: DepotLevel) -> void:
	var parts := {}
	var steel := Arch.part(lvl, parts, Arch.mat(C_STEEL, 0.5, 0.5))
	var wire := steel
	var plate := Arch.part(lvl, parts, Arch.mat(C_HAZARD, 0.6))
	var h := DepotLevel.FENCE_H
	for run in fence_runs(lvl):
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		var flat := b - a
		var length := flat.length()
		var x := flat.normalized()
		var basis := Basis(x, Vector3.UP, x.cross(Vector3.UP))
		var n := maxi(1, ceili(length / 3.0))
		for i in n + 1:
			steel.box(a + flat * float(i) / n + Vector3(0, (h + 0.3) / 2.0, 0), Vector3(0.1, h + 0.3, 0.25), basis)
		for y in [0.15, 1.25, h - 0.04]:
			steel.box((a + b) / 2.0 + Vector3(0, y, 0), Vector3(length, 0.06, 0.21), basis)
		# Razor wire: a coil (a tube with crossed barbs) on top.
		_tube(wire, a + Vector3(0, h + 0.3, 0), b + Vector3(0, h + 0.3, 0), 0.17, 6)
		var k := maxi(1, floori(length / 0.5))
		for i in k:
			var p := a + flat * (i + 0.5) / k + Vector3(0, h + 0.3, 0)
			for s in [-1.0, 1.0]:
				wire.box(p, Vector3(0.03, 0.5, 0.03), basis * Basis(Vector3.RIGHT, s * PI / 4.0))
		# Warning plates on both faces, every 12 m.
		var m := floori(length / 12.0)
		for i in range(1, m):
			for s in [-1.0, 1.0]:
				plate.box(a + flat * float(i) / m + basis.z * s * 0.09 + Vector3(0, 1.6, 0), Vector3(0.45, 0.32, 0.02), basis)
	# Gate posts (taller, square), unmirrored on the fence's line.
	for g in [Vector3(-1.2, 0, 0), Vector3(1.2, 0, 0), Vector3(-11.2, 0, 0), Vector3(-6.8, 0, 0), Vector3(28.8, 0, 0),
			Vector3(31.2, 0, 0)]:
		steel.box(g + Vector3(0, 1.6, 0), Vector3(0.3, 3.2, 0.24))
	for g in [Vector3(-44, 0, -48.2), Vector3(-44, 0, -43.8)]:
		steel.box(g + Vector3(0, 1.6, 0), Vector3(0.24, 3.2, 0.3))
	# The sign gantry over the yard gate (visual, its beam above 3 m).
	for s in [-1.0, 1.0]:
		steel.box(Vector3(s * 1.2, 3.6, 0), Vector3(0.24, 0.8, 0.24))
	steel.box(Vector3(0, 3.65, 0), Vector3(3.3, 0.5, 0.2))
	Arch.emit(lvl, "SecurityFence", parts, false)  # i18n-ignore (node names)
	Arch.sign_board(lvl, Vector3(0, 0, 0), Vector3.BACK, 3.1, 3.65, "Ironclad Depot", Color(0.12, 0.13, 0.15), C_HAZARD, 0.1)  # i18n-ignore (the Label3D translates it; extracted via display_name())


## The perimeter fence's runs as [from, to] floor points (unmirrored), read from
## the level's own fence boxes (2.5 m tall), so either weak-stretch layout fits.
static func fence_runs(lvl: Level) -> Array:
	var out := []
	for body in lvl._nav.get_children():
		if not (body is StaticBody3D and str(body.name).begins_with("Fence")):  # i18n-ignore (node names)
			continue
		for c in body.get_children():
			if not (c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D):
				continue
			var size: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
			if absf(size.y - DepotLevel.FENCE_H) > 0.01:
				continue
			var p := lvl._m((body as Node3D).position)
			var half := Vector3(size.x / 2.0, 0, 0) if size.x > size.z else Vector3(0, 0, size.z / 2.0)
			out.append([Vector3(p.x, 0, p.z) - half, Vector3(p.x, 0, p.z) + half])
	return out


## A horizontal tube (a pipe, a wire coil) from `a` to `b`, `r` round.
static func _tube(b: Arch.Buf, a: Vector3, z: Vector3, r: float, sides: int) -> void:
	var dir := (z - a).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	if side.length() < 0.5:
		side = Vector3.RIGHT
	var up := side.cross(dir).normalized()
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := side * cos(a0) + up * sin(a0)
		var d1 := side * cos(a1) + up * sin(a1)
		b.quad(a + d0 * r, z + d0 * r, z + d1 * r, a + d1 * r, d0 + d1)


# --- Floodlights ------------------------------------------------------------------------

## Floodlight masts at the compound's corners (solid posts, glowing heads aimed
## inwards; no real lights) and floodlights high on the buildings.
static func _floodlights(lvl: DepotLevel) -> void:
	var centre := Vector3(0, 0, -25)
	for m in MASTS:
		Arch.post(lvl, m, MAST_R, 9.0, C_STEEL)
		var aim := Vector3(centre.x - m.x, 0, centre.z - m.z).normalized()
		_flood_head(lvl, m + Vector3(0, 9.0, 0), aim, 3)
	# On the walls (heads above 3 m, out of reach).
	for f in [[Vector3(-16, 6.4, -14), Vector3.BACK], [Vector3(-0.5, 6.4, -14), Vector3.BACK], [Vector3(7, 6.6, -18), Vector3.BACK],
			[Vector3(17, 6.6, -18), Vector3.BACK], [Vector3(25.5, 3.35, -20), Vector3.BACK], [Vector3(41, 3.35, -20), Vector3.BACK],
			[Vector3(-18, 6.4, -27), Vector3.LEFT], [Vector3(-7, 6.4, -28), Vector3.FORWARD], [Vector3(-30, 3.35, -24), Vector3.RIGHT]]:
		var o: Vector3 = f[1]
		_flood_head(lvl, f[0] + o * (Level.WALL_T / 2.0 + 0.3), o, 1, true)


## A floodlight head at `at` aimed along `aim` (tilted down): a crossbar and
## `lamps` lamp boxes with glowing faces. `bracket`: a wall bracket behind it.
static func _flood_head(lvl: DepotLevel, at: Vector3, aim: Vector3, lamps: int, bracket := false) -> void:
	var parts := {}
	var body := Arch.part(lvl, parts, Arch.mat(C_DARK, 0.5, 0.5))
	var glow := Arch.part(lvl, parts, Arch.mat(C_GLOW, 0.3, 0.0, 3.0))
	var x := aim.cross(Vector3.UP).normalized()
	var flat := Basis(x, Vector3.UP, -aim)
	var tilt := flat * Basis(Vector3.RIGHT, -0.5)
	if lamps > 1:
		body.box(at, Vector3(lamps * 0.65, 0.08, 0.08), flat)
	if bracket:
		body.box(at - aim * 0.2 + Vector3(0, -0.05, 0), Vector3(0.08, 0.08, 0.4), flat)
	for i in lamps:
		var p := at + x * (i - (lamps - 1) / 2.0) * 0.65 + Vector3(0, -0.18, 0)
		body.box(p, Vector3(0.5, 0.36, 0.16), tilt)
		glow.box(p + tilt.z * -0.085, Vector3(0.42, 0.28, 0.02), tilt)
	Arch.emit(lvl, "Floodlight", parts, false)  # i18n-ignore (node names)


# --- The garage -------------------------------------------------------------------------

## The double-height garage: corrugated cladding on its upper walls, a girt
## band, clerestory windows over the open front, the roller-shutter box over the
## bays, hazard-striped jambs, a grime plinth; inside, steel portal frames and
## oil-stained bays.
static func _garage(lvl: DepotLevel) -> void:
	var shed := DepotLevel.C_SHED
	var parts := {}
	var dark := Arch.part(lvl, parts, Arch.mat(shed.darkened(0.25), 0.7, 0.2))
	var f := Level.WALL_T / 2.0 + 0.015
	# Corrugation: darker vertical flutes every half metre on the upper walls.
	_flutes(dark, Vector3(-18, 0, -14), Vector3(2, 0, -14), Vector3.BACK, Level.WALL_H, GARAGE_TOP, f)
	_flutes(dark, Vector3(-18, 0, -28), Vector3(2, 0, -28), Vector3.FORWARD, Level.WALL_H, GARAGE_TOP, f)
	_flutes(dark, Vector3(-18, 0, -28), Vector3(-18, 0, -14), Vector3.LEFT, Level.WALL_H, GARAGE_TOP, f)
	_flutes(dark, Vector3(2, 0, -28), Vector3(2, 0, -27.0), Vector3.RIGHT, Level.WALL_H, GARAGE_TOP, f)
	_flutes(dark, Vector3(2, 0, -24.4), Vector3(2, 0, -14), Vector3.RIGHT, Level.WALL_H, GARAGE_TOP, f)
	Arch.emit(lvl, "Cladding", parts, false)  # i18n-ignore (node names)
	# The girt between the plinth and the cladding, and the eaves trim.
	for seg in [[Vector3(-18, 0, -14), Vector3(2, 0, -14), Vector3.BACK], [Vector3(-18, 0, -28), Vector3(2, 0, -28), Vector3.FORWARD],
			[Vector3(-18, 0, -28), Vector3(-18, 0, -14), Vector3.LEFT], [Vector3(2, 0, -28), Vector3(2, 0, -14), Vector3.RIGHT]]:
		Arch.band(lvl, seg[0], seg[1], seg[2], GARAGE_TOP - 0.25, GARAGE_TOP + 0.05, 0.1, C_DARK, Level.WALL_T / 2.0, true)
	Arch.band(lvl, Vector3(-18, 0, -14), Vector3(2, 0, -14), Vector3.BACK, Level.WALL_H, Level.WALL_H + 0.2, 0.1, C_DARK, Level.WALL_T / 2.0, true)
	Arch.band(lvl, Vector3(-18, 0, -28), Vector3(2, 0, -28), Vector3.FORWARD, Level.WALL_H, Level.WALL_H + 0.2, 0.1, C_DARK, Level.WALL_T / 2.0, true)
	# Clerestory windows over the bays, outside and in (above any head).
	for x in [-14.5, -10.5, -5.5, -1.5]:
		Arch.window(lvl, Vector3(x, 0, -14), Vector3.BACK, 2.6, 1.4, 4.7, false, C_DARK, Color(0.3, 0.38, 0.42), C_CONCRETE)
		Arch.window(lvl, Vector3(x, 0, -14), Vector3.FORWARD, 2.6, 1.4, 4.7, false, C_DARK, Color(0.45, 0.55, 0.6), C_CONCRETE)
	for z in [-24.0, -18.0]:
		Arch.window(lvl, Vector3(-18, 0, z), Vector3.LEFT, 2.6, 1.4, 4.7, false, C_DARK, Color(0.3, 0.38, 0.42), C_CONCRETE)
	# The roller-shutter box over the open front and its guide rails, the
	# jambs' hazard stripes (painted on, a centimetre proud).
	var sp := {}
	var steel := Arch.part(lvl, sp, Arch.mat(C_STEEL, 0.5, 0.5))
	steel.box(Vector3(-8, Level.WALL_H + 0.25, -14 + Level.WALL_T / 2.0 + 0.25), Vector3(16.4, 0.5, 0.5))
	for x in [-16.05, 0.05]:
		steel.box(Vector3(x, Level.WALL_H / 2.0, -14 + Level.WALL_T / 2.0 + 0.05), Vector3(0.12, Level.WALL_H, 0.1))
	Arch.emit(lvl, "Shutter", sp, false)  # i18n-ignore (node names)
	_stripes(lvl, Vector3(-16.9, 0, -14), Vector3(-16.1, 0, -14), Vector3.BACK, 0.0, 3.4)
	_stripes(lvl, Vector3(0.1, 0, -14), Vector3(0.9, 0, -14), Vector3.BACK, 0.0, 3.4)
	# A grime plinth round the outside, under the paint.
	for seg in [[Vector3(-18, 0, -28), Vector3(2, 0, -28), Vector3.FORWARD], [Vector3(-18, 0, -28), Vector3(-18, 0, -25.2), Vector3.LEFT],
			[Vector3(-18, 0, -16.8), Vector3(-18, 0, -14), Vector3.LEFT], [Vector3(-18, 0, -14), Vector3(-16, 0, -14), Vector3.BACK],
			[Vector3(0, 0, -14), Vector3(2, 0, -14), Vector3.BACK], [Vector3(2, 0, -28), Vector3(2, 0, -14), Vector3.RIGHT]]:
		Arch.band(lvl, seg[0], seg[1], seg[2], 0.0, 0.45, 0.03, C_GRIME)
	# Inside: steel portal frames (columns on the side walls, beams under the
	# roof between the light rows, the crane rail hanging under them).
	var fp := {}
	var frame := Arch.part(lvl, fp, Arch.mat(Color(0.5, 0.2, 0.15), 0.55, 0.4))
	for z in [-15.0, -19.0, -23.0]:
		frame.box(Vector3(-8, GARAGE_TOP - 0.02, z), Vector3(20, 0.04, 0.24))
		frame.box(Vector3(-8, GARAGE_TOP - 0.15, z), Vector3(20, 0.26, 0.04))
		frame.box(Vector3(-8, GARAGE_TOP - 0.29, z), Vector3(20, 0.04, 0.24))
		for x in [-18 + Level.WALL_T / 2.0, 2 - Level.WALL_T / 2.0]:
			var o := 1.0 if x < 0 else -1.0
			frame.box(Vector3(x + o * 0.06, GARAGE_TOP / 2.0, z), Vector3(0.12, GARAGE_TOP, 0.04))
			frame.box(Vector3(x + o * 0.11, GARAGE_TOP / 2.0, z), Vector3(0.02, GARAGE_TOP, 0.26))
	Arch.emit(lvl, "PortalFrames", fp, false)  # i18n-ignore (node names)
	# The bays: oil stains under the trucks' engines, hazard chevrons at the front.
	var op := {}
	var oil := Arch.part(lvl, op, Arch.mat(Color(0.12, 0.12, 0.13), 0.15, 0.2))
	var rng := Arch._rng(Vector3(-8, 0, -21))
	for x in DepotLevel.TRUCK_X:
		_stain(oil, Vector3(x + rng.randf_range(-0.4, 0.4), 0.04, -26.8), 0.9 + rng.randf() * 0.4, rng)
		_stain(oil, Vector3(x + rng.randf_range(-0.6, 0.6), 0.04, -18.6), 0.5 + rng.randf() * 0.3, rng)
	Arch.emit(lvl, "OilStains", op, false)  # i18n-ignore (node names)
	_chevrons(lvl, Rect2(-16, -14.55, 16, 0.4), 0.0)


## Vertical flutes (corrugation) on a wall face from floor point `from` to `to`,
## between heights y0 and y1, `face` from the centre line.
static func _flutes(b: Arch.Buf, from: Vector3, to: Vector3, out: Vector3, y0: float, y1: float, face: float) -> void:
	var flat := to - from
	var x := flat.normalized()
	var o := out.normalized()
	var n := floori(flat.length() / 0.5)
	for i in n:
		var p := from + x * (i + 0.5) * flat.length() / n + o * face
		b.quad(p - x * 0.08 + Vector3(0, y0, 0), p + x * 0.08 + Vector3(0, y0, 0), p + x * 0.08 + Vector3(0, y1, 0),
			p - x * 0.08 + Vector3(0, y1, 0), o)


## Black and yellow diagonal stripes painted on a wall face from `from` to `to`
## (centre line, y 0), between heights y0 and y1 (absolute). Visual, a centimetre proud.
static func _stripes(lvl: Level, from: Vector3, to: Vector3, out: Vector3, y0: float, y1: float) -> void:
	var parts := {}
	var yel := Arch.part(lvl, parts, Arch.mat(C_HAZARD, 0.6))
	var blk := Arch.part(lvl, parts, Arch.mat(Color(0.08, 0.08, 0.08), 0.6))
	var o := out.normalized()
	var x := (to - from).normalized()
	var w := (to - from).length()
	var c := (from + to) / 2.0 + o * (Level.WALL_T / 2.0 + 0.01)
	var basis := Arch._face_basis(x, o)
	yel.box(c + Vector3(0, (y0 + y1) / 2.0, 0), Vector3(w, y1 - y0, 0.01), basis)
	var y := y0 + 0.2
	while y < y1 - 0.2:
		blk.box(c + o * 0.006 + Vector3(0, y, 0), Vector3(w * 1.2, 0.16, 0.01), basis * Basis(Vector3.BACK, 0.6))
		y += 0.45
	Arch.emit(lvl, "Stripes", parts, false)  # i18n-ignore (node names)


## A ragged oil stain (a flat jittered disc) at `at`.
static func _stain(b: Arch.Buf, at: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var n := 9
	var pts: Array[Vector3] = []
	for i in n:
		var a := TAU * i / n
		var rr := r * rng.randf_range(0.6, 1.1)
		pts.append(at + Vector3(cos(a) * rr, 0, sin(a) * rr * 0.8))
	for i in n:
		b.tri(at, pts[i], pts[(i + 1) % n], Vector3.UP)


## Hazard chevrons on the floor over `rect` at floor height `y`: a yellow strip
## with black diagonals. Visual.
static func _chevrons(lvl: Level, rect: Rect2, y: float) -> void:
	var parts := {}
	var yel := Arch.part(lvl, parts, Arch.mat(C_HAZARD, 0.6))
	var blk := Arch.part(lvl, parts, Arch.mat(Color(0.08, 0.08, 0.08), 0.6))
	var h := y + 0.05
	var r := rect
	yel.quad(Vector3(r.position.x, h, r.position.y), Vector3(r.end.x, h, r.position.y), Vector3(r.end.x, h, r.end.y),
		Vector3(r.position.x, h, r.end.y), Vector3.UP)
	var along_x := r.size.x >= r.size.y
	var length := r.size.x if along_x else r.size.y
	var depth := r.size.y if along_x else r.size.x
	var u := 0.0
	while u + 0.6 <= length:
		var e := minf(depth * 0.6, length - u - 0.3)
		blk.quad(_on(r, along_x, u, 0.0, h), _on(r, along_x, u + 0.3, 0.0, h), _on(r, along_x, u + 0.3 + e, depth, h),
			_on(r, along_x, u + e, depth, h), Vector3.UP)
		u += 0.6
	Arch.emit(lvl, "Chevrons", parts, false)  # i18n-ignore (node names)


## A point on `rect` `s` along its length and `t` across it, just above `h`.
static func _on(r: Rect2, along_x: bool, s: float, t: float, h: float) -> Vector3:
	if along_x:
		return Vector3(r.position.x + s, h + 0.002, r.position.y + t)
	return Vector3(r.position.x + t, h + 0.002, r.position.y + s)


# --- The garage roof ----------------------------------------------------------------

## The comms roof: a sawtooth north-light block (solid: you hide behind it,
## nobody climbs it), a real dish on the mast's mount (solid), copings on the
## parapets of both roofs.
static func _garage_roof(lvl: DepotLevel) -> void:
	var r := NORTH_LIGHT
	var plinth := NORTH_LIGHT_H - 0.9
	var parts := {}
	Arch.part(lvl, parts, Arch.mat(DepotLevel.C_SHED.darkened(0.15), 0.7, 0.2)).box(
		Vector3(r.get_center().x, T + plinth / 2.0, r.get_center().y), Vector3(r.size.x, plinth, r.size.y))
	Arch.emit(lvl, "NorthLightPlinth", parts)  # i18n-ignore (node names)
	# Six steep teeth (0.83 m deep, 0.9 m tall: 47°, too steep to walk up), each
	# with its own wedge collider, so thrown things don't rest on air above them.
	var teeth_area := AABB(Vector3(r.position.x, T + plinth, r.position.y), Vector3(r.size.x, 1, r.size.y))
	Arch.sawtooth_roof(lvl, teeth_area, NORTH_LIGHT_TEETH, 0.9, true, C_ROOF, Color(0.42, 0.55, 0.62))
	Arch.sawtooth_solid(lvl, "NorthLight", teeth_area, NORTH_LIGHT_TEETH, 0.9, T)  # i18n-ignore (node names)
	# The dish: a shallow bowl facing south and up, a feed horn on three struts.
	var dp := {}
	var white := Arch.part(lvl, dp, Arch.mat(Color(0.88, 0.88, 0.86), 0.4, 0.1))
	var grey := Arch.part(lvl, dp, Arch.mat(C_STEEL, 0.5, 0.5))
	var n := Vector3(0, 0.55, 1).normalized()
	var x := Vector3.RIGHT
	var y := n.cross(x).normalized()
	var c := DISH_AT
	var sides := 16
	var bottom := c - n * 0.3
	var shape_pts := PackedVector3Array([bottom - c])
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := c + (x * cos(a0) + y * sin(a0)) * DISH_R
		var p1 := c + (x * cos(a1) + y * sin(a1)) * DISH_R
		var m0 := c - n * 0.2 + (x * cos(a0) + y * sin(a0)) * DISH_R * 0.55
		var m1 := c - n * 0.2 + (x * cos(a1) + y * sin(a1)) * DISH_R * 0.55
		white.quad(m0, m1, p1, p0, n)
		white.tri(bottom, m0, m1, n)
		grey.quad(m0, m1, p1, p0, -n)
		grey.tri(bottom, m0, m1, -n)
		shape_pts.append(p0 - c)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			shape_pts.append(n * 0.87 + (x * sx + y * sy) * 0.09)  # the feed horn
			shape_pts.append(-n * 0.6 + (x * sx + y * sy) * 0.08)  # the box behind
	grey.box(c - n * 0.45, Vector3(0.14, 0.14, 0.3), Basis(x, y, n))
	grey.box(Vector3(c.x, (T + 1.2 + c.y - 0.5) / 2.0, c.z - 0.15), Vector3(0.12, c.y - 0.5 - T - 1.2, 0.12))
	for i in 3:
		var a := TAU * i / 3 + 0.3
		var rim := c + (x * cos(a) + y * sin(a)) * DISH_R * 0.95
		var horn := c + n * 0.75
		var mid := (rim + horn) / 2.0
		grey.box(mid, Vector3(0.03, 0.03, rim.distance_to(horn)), Basis.looking_at(horn - rim, Vector3.UP if absf((horn - rim).normalized().y) < 0.95 else Vector3.RIGHT))
	grey.box(c + n * 0.75, Vector3(0.16, 0.16, 0.24), Basis(x, y, n))
	Arch.emit(lvl, "Dish", dp)  # i18n-ignore (node names)
	var hull := ConvexPolygonShape3D.new()
	hull.points = shape_pts
	Arch._solid(lvl, "DishBody", Transform3D(Basis(), lvl._m(c)), hull)  # i18n-ignore (node names)
	if lvl.mirrored:
		var pts := PackedVector3Array()
		for p in shape_pts:
			pts.append(Vector3(-p.x, p.y, p.z))
		hull.points = pts
	# Copings on the parapets (visual, on top).
	for seg in [[Vector3(-18, 0, -28), Vector3(-4.0, 0, -28)], [Vector3(-1.6, 0, -28), Vector3(2, 0, -28)],
			[Vector3(-18, 0, -28), Vector3(-18, 0, -14)], [Vector3(-18, 0, -14), Vector3(2, 0, -14)],
			[Vector3(2, 0, -25.6), Vector3(2, 0, -14)], [Vector3(6, 0, -25.6), Vector3(6, 0, -18)],
			[Vector3(6, 0, -28), Vector3(18, 0, -28)], [Vector3(18, 0, -28), Vector3(18, 0, -18)], [Vector3(6, 0, -18), Vector3(18, 0, -18)]]:
		var along_x: bool = absf(seg[0].x - seg[1].x) > 1.0
		Arch.band(lvl, seg[0], seg[1], Vector3.BACK if along_x else Vector3.RIGHT, T + Level.EDGE_H, T + Level.EDGE_H + 0.08, 0.32,
			C_CONCRETE, -0.16, false)


# --- The sheds: the parts store's lean-to, the wash bay's sawtooth, the staff block ------

static func _sheds(lvl: DepotLevel) -> void:
	# The parts store: a corrugated lean-to against the garage's west wall.
	_lean_to(lvl, Rect2(-21.65, -25.15, 3.5, 8.3), Level.ROOF_Y, Level.ROOF_Y + 0.9, C_RUST.darkened(0.2), DepotLevel.C_RUST)
	# The wash bay: a sawtooth over its tiles, glazing to the north.
	Arch.sawtooth_roof(lvl, AABB(Vector3(-42.15, Level.ROOF_Y, -28.15), Vector3(12.3, 1, 8.15)), 3, 1.1, true, C_ROOF,
		Color(0.42, 0.55, 0.62))
	Arch.band(lvl, Vector3(-42, 0, -20), Vector3(-30, 0, -20), Vector3.BACK, Level.WALL_H - 0.6, Level.ROOF_Y, 0.12, DepotLevel.C_YELLOW,
		-0.05, false)
	# The staff block: a pitched roof over the locker room and canteen.
	Arch.gable_roof(lvl, AABB(Vector3(24.0, Level.ROOF_Y, -32.0), Vector3(18.0, 1, 12.0)), 1.9, true, 0.35, C_ROOF, DepotLevel.C_TEAL)


## A lean-to (one slope) over `rect` (x/z, the walls' outer faces), from eaves at
## `low` on its west side up to `high` against the wall on its east, overhanging
## 0.3 m at the eaves and ends: corrugated (striped), its ends filled in `wall`.
static func _lean_to(lvl: Level, rect: Rect2, low: float, high: float, color: Color, wall: Color) -> void:
	var parts := {}
	var a := Arch.part(lvl, parts, Arch.mat(color, 0.7, 0.3))
	var d := Arch.part(lvl, parts, Arch.mat(color.darkened(0.3), 0.7, 0.3))
	var w := Arch.part(lvl, parts, Arch.mat(wall))
	var x0 := rect.position.x - 0.3
	var x1 := rect.end.x
	var z0 := rect.position.y - 0.3
	var z1 := rect.end.y + 0.3
	var slope := (high - low) / (x1 - x0)
	var n := Vector3(-slope, 1, 0).normalized()
	a.quad(Vector3(x0, low, z0), Vector3(x1, high, z0), Vector3(x1, high, z1), Vector3(x0, low, z1), n)
	a.quad(Vector3(x0, low, z0), Vector3(x1, high, z0), Vector3(x1, high, z1), Vector3(x0, low, z1), Vector3.DOWN)
	var z := z0 + 0.15
	while z < z1 - 0.1:
		d.quad(Vector3(x0, low + 0.01, z), Vector3(x1, high + 0.01, z), Vector3(x1, high + 0.01, z + 0.1), Vector3(x0, low + 0.01, z + 0.1), n)
		z += 0.3
	var wx0 := rect.position.x
	for zz in [rect.position.y, rect.end.y]:
		w.tri(Vector3(wx0, low, zz), Vector3(x1, low, zz), Vector3(x1, high, zz), Vector3(0, 0, signf(zz - rect.get_center().y)))
	Arch.emit(lvl, "LeanTo", parts)  # i18n-ignore (node names)


# --- The fuel yard ----------------------------------------------------------------------

## The fuel canopy: a deep fascia with a red stripe round a white deck, glowing
## panels in its soffit, a name on its front, clad posts.
static func _fuel(lvl: DepotLevel) -> void:
	var parts := {}
	var white := Arch.part(lvl, parts, Arch.mat(Color(0.88, 0.88, 0.86), 0.5))
	var red := Arch.part(lvl, parts, Arch.mat(Color(0.7, 0.12, 0.1), 0.5))
	var glow := Arch.part(lvl, parts, Arch.mat(C_GLOW, 0.3, 0.0, 2.0))
	var r := Rect2(-37.5, -13.2, 11.0, 6.4)
	var c := r.get_center()
	white.box(Vector3(c.x, 4.55, c.y), Vector3(r.size.x, 0.7, r.size.y))  # the deck, its underside at 4.2
	red.box(Vector3(c.x, 4.5, c.y), Vector3(r.size.x + 0.04, 0.22, r.size.y + 0.04))  # the stripe
	white.box(Vector3(c.x, 4.93, c.y), Vector3(r.size.x - 0.3, 0.06, r.size.y - 0.3))
	for i in 4:
		for j in 2:
			glow.box(Vector3(r.position.x + 1.6 + i * 2.6, 4.19, r.position.y + 1.8 + j * 2.8), Vector3(1.4, 0.02, 0.6))
	# Post cladding: red and white bands (a few centimetres round the 0.3 m posts).
	for x in [-36.5, -27.5]:
		for k in 4:
			(red if k % 2 == 0 else white).box(Vector3(x, 0.4 + k * 0.9 + 0.45, -10), Vector3(0.36, 0.9, 0.36))
	Arch.emit(lvl, "FuelCanopy", parts)  # i18n-ignore (node names)
	Arch.sign_board(lvl, Vector3(c.x, 0, r.end.y), Vector3.BACK, 3.0, 4.55, FUEL_TEXT, Color(0.7, 0.12, 0.1), Color(1, 1, 1), 0.0)
	# The pump island's painted surround.
	_chevrons(lvl, Rect2(-35.5, -11.1, 7.0, 0.3), 0.0)
	_chevrons(lvl, Rect2(-35.5, -9.2, 7.0, 0.3), 0.0)


# --- The guard tower ----------------------------------------------------------------------

## The guard tower: steel corner posts and a hip roof over the deck (its eaves
## above any head on the deck).
static func _tower(lvl: DepotLevel) -> void:
	var parts := {}
	var steel := Arch.part(lvl, parts, Arch.mat(C_STEEL, 0.5, 0.5))
	for p in [Vector3(36.1, U, -11.9), Vector3(41.9, U, -11.9), Vector3(41.9, U, -8.1), Vector3(36.1, U, -8.1)]:
		steel.box(p + Vector3(0, 1.45, 0), Vector3(0.12, 2.9, 0.12))
	steel.box(Vector3(39, U + 2.9, -11.9), Vector3(5.9, 0.12, 0.12))
	steel.box(Vector3(39, U + 2.9, -8.1), Vector3(5.9, 0.12, 0.12))
	Arch.emit(lvl, "TowerFrame", parts, false)  # i18n-ignore (node names)
	Arch.hip_roof(lvl, AABB(Vector3(36.0, U + 2.95, -12.0), Vector3(6.0, 1, 4.0)), 1.1, 0.35, C_ROOF)


# --- The vehicle ramp ----------------------------------------------------------------------

## The ramp down to the coin vault: curved walls (solid, barrier height) at
## its mouth (WINGS), concrete ribs arching over its lower half, a
## hazard edge on the ground's lip over the basement.
static func _ramp(lvl: DepotLevel) -> void:
	for w: Array in WINGS:
		Arch.curved_wall(lvl, w[0], w[1], w[2], w[3], [], C_CONCRETE, DepotLevel.BARRIER_H, 0.3, false, 0.5)
	var parts := {}
	var conc := Arch.part(lvl, parts, Arch.mat(C_CONCRETE, 0.9))
	var span := 6.0
	var seg := 12
	for z in RIBS:
		var f := Vector3(0, 0, 0.15)
		for i in seg:
			var u0 := -span / 2.0 + span * i / seg
			var u1 := -span / 2.0 + span * (i + 1) / seg
			var lo0 := Vector3(25 + u0, Arch.arch_height(u0, span, 1.25, 2.7), z)
			var lo1 := Vector3(25 + u1, Arch.arch_height(u1, span, 1.25, 2.7), z)
			var hi0 := lo0 + Vector3(0, 0.3, 0)
			var hi1 := lo1 + Vector3(0, 0.3, 0)
			conc.quad(lo0 + f, lo1 + f, hi1 + f, hi0 + f, Vector3.BACK)
			conc.quad(lo0 - f, lo1 - f, hi1 - f, hi0 - f, Vector3.FORWARD)
			conc.quad(lo0 - f, lo1 - f, lo1 + f, lo0 + f, Vector3.DOWN)
			conc.quad(hi0 - f, hi1 - f, hi1 + f, hi0 + f, Vector3.UP)
	Arch.emit(lvl, "RampRibs", parts)  # i18n-ignore (node names)
	# The ground's edge over the tunnel mouth: hazard stripes on its face.
	_stripes(lvl, Vector3(22, 0, -16.1), Vector3(28, 0, -16.1), Vector3.BACK, -0.5, 0.0)


# --- The office and the control room --------------------------------------------------

## The office: a brick ground floor under a cream control room, a string course
## between them, flat windows, a framed and hooded window over the yard; inside,
## floors and dados per room.
static func _office(lvl: DepotLevel) -> void:
	for seg in [[Vector3(6, 0, -18), Vector3(18, 0, -18), Vector3.BACK], [Vector3(6, 0, -28), Vector3(18, 0, -28), Vector3.FORWARD],
			[Vector3(6, 0, -28), Vector3(6, 0, -18), Vector3.LEFT], [Vector3(18, 0, -28), Vector3(18, 0, -18), Vector3.RIGHT]]:
		Arch.band(lvl, seg[0], seg[1], seg[2], U - 0.25, U + 0.05, 0.1, C_CONCRETE, Level.WALL_T / 2.0, true)
	var parts := {}
	for at in [[Vector3(11.0, 0, -18), Vector3.BACK], [Vector3(14.5, 0, -18), Vector3.BACK], [Vector3(16.6, 0, -18), Vector3.BACK],
			[Vector3(6, 0, -22.5), Vector3.LEFT], [Vector3(18, 0, -21.5), Vector3.RIGHT],
			[Vector3(6, U, -21.5), Vector3.LEFT], [Vector3(18, U, -21.5), Vector3.RIGHT], [Vector3(14, U, -28), Vector3.FORWARD]]:
		_flat_window(lvl, parts, at[0], at[1], 1.4, 1.2, 1.0)
	Arch.emit(lvl, "Window", parts, false)  # i18n-ignore (node names)
	# The control room's open window over the yard: a steel frame round it
	# (outside the opening) and a hood above it.
	var fp := {}
	var frame := Arch.part(lvl, fp, Arch.mat(C_DARK, 0.5, 0.4))
	var o := Level.WALL_T / 2.0 + 0.04
	frame.box(Vector3(12, U + DepotLevel.BARRIER_H - 0.05, -18 + o), Vector3(8.2, 0.1, 0.08))
	frame.box(Vector3(12, U + 2.45, -18 + o), Vector3(8.2, 0.1, 0.08))
	for x in [7.95, 16.05]:
		frame.box(Vector3(x, U + 1.85, -18 + o), Vector3(0.1, 1.3, 0.08))
	frame.box(Vector3(12, U + 2.95, -18 + 0.5), Vector3(8.6, 0.08, 0.9), Basis(Vector3.RIGHT, 0.25))
	Arch.emit(lvl, "WindowFrame", fp, false)  # i18n-ignore (node names)
	Arch.band(lvl, Vector3(6, 0, -18), Vector3(18, 0, -18), Vector3.BACK, 0.0, 0.45, 0.03, C_GRIME)
	# Floors: office lino, break room boards, the control room's raised tiles.
	Arch.checker(lvl, Rect2(6.15, -27.85, 5.7, 9.7), 0.0, 0.5, Color(0.62, 0.6, 0.52), Color(0.5, 0.48, 0.42), 0.6)
	Arch.checker(lvl, Rect2(12.15, -27.85, 5.7, 9.7), 0.0, 0.25, Color(0.45, 0.32, 0.22), Color(0.4, 0.28, 0.19), 0.7)
	Arch.checker(lvl, Rect2(6.15, -27.85, 11.7, 9.7), U, 0.6, Color(0.3, 0.32, 0.36), Color(0.26, 0.28, 0.31), 0.5)
	Arch.paint_room(lvl, Rect2(6, -28, 6, 10), 0.0, Color(0.72, 0.68, 0.56), Color(0.3, 0.38, 0.3), 1.0)
	Arch.paint_room(lvl, Rect2(12, -28, 6, 10), 0.0, Color(0.66, 0.55, 0.45), Color(0.38, 0.26, 0.18), 1.0)
	Arch.paint_room(lvl, Rect2(6, -28, 12, 10), U, DepotLevel.C_CREAM, Color(0.3, 0.33, 0.38), 1.0)


## A flat window flush with a wall's face (thin enough for walking height:
## nothing more than 0.08 m proud): glass, a frame, a mullion and a sill.
static func _flat_window(lvl: Level, parts: Dictionary, at: Vector3, out: Vector3, w: float, h: float, sill: float) -> void:
	var fr := Arch.part(lvl, parts, Arch.mat(C_DARK, 0.5, 0.3))
	var gl := Arch.part(lvl, parts, Arch.glass(Color(0.2, 0.26, 0.3)))
	var st := Arch.part(lvl, parts, Arch.mat(C_CONCRETE, 0.65))
	var o := out.normalized()
	var x := Arch._along(o)
	var basis := Arch._face_basis(x, o)
	var c := at + o * (Level.WALL_T / 2.0)
	var y := sill + h / 2.0
	gl.box(c + o * 0.01 + Vector3(0, y, 0), Vector3(w, h, 0.02), basis)
	for s in [-1.0, 1.0]:
		fr.box(c + x * s * (w / 2.0 + 0.03) + o * 0.03 + Vector3(0, y, 0), Vector3(0.06, h + 0.12, 0.06), basis)
		fr.box(c + o * 0.03 + Vector3(0, y + s * (h / 2.0 + 0.03), 0), Vector3(w + 0.12, 0.06, 0.06), basis)
	fr.box(c + o * 0.025 + Vector3(0, y, 0), Vector3(0.04, h, 0.05), basis)
	st.box(c + o * 0.04 + Vector3(0, sill - 0.1, 0), Vector3(w + 0.2, 0.08, 0.08), basis)


# --- The staff block ---------------------------------------------------------------------

## The staff block: flat windows, an awning and a name over the canteen's
## door, a bench by it; inside, tiled floors (round the stairs' hole) and dados.
static func _staff_block(lvl: DepotLevel) -> void:
	var parts := {}
	for x in [31.0, 35.0, 40.6]:
		_flat_window(lvl, parts, Vector3(x, 0, -20), Vector3.BACK, 1.4, 1.1, 1.1)
	for z in [-23.0, -29.0]:
		_flat_window(lvl, parts, Vector3(42, 0, z), Vector3.RIGHT, 1.4, 1.1, 1.1)
	Arch.emit(lvl, "Window", parts, false)  # i18n-ignore (node names)
	Arch.awning(lvl, Vector3(38, 0, -20), Vector3.BACK, 2.6, 3.4, 1.0, Color(0.15, 0.4, 0.42), Color(0.9, 0.88, 0.8))
	Arch.sign_board(lvl, Vector3(35, 0, -20), Vector3.BACK, 2.4, 3.05, CANTEEN_TEXT, Color(0.12, 0.3, 0.32), Color(1, 0.95, 0.85))
	Arch.band(lvl, Vector3(24, 0, -20), Vector3(42, 0, -20), Vector3.BACK, 0.0, 0.45, 0.03, C_GRIME)
	for b in BENCHES:
		Arch.bench(lvl, b, Vector3.RIGHT, Vector3.BACK, 1.6)
	for r in Level.cut_rects(Rect2(24.15, -31.85, 8.7, 11.7), [Rect2(25.2, -31.75, 6.0, 1.5)]):
		Arch.checker(lvl, r, 0.012, 0.4, Color(0.55, 0.6, 0.64), Color(0.42, 0.47, 0.52), 0.5)  # over the block's own slab
	Arch.checker(lvl, Rect2(33.15, -31.85, 8.7, 11.7), 0.012, 0.5, Color(0.75, 0.72, 0.65), Color(0.55, 0.2, 0.17), 0.5)
	Arch.paint_room(lvl, Rect2(24, -32, 9, 12), 0.0, Color(0.6, 0.68, 0.7), Color(0.3, 0.4, 0.45), 1.2)
	Arch.paint_room(lvl, Rect2(33, -32, 9, 12), 0.0, Color(0.85, 0.8, 0.65), DepotLevel.C_TEAL, 1.0)


# --- The basement ---------------------------------------------------------------------

## The basement: tread plate in the coin vault, a hazard ring round the coin
## sorter, dados, cable trays and concrete beams in the ramp bay, a steel
## surround and a stencilled board by the vault's door.
static func _basement(lvl: DepotLevel) -> void:
	Arch.checker(lvl, Rect2(32.15, -33.85, 9.7, 17.7), B, 0.3, Color(0.5, 0.52, 0.55), Color(0.44, 0.46, 0.49), 0.35)
	Arch.border(lvl, Rect2(27.4, -29.3, 4.2, 2.6), B, 0.25, C_HAZARD, 0.7)
	Arch.border(lvl, Rect2(20.15, -25.85, 11.7, 9.7), B, 0.2, C_HAZARD, 0.7)
	Arch.paint_room(lvl, Rect2(32, -34, 10, 18), B, Color(0.55, 0.56, 0.58), Color(0.35, 0.37, 0.4), 1.2)
	Arch.paint_room(lvl, Rect2(20, -34, 12, 8), B, Color(0.6, 0.62, 0.58), Color(0.32, 0.45, 0.4), 1.0)
	Arch.paint_room(lvl, Rect2(20, -26, 12, 10), B, Color(0.52, 0.53, 0.55), Color(0.3, 0.31, 0.33), 1.2)
	var parts := {}
	var tray := Arch.part(lvl, parts, Arch.mat(C_STEEL, 0.5, 0.5))
	# (Clear of the ramp camera in the bay's north-west corner.)
	tray.box(Vector3(26.5, B + 2.86, -16.4), Vector3(10.6, 0.08, 0.4))
	tray.box(Vector3(20.4, B + 2.86, -21.5), Vector3(0.4, 0.08, 8.6))
	# Concrete beams across the ramp bay, under the yard (above any head).
	var conc := Arch.part(lvl, parts, Arch.mat(C_CONCRETE, 0.9))
	for z in [-19.0, -22.5]:
		conc.box(Vector3(26, B + 3.06, z), Vector3(11.7, 0.28, 0.4))
	# The coin vault's door: a steel surround on the bay side (a few cm proud).
	var steel := Arch.part(lvl, parts, Arch.mat(Color(0.3, 0.32, 0.35), 0.4, 0.7))
	var face := 32 - Level.WALL_T / 2.0 - 0.03
	for z in [-22.05, -19.95]:
		steel.box(Vector3(face, B + 1.55, z), Vector3(0.06, 3.1, 0.3))
	steel.box(Vector3(face, B + 3.05, -21), Vector3(0.06, 0.2, 2.4))
	Arch.emit(lvl, "BasementDressing", parts, false)  # i18n-ignore (node names)
	_stripes(lvl, Vector3(32, 0, -25.2), Vector3(32, 0, -23.2), Vector3.LEFT, B, B + 0.9)
	Arch.sign_board(lvl, Vector3(32, B, -24.2), Vector3.LEFT, 1.9, B + 1.7, VAULT_TEXT, Color(0.1, 0.1, 0.12), C_HAZARD)


# --- The yard -----------------------------------------------------------------------------

## The yard's asphalt: a painted lane from the truck gate to the bays, a hatched
## box before the garage, oil stains and manhole covers.
static func _yard(lvl: DepotLevel) -> void:
	var parts := {}
	var paint := Arch.part(lvl, parts, Arch.mat(Color(0.88, 0.86, 0.78), 0.8))
	var oil := Arch.part(lvl, parts, Arch.mat(Color(0.14, 0.14, 0.15), 0.2, 0.2))
	var iron := Arch.part(lvl, parts, Arch.mat(Color(0.2, 0.2, 0.21), 0.5, 0.5))
	var h := 0.03
	for x in [-11.6, -6.4]:
		paint.quad(Vector3(x, h, -12.5), Vector3(x + 0.15, h, -12.5), Vector3(x + 0.15, h, -1.0), Vector3(x, h, -1.0), Vector3.UP)
	for z in [-4.0, -8.0]:  # arrows up the lane
		paint.tri(Vector3(-9.6, h, z), Vector3(-8.4, h, z), Vector3(-9.0, h, z - 1.0), Vector3.UP)
		paint.quad(Vector3(-9.2, h, z), Vector3(-8.8, h, z), Vector3(-8.8, h, z + 1.0), Vector3(-9.2, h, z + 1.0), Vector3.UP)
	var rng := Arch._rng(Vector3(0, 0, -8))
	for at in [Vector3(-14, h, -10), Vector3(-3, h, -6), Vector3(9, h, -11), Vector3(-24, h, -18), Vector3(14, h, -40),
			Vector3(-30, h, -34)]:
		_stain(oil, at, 0.6 + rng.randf() * 0.6, rng)
	for at in [Vector3(-20, h, -4), Vector3(12, h, -6), Vector3(-6, h, -36)]:
		iron.cylinder(at - Vector3(0, 0.02, 0), 0.4, 0.4, 0.02, 12)
	Arch.emit(lvl, "YardMarkings", parts, false)  # i18n-ignore (node names)
	_chevrons(lvl, Rect2(-16, -13.6, 16, 0.4), 0.0)
