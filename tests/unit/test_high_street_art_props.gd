extends GutTest
## High Street's painted public-room props (#707 to #713, #717): the eight kinds
## come from their own kit with normals and UVs, stay inside the footprints the
## dressing plans and collides, share one painted material (plus the vending
## machine's lit front), and take the place of the dressing kit's boxes without
## moving a collider.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const KINDS := ["lounge_set", "plant_tall", "cafe_set", "leather_chair", "display_plinth", "bust", "vending", "umbrella_stand"]
## The art bar's guide for one prop; the lounge set is two sofas and a table.
const GUIDE := {"lounge_set": 2200}
const GUIDE_DEFAULT := 1500


func _level(seed_value: int) -> HighStreetLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("high_street")
	return h.level


func _art_meshes(lvl: Level) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for c in lvl.get_children():
		if c is MeshInstance3D and str(c.name).begins_with("DressingArt"):
			out.append(c)
	return out


func test_the_kit_holds_the_eight_kinds_inside_their_footprints() -> void:
	if not HSArtProps.available():
		pass_test("no kit in this checkout (LFS): the dressing kit's boxes stand in")
		return
	for kind: String in KINDS:
		assert_true(HSArtProps.has(kind), "%s is in the kit" % kind)
		if not HSArtProps.has(kind):
			continue
		var s := HSDressing._size(kind)
		var tris := HSArtProps.triangles(kind)
		assert_gt(tris, 100, "%s is modelled (%d triangles)" % [kind, tris])
		assert_lte(tris, int(GUIDE.get(kind, GUIDE_DEFAULT)), "%s: %d triangles, within the guide" % [kind, tris])
		var lowest := 1.0
		for key: String in HSArtProps._kit[kind]:
			assert_true(key in [HSArtProps.PAINT, HSArtProps.GLOW], "%s: key %s" % [kind, key])
			var part: Dictionary = HSArtProps._kit[kind][key]
			assert_eq(part.v.size(), part.n.size(), "%s: a normal per corner" % kind)
			assert_eq(part.v.size(), part.uv.size(), "%s: a UV per corner" % kind)
			var outside := 0
			for v: Vector3 in part.v:
				lowest = minf(lowest, v.y)
				if absf(v.x) > s.x / 2.0 + 0.005 or absf(v.z) > s.z / 2.0 + 0.005 or v.y < -0.005 or v.y > s.y + 0.005:
					outside += 1
			assert_eq(outside, 0, "%s/%s: every corner inside %s" % [kind, key, s])
			var off_sheet := 0
			for uv: Vector2 in part.uv:
				if uv.x < -0.001 or uv.x > 1.001 or uv.y < -0.001 or uv.y > 1.001:
					off_sheet += 1
			assert_eq(off_sheet, 0, "%s/%s: UVs on the sheet" % [kind, key])
		assert_lt(lowest, 0.02, "%s stands on the floor (origin at its foot)" % kind)
	assert_true(HSArtProps._kit["vending"].has(HSArtProps.GLOW), "the vending machine has a lit front")


func test_one_painted_material_and_a_lit_panel() -> void:
	if not HSArtProps.available():
		pass_test("no kit in this checkout")
		return
	var paint := HSArtProps.material(HSArtProps.PAINT)
	assert_same(paint, HSArtProps.material(HSArtProps.PAINT), "one material for every painted prop")
	assert_not_null(paint.albedo_texture, "painted from the swatch sheet")
	assert_false(paint.emission_enabled, "paint does not glow")
	assert_lt(paint.albedo_color.v, 1.0, "held under white, so nothing bleaches")
	assert_gt(paint.albedo_color.v, float(HSWalls.VALUE["hs_wall_public"]), "a notch above the public walls")
	var glow := HSArtProps.material(HSArtProps.GLOW)
	assert_true(glow.emission_enabled, "the vending machine's front is lit")
	assert_not_null(glow.emission_texture, "by its own picture")
	assert_gt(glow.emission_energy_multiplier, 0.8, "bright enough to read as lit")
	assert_lt(glow.albedo_color.v, 0.6, "its picture is light, not a lit-up surface (no bleaching)")


## The placements and colliders are HSDressing's, unchanged; the kinds are drawn from this kit,
## one mesh per room (and one per lit panel), each placement once.
func test_the_dressing_draws_them_without_moving_anything() -> void:
	if not HSArtProps.available():
		pass_test("no kit in this checkout")
		return
	for seed_value in [0, 1]:
		var lvl := _level(seed_value)
		var rooms := {}
		var vending_rooms := {}
		var placed := 0
		var want_tris := 0
		for p: Dictionary in lvl.dressing.placed:
			if p.kind in KINDS:
				placed += 1
				want_tris += HSArtProps.triangles(p.kind)
				rooms["%d:%s" % [p.k, p.room]] = true
				if p.kind == "vending":
					vending_rooms["%d:%s" % [p.k, p.room]] = true
		assert_gt(placed, 10, "the kinds are placed (seed %d): %d" % [seed_value, placed])
		var got_tris := 0
		var meshes := _art_meshes(lvl)
		for mi in meshes:
			assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow, as the rest of the dressing")
			assert_true(mi.has_meta("storey"), "tagged with its storey")
			assert_eq(mi.get_child_count(), 0, "no collider of its own")
			got_tris += (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		assert_eq(meshes.size(), rooms.size() + vending_rooms.size(),
			"one mesh per room, one more per room with a vending machine (seed %d)" % seed_value)
		assert_eq(got_tris, want_tris, "every placement drawn once (seed %d)" % seed_value)
		assert_true(HSArtProps._pending.is_empty(), "nothing left over")


func test_a_mirrored_layout_mirrors_the_pieces() -> void:
	if not HSArtProps.available():
		pass_test("no kit in this checkout")
		return
	var bounds: Array[AABB] = []
	for seed_value in [0, 1]:
		var box := AABB()
		var first := true
		for mi in _art_meshes(_level(seed_value)):
			var a: AABB = mi.mesh.get_aabb()
			box = a if first else box.merge(a)
			first = false
		bounds.append(box)
	assert_almost_eq(bounds[0].position.x, -bounds[1].end.x, 0.01, "the same props, mirrored in x")
	assert_almost_eq(bounds[0].end.x, -bounds[1].position.x, 0.01)
	assert_almost_eq(bounds[0].position.z, bounds[1].position.z, 0.01)
	assert_almost_eq(bounds[0].size.y, bounds[1].size.y, 0.01)
