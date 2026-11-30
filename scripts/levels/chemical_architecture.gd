class_name ChemicalArchitecture
extends RefCounted
## Desert Chemical Supply's architecture (#259, the Arch kit pass): a
## sun-bleached desert warehouse. Sand-coloured corrugated cladding with a
## dusty plinth and rust streaks, a corrugated sawtooth north-light block on the
## warehouse roof, pipework along the walls, a faded name board; the gatehouse
## under a little pitched tin roof; chain-link and barbed-wire tops on the
## fence; two rusty water tanks on stilts; a dusty yard with scrub, rocks and a
## desert tree or two, and a roadside sign. Inside: steel trusses under the
## roof, painted aisles, a hazard-striped cage with placards, paint per room.
##
## Gameplay stays as it was: every room, coordinate, way in and job is the
## level's own (chemical_level.gd). What's solid here is placed clear of the
## ways in, the guards' posts, the spawn points, the van zone and the tool rack
## (tests/unit/test_chemical_arch.gd checks it); the rest is visual only, thin at
## walking height or above 2.75 m.

const UP := ChemicalLevel.UP
const ROOF := ChemicalLevel.ROOF
const B := ChemicalLevel.B

## The water tanks on stilts: each stands on four solid legs (LEG_R) at its
## corners, TANK_LEG from its centre; the tank itself is overhead (visual).
const TANKS: Array[Vector3] = [Vector3(-30, 0, -28), Vector3(33.5, 0, -7)]
const TANK_LEG := 1.1
const LEG_R := 0.1
## Rocks and scrub (solid, [floor point, radius]); desert trees (solid trunks).
const ROCKS := [[Vector3(-36, 0, 14), 0.6], [Vector3(-31, 0, 16.5), 0.45], [Vector3(-12, 0, 16), 0.5], [Vector3(8, 0, 15.5), 0.4],
	[Vector3(20, 0, 17), 0.55], [Vector3(34, 0, 15), 0.5], [Vector3(-38, 0, 6), 0.45], [Vector3(-37.5, 0, -57.5), 0.6],
	[Vector3(-37, 0, -4.5), 0.45], [Vector3(33, 0, -57.8), 0.5]]
const TREES: Array[Vector3] = [Vector3(-24, 0, 17.5), Vector3(26, 0, 17.8)]
## The roadside sign's two posts (solid).
const SIGN_POSTS: Array[Vector3] = [Vector3(-27.2, 0, 0.8), Vector3(-24.8, 0, 0.8)]
## The north-light block on the warehouse roof (solid: a plinth under four
## glazed teeth, too tall to climb): its footprint (x/z) and height.
const NORTH_LIGHT := Rect2(2.0, -30.0, 14.0, 12.0)
const NORTH_LIGHT_H := 1.5

## The roadside sign's text (a translation key: the Label3D translates it).
const NAME_TEXT := "Desert Chemical Supply"
## Rocks reach this far past their radius (the second blob): their colliders too.
const ROCK_REACH := 1.25

const C_SAND := Color(0.82, 0.74, 0.6)
const C_SAND_DARK := Color(0.68, 0.6, 0.47)
const C_DUST := Color(0.6, 0.5, 0.38)
const C_RUST := Color(0.5, 0.27, 0.15)
const C_STEEL := Color(0.45, 0.46, 0.45)
const C_TIN := Color(0.58, 0.32, 0.2)
const C_HAZARD := Color(0.88, 0.7, 0.15)


static func build(lvl: ChemicalLevel) -> void:
	_cladding(lvl)
	_roof(lvl)
	_gatehouse(lvl)
	_fence(lvl)
	_tanks(lvl)
	_desert(lvl)
	_signs(lvl)
	_pipes(lvl)
	_inside(lvl)


# --- Walls: paint, corrugation, rust --------------------------------------------------

## The warehouse's outside: sun-bleached sand paint with a dusty plinth, darker
## flutes (corrugation) and rust streaks under the roof line, only where a wall
## really is (doors, the fire exit and the header gaps stay as they are).
static func _cladding(lvl: ChemicalLevel) -> void:
	var lines := [
		[Vector3(-8, 0, -16), Vector3.RIGHT, 44.0, Vector3.BACK],
		[Vector3(-8, 0, -48), Vector3.RIGHT, 44.0, Vector3.FORWARD],
		[Vector3(-8, 0, -48), Vector3.BACK, 32.0, Vector3.LEFT],
		[Vector3(36, 0, -48), Vector3.BACK, 32.0, Vector3.RIGHT],
	]
	var low := Arch.wall_boxes(lvl, 0.0)
	var high := Arch.wall_boxes(lvl, UP)
	var parts := {}
	var flutes := Arch.part(lvl, parts, Arch.mat(C_SAND_DARK, 0.8, 0.2))
	var rust := Arch.part(lvl, parts, Arch.mat(C_RUST, 0.9))
	var rng := Arch._rng(Vector3(14, 0, -32))
	for l: Array in lines:
		for band: Array in [[low, 0.0, 1.2, C_DUST], [low, 1.2, Level.WALL_H, C_SAND], [high, Level.WALL_H, ROOF, C_SAND]]:
			var runs := Arch.wall_runs(band[0], l[0], l[1], l[2], band[1], band[2])
			Arch._paint_runs(lvl, parts, l, runs, 0.0, band[3], Color(0, 0, 0, 0), 0.0, 0.9)
			for run: Array in runs:
				var out: Vector3 = l[3]
				var face: float = run[4] if out.x + out.z > 0.0 else run[3]
				for iv: Vector2 in run[2]:
					_flutes(flutes, l, run, face + (out.x + out.z) * 0.012, iv.x, iv.y)
					if iv.y > ROOF - 0.1:
						var t: float = run[0] + 0.6
						while t < run[1] - 0.6:
							var len := rng.randf_range(0.8, 2.6)
							_streak(rust, l, t, face + (out.x + out.z) * 0.016, iv.y - 0.3 - len, iv.y - 0.3, rng.randf_range(0.08, 0.2))
							t += rng.randf_range(2.5, 6.0)
	Arch.emit(lvl, "Cladding", parts, false)  # i18n-ignore (node names)
	# The fire exit (a breach the police kick in): painted like the wall
	# outside too, on the breach itself, so it hides with it.
	for body: StaticBody3D in lvl.find_children("Breach*", "StaticBody3D", true, false):
		var own: Array[AABB] = []
		for c in body.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
				var size: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
				var box := Arch._to_level(lvl, c) * AABB(-size / 2.0, size)
				if lvl.mirrored:
					box.position.x = -(box.position.x + box.size.x)
				own.append(box)
		var bparts := {}
		for l: Array in lines:
			Arch._paint_runs(lvl, bparts, l, Arch.wall_runs(own, l[0], l[1], l[2], 0.0, 1.2), 0.0, C_DUST, Color(0, 0, 0, 0), 0.0, 0.9)
			Arch._paint_runs(lvl, bparts, l, Arch.wall_runs(own, l[0], l[1], l[2], 1.2, Level.WALL_H), 0.0, C_SAND, Color(0, 0, 0, 0), 0.0, 0.9)
		for mi in Arch.emit(lvl, "Paint", bparts, false, body):  # i18n-ignore (node names)
			mi.transform = Arch._to_level(lvl, body).affine_inverse()
	# The eaves trim round the top.
	for l: Array in lines:
		var a: Vector3 = l[0]
		Arch.band(lvl, a, a + (l[1] as Vector3) * float(l[2]), l[3], ROOF - 0.25, ROOF, 0.08, C_SAND_DARK, Level.WALL_T / 2.0, true)


## Vertical flutes every half metre along a wall run (on the wall line `l`),
## between heights y0 and y1, on the face at `face` (its coordinate across).
static func _flutes(b: Arch.Buf, l: Array, run: Array, face: float, y0: float, y1: float) -> void:
	var dir: Vector3 = l[1]
	var out: Vector3 = l[3]
	var t: float = run[0] + 0.25
	while t < run[1] - 0.1:
		var p := _on_face(l, t, face)
		b.quad(p - dir * 0.07 + Vector3(0, y0, 0), p + dir * 0.07 + Vector3(0, y0, 0), p + dir * 0.07 + Vector3(0, y1, 0),
			p - dir * 0.07 + Vector3(0, y1, 0), out)
		t += 0.5


## A rust streak `w` wide at `t` along line `l`, from y0 down... up to y1.
static func _streak(b: Arch.Buf, l: Array, t: float, face: float, y0: float, y1: float, w: float) -> void:
	var dir: Vector3 = l[1]
	var p := _on_face(l, t, face)
	b.quad(p - dir * w / 2.0 + Vector3(0, y0, 0), p + dir * w / 2.0 + Vector3(0, y0, 0), p + dir * w + Vector3(0, y1, 0),
		p - dir * w + Vector3(0, y1, 0), l[3])


## The floor point `t` along wall line `l`, moved across onto the face at `face`.
static func _on_face(l: Array, t: float, face: float) -> Vector3:
	var p: Vector3 = (l[0] as Vector3) + (l[1] as Vector3) * t
	var out: Vector3 = l[3]
	if absf(out.z) > 0.5:
		p.z = face
	else:
		p.x = face
	return Vector3(p.x, 0, p.z)


# --- The roof ------------------------------------------------------------------------------

## A corrugated sawtooth north-light block on the warehouse roof (solid cover,
## glazing to the north; its collider is the block's full height, so nobody
## climbs it), copings on the parapets.
static func _roof(lvl: ChemicalLevel) -> void:
	var r := NORTH_LIGHT
	var plinth := NORTH_LIGHT_H - 1.0
	var parts := {}
	Arch.part(lvl, parts, Arch.mat(C_SAND_DARK, 0.85)).box(Vector3(r.get_center().x, ROOF + plinth / 2.0, r.get_center().y),
		Vector3(r.size.x, plinth, r.size.y))
	# Corrugation on the teeth's slopes: darker ribs down each one.
	var rib := Arch.part(lvl, parts, Arch.mat(C_TIN.darkened(0.35), 0.7, 0.3))
	# Twelve steep teeth (1 m deep, 1 m tall): the solid box over them hides
	# little more than a sliver behind each glazed face.
	var teeth := 12
	var y := ROOF + plinth
	for i in teeth:
		var za := r.position.y + r.size.y * i / teeth
		var zb := r.position.y + r.size.y * (i + 1) / teeth
		var x := r.position.x + 0.2
		while x < r.end.x - 0.1:
			rib.quad(Vector3(x, y + 1.0 + 0.012, za), Vector3(x + 0.12, y + 1.0 + 0.012, za), Vector3(x + 0.12, y + 0.012, zb),
				Vector3(x, y + 0.012, zb), Vector3(0, 1, 0.4))
			x += 0.5
	Arch.emit(lvl, "NorthLightPlinth", parts)  # i18n-ignore (node names)
	Arch.sawtooth_roof(lvl, AABB(Vector3(r.position.x, y, r.position.y), Vector3(r.size.x, 1, r.size.y)), teeth, 1.0, true,
		C_TIN, Color(0.5, 0.6, 0.62))
	var shape := BoxShape3D.new()
	shape.size = Vector3(r.size.x, NORTH_LIGHT_H, r.size.y)
	Arch._solid(lvl, "NorthLight", Transform3D(Basis(), lvl._m(Vector3(r.get_center().x, ROOF + NORTH_LIGHT_H / 2.0, r.get_center().y))), shape)  # i18n-ignore (node names)
	for seg in [[Vector3(-8, 0, -16), Vector3(36, 0, -16)], [Vector3(-8, 0, -48), Vector3(36, 0, -48)],
			[Vector3(-8, 0, -48), Vector3(-8, 0, -16)], [Vector3(36, 0, -48), Vector3(36, 0, -41.2)], [Vector3(36, 0, -38.8), Vector3(36, 0, -16)]]:
		var along_x: bool = absf(seg[0].x - seg[1].x) > 1.0
		Arch.band(lvl, seg[0], seg[1], Vector3.BACK if along_x else Vector3.RIGHT, ROOF + Level.EDGE_H, ROOF + Level.EDGE_H + 0.08, 0.32,
			C_SAND_DARK, -0.16, false)


# --- The gatehouse -----------------------------------------------------------------------

## The watchman's gatehouse: a little pitched tin roof, stucco paint, a dusty plinth.
static func _gatehouse(lvl: ChemicalLevel) -> void:
	Arch.gable_roof(lvl, AABB(Vector3(-12.15, Level.ROOF_Y, -8.15), Vector3(6.3, 1, 6.3)), 1.3, true, 0.35, C_TIN, C_SAND)
	var lines := [
		[Vector3(-12, 0, -2), Vector3.RIGHT, 6.0, Vector3.BACK],
		[Vector3(-12, 0, -8), Vector3.RIGHT, 6.0, Vector3.FORWARD],
		[Vector3(-12, 0, -8), Vector3.BACK, 6.0, Vector3.LEFT],
		[Vector3(-6, 0, -8), Vector3.BACK, 6.0, Vector3.RIGHT],
	]
	var boxes := Arch.wall_boxes(lvl, 0.0)
	var parts := {}
	for l: Array in lines:
		Arch._paint_runs(lvl, parts, l, Arch.wall_runs(boxes, l[0], l[1], l[2], 0.0, 1.0), 0.0, C_DUST, Color(0, 0, 0, 0), 0.0, 0.9)
		Arch._paint_runs(lvl, parts, l, Arch.wall_runs(boxes, l[0], l[1], l[2], 1.0, Level.WALL_H), 0.0, Color(0.88, 0.82, 0.7),
			Color(0, 0, 0, 0), 0.0, 0.9)
	Arch.emit(lvl, "GatehousePaint", parts, false)  # i18n-ignore (node names)
	Arch.paint_room(lvl, Rect2(-12, -8, 6, 6), 0.0, Color(0.78, 0.74, 0.6), Color(0.35, 0.42, 0.4), 1.0)


# --- The fence: chain link and barbed wire -------------------------------------------------

## The yard fence (the level's boxes, read back so every layout fits): posts
## every 3 m, top and bottom rails, a chain-link diamond on both faces, and
## three strands of barbed wire on arms leaning out over the top.
static func _fence(lvl: ChemicalLevel) -> void:
	var parts := {}
	var steel := Arch.part(lvl, parts, Arch.mat(C_STEEL, 0.5, 0.5))
	var link := Arch.part(lvl, parts, Arch.mat(Color(0.62, 0.63, 0.6), 0.45, 0.6))
	var h := ChemicalLevel.FENCE_H
	for run in fence_runs(lvl):
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		var flat := b - a
		var length := flat.length()
		var x := flat.normalized()
		var across := x.cross(Vector3.UP)
		var basis := Basis(x, Vector3.UP, across)
		var n := maxi(1, ceili(length / 3.0))
		for i in n + 1:
			var p := a + flat * float(i) / n
			steel.box(p + Vector3(0, (h + 0.45) / 2.0, 0), Vector3(0.1, h + 0.45, 0.3), basis)
		for yy in [0.1, h - 0.05]:
			steel.box((a + b) / 2.0 + Vector3(0, yy, 0), Vector3(length, 0.06, 0.26), basis)
		# Barbed wire: three strands on top, straight up over the fence line.
		for k in 3:
			var off := Vector3(0, h + 0.15 + k * 0.13, 0)
			steel.box((a + b) / 2.0 + off, Vector3(length, 0.02, 0.02), basis)
		# Chain link: diagonals both ways on both faces (a few mm proud).
		for s: float in [-1.0, 1.0]:
			var f := across * s * 0.105
			var u := 0.0
			while u < length:
				for d: float in [-1.0, 1.0]:
					var u0 := u
					var u1 := u + d * h * 0.7
					var y1 := h - 0.1
					if u1 < 0.0 or u1 > length:
						var cu := clampf(u1, 0.0, length)
						y1 = 0.1 + (h - 0.2) * absf(cu - u0) / absf(u1 - u0)
						u1 = cu
					var p0 := a + x * u0 + f + Vector3(0, 0.1, 0)
					var p1 := a + x * u1 + f + Vector3(0, y1, 0)
					var w := x * 0.012
					link.quad(p0 - w, p0 + w, p1 + w, p1 - w, across * s)
				u += 0.45
	Arch.emit(lvl, "ChainLink", parts, false)  # i18n-ignore (node names)


## The yard fence's runs as [from, to] floor points (unmirrored), read from the
## level's own fence boxes (FENCE_H tall).
static func fence_runs(lvl: Level) -> Array:
	var out := []
	for body in lvl._nav.get_children():
		if not (body is StaticBody3D and str(body.name).begins_with("Fence")):  # i18n-ignore (node names)
			continue
		for c in body.get_children():
			if not (c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D):
				continue
			var size: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
			if absf(size.y - ChemicalLevel.FENCE_H) > 0.01:
				continue
			var p := lvl._m((body as Node3D).position)
			var half := Vector3(size.x / 2.0, 0, 0) if size.x > size.z else Vector3(0, 0, size.z / 2.0)
			out.append([Vector3(p.x, 0, p.z) - half, Vector3(p.x, 0, p.z) + half])
	return out


# --- Water tanks on stilts -------------------------------------------------------------------

## Rusty cylindrical tanks on four solid legs; the tank, its bands, a conical
## lid and a ring beam all above 2.75 m.
static func _tanks(lvl: ChemicalLevel) -> void:
	for t in TANKS:
		var parts := {}
		var rust := Arch.part(lvl, parts, Arch.mat(C_RUST, 0.85, 0.2))
		var band := Arch.part(lvl, parts, Arch.mat(C_RUST.darkened(0.3), 0.8, 0.3))
		var pale := Arch.part(lvl, parts, Arch.mat(Color(0.7, 0.6, 0.5), 0.85))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				Arch.post(lvl, t + Vector3(sx * TANK_LEG, 0, sz * TANK_LEG), LEG_R, 3.2, C_STEEL)
		var steel := Arch.part(lvl, parts, Arch.mat(C_STEEL, 0.5, 0.5))
		for k in 4:
			var d := [Vector3(1, 0, 0), Vector3(0, 0, 1)][k % 2] as Vector3
			var s := 1.0 if k < 2 else -1.0
			steel.box(t + Vector3(0, 3.05, 0) + d.cross(Vector3.UP) * s * TANK_LEG, Vector3(0.1, 0.12, 0.1) + d * 2.2, Basis())
		rust.cylinder(t + Vector3(0, 3.2, 0), 1.4, 1.4, 2.4, 14, false)
		pale.cylinder(t + Vector3(0, 4.3, 0), 1.41, 1.41, 0.3, 14, false)  # the bleached band where the name was
		for yy in [3.25, 5.5]:
			band.cylinder(t + Vector3(0, yy, 0), 1.43, 1.43, 0.08, 14, false)
		rust.cylinder(t + Vector3(0, 5.6, 0), 1.45, 0.15, 0.6, 14, true)
		rust.cylinder(t + Vector3(0, 3.2, 0), 1.4, 1.4, 0.01, 14, false, true)
		Arch.emit(lvl, "WaterTank", parts)  # i18n-ignore (node names)


# --- The desert --------------------------------------------------------------------------

## Dust over the yard and the lane, a concrete apron at the loading doors,
## rocks and scrub (solid), desert trees.
static func _desert(lvl: ChemicalLevel) -> void:
	var holes: Array[Rect2] = [Rect2(-8.15, -48.15, 44.3, 32.3), Rect2(-12.15, -8.15, 6.3, 6.3), Rect2(-24.15, -36.65, 1.9, 6.65)]
	for r in Level.cut_rects(Rect2(-40, -60, 76, 58), holes):
		Arch.pavement(lvl, r, 0.0, 0.012, Color(0.66, 0.58, 0.45))
	Arch.pavement(lvl, Rect2(36.0, -60, 6.0, 60.0), 0.0, 0.012, Color(0.66, 0.58, 0.45))
	Arch.pavement(lvl, Rect2(-6, -16, 22, 5.0), 0.0, 0.016, Color(0.72, 0.7, 0.64))
	# The road: a faded centre line, a dusty verge on the far side.
	var parts := {}
	var line := Arch.part(lvl, parts, Arch.mat(Color(0.86, 0.8, 0.6), 0.9))
	for xx in range(-40, 42, 5):
		line.quad(Vector3(xx, 0.012, 12.9), Vector3(xx + 2.2, 0.012, 12.9), Vector3(xx + 2.2, 0.012, 13.1), Vector3(xx, 0.012, 13.1), Vector3.UP)
	Arch.emit(lvl, "RoadLine", parts, false)  # i18n-ignore (node names)
	Arch.pavement(lvl, Rect2(-42, 14.0, 86, 5.0), 0.0, 0.012, Color(0.7, 0.6, 0.45))
	for rk: Array in ROCKS:
		_rock(lvl, rk[0], rk[1])
	for t in TREES:
		Arch.tree(lvl, t, 4.2, 1.3, Color(0.42, 0.45, 0.25))


## A rock (or a scrub bush, by a coin toss) on floor point `at`, `r` round:
## solid (a cylinder r * ROCK_REACH round, its whole reach), low enough to step
## past, not to climb a fence on.
static func _rock(lvl: ChemicalLevel, at: Vector3, r: float) -> void:
	var rng := Arch._rng(at)
	var parts := {}
	var scrub := rng.randf() < 0.5
	var height := r * (1.1 if scrub else 0.9)
	var m := Arch.mat(Color(0.45, 0.47, 0.3) if scrub else Color(0.62, 0.5, 0.4), 0.95)
	var b := Arch.part(lvl, parts, m)
	b.blob(at + Vector3(0, height * 0.5, 0), r, 0.7, rng)
	if not scrub:
		b.blob(at + Vector3(r * 0.6, height * 0.3, r * 0.3), r * 0.55, 0.6, rng)
	var shape := CylinderShape3D.new()
	shape.radius = r * ROCK_REACH
	shape.height = height
	var body := Arch._solid(lvl, "Rock" if not scrub else "Scrub", Transform3D(Basis(), lvl._m(at + Vector3(0, height / 2.0, 0))), shape)  # i18n-ignore (node names)
	for mi in Arch.emit(lvl, "Mesh", parts, true, body):  # i18n-ignore (node names)
		mi.transform = body.transform.affine_inverse()


# --- Signs ----------------------------------------------------------------------------------

## A faded board behind the warehouse's painted name, and a roadside sign on
## two posts by the street.
static func _signs(lvl: ChemicalLevel) -> void:
	var parts := {}
	Arch.part(lvl, parts, Arch.mat(Color(0.45, 0.58, 0.58), 0.95)).box(Vector3(14, 5.6, -16 + Level.WALL_T / 2.0 + 0.012),
		Vector3(16.0, 1.5, 0.02))
	Arch.part(lvl, parts, Arch.mat(Color(0.6, 0.66, 0.62), 0.95)).box(Vector3(14, 5.6, -16 + Level.WALL_T / 2.0 + 0.008),
		Vector3(16.4, 1.7, 0.012))
	Arch.emit(lvl, "NameBoard", parts, false)  # i18n-ignore (node names)
	for p in SIGN_POSTS:
		Arch.post(lvl, p, 0.08, 4.1, C_STEEL)
	Arch.sign_board(lvl, Vector3(-26, 0, 0.8), Vector3.BACK, 3.4, 3.5, NAME_TEXT, Color(0.75, 0.68, 0.52),
		Color(0.35, 0.22, 0.15), 0.06)
	var rp := {}
	Arch.part(lvl, rp, Arch.mat(Color(0.75, 0.68, 0.52), 0.95)).box(Vector3(-26, 3.5, 0.8), Vector3(3.6, 1.1, 0.08))
	Arch.emit(lvl, "RoadSign", rp)  # i18n-ignore (node names)


# --- Pipework -------------------------------------------------------------------------------

## Pipes along the walls: a run high on the west wall with drops to the ground
## (thin at walking height), one along the north wall, one up the east wall over
## the lane (above the pallet canopy's heads), and pipes along the basement's ceiling.
static func _pipes(lvl: ChemicalLevel) -> void:
	var f := Level.WALL_T / 2.0
	var pc := Color(0.55, 0.5, 0.42)
	var rc := Color(0.6, 0.18, 0.12)
	_run(lvl, "Pipes", Vector3(-8 - f - 0.14, 3.0, -47.0), Vector3(-8 - f - 0.14, 3.0, -17.0), 0.08, pc)  # i18n-ignore (node names)
	_run(lvl, "Pipes", Vector3(-8 - f - 0.14, 3.3, -47.0), Vector3(-8 - f - 0.14, 3.3, -31.0), 0.06, rc)  # i18n-ignore (node names)
	_run(lvl, "Pipes", Vector3(-7.0, 3.0, -48 - f - 0.14), Vector3(9.0, 3.0, -48 - f - 0.14), 0.08, pc)  # i18n-ignore (node names)
	_run(lvl, "Pipes", Vector3(12.8, 3.0, -48 - f - 0.14), Vector3(35.0, 3.0, -48 - f - 0.14), 0.08, pc)  # i18n-ignore (node names)
	# Over the lane: above the heads on the pallet canopy (y 3.7).
	_run(lvl, "Pipes", Vector3(36 + f + 0.14, 6.7, -47.0), Vector3(36 + f + 0.14, 6.7, -17.0), 0.08, pc)  # i18n-ignore (node names)
	# The basement: along the ceiling, clear of the stairs' hole (x -5..-3.4, z -28..-21.5).
	_run(lvl, "BasementPipes", Vector3(-29.5, B + 3.0, -29.5), Vector3(-29.5, B + 3.0, -6.6), 0.08, rc)  # i18n-ignore (node names)
	_run(lvl, "BasementPipes", Vector3(-17.5, B + 3.1, -12.0), Vector3(-0.6, B + 3.1, -12.0), 0.08, pc)  # i18n-ignore (node names)
	_run(lvl, "BasementPipes", Vector3(-17.5, B + 3.1, -29.5), Vector3(-0.6, B + 3.1, -29.5), 0.08, pc)  # i18n-ignore (node names)
	# The drops to the ground: thin (0.11 m proud at most) at walking height.
	var drops := {}
	var dp := Arch.part(lvl, drops, Arch.mat(pc, 0.6, 0.4))
	for z in [-44.0, -21.0]:
		dp.cylinder(Vector3(-8 - f - 0.055, 0.0, z), 0.05, 0.05, 3.0, 8)
		_pipe(dp, Vector3(-8 - f - 0.055, 3.0, z), Vector3(-8 - f - 0.14, 3.0, z), 0.05)
	Arch.emit(lvl, "PipeDrops", drops, false)  # i18n-ignore (node names)


## One pipe run from `a` to `b` as its own mesh (`node_name`), radius `r`.
static func _run(lvl: ChemicalLevel, node_name: String, a: Vector3, b: Vector3, r: float, color: Color) -> void:
	var parts := {}
	_pipe(Arch.part(lvl, parts, Arch.mat(color, 0.6, 0.4)), a, b, r)
	Arch.emit(lvl, node_name, parts, false)


## A straight pipe from `a` to `b`, radius `r` (eight sides).
static func _pipe(buf: Arch.Buf, a: Vector3, b: Vector3, r: float) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.5:
		side = Vector3.RIGHT
	side = side.normalized()
	var up := side.cross(dir).normalized()
	for i in 8:
		var a0 := TAU * i / 8
		var a1 := TAU * (i + 1) / 8
		var d0 := side * cos(a0) + up * sin(a0)
		var d1 := side * cos(a1) + up * sin(a1)
		buf.quad(a + d0 * r, b + d0 * r, b + d1 * r, a + d1 * r, d0 + d1)


# --- Inside -------------------------------------------------------------------------------

## Inside: steel trusses under the roof (between the light rows, over every
## head on the catwalks), painted aisles and walkways, a hazard border and
## placards round the cage, epoxy under the mezzanine, paint per room.
static func _inside(lvl: ChemicalLevel) -> void:
	var parts := {}
	var steel := Arch.part(lvl, parts, Arch.mat(Color(0.38, 0.4, 0.42), 0.55, 0.5))
	var top := ROOF - 0.2
	for x in [0.0, 8.0, 16.0, 24.0]:
		steel.box(Vector3(x, top - 0.05, -32), Vector3(0.16, 0.1, 31.7))
		steel.box(Vector3(x, top - 0.65, -32), Vector3(0.16, 0.1, 31.7))
		var z := -47.6
		while z < -16.6:
			steel.box(Vector3(x, top - 0.35, z + 0.75), Vector3(0.06, 0.06, 1.75), Basis(Vector3.RIGHT, atan2(0.6, 1.5)))
			steel.box(Vector3(x, top - 0.35, z), Vector3(0.06, 0.6, 0.06))
			z += 1.5
	for z in [-24.0, -32.0, -40.0]:  # (short of the roof stairs, x 33.4 on)
		steel.box(Vector3(12.675, top - 0.08, z), Vector3(41.05, 0.12, 0.1))
	Arch.emit(lvl, "Trusses", parts, false)  # i18n-ignore (node names)
	# The floor: a yellow walkway along the front, the cross aisle's edges, the
	# aisle ends; epoxy under the mezzanine; hazard border round the cage.
	var fp := {}
	var paint := Arch.part(lvl, fp, Arch.mat(C_HAZARD, 0.7))
	var h := 0.035
	for z in [-17.6, -31.3, -34.7]:
		paint.quad(Vector3(3.0, h, z - 0.06), Vector3(21.5, h, z - 0.06), Vector3(21.5, h, z + 0.06), Vector3(3.0, h, z + 0.06), Vector3.UP)
	for x in [4.2, 7.8, 8.2, 11.8, 12.2, 15.8, 16.2, 19.8]:
		paint.quad(Vector3(x - 0.05, h, -44.5), Vector3(x + 0.05, h, -44.5), Vector3(x + 0.05, h, -21.5), Vector3(x - 0.05, h, -21.5), Vector3.UP)
	Arch.emit(lvl, "FloorPaint", fp, false)  # i18n-ignore (node names)
	Arch.pavement(lvl, Rect2(22.3, -47.85, 13.55, 25.7), 0.02, 0.02, Color(0.42, 0.45, 0.42))
	Arch.border(lvl, Rect2(-7.85, -47.85, 9.7, 9.7), 0.01, 0.3, C_HAZARD, 0.7)
	# Hazard placards on the cage's front (a few mm proud, either side of the gate).
	var pp := {}
	var plate := Arch.part(lvl, pp, Arch.mat(C_HAZARD.lightened(0.1), 0.6))
	var edge := Arch.part(lvl, pp, Arch.mat(Color(0.12, 0.1, 0.08), 0.6))
	for x in [-6.4, -1.0]:
		var c := Vector3(x, 1.7, -38 + 0.09)
		edge.box(c, Vector3(0.62, 0.62, 0.01), Basis(Vector3.BACK, PI / 4))
		plate.box(c + Vector3(0, 0, 0.006), Vector3(0.52, 0.52, 0.01), Basis(Vector3.BACK, PI / 4))
	Arch.emit(lvl, "Placards", pp, false)  # i18n-ignore (node names)
	# Paint per room.
	Arch.paint_room(lvl, Rect2(-8, -48, 44, 32), 0.0, Color(0.78, 0.72, 0.6), Color(0.5, 0.5, 0.48), 1.2)
	Arch.paint_room(lvl, Rect2(-8, -48, 44, 32), UP, Color(0.78, 0.72, 0.6))
	Arch.paint_room(lvl, Rect2(26, -22, 10, 6), 0.0, Color(0.85, 0.8, 0.66), Color(0.42, 0.36, 0.28), 1.0)
	Arch.paint_room(lvl, Rect2(28, -26, 8, 10), UP, Color(0.66, 0.7, 0.66), Color(0.3, 0.34, 0.32), 1.0)
	Arch.paint_room(lvl, Rect2(28, -48, 8, 8), UP, Color(0.9, 0.9, 0.86), Color(0.55, 0.6, 0.6), 1.0)
	Arch.paint_room(lvl, Rect2(-30, -30, 12, 24), B, Color(0.55, 0.6, 0.56), Color(0.3, 0.36, 0.32), 1.2)
	Arch.paint_room(lvl, Rect2(-18, -30, 18, 24), B, Color(0.6, 0.6, 0.58), Color(0.32, 0.36, 0.4), 1.2)
