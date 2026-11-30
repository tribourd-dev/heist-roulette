extends GutTest
## First-person hands (#69): gloves hold what you carry (one hand, two hands,
## bags by the top, guns with a support hand when aimed), stay in view without
## covering the crosshair or poking through walls, jiggle while you use
## something, and leave with a drop or a throw instead of vanishing.

const ToolItem := preload("res://scripts/gameplay/tool_item.gd")
const LootBag := preload("res://scripts/gameplay/loot_bag.gd")
## player.tscn: walls stay at least this far from the camera.
const CAPSULE_RADIUS := 0.4


class FakeHeist:
	extends Node
	var item: Node = null

	func carried_item(_p: int):
		return item


var _heist: FakeHeist
var _cam: Camera3D
var _view: HeldView


func before_each() -> void:
	_heist = FakeHeist.new()
	add_child_autofree(_heist)
	_cam = Camera3D.new()
	add_child_autofree(_cam)
	_view = HeldView.new()
	_view.heist = _heist
	_view.peer = 1
	_cam.add_child(_view)


func _carry(id: String) -> Node:
	var it: Node
	if id in ["bag", "crate", "cash_box"]:
		var b := LootBag.new()
		b.kind = {"bag": "vault", "crate": "crate", "cash_box": "count"}[id]
		it = b
	else:
		var t := ToolItem.new()
		t.tool_id = id
		it = t
	add_child_autofree(it)
	_heist.item = it
	_view._process(1.0)
	_view._process(1.0)
	return it


func test_the_glove_model_is_there() -> void:
	assert_true(ItemModels.has_model(FpHands.GLOVE_ID))
	assert_true(_view.hands.has_gloves(), "two gloves built")
	assert_false(_view.hands.right.visible, "empty hands: no gloves")


func test_one_or_two_hands_by_item() -> void:
	var expect := {"lockpicks": false, "jammer": false, "drill": true, "bolt_cutters": true, "spreader": true,
		"bag": true, "crate": true, "cash_box": true}
	for id: String in expect:
		var it := _carry(id)
		assert_true(_view.hands.right.visible, "%s: right hand on it" % id)
		assert_eq(_view.hands.left.visible, expect[id], "%s: left hand %s" % [id, "too" if expect[id] else "free"])
		it.free()
	_heist.item = null
	_view._process(0.1)
	assert_false(_view.hands.right.visible, "dropped: hands gone")


func test_a_gun_gets_its_support_hand_when_aimed() -> void:
	_carry("pistol")
	assert_true(_view.hands.right.visible, "a hand on the grip")
	assert_false(_view.hands.left.visible, "one-handed at rest")
	_view.aiming = true
	for i in 10:
		_view._process(0.05)
	assert_true(_view.hands.left.visible, "both hands on the sights")


func test_hands_stay_in_view_and_clear_of_the_crosshair() -> void:
	for id: String in ["drill", "laptop", "lockpicks", "bolt_cutters", "glass_cutter", "jammer", "keycard_cloner",
			"spreader", "emp", "smoke", "pistol", "taser", "bag", "crate", "cash_box"]:
		var it := _carry(id)
		for g: Node3D in [_view.hands.right, _view.hands.left]:
			if not g.visible:
				continue
			var model: Node3D = g.get_node("Model")
			var b := ItemModels.bounds(model)
			var to_cam: Transform3D = _view.transform * g.transform * model.transform
			var nearest := INF
			for i in 8:
				var p: Vector3 = to_cam * b.get_endpoint(i)
				assert_lt(p.length(), CAPSULE_RADIUS, "%s %s corner %d inside the capsule" % [id, g.name, i])
				assert_lt(p.z, -0.05, "%s %s in front of the near plane" % [id, g.name])
				nearest = minf(nearest, rad_to_deg(atan2(Vector2(p.x, p.y).length(), -p.z)))
			assert_gt(nearest, 6.0, "%s %s stays clear of the crosshair" % [id, g.name])
		it.free()


func test_hands_follow_the_item() -> void:
	_carry("pistol")
	var before := _view.hands.right.transform
	_view.kick()
	_view._process(0.016)
	assert_false(_view.hands.right.transform.is_equal_approx(before), "the kick moves the hand with the gun")
	var g := _view.hands.right
	assert_almost_eq(g.transform.basis.get_scale().y, FpHands.GLOVE_LEN / ItemModels.bounds(g.get_node("Model")).size.y,
		0.001, "the glove keeps its own size, whatever the item's")


func test_use_jiggle() -> void:
	assert_eq(HeldView.use_shake(0.0), Vector3.ZERO, "still when not using")
	assert_ne(HeldView.use_shake(0.37), Vector3.ZERO, "shakes while holding E")
	assert_lte(HeldView.use_shake(0.37).length(), HeldView.USE_SHAKE * 2.0, "a small shake")
	_carry("drill")
	var rest := _view.position
	_view.using = true
	_view._process(0.1)
	assert_ne(_view.position, rest, "using something jiggles the hands")


func test_a_drop_lowers_the_hands_out_of_view() -> void:
	var it := _carry("drill")
	_heist.item = null
	_view._process(0.016)
	var ghost := _cam.get_node_or_null("Release") as Node3D
	assert_not_null(ghost, "a copy of the item and hands animates out")
	if ghost == null:
		return
	var start := ghost.position
	await wait_seconds(HeldView.RELEASE_TIME * 0.6)
	if is_instance_valid(ghost):
		assert_lt(ghost.position.y, start.y, "dropped: it goes down")
	await wait_seconds(HeldView.RELEASE_TIME)
	assert_false(is_instance_valid(ghost), "and is gone")
	it.free()


func test_a_throw_flicks_forward() -> void:
	var it := _carry("emp")
	it.set("flying", true)
	it.set("thrown_by", 1)
	_heist.item = null
	_view._process(0.016)
	var ghost := _cam.get_node_or_null("Release") as Node3D
	assert_not_null(ghost)
	if ghost == null:
		return
	var start := ghost.position
	await wait_seconds(HeldView.RELEASE_TIME * 0.6)
	if is_instance_valid(ghost):
		assert_lt(ghost.position.z, start.z, "thrown: it flicks forward")
