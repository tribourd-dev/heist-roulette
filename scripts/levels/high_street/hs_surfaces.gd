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
## | walls (Level.C_WALL) | sage-green marble: the mottled tinted finish in WALL_TINT |
## | public floors (HighStreetLevel.FLOOR_COLOR, public) | terrazzo, green |
## | staff floors | sealed concrete |
## | vault floors | terrazzo, warm |
## | ceilings, steel (stairs, railings), the street | coffers, treads, setts |
## | the neighbours' walls | ashlar (their own cream stone) |
##
## Visual only: like GBSurfaces it swaps meshes and materials, never a
## collider, the navmesh or a transform, and runs where the level batches (a
## window). No new art: every picture is the Grand Bank's (ASSET_MANIFEST).

## The walls' tint under the mottled finish: the Branch Office's green, lightened.
const WALL_TINT := Color(0.66, 0.74, 0.64)

static var last_ms := 0.0
static var last_count := 0


## The finish for a flat colour on High Street, or "" for none. Pure.
static func finish(color: Color) -> String:
	if color.is_equal_approx(Level.C_WALL):
		return "patina"
	if color.is_equal_approx(HSOutdoors.C_NEIGHBOUR):
		return "ashlar"
	if color.is_equal_approx(Level.C_GROUND):
		return "setts"
	if color.is_equal_approx(Level.C_STEEL):
		return "tread"
	if color.is_equal_approx(Level.C_CEILING):
		return "coffer"
	if color.is_equal_approx(HighStreetLevel.FLOOR_COLOR[HSRooms.STAFF]):
		return "sealed_concrete"
	if color.is_equal_approx(HighStreetLevel.FLOOR_COLOR[HSRooms.PUBLIC]) or color.is_equal_approx(HighStreetLevel.FLOOR_COLOR[HSRooms.VAULT]):
		return "terrazzo"
	return ""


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
			var flat := mat
			if kind == "patina":
				flat = mat.duplicate() as StandardMaterial3D
				flat.albedo_color = WALL_TINT
			cache[key] = GBSurfaces._material(flat, kind)
		var mesh := GBSurfaces._reprojected(level, instance, float(GBSurfaces.SCALES.get(kind, 2.6)))
		if mesh == null:
			continue
		mesh.surface_set_material(0, cache[key])
		instance.mesh = mesh
		count += 1
	last_count = count
	last_ms = (Time.get_ticks_usec() - t0) / 1000.0
