extends GutTest
## Long holds blind you to patrols (#379): while you hold an interaction,
## guards close by and walking towards you show as arrows at the screen's edge,
## and a hold stops advancing while a guard near you is warning (progress kept
## while you keep holding).


func test_a_guard_coming_from_behind_is_shown() -> void:
	var me := Vector3.ZERO
	var g := Vector3(0, 0, 4)  # behind me (I face -z)
	var facing_me := atan2(-(me - g).x, -(me - g).z)  # yaw so his forward (-z) points at me
	assert_true(HoldWatch.coming(g, facing_me, me), "4 m behind, walking at me")
	assert_false(HoldWatch.coming(g, facing_me + PI, me), "walking away")
	assert_false(HoldWatch.coming(Vector3(0, 0, 9), facing_me, me), "too far to matter")
	assert_false(HoldWatch.coming(Vector3(0, 4, 4), facing_me, me), "another floor")


func test_the_arrow_points_where_he_is() -> void:
	var me := Vector3.ZERO
	assert_almost_eq(absf(HoldWatch.cue_angle(me, 0.0, Vector3(0, 0, 4))), PI, 0.01, "behind")
	assert_almost_eq(HoldWatch.cue_angle(me, 0.0, Vector3(0, 0, -4)), 0.0, 0.01, "ahead")
	assert_almost_eq(HoldWatch.cue_angle(me, 0.0, Vector3(4, 0, 0)), PI / 2.0, 0.01, "to my right")
	assert_almost_eq(HoldWatch.cue_angle(me, 0.0, Vector3(-4, 0, 0)), -PI / 2.0, 0.01, "to my left")


func test_a_warning_nearby_pauses_a_hold() -> void:
	var me := Vector3.ZERO
	assert_true(HoldWatch.warned_near(me, [{"pos": Vector3(3, 0, 0), "warning": 0.2}]))
	assert_false(HoldWatch.warned_near(me, [{"pos": Vector3(3, 0, 0), "warning": 0.0}]), "no warning")
	assert_false(HoldWatch.warned_near(me, [{"pos": Vector3(30, 0, 0), "warning": 0.9}]), "a guard warning someone far away")


func test_the_player_uses_it() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/gameplay/player.gd")
	assert_string_contains(src, "HoldWatch.")
	assert_string_contains(src, "hold_cues")


## Review (#379): an idle guard turning on the spot isn't "coming".
func test_only_a_guard_moving_at_you() -> void:
	assert_true(HoldWatch.approaching(Vector3(0, 0, 4), Vector3(0, 0, 4.1), Vector3.ZERO), "he moved closer")
	assert_false(HoldWatch.approaching(Vector3(0, 0, 4), Vector3(0, 0, 4), Vector3.ZERO), "standing still")
	assert_false(HoldWatch.approaching(Vector3(0, 0, 4.1), Vector3(0, 0, 4), Vector3.ZERO), "moving away")
