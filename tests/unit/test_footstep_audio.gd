extends GutTest
## Footstep sounds (#71): step cadence per gait, no repeated variant, floor
## surfaces per level, and every surface has its files.

const FA := preload("res://scripts/audio/footstep_audio.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")


func test_cadence_per_gait() -> void:
	assert_eq(FA.interval_for(Footsteps.GAIT_STILL), 0.0, "standing still or crouching: no steps")
	assert_eq(FA.interval_for(Footsteps.GAIT_WALK), FA.WALK_INTERVAL)
	assert_lt(FA.interval_for(Footsteps.GAIT_SPRINT), FA.WALK_INTERVAL, "sprinting steps faster")


func test_step_clock() -> void:
	var r: Array = FA.advance(-1.0, Footsteps.GAIT_WALK, 0.016)
	assert_true(r[1], "starting to walk steps at once")
	assert_eq(r[0], FA.WALK_INTERVAL)
	r = FA.advance(r[0], Footsteps.GAIT_WALK, 0.2)
	assert_false(r[1], "not yet")
	r = FA.advance(r[0], Footsteps.GAIT_WALK, 0.31)
	assert_true(r[1], "a step every WALK_INTERVAL")
	r = FA.advance(r[0], Footsteps.GAIT_STILL, 0.016)
	assert_eq(r, [-1.0, false], "stopping resets the clock")


func test_steps_per_second() -> void:
	var t := -1.0
	var steps := 0
	for i in 600:  # 10 s at 60 fps
		var r: Array = FA.advance(t, Footsteps.GAIT_SPRINT, 1.0 / 60.0)
		t = r[0]
		steps += int(r[1])
	assert_almost_eq(float(steps), 10.0 / FA.SPRINT_INTERVAL, 2.0)


func test_never_the_same_variant_twice() -> void:
	for last in FA.VARIANTS:
		for i in 20:
			var v := FA.pick_variant(last, FA.VARIANTS, i / 20.0)
			assert_ne(v, last)
			assert_between(v, 0, FA.VARIANTS - 1)
	assert_between(FA.pick_variant(-1, FA.VARIANTS, 0.999), 0, FA.VARIANTS - 1, "first step: any variant")


func test_every_surface_has_its_files() -> void:
	for s: String in FA.SURFACES:
		for v in FA.VARIANTS:
			assert_true(ResourceLoader.exists(FA.audio_path(s, v)), FA.audio_path(s, v))


func test_level_floor_surfaces() -> void:
	var expect := {"bank": "tile", "jewelry": "carpet", "casino": "carpet", "depot": "concrete", "museum": "tile", "training": "concrete"}
	for id: String in expect:
		var heist = HeistScript.new()
		add_child_autofree(heist)
		var lvl: Level = Levels.create(id)
		lvl.heist = heist
		add_child_autofree(lvl)
		lvl.build()
		assert_eq(lvl.surface_at(Vector3(0, 0, -8)), expect[id], id + " indoors")
		assert_eq(lvl.surface_at(Vector3(0, 0, 10)), Level.OUTDOOR_SURFACE, id + " street")
		assert_true(lvl.floors.all(func(f: Array) -> bool: return f[1] in FA.SURFACES), id + " surfaces have sounds")
