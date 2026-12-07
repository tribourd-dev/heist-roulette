extends GutTest
## ItemBody (#413): the host-only rigid body behind every loose carryable. Its
## mass and box come from the item's kind; it never syncs itself (the item does).

const LootScript := preload("res://scripts/gameplay/loot_bag.gd")
const ToolScript := preload("res://scripts/gameplay/tool_item.gd")


func _bag(kind: String) -> Node:
	var b = LootScript.new()
	b.kind = kind
	return autofree(b)


func _bag_light() -> Node:
	var b = LootScript.new()
	b.kind = "jewelry"
	b.light = true
	return autofree(b)


func _tool(id: String) -> Node:
	var t = ToolScript.new()
	t.tool_id = id
	return autofree(t)


func test_masses_by_kind() -> void:
	assert_eq(ItemBody.mass_for(_bag("vault")), 6.0)
	assert_eq(ItemBody.mass_for(_bag_light()), 3.0)
	assert_eq(ItemBody.mass_for(_bag("drawer")), 3.0, "a cash drawer's bag is a light one")
	assert_eq(ItemBody.mass_for(_tool("drill")), 2.0)


func test_an_item_body_never_syncs_itself() -> void:
	var b := ItemBody.new()
	b.sync_self = false
	add_child_autofree(b)
	assert_eq(b.find_children("*", "MultiplayerSynchronizer").size(), 0)


func test_item_bodies_are_host_only_by_default() -> void:
	var b := ItemBody.new()
	assert_false(b.sync_self, "the carryable syncs its own transform")
	b.free()


func test_the_box_comes_from_the_model_bounds() -> void:
	var bag = _bag("vault")
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.6, 0.45, 0.4)
	mi.mesh = bm
	mi.position = Vector3(0, -0.025, 0)
	bag.add_child(mi)
	var box := ItemBody.shape_for(bag) as BoxShape3D
	assert_not_null(box)
	assert_almost_eq(box.size.x, 0.6, 0.01)
	assert_almost_eq(box.size.y, 0.45, 0.01)
	assert_almost_eq(ItemBody.bounds_for(bag).get_center().y, -0.025, 0.01, "centred on the model")


func test_no_model_falls_back_to_a_small_box() -> void:
	var box := ItemBody.shape_for(autofree(Node3D.new())) as BoxShape3D
	assert_eq(box.size, Vector3(0.5, 0.35, 0.35))


func test_make_builds_a_parked_body_for_an_item() -> void:
	var bag = _bag("vault")
	add_child(bag)
	bag.position = Vector3(1, 0.25, 2)
	var b := ItemBody.make(bag)
	assert_eq(b.item, bag)
	assert_eq(b.mass, 6.0)
	assert_true(b.parked, "items at their spot start asleep")
	assert_true(b.freeze)
	assert_true(b.at_rest())
	b.push(Vector3(6, 0, 0))
	assert_false(b.parked, "a push wakes it")
	assert_false(b.freeze)
	remove_child(bag)


# --- Rocking in place (#866) -------------------------------------------------------

func test_within_jitter() -> void:
	var a := Transform3D()
	assert_true(PhysBody.within_jitter(a, a.translated(Vector3(0.01, 0.01, 0))))
	assert_true(PhysBody.within_jitter(a, Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3.ZERO)), "a rock of 14 degrees")
	assert_false(PhysBody.within_jitter(a, a.translated(Vector3(0.2, 0, 0))), "moved on")
	assert_false(PhysBody.within_jitter(a, Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3.ZERO)), "toppled")


## A box seesawing on an edge (0.5 m/s, a quarter radian each way: what the
## jumped-off drill did in hot_drill 2 runs in 5) comes to rest and sleeps.
func test_a_body_rocking_in_place_comes_to_rest() -> void:
	var b := PhysBody.new()
	b.gravity_scale = 0.0
	b.sync_self = false
	add_child_autofree(b)
	b.freeze = false
	var dt := 1.0 / 60.0
	for i in 240:
		var tilt := 0.12 if (i / 6) % 2 == 0 else -0.12
		b.global_transform = Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(0, 0.03 + 0.005 * signf(tilt), 0))
		b.linear_velocity = Vector3(0, 0.5, 0)
		b.angular_velocity = Vector3(2.5, 0, 0)
		b._physics_process(dt)
		if b.freeze:
			break
	assert_true(b.at_rest(), "rocking on the spot is at rest")
	assert_true(b.freeze, "and it sleeps")


func test_a_body_sliding_on_is_not_at_rest() -> void:
	var b := PhysBody.new()
	b.gravity_scale = 0.0
	b.sync_self = false
	add_child_autofree(b)
	b.freeze = false
	for i in 120:
		b.global_transform = Transform3D(Basis(), Vector3(0.02 * i, 0, 0))
		b.linear_velocity = Vector3(1.2, 0, 0)
		b._physics_process(1.0 / 60.0)
	assert_false(b.at_rest(), "1.2 m/s across the floor")
	assert_false(b.freeze)


## Review (#866): woken after a jitter sleep, the watch starts over (not still
## from the first tick), and a body opted out (the steered gold cart) never
## counts rocking as rest.
func test_waking_restarts_the_jitter_watch() -> void:
	var b := ItemBody.new()
	b.gravity_scale = 0.0
	add_child_autofree(b)
	b.wake()
	b._anchor_t = 5.0
	b.wake()
	assert_eq(b._anchor_t, 0.0)
	assert_eq(b._anchor, b.global_transform)


func test_a_steered_body_opts_out() -> void:
	var b := PhysBody.new()
	b.gravity_scale = 0.0
	b.sync_self = false
	b.jitter_rest = false
	add_child_autofree(b)
	b.freeze = false
	for i in 120:
		b.global_transform = Transform3D(Basis(), Vector3.ZERO)
		b.linear_velocity = Vector3(1.0, 0, 0)  # pushed into a wall
		b._physics_process(1.0 / 60.0)
	assert_false(b.at_rest())
	var src: String = load("res://scripts/gameplay/gold_cart.gd").source_code
	assert_string_contains(src, "jitter_rest = false")
