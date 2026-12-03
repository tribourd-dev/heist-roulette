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


func test_mitts_replace_gloves() -> void:
	assert_true(_view.hands.has_gloves(), "two mitts built")
	var meshes := _view.hands.right.find_children("*", "MeshInstance3D", true, false)
	assert_false(meshes.is_empty())
	var mitt := (meshes[0] as MeshInstance3D).mesh
	# The toon kit's own mitt (#423), or the ball mitt when the kit isn't there; never the glove model (#332).
	var kit := FpHands.kit_mitt("round")
	if kit != null:
		assert_eq(mitt, kit, "the toon kit's mitt (#423)")
	else:
		assert_true(mitt is SphereMesh, "a cartoon mitt, not the glove model (#332)")


func test_bean_bodies_keep_the_ball_mitts() -> void:
	ToonKitSkin.enabled = false
	var h := FpHands.new()
	add_child_autofree(h)
	ToonKitSkin.enabled = true
	var meshes := h.right.find_children("*", "MeshInstance3D", true, false)
	assert_true((meshes[0] as MeshInstance3D).mesh is SphereMesh, "--bean-bodies: the ball mitts")


func test_empty_hands_show_both_mitts_low() -> void:
	_heist.item = null
	_view._process(1.0)
	assert_true(_view.hands.right.visible and _view.hands.left.visible, "both mitts, ready to punch")
	var r := _cam.to_local(_view.hands.right.global_position)
	var l := _cam.to_local(_view.hands.left.global_position)
	assert_lt(r.y, -0.05, "low in view")
	assert_gt(r.x, 0.03, "right on the right")
	assert_lt(l.x, -0.03, "left on the left")


func test_punch_moves_mitt_forward_then_back() -> void:
	_heist.item = null
	_view._process(1.0)
	var rest := _cam.to_local(_view.hands.right.global_position).z
	_view.hands.punch(true)
	for i in 9:  # 0.15 s
		_view._process(1.0 / 60.0)
	var out := _cam.to_local(_view.hands.right.global_position).z
	assert_lt(out, rest - 0.05, "the jab goes forward")
	for i in 20:  # past 0.4 s
		_view._process(1.0 / 60.0)
	assert_almost_eq(_cam.to_local(_view.hands.right.global_position).z, rest, 0.01, "and comes back")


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
	assert_true(_view.hands.right.visible and _view.hands.left.visible, "dropped: both mitts back at rest (#332)")


func test_a_gun_gets_its_support_hand_when_aimed() -> void:
	_carry("pistol")
	assert_true(_view.hands.right.visible, "a hand on the grip")
	assert_false(_view.hands.left.visible, "one-handed at rest")
	_view.aiming = true
	for i in 10:
		_view._process(0.05)
	assert_true(_view.hands.left.visible, "both hands on the sights")


func test_hands_stay_in_view_and_clear_of_the_crosshair() -> void:
	for fov: float in [60.0, 80.0, 110.0]:
		_cam.fov = fov
		for spec: String in ["drill", "laptop", "lockpicks", "bolt_cutters", "glass_cutter", "jammer", "keycard_cloner",
				"spreader", "emp", "smoke", "pistol", "pistol:aim", "taser", "bag", "crate", "cash_box"]:
			var it := _carry(spec.get_slice(":", 0))
			if spec.ends_with(":aim"):
				_view.aiming = true
				for i in 10:
					_view._process(0.05)
			for g: Node3D in [_view.hands.right, _view.hands.left]:
				if g.visible:
					_assert_clear(g, _view.transform * g.transform, "%s @%d %s" % [spec, fov, g.name])
			_view.aiming = false
			it.free()


## Every corner of glove `g` (placed by `to_view`, in camera space): inside the
## capsule, in front of the near plane, clear of the crosshair.
func _assert_clear(g: Node3D, to_cam: Transform3D, what: String) -> void:
	var model := g.get_node("Mitt") as MeshInstance3D
	var b := model.get_aabb()
	var t := to_cam * model.transform
	var nearest := INF
	for i in 8:
		var p: Vector3 = t * b.get_endpoint(i)
		assert_lt(p.length(), CAPSULE_RADIUS, "%s corner %d inside the capsule" % [what, i])
		assert_lt(p.z, -0.05, "%s in front of the near plane" % what)
		nearest = minf(nearest, rad_to_deg(atan2(Vector2(p.x, p.y).length(), -p.z)))
	assert_gt(nearest, 6.0, "%s stays clear of the crosshair" % what)


func test_the_left_glove_is_a_lit_mirror_image() -> void:
	var left := _view.hands.left
	var right := _view.hands.right
	assert_lt(left.transform.basis.determinant(), 0.0, "mirrored")
	assert_gt(right.transform.basis.determinant(), 0.0)
	for mi: MeshInstance3D in left.find_children("*", "MeshInstance3D", true, false):
		var mat := mi.material_override as BaseMaterial3D
		assert_eq(mat.cull_mode, BaseMaterial3D.CULL_BACK,
			"Godot flips mirrored winding itself: culling front faces would draw it inside out")


func test_hands_follow_the_item() -> void:
	_carry("pistol")
	var before := _view.hands.right.transform
	_view.kick()
	_view._process(0.016)
	assert_false(_view.hands.right.transform.is_equal_approx(before), "the kick moves the hand with the gun")
	var g := _view.hands.right
	assert_almost_eq(g.transform.basis.get_scale().y, 1.0, 0.001, "the mitt keeps its own size, whatever the item's")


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
	it.set("flying", true)  # as a client sees it: thrown_by is host-only, flying is synced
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
		assert_lt(ghost.rotation_degrees.x, -1.0, "with a forward turn")
	it.free()


func test_the_throw_stays_inside_the_capsule() -> void:
	# The throw's end pose, for the biggest items: a short push and a turn.
	for id: String in ["bag", "spreader", "laptop", "pistol"]:
		var it := _carry(id)
		var end := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-HeldView.THROW_TURN), 0, 0)),
			_view.position + HeldView.THROW_MOVE)
		for g: Node3D in [_view.hands.right, _view.hands.left]:
			if g.visible:
				_assert_clear(g, end * g.transform, "%s thrown %s" % [id, g.name])
		it.free()
