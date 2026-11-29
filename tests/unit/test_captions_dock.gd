extends GutTest
## K12: captions dock at the top while a menu or the results screen is up, so
## they never cover its buttons; at the bottom while playing.


func test_dock_top_and_back() -> void:
	var c := Captions.new()
	add_child_autofree(c)
	assert_false(c.is_docked_top, "bottom while playing")
	assert_eq(c.anchor_top, 1.0)
	c.dock_top(true)
	assert_true(c.is_docked_top)
	assert_eq(c.anchor_top, 0.0, "anchored to the top edge")
	assert_gt(c.offset_top, 0.0)
	c.dock_top(false)
	assert_eq(c.anchor_top, 1.0)
	assert_lt(c.offset_bottom, 0.0)
