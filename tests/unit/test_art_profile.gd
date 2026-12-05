extends GutTest
## The per-map art profile (#679/#680): the High Street look is applied to a copy of the
## base environment, never to the base, and the graphics quality gates its costly effects.

const ArtProfileScript := preload("res://scripts/gameplay/art_profile.gd")


func _base() -> Environment:
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = false
	env.ssao_enabled = false
	return env


func test_high_street_profile_turns_the_look_on_for_high_quality() -> void:
	var base := _base()
	var env: Environment = ArtProfileScript.high_street().make_environment(base, "high")
	assert_eq(env.tonemap_mode, Environment.TONE_MAPPER_ACES)
	assert_true(env.glow_enabled)
	assert_true(env.ssao_enabled)
	assert_true(env.adjustment_enabled)
	assert_false(env.ssil_enabled, "SSIL stays off until it is measured on High Street")


func test_the_base_environment_is_not_changed() -> void:
	var base := _base()
	ArtProfileScript.high_street().make_environment(base, "high")
	assert_eq(base.tonemap_mode, Environment.TONE_MAPPER_LINEAR, "the main environment keeps its linear look")
	assert_false(base.glow_enabled)
	assert_false(base.ssao_enabled)


func test_low_quality_drops_the_costly_effects() -> void:
	var env: Environment = ArtProfileScript.high_street().make_environment(_base(), "low")
	assert_false(env.glow_enabled)
	assert_false(env.ssao_enabled)
	assert_eq(env.tonemap_mode, Environment.TONE_MAPPER_ACES, "tonemapping is cheap, it stays")


func test_medium_quality_keeps_glow_and_ssao() -> void:
	var allowed: Dictionary = ArtProfileScript.allowed("medium")
	assert_true(allowed.glow)
	assert_true(allowed.ssao)
	assert_false(allowed.ssil)
