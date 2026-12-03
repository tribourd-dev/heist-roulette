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
	for level_id: String in ["bank", "jewelry", "casino", "depot", "chemical", "museum", "mansion", "marina"]:
		for layout_seed in [0, 1]:  # 1 is mirrored
			var lvl: Level = await _build(level_id, layout_seed)
			await wait_physics_frames(3)
			var dressed := _dressed(lvl)
			var where := "%s seed %d" % [level_id, layout_seed]
			for oid: String in ["phone", "tapes", "panel"]:
				assert_true(dressed.has(oid), "%s: %s has a model" % [where, oid])
			if level_id in ["bank", "mansion"]:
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


func _front(body: Node3D) -> Vector3:
	var holder: Node3D = _mesh_with_model(body).get_node("Model")
	return (body.global_basis * holder.transform.basis * Vector3(0, 0, 1)).normalized()


func test_bank_obstacles_face_the_room() -> void:
	# The phone hangs on the hall's east wall (mirrored on odd seeds); the panel,
	# the tapes and the vault door face +Z, into the rooms.
	for layout_seed in [0, 1]:
		var lvl: Level = await _build("bank", layout_seed)
		await wait_physics_frames(3)
		var phone_dir := Vector3(-1, 0, 0) if layout_seed == 0 else Vector3(1, 0, 0)
		var expect := {"phone": phone_dir, "panel": Vector3(0, 0, 1), "tapes": Vector3(0, 0, 1), "vault": Vector3(0, 0, 1)}
		for oid: String in expect:
			var f := _front(lvl.obstacles[oid])
			assert_almost_eq(f, expect[oid], Vector3.ONE * 0.01, "seed %d: %s faces %s" % [layout_seed, oid, expect[oid]])


## A box with one wall on `side` (a unit axis); returns the yaw facing_yaw picks.
func _yaw_with_wall(size: Vector3, side: Vector3, npc_side := Vector3.ZERO) -> float:
	var root := Node3D.new()
	add_child(root)  # freed below: earlier rigs' walls would still be in the physics space
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	root.add_child(body)
	var wall := StaticBody3D.new()
	var ws := CollisionShape3D.new()
	ws.shape = BoxShape3D.new()
	(ws.shape as BoxShape3D).size = Vector3(4, 3, 4) - side.abs() * 3.8  # a 0.2 m slab
	wall.add_child(ws)
	wall.position = side * ((size.x if side.x != 0 else size.z) / 2.0 + 0.1)
	root.add_child(wall)
	if npc_side != Vector3.ZERO:  # a guard-like body on another layer, nearer than the wall
		var npc := CharacterBody3D.new()
		npc.collision_layer = 2
		var ns := CollisionShape3D.new()
		ns.shape = SphereShape3D.new()
		npc.add_child(ns)
		npc.position = npc_side * 0.5
		root.add_child(npc)
	await wait_physics_frames(2)
	var yaw := ObstacleDress.facing_yaw(body, size)
	root.free()
	await wait_physics_frames(1)
	return yaw


func test_facing_yaw_turns_away_from_a_wall_on_each_side() -> void:
	var cases := [[Vector3(1.4, 0.9, 0.2), Vector3(0, 0, -1), 0.0], [Vector3(1.4, 0.9, 0.2), Vector3(0, 0, 1), PI],
		[Vector3(0.3, 0.8, 0.5), Vector3(-1, 0, 0), PI / 2.0], [Vector3(0.3, 0.8, 0.5), Vector3(1, 0, 0), -PI / 2.0]]
	for c in cases:
		var yaw: float = await _yaw_with_wall(c[0], c[1])
		assert_almost_eq(yaw, c[2], 0.01, "wall at %s -> yaw %.2f" % [c[1], c[2]])
	# Square footprint: looks along both axes.
	var sq: float = await _yaw_with_wall(Vector3(0.6, 1.0, 0.6), Vector3(1, 0, 0))
	assert_almost_eq(sq, -PI / 2.0, 0.01, "a square box against an x wall faces -X")
	# A guard standing in front doesn't count as a wall.
	var npc: float = await _yaw_with_wall(Vector3(1.4, 0.9, 0.2), Vector3(0, 0, -1), Vector3(0, 0, 1))
	assert_almost_eq(npc, 0.0, 0.01, "NPCs and loot are not walls")


func test_a_missing_model_keeps_the_box() -> void:
	var had: bool = ItemModels._scenes.has("pay_phone")
	var before = ItemModels._scenes.get("pay_phone")
	ItemModels._scenes["pay_phone"] = null  # as after a failed load (a Git LFS pointer)
	var body := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = BoxMesh.new()
	body.add_child(mi)
	add_child_autofree(body)
	assert_null(ObstacleDress.attach(body, "phone"), "no dresser without a model")
	assert_not_null(mi.mesh, "the box stays drawn")
	if had:
		ItemModels._scenes["pay_phone"] = before
	else:
		ItemModels._scenes.erase("pay_phone")


func test_the_vault_placeholder_wheel_goes_with_the_box() -> void:
	var lvl: Level = await _build("bank", 0)
	await wait_physics_frames(3)
	for c in lvl.obstacles["vault"].get_children():
		if c is MeshInstance3D:
			assert_false((c as MeshInstance3D).mesh is BoxMesh, "%s: no box left drawn on the dressed vault" % c.name)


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


func test_bank_furniture_fills_its_boxes() -> void:
	# Furniture art (#70): what you see is what you bump into; desks and tables
	# put their working surface (not their monitor or cups) at the box's top.
	var names := ["DeskW", "DeskE", "Counter", "PillarW", "PillarE", "OfficeDesk1", "OfficeDesk2", "Lockers",
		"Crate1", "Crate2", "CafeCounter", "StockCrate1", "StockCrate2", "DockCrate1", "DockCrate2",
		"BinHall", "BinVault", "PlantWest", "PlantEast", "OfficeChair"]
	for layout_seed in [0, 1]:
		var lvl: Level = await _build("bank", layout_seed)
		await wait_physics_frames(3)
		var bodies: Array = []
		for n: String in names:
			bodies.append(lvl.find_child(n, true, false))
		for t in lvl.find_children("CafeTable*", "StaticBody3D", true, false):
			bodies.append(t)
		assert_gt(bodies.size(), names.size(), "the cafe tables too")
		for body in bodies:
			_check_furnished(body as StaticBody3D, "seed %d" % layout_seed)
		# Facing: the cafe counter lies along its wall; the lockers face away from
		# theirs (+Z); the teller counter's front faces the hall (+Z).
		var cafe := lvl.find_child("CafeCounter", true, false) as StaticBody3D
		assert_almost_eq(absf(_mesh_with_model(cafe).get_node("Model").rotation.y), PI / 2.0, 0.01,
			"seed %d: the cafe counter turns along its wall" % layout_seed)
		for n: String in ["Lockers", "Counter"]:
			var f := _front(lvl.find_child(n, true, false))
			assert_almost_eq(f, Vector3(0, 0, 1), Vector3.ONE * 0.01, "seed %d: %s faces +Z" % [layout_seed, n])


func _check_furnished(body: StaticBody3D, where: String) -> void:
	assert_not_null(body, where)
	if body == null:
		return
	var what := "%s %s" % [where, body.name]
	var d := body.get_node_or_null("Dress") as ObstacleDress
	assert_true(d != null and d.dressed(), "%s furnished" % what)
	var mi := _mesh_with_model(body)
	if mi == null:
		return
	var col: CollisionShape3D = null
	for c in body.get_children():
		if c is CollisionShape3D:
			col = c
	var size: Vector3 = (col.shape as BoxShape3D).size
	var holder: Node3D = mi.get_node("Model")
	var model: Node3D = holder.get_child(0)
	var b := ItemModels.bounds(model)
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for i in 8:
		var p: Vector3 = mi.transform * holder.transform * model.transform * b.get_endpoint(i)
		lo = lo.min(p)
		hi = hi.max(p)
	var top: float = ObstacleDress.TOP_AT.get(d.model_id, 1.0)
	assert_almost_eq(Vector2(hi.x - lo.x, hi.z - lo.z), Vector2(size.x, size.z), Vector2.ONE * 0.02, "%s: fills its footprint" % what)
	assert_almost_eq(lo.y, -size.y / 2.0, 0.02, "%s: stands on the box's floor" % what)
	assert_almost_eq((hi.y - lo.y) * top, size.y, 0.02, "%s: its working surface is the box's top" % what)


func test_a_knocked_prop_tips_its_model() -> void:
	var lvl: Level = await _build("bank", 0)
	await wait_physics_frames(3)
	var bin := lvl.find_child("BinHall", true, false) as Prop
	var mi := _mesh_with_model(bin)
	assert_not_null(mi)
	var model: Node3D = mi.get_node("Model")
	var before := model.global_transform
	# As synced from the host (#414): its item's body lies tipped over, and every
	# peer draws the prop (mesh and model) as the item lies.
	bin.item.tumble = Quaternion(Vector3.RIGHT, PI / 2.0)
	bin.knocked = true
	await wait_seconds(1.0)
	assert_false(model.global_transform.is_equal_approx(before), "the bin model falls with the prop")


func test_jewelry_casino_depot_furniture_fills_its_boxes() -> void:
	# #118, #287: every dressed box on these targets (repeated tables, slots and
	# case bases included), on both seeds; facing where it matters; loot on a
	# visible surface.
	var counts := {"jewelry": 10, "casino": 15, "depot": 2}
	for level_id: String in counts:
		for layout_seed in [0, 1]:
			var lvl: Level = await _build(level_id, layout_seed)
			await wait_physics_frames(3)
			var where := "%s seed %d" % [level_id, layout_seed]
			var furnished := 0
			for body: StaticBody3D in lvl.find_children("*", "StaticBody3D", true, false):
				var d := body.get_node_or_null("Dress") as ObstacleDress
				if d == null or d.model_id in ObstacleDress.MODELS.values():
					continue  # obstacles have their own test
				furnished += 1
				_check_furnished(body, where)
			assert_gte(furnished, counts[level_id], "%s: all its furniture dressed" % where)
			var side := 1.0 if layout_seed == 0 else -1.0
			match level_id:
				"jewelry":
					assert_almost_eq(_front(lvl.find_child("Counter", true, false)), Vector3(0, 0, -1), Vector3.ONE * 0.01,
						"%s: the counter faces the showroom" % where)
				"casino":
					for body: StaticBody3D in lvl.find_children("*", "StaticBody3D", true, false):
						var d := body.get_node_or_null("Dress") as ObstacleDress
						if d != null and d.model_id == "kit_slot_machine":
							assert_almost_eq(_front(body), Vector3(side, 0, 0), Vector3.ONE * 0.01, "%s: slots face the floor" % where)
					assert_almost_eq(_front(lvl.find_child("Bar", true, false)), Vector3(0, 0, 1), Vector3.ONE * 0.01, "%s: the bar faces the floor" % where)
				"depot":
					var desk := lvl.find_child("Desk", true, false) as StaticBody3D
					for n: String in ["Petty0", "Petty1"]:
						var bag := lvl.find_child(n, true, false) as Node3D
						var top := ObstacleDress.surface_height_at(desk, bag.global_position)
						assert_lt(top, 1.2, "%s: %s sits on the desk, not in its monitor (model top %.2f)" % [where, n, top])
