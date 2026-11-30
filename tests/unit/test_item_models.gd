extends GutTest
## Generated item models (#262): every listed model loads on the shared palette,
## tools and bags use them, and the held view shows what you carry without
## covering the crosshair or poking out of your capsule.

const ToolItem := preload("res://scripts/gameplay/tool_item.gd")
const LootBag := preload("res://scripts/gameplay/loot_bag.gd")
## player.tscn: walls stay at least this far from the camera (it sits on the capsule axis).
const CAPSULE_RADIUS := 0.4


## Stands in for heist.gd: just carried_item().
class FakeHeist:
	extends Node
	var item: Node = null

	func carried_item(_peer: int):
		return item


func test_every_listed_model_loads_on_the_palette() -> void:
	for id: String in ItemModels.FILES:
		assert_true(ItemModels.has_model(id), "%s has a model file" % id)
		var m := ItemModels.make(id)
		assert_not_null(m, id)
		if m == null:
			continue
		var meshes := m.find_children("*", "MeshInstance3D", true, false)
		assert_gt(meshes.size(), 0, "%s has a mesh" % id)
		for mi: MeshInstance3D in meshes:
			if id in ItemModels.OWN_TEXTURE:  # CC0 downloads keep their colour map (#267)
				var own := mi.material_override as StandardMaterial3D
				assert_ne(own, ItemModels.PALETTE, "%s: its own copy" % id)
				assert_ne(own.albedo_texture, ItemModels.PALETTE.albedo_texture, "%s: its own colours" % id)
			else:
				assert_eq(mi.material_override, ItemModels.PALETTE, "%s uses mat_palette" % id)
		var box := ItemModels.bounds(m)
		assert_almost_eq(box.position.y, 0.0, 0.01, "%s: pivot at the bottom" % id)
		if not id in ItemModels.OBSTACLES:  # obstacle models are fitted to their box
			assert_lt(maxf(box.size.x, maxf(box.size.y, box.size.z)), 1.0, "%s: real-world size" % id)
		m.free()


func test_models_rest_on_their_surface() -> void:
	# A tool's origin is ~0.2 m above the rack top and 0.25 m above a floor; loot's 0.25 m.
	for id: String in ["drill", "laptop", "lockpicks", "bolt_cutters", "glass_cutter", "jammer",
			"keycard_cloner", "spreader", "emp", "smoke"]:
		var t := ToolItem.new()
		t.tool_id = id
		add_child_autofree(t)
		var m: Node3D = t.get_node("Model")
		var bottom := m.position.y + ItemModels.bounds(m).position.y
		assert_almost_eq(bottom, -ItemModels.TOOL_SEAT, 0.005, "%s rests on the rack/floor" % id)
		var c := ItemModels.bounds(m).get_center() + m.position
		assert_almost_eq(Vector2(c.x, c.z), Vector2.ZERO, Vector2(0.005, 0.005), "%s centred over the item" % id)
	for k: String in ["vault", "crate", "count"]:
		var b := LootBag.new()
		b.kind = k
		add_child_autofree(b)
		var m: Node3D = b.get_node("Model")
		assert_almost_eq(m.position.y + ItemModels.bounds(m).position.y, -ItemModels.LOOT_SEAT, 0.005,
				"%s loot rests on the floor" % k)


func test_a_spent_consumable_is_hidden_and_cannot_be_picked_up() -> void:
	for id: String in ["emp", "smoke"]:
		var t := ToolItem.new()
		t.tool_id = id
		add_child_autofree(t)
		assert_not_null(t.get_node_or_null("Model"), id)
		t.charges = 0  # what _on_landed does after a throw
		t._process(0.016)
		assert_false(t.visible, "%s: spent, gone from view" % id)
		assert_false(t.is_pickable(), "%s: spent, can't be picked up" % id)
		t.reset()
		assert_true(t.visible, "%s: back after Play again" % id)


func test_no_model_means_null() -> void:
	assert_false(ItemModels.has_model("no_such_item"))
	assert_null(ItemModels.make("no_such_item"))


func test_tool_uses_its_model_and_keeps_the_box_without_one() -> void:
	var drill := ToolItem.new()
	drill.tool_id = "drill"
	add_child_autofree(drill)
	assert_not_null(drill.get_node_or_null("Model"), "drill: model")
	for id: String in Tools.DEFS:  # every tool has one now (#262, #265, #267)
		assert_true(ItemModels.has_model(id), "%s has a model" % id)


func test_bags_light_and_heavy_differ() -> void:
	var heavy := LootBag.new()
	var light := LootBag.new()
	light.light = true
	assert_eq(heavy.model_id(), "bag")
	assert_eq(light.model_id(), "bag_light")
	add_child_autofree(heavy)
	add_child_autofree(light)
	var hb := ItemModels.bounds(heavy.get_node("Model"))
	var lb := ItemModels.bounds(light.get_node("Model"))
	assert_lt(lb.size.length(), hb.size.length() * 0.8, "jewelry bag is visibly smaller")


func test_a_skin_is_a_solid_finish_on_a_model_and_comes_off_cleanly() -> void:
	var drill := ToolItem.new()
	drill.tool_id = "drill"
	add_child_autofree(drill)
	var mat := drill.model_material() as StandardMaterial3D
	var palette_tex := mat.albedo_texture
	assert_not_null(palette_tex, "palette texture on the model")
	drill.apply_skin({"tool": "drill", "color": Color(1, 0.78, 0.25), "metal": 1.0})
	assert_null(mat.albedo_texture, "skinned: one solid colour, not a tint over the swatches")
	assert_eq(mat.albedo_color, Color(1, 0.78, 0.25))
	assert_lt(mat.roughness, 0.5, "a metal skin is shiny")
	drill.apply_skin({})
	assert_eq(mat.albedo_texture, palette_tex, "unskinned: the palette is back")
	assert_eq(mat.albedo_color, Color.WHITE)
	assert_eq(mat.metallic, 0.0)


func test_a_model_that_fails_to_load_is_tried_once() -> void:
	var had: bool = ItemModels._scenes.has("drill")
	var before = ItemModels._scenes.get("drill")
	ItemModels._scenes["drill"] = null  # as after a failed load (a Git LFS pointer)
	assert_false(ItemModels.has_model("drill"))
	assert_null(ItemModels.make("drill"))
	if had:
		ItemModels._scenes["drill"] = before
	else:
		ItemModels._scenes.erase("drill")
	assert_true(ItemModels.has_model("drill"))


func test_each_loot_kind_has_its_look() -> void:
	for k: String in ["vault", "drawer", "safe", "cage", "petty"]:
		var b := LootBag.new()
		b.kind = k
		assert_eq(b.model_id(), "bag", k)
		b.free()
	var expect := {"crate": "crate", "count": "cash_box"}
	for k: String in expect:
		var b := LootBag.new()
		b.kind = k
		assert_eq(b.model_id(), expect[k], k)
		add_child_autofree(b)
		assert_not_null(b.get_node_or_null("Model"), "%s has its model" % k)
	var other := LootBag.new()
	other.kind = "something_new"
	assert_eq(other.model_id(), "", "an unknown kind keeps the box")
	add_child_autofree(other)
	assert_null(other.get_node_or_null("Model"))


func test_job_tag_sits_above_the_dollar_tag() -> void:
	var bag := LootBag.new()
	bag.job = true
	add_child_autofree(bag)
	var job: Label3D = bag.get_node("JobTag")
	for c in bag.get_children():
		if c is Label3D and c != job:
			assert_gt(job.position.y, c.position.y + 0.2, "JOB clear of $")


func test_held_item_stays_on_screen_at_every_fov() -> void:
	var heist := FakeHeist.new()
	add_child_autofree(heist)
	var cam := Camera3D.new()
	add_child_autofree(cam)
	var view := HeldView.new()
	view.heist = heist
	view.peer = 1
	cam.add_child(view)
	var tool := ToolItem.new()
	tool.tool_id = "bolt_cutters"  # the longest
	add_child_autofree(tool)
	heist.item = tool
	for fov: float in [60.0, 80.0, 110.0]:
		cam.fov = fov
		view._process(1.0)
		view._process(1.0)
		var c := view.position
		var off_centre := rad_to_deg(atan2(-c.y, -c.z))
		assert_lt(off_centre, fov / 2.0 - 5.0, "fov %d: the item's centre is on screen" % fov)
		_assert_clear_of_view(view, "bolt_cutters @%d" % fov)


func test_held_view_shows_what_you_carry() -> void:
	var heist := FakeHeist.new()
	add_child_autofree(heist)
	var cam := Camera3D.new()
	add_child_autofree(cam)
	var view := HeldView.new()
	view.heist = heist
	view.peer = 1
	cam.add_child(view)
	await wait_process_frames(2)
	assert_eq(view.shown(), "", "empty hands")

	for id: String in ["drill", "laptop", "lockpicks", "bolt_cutters", "glass_cutter", "jammer",
			"keycard_cloner", "spreader", "emp", "smoke"]:
		var tool := ToolItem.new()
		tool.tool_id = id
		add_child(tool)  # builds its model and material
		heist.item = tool
		view._process(1.0)  # past the raise
		view._process(1.0)
		assert_eq(view.shown(), id)
		_assert_clear_of_view(view, id)
		var held_mesh: MeshInstance3D = view.find_children("*", "MeshInstance3D", true, false)[-1]
		assert_eq(held_mesh.material_override, tool.model_material(), "%s: shares the tool's (skinnable) material" % id)
		tool.free()

	var bag := LootBag.new()
	heist.item = bag
	view._process(1.0)
	assert_eq(view.shown(), "bag")
	bag.free()
	heist.item = null
	view._process(0.1)
	assert_eq(view.shown(), "", "dropped")


## Every corner of the held model, in camera space: inside the capsule (never
## through a wall) and right of / below the screen centre (never over the crosshair).
func _assert_clear_of_view(view: HeldView, id: String) -> void:
	var holder: Node3D = view.get_child(view.get_child_count() - 1)
	var model: Node3D = holder.get_child(0)
	var box := ItemModels.bounds(model)
	var to_cam: Transform3D = view.transform * holder.transform * model.transform
	var nearest_centre := INF
	for i in 8:
		var p: Vector3 = to_cam * box.get_endpoint(i)
		assert_lt(p.length(), CAPSULE_RADIUS, "%s corner %d inside the capsule" % [id, i])
		assert_lt(p.z, -0.05, "%s in front of the near plane" % id)
		# angle from the view centre
		nearest_centre = minf(nearest_centre, rad_to_deg(atan2(Vector2(p.x, p.y).length(), -p.z)))
		assert_true(p.x > 0.0 or p.y < 0.0, "%s corner %d right of or below the centre" % [id, i])
	assert_gt(nearest_centre, 8.0, "%s stays 8 degrees clear of the crosshair" % id)
