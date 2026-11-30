extends GutTest
## Obstacle models (#271): on every target, each dressed obstacle shows its model
## inside its box, faces away from its wall, and still hides (opened) or swings
## (the vault door) exactly as the box did. Gameplay geometry is untouched.

const HeistScript := preload("res://scripts/gameplay/heist.gd")


## One level at a time: levels left in the tree share the physics space, and
## another target's walls would sit where this one's are tested.
var _heist: Node
var _players: Node3D


func _build(id: String, layout_seed: int) -> Level:
	await _clear()
	var h: Node = HeistScript.new()
	h.layout_seed = layout_seed
	add_child(h)
	_heist = h
	h.players_root = Node3D.new()
	add_child(h.players_root)
	_players = h.players_root
	h._swap_level(id)
	for g in h.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in h.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return h.level


func _clear() -> void:
	if is_instance_valid(_heist):
		_heist.queue_free()
	if is_instance_valid(_players):
		_players.queue_free()
	_heist = null
	_players = null
	await wait_physics_frames(2)


func after_each() -> void:
	await _clear()


func _dressed(lvl: Level) -> Dictionary:
	var out := {}
	for oid: String in lvl.obstacles:
		var body: Node3D = lvl.obstacles[oid]
		var d := body.get_node_or_null("Dress") as ObstacleDress
		if d != null:
			out[oid] = d
	return out


func test_every_target_dresses_its_obstacles() -> void:
	for level_id: String in ["bank", "jewelry", "casino", "depot"]:
		for layout_seed in [0, 1]:  # 1 is mirrored
			var lvl: Level = await _build(level_id, layout_seed)
			await wait_physics_frames(3)
			var dressed := _dressed(lvl)
			var where := "%s seed %d" % [level_id, layout_seed]
			for oid: String in ["phone", "tapes", "panel"]:
				assert_true(dressed.has(oid), "%s: %s has a model" % [where, oid])
			if level_id == "bank":
				assert_true(dressed.has("vault"), "%s: vault door" % where)
			if level_id == "jewelry":
				assert_true(dressed.has("safe"), "%s: safe" % where)
			for oid: String in dressed:
				_check(lvl.obstacles[oid], dressed[oid], "%s %s" % [where, oid])


func _check(body: StaticBody3D, d: ObstacleDress, what: String) -> void:
	assert_true(d.dressed(), "%s dressed" % what)
	var mi := _mesh_with_model(body)
	assert_not_null(mi, "%s: the model hangs under the box's mesh node" % what)
	if mi == null:
		return
	assert_null(mi.mesh, "%s: the box itself is no longer drawn" % what)
	var col: CollisionShape3D = null
	for c in body.get_children():
		if c is CollisionShape3D:
			col = c
	assert_not_null(col, "%s keeps its collision box" % what)
	var size: Vector3 = (col.shape as BoxShape3D).size
	# The model stays inside the box (2 cm slack for the fit).
	var holder: Node3D = mi.get_node("Model")
	var model: Node3D = holder.get_child(0)
	var b := ItemModels.bounds(model)
	var to_body: Transform3D = mi.transform * holder.transform * model.transform
	for i in 8:
		var p: Vector3 = to_body * b.get_endpoint(i)
		var inside := absf(p.x) <= size.x / 2.0 + 0.02 and absf(p.z) <= size.z / 2.0 + 0.02 \
				and p.y >= -size.y / 2.0 - 0.02 and p.y <= size.y / 2.0 + 0.02
		assert_true(inside, "%s: corner %d %s inside the %s box" % [what, i, p, size])
	# It faces away from the wall: nothing solid right in front of it.
	var front: Vector3 = (body.global_basis * holder.transform.basis * Vector3(0, 0, 1)).normalized()
	var half := (size.x if absf(front.dot(body.global_basis.x)) > 0.5 else size.z) / 2.0
	var q := PhysicsRayQueryParameters3D.create(body.global_position,
			body.global_position + front * (half + ObstacleDress.WALL_REACH))
	q.exclude = [body.get_rid()]
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	assert_true(hit.is_empty(), "%s: its front isn't against a wall" % what)


func _mesh_with_model(body: Node) -> MeshInstance3D:
	for c in body.get_children():
		if c is MeshInstance3D and c.has_node("Model"):
			return c
	return null


func test_an_opened_obstacle_hides_its_model() -> void:
	var lvl: Level = await _build("jewelry", 0)
	await wait_physics_frames(3)
	var safe: Node3D = lvl.obstacles["safe"]
	var mi := _mesh_with_model(safe)
	assert_not_null(mi)
	safe.open = true
	await wait_process_frames(2)
	var model: Node3D = mi.get_node("Model")
	assert_false(model.is_visible_in_tree(), "an open safe hides its model, as it hid the box")


func test_the_safe_fills_its_box_so_the_loot_stays_hidden() -> void:
	var lvl: Level = await _build("jewelry", 0)
	await wait_physics_frames(3)
	var safe: StaticBody3D = lvl.obstacles["safe"]
	var mi := _mesh_with_model(safe)
	var holder: Node3D = mi.get_node("Model")
	var model: Node3D = holder.get_child(0)
	var b := ItemModels.bounds(model)
	var size := ((safe.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for i in 8:
		var p: Vector3 = mi.transform * holder.transform * model.transform * b.get_endpoint(i)
		lo = lo.min(p)
		hi = hi.max(p)
	assert_almost_eq(hi - lo, size, Vector3.ONE * 0.02, "the safe model fills its box")
	for bag in safe.locked_bags:
		var local: Vector3 = safe.to_local(bag.global_position)
		assert_lt(absf(local.x), size.x / 2.0, "bag %s is inside the safe's footprint" % bag.name)


func test_the_vault_door_model_swings_with_the_door() -> void:
	var lvl: Level = await _build("bank", 0)
	await wait_physics_frames(3)
	var vault: Node3D = lvl.obstacles["vault"]
	var mi := _mesh_with_model(vault)
	assert_not_null(mi)
	var model: Node3D = mi.get_node("Model")
	var before := model.global_transform
	DoorSwing.step(vault, true, 10.0)
	assert_false(model.global_transform.is_equal_approx(before), "the model moves with the swinging door")


func test_the_training_vault_stays_cardboard() -> void:
	var lvl: Level = await _build("training", 0)
	await wait_physics_frames(3)
	assert_null(lvl.obstacles["vault"].get_node_or_null("Dress"), "practice vault keeps its look")
	assert_not_null(lvl.obstacles["panel"].get_node_or_null("Dress"), "the training panel is dressed")


func test_an_obstacle_removed_before_dressing_is_left_alone() -> void:
	# A level swapped out within two physics frames (Play again on a new layout).
	var parent := Node3D.new()
	add_child_autofree(parent)
	var body := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = BoxMesh.new()
	body.add_child(mi)
	parent.add_child(body)
	var d := ObstacleDress.attach(body, "phone")
	assert_not_null(d)
	await wait_physics_frames(1)
	parent.remove_child(body)
	await wait_physics_frames(3)
	assert_false(d.dressed(), "no dressing once it left the tree (and no error)")
	body.free()


func test_an_unknown_obstacle_is_left_alone() -> void:
	var body := StaticBody3D.new()
	add_child_autofree(body)
	assert_null(ObstacleDress.attach(body, "laser_grid"))
