class_name HSStreet
extends RefCounted
## The High Street Branch's street front (#620, spec section 5): the bank's brass
## fascia over the hall's frontage, the café's red-and-cream awning over its door,
## the yard's loading canopy and floodlight by the staff stair's door, and the
## street's lamp standards on the pavement. Every piece is a Blender kit
## (tools/blender/build_hs_front.py, build_hs_yard.py, build_hs_lamp.py and build_hs_street.py ->
## assets/models/high_street/*.glb); a missing file falls back to a code
## greybox, so a fresh checkout never breaks.
##
## Visual only, like HSOutdoors' kerb: no collider, no navmesh edge (but for the canopy's
## two posts, which stand in the yard and get a collider each, CanopyPosts), nothing
## under a player's reach (the awning and canopy hang above 2 m, over a standing player's 1.8 m; the lamps
## stand against the frontage, off the kerb). Positions are unmirrored; every
## point goes through Level._m(), and the yaw of an asymmetric piece (the
## canopy, which projects into the yard) flips with the layout.

const DIR := "res://assets/models/high_street/"
const FASCIA := "hs_fascia_bay"
const FASCIA_NAME := "hs_fascia_bay_name"
const AWNING := "hs_cafe_awning"
const CANOPY := "hs_loading_canopy"
const FLOOD := "hs_yard_floodlight"
const LAMP := "hs_street_lamp"
const FLAGPOLE := "hs_flagpole"
## The flagpole on the pavement in front of the hall: its top is 9 m up, above the hall's parapet
## (7.4 m), so it shows from the kerb. It stands off the roof, clear of the atrium lantern's box and
## GuardRoof's walkable points, on the seam between two fascia bays, so it runs up through their
## shared console and not through the middle of a cornice.
## Street pieces with no side this long (metres) leave the sun's shadow passes (#813): the
## flood lamp's head and the flagpole's trim. The fascia, awning, canopy and lamp posts keep theirs.
const SMALL_SHADOW_SIDE := 2.0
const FLAG_X := -9.25
## Out from the frontage (m): in front of the fascia's cornice (it projects 0.74 m), so the pole runs up past
## it and not through it.
const FLAG_Z := 0.85
const FLAG_TOP := 9.0

## The fascia's bay (the kit's width, tools/blender/build_hs_front.py) and its height above the
## ground. Eight bays are the hall's whole frontage (x -22..12), with a seam over the middle of the
## front door (x -5), so the door sits under a console, between two matching bays.
const BAY_W := 4.25
const FASCIA_Y := 3.2
const FASCIA_FROM := -22.0
const FASCIA_BAYS := 8
## The bays that carry the bank's name in brass capitals (the others carry its crest): one each
## side of the door, a lamp under each. The door's own two bays are left for the name board (#690).
const FASCIA_NAME_BAYS: Array[int] = [1, 6]

## The café's front door (HSRooms DOORS: CAF to the street at (-27, 0)): the awning's centre,
## and its half-width (the kit's 4.6 m, 1.3 m past the 2 m door on each side).
const AWNING_AT := Vector3(-27.0, 0.0, 0.0)
const AWNING_HALF_W := 2.3
## The yard's loading canopy: the staff stair's door into the yard (HSRooms DOORS: STE to YRD
## at (22, -26)); its kit projects east from the wall, so it turns with the layout. The fire
## escape's flight climbs along that wall over the door (HSLinks FireEscape: 0.3 to 1.7 m out), so
## the canopy is a shelter standing clear of it, from CANOPY_IN out to CANOPY_OUT, on two posts
## CANOPY_POST_X out and CANOPY_POST_Z each side of the door (the kit's POST_X and POST_Z,
## tools/blender/build_hs_yard.py). The floodlight is a mast on the canopy, the same origin.
const CANOPY_AT := Vector3(22.0, 0.0, -26.0)
const CANOPY_IN := 1.76
const CANOPY_OUT := 4.7
const CANOPY_HALF_W := 1.95
const CANOPY_POST_X := 2.1
const CANOPY_POST_Z := 1.55
const CANOPY_POST := Vector3(0.3, 3.0, 0.3)  # a post's collider: its concrete foot's width, to the beam

## The lamp standards, on the pavement against the frontage (z 0.25, between the wall and the
## kerb strip at z 0.5), clear of the café door's awning (its end is at x -29.3) and the hall's
## front door (x -6.5..-3.5). The middle two stand under the middle of a name bay of the fascia.
const LAMP_Z := 0.25
const LAMP_XS: Array[float] = [-31.0, -15.625, 5.625, 17.0]
## The lamp (#685, tools/blender/build_hs_lamp.py): a twin-lantern standard, 3.17 m to its spike
## (under the fascia). Its two lanterns hang LAMP_ARM_X each side of the column, along the
## frontage; their glass's middle is at LANTERN_Y (the kit's ARM_X and LANTERN_Y), over a player's head.
const LAMP_TOP := 3.17
const LAMP_ARM_X := 0.55
const LANTERN_Y := 2.58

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


## The lanterns' glass centres (unmirrored): two per lamp, where HSLighting hangs a light each. Pure.
static func lantern_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for x in LAMP_XS:
		for side: float in [-1.0, 1.0]:
			out.append(Vector3(x + side * LAMP_ARM_X, LANTERN_Y, LAMP_Z))
	return out


## Places the street front on `lvl` (HighStreetLevel.build_target, after the outdoors).
static func build(lvl: Level) -> void:
	var root := Node3D.new()
	root.name = "StreetFront"  # i18n-ignore (node names)
	lvl.add_child(root, true)
	var bays := fascia_centres()
	for i in bays.size():
		_place(lvl, root, FASCIA_NAME if FASCIA_NAME_BAYS.has(i) else FASCIA, bays[i], false, C_BRASS)
	_place(lvl, root, AWNING, AWNING_AT, false, C_RED)
	_place(lvl, root, CANOPY, CANOPY_AT, true, C_STEEL)
	_place(lvl, root, FLOOD, CANOPY_AT, true, C_IRON)
	_canopy_posts(lvl)
	for x in LAMP_XS:
		_place(lvl, root, LAMP, Vector3(x, 0.0, LAMP_Z), false, C_IRON)
	if not HSYardArt.has(HSYardArt.FLAGPOLE):  # #798: HSYardArt lays the art-bar pole; this is the stand-in without it
		_place(lvl, root, FLAGPOLE, Vector3(FLAG_X, 0.0, FLAG_Z), false, C_IRON)
	ArtProfile.trim_small_shadows(root, SMALL_SHADOW_SIDE)


## The canopy's posts stand in the yard, so each is solid: a plain collider, on the level (not on
## the visual street front), in place before the navmesh bakes. Symmetric about the door, so a
## mirrored layout only moves them through Level._m().
static func _canopy_posts(lvl: Level) -> void:
	var body := StaticBody3D.new()
	body.name = "CanopyPosts"  # i18n-ignore (node names)
	for p in canopy_post_points():
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = CANOPY_POST
		shape.shape = box
		shape.position = lvl._m(p + Vector3(0, CANOPY_POST.y / 2.0, 0))
		body.add_child(shape)
	lvl.add_child(body, true)


## The two posts' feet (unmirrored). Pure.
static func canopy_post_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for side: float in [-1.0, 1.0]:
		out.append(CANOPY_AT + Vector3(CANOPY_POST_X, 0.0, side * CANOPY_POST_Z))
	return out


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
		FASCIA, FASCIA_NAME:
			_block(lvl, n, Vector3(0, 0.75, 0.3), Vector3(BAY_W, 1.5, 0.6), colour)
		AWNING:
			_block(lvl, n, Vector3(0, 2.9, 0.75), Vector3(AWNING_HALF_W * 2.0, 0.5, 1.5), C_RED)
		CANOPY:
			_block(lvl, n, Vector3((CANOPY_IN + CANOPY_OUT) / 2.0, 3.2, 0.0), Vector3(CANOPY_OUT - CANOPY_IN, 0.15, CANOPY_HALF_W * 2.0), colour)
			for side: float in [-1.0, 1.0]:
				_block(lvl, n, Vector3(CANOPY_POST_X, 1.55, side * CANOPY_POST_Z), Vector3(0.2, 3.1, 0.2), C_IRON)
		FLOOD:
			_block(lvl, n, Vector3(4.4, 3.75, 0.0), Vector3(0.3, 0.3, 1.2), colour)
		FLAGPOLE:
			_block(lvl, n, Vector3(0, FLAG_TOP / 2.0, 0), Vector3(0.14, FLAG_TOP, 0.14), colour)
			_block(lvl, n, Vector3(0.7, 8.4, 0), Vector3(1.4, 0.9, 0.02), Color(0.3, 0.44, 0.37))
		LAMP:
			_block(lvl, n, Vector3(0, LAMP_TOP / 2.0, 0), Vector3(0.2, LAMP_TOP, 0.2), colour)
			for side: float in [-1.0, 1.0]:
				_block(lvl, n, Vector3(side * LAMP_ARM_X, LANTERN_Y, 0), Vector3(0.36, 0.34, 0.36), Color(1.0, 0.85, 0.55))
	return n


static func _block(lvl: Level, parent: Node3D, centre: Vector3, size: Vector3, colour: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = lvl._mat(colour)
	mi.mesh = bm
	mi.position = centre
	parent.add_child(mi)
