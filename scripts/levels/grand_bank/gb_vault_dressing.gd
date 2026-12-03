class_name GBVaultDressing
extends RefCounted
## The vault (D12, B2) dressed as the heist's big moment (stage 6; the owner saw
## it as the weakest room: "a big grey room with bags on pallets"). Brass and
## steel on the pack's jade:
##
## - a jade wainscot with a brass rail and skirting, and brass pilasters, on
##   every wall (the district's grey bands skip the vault: GBDressing.BAND_SKIP);
## - banks of steel deposit drawers with brass pulls along both side walls;
## - the bullion cage drawn as bars (its collision is the same solid box as
##   before: GBLayers._cage), with steel shelving of stacked gold bars along the
##   back wall behind it, lit by a spot;
## - the great round door seen from inside: a steel disc with brass rings, a
##   spoked handwheel and locking bolts on the door's inner face (it swings
##   with the door), and a brass ring round the doorway in the wall;
## - a brass-and-jade compass inlaid in the floor, and a strong overhead light.
##
## Visual only: nothing here has a collider, and stage 2's rules and loot are
## untouched (the cart, the pallets' bags, the eight bars, the cage's slot).
## Placed unmirrored; Arch.Buf mirrors. Batched with the rest (meshes on the
## level), except the door's face, which swings with the door.

const B2 := -7.4
## The vault's inside faces (the room is x -8..8, z -24..-8; walls 0.3 thick).
const X_IN := 7.85
const Z_DOOR := -23.85
const Z_BACK := -8.15
const CAGE := Rect2(-6, -12, 12, 4)  # GBLayers.CAGE
const GATE_W := 1.8
const DOOR_W := 3.0  # the vault door's opening, centred on x 0
const DOOR_H := 2.6
const SPUR := Vector2(-15.0, -13.0)  # the spur's drill wall in the west wall (z range)
const WAINSCOT_H := 1.0
## Drawer banks along a side wall: z ranges (clear of the cash cages and the spur).
const DRAWER_RUNS: Array[Vector2] = [Vector2(-23.6, -21.2), Vector2(-18.3, -15.3), Vector2(-12.6, -8.5)]
const GOLD := Color(1.0, 0.77, 0.24)
const LIGHT := Color(1.0, 0.88, 0.7)

static var last_ms := 0.0


static func build(lvl: GrandBankLevel) -> void:
	var t0 := Time.get_ticks_usec()
	var parts := {}
	var brass := GBFurniture.material("brass")
	var steel := GBFurniture.material("steel")
	var dark := GBFurniture.material("dark")
	var jade := Arch.mat(GBLandmarks.JADE, 0.48)
	var gold := Arch.mat(GOLD, 0.28, 0.85, 0.12)
	_walls(Arch.part(lvl, parts, jade), Arch.part(lvl, parts, brass))
	_drawers(Arch.part(lvl, parts, steel), Arch.part(lvl, parts, dark), Arch.part(lvl, parts, brass))
	_cage_bars(Arch.part(lvl, parts, steel), Arch.part(lvl, parts, brass))
	_shelves(Arch.part(lvl, parts, steel), Arch.part(lvl, parts, gold))
	_door_ring(Arch.part(lvl, parts, brass), Arch.part(lvl, parts, steel))
	_floor(Arch.part(lvl, parts, jade), Arch.part(lvl, parts, brass))
	_coffers(Arch.part(lvl, parts, dark), Arch.part(lvl, parts, brass))
	_lamps(Arch.part(lvl, parts, brass), Arch.part(lvl, parts, Arch.mat(LIGHT, 0.3, 0.0, 2.0)))
	for mi in Arch.emit(lvl, "VaultDress", parts, false):  # i18n-ignore (node names)
		mi.set_meta("storey", -2)
	_lights(lvl)
	_door_face(lvl)
	_gate_bars(lvl)
	last_ms = (Time.get_ticks_usec() - t0) / 1000.0


# --- Walls --------------------------------------------------------------------------------------

## Spans [a, b] of a wall line minus the openings in it.
static func _spans(lo: float, hi: float, gaps: Array) -> Array:
	var out := [[lo, hi]]
	for g: Vector2 in gaps:
		var next := []
		for s: Array in out:
			if g.y <= s[0] or g.x >= s[1]:
				next.append(s)
				continue
			if g.x > s[0]:
				next.append([s[0], g.x])
			if g.y < s[1]:
				next.append([g.y, s[1]])
		out = next
	return out


static func _walls(jade: Arch.Buf, brass: Arch.Buf) -> void:
	var y := B2
	# [axis along, the line, from, to, the face's outward normal, gaps]
	var walls := [
		["x", Z_DOOR, -X_IN, X_IN, Vector3.BACK, [Vector2(-DOOR_W / 2.0 - 0.05, DOOR_W / 2.0 + 0.05)]],
		["x", Z_BACK, -X_IN, X_IN, Vector3.FORWARD, []],
		["z", -X_IN, Z_DOOR, Z_BACK, Vector3.RIGHT, [Vector2(SPUR.x - 0.05, SPUR.y + 0.05)]],
		["z", X_IN, Z_DOOR, Z_BACK, Vector3.LEFT, []],
	]
	for w: Array in walls:
		var out: Vector3 = w[4]
		for s: Array in _spans(float(w[2]), float(w[3]), w[5]):
			var a := float(s[0])
			var b := float(s[1])
			var mid := (a + b) / 2.0
			var len := b - a
			var size := Vector3(len, 0, 0) if w[0] == "x" else Vector3(0, 0, len)
			var at := Vector3(mid, 0, float(w[1])) if w[0] == "x" else Vector3(float(w[1]), 0, mid)
			# Jade panel, a brass rail on top and a brass skirting, each a little proud.
			_slab(jade, at + out * 0.02 + Vector3(0, y + 0.12 + (WAINSCOT_H - 0.12) / 2.0, 0), size, WAINSCOT_H - 0.12, 0.04)
			_slab(brass, at + out * 0.035 + Vector3(0, y + WAINSCOT_H + 0.03, 0), size, 0.07, 0.07)
			_slab(brass, at + out * 0.03 + Vector3(0, y + 0.06, 0), size, 0.12, 0.06)
			# Brass pilasters every 2.4 m, floor to ceiling, and a brass frieze band.
			_slab(brass, at + out * 0.025 + Vector3(0, y + 3.05, 0), size, 0.1, 0.05)
			var n := int(len / 2.4)
			for i in range(1, n + 1):
				var t := a + len * i / float(n + 1)
				var p := Vector3(t, 0, float(w[1])) if w[0] == "x" else Vector3(float(w[1]), 0, t)
				var ps := Vector3(0.22, 0, 0) if w[0] == "x" else Vector3(0, 0, 0.22)
				_slab(brass, p + out * 0.05 + Vector3(0, y + 1.75, 0), ps, Level.WALL_H, 0.1)


## A flat box on a wall: `along` (x or z length, the other 0), `h` tall, `d` deep.
static func _slab(b: Arch.Buf, center: Vector3, along: Vector3, h: float, d: float) -> void:
	b.box(center, Vector3(along.x, h, d) if along.x > 0.0 else Vector3(d, h, along.z))


# --- Deposit drawers ------------------------------------------------------------------------------

static func _drawers(steel: Arch.Buf, dark: Arch.Buf, brass: Arch.Buf) -> void:
	for side: float in [-1.0, 1.0]:
		var face := X_IN * side
		var inward := -side
		for run: Vector2 in DRAWER_RUNS:
			var len := run.y - run.x
			var cz := (run.x + run.y) / 2.0
			# The casing: dark, 0.24 deep, from the skirting to 2.7 m.
			dark.box(Vector3(face + inward * 0.12, B2 + 1.4, cz), Vector3(0.24, 2.6, len))
			var cols := maxi(1, int(len / 0.42))
			var rows := 7
			var w := len / cols
			for c in cols:
				for r in rows:
					var z := run.x + w * (c + 0.5)
					var y := B2 + 0.32 + r * 0.34
					steel.box(Vector3(face + inward * 0.25, y, z), Vector3(0.03, 0.29, w - 0.05))
					brass.box(Vector3(face + inward * 0.275, y, z), Vector3(0.02, 0.04, 0.12))


# --- The bullion cage's bars and the gold shelving ----------------------------------------------------

static func _cage_bars(steel: Arch.Buf, brass: Arch.Buf) -> void:
	var y0 := B2
	var h := 2.4
	var n := CAGE.position.y
	# [from, to] along each side: the north side either side of the gate, then west and east.
	var runs := [
		[Vector3(CAGE.position.x, 0, n), Vector3(-GATE_W / 2.0, 0, n)],
		[Vector3(GATE_W / 2.0, 0, n), Vector3(CAGE.end.x, 0, n)],
		[Vector3(CAGE.position.x, 0, n), Vector3(CAGE.position.x, 0, CAGE.end.y)],
		[Vector3(CAGE.end.x, 0, n), Vector3(CAGE.end.x, 0, CAGE.end.y)],
	]
	for r: Array in runs:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var len := a.distance_to(b)
		var dir := (b - a) / len
		var along_x := absf(dir.x) > 0.5
		var rail := Vector3(len, 0.06, 0.08) if along_x else Vector3(0.08, 0.06, len)
		var mid := (a + b) / 2.0
		for ry: float in [0.05, 1.2, h - 0.05]:
			brass.box(mid + Vector3(0, y0 + ry, 0), rail)
		var bars := int(len / 0.16)
		for i in bars + 1:
			var p := a + dir * (len * i / float(bars))
			steel.box(p + Vector3(0, y0 + h / 2.0, 0), Vector3(0.035, h, 0.035))


static func _shelves(steel: Arch.Buf, gold: Arch.Buf) -> void:
	var z := Z_BACK - 0.25
	var x0 := CAGE.position.x + 0.4
	var x1 := CAGE.end.x - 0.4
	var bays := 4
	var bw := (x1 - x0) / bays
	for i in bays + 1:
		steel.box(Vector3(x0 + bw * i, B2 + 1.1, z), Vector3(0.06, 2.2, 0.45))
	for sy: float in [0.35, 0.95, 1.55, 2.15]:
		steel.box(Vector3((x0 + x1) / 2.0, B2 + sy, z), Vector3(x1 - x0, 0.04, 0.45))
		if sy > 2.0:
			continue
		# Stacked bars on each shelf: two layers, the top one crosswise and shorter.
		for bay in bays:
			var cx := x0 + bw * (bay + 0.5)
			for k in 5:
				var bx := cx + (k - 2) * 0.27
				gold.box(Vector3(bx, B2 + sy + 0.06, z), Vector3(0.24, 0.08, 0.36))
			for k in 4:
				var bx := cx + (k - 1.5) * 0.27
				gold.box(Vector3(bx, B2 + sy + 0.14, z), Vector3(0.22, 0.08, 0.3))
			gold.box(Vector3(cx, B2 + sy + 0.22, z), Vector3(0.5, 0.08, 0.26))


# --- The round door ------------------------------------------------------------------------------

## The doorway's ring in the wall, round the opening (its inside faces the vault).
static func _door_ring(brass: Arch.Buf, steel: Arch.Buf) -> void:
	var c := Vector3(0, B2 + 1.3, Z_DOOR + 0.04)
	var r_in := 2.0  # clear of the opening's corners (1.98 m from the centre)
	var r_out := 2.18
	var sides := 40
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p := [c + Vector3(cos(a0) * r_in, sin(a0) * r_in, 0), c + Vector3(cos(a1) * r_in, sin(a1) * r_in, 0),
			c + Vector3(cos(a1) * r_out, sin(a1) * r_out, 0), c + Vector3(cos(a0) * r_out, sin(a0) * r_out, 0)]
		if (p[0] as Vector3).y < B2 + 0.02 or (p[1] as Vector3).y < B2 + 0.02:
			continue  # below the floor
		brass.quad(p[0], p[1], p[2], p[3], Vector3.BACK)
	# Steel bolt heads round the ring.
	for i in 16:
		var a := TAU * i / 16.0
		var at := c + Vector3(cos(a) * 2.09, sin(a) * 2.09, 0.03)
		if at.y > B2 + 0.1:
			steel.box(at, Vector3(0.09, 0.09, 0.06))


## The door's inner face: a disc, rings, a spoked handwheel and locking bolts,
## under the door's own mesh so they swing with it (DoorSwing moves "Mesh").
static func _door_face(lvl: GrandBankLevel) -> void:
	var door := lvl.vault_door
	if door == null or door.get_node_or_null("Mesh") == null:
		return
	var mesh_node := door.get_node("Mesh") as MeshInstance3D
	var parts := {}
	var steel := Arch.part(lvl, parts, Arch.mat(Color(0.6, 0.62, 0.66), 0.3, 0.7))
	var brass := Arch.part(lvl, parts, GBFurniture.material("brass"))
	var dark := Arch.part(lvl, parts, GBFurniture.material("dark"))
	# Local to the door's centre: its faces are at z ±0.2; +z is the vault side.
	for face: float in [1.0, -1.0]:
		var z := 0.2 * face
		_disc(steel, Vector3(0, 0, z + 0.03 * face), 1.25, 0.03, face)
		_disc(brass, Vector3(0, 0, z + 0.065 * face), 1.08, 0.008, face, 0.98)
		_disc(brass, Vector3(0, 0, z + 0.065 * face), 0.45, 0.008, face, 0.36)
		_disc(dark, Vector3(0, 0, z + 0.07 * face), 0.12, 0.05, face)
		for i in 6:  # the handwheel's spokes
			var a := TAU * i / 6.0
			var tip := Vector3(cos(a), sin(a), 0) * 0.4
			brass.box(tip / 2.0 + Vector3(0, 0, z + 0.09 * face), Vector3(0.05 + absf(tip.x), 0.05 + absf(tip.y), 0.04))
		if face > 0.0:
			for i in 8:  # the locking bolts round the rim, on the vault side
				var a := TAU * i / 8.0
				steel.box(Vector3(cos(a) * 1.15, sin(a) * 1.15, z + 0.1), Vector3(0.16, 0.16, 0.1))
	for mi in Arch.emit(lvl, "VaultDoorFace", parts, false, mesh_node):  # i18n-ignore (node names)
		mi.set_meta("no_batch", true)


## The cage's gate drawn as bars too, under its own mesh node (which hides
## when the gate opens), so it opens with them.
static func _gate_bars(lvl: GrandBankLevel) -> void:
	var gate := lvl.cage
	var mesh_node := gate.get_node_or_null("Mesh") as MeshInstance3D if gate != null else null
	if mesh_node == null or not mesh_node.mesh is BoxMesh:
		return
	var size := (mesh_node.mesh as BoxMesh).size
	var parts := {}
	var steel := Arch.part(lvl, parts, GBFurniture.material("steel"))
	var brass := Arch.part(lvl, parts, GBFurniture.material("brass"))
	var w := size.x if size.x > size.z else size.z
	var along := Vector3.RIGHT if size.x > size.z else Vector3.BACK
	for ry: float in [-size.y / 2.0 + 0.05, 0.0, size.y / 2.0 - 0.05]:
		brass.box(Vector3(0, ry, 0), along * w + Vector3(0, 0.06, 0) + (Vector3(0, 0, 0.08) if along.x > 0.5 else Vector3(0.08, 0, 0)))
	var bars := int(w / 0.16)
	for i in bars + 1:
		steel.box(along * (-w / 2.0 + w * i / float(bars)), Vector3(0.035, size.y, 0.035))
	brass.box(along * (w / 2.0 - 0.25) + Vector3(0, 0, 0), Vector3(0.12, 0.2, 0.12))  # the lock
	mesh_node.mesh = null  # the plain steel box: the bars stand in its place
	for mi in Arch.emit(lvl, "CageGateBars", parts, false, mesh_node):  # i18n-ignore (node names)
		mi.set_meta("no_batch", true)


## A disc (or a ring from `r_in`) facing ±z, `depth` thick.
static func _disc(b: Arch.Buf, c: Vector3, r: float, depth: float, face: float, r_in := 0.0) -> void:
	var sides := 32
	var n := Vector3(0, 0, face)
	var front := c + n * depth / 2.0
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), sin(a0), 0)
		var d1 := Vector3(cos(a1), sin(a1), 0)
		if r_in > 0.0:
			b.quad(front + d0 * r_in, front + d1 * r_in, front + d1 * r, front + d0 * r, n)
		else:
			b.tri(front, front + d0 * r, front + d1 * r, n)
		b.quad(c + d0 * r - n * depth / 2.0, c + d1 * r - n * depth / 2.0, front + d1 * r, front + d0 * r, (d0 + d1).normalized())


# --- The floor and the light ---------------------------------------------------------------------

static func _floor(jade: Arch.Buf, brass: Arch.Buf) -> void:
	var c := Vector3(1.0, B2 + 0.006, -15.0)  # between the pallets and the cage, clear of the cart
	_flat_ring(jade, c, 0.0, 1.5, 36)
	_flat_ring(brass, c + Vector3(0, 0.002, 0), 1.5, 1.65, 36)
	_flat_ring(brass, c + Vector3(0, 0.002, 0), 0.55, 0.62, 24)
	for i in 8:  # the compass's points
		var a := TAU * i / 8.0
		var r := 1.4 if i % 2 == 0 else 0.9
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x) * 0.12
		brass.tri(c + Vector3(0, 0.003, 0) + d * r, c + Vector3(0, 0.003, 0) + s, c + Vector3(0, 0.003, 0) - s, Vector3.UP)


static func _flat_ring(b: Arch.Buf, c: Vector3, r_in: float, r: float, sides: int) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		if r_in <= 0.0:
			b.tri(c, c + d0 * r, c + d1 * r, Vector3.UP)
		else:
			b.quad(c + d0 * r_in, c + d1 * r_in, c + d1 * r, c + d0 * r, Vector3.UP)


## A coffered steel ceiling: deep beams every COFFER m each way, brass-edged.
const COFFER := 2.0


static func _coffers(dark: Arch.Buf, brass: Arch.Buf) -> void:
	var y := B2 + Level.WALL_H - 0.14
	var x := -X_IN + COFFER
	while x < X_IN - 0.5:
		dark.box(Vector3(x, y, (Z_DOOR + Z_BACK) / 2.0), Vector3(0.22, 0.28, Z_BACK - Z_DOOR))
		brass.box(Vector3(x, y - 0.15, (Z_DOOR + Z_BACK) / 2.0), Vector3(0.26, 0.03, Z_BACK - Z_DOOR))
		x += COFFER
	var z := Z_DOOR + COFFER
	while z < Z_BACK - 0.5:
		dark.box(Vector3(0, y, z), Vector3(2.0 * X_IN, 0.28, 0.22))
		brass.box(Vector3(0, y - 0.15, z), Vector3(2.0 * X_IN, 0.03, 0.26))
		z += COFFER


## Three brass pendant lamps down the room's middle.
static func _lamps(brass: Arch.Buf, glow: Arch.Buf) -> void:
	for z: float in LAMP_Z:
		var top := Vector3(0, B2 + Level.WALL_H, z)
		brass.box(top + Vector3(0, -0.3, 0), Vector3(0.03, 0.6, 0.03))
		brass.cylinder(top + Vector3(0, -0.85, 0), 0.55, 0.12, 0.3, 16, true, false)
		glow.cylinder(top + Vector3(0, -0.9, 0), 0.4, 0.4, 0.05, 16, false, true)


const LAMP_Z: Array[float] = [-20.0, -15.0, -10.5]


static func _lights(lvl: GrandBankLevel) -> void:
	for i in LAMP_Z.size():
		var l := OmniLight3D.new()
		l.name = "VaultLamp"
		l.position = lvl._m(Vector3(0, B2 + Level.WALL_H - 1.05, LAMP_Z[i]))
		l.light_color = LIGHT
		l.light_energy = 2.4 if i == 1 else 1.6
		l.omni_range = 9.0
		l.omni_attenuation = 0.8
		lvl.add_child(l, true)
	# A spot on the gold shelves behind the cage.
	var s := SpotLight3D.new()
	s.name = "VaultGoldSpot"
	s.light_color = Color(1.0, 0.85, 0.55)
	s.light_energy = 3.0
	s.spot_range = 7.0
	s.spot_angle = 50.0
	lvl.add_child(s, true)
	s.position = lvl._m(Vector3(0, B2 + 3.2, -12.5))
	s.look_at_from_position(s.position, lvl._m(Vector3(0, B2 + 1.0, Z_BACK)), Vector3.UP)
