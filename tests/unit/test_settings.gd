extends GutTest
## Settings (#93): defaults, limits, saving in the profile, live apply (buses,
## bindings), gamepad defaults and the look math.

const ProfileScript := preload("res://scripts/autoload/profile.gd")
const SettingsScript := preload("res://scripts/autoload/settings.gd")

var path := ""
var profile
var settings


func before_each() -> void:
	path = "user://test_settings_%d.json" % randi()
	profile = ProfileScript.new()
	profile.path = path
	add_child_autofree(profile)
	profile.load_profile(path)
	settings = SettingsScript.new()
	settings.profile = profile
	add_child_autofree(settings)


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	settings.reset_controls()  # leave the real InputMap as we found it


func test_defaults_when_profile_has_none() -> void:
	assert_eq(settings.get_value("fov"), 80.0)
	assert_eq(settings.get_value("mouse_sensitivity"), 1.0)
	assert_eq(settings.get_value("voice_mode"), "push_to_talk")
	assert_eq(settings.get_value("window_mode"), "windowed")


func test_values_are_clamped_and_typed() -> void:
	settings.set_value("fov", 200)
	assert_eq(settings.get_value("fov"), 110.0)
	settings.set_value("mouse_sensitivity", -3)
	assert_eq(settings.get_value("mouse_sensitivity"), 0.1)
	settings.set_value("master", 7)
	assert_eq(settings.get_value("master"), 1.0)
	settings.set_value("max_fps", 77)
	assert_eq(settings.get_value("max_fps"), 0, "not an offered cap: unlimited")
	settings.set_value("voice_mode", "shouting")
	assert_eq(settings.get_value("voice_mode"), "push_to_talk")


func test_unknown_setting_is_ignored() -> void:
	settings.set_value("no_such_setting", 3)
	assert_false(profile.data.get("settings", {}).has("no_such_setting"))


func test_set_value_saves_to_profile_and_reloads() -> void:
	settings.set_value("fov", 95)
	settings.set_value("invert_y", true)
	var again = ProfileScript.new()
	again.path = path
	add_child_autofree(again)
	again.load_profile(path)
	var s2 = SettingsScript.new()
	s2.profile = again
	add_child_autofree(s2)
	assert_eq(s2.get_value("fov"), 95.0)
	assert_true(s2.get_value("invert_y"))


func test_volume_applies_to_bus() -> void:
	settings.set_value("music", 0.5)
	var bus := AudioServer.get_bus_index("Music")
	assert_gt(bus, 0, "the Music bus exists")
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), linear_to_db(0.5), 0.01)
	settings.set_value("music", 0.0)
	assert_true(AudioServer.is_bus_mute(bus), "0 mutes rather than -inf dB")


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _has_key(action: String, code: Key) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and e.physical_keycode == code:
			return true
	return false


func _has_joypad(action: String) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton or e is InputEventJoypadMotion:
			return true
	return false


func test_rebind_replaces_keyboard_keeps_gamepad() -> void:
	settings.rebind("jump", _key(KEY_J))
	assert_true(_has_key("jump", KEY_J))
	assert_false(_has_key("jump", KEY_SPACE), "the old key is gone")
	assert_true(_has_joypad("jump"), "the gamepad button stays")


func test_bindings_survive_reload() -> void:
	settings.rebind("interact", _key(KEY_F))
	settings.apply_bindings({})  # forget it in the InputMap only...
	assert_false(_has_key("interact", KEY_F))
	var s2 = SettingsScript.new()
	s2.profile = profile
	add_child_autofree(s2)  # ...and a fresh Settings applies the saved binding
	assert_true(_has_key("interact", KEY_F))


func test_reset_controls_restores_defaults() -> void:
	settings.rebind("jump", _key(KEY_J))
	settings.reset_controls()
	assert_true(_has_key("jump", KEY_SPACE))
	assert_false(_has_key("jump", KEY_J))
	assert_eq(profile.data.settings.bindings, {})


func test_event_round_trips_through_a_dictionary() -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_RIGHT
	for e in [_key(KEY_Q), mb]:
		var back: InputEvent = SettingsScript.dict_to_event(SettingsScript.event_to_dict(e))
		assert_true(back.is_match(e), "%s survives" % e)


func test_every_gameplay_action_has_a_gamepad_event() -> void:
	for action in SettingsScript.REBINDABLE:
		assert_true(_has_joypad(action), "%s works on a controller" % action)
	for action in ["look_left", "look_right", "look_up", "look_down"]:
		assert_true(InputMap.has_action(action) and _has_joypad(action), action)


func test_look_delta_scales_and_inverts() -> void:
	var d: Vector2 = SettingsScript.look_delta(Vector2(10, 4), 2.0, false)
	assert_almost_eq(d.x, -10 * SettingsScript.BASE_MOUSE * 2.0, 0.00001, "yaw: right turns right")
	assert_almost_eq(d.y, -4 * SettingsScript.BASE_MOUSE * 2.0, 0.00001, "pitch: down looks down")
	assert_almost_eq(SettingsScript.look_delta(Vector2(0, 4), 1.0, true).y, 4 * SettingsScript.BASE_MOUSE, 0.00001, "inverted")


func test_stick_look_scales_with_time_and_sensitivity() -> void:
	var d: Vector2 = SettingsScript.stick_look(Vector2(1, 0), 1.0, false, 0.5)
	assert_almost_eq(d.x, -SettingsScript.BASE_STICK * 0.5, 0.0001)
	assert_eq(SettingsScript.stick_look(Vector2.ZERO, 3.0, false, 1.0), Vector2.ZERO)


func test_settings_menu_builds_every_section() -> void:
	var menu: SettingsMenu = preload("res://scenes/ui/settings_menu.tscn").instantiate()
	add_child_autofree(menu)
	assert_eq(menu.tab_count(), 6, "Graphics, Audio, Controls, Voice, Accessibility, Privacy")
	for action in SettingsScript.REBINDABLE:
		assert_not_null(menu.rebind_button(action), "%s can be rebound" % action)
	menu.open()
	assert_eq(menu.rebind_button("jump").text, SettingsScript.binding_text("jump"))


func test_binding_text_is_readable() -> void:
	var text: String = SettingsScript.binding_text("jump")
	assert_false("Physical" in text, "no Godot-internal wording: %s" % text)
	assert_string_contains(text, "Space")
