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
## | public floors (HighStreetLevel.FLOOR_COLOR, public) | terrazzo, green |
## | staff floors | sealed concrete |
## | vault floors | terrazzo, warm |
## | ceilings, steel (stairs, railings), the street | coffers, treads, setts |
## | the neighbours' walls | dusk-plum brick, High Street's own sheet (#684, the art bible's street colour) |
##
## Visual only: like GBSurfaces it swaps meshes and materials, never a
## collider, the navmesh or a transform, and runs where the level batches (a
## window). The pictures are the Grand Bank's, but the two OWN sheets, painted in
## Blender (tools/blender/hs_wall_sheets.py; ASSET_MANIFEST).

## High Street's own finishes: kind -> [texture, metres per repeat, roughness, the flat colour without the file].
const OWN := {
	"stone": ["res://assets/textures/high_street/hs_wall_stone.png", 4.0, 0.8, Color(0.89, 0.82, 0.66)],
	"plum_brick": ["res://assets/textures/high_street/hs_wall_brick_plum.png", 4.0, 0.85, Color(0.49, 0.36, 0.45)],
}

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
		m.albedo_color = Color(0.72, 0.72, 0.72)  # the sheet's value under the High Street profile's lift (as HSWalls.VALUE)
		m.albedo_texture = load(o[0])
	else:
		m.albedo_color = o[3]
	return m
