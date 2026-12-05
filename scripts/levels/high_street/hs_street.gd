class_name HSStreet
extends RefCounted
## The High Street Branch's street front (#620, spec section 5): the bank's brass
## fascia over the hall's frontage, the café's red-and-cream awning over its door,
## the yard's corrugated loading canopy over the staff stair's door, and the
## street's lamp standards on the pavement. Every piece is a Blender kit
## (tools/blender/build_hs_street.py -> assets/models/high_street/*.glb); a
## missing file falls back to a code greybox, so a fresh checkout never breaks.
##
## Visual only, like HSOutdoors' kerb: no collider, no navmesh edge, nothing
## under a player's reach (the awning and canopy hang above 2.3 m; the lamps
## stand against the frontage, off the kerb). Positions are unmirrored; every
## point goes through Level._m(), and the yaw of an asymmetric piece (the
## canopy, which projects into the yard) flips with the layout.

const DIR := "res://assets/models/high_street/"
const FASCIA := "hs_fascia_bay"
const AWNING := "hs_cafe_awning"
const CANOPY := "hs_loading_canopy"
const LAMP := "hs_street_lamp"
const FLAGPOLE := "hs_flagpole"
## The flagpole on the pavement in front of the hall (x -10, between two lamps): its top is
## 9 m up, above the hall's parapet (7.4 m), so it shows from the kerb. It stands off the roof,
## clear of the atrium lantern's box and GuardRoof's walkable points.
const FLAG_X := -10.0
const FLAG_TOP := 9.0

## The fascia's bay (4 m, the kit's width) and its height above the ground.
const BAY_W := 4.0
const FASCIA_Y := 3.2
## The fascia runs along the hall's frontage (z = 0), from x -22 in whole bays.
const FASCIA_FROM := -22.0
const FASCIA_BAYS := 8

## The café's front door (HSRooms DOORS: CAF to the street at (-27, 0)): the awning's centre,
## and its half-width (the kit's 4.2 m, a metre past the 2 m door on each side).
const AWNING_AT := Vector3(-27.0, 0.0, 0.0)
const AWNING_HALF_W := 2.1
## The yard's loading canopy: the staff stair's door into the yard (HSRooms DOORS: STE to YRD
## at (22, -26)); its kit projects east from the wall, so it turns with the layout.
const CANOPY_AT := Vector3(22.0, 0.0, -26.0)

## The lamp standards, on the pavement against the frontage (z 0.25, between the wall and the
## kerb strip at z 0.5), clear of the café door's awning and the hall's front door (x -6.5..-3.5).
const LAMP_Z := 0.25
const LAMP_XS: Array[float] = [-30.0, -14.0, 2.0, 17.0]
## The lantern's glow height (the kit's glass sits at 3.92..4.34 m).
const LANTERN_Y := 4.13
## The A/B candidates for #685 (a rebuilt lamp at the art bar): HS_LAMP_VARIANT=fable in the
## environment swaps the lamp for hs_street_lamp_<variant>.glb when that kit is there. Unset, or
## a missing kit: today's lamp. Each candidate's glow height (its glass's middle) is listed here.
const LAMP_VARIANT_ENV := "HS_LAMP_VARIANT"
const LAMP_VARIANT_Y := {"fable": 2.58}

## The greybox colours (only when the kit is missing): iron, brass, red, cream, marble.
const C_IRON := Color(0.12, 0.13, 0.13)
const C_BRASS := Color(0.74, 0.58, 0.24)
const C_MARBLE := Color(0.3, 0.44, 0.37)
const C_RED := Color(0.62, 0.12, 0.14)
const C_STEEL := Color(0.42, 0.45, 0.48)


## The fascia bays' centres along x (unmirrored), at the frontage's line. Pure.
static func fascia_centres() -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in FASCIA_BAYS:
		out.append(Vector3(FASCIA_FROM + BAY_W * (i + 0.5), FASCIA_Y, 0.0))
	return out


## The kit's path for a piece, e.g. "hs_cafe_awning" -> ".../hs_cafe_awning.glb".
static func model_path(piece: String) -> String:
	return DIR + piece + ".glb"


static func has_kit(piece: String) -> bool:
	return ResourceLoader.exists(model_path(piece))


## The lamp's kit: today's, or the A/B candidate named by HS_LAMP_VARIANT when its kit exists.
static func lamp_piece() -> String:
	var variant := OS.get_environment(LAMP_VARIANT_ENV)
	if LAMP_VARIANT_Y.has(variant) and has_kit(LAMP + "_" + variant):
		return LAMP + "_" + variant
	return LAMP


## The height of the lamp's glow (HSLighting hangs its light there).
static func lantern_y() -> float:
	var piece := lamp_piece()
	return LANTERN_Y if piece == LAMP else float(LAMP_VARIANT_Y[piece.trim_prefix(LAMP + "_")])


## Places the street front on `lvl` (HighStreetLevel.build_target, after the outdoors).
static func build(lvl: Level) -> void:
	var root := Node3D.new()
	root.name = "StreetFront"  # i18n-ignore (node names)
	lvl.add_child(root, true)
	for c in fascia_centres():
		_place(lvl, root, FASCIA, c, false, C_BRASS)
	_place(lvl, root, AWNING, AWNING_AT, false, C_RED)
	_place(lvl, root, CANOPY, CANOPY_AT, true, C_STEEL)
	for x in LAMP_XS:
		_place(lvl, root, lamp_piece(), Vector3(x, 0.0, LAMP_Z), false, C_IRON)
	_place(lvl, root, FLAGPOLE, Vector3(FLAG_X, 0.0, LAMP_Z), false, C_IRON)


## One piece: its kit when it's there, else a greybox of its footprint. `turn` flips the yaw with the layout.
static func _place(lvl: Level, root: Node3D, piece: String, at: Vector3, turn: bool, colour: Color) -> void:
	var node: Node3D = null
	if has_kit(piece):
		var packed := load(model_path(piece)) as PackedScene
		if packed != null:
			node = packed.instantiate() as Node3D
	if node == null:
		node = _greybox(lvl, piece, colour)
	node.name = piece.trim_prefix("hs_")
	node.position = lvl._m(at)
	if turn and lvl.mirrored:
		node.rotation.y = PI
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mi.set_meta("no_batch", true)  # the lamps are taller than a storey's batch
	root.add_child(node, true)


## A plain stand-in for a missing kit, with the kit's footprint. Local to the piece's
## own node (the node is already mirrored), so nothing here goes through Level._m().
static func _greybox(lvl: Level, piece: String, colour: Color) -> Node3D:
	var n := Node3D.new()
	match piece:
		FASCIA:
			_block(lvl, n, Vector3(0, 0.4, 0.17), Vector3(BAY_W, 0.8, 0.34), colour)
		AWNING:
			_block(lvl, n, Vector3(0, 2.75, 0.65), Vector3(4.2, 0.5, 1.3), C_RED)
		CANOPY:
			_block(lvl, n, Vector3(1.15, 2.85, 0.0), Vector3(2.3, 0.15, 3.2), colour)
		FLAGPOLE:
			_block(lvl, n, Vector3(0, FLAG_TOP / 2.0, 0), Vector3(0.14, FLAG_TOP, 0.14), colour)
			_block(lvl, n, Vector3(0.7, 8.4, 0), Vector3(1.4, 0.9, 0.02), Color(0.3, 0.44, 0.37))
		LAMP:
			_block(lvl, n, Vector3(0, 2.3, 0), Vector3(0.2, 4.6, 0.2), colour)
			_block(lvl, n, Vector3(0, LANTERN_Y, 0), Vector3(0.36, 0.4, 0.36), Color(1.0, 0.85, 0.55))
	return n


static func _block(lvl: Level, parent: Node3D, centre: Vector3, size: Vector3, colour: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = lvl._mat(colour)
	mi.mesh = bm
	mi.position = centre
	parent.add_child(mi)
