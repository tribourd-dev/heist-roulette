extends GutTest
## High Street's railings (#727) and plain stair flights (#751): the pieces are
## in the kit on the props' sheet, every railing's slab and every plain
## flight's ramp is redrawn from them, and not one collider moves, appears or
## goes (the navmesh bakes from the colliders). The shared builders in Level
## are untouched: another map keeps its boxes.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PIECES := ["rail_span", "rail_baluster", "rail_post", "stair_grand", "stair_service", "stair_runner", "stringer_grand", "stringer_service"]
const PLAIN := ["StaffStairB2", "StaffStairB1", "StaffStairG", "StaffStair1", "VaultStairG", "VaultStairB1", "DepositStair"]


func after_each() -> void:
	HSRailings.greybox_only = false


func _level(id: String, seed_value: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level(id)
	return h.level


## Every collider under the level: "path|shape|size|transform", sorted.
func _colliders(lvl: Level) -> Array[String]:
	var out: Array[String] = []
	for shape: CollisionShape3D in lvl.find_children("*", "CollisionShape3D", true, false):
		var size := str((shape.shape as BoxShape3D).size) if shape.shape is BoxShape3D else str(shape.shape)
		if not (shape.shape is BoxShape3D):
			size = shape.shape.get_class()
		out.append("%s|%s|%s" % [str(shape.get_parent().name).rstrip("0123456789@"), size, str(shape.global_transform.origin.snappedf(0.001))])
	out.sort()
	return out


func _meshes_of(body: Node) -> int:
	var n := 0
	for c in body.get_children():
		if c is MeshInstance3D:
			n += 1
	return n


func test_bays_and_balusters_are_evenly_spaced() -> void:
	var a := Vector3(2, 3.7, -4)
	var pts := HSRailings.bay_points(a, a + Vector3(22, 0, 0))
	assert_eq(pts.size(), 11, "22 m: ten bays of 2.2 m")
	assert_almost_eq(pts[0], a, Vector3.ONE * 0.001)
	assert_almost_eq(pts[10], a + Vector3(22, 0, 0), Vector3.ONE * 0.001)
	assert_eq(HSRailings.bay_points(a, a + Vector3(0, 0, 0.7)).size(), 2, "a shaft's side: one bay, a post at each end")
	for length in [0.7, 1.4, 2.2]:
		var between := HSRailings.baluster_points(a, a + Vector3(0, 0, length))
		var gap: float = length / (between.size() + 1)
		assert_between(gap, HSRailings.PITCH * 0.75, HSRailings.PITCH * 1.3, "%.1f m: a baluster every %.2f m" % [length, gap])
		for p in between:
			assert_between(p.z, a.z + 0.05, a.z + length - 0.05, "between the posts")
	assert_eq(HSRailings.baluster_points(a, a + Vector3(0.2, 0, 0)).size(), 0, "no room for one")


func test_which_flights_are_plain_and_their_finish() -> void:
	var plain: Array[String] = []
	for s: Dictionary in HSLinks.STAIRS:
		if HSRailings.plain(s):
			plain.append(s.id)
	plain.sort()
	var want := PLAIN.duplicate()
	want.sort()
	assert_eq(plain, want, "every flight but the grand stair and the fire escape")
	assert_eq(HSRailings.finish("DepositStair"), "grand", "the public stair: marble and a runner")
	assert_eq(HSRailings.finish("VaultStairG"), "grand")
	assert_eq(HSRailings.finish("StaffStairG"), "service", "a staff stair: steel treads")
	assert_eq(HSRailings.finish("StaffStairB1"), "service")


func test_the_pieces_are_in_the_kit_on_the_sheet() -> void:
	if not HSRailings.available():
		pass_test("no kit in this checkout (LFS): the boxes stand in")
		return
	for kind: String in PIECES:
		assert_true(HSArtProps.has(kind), "%s is in the kit" % kind)
		var tris := HSArtProps.triangles(kind)
		assert_gt(tris, 20, "%s is modelled (%d triangles)" % [kind, tris])
		assert_lte(tris, 1500, "%s: %d triangles, within the guide" % [kind, tris])
		assert_eq(HSArtProps._kit[kind].keys(), [HSArtProps.PAINT], "%s: one painted surface" % kind)
		var part: Dictionary = HSArtProps._kit[kind][HSArtProps.PAINT]
		assert_eq(part.v.size(), part.n.size(), "%s: a normal per corner" % kind)
		var off_sheet := 0
		for uv: Vector2 in part.uv:
			if uv.x < -0.001 or uv.x > 1.001 or uv.y < -0.001 or uv.y > 1.001:
				off_sheet += 1
		assert_eq(off_sheet, 0, "%s: UVs on the sheet" % kind)
	# the railing keeps Level._add_railing's footprint: EDGE_H to the handrail, 0.12 m across (a post is a little stouter, its ball above)
	for v: Vector3 in HSArtProps._kit["rail_span"][HSArtProps.PAINT].v:
		assert_true(absf(v.z) <= 0.0601 and v.y >= -0.001 and v.y <= Level.EDGE_H + 0.001 and absf(v.x) <= 0.5001, "the span inside the slab: %s" % v)
		if is_failing():
			break
	for v: Vector3 in HSArtProps._kit["rail_post"][HSArtProps.PAINT].v:
		assert_true(absf(v.z) <= 0.09 and absf(v.x) <= 0.09 and v.y >= -0.001 and v.y <= Level.EDGE_H + 0.09, "the post about the slab: %s" % v)
		if is_failing():
			break
	# a flight piece climbs the kit's run and rise from its origin, and never above the floor it reaches (plus a brass cap's thickness)
	for kind: String in ["stair_grand", "stair_service", "stair_runner", "stringer_grand", "stringer_service"]:
		var box := AABB(HSArtProps._kit[kind][HSArtProps.PAINT].v[0], Vector3.ZERO)
		for v: Vector3 in HSArtProps._kit[kind][HSArtProps.PAINT].v:
			box = box.expand(v)
		assert_almost_eq(box.position.z, -HSRailings.RUN, 0.01, "%s: to the top of the run" % kind)
		assert_between(box.end.y, HSRailings.RISE - 0.001, HSRailings.RISE + 0.03, "%s: to the floor above" % kind)
		assert_almost_eq(box.position.y, 0.0, 0.001, "%s: from the floor" % kind)


func test_railings_and_flights_are_redrawn_and_no_collider_changes() -> void:
	if not HSRailings.available():
		pass_test("no kit in this checkout")
		return
	for seed_value in [0, 1]:
		HSRailings.greybox_only = true
		var grey := _level("high_street", seed_value) as HighStreetLevel
		var before := _colliders(grey)
		var grey_runs := HSRailings.runs(grey)
		assert_gt(grey_runs.size(), 20, "layout %d: the shared builder's railings" % seed_value)
		for r: Array in grey_runs:
			assert_eq(_meshes_of(r[0]), 1, "greybox: a railing is its box")
		HSRailings.greybox_only = false
		var lvl := _level("high_street", seed_value) as HighStreetLevel
		assert_eq(_colliders(lvl), before, "layout %d: every collider as the greybox has it" % seed_value)
		var c: Dictionary = lvl.railings
		assert_eq(int(c.runs), grey_runs.size(), "layout %d: every railing found" % seed_value)
		assert_eq(int(c.flights), PLAIN.size(), "layout %d: nine plain flights" % seed_value)
		assert_gt(int(c.posts), 40, "layout %d: posts (%d)" % [seed_value, int(c.posts)])
		assert_gt(int(c.balusters), 300, "layout %d: balusters (%d)" % [seed_value, int(c.balusters)])
		assert_lt(int(c.hidden), int(c.runs) / 2, "layout %d: most runs show" % seed_value)
		for r: Array in HSRailings.runs(lvl):
			assert_eq(_meshes_of(r[0]), 0, "a railing's slab is not drawn")
			assert_true(r[0] is StaticBody3D and (r[0] as StaticBody3D).get_child_count() == 1, "its collider stays")
		for id: String in PLAIN:
			var ramp := lvl._nav.get_node_or_null(id) as StaticBody3D
			assert_not_null(ramp, "%s: the ramp" % id)
			assert_eq(_meshes_of(ramp), 0, "%s: the ramp's box is not drawn" % id)
		assert_eq(_meshes_of(lvl._nav.get_node("FireEscape")), 1, "the fire escape is not a plain flight: as it was")
		# the art: a few merged meshes, one material, no shadows, no bodies
		var art: Array[MeshInstance3D] = []
		for n in lvl.get_children():
			if n is MeshInstance3D and str(n.name).begins_with("RailingArt"):
				art.append(n)
		assert_eq(art.size(), int(c.meshes))
		assert_between(art.size(), PLAIN.size() + 1, 40, "layout %d: %d meshes" % [seed_value, art.size()])
		var box := AABB()
		for mi in art:
			assert_eq(mi.mesh.get_surface_count(), 1)
			assert_eq(mi.get_active_material(0), HSArtProps.material(HSArtProps.PAINT), "the props' painted sheet")
			assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			assert_eq(mi.get_child_count(), 0, "drawn only")
			box = mi.get_aabb() if box.size == Vector3.ZERO else box.merge(mi.get_aabb())
		assert_lt(int(c.triangles), 200000, "layout %d: %d triangles" % [seed_value, int(c.triangles)])
		# inside the plan: nothing strays (a mirrored layout mirrors the plan)
		var railed := Storey.y(-2)  # the vault level: the old mine under it (#830) has no railings
		assert_between(box.position.y, railed - 0.01, railed + 0.5, "from the lowest railed floor")
		assert_lt(box.end.y, Storey.y(HSRooms.HIGHEST) + Level.EDGE_H + 0.2, "to the roof's railing")
		assert_true(absf(box.position.x) <= 32.2 and absf(box.end.x) <= 32.2, "inside the plan across")
		gut.p("layout %d: %s" % [seed_value, c])


## The atrium's railing stops at the grand stair's own marble newels: no post of ours inside one.
func test_no_post_stands_in_the_grand_stairs_newels() -> void:
	if not HSRailings.available() or HSHall.scene(HSHall.STAIR) == null:
		pass_test("no kit in this checkout")
		return
	var lvl := _level("high_street", 0) as HighStreetLevel
	var newels := HSRailings._grand_newels(lvl)
	assert_eq(newels.size(), 2)
	for n in newels:
		assert_true(HSRailings._near_any(n + Vector3(0.1, 0, 0.1), newels))
		assert_almost_eq(n.y, Storey.y(1), 0.01, "at the mezzanine")
	assert_false(HSRailings._near_any(newels[0] + Vector3(0, 0, 1.2), PackedVector3Array([newels[0]])))


## The shared builders are untouched: another map's railings are still boxes.
func test_another_map_keeps_its_boxes() -> void:
	var lvl := _level("bank", 0)
	var found := 0
	for body in lvl._nav.get_children():
		if body is StaticBody3D and str(body.name).begins_with("Railing"):
			found += 1
			assert_eq(_meshes_of(body), 1, "the bank's railing is its box")
	assert_gt(found, 0, "the bank has railings")
	for n in lvl.get_children():
		assert_false(str(n.name).begins_with("RailingArt"), "no High Street art on the bank")
