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


# --- Seeded variation (GBVariants) -------------------------------------------------------------

func _picks(layout_seed: int) -> Dictionary:
	var lvl := GrandBankLevel.new()
	lvl.built_seed = layout_seed
	var v := GBVariants.pick(lvl)
	lvl.free()
	return v


## The first even seed whose picks satisfy `ok`, or -1.
func _seed_where(ok: Callable) -> int:
	for s in range(2, 2000, 2):
		if ok.call(_picks(s)):
			return s
	return -1


func test_variant_picks_follow_the_seed_and_its_mirror() -> void:
	assert_eq(GBVariants.combinations(6, 3).size(), 20, "three of six shortcuts: twenty ways")
	var ref := _picks(0)
	assert_eq(ref.reno, "north_west", "the original layout is option 0 of everything")
	assert_eq(ref.shortcuts, [] as Array[String])
	assert_true(ref.tunnel_open)
	assert_eq(ref.dial, TubeNetwork.DEFAULT_DIAL)
	assert_eq(ref.cams_down, [])
	assert_eq(ref.shift, 0)
	assert_eq(_picks(1), ref, "seed 1 is seed 0 mirrored")
	for s in [2, 6, 30, 76]:
		assert_eq(_picks(s + 1), _picks(s), "seed %d and its mirror agree" % s)
	# Every option of every choice turns up somewhere.
	var seen := {"reno": {}, "tunnel": {}, "dial": {}, "cams": {}, "shift": {}, "shortcuts": {}}
	for s in range(2, 600, 2):
		var v := _picks(s)
		seen.reno[v.reno] = true
		seen.tunnel[v.tunnel_open] = true
		seen.dial[v.dial] = true
		seen.cams[str(v.cams_down)] = true
		seen.shift[v.shift] = true
		seen.shortcuts[str(v.shortcuts)] = true
		assert_eq(v.shortcuts.size(), 3, "seed %d: three shortcuts open" % s)
		assert_eq(v.cams_down.size(), 2, "seed %d: two cameras down" % s)
	assert_eq(seen.reno.size(), 3)
	assert_eq(seen.tunnel.size(), 2)
	assert_eq(seen.dial.size(), 2)
	assert_eq(seen.cams.size(), GBVariants.CAM_PAIRS.size())
	assert_eq(seen.shift.size(), 2)
	assert_eq(seen.shortcuts.size(), 20)


func test_a_collapsed_spur_drops_its_route_but_leaves_two_ways_through() -> void:
	var routes := GBRoutes.layer_routes()
	var open := GBVariants.routes_open(routes, {"tunnel_open": false})
	assert_eq(open.size(), routes.size() - 1, "only the spur's wall goes")
	var fifth := open.filter(func(r: Dictionary) -> bool: return r.layer == 5)
	assert_eq(fifth.size(), 1, "the vault door: its lock, its keyholder and its wheel are all at the one door")
	assert_eq(fifth[0].id, "vault_door")
	assert_eq(GBVariants.routes_open(routes, {"tunnel_open": true}).size(), routes.size())


func test_a_varied_layout_builds_its_variants() -> void:
	var s := _seed_where(func(v: Dictionary) -> bool: return v.reno == "deposit_hall" and not v.tunnel_open)
	assert_gt(s, 0, "some layout renovates the deposit hall with the spur collapsed")
	var lvl := _build(s + 1)  # its mirror, to check the mirroring too
	var v: Dictionary = lvl.variants
	assert_eq(v.reno, "deposit_hall")
	var stud: StudWall = lvl.obstacles["stud_wall"]
	assert_true(stud.weak, "plasterboard tonight")
	assert_almost_eq(stud.position.x, -GBVariants.STUD_WALL.x, 0.01, "mirrored with the layout")
	assert_false(stud._offer(1).is_empty(), "it can be kicked in")
	assert_not_null(lvl._nav.get_node_or_null("RenoBoard"), "the north-west hole is boarded")
	assert_not_null(lvl._nav.get_node_or_null("SpurRubble"), "the spur is full of rubble")
	for id: String in v.shortcuts:
		assert_true(lvl.obstacles[id].open, "%s starts open" % id)
		lvl.obstacles[id].reset()
		assert_true(lvl.obstacles[id].open, "%s is open again after Play again" % id)
	var down := 0
	for c in lvl.cameras:
		down += 1 if c.broken else 0
		if c.broken:
			assert_true(c.is_jammed(), "an out-of-order camera sees nobody")
	assert_eq(down, 2)
	assert_eq(lvl.set_pieces.tubes.dial, v.dial)
	assert_false(lvl.layer_routes().any(func(r: Dictionary) -> bool: return r.id == "spur_wall"))
	var lines := lvl.brief()
	assert_true(lines.any(func(l: String) -> bool: return I18n.show(l).contains("deposit hall")), "the brief names the renovation")


func test_the_original_layout_builds_no_variant() -> void:
	var lvl := _build(0)
	assert_false(lvl.obstacles["stud_wall"].weak, "finished wall")
	assert_true(lvl.obstacles["stud_wall"]._offer(1).is_empty())
	assert_null(lvl._nav.get_node_or_null("RenoBoard"))
	assert_null(lvl._nav.get_node_or_null("SpurRubble"))
	for id: String in GBVariants.SHORTCUTS:
		assert_false(lvl.obstacles[id].open, "%s shut" % id)
	for c in lvl.cameras:
		assert_false(c.broken)


# --- The deposit appointment (K42) --------------------------------------------------------------

func test_the_deposit_grille_opens_for_a_customer_after_the_appointment() -> void:
	var lvl := _build(0)
	var h: Node = lvl.heist
	var grille: AppointmentGrille = lvl.obstacles["deposit_grille"]
	h.state = h.State.CASING
	h.unmasked_ids = PackedInt32Array([1])
	var offer := grille.get_interaction("deposit_grille", 1)
	assert_eq(float(offer.get("time", 0.0)), AppointmentGrille.APPOINTMENT_TIME, "a customer asks the clerk: a long wait")
	grille._use(1)
	assert_true(grille.open)
	assert_eq(grille.how, "appointment")
	grille.reset()
	# QA (gb-grand): no appointment with the clerk knocked out.
	var clerk: Node = lvl.civilians.filter(func(c: Node) -> bool: return str(c.name) == AppointmentGrille.CLERK)[0]
	clerk.knock_out(30.0)
	assert_true(grille.get_interaction("deposit_grille", 1).is_empty(), "the clerk's out cold: nobody signs you in")
	clerk.cstate = clerk.CState.RUN
	assert_true(grille.get_interaction("deposit_grille", 1).is_empty(), "QA 2: she's running to tell a guard")
	clerk.cstate = clerk.CState.IDLE
	assert_false(grille.get_interaction("deposit_grille", 1).is_empty(), "back at her desk")
	h.unmasked_ids = PackedInt32Array()
	var masked := grille.get_interaction("deposit_grille", 1)
	assert_ne(float(masked.get("time", 0.0)), AppointmentGrille.APPOINTMENT_TIME, "masked: a chained grille like any other")
	assert_true(lvl.cameras.any(func(c: Node) -> bool: return str(c.name) == "CamArchives"), "and the archives are watched")
