class_name GBStreet
extends RefCounted
## The Grand Bank's street (the polish pass, 2026-12-02): the bank stood on an
## empty slab of setts with the sky behind it. Now the street is a street:
## - **the far side**: a terrace of five shopfronts facing the bank across the
##   road (GBOutdoors' neighbour fronts), with a wall at the ground's edge so
##   nobody walks off it;
## - **kerbs and pavements** on both sides, double yellow lines, a zebra
##   crossing and the road's centre line (flat: nothing to trip on);
## - **parked cars** along both kerbs, clear of the van and the crossing;
## - **lamp standards** along both pavements, a pair flanking the portico;
## - **railings** round the old tunnel's kiosk stair.
## Solids (the cars, the lamps' columns, the railings, the far wall) are box
## colliders in one body outside the navmesh region (its walkable shape is
## unchanged), and keep clear of every way in, the van, the spawns and the
## kiosk's stair (test_grand_bank_polish.gd). Outdoors, so they cast the sun's
## shadow. Every point is unmirrored and goes through Level._m().

## The road's edges: the bank's kerb (the forecourt's granite curb is at 7.89)
## and the far kerb; the far pavement runs to the ground's edge.
const NEAR_KERB := 8.0
const FAR_KERB := 17.8
const EDGE := 20.0
## Parked cars: [x, z, yaw (0 = along +x), colour].
const CARS := [
	[-27.5, 9.35, 0.0, Color(0.55, 0.12, 0.1)], [-13.5, 9.35, 0.0, Color(0.16, 0.25, 0.4)], [13.0, 9.35, PI, Color(0.85, 0.82, 0.72)],
	[24.0, 9.35, PI, Color(0.18, 0.35, 0.25)],
	[-29.0, 16.45, PI, Color(0.2, 0.2, 0.22)], [-18.0, 16.45, PI, Color(0.75, 0.58, 0.2)], [-9.0, 16.45, 0.0, Color(0.45, 0.47, 0.5)],
	[10.5, 16.45, PI, Color(0.6, 0.2, 0.35)], [19.0, 16.45, 0.0, Color(0.12, 0.3, 0.55)], [30.0, 16.45, 0.0, Color(0.8, 0.45, 0.15)],
]
const CAR_SIZE := Vector3(4.2, 1.45, 1.8)
## Lamp standards (x, z): along both pavements and a pair by the portico.
const LAMPS: Array[Vector2] = [Vector2(-31, 8.35), Vector2(-17, 8.35), Vector2(-8, 8.35), Vector2(8, 8.35), Vector2(19, 8.35), Vector2(31, 8.35),
	Vector2(-24, 18.4), Vector2(-11, 18.4), Vector2(2, 18.4), Vector2(15, 18.4), Vector2(27, 18.4)]
const LAMP_H := 4.6
## The zebra crossing's x and the kiosk's stair rails (x, z from, z to).
const CROSSING_X := 5.5
const KIOSK_RAILS := [[-22.45, 2.0, 8.4], [-19.55, 2.0, 8.4]]
## The far side's terrace: from x, frontage each, count.
const TERRACE := [-34.0, 14.0, 5]
const BODY := "StreetSolids"  # i18n-ignore (node names)

const C_KERB := Color(0.62, 0.6, 0.56)
const C_PAVE := Color(0.7, 0.68, 0.63)
const C_LINE := Color(0.92, 0.9, 0.84)
const C_YELLOW := Color(0.9, 0.72, 0.18)
const C_IRON := Color(0.11, 0.12, 0.12)
const C_GLASS := Color(0.22, 0.3, 0.36)
const C_TYRE := Color(0.08, 0.08, 0.09)
const C_CHROME := Color(0.72, 0.74, 0.76)


## The street's solids: [box (unmirrored), label]. Pure.
static func solids() -> Array:
	var out := []
	for c: Array in CARS:
		var along_x := absf(sin(float(c[2]))) < 0.5
		var s := Vector3(CAR_SIZE.x, CAR_SIZE.y, CAR_SIZE.z) if along_x else Vector3(CAR_SIZE.z, CAR_SIZE.y, CAR_SIZE.x)
		out.append([AABB(Vector3(c[0] - s.x / 2.0, 0, c[1] - s.z / 2.0), s), "car at (%s, %s)" % [c[0], c[1]]])  # i18n-ignore (test labels)
	for p in LAMPS:
		out.append([AABB(Vector3(p.x - 0.16, 0, p.y - 0.16), Vector3(0.32, LAMP_H, 0.32)), "lamp at (%s, %s)" % [p.x, p.y]])  # i18n-ignore (test labels)
	for r: Array in KIOSK_RAILS:
		out.append([AABB(Vector3(r[0] - 0.04, 0, r[1]), Vector3(0.08, 1.05, r[2] - r[1])), "kiosk rail at x %s" % r[0]])  # i18n-ignore (test labels)
	out.append([AABB(Vector3(-34.3, 0, EDGE), Vector3(70.6, 8, 0.3)), "the far side's wall"])  # i18n-ignore (test labels)
	return out


static func build(lvl: Level) -> void:
	var body := StaticBody3D.new()
	body.name = BODY
	lvl.add_child(body, true)
	for s: Array in solids():
		var box: AABB = s[0]
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = box.size
		cs.shape = sh
		cs.position = lvl._m(box.get_center())
		body.add_child(cs)
	var flat := {}  # the street's paint and stone: no shadow
	var lit := {}  # what stands up: casts the sun's shadow
	_kerbs(lvl, flat)
	_markings(lvl, flat)
	for c: Array in CARS:
		_car(lvl, lit, Vector3(c[0], 0, c[1]), c[2], c[3])
	for p in LAMPS:
		_lamp(lvl, lit, Vector3(p.x, 0, p.y))
	for r: Array in KIOSK_RAILS:
		_rail(lvl, lit, Vector3(r[0], 0, r[1]), Vector3(r[0], 0, r[2]))
	_rail(lvl, lit, Vector3(-22.45, 0, 8.4), Vector3(-19.55, 0, 8.4))
	_terrace(lvl)
	for mi in Arch.emit(lvl, "StreetFlat", flat, false):  # i18n-ignore (node names)
		mi.set_meta("storey", 0)
	for mi in Arch.emit(lvl, "StreetFurniture", lit, true):  # i18n-ignore (node names)
		mi.set_meta("storey", 0)
		mi.set_meta("no_batch", true)  # the lamps are taller than a storey's batch may be


static func _kerbs(lvl: Level, parts: Dictionary) -> void:
	var kerb := Arch.part(lvl, parts, Arch.mat(C_KERB, 0.85))
	var pave := Arch.part(lvl, parts, Arch.mat(C_PAVE, 0.9))
	# The far kerb and pavement (flush, 2 cm: a line, not a step).
	kerb.box(Vector3(0, 0.012, FAR_KERB + 0.12), Vector3(68.0, 0.024, 0.24))
	pave.box(Vector3(0, 0.01, (FAR_KERB + 0.24 + EDGE) / 2.0), Vector3(68.0, 0.02, EDGE - FAR_KERB - 0.24))
	for i in 34:
		pave.box(Vector3(-33.0 + i * 2.0, 0.021, (FAR_KERB + 0.24 + EDGE) / 2.0), Vector3(0.03, 0.002, EDGE - FAR_KERB - 0.3))
	# Flush cast catches sit in the gutter beside the pavement.
	var iron := Arch.part(lvl, parts, Arch.mat(C_IRON, 0.85))
	var lip := Arch.part(lvl, parts, Arch.mat(C_KERB, 0.88))
	for x: float in [-29.0, -21.7, -13.3, -5.6, 13.3, 21.7, 29.0]:
		iron.box(Vector3(x, 0.008, FAR_KERB - 0.105), Vector3(0.59, 0.008, 0.18))
		for bar in 7:
			lip.box(Vector3(x - 0.246 + bar * 0.082, 0.014, FAR_KERB - 0.105),
				Vector3(0.025, 0.005, 0.136))
	# The bank side's kerb beyond the forecourt's granite (|x| > 16).
	for side in [-1.0, 1.0]:
		kerb.box(Vector3(side * 25.0, 0.012, NEAR_KERB + 0.12), Vector3(18.0, 0.024, 0.24))


static func _markings(lvl: Level, parts: Dictionary) -> void:
	var white := Arch.part(lvl, parts, Arch.mat(C_LINE, 0.7))
	var yellow := Arch.part(lvl, parts, Arch.mat(C_YELLOW, 0.7))
	var mid := (NEAR_KERB + FAR_KERB) / 2.0 + 0.3
	for i in 17:
		var x := -32.0 + i * 4.0
		if absf(x - CROSSING_X) > 2.5:
			white.box(Vector3(x, 0.008, mid), Vector3(2.0, 0.004, 0.14))
	for z in [FAR_KERB - 0.25, FAR_KERB - 0.4]:
		yellow.box(Vector3(0, 0.008, z), Vector3(66.0, 0.004, 0.1))
	# The zebra crossing, with its Belisha-style globes on the lamp line.
	for i in 9:
		var z := NEAR_KERB + 0.6 + i * 1.0
		white.box(Vector3(CROSSING_X, 0.009, z), Vector3(3.0, 0.004, 0.5))


## A parked car at `at` (unmirrored), along x turned by `yaw`, painted `color`:
## a chamfered body (bonnet and boot lower than the waist), a cabin with
## raked screens and side glass, round wheels in dark arches, chrome bumpers
## and grille, lamps. Placeholder art; ASSET_MANIFEST asks for real cars.
static func _car(lvl: Level, parts: Dictionary, at: Vector3, yaw: float, color: Color) -> void:
	var b := Basis(Vector3.UP, yaw)
	var body := Arch.part(lvl, parts, Arch.mat(color, 0.3, 0.3))
	var roof := Arch.part(lvl, parts, Arch.mat(color.lightened(0.35) if color.v < 0.6 else color.darkened(0.25), 0.35, 0.2))
	var glass := Arch.part(lvl, parts, Arch.mat(C_GLASS, 0.1, 0.4))
	var tyre := Arch.part(lvl, parts, Arch.mat(C_TYRE, 0.9))
	var chrome := Arch.part(lvl, parts, Arch.mat(C_CHROME, 0.25, 0.7))
	var lamp := Arch.part(lvl, parts, Arch.mat(Color(1.0, 0.95, 0.8), 0.3, 0.0, 0.8))
	var red := Arch.part(lvl, parts, Arch.mat(Color(0.8, 0.1, 0.08), 0.3, 0.0, 0.6))
	var p := func(v: Vector3) -> Vector3: return at + b * v
	# The lower body, with its corners cut (four slim boxes turned 45 degrees).
	body.box(p.call(Vector3(0, 0.52, 0)), Vector3(3.8, 0.46, 1.76), b)
	body.box(p.call(Vector3(0, 0.52, 0)), Vector3(4.12, 0.46, 1.5), b)
	for x in [-1.92, 1.92]:
		for z in [-0.78, 0.78]:
			body.box(p.call(Vector3(x, 0.52, z)), Vector3(0.3, 0.46, 0.3), b * Basis(Vector3.UP, PI / 4.0))
	# Bonnet and boot, sloping down to the ends; the waist line.
	body.box(p.call(Vector3(1.35, 0.8, 0)), Vector3(1.3, 0.14, 1.66), b * Basis(Vector3.BACK, -0.08))
	body.box(p.call(Vector3(-1.55, 0.8, 0)), Vector3(0.95, 0.14, 1.66), b * Basis(Vector3.BACK, 0.1))
	chrome.box(p.call(Vector3(0, 0.76, 0)), Vector3(3.9, 0.03, 1.79), b)
	# The cabin: raked screens front and back, glass all round, a roof.
	glass.box(p.call(Vector3(0.62, 1.07, 0)), Vector3(0.06, 0.6, 1.5), b * Basis(Vector3.BACK, 0.55))
	glass.box(p.call(Vector3(-0.98, 1.07, 0)), Vector3(0.06, 0.58, 1.5), b * Basis(Vector3.BACK, -0.5))
	glass.box(p.call(Vector3(-0.18, 1.07, 0)), Vector3(1.4, 0.44, 1.56), b)
	roof.box(p.call(Vector3(-0.18, 1.32, 0)), Vector3(1.55, 0.07, 1.5), b)
	for x in [-0.18 - 0.36, -0.18 + 0.36]:
		roof.box(p.call(Vector3(x, 1.07, 0)), Vector3(0.06, 0.46, 1.58), b)  # the pillars
	# Wheels: round tyres and hubs, in dark arches.
	var turn := b * Basis(Vector3.RIGHT, PI / 2.0)
	for x in [-1.3, 1.3]:
		for z in [-0.8, 0.8]:
			tyre.box(p.call(Vector3(x, 0.42, z * 1.02)), Vector3(0.82, 0.42, 0.05), b)  # the arch
			GBPolishKit._cylinder(tyre, p.call(Vector3(x, 0.33, z - 0.11)), Vector3(0.33, 0.22, 0.33), turn)
			GBPolishKit._cylinder(chrome, p.call(Vector3(x, 0.33, z + signf(z) * 0.1 - 0.01)), Vector3(0.15, 0.03, 0.15), turn)
	# Bumpers, grille, lamps, a number plate.
	for x in [-2.1, 2.1]:
		chrome.box(p.call(Vector3(x, 0.36, 0)), Vector3(0.1, 0.12, 1.66), b)
	chrome.box(p.call(Vector3(2.07, 0.56, 0)), Vector3(0.04, 0.2, 0.7), b)
	for z in [-0.62, 0.62]:
		lamp.box(p.call(Vector3(2.04, 0.6, z)), Vector3(0.06, 0.16, 0.3), b)
		red.box(p.call(Vector3(-2.04, 0.62, z)), Vector3(0.06, 0.14, 0.3), b)
	chrome.box(p.call(Vector3(-2.07, 0.5, 0)), Vector3(0.03, 0.12, 0.42), b)


## A lamp standard: a fluted iron column on a base, a lantern with a glowing
## globe. The column is the collider (solids()).
static func _lamp(lvl: Level, parts: Dictionary, at: Vector3) -> void:
	var iron := Arch.part(lvl, parts, Arch.mat(C_IRON, 0.55, 0.3))
	var glow := Arch.part(lvl, parts, Arch.mat(Color(1.0, 0.9, 0.66), 0.3, 0.0, 1.1))
	iron.cylinder(at, 0.2, 0.17, 0.5, 10, true)
	iron.cylinder(at + Vector3(0, 0.5, 0), 0.12, 0.07, LAMP_H - 1.1, 10, true)
	iron.cylinder(at + Vector3(0, LAMP_H - 0.6, 0), 0.11, 0.14, 0.12, 10, true)
	iron.box(at + Vector3(0, LAMP_H - 0.9, 0), Vector3(0.7, 0.05, 0.05))  # the ladder bar
	iron.cylinder(at + Vector3(0, LAMP_H - 0.48, 0), 0.14, 0.24, 0.1, 8, true)
	glow.cylinder(at + Vector3(0, LAMP_H - 0.38, 0), 0.2, 0.24, 0.5, 8, true)
	iron.cylinder(at + Vector3(0, LAMP_H + 0.12, 0), 0.3, 0.05, 0.28, 8, true)


## An iron railing from `a` to `b` (unmirrored), 1.05 m: rails and bars.
static func _rail(lvl: Level, parts: Dictionary, a: Vector3, b: Vector3) -> void:
	var iron := Arch.part(lvl, parts, Arch.mat(C_IRON, 0.55, 0.3))
	var length := a.distance_to(b)
	var d := (b - a) / length
	var basis := Basis(d, Vector3.UP, d.cross(Vector3.UP))
	var mid := (a + b) / 2.0
	for y in [0.12, 1.0]:
		iron.box(mid + Vector3(0, y, 0), Vector3(length, 0.05, 0.05), basis)
	var n := maxi(2, floori(length / 0.14))
	for i in n + 1:
		iron.box(a + d * (length * i / n) + Vector3(0, 0.56, 0), Vector3(0.022, 0.92, 0.022), basis)
	for i in maxi(1, floori(length / 1.4)) + 1:
		var p := a + d * minf(length, i * 1.4)
		iron.box(p + Vector3(0, 0.55, 0), Vector3(0.06, 1.1, 0.06), basis)
		iron.cylinder(p + Vector3(0, 1.1, 0), 0.05, 0.0, 0.12, 6, false)


## The terrace across the road: GBOutdoors' neighbour fronts, facing the bank.
static func _terrace(lvl: Level) -> void:
	var parts := {}
	var axes := Basis(Vector3.RIGHT, Vector3.UP, Vector3.FORWARD)
	var frontage: float = TERRACE[1]
	for lot in int(TERRACE[2]):
		var origin := Vector3(float(TERRACE[0]) + frontage * (lot + 0.5), 0, EDGE + 0.32)
		GBOutdoors._neighbour_building(lvl, parts, origin, axes, frontage, lot % 3)
	for mesh in Arch.emit(lvl, "StreetTerrace", parts, true):  # i18n-ignore (node names)
		mesh.set_meta("storey", 0)
		mesh.set_meta("no_batch", true)  # taller than a storey's batch may be
