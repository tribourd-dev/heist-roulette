class_name GBOutdoors
extends RefCounted
## The Grand Bank's outdoors (stage 1, #351; spec D14, "Lanes"): the
## neighbours' blank walls that close the west alley, the east lane and the back
## lane; the scaffolding up the alley to the west terrace (link 19, `reno`
## option 0); the fire escape up the east lane past the control room's door
## and window to the east terrace (link 20); and the subway kiosk's shelter
## over the tunnel's stairs. Their gates are GBWaysIn's.
##
## Stage 2b (#373): the Bullion Yard outside the angled side (a 2.4 m railing on
## the old block line, a carriage gateway from the east lane), the fire escape's
## gangway across the yard to the angled parapet, and the courts' clutter.

const C_SCAFFOLD := Color(0.5, 0.45, 0.32)
const C_IRON := Color(0.22, 0.24, 0.26)
const C_NEIGHBOUR := Color(0.46, 0.38, 0.34)
const FLIGHT_W := 1.8
const SLAB_T := 0.2

## The scaffolding (spec: "two flights and a landing"): up north along the
## alley to a landing at the first floor's height, then back south to the top
## landing at the terrace's parapet gap (-28, -35).
const SCAFFOLD_LOW := {"low": Vector3(-33, 0, -36), "high": Vector3(-33, 3.7, -42)}
const SCAFFOLD_HIGH := {"low": Vector3(-30.6, 3.7, -42), "high": Vector3(-30.6, 7.4, -36)}
const SCAFFOLD_MID := Rect2(-34, -44, 4.4, 2)  # at 3.7
const SCAFFOLD_TOP := Rect2(-32, -36, 3.85, 2)  # at 7.4
## The fire escape: the bottom flight from the lane up to the landing at the
## control room (its door (28, -18) and window (28, -21)), then on up to the
## east terrace's parapet gap (28, -29.5).
const ESCAPE_LOW := {"low": Vector3(31, 0, -9.5), "high": Vector3(31, 3.7, -15.5)}
const ESCAPE_HIGH := {"low": Vector3(31, 3.7, -22.5), "high": Vector3(31, 7.4, -28.5)}
const ESCAPE_MID := Rect2(28.15, -22.5, 4.35, 7)  # at 3.7
const ESCAPE_TOP := Rect2(28.15, -30.5, 4.35, 2)  # at 7.4
## Neighbouring buildings: blank walls two storeys high on the lanes' far sides,
## running on across the street to the ground's south edge, so the map is closed.
const NEIGHBOURS := [Rect2(-34.3, -54.3, 0.3, 74.3), Rect2(36, -54.3, 0.3, 74.3), Rect2(-34.3, -54.3, 70.6, 0.3)]
## The Bullion Yard's railing (stage 2b): on the old block line, 2.4 m (out of a
## jump's reach), with the carriage gateway at z -39..-33.
const YARD_RAIL_H := 2.4
const YARD_RAILS := [[Vector3(28, 0, -21), Vector3(28, 0, -33)], [Vector3(28, 0, -39), Vector3(28, 0, -48)],
	[Vector3(28, 0, -48), Vector3(19.3, 0, -48)]]
## The gangway from the fire escape's top landing to the gap in the angled parapet (at 7.4).
const GANGWAY := Rect2(24.9, -30.4, 3.25, 1.8)


static func build(lvl: Level) -> void:
	var body := StaticBody3D.new()
	body.name = "ShellOutdoors"
	lvl._nav.add_child(body, true)
	for n: Rect2 in NEIGHBOURS:
		var c := n.get_center()
		for k in [0, 1]:
			GBShell._k = k
			GBShell.add_box(lvl, body, Vector3(c.x, Storey.y(k) + Storey.HEIGHT / 2.0, c.y), Vector3(n.size.x, Storey.HEIGHT, n.size.y), C_NEIGHBOUR)
	_scaffolding(lvl, body)
	_fire_escape(lvl, body)
	_kiosk(lvl)
	_yard(lvl, body)
	_courts(lvl)


static func _scaffolding(lvl: Level, body: StaticBody3D) -> void:
	_flight(lvl, body, "ScaffoldLow", SCAFFOLD_LOW, C_SCAFFOLD, [1.0])  # the west side is the neighbour's wall
	_flight(lvl, body, "ScaffoldHigh", SCAFFOLD_HIGH, C_SCAFFOLD, [-1.0, 1.0])
	_landing(lvl, body, SCAFFOLD_MID, 1, C_SCAFFOLD)
	_landing(lvl, body, SCAFFOLD_TOP, 2, C_SCAFFOLD)
	var m := SCAFFOLD_MID
	var t := SCAFFOLD_TOP
	var lo := _span(SCAFFOLD_LOW.low.x)
	var hi := _span(SCAFFOLD_HIGH.low.x)
	# The mid landing: round its edges, except where the flights meet it.
	_rail(lvl, body, 1, "z", m.position.x, Vector2(m.position.y, m.end.y))
	_rail(lvl, body, 1, "x", m.position.y, Vector2(m.position.x, m.end.x))
	_rail(lvl, body, 1, "z", m.end.x, Vector2(m.position.y, m.end.y))
	_rail(lvl, body, 1, "x", m.end.y, Vector2(lo.y, hi.x))
	_rail(lvl, body, 1, "x", m.end.y, Vector2(hi.y, m.end.x))
	# The top landing: open to the parapet gap and the flight.
	_rail(lvl, body, 2, "z", t.position.x, Vector2(t.position.y, t.end.y))
	_rail(lvl, body, 2, "x", t.end.y, Vector2(t.position.x, t.end.x))
	_rail(lvl, body, 2, "x", t.position.y, Vector2(t.position.x, hi.x))
	_rail(lvl, body, 2, "x", t.position.y, Vector2(hi.y, t.end.x))


static func _fire_escape(lvl: Level, body: StaticBody3D) -> void:
	_flight(lvl, body, "EscapeLow", ESCAPE_LOW, C_IRON, [-1.0, 1.0])
	_flight(lvl, body, "EscapeHigh", ESCAPE_HIGH, C_IRON, [-1.0, 1.0])
	_landing(lvl, body, ESCAPE_MID, 1, C_IRON)
	_landing(lvl, body, ESCAPE_TOP, 2, C_IRON)
	var m := ESCAPE_MID
	var t := ESCAPE_TOP
	var f := _span(ESCAPE_LOW.low.x)
	_rail(lvl, body, 1, "z", m.end.x, Vector2(m.position.y, m.end.y))
	_rail(lvl, body, 1, "x", m.end.y, Vector2(m.position.x, f.x - 0.05))  # the bottom flight's gate fills f
	_rail(lvl, body, 1, "x", m.end.y, Vector2(f.y + 0.05, m.end.x))
	_rail(lvl, body, 1, "x", m.position.y, Vector2(m.position.x, f.x))  # the top flight leaves from f
	_rail(lvl, body, 1, "x", m.position.y, Vector2(f.y, m.end.x))
	_rail(lvl, body, 2, "z", t.end.x, Vector2(t.position.y, t.end.y))
	_rail(lvl, body, 2, "x", t.position.y, Vector2(t.position.x, t.end.x))
	_rail(lvl, body, 2, "x", t.end.y, Vector2(t.position.x, f.x))
	_rail(lvl, body, 2, "x", t.end.y, Vector2(f.y, t.end.x))


## The Bullion Yard's railing, and the gangway over it at the terraces' height.
static func _yard(lvl: Level, body: StaticBody3D) -> void:
	GBShell._k = 0
	for r: Array in YARD_RAILS:
		Arch.fence(lvl, r[0], r[1], YARD_RAIL_H, C_IRON).set_meta("storey", 0)
	# The gateway's piers.
	for z in [-33.0, -39.0]:
		GBShell.add_box(lvl, body, Vector3(28, 1.4, z), Vector3(0.6, 2.8, 0.6), Level.C_WALL)
	var g := GANGWAY
	_landing(lvl, body, g, 2, C_IRON)
	_rail(lvl, body, 2, "x", g.position.y, Vector2(g.position.x + 0.6, g.end.x))
	_rail(lvl, body, 2, "x", g.end.y, Vector2(g.position.x + 0.6, g.end.x))


## The courts' clutter (placeholders): Pigeon Court's lean-to loft and bins,
## Staff Court's smokers' bench, bike rack and drinks machine. Solid: you hide
## behind them.
static func _courts(lvl: Level) -> void:
	GBShell._k = 0
	for b: Array in [["PigeonLoft", Vector3(-15.2, 1.0, -19.1), Vector3(1.6, 2.0, 1.4), Color(0.45, 0.36, 0.26)],
			["CourtBins", Vector3(-19.3, 0.6, -23.0), Vector3(1.2, 1.2, 0.9), Color(0.2, 0.3, 0.22)],
			["SmokersBench", Vector3(17.0, 0.25, -21.0), Vector3(0.5, 0.5, 1.8), Color(0.42, 0.28, 0.16)],
			["BikeRack", Vector3(21.3, 0.5, -22.6), Vector3(0.9, 1.0, 1.6), Color(0.3, 0.32, 0.34)],
			["DrinksMachine", Vector3(21.3, 0.95, -19.0), Vector3(0.8, 1.9, 0.8), Color(0.7, 0.15, 0.12)]]:
		lvl._box(lvl._nav, b[0], b[1], b[2], b[3])


## The subway kiosk: a little roof on posts over the tunnel's stair (the hole
## and its railings are GBShell's; its gate is GBWaysIn's). Visual only.
static func _kiosk(lvl: Level) -> void:
	GBShell._k = 0
	for p in [Vector2(-22.3, 1.6), Vector2(-19.7, 1.6), Vector2(-22.3, 8.3), Vector2(-19.7, 8.3)]:
		lvl._visual_box(lvl, Vector3(p.x, 1.4, p.y), Vector3(0.12, 2.8, 0.12), C_IRON).set_meta("storey", 0)
	lvl._visual_box(lvl, Vector3(-21, 2.85, 4.95), Vector3(2.9, 0.1, 7.0), Color(0.2, 0.35, 0.25)).set_meta("storey", 0)


## x from..to of a flight centred on `x`. Pure.
static func _span(x: float) -> Vector2:
	return Vector2(x - FLIGHT_W / 2.0, x + FLIGHT_W / 2.0)


## A flight of stairs plus sloped handrails on `sides` (-1 west, 1 east), so
## nobody walks off the side of an outside stair two storeys up.
static func _flight(lvl: Level, body: StaticBody3D, n: String, f: Dictionary, color: Color, sides: Array) -> void:
	GBShell._k = floori(f.low.y / Storey.HEIGHT + 0.001)
	var stairs := lvl._add_stairs(n, f.low, f.high, FLIGHT_W)
	GBShell._tag(stairs)
	for mi in stairs.get_children():
		if mi is MeshInstance3D:
			((mi as MeshInstance3D).mesh as BoxMesh).material = lvl._mat(color)
	for s: float in sides:
		var off := Vector3(s * (FLIGHT_W / 2.0 + 0.06), 0, 0)
		_slope_box(lvl, body, f.low + off, f.high + off, Level.EDGE_H)


## A thin wall `height` tall standing on the slope from `a` to `b` (a stair's handrail).
static func _slope_box(lvl: Level, body: StaticBody3D, a: Vector3, b: Vector3, height: float) -> void:
	var dir := (lvl._m(b) - lvl._m(a)).normalized()
	var basis := Basis.looking_at(dir, Vector3.UP)
	var length := a.distance_to(b)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.1, height, length)
	shape.shape = box
	shape.transform = Transform3D(basis, (lvl._m(a) + lvl._m(b)) / 2.0 + basis.y * (height / 2.0))
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	bm.material = lvl._mat(GBShell.C_RAIL)
	mi.mesh = bm
	mi.transform = shape.transform
	mi.set_meta("no_batch", true)  # a sloped rail is taller than a storey's batch
	body.add_child(mi)


## A landing slab `r` whose top is storey `k`'s floor height.
static func _landing(lvl: Level, body: StaticBody3D, r: Rect2, k: int, color: Color) -> void:
	GBShell._k = k
	var c := r.get_center()
	GBShell.add_box(lvl, body, Vector3(c.x, Storey.y(k) - SLAB_T / 2.0, c.y), Vector3(r.size.x, SLAB_T, r.size.y), color, false)


## A railing on storey `k`'s height along a line ("x": along x at z = line).
static func _rail(lvl: Level, body: StaticBody3D, k: int, along: String, line: float, span: Vector2) -> void:
	if span.y - span.x < 0.05:
		return
	GBShell._k = k
	GBShell._edge_box(lvl, body, along, line, span, Storey.y(k), Level.EDGE_H, GBShell.RAIL_T, GBShell.C_RAIL)
