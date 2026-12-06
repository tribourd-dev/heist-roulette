extends GutTest
## High Street's street and yard props at the art bar (#798, #801, #805 to #809):
## the kit's kinds stay inside the boxes their stand-ins filled, on one material;
## HSYardArt lays the fence, the fire escape and the flagpole as three merged
## meshes without touching a collider, and the gate, the vans and the cart keep
## their boxes under a swapped mesh. Without the kit the greybox stays.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## kind -> the box it stays in: [min, max] (as the builder's BOXES).
const BOXES := {
	"yard_fence": [Vector3(-1.06, 0.0, -0.06), Vector3(1.0, 2.4, 0.06)],
	"yard_fence_post": [Vector3(-0.06, 0.0, -0.06), Vector3(0.06, 2.4, 0.06)],
	"yard_gate": [Vector3(-2.0, 0.0, -0.075), Vector3(2.0, 2.4, 0.075)],
	"fire_escape": [Vector3(-0.86, 0.0, -0.02), Vector3(0.76, 8.4, 14.02)],
	"flagpole": [Vector3(-0.3, 0.0, -0.3), Vector3(2.1, 9.0, 0.3)],
	"news_van": [Vector3(-2.5, 0.0, -1.1), Vector3(2.5, 2.6, 1.1)],
	"courier_van": [Vector3(-1.5, 0.0, -0.9), Vector3(1.5, 2.1, 0.9)],
	"cash_cart": [Vector3(-0.65, 0.0, -0.4), Vector3(0.65, 0.98, 0.4)],  # its push bar rises over the 0.6 m collider
}
## The art bar's guide for one prop (triangles).
const GUIDE := 1700


func after_each() -> void:
	HSYardArt.greybox_only = false


func _level(seed_value: int) -> HighStreetLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("high_street")
	return h.level


func _has_kit() -> bool:
	return HSArtProps.available() and HSArtProps.has(HSYardArt.FENCE)


func _yard_meshes(lvl: Level) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for c in lvl.get_children():
		if c is MeshInstance3D and str(c.name).begins_with("YardArt"):
			out.append(c)
	return out


## Whether a body's own mesh (Level._add_scripted_obstacle's "Mesh") is the kit's, not its box.
func _art(body: Node) -> bool:
	var mi := body.get_node_or_null("Mesh") as MeshInstance3D
	return mi != null and mi.mesh is ArrayMesh


func _collider(body: Node) -> Vector3:
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3.ZERO


func test_the_kit_holds_the_kinds_inside_their_boxes() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS): the greybox stays")
		return
	for kind: String in BOXES:
		assert_true(HSArtProps.has(kind), "%s is in the kit" % kind)
		assert_eq(HSArtProps._kit[kind].keys(), [HSArtProps.PAINT], "%s: one material, the props' sheet" % kind)
		var tris := HSArtProps.triangles(kind)
		assert_gt(tris, 40, "%s is modelled (%d triangles)" % [kind, tris])
		assert_lte(tris, GUIDE, "%s: %d triangles, within the guide" % [kind, tris])
		var part: Dictionary = HSArtProps._kit[kind][HSArtProps.PAINT]
		assert_eq(part.v.size(), part.n.size(), "%s: a normal per corner" % kind)
		assert_eq(part.v.size(), part.uv.size(), "%s: a UV per corner" % kind)
		var lo: Vector3 = BOXES[kind][0] - Vector3.ONE * 0.005
		var hi: Vector3 = BOXES[kind][1] + Vector3.ONE * 0.005
		var outside := 0
		for v: Vector3 in part.v:
			if v.x < lo.x or v.y < lo.y or v.z < lo.z or v.x > hi.x or v.y > hi.y or v.z > hi.z:
				outside += 1
		for uv: Vector2 in part.uv:
			if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
				outside += 1
		assert_eq(outside, 0, "%s stays inside its box, its UVs on the sheet" % kind)
	# the cart's deck is its collider's top: the bags lie on it
	var deck := -INF
	for v: Vector3 in HSArtProps._kit[HSYardArt.CART][HSArtProps.PAINT].v:
		if v.x > -0.55:  # not the push bar, at the -x end
			deck = maxf(deck, v.y)
	assert_almost_eq(deck, NightDelivery.CART_SIZE.y, 0.002, "the cart's deck is the box's top")
	assert_eq(Vector3(BOXES.courier_van[1] - BOXES.courier_van[0]), NightDelivery.VAN_SIZE, "the courier van fills its collider")
	assert_eq(Vector3(BOXES.news_van[1] - BOXES.news_van[0]), HSNewsVan.SIZE, "the news van fills its collider")


func test_fence_runs_are_whole_bays() -> void:
	var total := 0
	for f: Array in HSOutdoors.FENCES:
		var n := HSYardArt.bays(f[0], f[1])
		assert_almost_eq((f[1] as Vector2).distance_to(f[0]), n * HSYardArt.BAY, 0.001, "a run of whole bays")
		total += n
	assert_eq(total, 14, "the yard's and the alley's bays")
	assert_true(HSYardArt.fits_escape(HSYardArt.escape_row()), "the fire escape is the flight the kit is modelled to")
	assert_false(HSYardArt.fits_escape({}), "no flight, no art")


func test_the_yard_is_laid_without_touching_a_collider() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	HSYardArt.greybox_only = true
	var grey := _level(0)
	var grey_ramp := grey._nav.get_node("FireEscape") as StaticBody3D
	var grey_gate := grey.find_child("YardGate", true, false) as Node3D
	assert_eq(_yard_meshes(grey).size(), 0, "without the art: nothing laid")
	assert_not_null(grey.find_child("flagpole", true, false), "without the art: the street's own flagpole stands")
	assert_false(_art(grey_gate), "without the art: the gate's box")
	HSYardArt.greybox_only = false
	for seed_value in [0, 1]:
		var lvl := _level(seed_value)
		var counts: Dictionary = HSYardArt.last_counts
		assert_eq(counts.bays, 14, "seed %d: the fence's bays" % seed_value)
		assert_eq(counts.posts, HSOutdoors.FENCES.size(), "a closing post a run")
		assert_eq(counts.escape, 1, "the fire escape")
		assert_eq(counts.flagpole, 1, "the flagpole")
		var meshes := _yard_meshes(lvl)
		assert_eq(meshes.size(), 3, "seed %d: three meshes: the yard, the escape, the street" % seed_value)
		var want := 14 * HSArtProps.triangles(HSYardArt.FENCE) + HSOutdoors.FENCES.size() * HSArtProps.triangles(HSYardArt.POST) \
			+ HSArtProps.triangles(HSYardArt.ESCAPE) + HSArtProps.triangles(HSYardArt.FLAGPOLE)
		assert_eq(counts.triangles, want, "every piece drawn once")
		for mi in meshes:
			assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow of its own")
			assert_eq(mi.mesh.get_surface_count(), 1, "one material")
			assert_eq(mi.get_child_count(), 0, "no collider of its own")
		assert_null(lvl.find_child("flagpole", true, false), "the street's stand-in pole is not built twice")
		# the fence's slabs and the flight's ramp: colliders as they were, the box only casting its shadow
		var fences := 0
		for c in lvl._nav.get_children():
			if c is StaticBody3D and str(c.name).begins_with("Fence"):
				fences += 1
				assert_almost_eq(_collider(c).y, HSOutdoors.FENCE_H, 0.001, "a fence keeps its collider")
				for m in c.get_children():
					if m is MeshInstance3D:
						assert_eq((m as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "its slab only casts the shadow")
		assert_eq(fences, HSOutdoors.FENCES.size(), "every fence run is a body")
		var ramp := lvl._nav.get_node("FireEscape") as StaticBody3D
		assert_eq(_collider(ramp), _collider(grey_ramp), "the flight's ramp is the collider it was")
		if seed_value == 0:
			assert_eq(ramp.transform, grey_ramp.transform, "and stands where it did")
		# the escape's art lies over its ramp, on the building's side of the yard
		var low: Vector3 = lvl._m(HSYardArt.escape_row().low)
		var found := false
		for mi in meshes:
			var box := mi.mesh.get_aabb()
			if box.size.y > 7.0 and box.size.z > 13.0:
				found = true
				assert_almost_eq(box.get_center().x, low.x, 0.2, "seed %d: the escape over its flight" % seed_value)
				assert_almost_eq(box.position.z, low.z, 0.05, "from its foot")
		assert_true(found, "the escape's mesh")
		# the gate and the news van: the same bodies, a swapped mesh
		var gate := lvl.find_child("YardGate", true, false) as Node3D
		assert_eq(_collider(gate), _collider(grey_gate), "the gate's collider is the one it had")
		assert_true(_art(gate), "the gate's box is the shutter")
		assert_eq(_collider(lvl.news_van), HSNewsVan.SIZE, "the news van's collider is the one it had")
		assert_true(_art(lvl.news_van), "the news van's box is the van")
		assert_false(lvl.news_van.visible, "and it is still away until it is called")


func test_a_box_is_dressed_about_its_foot() -> void:
	if not _has_kit():
		pass_test("no kit in this checkout (LFS)")
		return
	for kind: String in [HSYardArt.COURIER_VAN, HSYardArt.CART]:
		var size: Vector3 = NightDelivery.VAN_SIZE if kind == HSYardArt.COURIER_VAN else NightDelivery.CART_SIZE
		var body := StaticBody3D.new()
		add_child_autofree(body)
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		mi.mesh = box
		body.add_child(mi)
		assert_not_null(HSArtProps.dress(body, kind, Basis.IDENTITY, false), "%s is dressed" % kind)
		var got := mi.mesh.get_aabb()
		assert_almost_eq(got.position.y, -size.y / 2.0, 0.01, "%s stands on its box's foot" % kind)
		assert_lte(got.size.x, size.x + 0.01, "%s: as long as its collider" % kind)
		assert_lte(got.size.z, size.z + 0.01, "%s: as wide as its collider" % kind)
