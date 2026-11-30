extends GutTest
## First impression (captions): the same caption arriving again within
## Captions.MERGE_TIME is one line with a ×N count, not a stack of copies.


func _captions() -> Captions:
	var c := Captions.new()
	add_child_autofree(c)
	return c


func test_identical_captions_merge_with_a_count() -> void:
	var c := _captions()
	for i in 3:
		c.add_line("Guard: Intruders!")
	assert_eq(c.line_texts(), ["Guard: Intruders! ×3"])


func test_a_merged_caption_stays_up_for_the_full_time() -> void:
	var c := _captions()
	c.add_line("Guard: Intruders!")
	c._lines[0].t -= 1.0
	c.add_line("Guard: Intruders!")
	assert_almost_eq(float(c._lines[0].t), Captions.SHOW_TIME, 0.001, "the latest arrival restarts its timer")


func test_the_same_caption_later_is_a_new_line() -> void:
	var c := _captions()
	c.add_line("Guard: Intruders!")
	c._lines[0].t -= Captions.MERGE_TIME + 0.1
	c.add_line("Guard: Intruders!")
	assert_eq(c.line_texts(), ["Guard: Intruders!", "Guard: Intruders!"])


func test_different_captions_still_stack() -> void:
	var c := _captions()
	c.add_line("Guard: Intruders!")
	c.add_line("[Alarm blaring]")
	c.add_line("Guard: Intruders!")
	assert_eq(c.line_texts(), ["[Alarm blaring]", "Guard: Intruders! ×2"], "the merged line is the newest")
	c.dock_top(true)
	c.add_line("[Vault door grinds open]")
	assert_eq(c.line_texts(), ["Guard: Intruders! ×2", "[Vault door grinds open]"], "the trim drops the oldest")


func test_counted() -> void:
	assert_eq(Captions.counted("[Handcuffs click]", 1), "[Handcuffs click]")
	assert_eq(Captions.counted("[Handcuffs click]", 4), "[Handcuffs click] ×4")


func test_docked_over_the_results_keeps_two_lines() -> void:
	var c := _captions()
	for i in 3:
		c.add_line("[Line %d]" % i)
	c.dock_top(true)
	assert_eq(c.line_texts(), ["[Line 1]", "[Line 2]"], "the oldest goes")
	c.add_line("[Line 3]")
	assert_eq(c.line_texts(), ["[Line 2]", "[Line 3]"])
