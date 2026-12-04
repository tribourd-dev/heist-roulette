class_name GBSilhouette
extends RefCounted
## The Grand Bank's massing (stage 2b, #373; docs/superpowers/specs/2026-12-01-grand-bank-silhouette.md
## sections 4 to 6): what makes it not a box from the street and the air.
## - the great drum (solid, with the ledge's door), the great dome and its lantern
##   over the rotunda; the pavilion's drum, dome and lantern over the portico;
## - the walkable vault humps (the Long Room on the west terrace, the boardroom
##   and the lounge's saucer on the deck), faceted at under 30°;
## - every column (the colonnade round the curved corner, the portico, the
##   screen wall's engaged columns) as one MultiMesh, with colliders only on the
##   eight free ones;
## - the screen wall's blind arches and cornice, the pavilion's frieze and
##   windows, the cafe's curved windows, and the lanterns' glass caps.
## Cheap on draw calls: shared materials, one mesh per material per part (the
## batcher merges them by storey), one MultiMesh. Everything visual is out of
## reach or thin; the solids are shapes on one body ("Silhouette").

const C_STONE := Color(0.8, 0.77, 0.7)
const C_BLIND := Color(0.56, 0.54, 0.5)
const C_LEAD := Color(0.4, 0.43, 0.45)
const C_DOME := Color(0.36, 0.5, 0.46)
const C_GLASS := Color(0.2, 0.26, 0.3)
## Lantern glass: pale and faintly lit, so the roof's lanterns read as light.
const C_LIT := Color(0.78, 0.88, 0.95)
const LIT_GLOW := 0.35

## The great drum (spec section 5): centre-line r 9.8, 1.2 m thick, 11.1 to 13.6.
const DRUM_R := 9.8
const DRUM_T := 1.2
const DRUM_TOP := 13.6
const DOME_H := 5.0
const LANTERN_R := 1.6
const LANTERN_H := 2.0
## Its door onto the ledge, on the west side (degrees; 180° is west).
const DRUM_DOOR := Vector2(175.3, 184.7)
const DRUM_DOOR_H := 2.2
## The pavilion's drum, dome and lantern.
const PAV_C := Vector2(0, 0.8)
const PAV_R := 2.4
## Tall enough to clear the belvedere's balustrade by 1.7 m, so the street sees
## the drum, its colonnettes and the dome over the attic.
const PAV_DRUM_H := 3.0
const PAV_DOME_H := 2.4
## The colonnade round the curved corner: free columns on r 15 from the
## corner's centre (0° east, 90° south), sweeping from the street round into the
## alley. The street mouth (90°..125°) stays open for the kiosk.
const COLONNADE_R := 15.0
const COLONNADE_DEG: Array[float] = [130.0, 145.0, 160.0, 175.0, 190.0]
## The attic over the portico (the pavilion's top storey): short columns over
## the giant order, blind niches between, a cornice and the belvedere's balustrade.
const ATTIC_SCALE := 0.36
## The portico's four free columns, a giant order (G and 1), in front of the
## pavilion's wall: the middle gap is 4.1 m clear, the side gaps 4.5 m.
const PORTICO: Array[Vector2] = [Vector2(-7.6, 3.55), Vector2(-2.4, 3.55), Vector2(2.4, 3.55), Vector2(7.6, 3.55)]
const COLUMN_R := 0.35
const COLUMN_H := 7.4
## The screen wall (spec section 6): engaged columns and blind arches between
## them, where no door takes an arch's place. South front x, east front z.
const SOUTH_COLUMNS: Array[float] = [-12.0, -8.4, 8.4, 12.0, 16.0, 22.2]
const SOUTH_ARCHES: Array[float] = [-10.2, 10.2, 14.0]
const EAST_COLUMNS: Array[float] = [-4.6, -8.5, -12.5, -16.5]
const EAST_ARCHES: Array[float] = [-6.5, -10.5, -14.5]
const ARCH_W := 2.4
const ARCH_SPRING := 4.0
## The vault humps: rise 1.0 (0.75 for the Long Room's narrower span), walkable.
const HUMPS := [
	{"id": "LongRoom", "rect": Rect2(-26.8, -22, 5.6, 8), "y": 7.4, "rise": 0.75, "hole": Rect2()},
	{"id": "Boardroom", "rect": Rect2(-20, -15, 8, 8), "y": 11.1, "rise": 1.0, "hole": Rect2(-17, -11, 2, 2)},  # i18n-ignore (node names)
]
## Parapets raised where a hump's crown comes within a jump of their top (a jump
## peaks 0.9 m up): [from, to (x, z), floor y]. Each stands 2.1 m over its floor.
const PARAPET_STEPS := [
	[Vector2(-28, -23), Vector2(-28, -13), 7.4], [Vector2(-20, -23), Vector2(-20, -21.65), 7.4],
	[Vector2(-20, -20.35), Vector2(-20, -18), 7.4], [Vector2(-20, -16), Vector2(-20, -6), 11.1],
	# Round the boardroom's hump on the roof: Pigeon Court's edges (less the plank's ends) and the south parapet.
	[Vector2(-20, -18), Vector2(-17.55, -18), 11.1], [Vector2(-16.45, -18), Vector2(-14, -18), 11.1],
	[Vector2(-14, -24), Vector2(-14, -18), 11.1], [Vector2(-20, -24), Vector2(-20, -18), 11.1],
	[Vector2(-20, -4), Vector2(-12, -4), 11.1],
]
const STEP_H := 2.1
## The roof's clutter: chimney stacks and vents (x, z, size) that give cover on
## the deck, and a glazed ridge over the east side (from, to).
const STACKS := [[Vector2(12, -21.5), Vector2(1.0, 1.0)], [Vector2(-11, -5.5), Vector2(1.2, 0.8)], [Vector2(11, -5.5), Vector2(1.2, 0.8)],
	[Vector2(5, -41), Vector2(0.9, 0.9)], [Vector2(15, -29), Vector2(1.0, 1.4)], [Vector2(-15, -29.5), Vector2(0.8, 0.8)]]
const STACK_H := 1.9
const RIDGE := [Vector2(16, -16), Vector2(16, -7)]
const RIDGE_CURB := 1.4
const SAUCER_C := Vector2(0, -28)
const SAUCER_R := 4.0
const SAUCER_RISE := 1.0
## The lantern hole and its collar on the saucer's crown.
const SAUCER_HOLE := 1.0
const SAUCER_COLLAR := 1.6
## The skylights that get a lantern's glass cap: centre (x, z) and the floor
## their pane sits on (the terraces at 7.4; the crowns over the deck).
const LANTERN_CAPS := [[Vector2(-24, -12), 7.4], [Vector2(24, -18), 7.4], [Vector2(-24, -42), 7.4], [Vector2(-16, -10), 12.1],
	[Vector2(0, -28), 12.1]]

static var _body: StaticBody3D


static func build(lvl: Level) -> void:
	_body = StaticBody3D.new()
	_body.name = "Silhouette"
	lvl._nav.add_child(_body, true)
	_parts.clear()
	_great_dome(lvl)
	_pavilion(lvl)
	for h: Dictionary in HUMPS:
		_barrel(lvl, h)
	_saucer(lvl)
	_columns(lvl)
	_screen_wall(lvl)
	_lantern_caps(lvl)
	_rotunda_trim(lvl)
	_roof_clutter(lvl)
	_courts(lvl)
	_rotunda_light(lvl)
	_flush()


# --- The domes ---------------------------------------------------------------------------

static func _great_dome(lvl: Level) -> void:
	var c := GrandBankRooms.ROTUNDA_CENTRE
	var y := Storey.y(3)
	var wall := Arch.buf(lvl)
	for p in ring(c, DRUM_R, DRUM_T, y, DRUM_TOP, [DRUM_DOOR]):
		GBShell._slab_piece(lvl, _body, wall, p)
	for p in ring(c, DRUM_R, DRUM_T, y + DRUM_DOOR_H, DRUM_TOP, [], DRUM_DOOR):
		GBShell._slab_piece(lvl, _body, wall, p)
	_emit(lvl, "GreatDrum", wall, Arch.mat(C_STONE, 0.7), 3)
	# Eight lit lunettes round the drum (a round head over a glazed panel), on both
	# faces: from the street they glow, from the hall they're the drum's windows.
	var glass := Arch.buf(lvl)
	var frame := Arch.buf(lvl)
	for i in 8:
		var a := deg_to_rad(22.5 + i * 45.0)
		var out := Vector3(cos(a), 0, sin(a))
		var along := Vector3(-out.z, 0, out.x)
		for side: float in [1.0, -1.0]:
			var face: float = DRUM_R + side * (DRUM_T / 2.0 + 0.02)
			var at: Vector3 = Vector3(c.x, y + 1.3, c.y) + out * face
			var n: Vector3 = out * side
			glass.box(at, Vector3(1.2, 0.9, 0.04), Basis(along, Vector3.UP, out))
			for k in 6:  # the round head
				var a0 := PI * k / 6.0
				var a1 := PI * (k + 1) / 6.0
				var hc: Vector3 = at + Vector3(0, 0.45, 0)
				glass.tri(hc, hc + along * cos(a0) * 0.6 + Vector3(0, sin(a0) * 0.6, 0), hc + along * cos(a1) * 0.6 + Vector3(0, sin(a1) * 0.6, 0), n)
			frame.box(at + Vector3(0, -0.5, 0) + n * 0.04, Vector3(1.5, 0.12, 0.1), Basis(along, Vector3.UP, out))
	var top := Vector3(c.x, DRUM_TOP, c.y)
	_emit(lvl, "DrumWindows", glass, Arch.mat(C_LIT, 0.1, 0.0, LIT_GLOW), 3)
	_emit(lvl, "DrumFrames", frame, Arch.mat(C_STONE, 0.7), 3)
	var dome := Arch.buf(lvl)
	dome.dome(top, DRUM_R + DRUM_T / 2.0, DOME_H, 32, 8)
	_dome_inside(lvl, top)
	var cap := Arch.buf(lvl)
	cap.dome(top + Vector3(0, DOME_H + LANTERN_H, 0), LANTERN_R + 0.2, 0.8, 12, 3)
	dome.cylinder(top + Vector3(0, DOME_H - 0.3, 0), LANTERN_R + 0.15, LANTERN_R + 0.15, 0.3, 12)
	_emit(lvl, "GreatDome", dome, Arch.mat(C_DOME, 0.55, 0.3), 3)
	_emit(lvl, "LanternCap", cap, Arch.mat(C_LEAD, 0.6), 3)
	var lantern := Arch.buf(lvl)
	lantern.cylinder(top + Vector3(0, DOME_H, 0), LANTERN_R, LANTERN_R, LANTERN_H, 12, false)
	_emit(lvl, "GreatLantern", lantern, Arch.mat(C_LIT, 0.1, 0.0, LIT_GLOW), 3)
	# The lantern's light falls down the rotunda onto the bridge and the hall
	# (one spot, no shadows: "the roof is where the light comes in").
	var spot := SpotLight3D.new()
	spot.name = "LanternLight"
	spot.light_color = Color(1.0, 0.93, 0.8)
	spot.light_energy = 8.0
	spot.spot_range = 22.0
	spot.spot_angle = 30.0
	spot.shadow_enabled = false
	spot.position = lvl._m(top + Vector3(0, DOME_H - 0.5, 0))
	spot.rotation_degrees = Vector3(-90, 0, 0)
	lvl.add_child(spot, true)


## The great dome seen from inside (the hall, the gallery, the ledge): warm
## plaster, not the copper outside, with five rings and sixteen ribs (a coffered
## look for a few hundred triangles) and a bright oculus under the lantern.
static func _dome_inside(lvl: Level, top: Vector3) -> void:
	var r := DRUM_R - DRUM_T / 2.0 + 0.05
	var h := DOME_H - 0.25
	var shell := Arch.buf(lvl)
	var ribs := Arch.buf(lvl)
	var sides := 32
	var rings := 8
	for j in rings:
		var p0 := PI / 2.0 * j / rings
		var p1 := PI / 2.0 * (j + 1) / rings
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var q := [_dp(top, r, h, a0, p0), _dp(top, r, h, a1, p0), _dp(top, r, h, a1, p1), _dp(top, r, h, a0, p1)]
			var mid: Vector3 = (q[0] + q[2]) / 2.0
			shell.quad(q[0], q[1], q[2], q[3], top - mid)  # faces in
	for j in range(1, 6):  # the rings
		var p := PI / 2.0 * j / 6.0
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var b0 := _dp(top, r - 0.12, h, a0, p)
			var b1 := _dp(top, r - 0.12, h, a1, p)
			ribs.quad(b0 - Vector3(0, 0.12, 0), b1 - Vector3(0, 0.12, 0), b1 + Vector3(0, 0.12, 0), b0 + Vector3(0, 0.12, 0), top - (b0 + b1) / 2.0)
	for i in 16:  # the ribs
		var a := TAU * i / 16.0
		var side := Vector3(-sin(a), 0, cos(a)) * 0.13
		for j in rings - 1:
			var m0 := _dp(top, r - 0.1, h, a, PI / 2.0 * j / rings)
			var m1 := _dp(top, r - 0.1, h, a, PI / 2.0 * (j + 1) / rings)
			ribs.quad(m0 - side, m0 + side, m1 + side, m1 - side, top - (m0 + m1) / 2.0)
	_emit(lvl, "DomeInside", shell, Arch.mat(Color(0.86, 0.8, 0.68), 0.8), 3)
	_emit(lvl, "DomeRibs", ribs, Arch.mat(Color(0.72, 0.62, 0.42), 0.6), 3)
	# The oculus: the lantern's glass seen from below, bright.
	var oculus := Arch.buf(lvl)
	var oc := top + Vector3(0, h - 0.05, 0)
	for i in 16:
		var a0 := TAU * i / 16.0
		var a1 := TAU * (i + 1) / 16.0
		oculus.tri(oc, oc + Vector3(cos(a0), 0, sin(a0)) * LANTERN_R, oc + Vector3(cos(a1), 0, sin(a1)) * LANTERN_R, Vector3.DOWN)
	_emit(lvl, "Oculus", oculus, Arch.mat(Color(1.0, 0.97, 0.88), 0.2, 0.0, 2.0), 3)  # i18n-ignore (node names)


static func _dp(c: Vector3, r: float, h: float, a: float, p: float) -> Vector3:
	return c + Vector3(cos(a) * cos(p) * r, sin(p) * h, sin(a) * cos(p) * r)


static func _pavilion(lvl: Level) -> void:
	var y := Storey.y(3)
	var base := Vector3(PAV_C.x, y, PAV_C.y)
	var shape := CylinderShape3D.new()
	shape.radius = PAV_R
	shape.height = PAV_DRUM_H
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = lvl._m(base + Vector3(0, PAV_DRUM_H / 2.0, 0))
	_body.add_child(cs)
	var stone := Arch.buf(lvl)
	stone.cylinder(base, PAV_R, PAV_R, PAV_DRUM_H, 16)
	# A base ring, colonnettes round the drum and a cornice under the dome.
	stone.cylinder(base, PAV_R + 0.3, PAV_R + 0.3, 0.4, 16)
	stone.cylinder(base + Vector3(0, PAV_DRUM_H - 0.3, 0), PAV_R + 0.35, PAV_R + 0.35, 0.3, 16)
	for i in 12:
		var a := TAU * i / 12.0
		var at := base + Vector3(cos(a), 0, sin(a)) * (PAV_R + 0.15)
		stone.cylinder(at + Vector3(0, 0.4, 0), 0.13, 0.11, PAV_DRUM_H - 0.7, 6, false)
	_emit(lvl, "PavilionDrum", stone, Arch.mat(C_STONE, 0.7), 3)
	_attic(lvl)
	# The frieze over the portico (the bank's name goes here: ASSET_MANIFEST), an
	# entablature across the giant order.
	var frieze := Arch.buf(lvl)
	frieze.box(Vector3(0, Storey.y(2) - 0.25, 3.35), Vector3(16.6, 0.5, 0.5))
	_emit(lvl, "Frieze", frieze, Arch.mat(C_STONE, 0.7), 1)  # i18n-ignore (node names)
	var dome := Arch.buf(lvl)
	dome.dome(base + Vector3(0, PAV_DRUM_H, 0), PAV_R, PAV_DOME_H, 16, 5)
	_emit(lvl, "PavilionDome", dome, Arch.mat(C_DOME, 0.55, 0.3), 3)
	var lantern := Arch.buf(lvl)
	lantern.cylinder(base + Vector3(0, PAV_DRUM_H + PAV_DOME_H - 0.1, 0), 0.6, 0.6, 1.1, 8)
	_emit(lvl, "PavilionLantern", lantern, Arch.mat(C_LIT, 0.1, 0.0, LIT_GLOW), 3)


## The attic over the portico, on the Founder's Room's front (z 3, 7.4..11.1):
## a plinth, blind niches between short columns over the giant order, a deep
## cornice, and balusters on the belvedere's parapet over it. Visual.
static func _attic(lvl: Level) -> void:
	var stone := Arch.buf(lvl)
	var panel := Arch.buf(lvl)
	var face := GrandBankRooms.PAVILION.end.y + Level.WALL_T / 2.0
	var y := Storey.y(2)
	stone.box(Vector3(0, y + 0.25, face + 0.15), Vector3(16.6, 0.5, 0.3))
	for x in [-5.0, 0.0, 5.0]:
		_blind_arch(panel, stone, Vector3(x, y, face), Vector3(0, 0, 1), 1.6, 0.8, 2.4)
	stone.box(Vector3(0, Storey.y(3) - 0.2, face + 0.25), Vector3(17.2, 0.4, 0.5))
	stone.box(Vector3(0, Storey.y(3) - 0.5, face + 0.12), Vector3(16.8, 0.2, 0.24))
	_balusters(stone, panel, Vector2(-8, face), Vector2(8, face), Vector3(0, 0, 1), Storey.y(3))
	_emit(lvl, "Attic", stone, Arch.mat(C_STONE, 0.7), 2)  # i18n-ignore (node names)
	_emit(lvl, "AtticNiches", panel, Arch.mat(C_BLIND, 0.9), 2)


## The raised parapets (PARAPET_STEPS), the chimney stacks and the glazed
## ridge: solid, so they're cover on the deck and nobody jumps a parapet off a hump.
static func _roof_clutter(lvl: Level) -> void:
	var stone := Arch.buf(lvl)
	var lead := Arch.buf(lvl)
	var glass := Arch.buf(lvl)
	for st: Array in PARAPET_STEPS:
		var a: Vector2 = st[0]
		var e: Vector2 = st[1]
		var y: float = st[2]
		var c := Vector3((a.x + e.x) / 2.0, y + Level.EDGE_H + (STEP_H - Level.EDGE_H) / 2.0, (a.y + e.y) / 2.0)
		var size := Vector3(absf(e.x - a.x) + 0.4, STEP_H - Level.EDGE_H, absf(e.y - a.y) + 0.4)
		_solid_box(lvl, stone, c, size)
		stone.box(c + Vector3(0, size.y / 2.0 + 0.06, 0), size + Vector3(0.2, -size.y + 0.12, 0.2))  # a coping
	var roof := Storey.y(3)
	for st: Array in STACKS:
		var at: Vector2 = st[0]
		var sz: Vector2 = st[1]
		_solid_box(lvl, stone, Vector3(at.x, roof + STACK_H / 2.0, at.y), Vector3(sz.x, STACK_H, sz.y))
		lead.box(Vector3(at.x, roof + STACK_H + 0.08, at.y), Vector3(sz.x + 0.2, 0.16, sz.y + 0.2))
		for dx in [-0.25, 0.25]:  # chimney pots
			lead.cylinder(Vector3(at.x + dx * sz.x, roof + STACK_H + 0.16, at.y), 0.11, 0.09, 0.4, 6)
	# The glazed ridge: a 1 m stone curb with a glass roof, along the east deck.
	var r0: Vector2 = RIDGE[0]
	var r1: Vector2 = RIDGE[1]
	var mid := Vector3(r0.x, roof + 0.5, (r0.y + r1.y) / 2.0)
	var length := absf(r1.y - r0.y)
	# Its curb is 1.4 m, out of a jump's reach (about 1.0 m), and its glass is solid.
	_solid_box(lvl, stone, Vector3(mid.x, roof + RIDGE_CURB / 2.0, mid.z), Vector3(1.6, RIDGE_CURB, length))
	var pts := PackedVector3Array()
	for z: float in [r0.y, r1.y]:
		for p: Vector3 in [Vector3(r0.x - 0.8, roof + RIDGE_CURB, z), Vector3(r0.x + 0.8, roof + RIDGE_CURB, z), Vector3(r0.x, roof + RIDGE_CURB + 0.7, z)]:
			pts.append(lvl._m(p))
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	var hcs := CollisionShape3D.new()
	hcs.shape = hull
	_body.add_child(hcs)
	for sx in [-1.0, 1.0]:
		var lo := Vector3(r0.x + sx * 0.8, roof + RIDGE_CURB, 0)
		var hi := Vector3(r0.x, roof + RIDGE_CURB + 0.7, 0)
		glass.quad(Vector3(lo.x, lo.y, r0.y), Vector3(lo.x, lo.y, r1.y), Vector3(hi.x, hi.y, r1.y), Vector3(hi.x, hi.y, r0.y), Vector3(sx, 1, 0))
	# Lead glazing bars follow the actual pitch and sit over the joins between
	# panes. They are shallow enough to stay inside the existing cover shape.
	for side: float in [-1.0, 1.0]:
		var sloping := Vector3(-side * 0.8, 0.7, 0)
		var along := sloping.normalized()
		var frame := Basis(along, Vector3(-along.y, along.x, 0), Vector3.BACK)
		var bays := maxi(1, ceili(length / 1.15))
		for i in range(bays + 1):
			var z := lerpf(r0.y, r1.y, float(i) / bays)
			lead.box(Vector3(r0.x + side * 0.4, roof + RIDGE_CURB + 0.35, z),
				Vector3(sloping.length(), 0.051, 0.064), frame)
		lead.box(Vector3(r0.x + side * 0.80, roof + RIDGE_CURB + 0.02, mid.z), Vector3(0.09, 0.075, length))
	lead.box(Vector3(r0.x, roof + RIDGE_CURB + 0.712, mid.z), Vector3(0.115, 0.056, length))
	for z in [r0.y, r1.y]:
		glass.tri(Vector3(r0.x - 0.8, roof + RIDGE_CURB, z), Vector3(r0.x + 0.8, roof + RIDGE_CURB, z), Vector3(r0.x, roof + RIDGE_CURB + 0.7, z),
			Vector3(0, 0, signf(z - mid.z)))
	_emit(lvl, "RoofStone", stone, Arch.mat(C_STONE, 0.7), 3)
	_emit(lvl, "RoofLead", lead, Arch.mat(C_LEAD, 0.6), 3)
	_emit(lvl, "RidgeGlass", glass, Arch.mat(C_LIT, 0.1, 0.0, LIT_GLOW), 3)


## The rotunda lit from round the drum: a glowing trim ring at the drum's foot
## and under the dome (seen through the void from every gallery), a lit cornice
## under each round soffit, a lit fascia round the first floor's square void,
## a thin fascia under the bridge, and one omni light in the drum (no shadows).
static func _rotunda_light(lvl: Level) -> void:
	var c := GrandBankRooms.ROTUNDA_CENTRE
	var lit := Arch.buf(lvl)
	var stone := Arch.buf(lvl)
	var n := 48
	var o := Vector3(c.x, 0, c.y)
	for band: Vector2 in [Vector2(Storey.y(3) + 0.05, Storey.y(3) + 0.3), Vector2(DRUM_TOP - 0.3, DRUM_TOP)]:
		var r := DRUM_R - DRUM_T / 2.0 - 0.02
		for i in n:
			var d0 := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
			var d1 := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
			lit.quad(o + d0 * r + Vector3(0, band.x, 0), o + d1 * r + Vector3(0, band.x, 0), o + d1 * r + Vector3(0, band.y, 0),
				o + d0 * r + Vector3(0, band.y, 0), -(d0 + d1))
	# A lit cornice under the soffits on 2 and the roof (inside face, at r 6.5).
	for k in [2, 3]:
		var y := Storey.y(k) - 0.55
		for i in n:
			var deg := 360.0 * (i + 0.5) / n
			if k == 2 and (deg < 15.0 or (deg > 165.0 and deg < 180.0)):
				continue
			var d0 := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
			var d1 := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
			lit.quad(o + d0 * 6.48 + Vector3(0, y - 0.12, 0), o + d1 * 6.48 + Vector3(0, y - 0.12, 0), o + d1 * 6.48 + Vector3(0, y, 0),
				o + d0 * 6.48 + Vector3(0, y, 0), -(d0 + d1))
	# The first floor's square void: a fascia and a lit cornice round its edge.
	var y1 := Storey.y(1)
	var sq := Rect2(-8, -20, 16, 16)
	for e: Array in [[Vector2(sq.position.x, sq.position.y), Vector2(sq.end.x, sq.position.y), Vector3(0, 0, 1)],
			[Vector2(sq.position.x, sq.end.y), Vector2(sq.end.x, sq.end.y), Vector3(0, 0, -1)],
			[Vector2(sq.position.x, sq.position.y), Vector2(sq.position.x, sq.end.y), Vector3(1, 0, 0)],
			[Vector2(sq.end.x, sq.position.y), Vector2(sq.end.x, sq.end.y), Vector3(-1, 0, 0)]]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var out: Vector3 = e[2]
		var mid := Vector3((a.x + b.x) / 2.0, 0, (a.y + b.y) / 2.0) + out * 0.12
		var length := a.distance_to(b)
		var along := Vector3(b.x - a.x, 0, b.y - a.y) / length
		var basis := Basis(along, Vector3.UP, along.cross(Vector3.UP))
		stone.box(mid + Vector3(0, y1 - 0.45, 0), Vector3(length, 0.5, 0.2), basis)
		lit.box(mid + out * 0.11 + Vector3(0, y1 - 0.66, 0), Vector3(length, 0.08, 0.04), basis)
	# The bridge: a thin fascia under each side, so it reads as a deck.
	var y2 := Storey.y(2)
	for z in [-12.0, -10.0]:
		stone.box(Vector3(0, y2 - 0.32, z), Vector3(16, 0.24, 0.12))
	# A pale coffered underside to the bridge, softly lit, so it reads as a deck.
	var pale := Arch.buf(lvl)
	pale.box(Vector3(0, y2 - 0.22, -11), Vector3(16, 0.02, 1.76))
	for x in range(-7, 8, 2):
		stone.box(Vector3(x, y2 - 0.3, -11), Vector3(0.14, 0.14, 1.76))
	# The gallery's ceiling round the void: a coffered grid of beams every 2 m
	# (under the roof slab, outside r 8.3), so the space over the gallery isn't a flat grey lid.
	var y3 := Storey.y(3) - 0.2
	for v in range(-12, 13, 2):
		if v <= 8:  # (south of z -4 is the front terrace, open to the sky)
			for seg in _outside_circle(Vector2(-12, 12), float(v), true):
				stone.box(Vector3((seg.x + seg.y) / 2.0, y3 - 0.12, float(v) - 12.0), Vector3(seg.y - seg.x, 0.24, 0.16))
		for seg in _outside_circle(Vector2(-24, -4), float(v), false):
			stone.box(Vector3(float(v), y3 - 0.12, (seg.x + seg.y) / 2.0), Vector3(0.16, 0.24, seg.y - seg.x))
	_emit(lvl, "BridgeSoffit", pale, Arch.mat(Color(0.92, 0.88, 0.8), 0.8, 0.0, 0.35), 2)
	_emit(lvl, "RotundaGlow", lit, Arch.mat(Color(1.0, 0.92, 0.75), 0.4, 0.0, 1.2), 3)
	_emit(lvl, "RotundaFascia", stone, Arch.mat(C_STONE, 0.7), 1)
	var omni := OmniLight3D.new()
	omni.name = "RotundaLight"
	omni.light_color = Color(1.0, 0.9, 0.75)
	omni.light_energy = 2.5
	omni.omni_range = 16.0
	omni.shadow_enabled = false
	omni.position = lvl._m(Vector3(c.x, Storey.y(3) + 1.5, c.y))
	lvl.add_child(omni, true)


## The parts of a line across the gallery's ceiling outside the rotunda's circle
## (r 8.3): along x at z = `v` - 12 (`along_x`), or along z at x = `v`, over
## `span`. Pure.
static func _outside_circle(span: Vector2, v: float, along_x: bool) -> Array[Vector2]:
	var c := GrandBankRooms.ROTUNDA_CENTRE
	var off := (v - 12.0 - c.y) if along_x else (v - c.x)
	var r := 8.3
	if absf(off) >= r:
		return [span]
	var h := sqrt(r * r - off * off)
	var mid := c.x if along_x else c.y
	return GBShell.cut_span(span, [Vector2(mid - h, mid + h)] as Array[Vector2])


## The courts' walls: string courses at each floor and a cornice at the top,
## so a light well reads as a courtyard (visual, 0.2 m proud); pale paving, a
## planter and wall lamps on the ground, one small light each (no shadows).
static func _courts(lvl: Level) -> void:
	var paving := Arch.buf(lvl)
	var lamps := Arch.buf(lvl)
	for r: Rect2 in [GrandBankRooms.PIGEON_COURT, GrandBankRooms.STAFF_COURT]:
		for x in range(int(r.position.x), int(r.end.x)):
			for z in range(int(r.position.y), int(r.end.y)):
				if (x + z) % 2 == 0:
					paving.box(Vector3(x + 0.5, 0.025, z + 0.5), Vector3(0.96, 0.01, 0.96))
		var f := Level.WALL_T / 2.0 + 0.08
		for p: Array in [[Vector3(r.position.x + f, 2.6, r.get_center().y - 1.5), Vector3(1, 0, 0)],
				[Vector3(r.end.x - f, 2.6, r.get_center().y + 1.5), Vector3(-1, 0, 0)]]:
			lamps.box(p[0], Vector3(0.18, 0.32, 0.18))
		var omni := OmniLight3D.new()
		omni.name = "CourtLight"
		omni.light_color = Color(1.0, 0.88, 0.7)
		omni.light_energy = 1.2
		omni.omni_range = 7.0
		omni.shadow_enabled = false
		omni.position = lvl._m(Vector3(r.get_center().x, 2.8, r.get_center().y))
		lvl.add_child(omni, true)
	_emit(lvl, "CourtPaving", paving, Arch.mat(Color(0.78, 0.75, 0.68), 0.9), 0)
	_emit(lvl, "CourtLamps", lamps, Arch.mat(Color(1.0, 0.9, 0.7), 0.4, 0.0, 1.5), 0)
	# A planter in Staff Court: cover by the drinks machine.
	Arch.planter(lvl, Vector3(17.2, 0, -23.0), Vector3(1.4, 0.7, 1.0))
	var stone := Arch.buf(lvl)
	for r: Rect2 in [GrandBankRooms.PIGEON_COURT, GrandBankRooms.STAFF_COURT]:
		var f := Level.WALL_T / 2.0
		var x0 := r.position.x + f
		var x1 := r.end.x - f
		var z0 := r.position.y + f
		var z1 := r.end.y - f
		for top in [Storey.y(1) - 0.05, Storey.y(2) - 0.05, Storey.y(3) - 0.05]:
			_strip(stone, Vector2(x0, z0), Vector2(x1, z0), Vector3(0, 0, 1), top)
			_strip(stone, Vector2(x0, z1), Vector2(x1, z1), Vector3(0, 0, -1), top)
			_strip(stone, Vector2(x0, z0), Vector2(x0, z1), Vector3(1, 0, 0), top)
			_strip(stone, Vector2(x1, z0), Vector2(x1, z1), Vector3(-1, 0, 0), top)
	_emit(lvl, "CourtStone", stone, Arch.mat(C_STONE, 0.7), 1)


## A box: a collider on the body and its faces in `b`.
static func _solid_box(lvl: Level, b: Arch.Buf, c: Vector3, size: Vector3) -> void:
	var bs := BoxShape3D.new()
	bs.size = size
	var cs := CollisionShape3D.new()
	cs.shape = bs
	cs.position = lvl._m(c)
	_body.add_child(cs)
	b.box(c, size)


## A balustrade's look on a parapet's face from `a` to `b` (x, z), facing
## `out`, the parapet standing on `y`: a dark band behind a row of balusters.
static func _balusters(stone: Arch.Buf, panel: Arch.Buf, a: Vector2, e: Vector2, out: Vector3, y: float) -> void:
	var d := Vector3(e.x - a.x, 0, e.y - a.y)
	var length := d.length()
	if length < 0.3:
		return
	var x := d / length
	var basis := Basis(x, Vector3.UP, x.cross(Vector3.UP))
	var mid := Vector3((a.x + e.x) / 2.0, 0, (a.y + e.y) / 2.0)
	panel.box(mid + Vector3(0, y + 0.62, 0) + out * 0.01, Vector3(length, 0.8, 0.02), basis)
	var n := maxi(1, floori(length / 0.32))
	for i in n:
		var p := Vector3(a.x, 0, a.y) + x * (length * (i + 0.5) / n) + out * 0.05
		stone.box(p + Vector3(0, y + 0.62, 0), Vector3(0.12, 0.8, 0.1), basis)
	stone.box(mid + Vector3(0, y + 0.15, 0) + out * 0.06, Vector3(length, 0.14, 0.12), basis)


## The round void's edge, on 2 and on the roof: the slab is cut in 1 m cells,
## so a fascia (facing in) and a soffit (facing down) round the circle hide its
## stepped edge from the hall below. Visual.
static func _rotunda_trim(lvl: Level) -> void:
	var b := Arch.buf(lvl)
	var c := GrandBankRooms.ROTUNDA_CENTRE
	var r0 := 6.5  # a kept cell reaches 1.41 m inside the circle
	var r1 := GrandBankRooms.ROTUNDA_R + 0.25
	var n := 48
	for k in [2, 3]:
		var y := Storey.y(k)
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var deg := rad_to_deg((a0 + a1) / 2.0)
			if k == 2 and (deg < 15.0 or (deg > 165.0 and deg < 180.0)):
				continue  # the bridge crosses here
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var o := Vector3(c.x, 0, c.y)
			var mid := -(d0 + d1).normalized()
			b.quad(o + d0 * r0 + Vector3(0, y - 0.55, 0), o + d1 * r0 + Vector3(0, y - 0.55, 0), o + d1 * r0 + Vector3(0, y + 0.01, 0),
				o + d0 * r0 + Vector3(0, y + 0.01, 0), mid)
			b.quad(o + d0 * r0 + Vector3(0, y - 0.55, 0), o + d0 * r1 + Vector3(0, y - 0.55, 0), o + d1 * r1 + Vector3(0, y - 0.55, 0),
				o + d1 * r0 + Vector3(0, y - 0.55, 0), Vector3.DOWN)
	_emit(lvl, "RotundaTrim", b, Arch.mat(C_STONE, 0.7), 2)


## A ring wall as straight pieces for GBShell._slab_piece: centre-line radius
## `r`, `thick`, from `y0` to `y1`, chords of at most 1 m, open over `gaps`
## (degree ranges); `only`: just that degree range. Pure.
static func ring(c: Vector2, r: float, thick: float, y0: float, y1: float, gaps: Array, only := Vector2(0, 360)) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var g: Array[Vector2] = []
	for v: Vector2 in gaps:
		g.append(v)
	for part in GBShell.cut_span(only, g):
		var n := maxi(1, ceili(deg_to_rad(part.y - part.x) * r))
		var step := deg_to_rad(part.y - part.x) / n
		var joint := thick / 2.0 * tan(step / 2.0) + 0.02
		for i in n:
			var a0 := deg_to_rad(part.x) + step * i
			var a1 := a0 + step
			out.append({"a": c + Vector2(cos(a0), sin(a0)) * r, "b": c + Vector2(cos(a1), sin(a1)) * r, "y0": y0, "y1": y1,
				"ea": joint, "eb": joint, "thick": thick})
	return out


# --- The humps ---------------------------------------------------------------------------

## A segmental vault's height over its springing at `u` m from its middle: span
## `span`, rise `rise` (the arc's radius from both). Pure.
static func arc_height(u: float, span: float, rise: float) -> float:
	var r := (span * span / 4.0 + rise * rise) / (2.0 * rise)
	return maxf(0.0, sqrt(maxf(r * r - u * u, 0.0)) - (r - rise))


## The steepest slope of such a vault, at its springing (degrees). Pure.
static func edge_slope(span: float, rise: float) -> float:
	var r := (span * span / 4.0 + rise * rise) / (2.0 * rise)
	return rad_to_deg(asin(span / 2.0 / r))


## A barrel vault along z over `h.rect`, standing on `h.y`, in 1 m strips across
## x (each a convex prism you walk on), less `h.hole` (its lantern).
static func _barrel(lvl: Level, h: Dictionary) -> void:
	var r: Rect2 = h.rect
	var hole: Rect2 = h.hole
	var y: float = h.y
	var n := ceili(r.size.x)
	var buf := Arch.buf(lvl)
	for i in n:
		var x0 := r.position.x + r.size.x * i / n
		var x1 := r.position.x + r.size.x * (i + 1) / n
		var h0 := arc_height(x0 - r.get_center().x, r.size.x, h.rise)
		var h1 := arc_height(x1 - r.get_center().x, r.size.x, h.rise)
		var spans: Array[Vector2] = [Vector2(r.position.y, r.end.y)]
		if hole.size.x > 0.0 and x0 >= hole.position.x - 0.01 and x1 <= hole.end.x + 0.01:
			spans = GBShell.cut_span(Vector2(r.position.y, r.end.y), [Vector2(hole.position.y, hole.end.y)] as Array[Vector2])
		var sec: Array = [Vector2(x0, y), Vector2(x1, y)]
		if h1 > 0.001:
			sec.append(Vector2(x1, y + h1))
		if h0 > 0.001:
			sec.append(Vector2(x0, y + h0))
		for s in spans:
			_prism(lvl, buf, sec, s)
	_emit(lvl, "Vault" + str(h.id), buf, Arch.mat(C_LEAD, 0.6), Storey.of(y))  # i18n-ignore (node names)


## A convex prism: the section `sec` (x, y points) run along z over `span`.
## A collider on the body, its faces in `buf`.
static func _prism(lvl: Level, buf: Arch.Buf, sec: Array, span: Vector2) -> void:
	var pts := PackedVector3Array()
	for z in [span.x, span.y]:
		for p: Vector2 in sec:
			pts.append(lvl._m(Vector3(p.x, p.y, z)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_body.add_child(cs)
	var m := sec.size()
	var mid := Vector3.ZERO
	for p: Vector2 in sec:
		mid += Vector3(p.x, p.y, (span.x + span.y) / 2.0) / m
	for i in m:
		var a: Vector2 = sec[i]
		var b: Vector2 = sec[(i + 1) % m]
		var qa := Vector3(a.x, a.y, span.x)
		var qb := Vector3(b.x, b.y, span.x)
		var face_mid := (qa + qb) / 2.0 + Vector3(0, 0, (span.y - span.x) / 2.0)
		buf.quad(qa, qb, Vector3(b.x, b.y, span.y), Vector3(a.x, a.y, span.y), face_mid - mid)
	for z in [span.x, span.y]:
		var n := Vector3(0, 0, signf(z - mid.z))
		for i in range(1, m - 1):
			buf.tri(Vector3(sec[0].x, sec[0].y, z), Vector3(sec[i].x, sec[i].y, z), Vector3(sec[i + 1].x, sec[i + 1].y, z), n)


## The lounge's saucer dome: eight convex sectors round a lantern hole, and a
## flat collar at the crown round the hole (so there's no pit beside the glass).
static func _saucer(lvl: Level) -> void:
	var y := Storey.y(3)
	var buf := Arch.buf(lvl)
	var span := SAUCER_R * 2.0
	var rings := [SAUCER_COLLAR, 2.4, 3.2, SAUCER_R]
	for s in 8:
		var pts := PackedVector3Array()
		var a0 := TAU * s / 8.0
		var a1 := TAU * (s + 1) / 8.0
		for k in rings.size():
			var rr: float = rings[k]
			var hh := arc_height(rr, span, SAUCER_RISE)
			for a in [a0, (a0 + a1) / 2.0, a1]:
				var p := Vector3(SAUCER_C.x + cos(a) * rr, y + hh, SAUCER_C.y + sin(a) * rr)
				pts.append(lvl._m(p))
				pts.append(lvl._m(Vector3(p.x, y, p.z)))
		var shape := ConvexPolygonShape3D.new()
		shape.points = pts
		var cs := CollisionShape3D.new()
		cs.shape = shape
		_body.add_child(cs)
		# Its top surface, smooth enough: quads between the rings.
		for k in rings.size() - 1:
			var r0: float = rings[k]
			var r1: float = rings[k + 1]
			for j in 2:
				var b0 := a0 + (a1 - a0) * j / 2.0
				var b1 := a0 + (a1 - a0) * (j + 1) / 2.0
				var q := [_sp(r0, b0, y), _sp(r1, b0, y), _sp(r1, b1, y), _sp(r0, b1, y)]
				buf.quad(q[0], q[1], q[2], q[3], Vector3.UP)
	# The collar round the hole, flush with the crown.
	var crown := y + SAUCER_RISE
	var hw := SAUCER_HOLE
	var cw := SAUCER_COLLAR
	for b: Array in [[Vector2(0, -(hw + cw) / 2.0), Vector2(cw * 2.0, cw - hw)], [Vector2(0, (hw + cw) / 2.0), Vector2(cw * 2.0, cw - hw)],
			[Vector2(-(hw + cw) / 2.0, 0), Vector2(cw - hw, hw * 2.0)], [Vector2((hw + cw) / 2.0, 0), Vector2(cw - hw, hw * 2.0)]]:
		var c := Vector3(SAUCER_C.x + b[0].x, (y + crown) / 2.0, SAUCER_C.y + b[0].y)
		var size := Vector3(b[1].x, crown - y, b[1].y)
		var bs := BoxShape3D.new()
		bs.size = size
		var cs := CollisionShape3D.new()
		cs.shape = bs
		cs.position = lvl._m(c)
		_body.add_child(cs)
		buf.box(c, size)
	_emit(lvl, "VaultLounge", buf, Arch.mat(C_LEAD, 0.6), 3)


static func _sp(r: float, a: float, y: float) -> Vector3:
	return Vector3(SAUCER_C.x + cos(a) * r, y + arc_height(r, SAUCER_R * 2.0, SAUCER_RISE), SAUCER_C.y + sin(a) * r)


# --- The columns and the screen wall -----------------------------------------------------

## Every column, as {at (floor point), scale (radius ×), solid}. Pure.
static func columns() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cc := GrandBankRooms.CORNER_C
	for d in COLONNADE_DEG:
		var a := deg_to_rad(d)
		out.append({"at": Vector3(cc.x + cos(a) * COLONNADE_R, 0, cc.y + sin(a) * COLONNADE_R), "scale": 1.0, "solid": true})
	for p in PORTICO:
		out.append({"at": Vector3(p.x, 0, p.y), "scale": 1.0, "solid": true})
	var face := Level.WALL_T / 2.0 + 0.2
	for x in SOUTH_COLUMNS:
		out.append({"at": Vector3(x, 0, face), "scale": 0.85, "solid": true})
	for z in EAST_COLUMNS:
		out.append({"at": Vector3(28 + face, 0, z), "scale": 0.85, "solid": true})
	# Round the curved corner, on the thick wall's face.
	var outer := GrandBankRooms.CORNER_R + GrandBankRooms.CURVE_T / 2.0 + 0.2
	for d in [137.5, 152.5, 167.5]:
		var a := deg_to_rad(d)
		out.append({"at": Vector3(cc.x + cos(a) * outer, 0, cc.y + sin(a) * outer), "scale": 0.85, "solid": true})
	# The attic's short columns over the giant order (visual, out of reach).
	var attic_face := GrandBankRooms.PAVILION.end.y + Level.WALL_T / 2.0 + 0.15
	for x in [-7.6, -2.4, 2.4, 7.6]:
		out.append({"at": Vector3(x, Storey.y(2) + 0.5, attic_face), "scale": 0.7, "solid": false, "height": ATTIC_SCALE})
	return out


## One MultiMesh for every column (a draw call), colliders on the free ones.
static func _columns(lvl: Level) -> void:
	var b := Arch.Buf.new(false)
	var r := COLUMN_R
	# The polish pass (2026-12-02): an Attic base (plinth, two rolls and a
	# scotia), a fluted shaft with entasis, and an Ionic capital (necking,
	# echinus, volutes and abacus). Still one mesh, one draw call for them all.
	b.box(Vector3(0, 0.15, 0), Vector3(r * 2.6, 0.3, r * 2.6))
	b.cylinder(Vector3(0, 0.3, 0), r * 1.22, r * 1.18, 0.1, 20)
	b.cylinder(Vector3(0, 0.4, 0), r * 1.02, r * 0.98, 0.06, 20)
	b.cylinder(Vector3(0, 0.46, 0), r * 1.1, r * 1.04, 0.08, 20)
	var shaft := COLUMN_H - 0.54 - 0.72
	b.cylinder(Vector3(0, 0.54, 0), r, r * 0.88, shaft, 20, false)
	for i in 20:  # the fillets between the flutes, standing proud of the shaft
		var a := TAU * (i + 0.5) / 20.0
		var dir := Vector3(cos(a), 0, sin(a))
		b.box(Vector3(0, 0.54 + shaft / 2.0, 0) + dir * r * 0.95, Vector3(0.022, shaft - 0.2, 0.03), Basis(Vector3.UP, -a + PI / 2.0))
	var top := 0.54 + shaft
	b.cylinder(Vector3(0, top, 0), r * 0.94, r * 0.94, 0.06, 20)  # the astragal
	b.cylinder(Vector3(0, top + 0.06, 0), r * 0.88, r * 0.9, 0.16, 20)  # the necking
	b.cylinder(Vector3(0, top + 0.22, 0), r * 0.95, r * 1.25, 0.22, 20)  # the echinus
	for side in [-1.0, 1.0]:  # the volutes, front and back
		for zs in [-1.0, 1.0]:
			GBPolishKit._cylinder(b, Vector3(side * r * 1.25, top + 0.36, zs * r * 1.2 - 0.04), Vector3(r * 0.26, 0.08, r * 0.26), Basis(Vector3.RIGHT, PI / 2.0))
		b.box(Vector3(side * r * 1.2, top + 0.36, 0), Vector3(r * 0.28, r * 0.5, r * 2.4))
	b.box(Vector3(0, COLUMN_H - 0.15, 0), Vector3(r * 2.8, 0.3, r * 2.8))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = b.to_mesh(Arch.mat(C_STONE, 0.5))
	var all := columns()
	mm.instance_count = all.size()
	for i in all.size():
		var c: Dictionary = all[i]
		var s: float = c.scale
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, float(c.get("height", 1.0)), s)), lvl._m(c.at)))
		if c.solid:
			var shape := CylinderShape3D.new()
			shape.radius = r * 1.2 * s
			shape.height = COLUMN_H
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.position = lvl._m(c.at + Vector3(0, COLUMN_H / 2.0, 0))
			_body.add_child(cs)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Columns"
	mmi.multimesh = mm
	lvl.add_child(mmi, true)
	# The colonnade's entablature: a curved ring on the columns (visual, out of reach).
	var ent := Arch.buf(lvl)
	var cc := GrandBankRooms.CORNER_C
	for p in ring(cc, COLONNADE_R, 0.9, COLUMN_H, COLUMN_H + 0.5, [], Vector2(COLONNADE_DEG[0] - 4.0, COLONNADE_DEG[-1] + 4.0)):
		var a: Vector2 = p.a
		var e: Vector2 = p.b
		var d := Vector3(e.x - a.x, 0, e.y - a.y).normalized()
		ent.box(Vector3((a.x + e.x) / 2.0, COLUMN_H + 0.25, (a.y + e.y) / 2.0), Vector3(a.distance_to(e) + 0.1, 0.5, 0.9),
			Basis(d, Vector3.UP, d.cross(Vector3.UP)))
	_emit(lvl, "Entablature", ent, Arch.mat(C_STONE, 0.5), 1)  # i18n-ignore (node names)


## The screen wall's blind arches (a darker panel with a round head, a frame
## proud of the face) and the cornice at 7.4 m along the street fronts, round
## the chamfer and the curve. The cafe's curved windows. Visual only.
static func _screen_wall(lvl: Level) -> void:
	var panel := Arch.buf(lvl)
	var stone := Arch.buf(lvl)
	# By storey, so a cutaway cuts them: the first floor's cornice and the
	# pavilion room's front (mid), the terrace's balustrade and storey 2 (hi).
	var mid := Arch.buf(lvl)
	var mid_panel := Arch.buf(lvl)
	var hi := Arch.buf(lvl)
	var hi_panel := Arch.buf(lvl)
	var face := Level.WALL_T / 2.0
	for x in SOUTH_ARCHES:
		_blind_arch(panel, stone, Vector3(x, 0, face), Vector3(0, 0, 1))
	for z in EAST_ARCHES:
		_blind_arch(panel, stone, Vector3(28 + face, 0, z), Vector3(1, 0, 0))
	# The cornice: along the south front, round the chamfer, up the east front,
	# and round the curve on its thick wall's face.
	var top := Storey.y(2)
	_strip(mid, Vector2(-16, face), Vector2(24, face), Vector3(0, 0, 1), top)
	_strip(mid, Vector2(28 + face, -4), Vector2(28 + face, -21), Vector3(1, 0, 0), top)
	var ch := GrandBankRooms.CURVE_T / 2.0
	var n := Vector2(0.7071, 0.7071)
	_strip(mid, Vector2(24, 0) + n * ch, Vector2(28, -4) + n * ch, Vector3(n.x, 0, n.y), top)
	var cc := GrandBankRooms.CORNER_C
	var outer := GrandBankRooms.CORNER_R + ch
	for i in 12:
		var a0 := deg_to_rad(180.0 - i * 7.5)
		var a1 := deg_to_rad(180.0 - (i + 1) * 7.5)
		var am := (a0 + a1) / 2.0
		_strip(mid, cc + Vector2(cos(a0), sin(a0)) * outer, cc + Vector2(cos(a1), sin(a1)) * outer, Vector3(cos(am), 0, sin(am)), top)
	# The screen wall stays windowless (the light comes in from the roof): blind
	# arches round the curve between its engaged columns, niches either side of
	# the pavilion room's one real window (its getaway drop), a frame round that.
	for d in [145.0, 160.0]:
		var a := deg_to_rad(d)
		_blind_arch(panel, stone, Vector3(cc.x + cos(a) * outer, 0, cc.y + sin(a) * outer), Vector3(cos(a), 0, sin(a)), 2.0, 0.6, 3.6)
	var pav := GrandBankRooms.PAVILION.end.y + face
	for x in [-5.0, 5.0]:
		_blind_arch(mid_panel, mid, Vector3(x, Storey.y(1), pav), Vector3(0, 0, 1), 1.4, 0.5, 2.2)
	for sx in [-1.0, 1.0]:
		mid.box(Vector3(sx * 0.8, Storey.y(1) + 1.55, pav + 0.05), Vector3(0.2, 2.0, 0.1))
	mid.box(Vector3(0, Storey.y(1) + 2.6, pav + 0.06), Vector3(1.9, 0.25, 0.12))
	# The balustrade on the screen wall: the front terrace's parapet, round the curve too.
	var bal_y := Storey.y(2)
	_balusters(hi, hi_panel, Vector2(-16, face), Vector2(-8.2, face), Vector3(0, 0, 1), bal_y)
	_balusters(hi, hi_panel, Vector2(8.2, face), Vector2(24, face), Vector3(0, 0, 1), bal_y)
	_balusters(hi, hi_panel, Vector2(28 + face, -4), Vector2(28 + face, -21), Vector3(1, 0, 0), bal_y)
	_balusters(hi, hi_panel, Vector2(24, 0) + n * ch, Vector2(28, -4) + n * ch, Vector3(n.x, 0, n.y), bal_y)
	for i in 12:
		var a0 := deg_to_rad(180.0 - i * 7.5)
		var a1 := deg_to_rad(180.0 - (i + 1) * 7.5)
		var am := (a0 + a1) / 2.0
		_balusters(hi, hi_panel, cc + Vector2(cos(a0), sin(a0)) * outer, cc + Vector2(cos(a1), sin(a1)) * outer, Vector3(cos(am), 0, sin(am)), bal_y)
	# The second line of the skyline: storey 2 set back behind the front terrace,
	# with niches, its own cornice and balustrade at the roof's edge, and a
	# cornice down both sides.
	var back := -4.0 + face
	var roof := Storey.y(3)
	for x in [-19.0, -13.0, 13.0, 19.0]:
		_blind_arch(hi_panel, hi, Vector3(x, Storey.y(2), back), Vector3(0, 0, 1), 1.6, 0.8, 2.4)
	for xs: Vector2 in [Vector2(-20, -8), Vector2(8, 20)]:
		_strip(hi, Vector2(xs.x, back), Vector2(xs.y, back), Vector3(0, 0, 1), roof)
		_balusters(hi, hi_panel, Vector2(xs.x, back), Vector2(xs.y, back), Vector3(0, 0, 1), roof)
	for sx in [-1.0, 1.0]:
		_strip(hi, Vector2(sx * (20 + face), -4), Vector2(sx * (20 + face), -44), Vector3(sx, 0, 0), roof)
	# A blind arch on the curve beside the cafe's door, so the street mouth isn't bare.
	var a122 := deg_to_rad(122.0)
	_blind_arch(panel, stone, Vector3(cc.x + cos(a122) * outer, 0, cc.y + sin(a122) * outer), Vector3(cos(a122), 0, sin(a122)), 2.0, 0.6, 3.6)
	# The colonnade's stylobate: a low step round the corner under the columns.
	for p in ring(cc, COLONNADE_R, 1.6, -0.02, 0.1, [], Vector2(COLONNADE_DEG[0] - 5.0, COLONNADE_DEG[-1] + 5.0)):
		var pa: Vector2 = p.a
		var pb: Vector2 = p.b
		var dd := Vector3(pb.x - pa.x, 0, pb.y - pa.y).normalized()
		stone.box(Vector3((pa.x + pb.x) / 2.0, 0.04, (pa.y + pb.y) / 2.0), Vector3(pa.distance_to(pb) + 0.1, 0.12, 1.6),
			Basis(dd, Vector3.UP, dd.cross(Vector3.UP)))
	_emit(lvl, "ScreenStone", stone, Arch.mat(C_STONE, 0.7), 0)
	_emit(lvl, "BlindArches", panel, Arch.mat(C_BLIND, 0.9), 0)
	_emit(lvl, "ScreenStone1", mid, Arch.mat(C_STONE, 0.7), 1)
	_emit(lvl, "BlindArches1", mid_panel, Arch.mat(C_BLIND, 0.9), 1)
	_emit(lvl, "ScreenStone2", hi, Arch.mat(C_STONE, 0.7), 2)
	_emit(lvl, "BlindArches2", hi_panel, Arch.mat(C_BLIND, 0.9), 2)


## One blind arch (a niche) on a wall face at floor point `at`, facing `out`:
## `w` wide, from `bottom` to `spring` over the floor, then a round head.
static func _blind_arch(panel: Arch.Buf, stone: Arch.Buf, at: Vector3, out: Vector3, w := ARCH_W, bottom := 0.6,
		spring := ARCH_SPRING) -> void:
	var along := Vector3(-out.z, 0, out.x)
	var basis := Basis(along, Vector3.UP, out)
	var hw := w / 2.0
	var p := at + out * 0.01
	panel.box(p + Vector3(0, (bottom + spring) / 2.0, 0), Vector3(w, spring - bottom, 0.02), basis)
	for i in 8:  # the round head
		var a0 := PI * i / 8.0
		var a1 := PI * (i + 1) / 8.0
		var c := p + Vector3(0, spring, 0)
		panel.tri(c, c + along * cos(a0) * hw + Vector3(0, sin(a0) * hw, 0), c + along * cos(a1) * hw + Vector3(0, sin(a1) * hw, 0), out)
		var m := c + (along * cos((a0 + a1) / 2.0) + Vector3(0, sin((a0 + a1) / 2.0), 0)) * (hw + 0.1)
		var t := (along * -sin((a0 + a1) / 2.0) + Vector3(0, cos((a0 + a1) / 2.0), 0)).normalized()
		stone.box(m + out * 0.04, Vector3(0.2, hw * PI / 8.0 + 0.05, 0.08), Basis(t.cross(out), t, out))
	# Projecting keystone and impost blocks give the arch a legible crown and spring line.
	stone.box(p + Vector3.UP * (spring + hw + 0.115) + out * 0.10, Vector3(0.31, 0.34, 0.13), basis)
	for side in [-1.0, 1.0]:
		stone.box(p + along * side * (hw + 0.1) + Vector3.UP * spring + out * 0.09,
				Vector3(0.34, 0.14, 0.14), basis)
	for s in [-1.0, 1.0]:  # the jambs
		stone.box(p + along * s * (hw + 0.1) + Vector3(0, (bottom + spring) / 2.0, 0) + out * 0.04, Vector3(0.2, spring - bottom, 0.08), basis)
	stone.box(p + Vector3(0, bottom - 0.05, 0) + out * 0.05, Vector3(w + 0.4, 0.1, 0.1), basis)


## A cornice strip on a wall face from `a` to `b` (x, z), facing `out`, its top at `top`.
static func _strip(b: Arch.Buf, a: Vector2, e: Vector2, out: Vector3, top: float) -> void:
	var d := Vector3(e.x - a.x, 0, e.y - a.y)
	var x := d.normalized()
	var basis := Basis(x, Vector3.UP, x.cross(Vector3.UP))
	var c := Vector3((a.x + e.x) / 2.0, top - 0.2, (a.y + e.y) / 2.0) + out * 0.2
	b.box(c, Vector3(d.length() + 0.1, 0.4, 0.4), basis)


## The lanterns' glass caps over the skylights: four thin posts and a low glass
## pyramid 2.8 m over the pane (out of a jump's reach), so a skylight reads as a
## lantern from the street and the roof.
static func _lantern_caps(lvl: Level) -> void:
	var glass := Arch.buf(lvl)
	var iron := Arch.buf(lvl)
	for l: Array in LANTERN_CAPS:
		var c: Vector2 = l[0]
		var y: float = l[1]
		var top := y + 2.8
		for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			iron.box(Vector3(c.x + s.x * 1.05, (y + top) / 2.0, c.y + s.y * 1.05), Vector3(0.06, top - y, 0.06))
		var apex := Vector3(c.x, top + 0.7, c.y)
		var q := [Vector3(c.x - 1.2, top, c.y - 1.2), Vector3(c.x + 1.2, top, c.y - 1.2), Vector3(c.x + 1.2, top, c.y + 1.2),
			Vector3(c.x - 1.2, top, c.y + 1.2)]
		for i in 4:
			var mid: Vector3 = (q[i] + q[(i + 1) % 4]) / 2.0
			glass.tri(q[i], q[(i + 1) % 4], apex, mid - Vector3(c.x, top, c.y) + Vector3(0, 0.6, 0))
		glass.quad(q[0], q[1], q[2], q[3], Vector3.DOWN)
		var k := Storey.of(y) if y < 11.0 else 3
		_emit(lvl, "LanternGlass", glass, Arch.mat(C_LIT, 0.1, 0.0, LIT_GLOW), k)
		_emit(lvl, "LanternIron", iron, Arch.mat(C_LEAD, 0.6), k)
		glass = Arch.buf(lvl)
		iron = Arch.buf(lvl)


## Adds `b`'s faces to the one mesh made for material `m` on storey `k`
## (`_flush`): the massing is a handful of draw calls, one per material and
## storey (so a cutaway still cuts it). `_n` names the part, for reading.
static func _emit(_lvl: Level, _n: String, b: Arch.Buf, m: Material, k: int) -> void:
	if b.is_empty():
		return
	var key := [m, k]
	if not _parts.has(key):
		_parts[key] = Arch.Buf.new(b.mirror)
	var acc: Arch.Buf = _parts[key]
	acc.verts.append_array(b.verts)
	acc.norms.append_array(b.norms)


static var _parts := {}


## One mesh per material; only the stone and the domes cast shadows (a shadow
## pass is a draw call too).
static func _flush() -> void:
	for key: Array in _parts:
		var m: Material = key[0]
		var mi := MeshInstance3D.new()
		mi.name = "Massing"
		mi.mesh = (_parts[key] as Arch.Buf).to_mesh(m)
		mi.set_meta("no_batch", true)
		mi.set_meta("storey", key[1])
		var c: Color = (m as StandardMaterial3D).albedo_color
		if not (c.is_equal_approx(C_STONE) or c.is_equal_approx(C_DOME)):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(mi, true)
	_parts.clear()
