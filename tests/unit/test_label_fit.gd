extends GutTest
## NPC labels near the camera (#343): the dizzy guard's "@#$%!" filled the view
## up close. LabelFit shrinks a label as the local camera gets near, so its
## on-screen size is capped; from FULL_AT out it's untouched.


func _shout() -> Label3D:
	var l := Label3D.new()
	l.font_size = 128  # the guard's label
	l.outline_size = 24
	l.text = "@#$%!"
	add_child_autofree(l)
	return l


func test_full_size_far_away() -> void:
	assert_eq(LabelFit.scale_for(LabelFit.FULL_AT), 1.0)
	assert_eq(LabelFit.scale_for(30.0), 1.0)


func test_smaller_up_close_but_never_gone() -> void:
	assert_lt(LabelFit.scale_for(2.0), LabelFit.scale_for(5.0))
	assert_eq(LabelFit.scale_for(0.0), LabelFit.MIN_SCALE)
	assert_gt(LabelFit.MIN_SCALE, 0.0)


func test_the_dizzy_shout_fits_up_close() -> void:
	var l := _shout()
	var font: Font = l.font if l.font != null else ThemeDB.fallback_font
	var width := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size
	assert_gt(width / 1.5, 1.0, "without a fit it's wider than the view is deep at 1.5 m (the bug)")
	for d: float in [1.0, 1.5, 2.5, 4.0]:
		# Its width over the distance (the tangent of its angular size): under 0.6,
		# about a third of a 75-degree view.
		assert_lt(width * LabelFit.scale_for(d) / d, 0.6, "at %.1f m" % d)


func test_fit_applies_from_the_camera() -> void:
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	var l := _shout()
	l.global_position = Vector3(0, 0, -2.0)
	LabelFit.fit(l)
	assert_almost_eq(l.scale.x, LabelFit.scale_for(2.0), 0.001)
	l.global_position = Vector3(0, 0, -20.0)
	LabelFit.fit(l)
	assert_eq(l.scale, Vector3.ONE)


func test_guard_and_civilian_labels_are_fitted() -> void:
	for p in ["res://scripts/gameplay/guard.gd", "res://scripts/gameplay/civilian.gd"]:
		assert_string_contains(FileAccess.get_file_as_string(p), "LabelFit.fit(_label", p)


## Review (#343): the cuff bar on a guard cuffing a teammate stays readable for
## the rescuer; fit() can be told to keep a label full size.
func test_fit_can_keep_full_size() -> void:
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	var l := _shout()
	l.global_position = Vector3(0, 0, -2.0)
	LabelFit.fit(l)
	LabelFit.fit(l, true)
	assert_eq(l.scale, Vector3.ONE)


## Review (#343): an empty label isn't touched each frame.
func test_empty_label_left_alone() -> void:
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	var l := _shout()
	l.text = ""
	l.global_position = Vector3(0, 0, -2.0)
	LabelFit.fit(l)
	assert_eq(l.scale, Vector3.ONE)


## Right overhead (a label 2.4 m up, eyes 1.6 m: 0.8 m away) it still fits.
func test_the_shout_fits_right_overhead() -> void:
	var l := _shout()
	var font: Font = l.font if l.font != null else ThemeDB.fallback_font
	var width := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size
	assert_lt(width * LabelFit.scale_for(0.8) / 0.8, 0.6)


func test_the_guard_keeps_the_cuff_bar_full_size() -> void:
	assert_string_contains(FileAccess.get_file_as_string("res://scripts/gameplay/guard.gd"), "LabelFit.fit(_label, holding() != 0)")
