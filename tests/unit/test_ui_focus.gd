extends GutTest
## Phase 10: menus are usable with a gamepad: the first usable button takes focus.


func test_first_button_skips_hidden_and_disabled() -> void:
	var root := VBoxContainer.new()
	add_child_autofree(root)
	var hidden := Button.new()
	hidden.visible = false
	var off := Button.new()
	off.disabled = true
	var ok := Button.new()
	ok.text = "Host game"
	for b in [hidden, off, ok]:
		root.add_child(b)
	assert_eq(UiFocus.first_button(root), ok)


func test_focus_first_grabs_focus() -> void:
	var root := VBoxContainer.new()
	add_child_autofree(root)
	var b := Button.new()
	root.add_child(b)
	UiFocus.focus_first(root)
	await get_tree().process_frame
	assert_true(b.has_focus())


func test_results_screen_focuses_a_button_for_the_pad() -> void:
	var rs: ResultsScreen = load("res://scenes/ui/results_screen.tscn").instantiate()
	add_child_autofree(rs)
	rs.show_result(true, true)
	await get_tree().process_frame
	var f := get_viewport().gui_get_focus_owner()
	assert_true(f is Button, "a button has focus (got %s)" % f)


func test_settings_menu_focuses_on_open() -> void:
	var sm = load("res://scenes/ui/settings_menu.tscn").instantiate()
	add_child_autofree(sm)
	sm.open()
	await get_tree().process_frame
	assert_true(get_viewport().gui_get_focus_owner() is Control and sm.is_ancestor_of(get_viewport().gui_get_focus_owner()))
