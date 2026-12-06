extends GutTest
## The old wine cellar and the forgotten coal workings in their art (#823's art
## pass, HSCellarArt): the kit has every kind the tables name, on its own three
## materials; the rooms take their own wall, floor and ceiling finishes; the art
## replaces box meshes only (every collider, body, light and script the greybox
## made is still there, on both layouts); and with the art off the greybox
## stands as before.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## The art bar's guide for one prop (triangles); the tub, the rail and the mouth's packing are the big ones.
const GUIDE := 2200


func after_each() -> void:
	HSCellarArt.greybox_only = false


func _level(seed_value: int) -> HighStreetLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("high_street")
	return h.level


func _has_kit() -> bool:
	return HSCellarArt.available() and HSArtProps.has("cellar_boards")


## Every static body's name and box size under the navmesh's parse, sorted.
func _colliders(lvl: Level) -> Array[String]:
	var out: Array[String] = []
	for body in lvl._nav.get_children():
		if not body is StaticBody3D:
			continue
		for c in body.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
				out.append("%s %s %s" % [body.name, (body as Node3D).position.snapped(Vector3.ONE * 0.01), ((c as CollisionShape3D).shape as BoxShape3D).size])
	out.sort()
	return out


func _kinds_named() -> Array[String]:
	var out: Array[String] = ["cellar_joist", "cobweb_corner", "cobweb_sheet", "hatch_ladder", "cellar_boards", "loose_boards", "board_stubs",
		"mine_post", "mine_cap", "tunnel_post", "tunnel_cap", "mine_lamp", "mine_notice", "mine_track", "tunnel_lump", "tunnel_mouth",
		"wine_rack", "barrel"]
	for table: Dictionary in [HSCellarArt.CELLAR_SWAPS, HSCellarArt.MINE_SWAPS]:
		for n: String in table:
			out.append(table[n][0])
	for e: Array in HSCellarArt.CELLAR_EXTRAS + HSCellarArt.MINE_EXTRAS:
		out.append(e[0])
	for c: Array in HSCellarArt.CELLAR_COVERED + HSCellarArt.MINE_COVERED:
		out.append(c[1])
	return out


func test_the_kit_has_every_kind_the_tables_name() -> void:
	if not _has_kit():
		pending("no cellar kit in this checkout (LFS)")
		return
	for kind in _kinds_named():
		assert_true(HSArtProps.has(kind), "the kit has %s" % kind)
		assert_lte(HSArtProps.triangles(kind), GUIDE, "%s within the guide" % kind)
	# the movables' kinds are named as HSCafeCrate's furniture, and fit its boxes
	for furniture: String in ["wine_rack", "barrel"]:
		assert_true(HSCafeCrate.CRATES.has(furniture), "%s is a crate's furniture" % furniture)


func test_the_kit_draws_on_its_own_three_materials() -> void:
	if not _has_kit():
		pending("no cellar kit in this checkout (LFS)")
		return
	HSCellarArt.register()
	var keys := {}
	for kind in _kinds_named():
		for key: String in HSArtProps._kit[kind]:
			keys[key] = true
	for key: String in keys:
		assert_true(key in [HSCellarArt.PAINT, HSCellarArt.DECAL, HSCellarArt.FLAME], "key %s is the kit's own" % key)
	var paint := HSArtProps.material(HSCellarArt.PAINT)
	assert_eq(paint.albedo_texture.resource_path, HSCellarArt.TEXTURES + HSCellarArt.PAINT_SHEET + ".png", "the body is painted from the kit's own atlas")
	assert_eq(HSArtProps.material(HSCellarArt.DECAL).transparency, BaseMaterial3D.TRANSPARENCY_ALPHA, "the webs and the dust are see-through")
	assert_true(HSArtProps.material(HSCellarArt.FLAME).emission_enabled, "a lit glass glows")
	assert_ne(HSArtProps.material(HSArtProps.PAINT), paint, "the public props keep their own atlas")


func test_the_old_rooms_have_their_own_walls_floors_and_ceilings() -> void:
	for code: String in ["CEL", "MIN", "TUN"]:
		var pair: Array = HSSurfaces.OLD_ROOMS[code]
		assert_eq(HSSurfaces.finish(HSSurfaces.floor_color(code, Color.WHITE)), pair[0], "%s floor" % code)
		assert_eq(HSSurfaces.finish(HSSurfaces.ceiling_color(code)), pair[1], "%s ceiling" % code)
		for kind: String in pair:
			assert_true(HSSurfaces.OWN.has(kind), "%s is one of High Street's own finishes" % kind)
			if _has_kit():
				assert_true(ResourceLoader.exists(HSSurfaces.OWN[kind][0]), "%s has its picture" % kind)
				assert_true(ResourceLoader.exists(String(HSSurfaces.OWN[kind][0]).replace(".png", "_normal.png")), "%s has its normal map" % kind)
	assert_eq(HSSurfaces.floor_color("CAK", Color.RED), Color.RED, "the kitchen's floor is as it was")
	assert_eq(HSSurfaces.ceiling_color("CAK"), Level.C_CEILING, "the kitchen's ceiling is as it was")
	assert_eq(HSSurfaces.finish(Level.C_CEILING), "coffer", "the other ceilings keep their coffers")
	if _has_kit():
		HSWalls._read_kit()
		for style: String in ["cellar", "mine", "tunnel"]:
			assert_true(HSWalls._kit.has(HSWalls.STYLES[style][0]), "the %s wall's piece is read from the cellar kit" % style)


func test_the_art_replaces_meshes_and_nothing_else() -> void:
	if not _has_kit():
		pending("no cellar kit in this checkout (LFS)")
		return
	for seed_value: int in [0, 1]:
		HSCellarArt.greybox_only = true
		var grey := _level(seed_value)
		var grey_colliders := _colliders(grey)
		var grey_lights := grey.find_children("MineLamp*", "OmniLight3D", true, false).size()
		assert_eq(int(grey.cellar_art.placed), 0, "greybox only: nothing placed")
		assert_not_null(grey._nav.get_node_or_null("CoalCart").get_child(1), "greybox only: the cart keeps its box")
		grey.heist.free()
		HSCellarArt.greybox_only = false
		var lvl := _level(seed_value)
		assert_eq(_colliders(lvl), grey_colliders, "seed %d: every collider as the greybox's" % seed_value)
		assert_eq(lvl.find_children("MineLamp*", "OmniLight3D", true, false).size(), grey_lights, "seed %d: the lamps still burn" % seed_value)
		var counts: Dictionary = lvl.cellar_art
		assert_gt(int(counts.swapped), 20, "seed %d: the boxes are swapped" % seed_value)
		assert_gt(int(counts.placed), 60, "seed %d: the pieces are placed" % seed_value)
		assert_lte(int(counts.meshes), 9, "seed %d: at most a mesh per room and material" % seed_value)
		for n: String in ["CoalCart", "WineRackWest1", "GalleryRubble1", "TunnelLumpN1"]:
			var body := lvl._nav.get_node_or_null(n)
			assert_not_null(body, "seed %d: %s is still a body" % [seed_value, n])
			for c in body.get_children():
				assert_false(c is MeshInstance3D, "seed %d: %s has lost its box mesh" % [seed_value, n])
		for mi: MeshInstance3D in lvl.find_children("CellarArt*", "MeshInstance3D", false, false):
			assert_eq(int(mi.get_meta("storey")), -1, "the art is on the cellar's storey")
			var box := mi.get_aabb()
			var x0 := -box.end.x if lvl.mirrored else box.position.x
			var x1 := -box.position.x if lvl.mirrored else box.end.x
			assert_gt(x0, -32.3, "seed %d: inside the old rooms (west)" % seed_value)
			assert_lt(x1, 2.3, "seed %d: inside the old rooms (east)" % seed_value)
			assert_gt(box.position.z, -38.3, "seed %d: inside the old rooms (north)" % seed_value)
			assert_lt(box.end.z, -18.7, "seed %d: inside the old rooms (south)" % seed_value)
			assert_lt(box.end.y, HSCafeBack.B1 + Level.WALL_H + 0.25, "seed %d: under the freezer's floor" % seed_value)
		lvl.heist.free()


func test_the_boarded_doorway_keeps_its_nodes() -> void:
	if not _has_kit():
		pending("no cellar kit in this checkout (LFS)")
		return
	var lvl := _level(0)
	var boards: HSCellarBoards = lvl.cafe_back.boards
	var mesh := boards.get_node("Mesh") as MeshInstance3D
	assert_true(mesh.mesh is ArrayMesh, "the boards are the kit's")
	var loose := boards.get_node("LooseBoards") as Node3D
	assert_false(loose.visible, "the pulled planks are hidden while the boards are up")
	assert_eq(loose.get_child_count(), 2, "the planks on the floor and the ends left on the arch")
	var web := boards.get_node("Cobweb") as MeshInstance3D
	assert_true(web.mesh is ArrayMesh, "the draught's cobweb is the kit's")
	# the planks lie on the cellar's floor, in front of the doorway
	var planks := (loose.get_child(0) as MeshInstance3D).get_aabb()
	assert_almost_eq(planks.position.y, -HSCafeBack.BOARDS_SIZE.y / 2.0, 0.05, "on the floor")
	assert_gt(planks.end.z, 1.0, "out into the cellar")


func test_the_workings_pieces_turn_to_their_nearest_wall() -> void:
	# the kit's wall is at -z: 0 on a north wall, 180 on a south one, 90 on a west one, -90 on an east one
	assert_eq(HSCellarArt.wall_yaw(-17.5, -37.6), 0.0, "a lump on the tunnel's north wall")
	assert_eq(HSCellarArt.wall_yaw(-13.0, -34.35), 180.0, "a lump on the tunnel's south wall")
	assert_eq(HSCellarArt.wall_yaw(-28.55, -28.8), 90.0, "a lamp on the chamber's west wall")
	assert_eq(HSCellarArt.wall_yaw(-22.45, -31.2), -90.0, "a lamp on the chamber's east wall")
	assert_eq(HSCellarArt.wall_yaw(200.0, 200.0), 0.0, "nowhere: as modelled")


func test_the_fill_lights_follow_the_tunnels_cells() -> void:
	var points := HSCellarArt.fill_points()
	assert_eq(HSRooms.room_at(-1, points[0].x, points[0].z), "MIN", "one in the workings")
	var along := 0.0
	for rect: Rect2 in HSRooms.room("TUN").rects:
		along += maxf(rect.size.x, rect.size.y)
	assert_gte(points.size() - 1, int(along / (HSCellarArt.FILL_EVERY * 1.5)), "the tunnel is lit along its whole run")
	for i in range(1, points.size()):
		assert_eq(HSRooms.room_at(-1, points[i].x, points[i].z), "TUN", "fill %d is in the tunnel" % i)
		assert_lt(points[i].y, HSCafeBack.B1 + HSMine.CRAWL_H, "fill %d is under the crawl's roof" % i)
