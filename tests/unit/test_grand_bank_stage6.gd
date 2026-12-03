extends GutTest
## Grand Bank stage 6 (#356), the carried-over headroom first: the batcher reads
## the arrays a mesh was built from (Arch.surface_arrays), batches that differ
## only by material share a node (GBBatchMerge), a dressed prop's model is baked
## into its own mesh (ObstacleDress.bake_into), the dizzy stars are made when
## first needed (ToonBody), and the vault's dressing (GBVaultDressing) is
## visual only. None may change what is drawn or what collides.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


func _build(layout_seed: int) -> GrandBankLevel:
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child_autofree(h)
	h.players_root = Node3D.new()
	add_child_autofree(h.players_root)
	h._swap_level("grand_bank")
	return h.level as GrandBankLevel


static func _sorted_tris(arrays: Array, xf := Transform3D.IDENTITY) -> Array:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx = arrays[Mesh.ARRAY_INDEX]
	var out := []
	var n: int = (idx as PackedInt32Array).size() if idx != null and (idx as PackedInt32Array).size() > 0 else v.size()
	for t in range(0, n, 3):
		var tri := []
		for k in 3:
			var i: int = idx[t + k] if idx != null and (idx as PackedInt32Array).size() > 0 else t + k
			tri.append(str((xf * v[i]).snapped(Vector3.ONE * 0.0001)))
		tri.sort()
		out.append(",".join(tri))
	out.sort()
	return out


# --- Arch.surface_arrays ---------------------------------------------------------------------

func test_kept_arrays_match_the_meshes_own() -> void:
	for size: Vector3 in [Vector3.ONE, Vector3(2.5, 0.3, 7.0), Vector3(0.1, 4.0, 0.25)]:
		var box := BoxMesh.new()
		box.size = size
		assert_eq(_sorted_tris(Arch.surface_arrays(box, 0)), _sorted_tris(box.surface_get_arrays(0)), "a %s box" % size)
		var ours: PackedVector3Array = Arch.surface_arrays(box, 0)[Mesh.ARRAY_NORMAL]
		var theirs: PackedVector3Array = box.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		assert_eq(ours.size(), theirs.size())
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.3
	cyl.height = 2.0
	assert_eq(_sorted_tris(Arch.surface_arrays(cyl, 0)), _sorted_tris(cyl.surface_get_arrays(0)), "a cylinder")
	var b := Arch.Buf.new()
	b.box(Vector3(1, 2, 3), Vector3(1, 1, 2))
	var mesh := b.to_mesh(StandardMaterial3D.new())
	assert_true(mesh.has_meta(Arch.ARRAYS_META), "a built mesh keeps its arrays")
	assert_eq(_sorted_tris(Arch.surface_arrays(mesh, 0)), _sorted_tris(mesh.surface_get_arrays(0)))
	var copy := Arch.surface_arrays(mesh, 0)
	copy[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	assert_ne((Arch.surface_arrays(mesh, 0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), 0, "a caller can't spoil the kept copy")


# --- GBBatchMerge -----------------------------------------------------------------------------

func _batch(vis: PackedStringArray, at: Vector3, color: Color) -> MeshInstance3D:
	var b := Arch.Buf.new()
	b.box(at, Vector3.ONE)
	var mi := MeshInstance3D.new()
	mi.name = "StaticBatch"
	mi.mesh = b.to_mesh(Arch.mat(color))
	mi.set_meta("vis", vis)
	mi.set_meta("storey", 0)
	return mi


func test_batches_of_one_area_share_a_node_with_a_surface_each() -> void:
	var lvl := Node3D.new()
	add_child_autofree(lvl)
	var a := _batch(PackedStringArray(["0:D2"]), Vector3(1, 0, 1), Color.RED)
	var b := _batch(PackedStringArray(["0:D2"]), Vector3(2, 0, 1), Color.BLUE)
	var c := _batch(PackedStringArray(["0:D2"]), Vector3(3, 0, 1), Color.GREEN)
	var other := _batch(PackedStringArray(["0:D3"]), Vector3(4, 0, 1), Color.RED)
	var far := _batch(PackedStringArray(["0:D2"]), Vector3(100, 0, 1), Color.RED)
	var ranged := _batch(PackedStringArray(["0:D2"]), Vector3(1, 0, 2), Color.WHITE)
	ranged.visibility_range_end = 30.0
	for m in [a, b, c, other, far, ranged]:
		lvl.add_child(m, true)  # StaticBatch, StaticBatch2...: as the batcher names them
	var before := 0
	for m in [a, b, c]:
		before += _sorted_tris(Arch.surface_arrays(m.mesh, 0)).size()
	assert_eq(GBBatchMerge.merge(lvl, 64.0), 2, "two of the three D2 batches in the cell are freed")
	assert_eq(GBBatchMerge.last_before, 5)
	assert_eq(GBBatchMerge.last_after, 3)
	assert_true(is_instance_valid(a) and a.get_parent() == lvl, "the first keeps its node")
	assert_eq(a.mesh.get_surface_count(), 3, "a surface per material")
	var mats := []
	var tris := 0
	for s in 3:
		mats.append(a.get_active_material(s))
		tris += _sorted_tris(a.mesh.surface_get_arrays(s)).size()
	assert_eq(tris, before, "the same triangles")
	assert_has(mats, Arch.mat(Color.BLUE))
	assert_eq(other.mesh.get_surface_count(), 1, "another district stays apart")
	assert_eq(far.mesh.get_surface_count(), 1, "another cell stays apart")
	assert_eq(ranged.mesh.get_surface_count(), 1, "a batch with its own draw range stays apart")


# --- ObstacleDress.bake_into ------------------------------------------------------------------

func test_a_baked_model_has_the_same_triangles_in_the_same_place() -> void:
	var body := Node3D.new()
	add_child_autofree(body)
	var mi := MeshInstance3D.new()
	mi.position = Vector3(1, 2, 3)
	body.add_child(mi)
	var holder := Node3D.new()
	holder.rotation.y = 0.7
	mi.add_child(holder)
	var model := Node3D.new()
	model.scale = Vector3(-1.5, 0.8, 1.2)  # mirrored, as on an odd seed
	model.position = Vector3(0.2, -0.4, 0.1)
	holder.add_child(model)
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.5, 0.3, 0.2)
	box.material = StandardMaterial3D.new()
	part.mesh = box
	part.position = Vector3(0.1, 0.2, -0.3)
	model.add_child(part)
	var want := _sorted_tris(box.surface_get_arrays(0), mi.global_transform.affine_inverse() * part.global_transform)
	assert_true(ObstacleDress.bake_into(mi, holder))
	assert_eq(_sorted_tris(mi.mesh.surface_get_arrays(0)), want, "the same corners, in the mesh node's space")
	assert_eq(mi.get_active_material(0), box.material, "and its material")
	# The winding stays front-out: every triangle's face normal agrees with its vertex normals.
	var arr := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for t in range(0, idx.size(), 3):
		var face := (v[idx[t + 2]] - v[idx[t]]).cross(v[idx[t + 1]] - v[idx[t]])  # Godot: clockwise is front
		assert_gt(face.dot(n[idx[t]]), 0.0, "triangle %d faces out" % (t / 3))
		if face.dot(n[idx[t]]) <= 0.0:
			break


func test_a_model_with_anything_but_meshes_is_left_alone() -> void:
	var mi := MeshInstance3D.new()
	add_child_autofree(mi)
	var holder := Node3D.new()
	mi.add_child(holder)
	holder.add_child(AnimationPlayer.new())
	assert_false(ObstacleDress.bake_into(mi, holder))
	assert_eq(holder.get_parent(), mi)


# --- ToonBody's stars ---------------------------------------------------------------------------

func test_dizzy_stars_are_made_when_first_needed() -> void:
	var b := ToonBody.new()
	b.force_build = true
	add_child_autofree(b)
	assert_null(b.part("head").get_node_or_null("Stars"), "no stars until someone is dizzy")
	assert_false(b.stars_visible())
	b.apply_state({"knocked_out": true}, 0.016)
	assert_true(b.stars_visible(), "knocked out: stars")
	var stars := b.part("head").get_node("Stars")
	assert_eq(stars.get_child_count(), 5)
	b.apply_state({}, 0.016)
	assert_false(b.stars_visible(), "awake: hidden, not freed")
	b.apply_state({"knocked_out": true}, 0.016)
	assert_eq(b.part("head").get_node("Stars"), stars, "made once")


# --- The vault ----------------------------------------------------------------------------------

func test_the_vault_dressing_adds_no_collider_and_keeps_the_loot() -> void:
	var lvl := _build(0)
	assert_gt(GBVaultDressing.last_ms, 0.0, "built")
	assert_not_null(lvl.find_child("VaultDress*", false, false), "its meshes are on the level")
	var face := lvl.vault_door.get_node("Mesh").find_children("VaultDoorFace*", "MeshInstance3D", false, false)
	assert_gt(face.size(), 0, "the door's round face swings with the door")
	assert_eq(lvl.find_children("VaultLamp*", "OmniLight3D", false, false).size(), GBVaultDressing.LAMP_Z.size())
	# Nothing it made collides: no body named for it, and the cage still blocks.
	for b in lvl._nav.get_children():
		assert_false(String(b.name).begins_with("VaultDress"), "%s: a vault body" % b.name)
	var cage := lvl._nav.get_node("CageBars") as StaticBody3D
	assert_eq(cage.find_children("*", "MeshInstance3D", true, false).size(), 0, "the cage's sides draw as bars, not boxes")
	assert_gt(cage.find_children("*", "CollisionShape3D", true, false).size() + cage.get_shape_owners().size(), 0, "but still collide")
	var vault := 0
	for bag in lvl.bags:
		if String(bag.name).begins_with("VaultCash") or String(bag.name).begins_with("GoldBar"):
			vault += 1
	assert_eq(vault, 18, "ten bags and eight bars, as in stage 2")
