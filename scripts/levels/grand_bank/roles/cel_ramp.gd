class_name GBCelRamp
extends RefCounted
## The cafe cellar's barrel ramp (vault routes, #500; spec section 3c, CEL): an
## old delivery crawl from the cellar's west wall down to the old bullion
## tunnel, a quiet way into B2 that skips layers 1 and 2. Crouch only (a
## 1.25 m lid), hands empty in practice: the gold cart doesn't fit its mouths,
## and a crouching pusher lets go of it anyway (HandTruck).
##
## The wall gaps and the crawl link are GrandBankRooms' (DOORS, LINKS); the path
## is GBWaysIn.barrel_ramp(), swept as layer 2's "barrel_ramp" answer
## (GBRoutes.layer_routes()). This builds the duct itself, outside the rooms in
## the earth west of the cellar and the tunnel: a flat landing behind each
## mouth, a 10 m ramp between them (about 20°), side walls and lids; the hatch
## over the cellar mouth (pried open quietly, like a vent grate); and its
## dressing. Every point is unmirrored (Level._m mirrors; the ramp runs along z,
## so its tilt is the same in both mirror images).

const B1 := -3.7
const B2 := -7.4
## The mouths: the gaps in the cellar's west wall (B1) and the tunnel's (B2).
const MOUTH := Vector3(-24.0, B1, -4.0)
const FOOT := Vector3(-24.0, B2, -15.2)
## The ramp runs north along x = LINE_X, from HIGH (the top landing's north
## edge) down to LOW (the bottom landing's south edge).
const LINE_X := -25.6
const HIGH := Vector3(LINE_X, B1, -4.6)
const LOW := Vector3(LINE_X, B2, -14.6)
## The crawl's width and its clear height over the floor (crouched, a player
## is 1.0 m; standing 1.8).
const WIDTH := 1.2
const CLEAR := 1.25
const T := 0.1
const SLAB := 0.3
const C_TIMBER := Color(0.42, 0.3, 0.2)
const C_BRICK := Color(0.4, 0.3, 0.26)
## The ramp's lid: its own material, so it batches alone (it spans both storeys' heights).
const C_LID := Color(0.39, 0.3, 0.26)
## The board over the cellar mouth (a translation key: the Label3D translates it).
const SIGN_TEXT := "BARREL RAMP"


## Build the crawl, its hatch and its dressing.
static func build(lvl: GrandBankLevel) -> void:
	_duct(lvl)
	var hatch := BarrelHatch.new()
	lvl._add_scripted_obstacle(hatch, "barrel_hatch", "BarrelHatch", MOUTH + Vector3(0.19, (Level.VENT_H + 0.1) / 2.0, 0),
		Vector3(0.08, Level.VENT_H + 0.1, WIDTH), C_TIMBER)
	_dress(lvl)


## The landings, the ramp, the walls and the lids (solid, in the navmesh's
## parse: a guard's agent is too tall to bake in here). Each piece is tagged
## with its storey and none is taller than one, so the static batches stay
## within a storey (test_grand_bank_shell).
static func _duct(lvl: Level) -> void:
	var west := LINE_X - WIDTH / 2.0  # -26.2
	var east := LINE_X + WIDTH / 2.0  # -25.0
	var wall_face := MOUTH.x + 0.2  # into the rooms' wall thickness, so the floors meet
	for end: Array in [["Top", MOUTH.z, B1, -1], ["Bottom", FOOT.z, B2, -2]]:  # i18n-ignore (node names)
		var z: float = end[1]
		var y: float = end[2]
		var k: int = end[3]
		var len_x := wall_face - west
		var cx := (wall_face + west) / 2.0
		_piece(lvl, "BarrelRamp%sFloor" % end[0], Vector3(cx, y - SLAB / 2.0, z), Vector3(len_x, SLAB, WIDTH), C_TIMBER, k)
		_piece(lvl, "BarrelRamp%sLid" % end[0], Vector3(cx - T / 2.0, y + CLEAR + T / 2.0, z),
			Vector3(len_x + T, T, WIDTH + 2.0 * T), C_BRICK, k)
		# The landing's outer side (south at the top, north at the bottom), the
		# side the ramp leaves (from the ramp's east wall to the room's wall), and
		# its west end.
		var outer := 1.0 if k == -1 else -1.0
		var mid_y := y + (CLEAR - SLAB) / 2.0
		_piece(lvl, "BarrelRamp%sSide" % end[0], Vector3(cx - T / 2.0, mid_y, z + outer * (WIDTH + T) / 2.0),
			Vector3(len_x + T, CLEAR + SLAB, T), C_BRICK, k)
		_piece(lvl, "BarrelRamp%sInner" % end[0], Vector3((wall_face + east) / 2.0, mid_y, z - outer * (WIDTH + T) / 2.0),
			Vector3(wall_face - east, CLEAR + SLAB, T), C_BRICK, k)
		_piece(lvl, "BarrelRamp%sEnd" % end[0], Vector3(west - T / 2.0, mid_y, z), Vector3(T, CLEAR + SLAB, WIDTH + 2.0 * T), C_BRICK, k)
	# The ramp and its lid: tilted slabs (Level._add_stairs puts a slab's top on the line).
	_paint(lvl, lvl._add_stairs("BarrelRamp", LOW, HIGH, WIDTH, true), C_TIMBER, -2)
	var lift := Vector3(0, CLEAR + SLAB, 0)
	_paint(lvl, lvl._add_stairs("BarrelRampLid", LOW + lift, HIGH + lift, WIDTH + 2.0 * T, true), C_LID, -1)
	# The ramp's sides, floor to lid (earth beyond them), in two bands: up to
	# the cellar's floor (B2's), and over it (B1's).
	var z0 := HIGH.z - T
	var z1 := LOW.z + T
	for side: Array in [["West", west - T / 2.0], ["East", east + T / 2.0]]:  # i18n-ignore (node names)
		for band: Array in [[B2 - SLAB, B1, -2], [B1, B1 + CLEAR + SLAB, -1]]:
			var lo: float = band[0]
			var hi: float = band[1]
			_piece(lvl, "BarrelRamp%s" % side[0], Vector3(side[1], (lo + hi) / 2.0, (z0 + z1) / 2.0),
				Vector3(T, hi - lo, absf(z0 - z1)), C_BRICK, band[2])


## A solid box whose mesh says which storey it belongs to (for the batches).
static func _piece(lvl: Level, n: String, center: Vector3, size: Vector3, color: Color, k: int) -> void:
	var body := lvl._box(lvl._nav, n, center, size, color)
	for c in body.get_children():
		if c is MeshInstance3D:
			c.set_meta("storey", k)


## Recolour a tilted slab (Level._add_stairs draws steel) and tag its storey.
static func _paint(lvl: Level, body: Node, color: Color, k: int) -> void:
	for c in body.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh:
			((c as MeshInstance3D).mesh as BoxMesh).material = lvl._mat(color)
			c.set_meta("storey", k)


## A board over the cellar mouth and two barrels beside it (visual only).
static func _dress(lvl: Level) -> void:
	Arch.sign_board(lvl, MOUTH, Vector3(1, 0, 0), 2.4, B1 + 1.75, SIGN_TEXT)
	var parts := {}
	var wood := Arch.part(lvl, parts, Arch.mat(C_TIMBER, 0.8))
	var hoop := Arch.part(lvl, parts, Arch.mat(Color(0.25, 0.25, 0.27), 0.5, 0.6))
	for z in [MOUTH.z - 1.25, MOUTH.z + 1.3]:
		var base := Vector3(MOUTH.x + 0.5, B1, z)
		wood.cylinder(base, 0.28, 0.28, 0.85, 10)
		for h in [0.15, 0.68]:
			hoop.cylinder(base + Vector3(0, h, 0), 0.295, 0.295, 0.04, 10)
	for mi in Arch.emit(lvl, "BarrelRampDressing", parts, false):  # i18n-ignore (node names)
		mi.set_meta("storey", -1)


## --dev-vault-route-run (GBVaultRoutes' CEL steps): into the cellar; for the
## ramp, prise the hatch open at its mouth and come out at the tunnel's foot.
static func drive(run, step: Dictionary) -> void:
	var lvl: Level = run._lvl()
	run.teleport(lvl._m(MOUTH + Vector3(1.2, 0, 0)))
	await run._frames(3)
	if str(step.get("id", "")) != "qp_ramp":
		return
	var hatch = lvl.obstacles.get("barrel_hatch")
	if hatch != null and not hatch.open:
		hatch.request_interact("barrel_hatch")
		await run._frames(3)
	run.teleport(lvl._m(FOOT + Vector3(2.0, 0, 0)))
	await run._frames(3)


## The hatch over the ramp's mouth: a VentGrate with its own words.
class BarrelHatch extends VentGrate:
	func _offer(_peer: int) -> Dictionary:
		return {"prompt": "Prise open the barrel hatch", "time": UNSCREW_TIME}
