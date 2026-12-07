class_name HSCellarArt
extends RefCounted
## The old wine cellar and the forgotten coal workings in their art (#823's art
## pass): the kit from tools/blender/build_hs_cellar_mine.py
## (assets/models/high_street/hs_cellar_mine.glb, read by HSArtProps) drawn in
## place of HSCafeBack's cellar boxes and HSMine's.
##
## The story the art tells: the mine is older than the bank, and the bank was
## built on top of it without anyone knowing it was there. So the workings are
## an earlier era than the cellar (hewn rock, rough timber, oil lamps, nothing
## electric, nothing of the bank's), the boarded doorway is where a builder
## walled them off and forgot, and where the bank meets them its structure
## intrudes: a concrete foundation wall across the caved-in gallery
## (`bank_footing`). The mine under the vault (#830: the incline's landing,
## the drift and the old working under the vault, on B2 and B3) is drawn by
## HSMineBreachArt from the kinds made for it, after the workings; its lamps and
## fills are this script's, on their own storeys.
##
## Visual only. Every greybox body keeps its collider, its name, its place on
## the navmesh's parse and its script; only its flat box mesh goes, and only
## when the kit has the kind that replaces it (a checkout without the kit keeps
## every box). The boarded doorway keeps HSCellarBoards' own nodes: "Mesh" (the
## boards, hidden once pulled), "LooseBoards" (shown once pulled: the planks on
## the floor and the splintered ends left on the arch) and "Cobweb" (it sways).
## The wine rack and the barrels that move (HSCafeCrate) are not touched here:
## the crate draws itself from the kit's `wine_rack` and `barrel`.
##
## The workings' repeated pieces follow the greybox, not a table of their own:
## a prop wherever HSMine stands a post, a cap wherever it lays a beam, the rail
## along its rails, a rock bulge on every lump (turned to the nearest wall), a
## lamp on every cage, the mouth's packing in every doorway from the workings
## into the tunnel, a fill light every few metres of whatever cells the tunnel
## has. When HSMine's tables or the tunnel's rects change, the art goes with them.
##
## Three more HSArtProps keys, registered before anything is drawn (register()):
## "cellar" (this kit's own swatch atlas, hs_cellar_paint.png), "decal" (cobwebs,
## dust, scrapes and stains with alpha, hs_cellar_decals.png) and "flame" (a lit
## bulb or lamp glass). The walls, floors and ceilings are HSWalls' and
## HSSurfaces' ("cellar", "mine" and "tunnel" styles; flagstones, coal floor,
## boards on joists, coal roof). The street's ground is half a metre thick over
## these rooms, so their own ceiling is a thin panel under it (CEIL), and the
## joists, the bulbs and the timber sets stand under that.

const KIT := "res://assets/models/high_street/hs_cellar_mine.glb"
const TEXTURES := "res://assets/textures/high_street/"
const PAINT := "cellar"
const DECAL := "decal"
const FLAME := "flame"
const PAINT_SHEET := "hs_cellar_paint"
const DECAL_SHEET := "hs_cellar_decals"
## How much of the atlas's painted value the material keeps (as HSArtProps.VALUE).
const VALUE := 0.8
const FLAME_GLOW := 2.2
const B1 := HSCafeBack.B1
## The old rooms' ceiling: just under the street's ground (0.5 m thick, its underside at -0.5).
const CEIL := -0.55
## The wall kit stands this far in from a room's line (half a wall, and the sheet's own depth).
const INSET := Level.WALL_T / 2.0 + 0.03
const CELLAR := "-1:cellar"
const MINE := "-1:mine"
const TUNNEL := "-1:tunnel"
## The rooms that get the ceiling panel (the tunnel has its own low roof, HSShell's).
const CEILED: Array[String] = ["CEL", "MIN"]
## The mine under the vault's galleries with a roof of their own (#830).
const DEEP_CEILED: Array[String] = ["INC", "DRF"]

## HSCafeBack.CELLAR's boxes in their art: node name -> [kind, yaw (deg), fit the box's size].
## A piece stands on the foot of its box.
const CELLAR_SWAPS := {
	"WineRackWest1": ["wine_rack_wall", 90.0, false],
	"WineRackWest2": ["wine_rack_wall", 90.0, false],
	"WineRackEast": ["wine_rack_long", -90.0, false],
	"CellarBarrel1": ["barrel", 40.0, true],
	"CellarBarrel2": ["barrel", 200.0, true],
	"CellarBarrel3": ["barrel", 115.0, true],
	"CellarBarrelToppled": ["barrel_toppled", 0.0, false],
	"CellarCrate": ["wine_crate", 8.0, false],
	"BrokenBottles": ["broken_bottles", 0.0, false],
	"CoalDustTrail": ["coal_trail", 0.0, false],
	"ScrapeMarks1": ["rack_scrapes", 0.0, false],
}
## Boxes that go with another's art: [node name, the kind that covers it].
const CELLAR_COVERED := [["ScrapeMarks2", "rack_scrapes"], ["DeadBulb", "dead_bulb"], ["DeadBulbCord", "dead_bulb"]]
## The sizes the fitted kinds are modelled to (x, y, z).
const MODELLED := {"barrel": Vector3(0.6, 0.9, 0.6), "tunnel_lump": Vector3(2.0, 1.2, 0.65), "coal_heap": Vector3(1.2, 0.5, 1.2)}
## The joists under the cellar's ceiling (along z): their x lines, the two by the hatch its trimmers.
const JOISTS: Array[float] = [-29.4, -28.1, -26.8, -25.5, -24.27, -22.73]
## The cellar's own extras: [kind, where (plan), yaw, scale].
const CELLAR_EXTRAS := [
	["dead_bulb", Vector3(-26.0, CEIL, -22.5), 0.0, Vector3.ONE],
	["dim_bulb", Vector3(-27.45, CEIL, -22.5), 0.0, Vector3.ONE],
	["hatch_collar", Vector3(-23.5, CEIL, -25.2), 0.0, Vector3(1, 2.2, 1)],  # its linings up through the ground's thickness
	["cellar_arch", Vector3(-28.0, B1, -26.0), 0.0, Vector3.ONE],
	["bottle_cluster", Vector3(-24.9, B1, -19.53), 0.0, Vector3.ONE],
	["bottle_cluster", Vector3(-22.72, B1, -19.6), 140.0, Vector3.ONE],
	["damp_patch", Vector3(-24.6, B1, -22.6), 0.0, Vector3.ONE],
	["damp_patch", Vector3(-28.9, B1, -22.1), 70.0, Vector3.ONE],
	# so the room doesn't read empty (the middle stays clear: the rack needs room to be dragged)
	["wine_crate", Vector3(-24.03, B1 + 0.69, -19.52), -17.0, Vector3(0.9, 0.9, 0.9)],  # a second crate on CellarCrate
	["bottle_cluster", Vector3(-29.3, B1, -22.3), 60.0, Vector3.ONE],  # between the west racks
	["bottle_cluster", Vector3(-24.75, B1, -25.3), 250.0, Vector3.ONE],  # by the ladder's foot
	["broken_bottles", Vector3(-22.75, B1, -23.4), 80.0, Vector3.ONE],  # fallen from the east rack
	["cobweb_sheet", Vector3(-27.45, CEIL - 0.22, -20.4), 0.0, Vector3(1.6, 1.2, 1)],  # slung between two joists
	["cobweb_sheet", Vector3(-24.9, CEIL - 0.22, -23.4), 0.0, Vector3(1.5, 1.0, 1)],
]
## The cellar's corners that wear a cobweb: [corner (plan x, z), yaw]. The kit's walls run out along +x and +z.
## (Not the south-east one: the hatch's collar fills it.)
const WEB_CORNERS := [[Vector2(-30, -19), 90.0], [Vector2(-22, -19), 180.0], [Vector2(-30, -26), 0.0]]
## HSLinks' freezer hatch ladder: the foot of its line under the hatch.
const LADDER_AT := Vector3(-23.5, B1, -25.79)
## The ladder's height against its model's: its top under the shut hatch's leaf (0.12 m thick), not in it.
const LADDER_FIT := 0.965

## HSMine.PIECES' one-off boxes in their art: node name -> [kind, yaw, fit the box's size].
const MINE_SWAPS := {
	"CoalCart": ["coal_cart", 0.0, false],
	"GalleryRubble1": ["gallery_rubble", 0.0, false],
	"GalleryPostLeft": ["gallery_set", 0.0, false],
	"CoalHeapNE": ["coal_heap", 0.0, true],
	"CoalHeapSW": ["coal_heap", 160.0, true],
	"Pickaxe": ["pickaxe", -70.0, false],  # i18n-ignore (node names)
	"MinerHelmet": ["miner_helmet", 35.0, false],
	"TunnelCoalSpill": ["coal_spill", 0.0, false],
}
## Where a swapped piece stands when it isn't the foot of its box: node name -> [plan point, scale].
const MINE_AT := {
	"GalleryRubble1": [Vector3(-30.5, B1, -30.0), Vector3.ONE],  # the gallery's middle
	"GalleryPostLeft": [Vector3(-29.1, B1, -30.0), Vector3(1, 0.93, 1)],  # the mouth's sill; under the ceiling
}
const MINE_COVERED := [["CoalCartLoad", "coal_cart"], ["GalleryRubble2", "gallery_rubble"], ["GalleryRubble3", "gallery_rubble"],
	["GalleryBrokenTimber", "gallery_set"], ["GalleryPostRight", "gallery_set"], ["GalleryLintel", "gallery_set"],
	["MineNoticeBoard", "mine_notice"]]
## The workings' own extras: [kind, where (plan), yaw]. The footing is the bank's foundation wall across
## the caved-in gallery's far end, over the fall.
const MINE_EXTRAS := [
	["bank_footing", Vector3(-31.82, B1, -30.0), 90.0],
	["timber_stack", Vector3(-22.82, B1, -33.0), 0.0],
	["mine_bucket", Vector3(-23.5, B1, -28.1), 200.0],
	["coal_spill", Vector3(-26.4, B1, -31.9), 65.0],  # shaken off the tub, either side of the rail
	["coal_spill", Vector3(-23.5, B1, -29.1), 20.0],
]
## A chamber cap's foot over the floor, and the height its props are modelled to: the sets stand under CEIL.
## The notice's kit board: its short bottom plank's half length and its height; it is stretched to pass the
## game's sign by this much all round.
const NOTICE_HALF := 0.56
const NOTICE_H := 0.75
const NOTICE_MARGIN := 0.04
const MINE_CAP_Y := 2.88
const MINE_POST_H := 3.13
## The length a chamber cap is modelled to (m): it is fitted between the chamber's walls.
const MINE_CAP_LEN := 6.8
## The rail's modelled run (m) and a crawl cap's depth under its box's middle.
const TRACK_RUN := 6.6
## Dim fills (no shadow) so the way through never crushes to black: the workings' energy, range, colour;
## along the tunnel one about every FILL_EVERY metres.
const FILL_COLOUR := Color(1.0, 0.77, 0.52)
const FILL_EVERY := 11.0
const MINE_FILL := [8.0, 0.45]
## The mine under the vault's rooms (#830), lit as the workings are.
const DEEP_ROOMS: Array[String] = ["INC", "DRF", "UVL"]
const TUNNEL_FILL := [7.0, 0.35]

## Tests: leave the greybox as its builders made it.
static var greybox_only := false
static var last_counts := {}


## Whether the kit and its atlas are in the build.
static func available() -> bool:
	return ResourceLoader.exists(KIT) and ResourceLoader.exists(TEXTURES + PAINT_SHEET + ".png")


## Whether `kind` is drawn from the kit.
static func has(kind: String) -> bool:
	if greybox_only or not available():
		return false
	register()
	return HSArtProps.has(kind)


## Hands HSArtProps this kit's three materials (it would paint an unknown key from the public props'
## atlas). Safe to call again; call it before anything draws a kind of this kit.
static func register() -> void:
	if HSArtProps._materials.has(PAINT) or not available():
		return
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = load(TEXTURES + PAINT_SHEET + ".png")
	paint.albedo_color = Color(VALUE, VALUE, VALUE)
	var orm_path := TEXTURES + PAINT_SHEET + "_orm.png"
	if ResourceLoader.exists(orm_path):
		var orm: Texture2D = load(orm_path)
		paint.roughness = 1.0
		paint.roughness_texture = orm
		paint.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		paint.metallic = 1.0
		paint.metallic_texture = orm
		paint.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	else:
		paint.roughness = 0.8
	HSArtProps._materials[PAINT] = paint
	var decal := StandardMaterial3D.new()
	var decal_path := TEXTURES + DECAL_SHEET + ".png"
	if ResourceLoader.exists(decal_path):
		decal.albedo_texture = load(decal_path)
	else:
		decal.albedo_color = Color(1, 1, 1, 0)
	decal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	decal.cull_mode = BaseMaterial3D.CULL_DISABLED
	decal.roughness = 1.0
	decal.metallic_specular = 0.0
	HSArtProps._materials[DECAL] = decal
	var flame := StandardMaterial3D.new()
	flame.albedo_color = Color(1.0, 0.82, 0.55)
	flame.emission_enabled = true
	flame.emission = Color(1.0, 0.66, 0.3)
	flame.emission_energy_multiplier = FLAME_GLOW
	HSArtProps._materials[FLAME] = flame


## Draws the cellar and the workings in their art. Call after HSCafeBack.build and HSMine.build
## (`cafe_back` is HSCafeBack's result) and after anything else that emits HSArtProps. Returns the counts.
static func build(lvl: Level, cafe_back: Dictionary) -> Dictionary:
	var counts := {"swapped": 0, "placed": 0, "meshes": 0, "triangles": 0, "fills": 0, "ceilings": 0}
	last_counts = counts
	if greybox_only or not available():
		return counts
	register()
	_ceilings(lvl, counts)
	_cellar(lvl, cafe_back, counts)
	_mine(lvl, counts)
	if lvl is HighStreetLevel:
		HSMineBreachArt.build(lvl as HighStreetLevel, counts)
	for mi in HSArtProps.emit(lvl):
		mi.name = "CellarArt"  # i18n-ignore (a node name)
		mi.set_meta("no_batch", true)
		counts.meshes += 1
		counts.triangles += (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	_fills(lvl, counts)
	print("[hs-cellar-art] %d boxes swapped, %d pieces in %d meshes, %d triangles, %d fills" % [counts.swapped, counts.placed, counts.meshes, counts.triangles, counts.fills])
	return counts


## The old rooms' ceilings: a thin panel under the street's ground in the room's own flat colour
## (HSSurfaces finishes it), cut round the hatch.
static func _ceilings(lvl: Level, counts: Dictionary) -> void:
	var holes: Array[Rect2] = HSLinks.holes_on(0)
	for code in CEILED:
		for rect: Rect2 in HSRooms.room(code).rects:
			for part in Level.cut_rects(rect, holes):
				var c := part.get_center()
				var m := lvl._visual_box(lvl, Vector3(c.x, CEIL + 0.02, c.y), Vector3(part.size.x, 0.04, part.size.y), HSSurfaces.ceiling_color(code))
				m.name = "%sOldCeiling" % code
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				m.set_meta("storey", -1)
				counts.ceilings += 1
	# The mine under the vault's galleries (#830): the shell's ceiling there is flush with the slab over it
	# (both faces at the wall's top), so their own roof hangs a few centimetres under it. The chamber's
	# roof is the vault's underside (HSMineBreach).
	for code in DEEP_CEILED:
		var room := HSRooms.room(code)
		var k := int(room.k)
		for rect: Rect2 in room.rects:
			for part in Level.cut_rects(rect, HSShell.voids_over(k)):
				var c := part.get_center()
				var m := lvl._visual_box(lvl, Vector3(c.x, Storey.y(k) + Level.WALL_H - 0.04, c.y), Vector3(part.size.x, 0.04, part.size.y), HSSurfaces.ceiling_color(code))
				m.name = "%sOldCeiling" % code
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				m.set_meta("storey", k)
				counts.ceilings += 1


static func _cellar(lvl: Level, cafe_back: Dictionary, counts: Dictionary) -> void:
	for p: Array in HSCafeBack.CELLAR:
		if CELLAR_SWAPS.has(p[0]):
			_swap(lvl, CELLAR, p, CELLAR_SWAPS[p[0]], [], counts)
	for c: Array in CELLAR_COVERED:
		if has(c[1]):
			_strip(lvl, c[0])
	if has("cellar_joist"):
		for x in JOISTS:
			_put(CELLAR, lvl, "cellar_joist", Vector3(x, CEIL, -22.5), 0.0, Vector3.ONE, counts)
	for e: Array in CELLAR_EXTRAS:
		_put(CELLAR, lvl, e[0], e[1], e[2], e[3], counts)
	if has("cobweb_corner"):
		for i in HSCafeBack.COBWEBS.size():
			_strip(lvl, "CellarCobweb%d" % i)
		for w: Array in WEB_CORNERS:
			var corner: Vector2 = w[0]
			var at := Vector3(corner.x + (INSET if corner.x < -26.0 else -INSET), CEIL, corner.y + (INSET if corner.y < -22.5 else -INSET))
			_put(CELLAR, lvl, "cobweb_corner", at, w[1], Vector3.ONE, counts)
	if has("hatch_ladder"):
		_strip_ladder(lvl)
		_put(CELLAR, lvl, "hatch_ladder", LADDER_AT, 0.0, Vector3(1, LADDER_FIT, 1), counts)
	var boards := cafe_back.get("boards") as Node3D
	if boards != null:
		_boards(lvl, boards, counts)


## The boarded doorway on HSCellarBoards' own nodes: the boards on "Mesh", the planks on the floor and
## the ends left on the arch under "LooseBoards", the swaying web on "Cobweb".
static func _boards(lvl: Level, boards: Node3D, counts: Dictionary) -> void:
	var foot := Transform3D(Basis.IDENTITY, Vector3(0, -HSCafeBack.BOARDS_SIZE.y / 2.0, 0))
	if has("cellar_boards") and HSArtProps.dress(boards, "cellar_boards", Basis.IDENTITY, lvl.mirrored) != null:
		counts.swapped += 1
	var loose := boards.get_node_or_null("LooseBoards") as Node3D
	if loose != null and has("loose_boards"):
		for c in loose.get_children():
			loose.remove_child(c)
			c.free()
		for kind: String in ["loose_boards", "board_stubs"]:
			if not has(kind):
				continue
			var mi := MeshInstance3D.new()
			mi.name = kind.to_pascal_case()
			mi.mesh = HSArtProps.mesh_of(kind, foot, lvl.mirrored)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.set_meta("no_batch", true)
			loose.add_child(mi)
			counts.placed += 1
	var web := boards.get_node_or_null("Cobweb") as MeshInstance3D
	if web != null and has("cobweb_sheet"):
		# the kit's web hangs from its top edge; the box it replaces was 0.5 tall about the node
		web.mesh = HSArtProps.mesh_of("cobweb_sheet", Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0)), lvl.mirrored)
		web.set_meta("no_batch", true)
		counts.swapped += 1


static func _mine(lvl: Level, counts: Dictionary) -> void:
	for p: Array in HSMine.PIECES:
		if MINE_SWAPS.has(p[0]):
			_swap(lvl, _area(p[1]), p, MINE_SWAPS[p[0]], MINE_AT.get(p[0], []), counts)
	for c: Array in MINE_COVERED:
		if has(c[1]):
			_strip(lvl, c[0])
	for e: Array in MINE_EXTRAS:
		_put(MINE, lvl, e[0], e[1], e[2], Vector3.ONE, counts)
	# The notice's board, wide enough to back the game's own sign whatever its language (#856: the sign's
	# cream board showed either side of it).
	var sign := lvl.get_node_or_null("MineNotice") as WorldSign
	var fit := Vector3.ONE
	if sign != null:
		fit = Vector3(maxf(1.0, (sign.size().x / 2.0 + NOTICE_MARGIN) / NOTICE_HALF), maxf(1.0, (sign.size().y + 2.0 * NOTICE_MARGIN) / NOTICE_H), 1.0)
	_put(MINE, lvl, "mine_notice", HSMine.NOTICE_AT + Vector3(0, 0, -0.03), 0.0, fit, counts)
	# The rest follows the greybox's own nodes, wherever HSMine puts them.
	if has("mine_post") and has("mine_cap"):
		for body in _named(lvl._nav, "MinePost"):
			var at := _plan(lvl, body)
			_strip_body(body)
			_put(MINE, lvl, "mine_post", Vector3(at.x, B1, at.z), 180.0 if _odd(at) else 0.0, Vector3(1, MINE_CAP_Y / MINE_POST_H, 1), counts)
		for beam in _named(lvl, "MineCapBeam"):
			var at := _plan(lvl, beam)
			var along_x := _box_of(beam).x >= _box_of(beam).z
			var length := maxf(_box_of(beam).x, _box_of(beam).z)
			_free(beam)
			_put(MINE, lvl, "mine_cap", Vector3(at.x, B1 + MINE_CAP_Y, at.z), 0.0 if along_x else 90.0, Vector3(length / MINE_CAP_LEN, 1, 1), counts)
	if has("tunnel_post") and has("tunnel_cap"):
		for body in _named(lvl._nav, "TunnelPost"):
			var at := _plan(lvl, body)
			_strip_body(body)
			_put(TUNNEL, lvl, "tunnel_post", Vector3(at.x, B1, at.z), 180.0 if _odd(at) else 0.0, Vector3.ONE, counts)
		for beam in _named(lvl, "TunnelCapBeam"):
			var at := _plan(lvl, beam)
			var size := _box_of(beam)
			_free(beam)
			_put(TUNNEL, lvl, "tunnel_cap", Vector3(at.x, at.y - size.y / 2.0, at.z), 0.0 if size.z >= size.x else 90.0, Vector3.ONE, counts)
	if has("mine_track"):
		var rails := _named(lvl, "MineRail")
		if rails.size() == 2:
			var a := _plan(lvl, rails[0])
			var b := _plan(lvl, rails[1])
			var size := _box_of(rails[0])
			var along_z := size.z >= size.x
			var run := size.z if along_z else size.x
			for r in rails:
				_free(r)
			for sleeper in _named(lvl, "MineSleeper"):
				_free(sleeper)
			_put(_area((a + b) / 2.0), lvl, "mine_track", Vector3((a.x + b.x) / 2.0, B1, (a.z + b.z) / 2.0), 0.0 if along_z else 90.0,
				Vector3(1, 1, run / TRACK_RUN), counts)
	if has("tunnel_lump"):
		for body in _named(lvl._nav, "TunnelLump"):
			var at := _plan(lvl, body)
			var size := _collider(body)
			var yaw := wall_yaw(at.x, at.z)
			var m: Vector3 = MODELLED["tunnel_lump"]
			var across := is_equal_approx(absf(yaw), 90.0)  # its wall is an x one: the box's x and z swap
			_strip_body(body)
			_put(_area(at), lvl, "tunnel_lump", Vector3(at.x, at.y - size.y / 2.0, at.z), yaw,
				Vector3((size.z if across else size.x) / m.x, size.y / m.y, (size.x if across else size.z) / m.z), counts)
			counts.swapped += 1
	if has("mine_lamp"):
		for cage in _named(lvl, "MineLamp"):
			if not cage is MeshInstance3D:
				continue  # the lamp's light: kept
			var at := _plan(lvl, cage)
			_free(cage)
			_put(_area(at), lvl, "mine_lamp", at, wall_yaw(at.x, at.z, storey_of(at.y)), Vector3.ONE, counts)
	if has("tunnel_mouth"):
		for d: Array in HSRooms.doors_of(-1, "TUN"):
			if d[1] == "MIN" or d[2] == "MIN":
				var at: Vector2 = d[3]
				var across := HSRooms.room_at(-1, at.x + 0.5, at.y) != HSRooms.room_at(-1, at.x - 0.5, at.y)  # the wall runs along z
				_put(MINE, lvl, "tunnel_mouth", Vector3(at.x, B1, at.y), 90.0 if across else 0.0, Vector3.ONE, counts)


## The yaw (deg) that turns a piece modelled with its wall at -z to the nearest wall of the room cell
## that plan point (x, z) on storey `k` (the cellar's unless asked) is in. 0 outside any room. Pure.
static func wall_yaw(x: float, z: float, k := -1) -> float:
	var code := HSRooms.room_at(k, x, z)
	if code == "":
		return 0.0
	var best := INF
	var yaw := 0.0
	for rect: Rect2 in HSRooms.room(code).rects:
		if not rect.grow(0.01).has_point(Vector2(x, z)):
			continue
		# [distance to the wall, the yaw that puts the piece's -z on it]
		for edge: Array in [[z - rect.position.y, 0.0], [rect.end.y - z, 180.0], [x - rect.position.x, 90.0], [rect.end.x - x, -90.0]]:
			if float(edge[0]) < best:
				best = edge[0]
				yaw = edge[1]
	return yaw


## The storey a piece at height `y` stands on: its floor's, for anything from the floor to the ceiling. Pure.
static func storey_of(y: float) -> int:
	return floori((y + 0.5) / Storey.HEIGHT)


## The fill lights' places (plan): the workings' middle, then along every cell of the tunnel, then the
## middle of every cell of the mine under the vault (#830; DEEP_ROOMS). Pure.
static func fill_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var chamber: Rect2 = HSRooms.room("MIN").rects[0]
	out.append(Vector3(chamber.get_center().x, B1 + 2.4, chamber.get_center().y))
	for rect: Rect2 in HSRooms.room("TUN").rects:
		var along_x := rect.size.x >= rect.size.y
		var run := rect.size.x if along_x else rect.size.y
		var n := maxi(1, roundi(run / FILL_EVERY))
		for i in n:
			var t := (float(i) + 0.5) / n
			var c := rect.get_center()
			out.append(Vector3(rect.position.x + run * t, B1 + 0.9, c.y) if along_x else Vector3(c.x, B1 + 0.9, rect.position.y + run * t))
	for code: String in DEEP_ROOMS:
		var room := HSRooms.room(code)
		for rect: Rect2 in room.rects:
			out.append(Vector3(rect.get_center().x, Storey.y(int(room.k)) + 2.2, rect.get_center().y))
	return out


static func _fills(lvl: Level, counts: Dictionary) -> void:
	var points := fill_points()
	for i in points.size():
		var k := storey_of(points[i].y)
		var spec: Array = TUNNEL_FILL if i > 0 and k == -1 else MINE_FILL
		var l := OmniLight3D.new()
		l.name = "MineFill" if i == 0 else ("TunnelFill%d" % i if k == -1 else "DeepFill%d" % i)
		l.position = lvl._m(points[i])
		l.light_color = FILL_COLOUR
		l.omni_range = spec[0]
		l.omni_attenuation = 1.2
		l.light_energy = spec[1]
		l.light_specular = 0.2
		l.shadow_enabled = false
		l.set_meta("storey", k)
		lvl.add_child(l, true)
		counts.fills += 1


## Greybox piece `p` (HSCafeBack's and HSMine's rows: name, centre, size, colour, solid) drawn as `swap`
## ([kind, yaw, fit]) on the foot of its box, or at `at` ([plan point, scale]). The box's mesh goes; its body stays.
static func _swap(lvl: Level, area: String, p: Array, swap: Array, at: Array, counts: Dictionary) -> void:
	var kind: String = swap[0]
	if not has(kind):
		return
	var centre: Vector3 = p[1]
	var size: Vector3 = p[2]
	var scale := Vector3.ONE
	if swap[2] and MODELLED.has(kind):
		var m: Vector3 = MODELLED[kind]
		scale = Vector3(size.x / m.x, size.y / m.y, size.z / m.z)
	var foot := Vector3(centre.x, centre.y - size.y / 2.0, centre.z)
	if size.y < 0.05:
		foot.y = roundf(foot.y * 10.0) / 10.0  # a mark on the floor: the floor itself
	if not at.is_empty():
		foot = at[0]
		scale = at[1]
	_strip(lvl, p[0])
	_put(area, lvl, kind, foot, swap[1], scale, counts)
	counts.swapped += 1


## Gathers `kind` at plan point `at`, turned `yaw` degrees (mirrored with the layout).
static func _put(area: String, lvl: Level, kind: String, at: Vector3, yaw: float, scale: Vector3, counts: Dictionary) -> void:
	if not has(kind):
		return
	var turn := deg_to_rad(yaw)
	var basis := Basis(Vector3.UP, -turn if lvl.mirrored else turn) * Basis.from_scale(scale)
	HSArtProps.place(area, kind, Transform3D(basis, lvl._m(at)), lvl.mirrored)
	counts.placed += 1


## The mesh a plan point's piece is merged into: the tunnel's or the workings', or on a deeper storey
## (the mine under the vault, #830) that storey's.
static func _area(at: Vector3) -> String:
	var k := storey_of(at.y)
	if k < -1:
		return "%d:mine" % k
	return TUNNEL if HSRooms.room_at(-1, at.x, at.z) == "TUN" else MINE


## A node's place in plan space (the mirror is its own inverse).
static func _plan(lvl: Level, n: Node) -> Vector3:
	return lvl._m((n as Node3D).position)


## A steady coin for a place: every peer and every rebuild turns the same prop the same way.
static func _odd(at: Vector3) -> bool:
	return posmod(roundi(at.x * 2.0) + roundi(at.z * 2.0), 2) == 1


## `parent`'s children whose name starts with `prefix` (the repeated pieces: Godot numbers the later ones).
static func _named(parent: Node, prefix: String) -> Array[Node]:
	var out: Array[Node] = []
	for c in parent.get_children():
		if str(c.name).lstrip("@").begins_with(prefix):
			out.append(c)
	return out


## A visual box's size (zero if it is none).
static func _box_of(n: Node) -> Vector3:
	var mi := n as MeshInstance3D
	return (mi.mesh as BoxMesh).size if mi != null and mi.mesh is BoxMesh else Vector3.ZERO


## A body's box collider's size.
static func _collider(body: Node) -> Vector3:
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3.ZERO


## Frees a visual box (not anything else).
static func _free(n: Node) -> void:
	var mi := n as MeshInstance3D
	if mi != null and mi.mesh is BoxMesh:
		mi.get_parent().remove_child(mi)
		mi.free()


## Frees the flat box mesh of greybox node `n` (a body under the navmesh's parse, or a visual box under
## the level). A body keeps its collider.
static func _strip(lvl: Level, n: String) -> void:
	var body := lvl._nav.get_node_or_null(n)
	if body != null:
		_strip_body(body)
	var visual := lvl.get_node_or_null(n)
	if visual != null:
		_free(visual)


static func _strip_body(body: Node) -> void:
	for c in body.get_children():
		_free(c)


## The greybox ladder's rungs and stiles below the freezer's floor (GBLinks.add_ladder's boxes on storey -1).
static func _strip_ladder(lvl: Level) -> void:
	for c in lvl.get_children():
		var mi := c as MeshInstance3D
		if mi == null or not (mi.mesh is BoxMesh) or int(mi.get_meta("storey", 99)) != -1:
			continue
		var at := lvl._m(mi.position)
		if absf(at.z - LADDER_AT.z) < 0.02 and absf(at.x - LADDER_AT.x) < 0.4 and at.y > B1 and at.y < 0.0:
			_free(mi)
