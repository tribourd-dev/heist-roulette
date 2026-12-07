class_name HSSurfaces
extends RefCounted
## The High Street Branch's surface finishes (#617; spec section 5: the Grand
## Bank's surface kit, "the Branch Office's green-and-brass palette carried
## through, not the Grand Bank's cream stone"). The Grand Bank's own textures
## (GBSurfaces: its projection and material code), re-tinted, picked by each
## batched mesh's flat colour:
##
## | Flat colour | Finish |
## |---|---|
## | walls (Level.C_WALL) | cream stone, High Street's own sheet (#684): what shows of a bare wall once HSWalls has dressed its faces (door reveals, wall tops, the parapet's back) |
## | public floors (HighStreetLevel.FLOOR_COLOR, public) | warm umber terrazzo, brass strips, High Street's own sheet (#815) |
## | staff floors | sealed cool-grey concrete, its own sheet (#815) |
## | vault floors | a warmer, redder terrazzo, its own sheet (#815) |
## | ceilings, steel (stairs, railings), the street | coffers, treads, setts |
## | the neighbours' walls | dusk-plum brick, High Street's own sheet (#684, the art bible's street colour) |
##
## Visual only: like GBSurfaces it swaps meshes and materials, never a
## collider, the navmesh or a transform, and runs where the level batches (a
## window). The ceilings, treads and setts are the Grand Bank's pictures; the OWN
## sheets are High Street's, painted in Blender (tools/blender/hs_wall_sheets.py,
## hs_floor_sheets.py; ASSET_MANIFEST). The floors follow the art bible: darker
## than the walls round them (public #4A4238, staff #3A3F46), polished enough to
## catch the lamps, and never crushed to black under the atmosphere pass.

## High Street's own finishes: kind -> [texture, metres per repeat, roughness, the flat colour without the file].
const OWN := {
	"stone": ["res://assets/textures/high_street/hs_wall_stone.png", 4.0, 0.8, Color(0.89, 0.82, 0.66)],
	"plum_brick": ["res://assets/textures/high_street/hs_wall_brick_plum.png", 4.0, 0.85, Color(0.49, 0.36, 0.45)],
	"terrazzo": ["res://assets/textures/high_street/hs_floor_terrazzo.png", 4.0, 0.5, Color(0.29, 0.26, 0.22)],
	"sealed_concrete": ["res://assets/textures/high_street/hs_floor_concrete.png", 4.0, 0.6, Color(0.23, 0.25, 0.27)],
	"terrazzo_vault": ["res://assets/textures/high_street/hs_floor_terrazzo_vault.png", 4.0, 0.5, Color(0.31, 0.21, 0.16)],
	"flagstone": ["res://assets/textures/high_street/hs_floor_flagstone.png", 4.0, 0.85, Color(0.3, 0.28, 0.25)],
	"coal_floor": ["res://assets/textures/high_street/hs_floor_coal.png", 4.0, 0.9, Color(0.13, 0.13, 0.14)],
	"cellar_boards": ["res://assets/textures/high_street/hs_ceiling_cellar.png", 4.0, 0.85, Color(0.25, 0.19, 0.13)],
	"coal_roof": ["res://assets/textures/high_street/hs_ceiling_mine.png", 4.0, 0.9, Color(0.17, 0.16, 0.15)],
}
## The old rooms under the café (#823's art: the wine cellar, the coal workings, the old tunnel, and since #830 the mine on down under the vault): room ->
## [floor finish, ceiling finish]. Their slabs are built in MARK's flat colours, which finish() reads back.
const OLD_ROOMS := {"CEL": ["flagstone", "cellar_boards"], "MIN": ["coal_floor", "coal_roof"], "TUN": ["coal_floor", "coal_roof"], "HED": ["coal_floor", "coal_roof"],
	"INC": ["coal_floor", "coal_roof"], "DRF": ["coal_floor", "coal_roof"], "UVL": ["coal_floor", "coal_roof"]}  # the mine under the vault (#830)
const MARK := {"flagstone": Color(0.3, 0.28, 0.25), "coal_floor": Color(0.13, 0.13, 0.14), "cellar_boards": Color(0.25, 0.19, 0.13),
	"coal_roof": Color(0.17, 0.16, 0.15)}
## The floors' extras: kind -> [how much of the sheet's painted value the material keeps, normal strength (the
## sheet's "_normal" twin; 0 = none)]. The other sheets keep DEFAULT_VALUE and carry no normal map.
const FLOORS := {"terrazzo": [0.93, 0.5], "sealed_concrete": [0.9, 0.6], "terrazzo_vault": [0.95, 0.5],
	"flagstone": [1.0, 0.8], "coal_floor": [1.0, 0.9], "cellar_boards": [1.0, 0.7], "coal_roof": [1.0, 0.9]}
## A polished floor mirrors the lamps as a soft sheen, not a white blot (StandardMaterial3D's default is 0.5).
const FLOOR_SPECULAR := 0.3
const DEFAULT_VALUE := 0.72

static var last_ms := 0.0
static var last_count := 0


## The finish for a flat colour on High Street, or "" for none. Pure.
static func finish(color: Color) -> String:
	if color.is_equal_approx(Level.C_WALL):
		return "stone"
	if color.is_equal_approx(HSOutdoors.C_NEIGHBOUR):
		return "plum_brick"
	if color.is_equal_approx(Level.C_GROUND):
		return "setts"
	if color.is_equal_approx(Level.C_STEEL):
		return "tread"
	if color.is_equal_approx(Level.C_CEILING):
		return "coffer"
	if color.is_equal_approx(HighStreetLevel.FLOOR_COLOR[HSRooms.STAFF]):
		return "sealed_concrete"
	if color.is_equal_approx(HighStreetLevel.FLOOR_COLOR[HSRooms.PUBLIC]):
		return "terrazzo"
	if color.is_equal_approx(HighStreetLevel.FLOOR_COLOR[HSRooms.VAULT]):
		return "terrazzo_vault"
	for kind: String in MARK:
		if color.is_equal_approx(MARK[kind]):
			return kind
	return ""


## The flat colour room `code`'s floor is built in: its own finish's (OLD_ROOMS), or `usual`. Pure.
static func floor_color(code: String, usual: Color) -> Color:
	return MARK[OLD_ROOMS[code][0]] if OLD_ROOMS.has(code) else usual


## The flat colour room `code`'s ceiling is built in. Pure.
static func ceiling_color(code: String) -> Color:
	return MARK[OLD_ROOMS[code][1]] if OLD_ROOMS.has(code) else Level.C_CEILING


## Re-skins every finishable batch under `level`.
static func apply(level: Level) -> void:
	var t0 := Time.get_ticks_usec()
	var cache := {}
	var count := 0
	for instance: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		if instance.mesh == null or instance.mesh.get_surface_count() != 1:
			continue
		var mat := instance.get_active_material(0) as StandardMaterial3D
		if mat == null or mat.albedo_texture != null or mat.emission_enabled \
				or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var kind := finish(mat.albedo_color)
		if kind.is_empty() or not Arch.batchable(level, instance):
			continue
		var key := mat.get_instance_id()
		if not cache.has(key):
			cache[key] = own_material(mat, kind) if OWN.has(kind) else GBSurfaces._material(mat, kind)
		var scale := float(OWN[kind][1]) if OWN.has(kind) else float(GBSurfaces.SCALES.get(kind, 2.6))
		var mesh := GBSurfaces._reprojected(level, instance, scale)
		if mesh == null:
			continue
		mesh.surface_set_material(0, cache[key])
		instance.mesh = mesh
		count += 1
	last_count = count
	last_ms = (Time.get_ticks_usec() - t0) / 1000.0


## A copy of `flat` in one of High Street's own sheets (its flat colour if the picture isn't in the build).
static func own_material(flat: StandardMaterial3D, kind: String) -> StandardMaterial3D:
	var o: Array = OWN[kind]
	var m := flat.duplicate() as StandardMaterial3D
	m.roughness = float(o[2])
	if ResourceLoader.exists(o[0]):
		var value := float(FLOORS[kind][0]) if FLOORS.has(kind) else DEFAULT_VALUE
		m.albedo_color = Color(value, value, value)  # the sheet's value under the High Street profile's lift (as HSWalls.VALUE)
		m.albedo_texture = load(o[0])
		if FLOORS.has(kind):
			m.metallic_specular = FLOOR_SPECULAR
		var normal := str(o[0]).replace(".png", "_normal.png")
		if FLOORS.has(kind) and float(FLOORS[kind][1]) > 0.0 and ResourceLoader.exists(normal):
			m.normal_enabled = true
			m.normal_texture = load(normal)
			m.normal_scale = float(FLOORS[kind][1])
	else:
		m.albedo_color = o[3]
	return m
