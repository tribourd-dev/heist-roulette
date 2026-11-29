extends GutTest
## Adaptive music (#72): phases, layers, tension, beat timing, missing stems.

const MusicScript := preload("res://scripts/audio/music.gd")
const HeistScript := preload("res://scripts/gameplay/heist.gd")


func test_phase_follows_the_heist() -> void:
	assert_eq(MusicScript.phase_for(0, false), "lounge", "main menu")
	assert_eq(MusicScript.phase_for(HeistScript.State.STAGING, true), "lounge")
	assert_eq(MusicScript.phase_for(HeistScript.State.CASING, true), "casing")
	assert_eq(MusicScript.phase_for(HeistScript.State.ALARM, true), "alarm")
	assert_eq(MusicScript.phase_for(HeistScript.State.ESCAPED, true), "getaway")
	assert_eq(MusicScript.phase_for(HeistScript.State.FAILED, true), "busted")


func test_casing_layers_grow_with_tension() -> void:
	assert_eq(MusicScript.layers_for("casing", 0, 99.0), 1)
	assert_eq(MusicScript.layers_for("casing", 1, 99.0), 2)
	assert_eq(MusicScript.layers_for("casing", 3, 99.0), 3, "capped at 3")


func test_alarm_goes_full_band_in_the_last_30_seconds() -> void:
	assert_eq(MusicScript.layers_for("alarm", 0, 60.0), 2)
	assert_eq(MusicScript.layers_for("alarm", 0, 29.0), 3)


func test_tension_counts_sources() -> void:
	assert_eq(MusicScript.tension_from({}), 0)
	assert_eq(MusicScript.tension_from({"guard_near": true, "loot_moving": true}), 2)
	assert_eq(MusicScript.tension_from({"guard_near": true, "camera_seeing": true, "loot_moving": true}), 3)


func test_phase_changes_wait_for_the_beat() -> void:
	assert_almost_eq(MusicScript.until_next_beat(0.0), 0.0, 0.0001)
	assert_almost_eq(MusicScript.until_next_beat(MusicScript.BEAT * 0.25), MusicScript.BEAT * 0.75, 0.0001)
	assert_almost_eq(MusicScript.BEAT, 60.0 / 112.0, 0.0001)


func test_stem_paths() -> void:
	assert_eq(MusicScript.stem_path("casing", 2), "res://assets/music/shared/casing_2.ogg")
	assert_eq(MusicScript.stem_path("getaway", 0), "res://assets/music/shared/getaway.ogg")


func test_no_stems_means_silence_not_errors() -> void:
	var m = MusicScript.new()
	add_child_autofree(m)
	for i in 5:
		m._process(MusicScript.BEAT)
	assert_eq(m.audible_layers("lounge"), 0, "nothing licensed yet: nothing plays")
