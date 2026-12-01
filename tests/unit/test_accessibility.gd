extends GutTest
## Accessibility (#94): UI scale, colour-blind palette, hold-to-toggle, captions,
## and colour never being the only signal.

const ProfileScript := preload("res://scripts/autoload/profile.gd")
const SettingsScript := preload("res://scripts/autoload/settings.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")
const RoleCardScript := preload("res://scripts/ui/role_card.gd")

var path := ""
var settings


func before_each() -> void:
	path = "user://test_a11y_%d.json" % randi()
	var profile = ProfileScript.new()
	profile.path = path
	add_child_autofree(profile)
	profile.load_profile(path)
	settings = SettingsScript.new()
	settings.profile = profile
	add_child_autofree(settings)


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	get_tree().root.content_scale_factor = 1.0


func test_new_settings_defaults_and_limits() -> void:
	assert_eq(settings.get_value("ui_scale"), 1.0)
	assert_false(settings.get_value("colorblind"))
	assert_false(settings.get_value("hold_to_toggle"))
	assert_false(settings.get_value("easy_timing"), "Easier timing is off by default (#279)")
	assert_true(settings.get_value("captions"))
	settings.set_value("ui_scale", 9)
	assert_eq(settings.get_value("ui_scale"), 1.5)
	settings.set_value("ui_scale", 0.1)
	assert_eq(settings.get_value("ui_scale"), 0.75)


func test_ui_scale_applies_to_the_window_content() -> void:
	settings.set_value("ui_scale", 1.25)
	assert_almost_eq(get_tree().root.content_scale_factor, 1.25, 0.001)


# --- Palette ----------------------------------------------------------------------------

func test_palette_normal_colours_by_default() -> void:
	assert_eq(Palette.loyal(false), RoleCardScript.COLOR_LOYAL)
	assert_eq(Palette.chaos(false), RoleCardScript.COLOR_CHAOS)
	assert_eq(Palette.danger(false), RoleCardScript.COLOR_SABOTEUR)
	assert_eq(Palette.good(false), ResultsScreen.GREEN)


func test_colourblind_palette_avoids_red_green() -> void:
	# Okabe-Ito: blue for good/loyal, vermillion for danger, yellow for chaos.
	var good: Color = Palette.good(true)
	var danger: Color = Palette.danger(true)
	assert_gt(good.b, good.g, "good leans blue, not green")
	assert_gt(danger.r, danger.g * 1.5, "danger stays clearly warm")
	assert_gt(absf(good.b - danger.b), 0.4, "good and danger differ in the blue channel, which deuteranopes see")
	assert_ne(Palette.loyal(true), Palette.chaos(true))


func test_role_card_names_the_objective_type_not_just_its_colour() -> void:
	assert_eq(RoleCardScript.card_for("crew", "vault_cracker").type_label, "LOYAL")
	assert_eq(RoleCardScript.card_for("crew", "alarm_raiser").type_label, "CHAOS")
	assert_eq(RoleCardScript.card_for("saboteur", "").type_label, "")
	var corner := RoleCardScript.secret_lines("crew", "alarm_raiser", PackedStringArray())
	assert_eq(corner[0], "YOUR OBJECTIVE (CHAOS)")


# --- Hold to toggle -----------------------------------------------------------------------

func test_toggle_hold_flips_on_each_press() -> void:
	assert_true(PlayerScript.toggle_hold(false, true), "first press: holding")
	assert_true(PlayerScript.toggle_hold(true, false), "no press: still holding")
	assert_false(PlayerScript.toggle_hold(true, true), "second press: let go")
	assert_false(PlayerScript.toggle_hold(false, false))


# --- Captions ------------------------------------------------------------------------------

func _snap(over := {}) -> Dictionary:
	var s := {"state": 1, "vault_open": false, "cameras_on": true, "cuffed": 0, "time_left": 90.0}
	s.merge(over, true)
	return s


func test_captions_for_state_changes() -> void:
	assert_eq(Captions.cues(_snap(), _snap({"state": 2})), ["[Alarm blaring]"])
	assert_eq(Captions.cues(_snap(), _snap({"vault_open": true})), ["[Vault door grinds open]"])
	assert_eq(Captions.cues(_snap(), _snap({"cameras_on": false})), ["[Cameras power down]"])
	assert_eq(Captions.cues(_snap({"cameras_on": false}), _snap()), ["[Cameras hum back on]"])
	assert_eq(Captions.cues(_snap(), _snap({"cuffed": 1})), ["[Handcuffs click]"])
	assert_eq(Captions.cues(_snap({"state": 2, "time_left": 16.0}), _snap({"state": 2, "time_left": 14.0})), ["[Sirens getting closer]"])
	assert_eq(Captions.cues(_snap({"state": 2}), _snap({"state": 3})), ["[Van doors slam, engine roars]"])
	assert_eq(Captions.cues(_snap({"state": 2}), _snap({"state": 4})), ["[Police sirens all around]"])


func test_no_captions_when_nothing_changed() -> void:
	assert_eq(Captions.cues(_snap(), _snap()), [])
	assert_eq(Captions.cues(_snap({"state": 2, "time_left": 40.0}), _snap({"state": 2, "time_left": 39.0})), [])


func test_captions_node_shows_lines_and_caps_them() -> void:
	var c: Captions = preload("res://scenes/ui/captions.tscn").instantiate()
	add_child_autofree(c)
	for i in 5:
		c.add_line("[Line %d]" % i)
	assert_eq(c.line_texts(), ["[Line 2]", "[Line 3]", "[Line 4]"], "oldest drop off")


func test_reset_to_staging_is_not_captioned() -> void:
	assert_eq(Captions.cues(_snap({"state": 2, "cameras_on": false, "cuffed": 2}), _snap({"state": 0})), [])
