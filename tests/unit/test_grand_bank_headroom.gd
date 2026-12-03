extends GutTest
## Grand Bank performance headroom before stage 4: the sun's casters merged into
## shadow-only meshes (GBShadows) and the shell's colliders without a node each
## (GBColliderFold). Neither may change what is drawn, what collides or the
## navmesh.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _build(layout_seed: int) -> GrandBankLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("grand_bank")
	return h.level as GrandBankLevel


func _box_mesh(at: Vector3, size: Vector3, mat: Material, shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = shadow
	mi.set_meta("shadow_merge", true)  # built to stay: may join the proxies
	return mi


# --- GBShadows ----------------------------------------------------------------------------

func test_casters_hand_their_shadow_to_a_proxy_with_the_same_triangles() -> void:
	var lvl := Node3D.new()
	add_child_autofree(lvl)
	var stone := StandardMaterial3D.new()
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var two_sided := StandardMaterial3D.new()
	two_sided.cull_mode = BaseMaterial3D.CULL_DISABLED
	var a := _box_mesh(Vector3(1, 1, 1), Vector3(2, 2, 2), stone)
	var b := _box_mesh(Vector3(3, 1, 2), Vector3(1, 4, 1), stone)
	var mirrored := _box_mesh(Vector3(2, 1, 4), Vector3(1, 1, 1), stone)
	mirrored.scale = Vector3(-1, 1, 1)
	var see_through := _box_mesh(Vector3(5, 1, 1), Vector3(1, 1, 1), glass)
	var indoor := _box_mesh(Vector3(6, 1, 1), Vector3(1, 1, 1), stone, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var sheet := _box_mesh(Vector3(7, 1, 1), Vector3(1, 1, 0.1), two_sided)
	var set_piece := _box_mesh(Vector3(8, 1, 1), Vector3(1, 1, 1), stone)
	set_piece.remove_meta("shadow_merge")  # a plain mesh that may hide or move later
	var far_only := _box_mesh(Vector3(9, 1, 1), Vector3(1, 1, 1), stone)
	far_only.visibility_range_begin = 10.0
	for m in [a, b, mirrored, see_through, indoor, sheet, set_piece, far_only]:
		lvl.add_child(m)
	var r := GBShadows.build(lvl)
	assert_eq(r.merged, 4, "the opaque casters (the glass and the shadowless box stay as they are)")
	assert_eq(r.proxies, 2, "one per cull mode in the same cell")
	for m: MeshInstance3D in [a, b, mirrored, sheet]:
		assert_eq(m.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s no longer casts its own" % m.name)
	assert_eq(see_through.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "the glass keeps its own shadow")
	assert_eq(set_piece.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "a mesh that didn't opt in keeps its own")
	assert_eq(far_only.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "so does one with a visibility range")
	var tris := 0
	var verts := PackedVector3Array()
	for p: MeshInstance3D in lvl.find_children("SunShadow*", "MeshInstance3D", false, false):
		assert_eq(p.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		assert_true(p.has_meta("gb_vis"), "district culling leaves it alone")
		var arrays := p.mesh.surface_get_arrays(0)
		tris += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		verts.append_array(arrays[Mesh.ARRAY_VERTEX])
		assert_eq((arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).size(), (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(),
			"normals kept (the shadow's normal bias uses them)")
	assert_eq(tris, 4 * 12, "every triangle of the four boxes")
	# Placed in level space: the far corner of b, and the mirrored box at (2, 1, 4).
	var has_b := false
	var has_mirror := false
	for v in verts:
		has_b = has_b or v.is_equal_approx(Vector3(3.5, 3, 2.5))
		has_mirror = has_mirror or v.is_equal_approx(Vector3(1.5, 1.5, 4.5))
	assert_true(has_b, "b's corner where b stands")
	assert_true(has_mirror, "the mirrored box where it stands")


## The sign of (winding normal · vertex normal) of every triangle of a box
## caster scaled by `scale`, after GBShadows.
func _winding_signs(scale: Vector3) -> Array:
	var lvl := Node3D.new()
	add_child_autofree(lvl)
	var m := _box_mesh(Vector3.ZERO, Vector3(1, 1, 1), StandardMaterial3D.new())
	m.scale = scale
	lvl.add_child(m)
	GBShadows.build(lvl)
	var p := lvl.find_children("SunShadow*", "MeshInstance3D", false, false)[0] as MeshInstance3D
	var arrays := p.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var i: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var out := []
	for t in range(0, i.size(), 3):
		out.append(signf((v[i[t + 1]] - v[i[t]]).cross(v[i[t + 2]] - v[i[t]]).dot(n[i[t]])))
	return out


func test_a_mirrored_caster_keeps_its_winding() -> void:
	var plain := _winding_signs(Vector3.ONE)
	assert_eq(plain.size(), 12)
	assert_eq(_winding_signs(Vector3(-1, 1, 1)), plain, "front faces stay front faces (the shadow's cull mode)")


func test_the_level_s_outdoor_batches_cast_through_proxies() -> void:
	var lvl := _build(0)
	lvl._batch_visuals()  # the real path, headless: batching, finishes, indoor shadows off, the proxies
	assert_gt(GBShadows.last_merged, 50, "the outdoor batches handed their shadows over")
	assert_lt(GBShadows.last_proxies, 40, "to a handful of proxies")
	var source_tris := 0
	for src: Array in GBShadows.last_sources:
		var tags: PackedStringArray = src[0]
		if not tags.is_empty():
			assert_true(GBDistricts.outdoor(tags), "only outdoor batches cast the sun (%s)" % ",".join(tags))
		source_tris += int(src[1])
	var proxy_tris := 0
	for p: MeshInstance3D in lvl.find_children("SunShadow*", "MeshInstance3D", false, false):
		proxy_tris += (p.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	assert_eq(proxy_tris, source_tris, "the proxies hold exactly the casters' triangles")
	for c in lvl.get_children():
		if c is MeshInstance3D and String(c.name).begins_with("StaticBatch"):
			assert_ne((c as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "%s casts through a proxy" % c.name)


# --- GBColliderFold -----------------------------------------------------------------------

func _hits(space: PhysicsDirectSpaceState3D) -> Array:
	var out := []
	for x in range(-4, 5):
		for z in range(-4, 5):
			var q := PhysicsRayQueryParameters3D.create(Vector3(x * 0.7 + 0.13, 5, z * 0.7 + 0.29), Vector3(x * 0.7 + 0.13, -5, z * 0.7 + 0.29))
			var h := space.intersect_ray(q)
			out.append(null if h.is_empty() else [h.position.snapped(Vector3.ONE * 0.001), h.normal.snapped(Vector3.ONE * 0.001)])
	return out


func test_folded_shapes_collide_exactly_as_before() -> void:
	var nav := Node3D.new()
	add_child_autofree(nav)
	var body := StaticBody3D.new()
	body.name = "Shell0"
	body.collision_layer = 1 | 4
	nav.add_child(body)
	var shapes: Array = [[Vector3(0, 0, 0), Vector3(2, 1, 2), 0.0, false], [Vector3(1.5, 0.5, 1), Vector3(1, 2, 1), 0.6, false],
		[Vector3(-2, 1, -1), Vector3(1.5, 1, 3), -0.3, false], [Vector3(2, 2, -2), Vector3(2, 1, 2), 0.0, true]]
	for s: Array in shapes:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = s[1]
		cs.shape = box
		cs.position = s[0]
		cs.rotation.y = s[2]
		cs.disabled = s[3]
		body.add_child(cs)
	var other := StaticBody3D.new()
	other.name = "VaultDoor"  # not a merged-collider body: keeps its nodes
	var ocs := CollisionShape3D.new()
	ocs.shape = SphereShape3D.new()
	ocs.position = Vector3(-2, 0, 2)
	other.add_child(ocs)
	nav.add_child(other)
	await wait_physics_frames(2)
	var space := body.get_world_3d().direct_space_state
	var before := _hits(space)
	assert_eq(before.filter(func(h: Variant) -> bool: return h != null).size() > 10, true, "the probe hits something")
	assert_eq(GBColliderFold.fold(nav), 4)
	await wait_physics_frames(2)
	assert_eq(body.get_child_count(), 0, "no holder nodes left")
	assert_eq(other.get_child_count(), 1, "other bodies untouched")
	assert_eq(body.get_shape_owners().size(), 4)
	assert_eq(body.collision_layer, 1 | 4)
	assert_eq(_hits(space), before, "every ray hits the same point with the same normal")


func test_the_level_s_shell_has_no_holders_and_the_same_navmesh() -> void:
	for layout_seed in [0, 1]:
		var lvl := _build(layout_seed)
		var shapes := 0
		for c in lvl._nav.get_children():
			if GBColliderFold.foldable(c):
				assert_eq(c.find_children("*", "CollisionShape3D", false, false).size(), 0, "%s: no holder nodes" % c.name)
				assert_true(c.has_meta(GBColliderFold.FOLDED), "%s: marked, so a late reader of holders warns" % c.name)
				for o in (c as StaticBody3D).get_shape_owners():
					shapes += (c as StaticBody3D).shape_owner_get_shape_count(o)
		assert_gt(GBColliderFold.last_folded, 900, "seed %d: the shell's shapes folded" % layout_seed)
		assert_eq(shapes, GBColliderFold.last_folded, "seed %d: every shape kept" % layout_seed)
		# The zones re-baked from the folded colliders: the same polygons as the
		# bake that ran before the fold.
		var source := NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(lvl._nav.navigation_mesh, source, lvl._nav)
		var polys := 0
		for zone in GrandBankRooms.nav_zones():
			var box: AABB = zone
			if lvl.mirrored:
				box.position.x = -(box.position.x + box.size.x)
			var nm := GrandBankLevel.zone_navmesh(lvl._nav.navigation_mesh, box)
			NavigationServer3D.bake_from_source_geometry_data(nm, source)
			polys += nm.get_polygon_count()
		assert_eq(polys, lvl.nav_polygons, "seed %d: the navmesh is unchanged" % layout_seed)
