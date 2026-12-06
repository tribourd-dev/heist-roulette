extends GutTest
## The café's kitchen, walk-in freezer and bin yard at the art bar (#823's art
## pass): the kit's kinds are whole and stand inside the footprints of the boxes
## they replace; HSCafeBackArt lays a few merged meshes a room without touching
## a collider, and the hatch's leaf and the boxes of peas keep their bodies
## under a swapped mesh. Without the kit the greybox stays.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## The art bar's guide for one prop (triangles), and for the few that are a whole run of things.
const GUIDE := 1700
const BIG := {"prep_island": 2400, "dry_store_shelving": 2600}
const KEYS := [HSCafeBackArt.CAFE, HSArtProps.LAMP, HSCafeBackArt.CLEAR]
const ROOMS := ["CAK", "FRZ", "BIN"]


func after_each() -> void:
	HSCafeBackArt.greybox_only = false


func _level(seed_value: int) -> HighStreetLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("high_street")
	return h.level


func _has_kit() -> bool:
	return HSCafeBackArt.has(HSCafeBackArt.PANEL)


func _kinds() -> Array:
	var out: Array = [HSCafeBackArt.HATCH, HSCafeBackArt.PANEL, "freezer_box"]
	for piece: String in HSCafeBackArt.ART:
		if HSCafeBackArt.ART[piece] != "":
			out.append(HSCafeBackArt.ART[piece])
	for e: Array in HSCafeBackArt.EXTRAS:
		out.append(e[0])
	return out


func _art_meshes(lvl: Level) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for c in lvl.get_children():
		if c is MeshInstance3D and str(c.name).begins_with("CafeBackArt"):
			out.append(c)
	return out


func _collider(body: Node) -> Vector3:
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3.ZERO


## The solid pieces' bodies: name -> [transform, collider size].
func _bodies(lvl: Level) -> Dictionary:
	var out := {}
	for group: Array in HSCafeBackArt._groups():
		for p: Array in group[0]:
			if p[4]:
				var body := lvl._nav.get_node_or_null(String(p[0])) as Node3D
				out[p[0]] = [] if body == null else [body.transform, _collider(body)]
	return out


func test_every_piece_has_a_kind_and_a_room() -> void:
	for group: Array in HSCafeBackArt._groups():
		assert_true(group[1] in ROOMS, "a room of the café's back")
		for p: Array in group[0]:
			if String(p[0]) != HSCafeBackArt.FENCE_BOX:
				assert_true(HSCafeBackArt.ART.has(p[0]), "%s is drawn by a kind (or is part of one)" % p[0])
	for piece: String in HSCafeBackArt.ART:
		assert_false(HSCafeBackArt.piece_row(piece).is_empty(), "%s is still a piece of the greybox" % piece)
	for e: Array in HSCafeBackArt.EXTRAS:
		assert_true(e[1] in ROOMS, "%s: in a room of the café's back" % e[0])
		var inside := false
		for r: Rect2 in HSRooms.room(e[1]).rects:
			inside = inside or r.grow(0.2).has_point(e[2])
		assert_true(inside, "%s stands in %s" % [e[0], e[1]])


func test_the_freezer_is_lined_all_round_but_its_doorway() -> void:
	var runs := HSCafeBackArt.panel_runs()
	assert_eq(runs.size(), 5, "four walls, the south one either side of the door")
	var r: Rect2 = HSRooms.room("FRZ").rects[0]
	var length := 0.0
	var panels := 0
	for run: Array in runs:
		var d := (run[0] as Vector2).distance_to(run[1])
		length += d
		var n := HSCafeBackArt.panels_in(run)
		panels += n
		assert_between(d / n, 0.2, 1.3, "a panel is a metre or less (%.2f m)" % (d / n))
	var inside := 2.0 * (r.size.x + r.size.y - 2.0 * Level.WALL_T)
	assert_almost_eq(length, inside - HSCafeBackArt.FREEZER_DOOR.y, 0.001, "the whole inside face but the doorway")
	assert_gt(panels, 8, "panels all round")


func test_the_kit_holds_the_kinds() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS): the greybox stays")
		return
	var total := 0
	for kind: String in _kinds():
		assert_true(HSArtProps.has(kind), "%s is in the kit" % kind)
		var tris := HSArtProps.triangles(kind)
		total += tris
		assert_gt(tris, 20, "%s is modelled (%d triangles)" % [kind, tris])
		assert_lte(tris, int(BIG.get(kind, GUIDE)), "%s: %d triangles, within the guide" % [kind, tris])
		var bad := 0
		for key: String in HSArtProps._kit[kind]:
			assert_true(key in KEYS, "%s: %s is one of the kit's materials" % [kind, key])
			var part: Dictionary = HSArtProps._kit[kind][key]
			assert_eq(part.v.size(), part.n.size(), "%s: a normal per corner" % kind)
			assert_eq(part.v.size(), part.uv.size(), "%s: a UV per corner" % kind)
			for uv: Vector2 in part.uv:
				if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
					bad += 1
			for v: Vector3 in part.v:
				if v.y < -0.005:
					bad += 1
		assert_eq(bad, 0, "%s: on the sheet, on the floor" % kind)
	assert_lt(total, 32000, "the whole kit (%d triangles)" % total)
	HSCafeBackArt.materials()
	for key in [HSCafeBackArt.CAFE, HSCafeBackArt.CLEAR]:
		assert_not_null(HSArtProps.material(key), "the %s material" % key)
	assert_eq((HSArtProps.material(HSCafeBackArt.CLEAR) as StandardMaterial3D).transparency, BaseMaterial3D.TRANSPARENCY_ALPHA, "the strip curtain is see-through")


func test_solid_kinds_stand_inside_their_boxes_footprints() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	var rows := {}
	for piece: String in HSCafeBackArt.ART:
		var row := HSCafeBackArt.piece_row(piece)
		if HSCafeBackArt.ART[piece] != "" and row[4]:
			rows[HSCafeBackArt.ART[piece]] = Vector2(row[2].x, row[2].z)
	rows["freezer_box"] = Vector2(HSCafeCrate.CRATES.freezer_box.size.x, HSCafeCrate.CRATES.freezer_box.size.z)
	assert_gt(rows.size(), 15, "the solid pieces")
	for kind: String in rows:
		var half: Vector2 = rows[kind] / 2.0 + Vector2.ONE * 0.005
		var outside := 0
		for key: String in HSArtProps._kit[kind]:
			for v: Vector3 in HSArtProps._kit[kind][key].v:
				if absf(v.x) > half.x or absf(v.z) > half.y:
					outside += 1
		assert_eq(outside, 0, "%s stays over its collider's footprint (%s)" % [kind, rows[kind]])
	# the hatch's leaf is the leaf's own square, its top the collider's
	var hatch_top := 0.0
	for v: Vector3 in HSArtProps._kit[HSCafeBackArt.HATCH][HSCafeBackArt.CAFE].v:
		hatch_top = maxf(hatch_top, v.y)
	assert_lt(hatch_top, 0.15, "the leaf lies flat: boxes stand on it")


func test_the_rooms_are_dressed_without_touching_a_collider() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	HSCafeBackArt.greybox_only = true
	var grey := _level(0)
	var grey_bodies := _bodies(grey)
	assert_eq(_art_meshes(grey).size(), 0, "without the art: nothing laid")
	assert_true(grey.get_node("ExtractorHood") is MeshInstance3D, "without the art: the hood's box")
	assert_false((grey.cafe_back.hatch as Node).get_node("Mesh").mesh is ArrayMesh, "without the art: the hatch's slab")
	var grey_light := (grey.find_child("KitchenLight", true, false) as OmniLight3D).light_color
	HSCafeBackArt.greybox_only = false
	for seed_value in [0, 1]:
		var lvl := _level(seed_value)
		var counts: Dictionary = HSCafeBackArt.last_counts
		var pieces := 0
		for piece: String in HSCafeBackArt.ART:
			if HSCafeBackArt.ART[piece] != "":
				pieces += 1
		assert_eq(counts.pieces, pieces, "seed %d: every piece drawn" % seed_value)
		assert_eq(counts.extras, HSCafeBackArt.EXTRAS.size(), "and every extra")
		assert_gt(counts.panels, 8, "the freezer is lined")
		assert_true(counts.hatch, "the hatch wears its leaf")
		var meshes := _art_meshes(lvl)
		assert_between(meshes.size(), 3, 7, "a mesh a room and material (%d)" % meshes.size())
		assert_eq(counts.meshes, meshes.size(), "as counted")
		for mi in meshes:
			assert_eq(mi.mesh.get_surface_count(), 1, "one material")
			assert_eq(mi.get_child_count(), 0, "no collider of its own")
			assert_true(mi.get_meta("no_batch", false), "its own draw: textured, never batched into the level's boxes")
		# the bodies are the greybox's, without their boxes
		var bodies := _bodies(lvl)
		assert_eq(bodies.size(), grey_bodies.size(), "every solid piece")
		for piece: String in bodies:
			assert_false((bodies[piece] as Array).is_empty(), "%s keeps its body" % piece)
			assert_eq(bodies[piece][1], grey_bodies[piece][1], "%s keeps its collider" % piece)
			if seed_value == 0:
				assert_eq(bodies[piece][0], grey_bodies[piece][0], "%s stands where it did" % piece)
			if HSCafeBackArt.ART.has(piece):
				assert_null(ObstacleDress.box_mesh_of(lvl._nav.get_node(piece)), "%s: its box is not drawn too" % piece)
		for piece: String in HSCafeBackArt.ART:
			if not HSCafeBackArt.piece_row(piece)[4]:
				assert_null(lvl.get_node_or_null(piece), "%s: the visual box is gone" % piece)
		var shadows := lvl.get_node_or_null("CafeBackShadows") as MeshInstance3D
		assert_not_null(shadows, "the yard's boxes still throw their shadows")
		assert_eq(shadows.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "and only that")
		# what moves keeps its body under a swapped mesh
		var hatch := lvl.cafe_back.hatch as Node3D
		assert_true(hatch.get_node("Mesh").mesh is ArrayMesh, "the hatch's leaf is the kit's")
		assert_eq(_collider(hatch), _collider(grey.cafe_back.hatch), "on the collider it had")
		var boxes := 0
		for c: HSCafeCrate in lvl.cafe_back.crates:
			if c.furniture == "freezer_box":
				boxes += 1
				assert_true((c.get_node("Mesh") as MeshInstance3D).mesh is ArrayMesh, "a box of peas is the kit's carton")
		assert_eq(boxes, HSCafeBack.HATCH_BOXES.size(), "every box on the hatch")
		var light := lvl.find_child("KitchenLight", true, false) as OmniLight3D
		assert_eq(light.light_color, HSCafeBackArt.KITCHEN_GLOW, "the kitchen's light is warm")
		assert_ne(light.light_color, grey_light, "warmer than the greybox's")
		assert_eq(light.light_energy, 1.0, "and no brighter")
