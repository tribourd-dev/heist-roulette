class_name MarinaArchitecture
extends RefCounted
## The Marina Yacht Club's architecture (#259, the Arch kit pass): a nautical
## club. The clubhouse gets a pitched (mansard) skirt round its roof terrace, a
## gabled cabana over the roof bar, windows, white trim, a navy-and-white
## lounge, white balustrades on the balcony and the boardwalk, and a flagpole
## with a yardarm on the deck. The boathouse gets gable fronts over its
## parapets, clapboard, big doors (slid open on the harbour side), and timber
## trusses inside. Lamp posts and bollards along the boardwalk, rope posts by
## the club's door, palms. The yacht gets a curved bow, a flared gunwale and a
## stripe on its hull, a curved windscreen and hardtop over its flybridge, a
## radar arch and her name on the transom.
##
## Gameplay stays as it was: every room, coordinate, way in and job is the
## level's own (marina_level.gd). What's solid here is placed clear of the
## ways in, the guards' posts, the spawn points, the van zone and the tool rack
## (tests/unit/test_marina_arch.gd checks it); the rest is visual only, thin at
## walking height or above 2.75 m.

const P := MarinaLevel.P
const U := MarinaLevel.U
const R := MarinaLevel.R
const WADE := MarinaLevel.WADE

## Solid pieces (unmirrored floor points): palms (trunk radius 0.22), the
## flagpole, boardwalk lamps, bollards, the rope posts' lines by the door
## ([from, to], solid 0.9 m ropes), the cabana's posts on the roof terrace.
const PALMS: Array[Vector3] = [Vector3(-36, 0, -0.8), Vector3(-16, 0, -0.8), Vector3(8, 0, -0.8), Vector3(30, 0, -0.8),
	Vector3(-44.5, 0, -31.5), Vector3(44.5, 0, -31.5)]
const FLAGPOLE := Vector3(-40, 0, -31.0)
const LAMPS: Array[Vector3] = [Vector3(-40, 0, -35.4), Vector3(-30, 0, -35.4), Vector3(-21, 0, -35.4), Vector3(-10, 0, -35.4),
	Vector3(10, 0, -35.4), Vector3(21, 0, -35.4), Vector3(30, 0, -35.4), Vector3(40, 0, -35.4)]
const BOLLARDS: Array[Vector3] = [Vector3(-17.0, 0, -35.5), Vector3(-12.6, 0, -35.5), Vector3(12.6, 0, -35.5),
	Vector3(17.0, 0, -35.5), Vector3(-25.5, 0, -35.5), Vector3(25.5, 0, -35.5)]
const ROPES := [[Vector3(-32, 0, -2.4), Vector3(-29, 0, -2.4)], [Vector3(-23, 0, -2.4), Vector3(-20, 0, -2.4)]]
const CABANA: Array[Vector3] = [Vector3(-31.3, R, -18.3), Vector3(-28.7, R, -18.3), Vector3(-31.3, R, -11.7), Vector3(-28.7, R, -11.7)]
## The yacht's bow: a solid curved hull forward of the deck's end (BOW), out
## to its stem BOW_LEN further, clear of the basin's ladder.
const BOW_LEN := 1.2

const C_WHITE := Color(0.95, 0.95, 0.93)
const C_NAVY := Color(0.1, 0.16, 0.32)
const C_ROOF := Color(0.24, 0.3, 0.38)
const C_SHINGLE := Color(0.3, 0.36, 0.42)
const C_BOARD := Color(0.42, 0.52, 0.58)
const C_GOLD := Color(0.8, 0.65, 0.25)
const C_TIMBER := Color(0.45, 0.32, 0.2)
## The yacht's name on her transom (a translation key: the Label3D translates it).
const YACHT_TEXT := "GOLDEN PARACHUTE"


static func build(lvl: MarinaLevel) -> void:
	_clubhouse(lvl)
	_balustrades(lvl)
	_deck(lvl)
	_boathouse(lvl)
	_boardwalk(lvl)
	_street(lvl)
	_yacht(lvl)
	_inside(lvl)


# --- The clubhouse -------------------------------------------------------------------------

## A mansard skirt round the roof terrace (outside its parapet, sloping down to
## the eaves, over nobody's head and short of the east stairs' upper flight: the
## club reads as pitched-roofed from the street and the water),
## a gabled cabana over the roof bar, white trim bands, windows.
static func _clubhouse(lvl: MarinaLevel) -> void:
	var parts := {}
	var slate := Arch.part(lvl, parts, Arch.mat(C_ROOF, 0.6, 0.2))
	var ridge := Arch.part(lvl, parts, Arch.mat(C_WHITE, 0.6))
	var top := R + Level.EDGE_H
	var eave := R - 0.6
	var out := 1.2
	# [from, to, outward]: the parapets' lines (not across the east stair's head).
	for seg in [[Vector3(-40, 0, -4), Vector3(-12, 0, -4), Vector3.BACK], [Vector3(-40, 0, -26), Vector3(-12, 0, -26), Vector3.FORWARD],
			[Vector3(-40, 0, -26), Vector3(-40, 0, -4), Vector3.LEFT], [Vector3(-12, 0, -26), Vector3(-12, 0, -20.8), Vector3.RIGHT],
			[Vector3(-12, 0, -10.5), Vector3(-12, 0, -4), Vector3.RIGHT]]:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var o: Vector3 = seg[2]
		var x := (b - a).normalized()
		var f := o * 0.1
		# Corners: the skirt runs out to meet its neighbour's.
		var ea := -out if _corner(a) else 0.0
		var eb := out if _corner(b) else 0.0
		var a0 := a + f
		var b0 := b + f
		var a1 := a + f + o * out + x * ea
		var b1 := b + f + o * out + x * eb
		slate.quad(Vector3(a0.x, top, a0.z), Vector3(b0.x, top, b0.z), Vector3(b1.x, eave, b1.z), Vector3(a1.x, eave, a1.z), o + Vector3.UP)
		slate.quad(Vector3(a0.x, top, a0.z), Vector3(b0.x, top, b0.z), Vector3(b1.x, eave, b1.z), Vector3(a1.x, eave, a1.z), -o - Vector3.UP)
		ridge.box((a + b) / 2.0 + x * (ea + eb) / 2.0 + o * (out + 0.06) + Vector3(0, eave - 0.1, 0), Vector3((b - a).length() + absf(ea) + eb, 0.2, 0.12),
			Basis(x, Vector3.UP, x.cross(Vector3.UP)))
	Arch.emit(lvl, "Mansard", parts)  # i18n-ignore (node names)
	# Copings on the parapets.
	for seg in [[Vector3(-40, 0, -4), Vector3(-12, 0, -4)], [Vector3(-40, 0, -26), Vector3(-12, 0, -26)], [Vector3(-40, 0, -26), Vector3(-40, 0, -4)],
			[Vector3(-12, 0, -26), Vector3(-12, 0, -14.5)], [Vector3(-12, 0, -11), Vector3(-12, 0, -4)]]:
		var along_x: bool = absf(seg[0].x - seg[1].x) > 1.0
		Arch.band(lvl, seg[0], seg[1], Vector3.BACK if along_x else Vector3.RIGHT, top, top + 0.08, 0.3, C_WHITE, -0.15, false)
	# The cabana over the roof bar: four posts (solid) and a gable roof above any
	# head (on the loungers beside it too, 0.5 m).
	for p in CABANA:
		Arch.post(lvl, p, 0.08, 3.3, C_WHITE)
	Arch.gable_roof(lvl, AABB(Vector3(-31.4, R + 3.3, -18.4), Vector3(2.8, 1, 6.8)), 1.0, false, 0.3, Color(0.75, 0.6, 0.4), C_WHITE)
	# White trim: a string course at the first floor, the plinth.
	# (Only where a wall stands: never across a doorway.)
	var lines := [[Vector3(-40, 0, -4), Vector3.RIGHT, 28.0, Vector3.BACK], [Vector3(-40, 0, -26), Vector3.RIGHT, 28.0, Vector3.FORWARD],
		[Vector3(-40, 0, -26), Vector3.BACK, 22.0, Vector3.LEFT], [Vector3(-12, 0, -26), Vector3.BACK, 22.0, Vector3.RIGHT]]
	var low := Arch.wall_boxes(lvl, 0.0)
	var high := Arch.wall_boxes(lvl, U)
	for l: Array in lines:
		_trim(lvl, l, Arch.wall_runs(high, l[0], l[1], l[2], U + 1.0, U + 2.0), U - 0.2, U + 0.05, 0.08, C_WHITE)
		_trim(lvl, l, Arch.wall_runs(low, l[0], l[1], l[2], 1.0, 2.0), 0.0, 0.4, 0.03, C_NAVY)
	# Windows: arched upstairs on the street and the lane (out of reach), flat
	# ones at walking height (the ground floor, the balcony).
	var wp := {}
	for x in [-36.5, -32.5, -20.0, -16.0]:
		_flat_window(lvl, wp, Vector3(x, 0, -4), Vector3.BACK, 1.4, 1.5, 0.9)
	for x in [-37.0, -33.0, -29.0, -23.0, -19.0, -14.0]:  # (the balcony door: x -16.9..-15.1)
		_flat_window(lvl, wp, Vector3(x, U, -26), Vector3.FORWARD, 1.3, 1.4, 0.9)
	for x in [-38.0, -33.0, -24.0, -16.0]:
		_flat_window(lvl, wp, Vector3(x, 0, -26), Vector3.FORWARD, 1.3, 1.4, 0.9)
	for z in [-8.0, -12.0, -21.0]:
		_flat_window(lvl, wp, Vector3(-40, 0, z), Vector3.LEFT, 1.3, 1.4, 0.9)
	Arch.emit(lvl, "Window", wp, false)  # i18n-ignore (node names)
	for x in [-37.0, -33.0, -29.0, -23.0, -19.0, -15.0]:
		Arch.window(lvl, Vector3(x, U, -4), Vector3.BACK, 1.2, 1.4, 1.0, true, C_NAVY, Color(0.2, 0.28, 0.36), C_WHITE)
	for z in [-8.0, -12.0, -20.0]:
		Arch.window(lvl, Vector3(-40, U, z), Vector3.LEFT, 1.2, 1.4, 1.0, true, C_NAVY, Color(0.2, 0.28, 0.36), C_WHITE)


## A band from y0 to y1, `depth` proud of a wall line's face, over each of
## `runs` (Arch.wall_runs along the line `l`: [start, dir, length, out]).
static func _trim(lvl: Level, l: Array, runs: Array, y0: float, y1: float, depth: float, color: Color) -> void:
	for run: Array in runs:
		var a: Vector3 = (l[0] as Vector3) + (l[1] as Vector3) * float(run[0])
		var b: Vector3 = (l[0] as Vector3) + (l[1] as Vector3) * float(run[1])
		Arch.band(lvl, a, b, l[3], y0, y1, depth, color)


## The z spans from `hi` down to `lo` left after removing `cuts` ([hi, lo] each).
static func _cut(hi: float, lo: float, cuts: Array) -> Array:
	var out: Array = [[hi, lo]]
	for c: Array in cuts:
		var next: Array = []
		for r: Array in out:
			if c[1] >= r[0] or c[0] <= r[1]:
				next.append(r)
				continue
			if c[0] < r[0]:
				next.append([r[0], c[0]])
			if c[1] > r[1]:
				next.append([c[1], r[1]])
		out = next
	return out


## Is floor point `p` an outside corner of the clubhouse's roof?
static func _corner(p: Vector3) -> bool:
	return (absf(p.x + 40) < 0.1 or absf(p.x + 12) < 0.1) and (absf(p.z + 4) < 0.1 or absf(p.z + 26) < 0.1)


## A flat window flush with a wall's face (nothing more than 0.08 m proud):
## glass, a frame, a mullion and a sill.
static func _flat_window(lvl: Level, parts: Dictionary, at: Vector3, out: Vector3, w: float, h: float, sill: float) -> void:
	var fr := Arch.part(lvl, parts, Arch.mat(C_WHITE, 0.5))
	var gl := Arch.part(lvl, parts, Arch.glass(Color(0.2, 0.28, 0.36)))
	var o := out.normalized()
	var x := Arch._along(o)
	var basis := Arch._face_basis(x, o)
	var c := at + o * (Level.WALL_T / 2.0)
	var y := sill + h / 2.0
	gl.box(c + o * 0.01 + Vector3(0, y, 0), Vector3(w, h, 0.02), basis)
	for s: float in [-1.0, 1.0]:
		fr.box(c + x * s * (w / 2.0 + 0.04) + o * 0.03 + Vector3(0, y, 0), Vector3(0.08, h + 0.16, 0.06), basis)
		fr.box(c + o * 0.03 + Vector3(0, y + s * (h / 2.0 + 0.04), 0), Vector3(w + 0.16, 0.08, 0.06), basis)
	fr.box(c + o * 0.025 + Vector3(0, y, 0), Vector3(0.05, h, 0.05), basis)
	fr.box(c + o * 0.025 + Vector3(0, y + h * 0.15, 0), Vector3(w, 0.05, 0.05), basis)


# --- Balustrades and the deck -----------------------------------------------------------------

## White balustrades on the balcony's rails and the boardwalk's water edge (read
## from the level's railings, so every gangway layout fits): a cap, a bottom
## rail and balusters, a centimetre or two proud of the steel rail.
static func _balustrades(lvl: MarinaLevel) -> void:
	var parts := {}
	var white := Arch.part(lvl, parts, Arch.mat(C_WHITE, 0.5))
	for r in railings(lvl):
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var x := (b - a).normalized()
		var basis := Basis(x, Vector3.UP, x.cross(Vector3.UP))
		var length := (b - a).length()
		white.box((a + b) / 2.0 + Vector3(0, Level.EDGE_H + 0.03, 0), Vector3(length, 0.06, 0.2), basis)
		white.box((a + b) / 2.0 + Vector3(0, 0.08, 0), Vector3(length, 0.1, 0.15), basis)
		var n := maxi(1, floori(length / 0.22))
		for i in n:
			var p := a + x * (i + 0.5) * length / n
			white.box(p + Vector3(0, Level.EDGE_H / 2.0 + 0.05, 0), Vector3(0.05, Level.EDGE_H - 0.1, 0.15), basis)
	Arch.emit(lvl, "Balustrade", parts, false)  # i18n-ignore (node names)


## The railings that get balustrades, as [from, to] floor points (unmirrored):
## the balcony over the members' terrace and the boardwalk's water edge.
static func railings(lvl: Level) -> Array:
	var out := []
	for body in lvl._nav.get_children():
		if not (body is StaticBody3D and str(body.name).begins_with("Railing")):  # i18n-ignore (node names)
			continue
		var shape := (body.get_child(0) as CollisionShape3D).shape as BoxShape3D
		if shape == null:
			continue
		var c := lvl._m((body as Node3D).position)
		var floor_y := c.y - Level.EDGE_H / 2.0
		var balcony := absf(floor_y - U) < 0.1 and c.z > -29.7 and c.z < -20.0 and c.x < -8.0
		var edge := absf(floor_y) < 0.1 and absf(c.z - MarinaLevel.QUAY_N) < 0.1
		if not (balcony or edge):
			continue
		var s := shape.size
		var half := Vector3(s.x / 2.0, 0, 0) if s.x > s.z else Vector3(0, 0, s.z / 2.0)
		out.append([Vector3(c.x, floor_y, c.z) - half, Vector3(c.x, floor_y, c.z) + half])
	return out


## The flagpole on the deck (solid), its yardarm and gaff, the club's burgee and
## a string of signal flags (all above any head).
static func _deck(lvl: MarinaLevel) -> void:
	var f := FLAGPOLE
	Arch.post(lvl, f, 0.09, 9.0, C_WHITE)
	var parts := {}
	var white := Arch.part(lvl, parts, Arch.mat(C_WHITE, 0.5))
	var navy := Arch.part(lvl, parts, Arch.mat(C_NAVY, 0.8))
	var red := Arch.part(lvl, parts, Arch.mat(Color(0.75, 0.12, 0.12), 0.8))
	var yellow := Arch.part(lvl, parts, Arch.mat(Color(0.95, 0.8, 0.15), 0.8))
	white.box(f + Vector3(0, 6.5, 0), Vector3(3.0, 0.08, 0.08))  # the yardarm
	white.cylinder(f + Vector3(0, 9.0, 0), 0.14, 0.14, 0.16, 8)  # the truck
	# The burgee: a navy pennant at the top.
	navy.tri(f + Vector3(0.1, 8.9, 0), f + Vector3(0.1, 8.1, 0), f + Vector3(1.8, 8.5, 0), Vector3.BACK)
	navy.tri(f + Vector3(0.1, 8.9, 0), f + Vector3(0.1, 8.1, 0), f + Vector3(1.8, 8.5, 0), Vector3.FORWARD)
	# Signal flags hanging from the yardarm's ends.
	var cols := [red, yellow, navy, red, yellow]
	for s: float in [-1.0, 1.0]:
		for k in 5:
			var p := f + Vector3(s * (1.45 - k * 0.12), 6.35 - k * 0.55, 0)
			(cols[k] as Arch.Buf).box(p, Vector3(0.36, 0.36, 0.01))
	Arch.emit(lvl, "Flagpole", parts, false)  # i18n-ignore (node names)


# --- The boathouse -----------------------------------------------------------------------------

## Weathered blue clapboard, gable fronts over the parapet on the street and
## the harbour, big doors: a pair painted shut on the street side, two leaves
## slid open beside the harbour doors; timber trusses inside.
static func _boathouse(lvl: MarinaLevel) -> void:
	var lines := [
		[Vector3(18, 0, -4), Vector3.RIGHT, 22.0, Vector3.BACK],
		[Vector3(18, 0, -28), Vector3.RIGHT, 22.0, Vector3.FORWARD],
		[Vector3(18, 0, -28), Vector3.BACK, 24.0, Vector3.LEFT],
		[Vector3(40, 0, -28), Vector3.BACK, 24.0, Vector3.RIGHT],
	]
	var low := Arch.wall_boxes(lvl, 0.0)
	var high := Arch.wall_boxes(lvl, U)
	var parts := {}
	var line := Arch.part(lvl, parts, Arch.mat(C_BOARD.darkened(0.35), 0.9))
	for l: Array in lines:
		for band: Array in [[low, 0.0, Level.WALL_H], [high, U - 0.2, U + Level.WALL_H]]:
			var runs := Arch.wall_runs(band[0], l[0], l[1], l[2], band[1], band[2])
			Arch._paint_runs(lvl, parts, l, runs, 0.0, C_BOARD, Color(0, 0, 0, 0), 0.0, 0.9)
			for run: Array in runs:
				var o: Vector3 = l[3]
				var face: float = (run[4] if o.x + o.z > 0.0 else run[3]) + (o.x + o.z) * 0.012
				for iv: Vector2 in run[2]:
					var y := iv.x + 0.3
					while y < iv.y - 0.05:
						var p0 := _on_face(l, run[0], face)
						var p1 := _on_face(l, run[1], face)
						line.quad(p0 + Vector3(0, y, 0), p1 + Vector3(0, y, 0), p1 + Vector3(0, y + 0.03, 0), p0 + Vector3(0, y + 0.03, 0), o)
						y += 0.3
	Arch.emit(lvl, "Clapboard", parts, false)  # i18n-ignore (node names)
	# Gable fronts over the parapet (south) and the barrier (north): thin, in
	# the wall's plane, so nobody on the roof walks into them.
	var gp := {}
	var gable := Arch.part(lvl, gp, Arch.mat(C_BOARD, 0.9))
	var trim := Arch.part(lvl, gp, Arch.mat(C_WHITE, 0.6))
	for z: float in [-4.0, -28.0]:
		var y0 := R + Level.EDGE_H
		var apex := Vector3(29, y0 + 2.4, z)
		for s: float in [-1.0, 1.0]:
			gable.tri(Vector3(18, y0, z + s * 0.06), Vector3(40, y0, z + s * 0.06), apex + Vector3(0, 0, s * 0.06), Vector3(0, 0, s))
		gable.quad(Vector3(18, y0, z - 0.06), Vector3(40, y0, z - 0.06), Vector3(40, y0, z + 0.06), Vector3(18, y0, z + 0.06), Vector3.DOWN)
		for e: Vector3 in [Vector3(18, y0, z), Vector3(40, y0, z)]:
			var mid := (e + apex) / 2.0
			var d := apex - e
			trim.box(mid + Vector3(0, 0.08, 0), Vector3(d.length() + 0.3, 0.16, 0.14), Basis(Vector3.BACK, atan2(d.y, d.x)))
		trim.box(apex + Vector3(0, -0.9, 0), Vector3(1.0, 1.0, 0.16), Basis(Vector3.BACK, PI / 4))  # the gable's vent
		gable.box(apex + Vector3(0, -0.9, 0), Vector3(0.75, 0.75, 0.18), Basis(Vector3.BACK, PI / 4))
	Arch.emit(lvl, "GableFront", gp)  # i18n-ignore (node names)
	# The big doors: painted on the street side, slid open on the harbour side.
	var dp := {}
	var door := Arch.part(lvl, dp, Arch.mat(Color(0.6, 0.18, 0.15), 0.8))
	var brace := Arch.part(lvl, dp, Arch.mat(C_WHITE, 0.6))
	var fs := Level.WALL_T / 2.0
	for leaf in [[25.0, -4.0 + fs + 0.02, 1.0], [33.0, -4.0 + fs + 0.02, 1.0], [25.0, -28.0 - fs - 0.03, -1.0], [33.0, -28.0 - fs - 0.03, -1.0]]:
		var c := Vector3(leaf[0], 1.6, leaf[1])
		var w := 3.6
		door.box(c, Vector3(w, 3.2, 0.03))
		var o := Vector3(0, 0, leaf[2] * 0.02)
		for dy in [-1.5, 1.5]:
			brace.box(c + o + Vector3(0, dy, 0), Vector3(w, 0.15, 0.02))
		for dx in [-1.7, 1.7]:
			brace.box(c + o + Vector3(dx, 0, 0), Vector3(0.15, 3.2, 0.02))
		brace.box(c + o, Vector3(sqrt(w * w + 9.0) - 0.2, 0.15, 0.02), Basis(Vector3.BACK, atan2(3.0, w)))
	brace.box(Vector3(29, 3.35, -28.0 - fs - 0.05), Vector3(12.0, 0.12, 0.06))  # the harbour doors' track
	Arch.emit(lvl, "BigDoors", dp, false)  # i18n-ignore (node names)
	# Inside: timber trusses under the roof (over every head in the loft), clear
	# of the skylight (x 28..30).
	var top := R - 0.2
	for x in [21.5, 25.5, 33.0, 37.0]:
		var tp := {}
		var timber := Arch.part(lvl, tp, Arch.mat(C_TIMBER, 0.85))
		timber.box(Vector3(x, top - 0.07, -16), Vector3(0.18, 0.14, 23.7))
		timber.box(Vector3(x, top - 0.6, -16), Vector3(0.18, 0.14, 23.7))
		var z := -27.5
		while z < -4.5:
			timber.box(Vector3(x, top - 0.33, z), Vector3(0.1, 0.5, 0.1))
			z += 2.0
		Arch.emit(lvl, "Trusses", tp, false)  # i18n-ignore (node names)


## The floor point `t` along wall line `l`, on the face at `face` (across).
static func _on_face(l: Array, t: float, face: float) -> Vector3:
	var p: Vector3 = (l[0] as Vector3) + (l[1] as Vector3) * t
	var out: Vector3 = l[3]
	if absf(out.z) > 0.5:
		p.z = face
	else:
		p.x = face
	return Vector3(p.x, 0, p.z)


# --- The boardwalk and the street ---------------------------------------------------------------

## Lamp posts along the boardwalk's water edge, mooring bollards at the pier
## heads and either side of the passerelle.
static func _boardwalk(lvl: MarinaLevel) -> void:
	for l in LAMPS:
		Arch.lamp_post(lvl, l, 3.8, C_NAVY, Color(1.0, 0.92, 0.7))
	for b in BOLLARDS:
		_bollard(lvl, b)


## A cast-iron mooring bollard on floor point `at` (solid, 0.6 m).
static func _bollard(lvl: Level, at: Vector3) -> void:
	var parts := {}
	var iron := Arch.part(lvl, parts, Arch.mat(Color(0.12, 0.13, 0.14), 0.5, 0.5))
	iron.cylinder(at, 0.2, 0.16, 0.45, 10)
	iron.cylinder(at + Vector3(0, 0.45, 0), 0.24, 0.24, 0.12, 10)
	var shape := CylinderShape3D.new()
	shape.radius = 0.24
	shape.height = 0.6
	var body := Arch._solid(lvl, "Bollard", Transform3D(Basis(), lvl._m(at + Vector3(0, 0.3, 0))), shape)  # i18n-ignore (node names)
	for mi in Arch.emit(lvl, "Mesh", parts, true, body):  # i18n-ignore (node names)
		mi.transform = body.transform.affine_inverse()


## Palms along the street and the boardwalk's ends, rope posts and ropes by the
## club's door (solid, 0.9 m), a pavement along the frontage.
static func _street(lvl: MarinaLevel) -> void:
	Arch.pavement(lvl, Rect2(-46, -4, 92, 3.6), 0.0, 0.025, Color(0.7, 0.68, 0.62))
	Arch.kerb(lvl, Vector3(-46, 0, -0.4), Vector3(-3.2, 0, -0.4), Vector3.BACK)
	Arch.kerb(lvl, Vector3(3.2, 0, -0.4), Vector3(46, 0, -0.4), Vector3.BACK)
	for p in PALMS:
		_palm(lvl, p)
	for r: Array in ROPES:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var parts := {}
		var brass := Arch.part(lvl, parts, Arch.mat(C_GOLD, 0.35, 0.7))
		var rope := Arch.part(lvl, parts, Arch.mat(Color(0.75, 0.65, 0.45), 0.9))
		var n := 3
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			brass.cylinder(p, 0.14, 0.14, 0.05, 10)
			brass.cylinder(p, 0.04, 0.04, 0.95, 8)
			brass.cylinder(p + Vector3(0, 0.95, 0), 0.07, 0.03, 0.08, 8)
			if i < n:
				var q := a.lerp(b, float(i + 1) / n)
				for k in 6:
					var u0 := k / 6.0
					var u1 := (k + 1) / 6.0
					var s0 := p.lerp(q, u0) + Vector3(0, 0.85 - sin(u0 * PI) * 0.18, 0)
					var s1 := p.lerp(q, u1) + Vector3(0, 0.85 - sin(u1 * PI) * 0.18, 0)
					var d := (s1 - s0).normalized()
					var side := d.cross(Vector3.UP).normalized()
					rope.box((s0 + s1) / 2.0, Vector3(s0.distance_to(s1) + 0.02, 0.05, 0.05), Basis(d, side.cross(d), side))
		var flat := b - a
		var shape := BoxShape3D.new()
		shape.size = Vector3(flat.length() + 0.28, 0.95, 0.28)
		var body := Arch._solid(lvl, "RopeLine", Transform3D(Arch._solid_basis(lvl, flat), lvl._m((a + b) / 2.0 + Vector3(0, 0.475, 0))), shape)  # i18n-ignore (node names)
		for mi in Arch.emit(lvl, "Mesh", parts, true, body):  # i18n-ignore (node names)
			mi.transform = body.transform.affine_inverse()


## A palm on floor point `at`: a leaning, ringed trunk (solid at its foot) and a
## crown of drooping fronds, all of it above 2.75 m but the trunk.
static func _palm(lvl: Level, at: Vector3) -> void:
	var rng := Arch._rng(at)
	var parts := {}
	var bark := Arch.part(lvl, parts, Arch.mat(Color(0.5, 0.4, 0.3), 0.95))
	var ring := Arch.part(lvl, parts, Arch.mat(Color(0.4, 0.32, 0.24), 0.95))
	var leaf := Arch.part(lvl, parts, Arch.mat(Color(0.25, 0.45, 0.2), 0.85))
	# (Never towards the buildings north of the street palms: fronds stay outside.)
	var lean := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(0.0, 0.4))
	var h := rng.randf_range(5.5, 6.5)
	var segs := 7
	var prev := at
	for i in segs:
		var t := float(i + 1) / segs
		var p := at + Vector3(0, h * t, 0) + lean * t * t
		var r0 := 0.2 - 0.06 * float(i) / segs
		bark.cylinder(prev, r0, r0 - 0.01, p.y - prev.y, 7, false)
		ring.cylinder(prev + Vector3(0, (p.y - prev.y) * 0.9, 0), r0 + 0.02, r0 + 0.02, 0.06, 7, false)
		prev = Vector3(p.x, p.y, p.z)
	var crown := prev
	for k in 9:
		var a := TAU * k / 9 + rng.randf() * 0.3
		var d := Vector3(cos(a), 0, sin(a))
		var side := d.cross(Vector3.UP) * 0.35
		var mid := crown + d * 1.3 + Vector3(0, 0.25, 0)
		var tip := crown + d * 2.6 + Vector3(0, -0.9, 0)
		leaf.tri(crown, mid + side, mid - side, Vector3.UP)
		leaf.tri(mid + side, tip, mid - side, Vector3.UP)
		leaf.tri(crown, mid + side, mid - side, Vector3.DOWN)
		leaf.tri(mid + side, tip, mid - side, Vector3.DOWN)
	var shape := CylinderShape3D.new()
	shape.radius = 0.22
	shape.height = 2.4
	var body := Arch._solid(lvl, "Palm", Transform3D(Basis(), lvl._m(at + Vector3(0, 1.2, 0))), shape)  # i18n-ignore (node names)
	for mi in Arch.emit(lvl, "Mesh", parts, true, body):  # i18n-ignore (node names)
		mi.transform = body.transform.affine_inverse()


# --- The yacht ----------------------------------------------------------------------------------

## The Golden Parachute: a curved bow (solid, short of the basin's ladder), a
## flared gunwale and gold sheer line on her hull, a curved windscreen and
## hardtop over the flybridge with a radar arch, her name on the transom.
static func _yacht(lvl: MarinaLevel) -> void:
	var xc := lvl.yacht_x()
	var hb := MarinaLevel.HALF_BEAM
	var bow := MarinaLevel.BOW
	var stern := MarinaLevel.STERN
	var parts := {}
	var hull := Arch.part(lvl, parts, Arch.mat(Color(0.94, 0.94, 0.92), 0.35, 0.1))
	var navy := Arch.part(lvl, parts, Arch.mat(C_NAVY, 0.5, 0.1))
	var teak := Arch.part(lvl, parts, Arch.mat(MarinaLevel.C_TEAK, 0.8))
	var gold := Arch.part(lvl, parts, Arch.mat(C_GOLD, 0.35, 0.7))
	# The bow: an elliptical plan from the deck's end to the stem, white topsides
	# over the navy boot top, a teak foredeck at main-deck height.
	var n := 10
	var lo := -4.45
	var hi := 0.0
	var pts: Array[Vector3] = []
	for i in n + 1:
		var a := PI * i / n
		pts.append(Vector3(xc - cos(a) * hb, 0, bow - sin(a) * BOW_LEN))
	for i in n:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var o := Vector3((p0.x + p1.x) / 2.0 - xc, 0, (p0.z + p1.z) / 2.0 - bow)
		hull.quad(Vector3(p0.x, P - 0.2, p0.z), Vector3(p1.x, P - 0.2, p1.z), Vector3(p1.x, hi, p1.z), Vector3(p0.x, hi, p0.z), o)
		navy.quad(Vector3(p0.x, lo, p0.z), Vector3(p1.x, lo, p1.z), Vector3(p1.x, P - 0.2, p1.z), Vector3(p0.x, P - 0.2, p0.z), o)
		teak.tri(Vector3(xc, hi, bow), Vector3(p0.x, hi, p0.z), Vector3(p1.x, hi, p1.z), Vector3.UP)
		gold.quad(Vector3(p0.x, -0.9, p0.z) + o.normalized() * 0.01, Vector3(p1.x, -0.9, p1.z) + o.normalized() * 0.01,
			Vector3(p1.x, -0.75, p1.z) + o.normalized() * 0.01, Vector3(p0.x, -0.75, p0.z) + o.normalized() * 0.01, o)
	# Her topsides along the cabins: the gold sheer line, a navy boot top over
	# the keel, and the gunwale flaring out above any head on the pier.
	for s: float in [-1.0, 1.0]:
		var x := xc + s * (MarinaLevel.HULL + Level.WALL_T / 2.0)
		var o := Vector3(s, 0, 0)
		# (Open over the crew door and beside the side gangway's stair and landing.)
		var cuts: Array = []
		if s == lvl.side():
			cuts.append([MarinaLevel.CREW_DOOR_Z + 0.9, MarinaLevel.CREW_DOOR_Z - 0.9])
			if lvl.gangway() == 1:
				cuts.append([-49.9, -58.6])
		for r: Array in _cut(stern, bow, cuts):
			var z0: float = r[0]
			var z1: float = r[1]
			gold.quad(Vector3(x + s * 0.01, -0.9, z0), Vector3(x + s * 0.01, -0.9, z1), Vector3(x + s * 0.01, -0.75, z1),
				Vector3(x + s * 0.01, -0.75, z0), o)
			hull.quad(Vector3(x, -0.95, z0), Vector3(x, -0.95, z1), Vector3(x + s * 0.3, 0.15, z1), Vector3(x + s * 0.3, 0.15, z0), o + Vector3(0, 0.3, 0))
			hull.quad(Vector3(x + s * 0.3, 0.15, z0), Vector3(x + s * 0.3, 0.15, z1), Vector3(x - s * 0.1, 0.15, z1), Vector3(x - s * 0.1, 0.15, z0), Vector3.UP)
	Arch.emit(lvl, "Hull", parts)  # i18n-ignore (node names)
	# The bow is solid (waders don't walk through it): its outline, deck to water.
	var hull_pts := PackedVector3Array()
	for p in pts:
		for y in [WADE, hi]:
			hull_pts.append(lvl._m(Vector3(p.x, y, p.z)) - lvl._m(Vector3(xc, 0, bow)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = hull_pts
	Arch._solid(lvl, "Bow", Transform3D(Basis(), lvl._m(Vector3(xc, 0, bow))), shape)  # i18n-ignore (node names)
	# The flybridge: a curved windscreen ahead of the wheelhouse and a curved
	# hardtop over the sun deck (both above any head up there), a radar arch.
	var fp := {}
	var glass := Arch.part(lvl, fp, Arch.glass(Color(0.15, 0.22, 0.3)))
	var white := Arch.part(lvl, fp, Arch.mat(C_WHITE, 0.4, 0.1))
	var sf := MarinaLevel.SALON_FWD
	var sa := MarinaLevel.SALON_AFT
	var k := 10
	for i in k:
		var a0 := PI * i / k
		var a1 := PI * (i + 1) / k
		var w0 := Vector3(xc - cos(a0) * 3.1, 0, sf - 0.15 - sin(a0) * 1.0)
		var w1 := Vector3(xc - cos(a1) * 3.1, 0, sf - 0.15 - sin(a1) * 1.0)
		var o := Vector3((w0.x + w1.x) / 2.0 - xc, 0.0, (w0.z + w1.z) / 2.0 - sf)
		glass.quad(Vector3(w0.x, U + 1.6, w0.z), Vector3(w1.x, U + 1.6, w1.z), Vector3(w1.x, U + 3.0, w1.z), Vector3(w0.x, U + 3.0, w0.z), o)
		white.quad(Vector3(w0.x, U + 0.2, w0.z), Vector3(w1.x, U + 0.2, w1.z), Vector3(w1.x, U + 1.6, w1.z), Vector3(w0.x, U + 1.6, w0.z), o)
		white.tri(Vector3(xc, U + 0.2, sf - 0.15), Vector3(w0.x, U + 0.2, w0.z), Vector3(w1.x, U + 0.2, w1.z), Vector3.DOWN)
		white.tri(Vector3(xc, U + 3.0, sf - 0.15), Vector3(w0.x, U + 3.0, w0.z), Vector3(w1.x, U + 3.0, w1.z), Vector3.UP)
	Arch.emit(lvl, "Flybridge", fp)  # i18n-ignore (node names)
	# The hardtop: a shallow arched roof from the wheelhouse back over the sun deck.
	var hp := {}
	white = Arch.part(lvl, hp, Arch.mat(C_WHITE, 0.4, 0.1))
	# (High enough over the jacuzzi's rim, 0.8 m, that a jump from it doesn't reach.)
	var top := U + 3.65
	var m := 8
	for i in m:
		var u0 := -3.4 + 6.8 * i / m
		var u1 := -3.4 + 6.8 * (i + 1) / m
		var y0 := top + 0.35 * cos(u0 / 3.4 * PI / 2.0)
		var y1 := top + 0.35 * cos(u1 / 3.4 * PI / 2.0)
		white.quad(Vector3(xc + u0, y0, -52.0), Vector3(xc + u1, y1, -52.0), Vector3(xc + u1, y1, sa), Vector3(xc + u0, y0, sa), Vector3.UP)
		white.quad(Vector3(xc + u0, y0 - 0.08, -52.0), Vector3(xc + u1, y1 - 0.08, -52.0), Vector3(xc + u1, y1 - 0.08, sa),
			Vector3(xc + u0, y0 - 0.08, sa), Vector3.DOWN)
	# The radar arch on the wheelhouse's roof.
	for s: float in [-1.0, 1.0]:
		var foot := U + Level.WALL_H + 0.2  # the wheelhouse's roof
		white.box(Vector3(xc + s * 1.2, (foot + top + 1.55) / 2.0, -56), Vector3(0.18, top + 1.55 - foot, 0.5), Basis(Vector3.BACK, -s * 0.25))
	white.box(Vector3(xc, top + 1.55, -56), Vector3(2.0, 0.2, 0.6))
	Arch.emit(lvl, "Hardtop", hp)  # i18n-ignore (node names)
	# Its struts aft: on the sun deck's rails, over their footprint.
	var sp := {}
	var strut := Arch.part(lvl, sp, Arch.mat(C_WHITE, 0.4, 0.1))
	for s: float in [-1.0, 1.0]:
		var under := top - 0.06  # the arch's underside out at x ±3.3
		strut.box(Vector3(xc + s * 3.3, (U + Level.EDGE_H + under) / 2.0, sa - 0.1), Vector3(0.08, under - U - Level.EDGE_H, 0.08))
	Arch.emit(lvl, "Strut", sp)  # i18n-ignore (node names)
	Arch.sign_board(lvl, Vector3(xc, P, -38.0), Vector3.BACK, 4.2, -2.2, YACHT_TEXT, C_NAVY, C_GOLD)


# --- Inside -------------------------------------------------------------------------------------

## The lounge in navy and white (a checker floor, panelling), the members' wing
## in racing green over wood, the upstairs offices, the boathouse's workshop.
static func _inside(lvl: MarinaLevel) -> void:
	Arch.checker(lvl, Rect2(-39.85, -13.85, 27.7, 9.7), 0.0, 0.8, Color(0.92, 0.9, 0.85), Color(0.14, 0.2, 0.36), 0.35)
	Arch.border(lvl, Rect2(-39.85, -13.85, 27.7, 9.7), 0.0, 0.4, Color(0.55, 0.4, 0.25), 0.5)
	Arch.rug(lvl, Rect2(-36, -23.5, 8, 7), 0.0, Color(0.5, 0.12, 0.15), C_GOLD)
	Arch.rug(lvl, Rect2(-37, -11, 22, 2.4), U, C_NAVY, C_GOLD)
	Arch.paint_room(lvl, Rect2(-40, -14, 28, 10), 0.0, Color(0.92, 0.9, 0.84), C_NAVY, 1.1)
	Arch.paint_room(lvl, Rect2(-40, -26, 28, 12), 0.0, Color(0.25, 0.38, 0.3), Color(0.38, 0.24, 0.14), 1.1)
	Arch.paint_room(lvl, Rect2(-40, -14, 28, 10), U, Color(0.85, 0.82, 0.74), Color(0.38, 0.24, 0.14), 1.0)
	Arch.paint_room(lvl, Rect2(-34, -26, 10, 12), U, Color(0.55, 0.62, 0.7), Color(0.38, 0.24, 0.14), 1.0)
	Arch.paint_room(lvl, Rect2(-24, -26, 12, 12), U, Color(0.75, 0.72, 0.62), C_NAVY, 1.0)
	Arch.paint_room(lvl, Rect2(18, -28, 22, 24), 0.0, Color(0.7, 0.66, 0.58), C_TIMBER, 1.2)
