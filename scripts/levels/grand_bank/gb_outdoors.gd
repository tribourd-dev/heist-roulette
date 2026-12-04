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
	_neighbour_fronts(lvl)
	_scaffolding(lvl, body)
	_fire_escape(lvl, body)
	_kiosk(lvl)
	_yard(lvl, body)
	_courts(lvl)


## The neighbours' fronts (the owner's Codex work, 2026-12-02): the three
## enclosing walls get four buildings each, with a street-facing elevation and a
## roof that reads from the fire escape and the terraces. Visual only: the
## masonry stands behind the walls' faces (the colliders above are unchanged),
## and nothing in reach of the lanes, the scaffold or the fire escape stands
## more than 0.13 m proud (the shopfront canopies on the street, 0.7 m, hang at
## 3 m). One mesh per material per side (21 at most), culled as outdoors.
static func _neighbour_fronts(lvl: Level) -> void:
	for face in [
		[Vector3(-34, 0, -54), Vector3.BACK, Vector3.RIGHT, 74.0],
		[Vector3(36, 0, 20), Vector3.FORWARD, Vector3.LEFT, 74.0],
		[Vector3(36, 0, -54), Vector3.LEFT, Vector3.BACK, 70.0],
	]:
		var along: Vector3 = face[1]
		var out: Vector3 = face[2]
		var basis := Basis(along, Vector3.UP, out)
		var frontage := float(face[3]) / 4.0
		var parts := {}
		for lot in 4:
			var origin: Vector3 = face[0] + along * frontage * (lot + 0.5)
			var shop := (lot + int(out.x > 0.0)) % 3
			_neighbour_building(lvl, parts, origin, basis, frontage, shop)
		for mesh in Arch.emit(lvl, "NeighbourFront", parts, false):
			mesh.set_meta("storey", 0)
			mesh.set_meta("no_batch", true)  # a building is taller than a storey's batch may be


static func _neighbour_building(lvl: Level, parts: Dictionary, front: Vector3, axes: Basis, frontage: float, style: int) -> void:
	var paints := [Color("#936858"), Color("#777e79"), Color("#aa8869")]
	var masonry := Arch.part(lvl, parts, Arch.mat(paints[style], 0.92))
	var stone := Arch.part(lvl, parts, Arch.mat(Color("#b3a697"), 0.84))
	var metal := Arch.part(lvl, parts, Arch.mat(Color("#343d40"), 0.68))
	var glass := Arch.part(lvl, parts, Arch.mat(Color("#506669"), 0.36))
	var blinds := Arch.part(lvl, parts, Arch.mat(Color("#c1ab83"), 0.94))
	var height := 7.65 + style * 0.7
	var width := frontage - 0.10
	var face := Transform3D(axes, front)
	# The front face stands 12 mm proud of the original boundary on all sides.
	masonry.box(face * Vector3(0, height / 2.0, -3.988), Vector3(width, height, 8), axes)
	metal.box(face * Vector3(0, height + 0.08, -4), Vector3(width, 0.16, 8.12), axes)
	stone.box(face * Vector3(0, height - 0.16, 0.055), Vector3(width, 0.15, 0.16), axes)
	stone.box(face * Vector3(0, 3.65, 0.035), Vector3(width, 0.10, 0.10), axes)
	# Slate shopfronts have broader lights. The brick buildings have pairs
	# of sash windows. Their shallow sills clear the scaffold and fire escape.
	var bays := 4 if style == 1 else 6
	var window_w := frontage / bays * 0.61
	for row in 2:
		var y := 2.05 + row * 3.6
		for bay in bays:
			var x := frontage * ((bay + 0.5) / bays - 0.5)
			metal.box(face * Vector3(x, y, 0.033), Vector3(window_w, 1.85, 0.046), axes)
			glass.box(face * Vector3(x, y, 0.062), Vector3(window_w - 0.14, 1.69, 0.025), axes)
			if (bay + style + row) % 3 != 0:
				var drop := 0.22 + 0.19 * ((bay + style) % 3)
				blinds.box(face * Vector3(x, y + 0.845 - drop / 2.0, 0.079), Vector3(window_w - 0.15, drop, 0.012), axes)
			if row == 0 and front.z > 0.0:
				var canopy := axes * Basis(Vector3.RIGHT, 0.20)
				var hood := face * Vector3(x, y + 1.08, 0.32)
				metal.box(hood, Vector3(window_w + 0.38, 0.11, 0.68), canopy)
				stone.box(hood + canopy.z * 0.32, Vector3(window_w + 0.40, 0.13, 0.065), canopy)
			metal.box(face * Vector3(x, y + 0.22, 0.083), Vector3(window_w - 0.12, 0.055, 0.025), axes)
			metal.box(face * Vector3(x, y, 0.084), Vector3(0.055, 1.69, 0.03), axes)
			stone.box(face * Vector3(x, y - 0.97, 0.055), Vector3(window_w + 0.20, 0.10, 0.15), axes)
	# Narrow masonry piers catch side light between the upper-floor bays.
	for i in range(1, bays):
		var pier_x := frontage * (float(i) / bays - 0.5)
		masonry.box(face * Vector3(pier_x, height * 0.5, 0.04), Vector3(0.38, height - 0.5, 0.14), axes)
		stone.box(face * Vector3(pier_x, height - 0.42, 0.07), Vector3(0.50, 0.15, 0.18), axes)
	var chimney := face * Vector3(width * 0.29, height + 0.70, -3.0)
	masonry.box(chimney, Vector3(1.35, 1.4, 0.95), axes)
	metal.box(chimney + Vector3.UP * 0.74, Vector3(1.52, 0.12, 1.10), axes)
	# A barrel tank on the corner workshop breaks up the west roofline.
	if front.x == -34.0 and front.z > 0.0:
		var tank := face * Vector3(-3.0, height + 1.18, -3.6)
		for x: float in [-0.78, 0.78]:
			for z: float in [-0.78, 0.78]:
				metal.box(tank + Vector3(x, -0.54, z), Vector3(0.14, 1.08, 0.14))
		masonry.cylinder(tank, 1.32, 1.32, 2.18, 16, true, true)
		for y: float in [0.12, 0.76, 1.45, 2.10]:
			metal.cylinder(tank + Vector3.UP * y, 1.35, 1.35, 0.07, 16)
		metal.cylinder(tank + Vector3.UP * 2.18, 1.46, 0.08, 0.62, 16)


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

	# Dark loft openings and short cedar ledges on the court-facing wall.
	var parts := {}
	var timber := Arch.part(lvl, parts, Arch.mat(Color("#906248"), 0.78))
	var dark := Arch.part(lvl, parts, Arch.mat(Color("#31272c"), 0.95))
	for z: float in [-19.55, -19.1, -18.65]:
		dark.box(Vector3(-16.008, 1.54, z), Vector3(0.013, 0.28, 0.26))
		timber.box(Vector3(-16.035, 1.38, z), Vector3(0.09, 0.037, 0.36))
	for mesh in Arch.emit(lvl, "PigeonLoftTrim", parts, false):
		mesh.set_meta("storey", 0)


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
	GBShell.add_stairs(lvl, n, f.low, f.high, FLIGHT_W, color)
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
	var parts := {}
	var iron := Arch.part(lvl, parts, Arch.mat(C_IRON, 0.62, 0.32))
	# In the collider's own frame (tilted with the slope), so the top rail is
	# where the solid's top is.
	var rail_basis := Basis.looking_at((b - a).normalized(), Vector3.UP)
	var mid := (a + b) / 2.0
	for y in [0.15, height - 0.05]:
		iron.box(mid + rail_basis.y * y, Vector3(0.065, 0.065, length), rail_basis)
	# A thin kick panel between the rails: the solid is a full panel (a crouched
	# player can't slip under a rail two storeys up), so it shows as one, and
	# nobody expects to see or shoot through it.
	iron.box(mid + rail_basis.y * (height / 2.0 + 0.05), Vector3(0.02, height - 0.2, length), rail_basis)
	var posts := ceili(length / 0.85)
	for i in range(posts + 1):
		iron.box(a.lerp(b, float(i) / posts) + rail_basis.y * (height / 2.0), Vector3(0.055, height, 0.055))
	# Rails and posts to look at (the owner's Codex work), on the solid box above.
	# Unbatched: a flight's posts reach above its upper landing, taller than a
	# storey's batch may be (test_batches_never_span_storeys).
	for mesh in Arch.emit(lvl, "ExteriorStairRail", parts):
		mesh.set_meta("storey", GBShell._k)
		mesh.set_meta("no_batch", true)
		mesh.set_meta("shadow_merge", true)  # fixed for good: its sun shadow joins GBShadows' meshes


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
