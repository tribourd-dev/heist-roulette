extends GutTest
## Button names in prompts (Steam Deck checklist): tokens become the current
## binding, on keyboard/mouse or a gamepad.

const G := preload("res://scripts/ui/input_glyphs.gd")


func test_keyboard_labels_follow_the_bindings() -> void:
	assert_eq(G.label_for("interact", false), "E")
	assert_eq(G.label_for("drop", false), "G")
	assert_eq(G.label_for("skip", false), "F2")
	assert_eq(G.fill_with("Hold {interact} — open", false), "Hold E — open")


func test_rebinding_changes_the_label() -> void:
	var old := InputMap.action_get_events("interact")
	InputMap.action_erase_events("interact")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_F
	InputMap.action_add_event("interact", k)
	assert_eq(G.label_for("interact", false), "F")
	InputMap.action_erase_events("interact")
	for e in old:
		InputMap.action_add_event("interact", e)


func test_gamepad_labels() -> void:
	Settings._add_gamepad_defaults()
	assert_eq(G.label_for("interact", true), "X")
	assert_eq(G.label_for("jump", true), "A")
	assert_eq(G.label_for("take", true), "RB")
	assert_eq(G.label_for("move", true), "Left stick")
	assert_eq(G.fill_with("{interact} use · {drop} drop", true), "X use · B drop")


func test_text_without_tokens_is_untouched() -> void:
	assert_eq(G.fill_with("Secure some loot first", false), "Secure some loot first")
	assert_eq(G.fill_with("{unknown_thing}", false), "unknown_thing", "unknown actions show their name")


func test_device_switches_on_input() -> void:
	var g = G.new()
	add_child_autofree(g)
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_A
	b.pressed = true
	g._input(b)
	assert_true(g.gamepad)
	var k := InputEventKey.new()
	k.keycode = KEY_W
	g._input(k)
	assert_false(g.gamepad)
