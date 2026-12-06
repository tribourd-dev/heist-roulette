extends GutTest
## The High Street Branch's finishes (#617): the Grand Bank's textures and High
## Street's own painted sheets (walls #684, floors #815), by flat colour; they
## re-skin the batches and change no collider or navmesh.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _level(seed_value: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("high_street")
	return h.level


func test_finish_by_colour() -> void:
	assert_eq(HSSurfaces.finish(Level.C_WALL), "stone", "bare walls: High Street's own cream stone (the faces wear HSWalls)")
	assert_eq(HSSurfaces.finish(Level.C_CEILING), "coffer")
	assert_eq(HSSurfaces.finish(Level.C_STEEL), "tread")
	assert_eq(HSSurfaces.finish(Level.C_GROUND), "setts")
	assert_eq(HSSurfaces.finish(HighStreetLevel.FLOOR_COLOR[HSRooms.PUBLIC]), "terrazzo")
	assert_eq(HSSurfaces.finish(HighStreetLevel.FLOOR_COLOR[HSRooms.VAULT]), "terrazzo_vault", "the vault level's own, warmer terrazzo")
	assert_eq(HSSurfaces.finish(HighStreetLevel.FLOOR_COLOR[HSRooms.STAFF]), "sealed_concrete")
	assert_eq(HSSurfaces.finish(HSOutdoors.C_NEIGHBOUR), "plum_brick")
	assert_eq(HSSurfaces.finish(Color(0.8, 0.65, 0.2)), "", "brass, gold, props: their own colours")


func test_finishes_apply_and_leave_colliders_and_navmesh_alone() -> void:
	var lvl := _level(1)
	var before := _colliders(lvl)
	var nav_before := _nav_polys(lvl)
	Arch.batch_static(lvl, Arch.BATCH_CELL, true)  # what a window does (headless skips it)
	lvl.apply_surface_finishes()
	assert_gt(HSSurfaces.last_count, 30, "the shell's batches are re-skinned")
	assert_lt(HSSurfaces.last_ms, 1000.0, "a small part of the build")
	var found := {}
	var own := {}
	for mi: MeshInstance3D in lvl.find_children("*", "MeshInstance3D", true, false):
		var m := mi.get_active_material(0) as StandardMaterial3D if mi.mesh != null else null
		if m == null or m.albedo_texture == null or mi.has_meta("no_batch"):
			continue
		if not m.albedo_texture.resource_path.begins_with(GBSurfaces.DIRECTORY):
			own[m.albedo_texture.resource_path.get_file().get_basename()] = true
			continue
		found[m.albedo_texture.resource_path.get_file().get_basename()] = true
		assert_eq(mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV].size(), mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(), "UVs on every vertex")
	# The last plain steel slabs were the bullion cage's sides: with the painted props' bars (#769) no steel
	# box is left to take the tread.
	var slabs := not (HSArtProps.available() and HSArtProps.has(HSVaultArt.BARS))
	for f in (["coffer", "tread", "setts"] if slabs else ["coffer", "setts"]):
		assert_true(found.has(f), "%s is on the level" % f)
	for f in ["hs_floor_terrazzo", "hs_floor_concrete", "hs_floor_terrazzo_vault"]:
		assert_true(own.has(f), "%s: High Street's own painted floor (#815)" % f)
	assert_false(found.has("terrazzo") or found.has("sealed_concrete"), "no floor still wears the Grand Bank's sheet")
	assert_true(own.has("hs_wall_stone"), "bare walls carry High Street's cream stone")
	assert_true(own.has("hs_wall_brick_plum"), "the neighbours' walls carry the street's plum brick")
	assert_eq(_colliders(lvl), before, "no collider moved, resized or appeared")
	assert_eq(_nav_polys(lvl), nav_before, "the navmesh is untouched")


func _colliders(lvl: Level) -> int:
	var h := 0
	for c: CollisionShape3D in lvl.find_children("*", "CollisionShape3D", true, false):
		h = hash([h, c.global_position.snapped(Vector3.ONE * 0.01), c.shape.get_class()])
	return h


func _nav_polys(lvl: Level) -> int:
	var n := 0
	for r in lvl.nav_regions:
		n += (r as NavigationRegion3D).navigation_mesh.get_polygon_count()
	return n


## The art bible (#815): floors are darker than walls. The sheets' own flat colours (what a build without the
## pictures shows) sit under the walls', and no floor is crushed to black.
func test_floors_are_darker_than_walls_and_not_black() -> void:
	var wall := float((HSSurfaces.OWN["stone"][3] as Color).get_luminance())
	for kind: String in HSSurfaces.FLOORS:
		assert_true(HSSurfaces.OWN.has(kind), "%s has a sheet" % kind)
		var c: Color = HSSurfaces.OWN[kind][3]
		assert_lt(c.get_luminance(), wall, "%s is darker than the walls" % kind)
		assert_gt(c.get_luminance(), 0.12, "%s isn't crushed to black" % kind)
		assert_between(float(HSSurfaces.FLOORS[kind][0]), 0.5, 1.2, "%s keeps most of its painted value" % kind)


func test_a_floor_material_wears_its_sheet_and_normal() -> void:
	var flat := StandardMaterial3D.new()
	flat.albedo_color = HighStreetLevel.FLOOR_COLOR[HSRooms.PUBLIC]
	var m := HSSurfaces.own_material(flat, "terrazzo")
	if not ResourceLoader.exists(HSSurfaces.OWN["terrazzo"][0]):
		assert_eq(m.albedo_color, HSSurfaces.OWN["terrazzo"][3], "without the picture: the bible's flat colour")
		return
	assert_eq(m.albedo_texture.resource_path, HSSurfaces.OWN["terrazzo"][0])
	assert_true(m.normal_enabled, "the strips' faint relief")
	assert_lt(m.roughness, 0.6, "polished: it catches the lamps")
	assert_eq(flat.albedo_texture, null, "the flat material is left alone")
	var wall := HSSurfaces.own_material(flat, "stone")
	assert_almost_eq(wall.albedo_color.r, HSSurfaces.DEFAULT_VALUE, 0.001, "the wall sheets keep their value")
	assert_false(wall.normal_enabled)
