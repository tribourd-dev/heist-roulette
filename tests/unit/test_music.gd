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


func test_menu_plays_the_lounge_loop() -> void:
	var m = MusicScript.new()
	add_child_autofree(m)
	for i in 5:
		m._process(MusicScript.BEAT)
	assert_eq(m.audible_layers("lounge"), 1, "no heist: the lounge loop, one layer")
	assert_eq(m.audible_layers("casing"), 0)


## The generated music (2026-11-30, docs/audio-credits.md): lounge is one loop;
## casing and alarm are three band layers of one loop, so they must be the same
## length (they play in sync) and loop; the stingers play once.
func test_shipped_stems_loop_in_sync_and_stingers_play_once() -> void:
	var lounge: AudioStreamOggVorbis = load(MusicScript.stem_path("lounge", 1))
	assert_true(lounge.loop, "lounge loops")
	var bars16 := 16 * 4 * MusicScript.BEAT
	assert_almost_eq(lounge.get_length(), bars16, 0.05, "16 bars at 112 BPM")
	for phase in ["casing", "alarm"]:
		var first: AudioStreamOggVorbis = load(MusicScript.stem_path(phase, 1))
		for layer in range(1, 4):
			var s: AudioStreamOggVorbis = load(MusicScript.stem_path(phase, layer))
			assert_true(s.loop, "%s_%d loops" % [phase, layer])
			assert_almost_eq(s.get_length(), bars16, 0.05, "%s_%d is 16 bars" % [phase, layer])
			assert_eq(s.get_length(), first.get_length(), "%s_%d is exactly as long as _1 (no drift)" % [phase, layer])
	for sting in MusicScript.STINGERS + ["assault"]:
		var s: AudioStreamOggVorbis = load(MusicScript.stem_path(sting, 0))
		assert_false(s.loop, "%s plays once" % sting)
		assert_between(s.get_length(), 1.0, 8.0, sting)


func test_layers_of_a_phase_share_one_synced_player() -> void:
	var m = MusicScript.new()
	add_child_autofree(m)
	m._switch("casing")
	var entry: Dictionary = m._players["casing"]
	assert_true(entry.sync is AudioStreamSynchronized)
	assert_eq(entry.sync.stream_count, 3, "three bands, one stream")
	assert_true(entry.player.playing)
	for i in 30:
		m._fade_layers(0.1, 2)
	assert_eq(m.audible_layers("casing"), 2)
	m._switch("alarm")
	for i in 30:
		m._fade_layers(0.1, 2)
	assert_false(entry.player.playing, "a faded-out phase stops, so it restarts from bar 1")


func test_no_sting_for_a_spectator_joining_mid_assault() -> void:
	assert_eq(MusicScript.stinger_for(-1, HeistScript.State.ASSAULT), "")
