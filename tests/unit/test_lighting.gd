extends GutTest
## Daytime and lockdown lighting (#149).

const LightingScript := preload("res://scripts/gameplay/lighting.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")


func test_mode_follows_the_heist_state() -> void:
	assert_eq(LightingScript.mode_for(HeistScript.State.STAGING), "day")
	assert_eq(LightingScript.mode_for(HeistScript.State.CASING), "day")
	assert_eq(LightingScript.mode_for(HeistScript.State.ALARM), "lockdown")
	assert_eq(LightingScript.mode_for(HeistScript.State.FAILED), "lockdown")
	assert_eq(LightingScript.mode_for(HeistScript.State.ESCAPED), "day")


func test_lockdown_is_darker_with_beacons_and_police() -> void:
	var day: Dictionary = LightingScript.params(0.0, false, 0.0)
	var lock: Dictionary = LightingScript.params(1.0, false, 0.0)
	assert_lt(lock.sun_energy, day.sun_energy * 0.5, "lights drop to roughly a quarter")
	assert_lt(lock.ambient_energy, day.ambient_energy * 0.5)
	assert_eq(day.beacon_energy, 0.0, "no beacons by day")
	assert_gt(lock.beacon_energy, 0.0)
	assert_eq(day.police_energy, 0.0)
	assert_gt(lock.police_energy, 0.0)


func test_police_lights_grow_as_the_timer_runs_down() -> void:
	var early: Dictionary = LightingScript.params(1.0, false, 0.0)
	var late: Dictionary = LightingScript.params(1.0, false, 1.0)
	assert_gt(late.police_energy, early.police_energy * 2.0)


func test_colourblind_beacons_avoid_pure_red() -> void:
	var normal: Color = LightingScript.params(1.0, false, 0.0).beacon_color
	var safe: Color = LightingScript.params(1.0, true, 0.0).beacon_color
	assert_ne(normal, safe)
	assert_gt(safe.g, normal.g, "the safe colour leans orange/vermillion")


func test_flashing_stays_under_three_per_second() -> void:
	assert_lt(LightingScript.POLICE_PULSE_HZ, 3.0)
	assert_lt(LightingScript.BEACON_TURNS, 3.0)


func test_apply_sets_sun_and_environment() -> void:
	var root := Node.new()
	add_child_autofree(root)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	root.add_child(sun)
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = Environment.new()
	root.add_child(we)
	var lighting = LightingScript.new()
	root.add_child(lighting)
	lighting.apply(LightingScript.params(1.0, false, 0.5))
	assert_almost_eq(sun.light_energy, 0.3, 0.001)
	assert_almost_eq(we.environment.ambient_light_energy, 0.35, 0.001)
	assert_eq(lighting.get_child_count(), 2, "two police lights on the street")


func _rig() -> Array:
	var root := Node.new()
	add_child_autofree(root)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	root.add_child(sun)
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = Environment.new()
	root.add_child(we)
	var lighting = LightingScript.new()
	root.add_child(lighting)
	return [lighting, we.environment]


func test_no_profile_and_no_ride_means_no_fog() -> void:
	var rig := _rig()
	rig[0].apply(LightingScript.params(0.0, false, 0.0))
	assert_false(rig[1].fog_enabled, "maps without an art profile keep a clear day")


func test_the_ride_owns_the_fog_then_gives_it_back() -> void:
	var rig := _rig()
	var lighting = rig[0]
	var env: Environment = rig[1]
	var dusk := Ride.dusk(LightingScript.params(0.0, false, 0.0))
	lighting.apply(dusk)
	assert_true(env.fog_enabled)
	assert_eq(env.fog_depth_begin, LightingScript.RIDE_FOG_BEGIN)
	assert_eq(env.fog_light_color, dusk.fog_color)
	lighting.apply(LightingScript.params(0.0, false, 0.0))
	assert_false(env.fog_enabled, "the ride is over: clear again")


func test_a_profiles_fog_is_kept_and_survives_the_ride() -> void:
	var rig := _rig()
	var lighting = rig[0]
	var prof := ArtProfile.high_street()
	lighting._profile = prof
	lighting._profile_quality = "low"
	lighting._env = prof.make_environment(rig[1], "low")
	var env: Environment = lighting._env
	lighting.apply(LightingScript.params(0.0, false, 0.0))
	assert_true(env.fog_enabled, "the profile's fog stays on")
	assert_eq(env.fog_depth_begin, prof.fog_outdoor_begin)
	lighting.apply(LightingScript.params(1.0, false, 1.0))
	assert_almost_eq(env.fog_light_energy, 0.35, 0.001, "the lockdown dims it")
	lighting.apply(Ride.dusk(LightingScript.params(0.0, false, 0.0)))
	assert_eq(env.fog_depth_begin, LightingScript.RIDE_FOG_BEGIN, "the ride takes it over")
	assert_eq(env.fog_sky_affect, 1.0)
	lighting.apply(LightingScript.params(0.0, false, 0.0))
	assert_eq(env.fog_depth_begin, prof.fog_outdoor_begin, "and hands it back")
	assert_eq(env.fog_sky_affect, 0.0)
	assert_almost_eq(env.fog_light_energy, 1.0, 0.001)
