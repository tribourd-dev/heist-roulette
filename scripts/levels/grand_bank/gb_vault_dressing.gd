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
	var gold := Arch.mat(GOLD, 0.41, 0.78, 0.12)
	_walls(Arch.part(lvl, parts, jade), Arch.part(lvl, parts, brass))
	_drawers(Arch.part(lvl, parts, steel), Arch.part(lvl, parts, dark), Arch.part(lvl, parts, brass))
	_cage_bars(Arch.part(lvl, parts, steel), Arch.part(lvl, parts, brass))
	_shelves(Arch.part(lvl, parts, steel), Arch.part(lvl, parts, gold))
	_door_ring(Arch.part(lvl, parts, brass), Arch.part(lvl, parts, steel))
	_floor(Arch.part(lvl, parts, jade), Arch.part(lvl, parts, brass))
	_coffers(Arch.part(lvl, parts, dark), Arch.part(lvl, parts, brass))
	_lamps(Arch.part(lvl, parts, brass), Arch.part(lvl, parts, Arch.mat(Color(1.0, 0.72, 0.38), 0.5, 0.0, 0.18)))
	_rotunda_sconces(lvl, parts)
	_plinths(Arch.part(lvl, parts, steel), Arch.part(lvl, parts, brass), Arch.part(lvl, parts, dark))
	_door_surround(Arch.part(lvl, parts, Arch.mat(Color(0.5, 0.52, 0.56), 0.35, 0.7)), Arch.part(lvl, parts, dark), Arch.part(lvl, parts, brass))
	for mi in Arch.emit(lvl, "VaultDress", parts, false):  # i18n-ignore (node names)
		mi.set_meta("storey", -2)
	_lights(lvl)
	_door_face(lvl)
	_controls(lvl)
	_crest(lvl)
	_gate_bars(lvl)
	_slot_plate(lvl)
	_storey_sign(lvl)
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
	# Full shelves: every bay stacked edge to edge, two bars deep, in courses that
	# step in (bricklaid, crosswise on alternate courses), on the floor under the
	# bottom shelf too.
	for base: float in [0.0, 0.37, 0.97, 1.57, 2.17]:
		var courses := 3 if base < 0.1 else 5
		for bay in bays:
			var bx0 := x0 + bw * bay + 0.08
			var span := bw - 0.16
			for c in courses:
				var inset := c * 0.09
				var y := B2 + base + 0.045 + c * 0.08
				if c % 2 == 0:
					var n := int((span - 2.0 * inset) / 0.27)
					for k in n:
						var bx := bx0 + inset + 0.135 + k * 0.27
						for dz: float in [-0.1, 0.1]:
							gold.box(Vector3(bx, y, z + dz), Vector3(0.24, 0.075, 0.17))
				else:
					var n := int((span - 2.0 * inset) / 0.2)
					for k in n:
						gold.box(Vector3(bx0 + inset + 0.1 + k * 0.2, y, z), Vector3(0.17, 0.075, 0.36))


# --- The round door ------------------------------------------------------------------------------

## The doorway's ring in the wall, round the opening (its inside faces the vault).
static func _door_ring(brass: Arch.Buf, steel: Arch.Buf) -> void:
	var c := Vector3(0, B2 + 1.3, Z_DOOR + 0.45)  # proud of the stepped surround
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
		var at := c + Vector3(cos(a) * 2.09, sin(a) * 2.09, 0.02)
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
	var brass_mat := GBFurniture.material("brass")
	var brass := Arch.part(lvl, parts, brass_mat)
	var dark := Arch.part(lvl, parts, GBFurniture.material("dark"))
	var handwheel_parts := {}
	var handwheel := Arch.part(lvl, handwheel_parts, brass_mat)
	# Local to the swinging leaf. Both wheel faces turn on the same axle.
	for face: float in [1.0, -1.0]:
		var z := 0.2 * face
		_disc(steel, Vector3(0, 0, z + 0.03 * face), 1.25, 0.03, face)
		_disc(brass, Vector3(0, 0, z + 0.065 * face), 1.08, 0.008, face, 0.98)
		_disc(dark, Vector3(0, 0, z + 0.068 * face), 0.13, 0.028, face)
		_disc(handwheel, Vector3(0, 0, z + 0.119 * face), 0.46, 0.035, face, 0.383)
		_disc(handwheel, Vector3(0, 0, z + 0.14 * face), 0.11, 0.028, face)
		for i in 6:
			var angle := TAU * i / 6.0
			var along := Vector3(cos(angle), sin(angle), 0)
			handwheel.box(along * 0.245 + Vector3(0, 0, z + 0.112 * face), Vector3(0.32, 0.049, 0.043), Basis(Vector3.BACK, angle))
		for i in 12:
			var angle := TAU * i / 12.0
			var at := Vector3(cos(angle) * 1.16, sin(angle) * 1.16, z + 0.071 * face)
			steel.box(at, Vector3(0.072, 0.072, 0.05), Basis(Vector3.BACK, angle))
	for mi in Arch.emit(lvl, "VaultDoorFace", parts, false, mesh_node):  # i18n-ignore (node names)
		mi.set_meta("no_batch", true)
	var axle := Node3D.new()
	axle.name = "VaultWheelAxle"
	mesh_node.add_child(axle)
	Arch.emit(lvl, "VaultHandwheel", handwheel_parts, false, axle)
	door.wheel_visual = axle


static func _controls(lvl: GrandBankLevel) -> void:
	var door := lvl.vault_door
	var leaf := door.get_node("Mesh") as MeshInstance3D
	var brass := GBFurniture.material("brass")
	var steel := GBFurniture.material("steel")
	for side: float in [-1.0, 1.0]:
		for y: float in [-0.63, 0.63]:
			var bolt := MeshInstance3D.new()
			var block := BoxMesh.new()
			block.size = Vector3(0.28, 0.10, 0.075)
			block.material = brass
			bolt.mesh = block
			bolt.position = Vector3(side * 1.28, y, -0.255)
			leaf.add_child(bolt)
			door.face_bolts.append(bolt)
	for id: String in ["vault_wheel_w", "vault_wheel_e"]:
		var handle := lvl.obstacles.get(id) as Node3D
		var visual := handle.get_node("Mesh") as MeshInstance3D
		var grip := Arch.buf(lvl)
		for y: float in [-0.085, 0.085]:
			grip.box(Vector3(0, y, -0.028), Vector3(0.085, 0.047, 0.21))
		grip.cylinder(Vector3(0, -0.104, -0.126), 0.034, 0.034, 0.208, 14)
		visual.mesh = grip.to_mesh(brass)
	var housings := {
		"vault_dial": Vector3(0.4, 0.4, 0.2), "vault_thermal": Vector3(0.5, 0.6, 0.25),
		"vault_key_w": Vector3(0.25, 0.3, 0.15), "vault_key_e": Vector3(0.25, 0.3, 0.15),
		"mantrap_panel": Vector3(0.8, 0.6, 0.2),
	}
	for id: String in housings:
		var target := lvl.obstacles.get(id) as Node3D
		if target == null:
			continue
		var size: Vector3 = housings[id]
		var parts := {}
		var bezel := Arch.part(lvl, parts, brass)
		var plate := Arch.part(lvl, parts, steel)
		var black := Arch.part(lvl, parts, GBFurniture.material("dark"))
		var z := -size.z / 2.0
		bezel.box(Vector3(0, 0, z - 0.013), Vector3(size.x, size.y, 0.03))
		plate.box(Vector3(0, 0, z - 0.036), Vector3(size.x - 0.038, size.y - 0.038, 0.026))
		for side: float in [-1.0, 1.0]:
			bezel.box(Vector3(side * (size.x / 2.0 - 0.034), size.y / 2.0 - 0.034, z - 0.055), Vector3(0.018, 0.018, 0.014))
		match id:
			"vault_dial":
				_disc(black, Vector3(0, 0, z - 0.065), 0.112, 0.025, -1)
				_disc(bezel, Vector3(0, 0, z - 0.092), 0.086, 0.016, -1, 0.072)
				for tick in 12:
					var angle := TAU * tick / 12
					bezel.box(Vector3(cos(angle) * 0.12, sin(angle) * 0.12, z - 0.085),
						Vector3(0.021, 0.009, 0.011), Basis(Vector3.BACK, angle))
			"vault_thermal":
				_disc(bezel, Vector3(0, -0.018, z - 0.07), 0.132, 0.025, -1, 0.096)
				for y: float in [-0.18, 0.16, 0.20]:
					black.box(Vector3(0, y, z - 0.071), Vector3(0.30, 0.021, 0.035))
			"mantrap_panel":
				black.box(Vector3(-0.14, 0.06, z - 0.062), Vector3(0.38, 0.23, 0.048))
				var display := Arch.part(lvl, parts, Arch.mat(Color("#95c4a2"), 0.45, 0.0, 0.24))
				for y: float in [-0.055, 0.025, 0.10]:
					display.box(Vector3(-0.14, y + 0.055, z - 0.089), Vector3(0.26, 0.014, 0.018))
				for x: float in [0.12, 0.22, 0.32]:
					bezel.box(Vector3(x, -0.045, z - 0.066), Vector3(0.053, 0.078, 0.045))
			_:
				_disc(black, Vector3(0, 0, z - 0.063), 0.070, 0.028, -1)
				bezel.box(Vector3(0, -0.024, z - 0.095), Vector3(0.021, 0.06, 0.012))
		Arch.emit(lvl, "VaultControlFace", parts, false, target)
		if id != "mantrap_panel":
			var lens := MeshInstance3D.new()
			var lens_mesh := BoxMesh.new()
			lens_mesh.size = Vector3(0.037, 0.018, 0.012)
			lens.mesh = lens_mesh
			lens.position = Vector3(0, size.y / 2.0 - 0.038, z - 0.057)
			var lamp_material := StandardMaterial3D.new()
			lamp_material.emission_enabled = true
			lamp_material.emission_energy_multiplier = 0.38
			lens.material_override = lamp_material
			lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			target.add_child(lens)
			door.lock_lamps.append(lens)


## Tall opal fixtures frame the approach from the rotunda, clear of the locks.
static func _rotunda_sconces(lvl: GrandBankLevel, parts: Dictionary) -> void:
	var steel := Arch.part(lvl, parts, GBFurniture.material("dark"))
	var brass := Arch.part(lvl, parts, GBFurniture.material("brass"))
	var opal := Arch.part(lvl, parts, Arch.mat(Color("#ffdbad"), 0.44, 0.0, 0.38))
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 3.02, B2 + 2.06, -24.2)
		steel.box(at, Vector3(0.27, 1.15, 0.14))
		opal.box(at + Vector3.FORWARD * 0.083, Vector3(0.175, 0.91, 0.14))
		for dy: float in [-0.485, 0.485]:
			brass.box(at + Vector3(0, dy, -0.095), Vector3(0.29, 0.09, 0.18))
		for dx: float in [-0.081, 0.081]:
			brass.box(at + Vector3(dx, 0, -0.16), Vector3(0.022, 0.93, 0.032))
		var lamp := OmniLight3D.new()
		lamp.name = "RotundaSconce"
		lamp.position = lvl._m(at + Vector3.FORWARD * 0.36)
		lamp.light_color = LIGHT
		lamp.light_energy = 1.35
		lamp.omni_range = 3.15
		lamp.set_meta("tour_light", true)
		lvl.add_child(lamp, true)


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


## GBLandmarks' "B2" storey sign hangs over the vault's middle, where it floats
## in front of the round door: on the wall beside the door's surround instead,
## flat on the wall, facing into the vault.
const SIGN_AT := Vector3(-4.7, B2 + 2.15, Z_DOOR + 0.12)  # between two pilasters, proud of them


static func _storey_sign(lvl: GrandBankLevel) -> void:
	for c in lvl.get_children():
		var l := c as Label3D
		if l != null and l.text == GBLandmarks.B2_TEXT:
			l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			l.position = lvl._m(SIGN_AT)
			l.rotation = Vector3.ZERO  # Label3D faces +z: into the vault
			l.double_sided = false


## The cage's slot (CageSlot: a bar out through the bars, one at a time): an
## engraved brass plate with a slot in it instead of a blank gold board.
const SLOT_TEXT := "BULLION RETURNS\nONE BAR AT A TIME"


static func _slot_plate(lvl: GrandBankLevel) -> void:
	var slot = lvl.obstacles.get("cage_slot")
	var mesh_node := (slot as Node).get_node_or_null("Mesh") as MeshInstance3D if slot != null else null
	if mesh_node == null:
		return
	mesh_node.mesh = null
	var parts := {}
	var brass := Arch.part(lvl, parts, GBFurniture.material("brass"))
	var dark := Arch.part(lvl, parts, GBFurniture.material("dark"))
	brass.box(Vector3(0, 0, 0), Vector3(0.8, 0.6, 0.03))  # the plate
	dark.box(Vector3(0, -0.12, 0.0), Vector3(0.5, 0.1, 0.05))  # the slot itself
	for sx: float in [-0.35, 0.35]:
		for sy: float in [-0.25, 0.25]:
			dark.box(Vector3(sx, sy, 0.0), Vector3(0.04, 0.04, 0.045))  # the screws
	for mi in Arch.emit(lvl, "CageSlotPlate", parts, false, mesh_node):  # i18n-ignore (node names)
		mi.set_meta("no_batch", true)
	for side: float in [1.0, -1.0]:
		var label := Label3D.new()
		label.name = "CageSlotText"
		label.text = I18n.t(SLOT_TEXT)
		label.font_size = 40
		label.pixel_size = 0.0028
		label.outline_size = 0
		label.modulate = Color(0.2, 0.14, 0.06)
		label.double_sided = false
		label.position = Vector3(0, 0.12, 0.02 * side)
		label.rotation.y = 0.0 if side > 0.0 else PI
		label.visibility_range_end = 20.0
		mesh_node.add_child(label)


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

## The crest in the middle of the floor, under the middle pendant: the hall's
## marble medallion (the pack's rotunda marble) inlaid in a brass frame, on the
## walk from the door to the cage between the plinths. Flat, no collider: it
## blocks nothing (the owner's review of the final shots: the middle of the
## floor was an empty grey field).
const CREST_AT := Vector3(1.0, B2 + 0.03, -15.0)
const CREST_SIZE := Vector2(4.6, 3.86)  # the medallion's own aspect (23.6 x 19.8)


static func _floor(jade: Arch.Buf, brass: Arch.Buf) -> void:
	var c := CREST_AT
	var hx := CREST_SIZE.x / 2.0
	var hz := CREST_SIZE.y / 2.0
	# A jade band round the medallion, then a brass frame, each a hair proud.
	for e: Array in [[Vector3(0, 0, hz + 0.18), Vector3(CREST_SIZE.x + 0.72, 0.012, 0.36)], [Vector3(0, 0, -hz - 0.18), Vector3(CREST_SIZE.x + 0.72, 0.012, 0.36)],
			[Vector3(hx + 0.18, 0, 0), Vector3(0.36, 0.012, CREST_SIZE.y)], [Vector3(-hx - 0.18, 0, 0), Vector3(0.36, 0.012, CREST_SIZE.y)]]:
		jade.box(c + e[0] + Vector3(0, -0.012, 0), e[1])
	for e: Array in [[Vector3(0, 0, hz + 0.39), Vector3(CREST_SIZE.x + 0.86, 0.02, 0.07)], [Vector3(0, 0, -hz - 0.39), Vector3(CREST_SIZE.x + 0.86, 0.02, 0.07)],
			[Vector3(hx + 0.39, 0, 0), Vector3(0.07, 0.02, CREST_SIZE.y + 0.86)], [Vector3(-hx - 0.39, 0, 0), Vector3(0.07, 0.02, CREST_SIZE.y + 0.86)],
			[Vector3(0, 0, hz + 0.02), Vector3(CREST_SIZE.x + 0.04, 0.02, 0.04)], [Vector3(0, 0, -hz - 0.02), Vector3(CREST_SIZE.x + 0.04, 0.02, 0.04)],
			[Vector3(hx + 0.02, 0, 0), Vector3(0.04, 0.02, CREST_SIZE.y)], [Vector3(-hx - 0.02, 0, 0), Vector3(0.04, 0.02, CREST_SIZE.y)]]:
		brass.box(c + e[0], e[1])


## The medallion itself: one textured quad (a draw call in the vault).
static func _crest(lvl: GrandBankLevel) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "VaultCrest"
	var plane := PlaneMesh.new()
	plane.size = CREST_SIZE
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(GBLandmarks.DECO % "rotunda_marble")
	mat.roughness = 0.35
	mat.metallic_specular = 0.7
	plane.material = mat
	mi.mesh = plane
	mi.position = lvl._m(CREST_AT + Vector3(0, 0.004, 0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_batch", true)
	mi.set_meta("storey", -2)
	lvl.add_child(mi, true)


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


## The bags' plinths (stage 2's spots: two rows of five; the bags stay where
## they were): low steel plinths with a brass edge and a dark base.
const PLINTHS: Array[Vector2] = [Vector2(-6, -21), Vector2(-3.5, -21), Vector2(-1.5, -21), Vector2(3.5, -21), Vector2(6, -21),
	Vector2(-6, -18.5), Vector2(-3.5, -18.5), Vector2(-1.5, -18.5), Vector2(3.5, -18.5), Vector2(6, -18.5)]


static func _plinths(steel: Arch.Buf, brass: Arch.Buf, dark: Arch.Buf) -> void:
	for p: Vector2 in PLINTHS:
		var c := Vector3(p.x, B2, p.y)
		dark.box(c + Vector3(0, 0.03, 0), Vector3(1.1, 0.06, 0.9))
		steel.box(c + Vector3(0, 0.1, 0), Vector3(1.2, 0.08, 1.0))
		for e: Array in [[Vector3(0, 0, 0.5), Vector3(1.24, 0.03, 0.05)], [Vector3(0, 0, -0.5), Vector3(1.24, 0.03, 0.05)],
				[Vector3(0.6, 0, 0), Vector3(0.05, 0.03, 1.04)], [Vector3(-0.6, 0, 0), Vector3(0.05, 0.03, 1.04)]]:
			brass.box(c + Vector3(0, 0.145, 0) + (e[0] as Vector3), e[1])  # a brass edge round the steel top
		for sx: float in [-0.55, 0.55]:
			for sz: float in [-0.45, 0.45]:
				brass.box(c + Vector3(sx, 0.1, sz), Vector3(0.07, 0.1, 0.07))  # brass corner caps


## The round door's wall, seen from inside: a massive stepped steel surround
## round the doorway (three steps, each prouder), bolts round it, and a brass
## band on the outermost step.
static func _door_surround(steel: Arch.Buf, dark: Arch.Buf, brass: Arch.Buf) -> void:
	var w := DOOR_W / 2.0
	for face: float in [1.0]:  # the vault side (the rotunda's face keeps the dial, the keyholes and the wheel clear)
		var z0 := Z_DOOR if face > 0.0 else Z_DOOR - 0.3
		for step in 3:
			var grow := 0.45 + step * 0.45
			var proud := 0.42 - step * 0.12
			var zc := z0 + face * proud / 2.0
			var top := B2 + DOOR_H + grow
			if top > B2 + Level.WALL_H - 0.05:
				top = B2 + Level.WALL_H - 0.05
			var b := steel if step != 1 else dark  # steel, a dark recess, steel: it reads as steps
			# The two jambs and the head of this step.
			b.box(Vector3(-w - grow / 2.0 - 0.01, B2 + (top - B2) / 2.0, zc), Vector3(grow, top - B2, proud))
			b.box(Vector3(w + grow / 2.0 + 0.01, B2 + (top - B2) / 2.0, zc), Vector3(grow, top - B2, proud))
			var head_h := top - (B2 + DOOR_H)
			if head_h > 0.04:
				b.box(Vector3(0, B2 + DOOR_H + head_h / 2.0, zc), Vector3(DOOR_W + 2.0 * grow, head_h, proud))
		# Bolts down each jamb and across the head; a brass band round the outer step.
		var zb := z0 + face * 0.44
		for k in 7:
			var y := B2 + 0.3 + k * 0.38
			for sx: float in [-1.0, 1.0]:
				steel.box(Vector3(sx * (w + 0.18), y, zb), Vector3(0.1, 0.1, 0.06))
		for k in 7:
			steel.box(Vector3(-1.5 + k * 0.5, B2 + DOOR_H + 0.18, zb), Vector3(0.1, 0.1, 0.06))
		var outer := w + 1.35
		var zr := z0 + face * 0.2
		brass.box(Vector3(-outer + 0.02, B2 + 1.6, zr), Vector3(0.05, 3.2, 0.03))
		brass.box(Vector3(outer - 0.02, B2 + 1.6, zr), Vector3(0.05, 3.2, 0.03))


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
		brass.cylinder(top + Vector3(0, -0.66, 0), 0.07, 0.07, 0.06, 12)  # the collar
		brass.cylinder(top + Vector3(0, -0.9, 0), 0.5, 0.1, 0.26, 20, false, false)  # the shade
		brass.cylinder(top + Vector3(0, -0.93, 0), 0.52, 0.52, 0.03, 20, false, false)  # its rolled rim
		glow.cylinder(top + Vector3(0, -0.89, 0), 0.36, 0.36, 0.02, 20, false, true)  # the glowing inside of the shade
		glow.cylinder(top + Vector3(0, -0.84, 0), 0.08, 0.05, 0.1, 10, true, true)  # the bulb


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
	s.light_energy = 2.05
	s.light_specular = 0.35
	s.spot_range = 7.0
	s.spot_angle = 50.0
	lvl.add_child(s, true)
	s.position = lvl._m(Vector3(0, B2 + 3.2, -12.5))
	s.look_at_from_position(s.position, lvl._m(Vector3(0, B2 + 1.0, Z_BACK)), Vector3.UP)
