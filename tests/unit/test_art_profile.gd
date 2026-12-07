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


# --- The atmosphere (#694) ----------------------------------------------------------------

func test_a_plain_profile_has_no_atmosphere() -> void:
	var p := ArtProfile.new()
	var env: Environment = p.make_environment(_base(), "high")
	assert_false(env.fog_enabled, "a map that asks for nothing gets no fog")
	assert_false(env.volumetric_fog_enabled)
	assert_eq(p.sun_shadow("high"), {"blur": 1.0, "angular": 0.0}, "and the engine's own shadow edge")
	assert_eq(p.vignette_for("high"), 0.0)
	assert_eq(p.shafts_for("high"), 0.0)
	assert_eq(p.indoors_at(Vector3.ZERO), 0.0, "no box: nowhere is indoors")


func test_every_quality_lists_every_effect() -> void:
	var keys: Array = ArtProfileScript.allowed("high").keys()
	for q in ["low", "medium"]:
		assert_eq(ArtProfileScript.allowed(q).keys(), keys, q)


func test_what_each_quality_adds() -> void:
	var low: Dictionary = ArtProfileScript.allowed("low")
	var medium: Dictionary = ArtProfileScript.allowed("medium")
	var high: Dictionary = ArtProfileScript.allowed("high")
	assert_true(low.fog, "depth fog is cheap: every tier")
	for k in ["soft_shadows", "vignette", "shafts", "volumetric", "sun_size"]:
		assert_false(low[k], "Low: no %s" % k)
	for k in ["soft_shadows", "vignette", "shafts"]:
		assert_true(medium[k], "Medium: %s" % k)
	for k in ["volumetric", "sun_size"]:
		assert_false(medium[k], "Medium: no %s" % k)
		assert_true(high[k], "High: %s" % k)


func test_high_street_fog_and_haze_follow_the_quality() -> void:
	var p := ArtProfileScript.high_street()
	var low: Environment = p.make_environment(_base(), "low")
	assert_true(low.fog_enabled)
	assert_eq(low.fog_mode, Environment.FOG_MODE_DEPTH)
	assert_false(low.volumetric_fog_enabled, "the haze is High's")
	var high: Environment = p.make_environment(_base(), "high")
	assert_true(high.volumetric_fog_enabled)
	assert_eq(high.volumetric_fog_density, 0.0, "the level's FogVolumes are the haze, the street stays clear")
	assert_false(_base().fog_enabled)
	assert_eq(p.sun_shadow("low").blur, 1.0)
	assert_gt(p.sun_shadow("medium").blur, 1.0, "a softer edge from Medium")
	assert_eq(p.sun_shadow("medium").angular, 0.0)
	assert_gt(p.sun_shadow("high").angular, 0.0)
	assert_eq(p.vignette_for("low"), 0.0)
	assert_gt(p.vignette_for("medium"), 0.0)
	assert_lt(p.vignette_for("high"), 0.5, "gentle")


func test_indoors_eases_out_past_the_walls() -> void:
	var p := ArtProfile.new()
	p.indoor_bounds = AABB(Vector3(-10, 0, -10), Vector3(20, 5, 10))
	p.indoor_margin = 4.0
	assert_eq(p.indoors_at(Vector3(0, 1, -5)), 1.0)
	assert_eq(p.indoors_at(Vector3(0, 1, 6)), 0.0, "well outside")
	var door := p.indoors_at(Vector3(0, 1, 2))
	assert_gt(door, 0.0)
	assert_lt(door, 1.0, "a step outside the door: between the two")
	assert_gt(p.indoors_at(Vector3(0, 1, 1)), door, "and it only falls with distance")


func test_the_fog_is_warm_inside_cool_outside_and_dims_with_the_room() -> void:
	var p := ArtProfileScript.high_street()
	var outside: Dictionary = p.fog_params(0.0, 1.0)
	var inside: Dictionary = p.fog_params(1.0, 1.0)
	assert_gt(outside.colour.b, outside.colour.r, "the street's air is cool")
	assert_gt(inside.colour.r, inside.colour.b, "the branch's is warm")
	assert_gt(outside.begin, 8.0, "nothing near the player is fogged")
	assert_gt(inside.begin, 3.0)
	assert_lt(inside.density, outside.density, "rooms stay clearer than the street's far end")
	assert_lt(outside.density, 1.0, "the far end fades, it doesn't vanish")
	assert_almost_eq(float(p.fog_params(1.0, 0.35).energy), 0.35, 0.001, "the lockdown dims the fog too")
	var env := Environment.new()
	p.apply_fog(env, 1.0, 0.35)
	assert_eq(env.fog_light_color, inside.colour)
	assert_almost_eq(env.fog_light_energy, 0.35, 0.001)
	assert_eq(env.fog_sky_affect, 0.0, "the sky keeps Lighting's colour")


func test_underground_the_ambient_is_the_profiles_own_warm_dark() -> void:
	# #870: unlit rock in the mine went blue under the sky's ambient light. Inside a level's
	# under_bounds the ambient is the profile's own; outside, Lighting's, untouched.
	var p := ArtProfileScript.high_street()
	var sky := Color(0.75, 0.82, 0.95)
	assert_eq(p.underground_at(Vector3(-8, -9, -8)), 0.0, "no boxes: the sky reaches everywhere")
	assert_eq(p.ambient_at(Vector3(-8, -9, -8), sky, 1.0).colour, sky, "and the ambient is Lighting's")
	var boxes: Array[AABB] = [AABB(Vector3(-10, -10, -10), Vector3(5, 3, 5)), AABB(Vector3(0, -10, -10), Vector3(5, 3, 5))]
	p.under_bounds = boxes
	p.under_margin = 1.0
	assert_eq(p.underground_at(Vector3(-8, -9, -8)), 1.0, "in the first box")
	assert_eq(p.underground_at(Vector3(2, -9, -8)), 1.0, "in the second")
	assert_eq(p.underground_at(Vector3(-8, 1.7, -8)), 0.0, "the room over it is not underground")
	var edge := p.underground_at(Vector3(-4.5, -9, -8))
	assert_gt(edge, 0.0)
	assert_lt(edge, 1.0, "half a metre outside a box it eases")
	var amb: Dictionary = p.ambient_at(Vector3(-8, -9, -8), sky, 1.0)
	assert_eq(amb.colour, p.under_ambient_colour)
	assert_almost_eq(float(amb.energy), p.under_ambient_energy, 0.001)
	assert_gt(amb.colour.r, amb.colour.b, "warm: red over blue, where the sky's is blue over red")
	assert_lt(float(amb.energy), 1.0, "and darker than the day's")
	var out: Dictionary = p.ambient_at(Vector3(-8, 1.7, -8), sky, 0.35)
	assert_eq(out.colour, sky, "upstairs keeps the sky's")
	assert_almost_eq(float(out.energy), 0.35, 0.001, "at whatever energy the lockdown has it")
