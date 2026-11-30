extends GutTest
## The jewelry store's shop front and wall decor on the other targets (#118):
## visual only, on walls, facing the room (decor) or the street (the shop front),
## on both layouts (odd seeds are mirrored).

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const DECOR := {"jewelry": 3, "casino": 3, "depot": 2}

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
	await wait_process_frames(2)


func after_all() -> void:
	await _clear()


## A wall right behind `pos` (along -front) and nothing just in front.
func _on_a_wall(n: Node3D, pos: Vector3, front: Vector3, where: String) -> void:
	var space := n.get_world_3d().direct_space_state
	var behind := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos, pos - front * 0.4))
	var ahead := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + front * 0.05, pos + front * 0.4))
	assert_false(behind.is_empty(), "%s: a wall behind it" % where)
	assert_true(ahead.is_empty(), "%s: nothing in front" % where)


func test_wall_decor_on_every_target() -> void:
	for level_id: String in DECOR:
		for layout_seed in [0, 1]:
			var lvl: Level = await _build(level_id, layout_seed)
			await wait_physics_frames(3)
			var decor := lvl.find_children("Decor*", "Node3D", false, false)
			var where := "%s seed %d" % [level_id, layout_seed]
			assert_eq(decor.size(), DECOR[level_id], where)
			for n: Node3D in decor:
				var d := n.get_node_or_null("Dress") as ObstacleDress
				assert_true(d != null and d.dressed(), "%s %s dressed" % [where, n.name])
				assert_eq(n.find_children("*", "CollisionShape3D", true, false).size(), 0, "visual only")
				var mi: MeshInstance3D = null
				for c in n.get_children():
					if c is MeshInstance3D and c.has_node("Model"):
						mi = c
				if mi == null:
					fail_test("%s %s has no model" % [where, n.name])
					continue
				var holder: Node3D = mi.get_node("Model")
				var front: Vector3 = (n.global_basis * holder.transform.basis * Vector3(0, 0, 1)).normalized()
				_on_a_wall(n, n.global_position, front, "%s %s" % [where, n.name])


func test_the_jewelry_shop_front() -> void:
	for layout_seed in [0, 1]:
		var lvl: Level = await _build("jewelry", layout_seed)
		await wait_physics_frames(2)
		var where := "seed %d" % layout_seed
		for node_name in ["Storefront", "ShopWindow"]:
			var root := lvl.get_node_or_null(node_name) as Node3D
			assert_not_null(root, "%s: %s" % [where, node_name])
			if root == null:
				continue
			assert_eq(root.find_children("*", "CollisionShape3D", true, false).size(), 0, "visual only")
			var out := root.global_basis.z.normalized()
			# From the street just in front, back towards the building: the outside
			# face of a wall (beside the door for the entrance; the door is open).
			var side := root.global_basis.x.normalized() * (2.0 if node_name == "Storefront" else 0.0)
			var from := root.global_position + side + Vector3.UP * 1.6 + out * 0.7
			var space := root.get_world_3d().direct_space_state
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - out * 0.8))
			assert_false(hit.is_empty(), "%s %s: on the outside of a wall" % [where, node_name])
			assert_true(space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + out * 1.0)).is_empty(),
				"%s %s: the street in front" % [where, node_name])
			assert_gt(out.x * signf(root.global_position.x), 0.5, "%s %s faces out, away from the shop" % [where, node_name])
		var name_label := lvl.get_node("Storefront/Name") as Label3D
		assert_eq(name_label.text, "Lumière Jewellers", "a key: the Label3D translates it, following a language change")  # i18n-ignore (a translation key)
		assert_ne(name_label.auto_translate_mode, Node.AUTO_TRANSLATE_MODE_DISABLED)
		# The entrance stays under the roof line and clear of the pay phone beside the door.
		var phone_box := _aabb(lvl.pay_phone)
		for part: Node3D in [lvl.get_node("Storefront/Board"), lvl.get_node("Storefront/Valance"), lvl.get_node("Storefront/Awning0"),
				lvl.get_node("Storefront/Awning%d" % (Storefront.STRIPES - 1))]:
			var box := _aabb(part)
			assert_lte(box.end.y, Level.WALL_H + 0.001, "%s %s: under the roof line" % [where, part.name])
			assert_false(box.intersects(phone_box), "%s %s: clear of the pay phone" % [where, part.name])
		assert_false(_aabb(lvl.get_node("ShopWindow/Glass")).intersects(phone_box), "%s: the window clear of the phone" % where)


func test_wall_decor_is_never_mirror_flipped() -> void:
	var lvl: Level = await _build("jewelry", 1)
	await wait_physics_frames(3)
	for n: Node3D in lvl.find_children("Decor*", "Node3D", false, false):
		for model: Node in n.find_children("*", "Node3D", true, false):
			if model.get_parent() != null and model.get_parent().name == "Model":
				assert_gt((model as Node3D).scale.x, 0.0, "%s: a clock reads the same on mirrored layouts" % n.name)


## A node's world bounding box (its mesh, or the meshes under it).
func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var meshes: Array = [n] if n is MeshInstance3D else []
	meshes.append_array(n.find_children("*", "MeshInstance3D", true, false))
	for m: MeshInstance3D in meshes:
		if m.mesh == null:
			continue
		var box: AABB = m.global_transform * m.mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out
