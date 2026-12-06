class_name HSCafeBack
extends RefCounted
## The café's back (#823; spec docs/superpowers/specs/2026-12-04-high-street-branch-design.md,
## "The café's back, rebuilt"): the working kitchen behind the café, its walk-in
## freezer with the floor hatch under a stack of boxes (HSFreezerHatch,
## HSCafeCrate), the old wine cellar under them with its boarded-up doorway
## hidden behind a wine rack (HSCellarBoards), and the bin yard in the space the
## old kitchen freed. The forgotten coal workings beyond the boards are HSMine's.
##
## Greybox: every piece is a named box (solid ones on the navmesh's parse, under
## lvl._nav), listed with its size and position rule in docs/ASSET_MANIFEST.md
## ("Café kitchen, freezer and the forgotten mine: art needed") for the art
## pass. All positions are plan space (unmirrored; the level's helpers mirror).
## The room shapes are HSRooms' (CAK, FRZ, BIN, CEL); the hatch's opening is
## HSLinks' FreezerHatchLadder hole; the boards stand in HSRooms' CEL-MIN door.

const B1 := -3.7
## The freezer's floor hatch: HSLinks' FreezerHatchLadder hole.
const HATCH := Rect2(-24.2, -25.9, 1.4, 1.4)
const HATCH_ID := "freezer_hatch"
## The leaf: this thick, its top flush with the floor.
const HATCH_T := 0.12
## The hatch body's yaw: its hinge (local -z) on the east edge (#823).
const HATCH_YAW := -PI / 2.0
## The boarded-up doorway: HSRooms' CEL-MIN door (2 m gap on z -26), and the strip in front of it
## (cellar side) that must be clear before it offers anything.
const BOARDS_ID := "cellar_boards"
const BOARDS_AT := Vector2(-28, -26)
const BOARDS_SIZE := Vector3(2.0, Level.WALL_H, 0.24)
const BOARDS_FRONT := Rect2(-29.3, -26, 2.6, 1.3)

const C_STEEL := Color(0.62, 0.64, 0.66)
const C_ENAMEL := Color(0.86, 0.86, 0.82)
const C_DARK := Color(0.16, 0.16, 0.17)
const C_WOOD := Color(0.4, 0.29, 0.19)
const C_OLD_WOOD := Color(0.3, 0.23, 0.16)
const C_FROST := Color(0.86, 0.93, 1.0)
const C_COAL := Color(0.07, 0.07, 0.075)
const C_BIN := Color(0.2, 0.32, 0.22)

## The boxes of frozen peas stacked on the hatch: [kind, centre (plan; y the
## box's centre), yaw (deg)]. Four over the leaf, one on top: every one must go.
const HATCH_BOXES := [
	["freezer_box", Vector3(-23.82, 0.2, -25.43), 0.0],
	["freezer_box", Vector3(-23.18, 0.2, -25.43), 0.0],
	["freezer_box", Vector3(-23.82, 0.2, -24.89), 0.0],
	["freezer_box", Vector3(-23.18, 0.2, -24.89), 0.0],
	["freezer_box", Vector3(-23.5, 0.6, -25.16), 90.0],
]
## The cellar's movables: the wine rack in front of the boards (its face out),
## and two loose barrels beside it.
const CELLAR_MOVABLES := [
	["wine_rack", Vector3(-28.0, B1 + 0.8, -25.55), 0.0],
	["barrel", Vector3(-29.45, B1 + 0.45, -25.4), 0.0],
	["barrel", Vector3(-26.5, B1 + 0.45, -25.35), 0.0],
]

## Greybox pieces: [node name, centre (plan), size, colour, solid]. y is the
## centre's height; the floor is 0 (ground) or B1 (the cellar).
const KITCHEN := [
	# The cooking line on the west wall, under its extractor hood.
	["KitchenRange", Vector3(-31.44, 0.45, -19.0), Vector3(0.8, 0.9, 1.2), C_STEEL, true],
	["KitchenFryer", Vector3(-31.44, 0.45, -17.8), Vector3(0.8, 0.9, 0.6), C_STEEL, true],
	["KitchenLineCounter", Vector3(-31.44, 0.45, -20.65), Vector3(0.8, 0.9, 1.3), C_STEEL, true],
	["KitchenHobTop", Vector3(-31.44, 0.92, -19.0), Vector3(0.7, 0.04, 1.1), C_DARK, false],
	["ExtractorHood", Vector3(-31.5, 2.35, -19.1), Vector3(0.9, 0.5, 3.5), C_STEEL, false],
	# The prep island in the middle, the pans rack hung over it.
	["PrepIsland", Vector3(-27.5, 0.45, -18.5), Vector3(2.0, 0.9, 1.0), C_STEEL, true],
	["PansRack", Vector3(-27.5, 2.3, -18.5), Vector3(1.8, 0.06, 0.5), C_DARK, false],
	["PanHanging1", Vector3(-28.1, 2.0, -18.5), Vector3(0.3, 0.3, 0.04), C_DARK, false],
	["PanHanging2", Vector3(-27.5, 2.0, -18.5), Vector3(0.36, 0.36, 0.04), C_DARK, false],
	["PanHanging3", Vector3(-26.9, 2.05, -18.5), Vector3(0.26, 0.26, 0.04), C_DARK, false],
	# The sink run on the east wall (the bank's), two basins.
	["SinkRun", Vector3(-22.45, 0.45, -19.5), Vector3(0.7, 0.9, 2.4), C_STEEL, true],
	["SinkBasin1", Vector3(-22.45, 0.9, -20.0), Vector3(0.5, 0.04, 0.5), C_DARK, false],
	["SinkBasin2", Vector3(-22.45, 0.9, -19.0), Vector3(0.5, 0.04, 0.5), C_DARK, false],
	# The upright fridge by the café's wall; the serving pass on it, west of the swing door.
	["KitchenFridge", Vector3(-22.56, 1.0, -15.25), Vector3(0.8, 2.0, 0.9), C_ENAMEL, true],
	["ServingPass", Vector3(-30.2, 0.5, -14.47), Vector3(1.6, 1.0, 0.6), C_STEEL, true],
	["PassHeatLamp", Vector3(-30.2, 1.75, -14.42), Vector3(1.4, 0.08, 0.3), C_DARK, false],
	# The swing door to the café, pinned open against the kitchen side of the wall.
	["KitchenSwingDoor", Vector3(-25.45, 1.05, -14.22), Vector3(1.0, 2.1, 0.06), C_WOOD, false],
	# The back passage: dry-store shelving, empty crates by the back door.
	["DryStoreShelving", Vector3(-31.7, 0.9, -24.0), Vector3(0.5, 1.8, 1.6), C_STEEL, true],
	["EmptyCrates", Vector3(-26.0, 0.3, -25.45), Vector3(0.6, 0.6, 0.5), C_WOOD, true],
]
const FREEZER := [
	["FreezerShelvingEast", Vector3(-22.55, 0.9, -23.35), Vector3(0.45, 1.8, 1.5), C_STEEL, true],
	["FreezerShelvingWest", Vector3(-24.46, 0.9, -25.08), Vector3(0.45, 1.8, 1.2), C_STEEL, true],
	# The heavy insulated door, swung open into the kitchen on its east hinge.
	["FreezerDoor", Vector3(-23.0, 1.05, -21.2), Vector3(0.14, 2.1, 1.6), C_ENAMEL, true],
	["FreezerFrostNorth", Vector3(-23.5, 3.2, -25.82), Vector3(2.8, 0.5, 0.04), C_FROST, false],
	["FreezerFrostFloor", Vector3(-24.5, 0.01, -23.0), Vector3(0.6, 0.02, 1.6), C_FROST, false],
	["FreezerLamp", Vector3(-23.5, 3.42, -23.2), Vector3(0.4, 0.06, 0.4), C_FROST, false],
]
const CELLAR := [
	["WineRackWest1", Vector3(-29.75, B1 + 1.0, -23.4), Vector3(0.4, 2.0, 2.0), C_OLD_WOOD, true],
	["WineRackWest2", Vector3(-29.75, B1 + 1.0, -20.8), Vector3(0.4, 2.0, 2.0), C_OLD_WOOD, true],
	["WineRackEast", Vector3(-22.25, B1 + 1.0, -21.5), Vector3(0.4, 2.0, 2.6), C_OLD_WOOD, true],
	["CellarBarrel1", Vector3(-28.6, B1 + 0.45, -19.45), Vector3(0.7, 0.9, 0.7), C_WOOD, true],
	["CellarBarrel2", Vector3(-27.8, B1 + 0.45, -19.45), Vector3(0.7, 0.9, 0.7), C_WOOD, true],
	["CellarBarrel3", Vector3(-28.2, B1 + 1.25, -19.45), Vector3(0.7, 0.7, 0.7), C_WOOD, true],
	["CellarBarrelToppled", Vector3(-25.6, B1 + 0.3, -20.4), Vector3(0.9, 0.6, 0.6), C_WOOD, true],
	["CellarCrate", Vector3(-24.0, B1 + 0.3, -19.5), Vector3(0.6, 0.6, 0.6), C_OLD_WOOD, true],
	["BrokenBottles", Vector3(-26.6, B1 + 0.02, -21.6), Vector3(0.6, 0.04, 0.4), Color(0.12, 0.22, 0.12), false],
	["DeadBulb", Vector3(-26.0, B1 + 3.05, -22.5), Vector3(0.1, 0.14, 0.1), Color(0.35, 0.35, 0.3), false],
	["DeadBulbCord", Vector3(-26.0, B1 + 3.3, -22.5), Vector3(0.02, 0.4, 0.02), C_DARK, false],
	# The tells: coal dust running out from under the rack, scrape marks where it was dragged before.
	["CoalDustTrail", Vector3(-28.0, B1 + 0.012, -24.9), Vector3(1.1, 0.01, 2.0), C_COAL, false],
	["ScrapeMarks1", Vector3(-27.6, B1 + 0.014, -24.55), Vector3(1.6, 0.006, 0.04), Color(0.62, 0.58, 0.5), false],
	["ScrapeMarks2", Vector3(-27.6, B1 + 0.014, -24.25), Vector3(1.6, 0.006, 0.04), Color(0.62, 0.58, 0.5), false],
]
## Cobwebs: thin pale sheets in the cellar's corners (see-through, so never merged).
const COBWEBS := [
	Vector3(-29.6, B1 + 3.0, -19.4), Vector3(-22.4, B1 + 3.0, -19.4), Vector3(-29.6, B1 + 3.0, -25.6),
]
const BIN_YARD := [
	# The yard's wall to the café's side passage (open to the lane on the north).
	["BinYardFence", Vector3(-32.0, 1.2, -30.0), Vector3(0.12, 2.4, 8.0), Color(0.3, 0.32, 0.34), true],
	["WheelieBin1", Vector3(-22.6, 0.55, -32.6), Vector3(0.7, 1.1, 0.75), C_BIN, true],
	["WheelieBin2", Vector3(-22.6, 0.55, -31.7), Vector3(0.7, 1.1, 0.75), C_BIN, true],
	["WheelieBin3", Vector3(-22.6, 0.55, -30.8), Vector3(0.7, 1.1, 0.75), Color(0.25, 0.25, 0.27), true],
	["GreaseDrum", Vector3(-23.0, 0.45, -27.9), Vector3(0.6, 0.9, 0.6), Color(0.45, 0.2, 0.12), true],
	["BinYardCrates", Vector3(-31.3, 0.5, -27.0), Vector3(0.8, 1.0, 0.8), C_WOOD, true],
]


## Builds the café's back on `lvl`; returns {"hatch", "boards", "crates"}.
static func build(lvl: Level) -> Dictionary:
	for group: Array in [KITCHEN, FREEZER, CELLAR, BIN_YARD]:
		for p: Array in group:
			_piece(lvl, p)
	for i in COBWEBS.size():
		var web := lvl._visual_box(lvl, COBWEBS[i], Vector3(0.7, 0.6, 0.01), Color(0.85, 0.85, 0.82, 0.35))
		web.name = "CellarCobweb%d" % i
		web.rotation.y = PI / 4.0
	_lights(lvl)
	_signs(lvl)
	var crates: Array = []
	var hatch := _hatch(lvl)
	for b: Array in HATCH_BOXES:
		var c := _crate(lvl, "FreezerBox%d" % hatch.boxes.size(), b)
		hatch.boxes.append(c)
		crates.append(c)
	var boards := _boards(lvl)
	for m: Array in CELLAR_MOVABLES:
		var c := _crate(lvl, "Cellar%s%d" % [String(m[0]).capitalize().replace(" ", ""), boards.movables.size()], m)
		boards.movables.append(c)
		crates.append(c)
	return {"hatch": hatch, "boards": boards, "crates": crates}


static func _piece(lvl: Level, p: Array) -> void:
	if p[4]:
		lvl._box(lvl._nav, p[0], p[1], p[2], p[3])
	else:
		var mi := lvl._visual_box(lvl, p[1], p[2], p[3])
		mi.name = p[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _crate(lvl: Level, n: String, def: Array) -> HSCafeCrate:
	var c := HSCafeCrate.new()
	c.name = n
	c.heist = lvl.heist
	c.furniture = def[0]
	c.position = lvl._m(def[1])
	var yaw := deg_to_rad(float(def[2]))
	c.tumble = Quaternion(Vector3.UP, -yaw if lvl.mirrored else yaw)
	lvl.add_child(c, true)
	lvl.prop_items.append(c)
	return c


static func _hatch(lvl: Level) -> HSFreezerHatch:
	var h := HSFreezerHatch.new()
	h.rect = HATCH
	h.floor_y = 0.0
	h.lvl = lvl
	var c := HATCH.get_center()
	lvl._add_scripted_obstacle(h, HATCH_ID, "FreezerHatch", Vector3(c.x, -HATCH_T / 2.0, c.y),
		Vector3(HATCH.size.x, HATCH_T, HATCH.size.y), Color(0.58, 0.6, 0.62))
	# Hatch lifts its leaf round the body's -z edge; turned, that edge is the east one, so the
	# open leaf stands clear of the freezer's back wall (on the north edge it sank into it).
	h.rotation.y = HATCH_YAW * (-1.0 if lvl.mirrored else 1.0)
	return h


static func _boards(lvl: Level) -> HSCellarBoards:
	var b := HSCellarBoards.new()
	b.front = BOARDS_FRONT
	b.floor_y = B1
	b.lvl = lvl
	lvl._add_scripted_obstacle(b, BOARDS_ID, "CellarBoards", Vector3(BOARDS_AT.x, B1 + BOARDS_SIZE.y / 2.0, BOARDS_AT.y),
		BOARDS_SIZE, C_OLD_WOOD)
	# Pulled off, the planks lie on the cellar floor in front of the doorway (local: the cellar is +z).
	var loose := Node3D.new()
	loose.name = "LooseBoards"
	loose.visible = false
	b.add_child(loose)
	for i in 3:
		var plank := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(1.9, 0.04, 0.22)
		pm.material = lvl._mat(C_OLD_WOOD)
		plank.mesh = pm
		plank.position = Vector3(0.1 * (i - 1), -BOARDS_SIZE.y / 2.0 + 0.02 + 0.04 * i, 0.7 + 0.3 * i)
		plank.rotation.y = 0.15 * (i - 1)
		loose.add_child(plank)
	# The draught's tell: a cobweb across the top of the gap that never stops swaying.
	var web := MeshInstance3D.new()
	web.name = "Cobweb"
	var wm := BoxMesh.new()
	wm.size = Vector3(0.8, 0.5, 0.01)
	wm.material = lvl._mat(Color(0.85, 0.85, 0.82, 0.4))
	web.mesh = wm
	web.position = Vector3(0, BOARDS_SIZE.y / 2.0 - 0.45, BOARDS_SIZE.z / 2.0 + 0.05)
	b.add_child(web)
	return b


static func _lights(lvl: Level) -> void:
	_light(lvl, "FreezerLight", Vector3(-23.5, 3.0, -23.4), Color(0.62, 0.8, 1.0), 4.5, 1.3, 0)
	_light(lvl, "CellarGloom", Vector3(-26.5, B1 + 2.6, -22.5), Color(1.0, 0.8, 0.55), 7.0, 0.35, -1)
	_light(lvl, "CellarHatchSpill", Vector3(-23.5, B1 + 2.9, -25.0), Color(0.62, 0.8, 1.0), 3.5, 0.5, -1)
	_light(lvl, "KitchenLight", Vector3(-27.0, 2.9, -19.5), Color(1.0, 0.95, 0.85), 8.0, 1.0, 0)


static func _light(lvl: Level, n: String, at: Vector3, colour: Color, range_m: float, energy: float, k: int) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = n
	l.position = lvl._m(at)
	l.light_color = colour
	l.omni_range = range_m
	l.omni_attenuation = 1.4
	l.light_energy = energy
	l.shadow_enabled = false
	l.set_meta("storey", k)
	lvl.add_child(l, true)
	return l


static func _signs(lvl: Level) -> void:
	# On the freezer's door frame, kitchen side (facing +z: the mirror keeps it).
	WorldSign.flat(lvl, "FreezerSign", I18n.t("WALK-IN FREEZER\nShut the door!"), lvl._m(Vector3(-22.49, 2.3, -21.85)), 0.0, 28,
		Color(0.1, 0.2, 0.45), Color(0.9, 0.93, 0.96), 0.002)  # a small notice: the wall there is 0.85 m between the casing and the bank's wall
	WorldSign.flat(lvl, "KitchenSign", I18n.t("STAFF ONLY\nKitchen"), lvl._m(Vector3(-28.7, 2.2, -13.85)), 0.0, 26)


## Is plan point (x, z) on the hatch's leaf? Pure (tests).
static func on_hatch(x: float, z: float) -> bool:
	return HATCH.has_point(Vector2(x, z))
