extends GutTest
## Advanced training (#232): its own button in the main menu, next to Tutorial.


func test_menu_has_advanced_training() -> void:
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	add_child_autofree(menu)
	await wait_process_frames(1)
	var found: Button = null
	for b in menu.find_children("*", "Button", true, false):
		if b.text == "Advanced training":
			found = b
	assert_not_null(found, "the button is there")
	assert_true(found.pressed.is_connected(menu.start_advanced_training), "and starts Part 3")
	assert_string_contains(found.tooltip_text, "tapes")
