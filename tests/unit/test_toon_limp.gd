extends GutTest
## ToonLimp (#409): the floppy limbs of a limp body. They trail behind a body
## that flies, settle back into the knocked-out pose, and never fly off.


func _with_vel(parts: Dictionary) -> Dictionary:
	var out := {}
	for k: String in parts:
		out[k] = {"offset": parts[k].offset, "vel": Vector3.ZERO}
	return out


func test_limbs_lag_behind_a_moving_body() -> void:
	var p := ToonLimp.rest_offsets()
	var s := ToonLimp.step(_with_vel(p), Vector3(8, 0, 0), Vector3.UP, 0.05)
	assert_lt(s.head.offset.x, p.head.offset.x, "the head trails the way the body flies")


func test_limbs_settle_back_to_the_limp_pose() -> void:
	var s := _with_vel(ToonLimp.rest_offsets())
	s.mitt_l.offset += Vector3(0.5, 0.5, 0)
	for i in 240:
		s = ToonLimp.step(s, Vector3.ZERO, Vector3.UP, 1.0 / 60.0)
	assert_almost_eq(s.mitt_l.offset, ToonLimp.rest_offsets().mitt_l.offset, Vector3.ONE * 0.02)


func test_limbs_never_fly_off() -> void:
	var s := _with_vel(ToonLimp.rest_offsets())
	for i in 120:
		s = ToonLimp.step(s, Vector3(0, 40, 30), Vector3.RIGHT, 1.0 / 60.0)
	for k: String in s:
		assert_lt(s[k].offset.length(), 1.2 + 0.001, "%s stays attached" % k)


func test_the_pose_turns_with_the_body() -> void:
	var s := _with_vel(ToonLimp.rest_offsets())
	var turn := Quaternion(Vector3.RIGHT, -PI / 2.0)  # stood up: the head end points up
	for i in 240:
		s = ToonLimp.step(s, Vector3.ZERO, turn * Vector3.UP, 1.0 / 60.0, turn)
	assert_gt(s.head.offset.y, 0.6, "the head is on top")
	assert_lt(s.foot_l.offset.y, -0.4, "the feet hang below")


func test_the_rest_pose_is_the_ko_pose() -> void:
	var ko := ToonBody.pose_targets("ko", 0.0)
	var r := ToonLimp.rest_offsets()
	assert_almost_eq(r.head.offset, (ko.head.pos as Vector3) - (ko.body.pos as Vector3), Vector3.ONE * 0.001)
	assert_eq(r.size(), 5, "head, two mitts, two feet")
