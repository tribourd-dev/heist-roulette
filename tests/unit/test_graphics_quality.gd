extends GutTest
## Graphics quality presets (Phase 9): shadows and anti-aliasing.

var _saved: String


func before_each() -> void:
	_saved = Settings.get_value("graphics_quality")


func after_each() -> void:
	Settings.set_value("graphics_quality", _saved)


func test_presets_step_down() -> void:
	var lo := Settings.quality_preset("low")
	var mid := Settings.quality_preset("medium")
	var hi := Settings.quality_preset("high")
	assert_false(lo.sun_shadows, "low turns the sun's shadows off")
	assert_true(mid.sun_shadows and hi.sun_shadows)
	assert_lt(lo.shadow_size, mid.shadow_size)
	assert_lt(mid.shadow_size, hi.shadow_size)
	assert_eq(lo.msaa, Viewport.MSAA_DISABLED)
	assert_eq(hi.msaa, Viewport.MSAA_4X)
	assert_eq(Settings.quality_preset("nonsense"), hi, "unknown ids fall back to high")


func test_applying_reaches_the_viewport_and_the_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	var light := Lighting.new()
	add_child_autofree(sun)
	light._sun = sun
	add_child_autofree(light)
	light._sun = sun
	Settings.set_value("graphics_quality", "low")
	assert_eq(get_viewport().msaa_3d, Viewport.MSAA_DISABLED)
	assert_false(sun.shadow_enabled)
	Settings.set_value("graphics_quality", "high")
	assert_eq(get_viewport().msaa_3d, Viewport.MSAA_4X)
	assert_true(sun.shadow_enabled)


func test_old_settings_get_high() -> void:
	assert_eq(Settings.DEFAULTS.graphics_quality, "high")
