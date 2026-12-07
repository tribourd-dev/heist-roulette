extends GutTest
## The old wine cellar and the forgotten coal workings in their art (#823's art
## pass, HSCellarArt): the kit has every kind the tables name, on its own three
## materials; the rooms take their own wall, floor and ceiling finishes; the art
## replaces box meshes only (every collider, body, light and script the greybox
## made is still there, on both layouts); and with the art off the greybox
## stands as before. The mine under the vault (#830, HSMineBreachArt): its fixed
## stand-ins fitted with their kinds inside their own boxes, the hole's pieces
## still shown and hidden with the hole, its lamps turned to their own storey's
## walls, its art on its own storeys.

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
		"mine_notice", "mine_track", "wine_rack", "barrel"]
	for table: Dictionary in [HSCellarArt.CELLAR_SWAPS]:
		for n: String in table:
			out.append(table[n][0])
	for f: Array in HSMineBreachArt.FITTED:
		out.append(f[1])
	out.append_array(["drill_target", "rope_ladder", "breach_rubble"])
	for e: Array in HSCellarArt.CELLAR_EXTRAS:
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
		assert_not_null(grey._nav.get_node_or_null("CoalTub").get_child(1), "greybox only: the tub keeps its box")
		grey.heist.free()
		HSCellarArt.greybox_only = false
		var lvl := _level(seed_value)
		assert_eq(_colliders(lvl), grey_colliders, "seed %d: every collider as the greybox's" % seed_value)
		assert_eq(lvl.find_children("MineLamp*", "OmniLight3D", true, false).size(), grey_lights, "seed %d: the lamps still burn" % seed_value)
		var counts: Dictionary = lvl.cellar_art
		assert_gt(int(counts.swapped), 20, "seed %d: the boxes are swapped" % seed_value)
		assert_gt(int(counts.placed), 60, "seed %d: the pieces are placed" % seed_value)
		# the cellar's and the chamber's areas, and the mineshaft's (#863: three lengths a storey), a mesh a material each
		assert_lte(int(counts.meshes), 30, "seed %d: at most a mesh per area and material" % seed_value)
		for n: String in ["CoalTub", "WineRackWest1", "MineRoofFall", "MineLining"]:
			var body := lvl._nav.get_node_or_null(n)
			assert_not_null(body, "seed %d: %s is still a body" % [seed_value, n])
			for c in body.get_children():
				assert_false(c is MeshInstance3D, "seed %d: %s has lost its box mesh" % [seed_value, n])
		for mi: MeshInstance3D in lvl.find_children("CellarArt*", "MeshInstance3D", false, false):
			var k := int(mi.get_meta("storey"))
			assert_true(k in [-1, -2, -3], "the art is on the cellar's storey or the mine's under it")
			var box := mi.get_aabb()
			var x0 := -box.end.x if lvl.mirrored else box.position.x
			var x1 := -box.position.x if lvl.mirrored else box.end.x
			# #863: the cellar's block and the whole mine's, from the pit bottom to the drift's east wall and down
			# to B3: the inclines' sides run through the storeys, so a mesh is held to the block, not to its storey
			var bound := Rect2(-32.3, -38.3, 35.6, 19.6)
			assert_gt(x0, bound.position.x, "seed %d storey %d: inside its rooms (west)" % [seed_value, k])
			assert_lt(x1, bound.end.x, "seed %d storey %d: inside its rooms (east)" % [seed_value, k])
			assert_gt(box.position.z, bound.position.y, "seed %d storey %d: inside its rooms (north)" % [seed_value, k])
			assert_lt(box.end.z, bound.end.y, "seed %d storey %d: inside its rooms (south)" % [seed_value, k])
			assert_gt(box.position.y, Storey.y(-3) - 0.3, "seed %d storey %d: over the mine's deepest floor (a tall prop's foot is let into it)" % [seed_value, k])
			assert_lt(box.end.y, Storey.y(-1) + Level.WALL_H + 0.25, "seed %d storey %d: under the street" % [seed_value, k])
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
	assert_eq(HSCellarArt.wall_yaw(-19.9, -34.45), 180.0, "a lump on the tunnel's south wall")
	assert_eq(HSCellarArt.wall_yaw(-6.0, -26.3, -3), 180.0, "a lamp on the chamber under the vault's south wall (#830)")
	assert_eq(HSCellarArt.wall_yaw(-14.7, -28.0, -3), 90.0, "a lamp on its west wall")
	assert_eq(HSCellarArt.wall_yaw(-9.0, -37.6, -2), 0.0, "a lamp on the incline's landing's north wall")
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
	var deep := 0
	for code: String in HSCellarArt.DEEP_ROOMS:
		deep += HSRooms.room(code).rects.size()
	for i in range(1, points.size() - deep):
		assert_eq(HSRooms.room_at(-1, points[i].x, points[i].z), "TUN", "fill %d is in the tunnel" % i)
		assert_lt(points[i].y, HSCafeBack.B1 + HSMine.CRAWL_H, "fill %d is under the crawl's roof" % i)
	# then one in every cell of the mine under the vault (#830), on its own storey
	var deep_rooms: Array[String] = []
	for i in range(points.size() - deep, points.size()):
		var k := HSCellarArt.storey_of(points[i].y)
		var code := HSRooms.room_at(k, points[i].x, points[i].z)
		assert_true(code in HSCellarArt.DEEP_ROOMS, "fill %d is in the mine under the vault (%s, storey %d)" % [i, code, k])
		deep_rooms.append(code)
	for code: String in HSCellarArt.DEEP_ROOMS:
		assert_true(code in deep_rooms, "%s is lit" % code)


func test_the_mine_under_the_vault_wears_its_kinds() -> void:
	if not _has_kit():
		pending("no cellar kit in this checkout (LFS)")
		return
	for seed_value: int in [0, 1]:
		var lvl := _level(seed_value)
		# the fixed stand-ins keep their bodies, lose their boxes
		for n: String in ["CratePlatform", "BankPier", "BankFooting", "CoalHeapChamber"]:
			var body := lvl._nav.get_node_or_null(n)
			assert_not_null(body, "seed %d: %s is still a body" % [seed_value, n])
			for c in body.get_children():
				assert_false(c is MeshInstance3D, "seed %d: %s has lost its box mesh" % [seed_value, n])
		assert_eq(HSCellarArt._named(lvl, "ChamberRail").size(), 0, "seed %d: the chamber's rail is the kit's track" % seed_value)
		assert_eq(HSCellarArt._named(lvl, "CoalTrail").size(), 0, "seed %d: the trails are the kit's" % seed_value)
		# the hole's pieces still show with the hole, and only then
		var plug: HSVaultFloor = lvl.vault_floor
		var kit_shown := 0
		for n in plug.shown_open:
			assert_true(is_instance_valid(n), "seed %d: every shown piece is still there" % seed_value)
			assert_false(n.visible, "seed %d: %s hidden while the floor holds" % [seed_value, n.name])
			if (n as MeshInstance3D).mesh is ArrayMesh:
				kit_shown += 1
		assert_eq(kit_shown, 5, "seed %d: the rope ladder, both rubbles, the hole's shaft and its rim are the kit's" % seed_value)
		var mark := plug.get_node("Mesh/DrillTarget") as MeshInstance3D
		assert_true(mark != null and mark.mesh is ArrayMesh, "seed %d: the drill's mark is the kit's, under the plug" % seed_value)
		plug.open = true
		plug._process(0.016)
		for n in plug.shown_open:
			assert_true(n.visible, "seed %d: %s shown once it's through" % [seed_value, n.name])
		lvl.heist.free()


func test_the_fitted_kinds_stay_in_their_boxes() -> void:
	if not _has_kit():
		pending("no cellar kit in this checkout (LFS)")
		return
	# Every fixed stand-in's kind, fitted as HSMineBreachArt fits it, fills its own box and no more: the
	# box is what the clipping check (test_high_street_mine_breach.gd) holds to the walls and the rest.
	for p: Array in HSMineBreach.pieces():
		var kind := HSMineBreachArt._kind_of(str(p[0]))
		if kind == "" or kind == "mine_track":
			continue
		var size: Vector3 = p[2]
		var b := HSMineBreachArt.bounds(kind)
		assert_true(b.has_volume() or b.size.y < 0.01, "%s: the kit has %s" % [p[0], kind])
		var yaw := 90.0 if size.x > size.z and kind in ["coal_trail"] else 0.0
		var want := Vector3(size.z, size.y, size.x) if yaw > 45.0 else size
		var s := Vector3(want.x / b.size.x, want.y / b.size.y if size.y >= 0.05 else 1.0, want.z / b.size.z)
		var drawn := Vector3(b.size.x * s.x, b.size.y * s.y, b.size.z * s.z)
		assert_almost_eq(drawn.x, want.x, 0.01, "%s: as wide as its box" % p[0])
		assert_almost_eq(drawn.z, want.z, 0.01, "%s: as deep as its box" % p[0])
		if size.y >= 0.05:
			assert_almost_eq(drawn.y, want.y, 0.01, "%s: as tall as its box" % p[0])


func test_every_lamp_hangs_in_the_mine_and_burns() -> void:
	# #863: the lanterns hang from the sets and the props (HSMineshaft.LAMPS, the hook each hangs from), each
	# in one of the mine's rooms, each with its light.
	var lvl := _level(0)
	for l: Array in HSMineshaft.LAMPS:
		var at: Vector3 = l[1]
		var found := ""
		for code: String in ["MIN", "TUN", "HED", "INC", "DRF", "UVL"]:
			for rect: Rect2 in HSRooms.room(code).rects:
				if rect.has_point(Vector2(at.x, at.z)) and at.y > Storey.y(int(HSRooms.room(code).k)) and at.y < Storey.y(int(HSRooms.room(code).k)) + 2.0 * Storey.HEIGHT:
					found = code
		assert_ne(found, "", "%s hangs in the mine" % l[0])
		var light := lvl.get_node_or_null(str(l[0])) as OmniLight3D
		assert_not_null(light, "%s burns" % l[0])
		if light != null:
			assert_almost_eq(lvl._m(light.position).y, at.y - 0.3, 0.01, "%s: its light is its lantern's glass" % l[0])
	assert_eq(lvl.find_children("MineShaftLight*", "OmniLight3D", true, false).size(), 1, "one cold light: the daylight down the old winding shaft")
	lvl.heist.free()
