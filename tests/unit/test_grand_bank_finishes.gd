extends GutTest
## The Grand Bank's texture and decoration pack (owner-supplied, 2026-12-02;
## GBSurfaces, GBLandmarks; docs/ASSET_MANIFEST.md): the finishes apply with
## textured materials and change no collider or navmesh; the landmarks exist on
## plain and mirrored seeds, every plaque hangs on a real surface (none floating,
## none buried), and no sign names a real bank.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
## Real banks' names (and initials) a sign must never show. Word-bounded, any case.
const REAL_BANKS: Array[String] = ["first national", "fnb", "chase", "wells fargo", "citibank", "citi",
	"hsbc", "barclays", "santander", "lloyds", "natwest", "bank of america", "jpmorgan", "goldman",
	"deutsche bank", "bnp", "ubs", "credit suisse", "scotiabank", "td bank", "rbc", "westpac", "anz"]


func _level(seed_value: int) -> Level:
	var h: Node = HeistScript.new()
	h.layout_seed = seed_value
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("grand_bank")
	return h.level


func test_finish_by_colour() -> void:
	assert_eq(GBSurfaces.finish(Level.C_WALL), "ashlar")
	assert_eq(GBSurfaces.finish(GBSilhouette.C_STONE), "travertine")
	assert_eq(GBSurfaces.finish(Level.C_GROUND), "setts")
	assert_eq(GBSurfaces.finish(Level.C_STEEL), "tread")
	assert_eq(GBSurfaces.finish(Level.C_CEILING), "coffer")
	assert_eq(GBSurfaces.finish(GrandBankRooms.DISTRICT_COLOR["D4"]), "terrazzo")
	assert_eq(GBSurfaces.finish(GBSilhouette.C_DOME), "patina")
	assert_eq(GBSurfaces.finish(GBSilhouette.C_LEAD), "lead")
	assert_eq(GBSurfaces.finish(GBSilhouette.C_GLASS), "", "glass keeps its flat colour")
	for f in GBSurfaces.FINISHES:
		assert_true(ResourceLoader.exists(GBSurfaces.DIRECTORY + f + ".jpg"), f)
		assert_true(ResourceLoader.exists(GBSurfaces.DIRECTORY + f + "_normal.png"), f + " normal map")


func test_finishes_apply_and_leave_colliders_and_navmesh_alone() -> void:
	var lvl := _level(1)
	var before := _colliders(lvl)
	var nav_before := _nav_polys(lvl)
	# What a window does (headless skips it): batch, then finish the batches.
	Arch.batch_static(lvl, Arch.BATCH_CELL, true)
	lvl.apply_surface_finishes()
	assert_gt(GBSurfaces.last_count, 200, "the shell's batches are re-skinned")
	assert_lt(GBSurfaces.last_ms, 1000.0, "a small part of the 2 s build budget")
	var batches := 0
	for mi in lvl.get_children():
		if mi is MeshInstance3D and String(mi.name).begins_with("StaticBatch"):  # i18n-ignore (node names)
			var m := (mi as MeshInstance3D).get_active_material(0) as StandardMaterial3D
			if m != null and m.albedo_texture != null:
				batches += 1
	assert_gt(batches, 100, "the batches themselves carry the textures")
	var found := {}
	for mi: MeshInstance3D in lvl.find_children("*", "MeshInstance3D", true, false):
		var m := mi.get_active_material(0) as StandardMaterial3D if mi.mesh != null else null
		if m != null and m.albedo_texture != null and m.albedo_texture.resource_path.begins_with(GBSurfaces.DIRECTORY):
			var f := m.albedo_texture.resource_path.get_file().get_basename()
			if f in GBSurfaces.FINISHES:
				found[f] = true
				assert_not_null(m.normal_texture, "%s has its normal map" % f)
				assert_eq(mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV].size(), mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(), "UVs on every vertex")
	for f in GBSurfaces.FINISHES:
		assert_true(found.has(f), "%s is on the level" % f)
	assert_eq(_colliders(lvl), before, "no collider moved, resized or appeared")
	assert_eq(_nav_polys(lvl), nav_before, "the navmesh is untouched")


func test_tangents_match_godots_own() -> void:
	# A box seen from every side: our tangents and signs against Mesh.regen_normal_maps().
	var lvl := _level(0)
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	lvl.add_child(mi)
	var ours := GBSurfaces._reprojected(lvl, mi, 1.0)
	var arrays := ours.surface_get_arrays(0)
	arrays[Mesh.ARRAY_TANGENT] = null
	var ref := ArrayMesh.new()
	ref.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	ref.regen_normal_maps()
	var a: PackedFloat32Array = ours.surface_get_arrays(0)[Mesh.ARRAY_TANGENT]
	var rv: PackedVector3Array = ref.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var rn: PackedVector3Array = ref.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var rt: PackedFloat32Array = ref.surface_get_arrays(0)[Mesh.ARRAY_TANGENT]
	var ov: PackedVector3Array = ours.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var on: PackedVector3Array = ours.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var checked := 0
	for j in rv.size():
		for i in ov.size():
			if ov[i].is_equal_approx(rv[j]) and on[i].is_equal_approx(rn[j]):
				var mine := Vector3(a[i * 4], a[i * 4 + 1], a[i * 4 + 2])
				var theirs := Vector3(rt[j * 4], rt[j * 4 + 1], rt[j * 4 + 2])
				assert_gt(mine.dot(theirs), 0.99, "tangent at %s n %s" % [rv[j], rn[j]])
				assert_eq(signf(a[i * 4 + 3]), signf(rt[j * 4 + 3]), "tangent sign at %s n %s" % [rv[j], rn[j]])
				checked += 1
				break
	assert_eq(checked, 24, "all six faces")


func test_a_smooth_drum_is_not_smeared() -> void:
	# Each triangle takes one projection, even where its corners' normals face different ways.
	var lvl := _level(0)
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.radial_segments = 16
	mi.mesh = cyl
	lvl.add_child(mi)
	var m := GBSurfaces._reprojected(lvl, mi, 1.0)
	var arrays := m.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var bad := 0
	for t in range(0, idx.size() - 2, 3):
		var face := GBSurfaces.axis_of(n[idx[t]] + n[idx[t + 1]] + n[idx[t + 2]])
		for k in 3:
			var i := idx[t + k]
			if not (GBSurfaces.project(v[i], n[i], face)[0] as Vector2).is_equal_approx(uv[i]):
				bad += 1
	assert_eq(bad, 0, "corners projected off their triangle's axis")


func test_vault_door_dressing_is_on_the_rotunda_side() -> void:
	for seed_value in [0, 1]:
		var lvl := _level(seed_value)
		var reserve: Label3D = null
		for l: Label3D in lvl.find_children("*", "Label3D", false, false):
			if l.text == GBLandmarks.RESERVE_TEXT:
				reserve = l
		assert_not_null(reserve)
		if reserve != null:
			assert_lt(reserve.position.z, GBLandmarks.VESTIBULE_Z, "in front of the door, on the rotunda side")
			assert_almost_eq(absf(reserve.rotation.y), PI, 0.01, "facing the rotunda")


func test_landmarks_on_plain_and_mirrored_seeds() -> void:
	for seed_value in [0, 1, 7]:
		var lvl := _level(seed_value)
		var arts := {}
		for c in lvl.get_children():
			if c is MeshInstance3D and c.has_meta("deco"):
				if not arts.has(c.get_meta("deco")):
					arts[c.get_meta("deco")] = []
				arts[c.get_meta("deco")].append(c)
				assert_gt((c as MeshInstance3D).visibility_range_end, 0.0, "plaques stop drawing far away")
				assert_eq((c as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "plaques cast no shadow")
				assert_true(c.has_meta("storey"), "plaques are culled by storey")
		for row: Array in GBLandmarks.WAYMARKS:
			assert_true(arts.has(row[0]), "seed %d: the %s waymark" % [seed_value, row[0]])
		for art in ["rotunda_marble", "paving", "sun_grille", "treasurer", "tellers", "clock", "last_train"]:
			assert_true(arts.has(art), "seed %d: %s" % [seed_value, art])
		assert_false(arts.has("frieze"), "the frieze picture (a real bank's name) is not used")
		var name_label := lvl.get_node_or_null("FriezeName") as Label3D
		assert_not_null(name_label, "seed %d: the frieze's name" % seed_value)
		if name_label != null:
			assert_eq(name_label.text, GBLandmarks.FRIEZE_TEXT, "a translation key")
			assert_almost_eq(name_label.position.x, 0.0, 0.01, "centred on the portico")
		# The air-mail plaque is on the west front; mirrored, on the east.
		var air: Vector3 = _quad_centres(arts["air_mail"][0])[0]
		assert_almost_eq(air.x, -28.17 if seed_value % 2 == 0 else 28.17, 0.05, "seed %d: mirrored with the layout" % seed_value)


func test_every_plaque_hangs_on_a_surface() -> void:
	for seed_value in [0, 1]:
		var lvl := _level(seed_value)
		_visual_bodies(lvl)
		# Only physics is needed here: keep the navmesh out of the map sync (the regions
		# drop their meshes), whose edge-merge warnings differ by platform (CI's
		# Linux reports 58, Windows none).
		for r: NavigationRegion3D in lvl.find_children("*", "NavigationRegion3D", true, false):
			r.navigation_mesh = null
		await wait_physics_frames(2)
		var space := lvl.get_world_3d().direct_space_state
		var bad := PackedStringArray()
		for c in lvl.get_children():
			if not (c is MeshInstance3D and c.has_meta("deco")):
				continue
			var v: PackedVector3Array = (c as MeshInstance3D).transform * ((c as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			for q in range(0, v.size(), 6):
				var tl := v[q]
				var tr := v[q + 1]
				var br := v[q + 2]
				var bl := v[q + 5]
				var n := (br - tl).cross(tr - tl).normalized()
				var centre := (tl + br) / 2.0
				var at := "%s at %s" % [c.get_meta("deco"), centre.snapped(Vector3.ONE * 0.01)]
				# Nothing covers its face...
				if not _ray(space, centre + n * 0.3, centre + n * 0.005).is_empty():
					bad.append(at + ": covered")
				# ...and a surface is right behind its centre and each corner (8 % in).
				for p: Vector3 in [centre, tl.lerp(br, 0.08), tr.lerp(bl, 0.08), br.lerp(tl, 0.08), bl.lerp(tr, 0.08)]:
					if _ray(space, p + n * 0.005, p - n * 0.12).is_empty():
						bad.append(at + ": floating at %s" % p.snapped(Vector3.ONE * 0.01))
						break
		assert_eq(bad.size(), 0, "seed %d: %s" % [seed_value, "; ".join(bad)])


func test_no_sign_names_a_real_bank() -> void:
	var lvl := _level(0)
	var texts := PackedStringArray()
	for l: Label3D in lvl.find_children("*", "Label3D", true, false):
		texts.append(l.text)
	assert_gt(texts.size(), 6, "the level's signs")
	for t in texts:
		var low := t.to_lower()
		for bank in REAL_BANKS:
			var rx := RegEx.create_from_string("\\b" + bank + "\\b")
			assert_null(rx.search(low), "'%s' names a real bank (%s)" % [t, bank])
	# The pictures: the frieze image that said "FIRST NATIONAL" is not in the pack.
	assert_false(ResourceLoader.exists("res://assets/textures/grand_bank/deco_frieze.jpg"))


## Every collider: path, transform and shape size.
func _colliders(lvl: Level) -> Dictionary:
	var out := {}
	for cs: CollisionShape3D in lvl.find_children("*", "CollisionShape3D", true, false):
		var size: Variant = cs.shape.get("size") if cs.shape != null else null
		out[str(lvl.get_path_to(cs))] = [cs.global_transform, size, cs.disabled]
	# The shell's shapes have no holder nodes (GBColliderFold): its shape owners.
	for body: StaticBody3D in lvl.find_children("*", "StaticBody3D", true, false):
		for o in body.get_shape_owners():
			if body.shape_owner_get_owner(o) != body:
				continue  # a holder node's own owner, counted above
			for i in body.shape_owner_get_shape_count(o):
				var sh := body.shape_owner_get_shape(o, i)
				out["%s#%d.%d" % [lvl.get_path_to(body), o, i]] = [body.global_transform * body.shape_owner_get_transform(o),
					sh.get("size"), body.is_shape_owner_disabled(o)]
	return out


func _nav_polys(lvl: Level) -> int:
	var n := 0
	for r: NavigationRegion3D in lvl.find_children("*", "NavigationRegion3D", true, false):
		if r.navigation_mesh != null:
			n += r.navigation_mesh.get_polygon_count()
	return n


## Centres of the quads in a merged plaque mesh.
func _quad_centres(mi: MeshInstance3D) -> Array[Vector3]:
	var v: PackedVector3Array = mi.transform * (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var out: Array[Vector3] = []
	for q in range(0, v.size(), 6):
		out.append((v[q] + v[q + 2]) / 2.0)
	return out


## Temporary trimesh bodies on layer 20 for every visible mesh but the plaques,
## so rays find the faces players see (not just the colliders).
func _visual_bodies(lvl: Level) -> void:
	var holder := Node3D.new()
	add_child_autofree(holder)
	for mi: MeshInstance3D in lvl.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("deco") or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var shape := mi.mesh.create_trimesh_shape()
		if shape == null:
			continue
		var body := StaticBody3D.new()
		body.collision_layer = 1 << 19
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		holder.add_child(body)
		body.global_transform = mi.global_transform


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1 << 19))
