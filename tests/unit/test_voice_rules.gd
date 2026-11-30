extends GutTest
## VoiceRules (#62/#127): routing, loudness, walls, gating, clock and PCM.

const R := preload("res://scripts/gameplay/voice_rules.gd")


func _ids(a: Array) -> Array[int]:
	var out: Array[int] = []
	for x in a:
		out.append(x)
	return out


# --- Routing -----------------------------------------------------------------------

func test_player_voice_goes_to_everyone() -> void:
	var got := R.recipients(5, false, _ids([1, 5, 7, 9]), _ids([9]))
	assert_eq(got, _ids([1, 7, 9]), "every other peer, spectators included; never back to the sender")


func test_spectator_voice_goes_to_spectators_only() -> void:
	var got := R.recipients(9, true, _ids([1, 5, 7, 9, 11]), _ids([9, 11]))
	assert_eq(got, _ids([11]))


func test_lone_spectator_reaches_nobody() -> void:
	assert_eq(R.recipients(9, true, _ids([1, 5, 9]), _ids([9])), _ids([]))


func test_players_never_play_spectator_voice() -> void:
	# Review focus 3: even if the host relays a spectator's packet by mistake.
	assert_false(R.should_play(false, true))
	assert_true(R.should_play(false, false))
	assert_true(R.should_play(true, false), "spectators hear the crew")
	assert_true(R.should_play(true, true), "spectators hear each other")


func test_only_spectator_to_spectator_is_flat() -> void:
	assert_true(R.flat(true, true))
	assert_false(R.flat(true, false))
	assert_false(R.flat(false, false))


# --- Loudness ---------------------------------------------------------------------

func test_gain_full_within_3m_silent_at_20m() -> void:
	assert_almost_eq(R.gain_db(0.0, false), 0.0, 0.001)
	assert_almost_eq(R.gain_db(3.0, false), 0.0, 0.001)
	assert_eq(R.gain_db(20.0, false), R.SILENT_DB)
	assert_eq(R.gain_db(35.0, false), R.SILENT_DB)
	var mid := R.gain_db(11.5, false)  # half amplitude
	assert_almost_eq(mid, linear_to_db(0.5), 0.01)
	assert_true(R.gain_db(8.0, false) > R.gain_db(15.0, false), "quieter further away")


func test_occlusion_muffles_but_keeps_audible() -> void:
	assert_almost_eq(R.gain_db(2.0, true), -6.0, 0.001)
	assert_true(R.gain_db(10.0, true) > R.SILENT_DB, "still audible through a wall")
	assert_eq(R.cutoff_hz(true), 1200.0)
	assert_true(R.cutoff_hz(false) >= 20000.0)


func test_indicator_hidden_beyond_20m_or_through_walls() -> void:
	assert_true(R.indicator_visible(5.0, false))
	assert_true(R.indicator_visible(20.0, false))
	assert_false(R.indicator_visible(20.5, false))
	assert_false(R.indicator_visible(5.0, true))


func test_smooth_moves_toward_target_without_overshoot() -> void:
	var v := R.smooth(0.0, 10.0, 0.15, 0.15)
	assert_almost_eq(v, 10.0 * (1.0 - exp(-1.0)), 0.001)
	assert_eq(R.smooth(3.0, 10.0, 0.1, 0.0), 10.0)
	var x := 0.0
	for i in 100:
		x = R.smooth(x, 1.0, 0.016, 0.15)
	assert_almost_eq(x, 1.0, 0.001)


func test_lowpass_alpha_passes_through_when_open() -> void:
	assert_eq(R.lowpass_alpha(20000.0, 24000.0), 1.0)
	var a := R.lowpass_alpha(1200.0, 24000.0)
	assert_true(a > 0.0 and a < 1.0)


# --- Gating ------------------------------------------------------------------------

func test_voice_needs_steam() -> void:
	assert_true(R.voice_active(true, "steam", true, false))
	assert_false(R.voice_active(true, "steam", false, false), "Steam went away")
	assert_false(R.voice_active(true, "enet", true, false), "LAN game: no voice")
	assert_false(R.voice_active(false, "steam", true, false), "not in a game")
	assert_true(R.voice_active(true, "enet", false, true), "the dev test tone runs anywhere")
	assert_false(R.voice_active(false, "enet", false, true))


func test_mode_from_settings_and_flag() -> void:
	assert_eq(R.mode_from("push_to_talk", false), R.Mode.PUSH_TO_TALK)
	assert_eq(R.mode_from("open_mic", false), R.Mode.OPEN_MIC)
	assert_eq(R.mode_from("push_to_talk", true), R.Mode.OPEN_MIC, "--open-mic wins")
	assert_eq(R.mode_from("nonsense", false), R.Mode.PUSH_TO_TALK)


func test_wants_capture() -> void:
	var ptt := R.Mode.PUSH_TO_TALK
	assert_false(R.wants_capture(true, ptt, false, false))
	assert_true(R.wants_capture(true, ptt, true, false))
	assert_true(R.wants_capture(true, R.Mode.OPEN_MIC, false, false))
	assert_false(R.wants_capture(false, R.Mode.OPEN_MIC, true, false), "inactive: never")
	assert_false(R.wants_capture(true, ptt, true, true), "paused: never")


func test_status_text_explains_why_voice_is_off() -> void:
	assert_string_contains(R.status_text("enet", false, false), "Steam")
	assert_string_contains(R.status_text("enet", true, true), "LAN")
	assert_string_contains(R.status_text("steam", true, true), "ready")


# --- Timing ------------------------------------------------------------------------

func test_clock_sample_offset() -> void:
	# Local clock 1000 ms behind the host; 40 ms round trip, symmetric.
	var s := R.clock_sample(5000, 6020, 5040)
	assert_eq(s.rtt, 40)
	assert_eq(s.offset, 1000)


func test_best_offset_uses_shortest_round_trip() -> void:
	var samples := [
		{"rtt": 120, "offset": 1040},
		{"rtt": 20, "offset": 1001},
		{"rtt": 80, "offset": 980},
	]
	assert_eq(R.best_offset(samples), 1001)
	assert_eq(R.best_offset([]), 0)


func test_mouth_to_ear_adds_wire_buffer_and_output() -> void:
	assert_almost_eq(R.mouth_to_ear_ms(1000, 1060, 80.0, 15.0), 155.0, 0.001)
	assert_almost_eq(R.mouth_to_ear_ms(1000, 990, 80.0, 0.0), 80.0, 0.001, "clock skew never goes negative")


# --- PCM ---------------------------------------------------------------------------

func test_pcm16_round_trip() -> void:
	var f := PackedFloat32Array([0.0, 0.5, -0.5, 0.999, -1.0])
	var bytes := R.floats_to_pcm16(f)
	assert_eq(bytes.size(), 10)
	var back := R.pcm16_to_floats(bytes)
	assert_eq(back.size(), 5)
	for i in f.size():
		assert_almost_eq(back[i], f[i], 0.0001)


func test_pcm16_is_little_endian_and_clipped() -> void:
	var bytes := R.floats_to_pcm16(PackedFloat32Array([2.0, -2.0]))
	assert_eq(bytes.decode_s16(0), 32767)
	assert_eq(bytes.decode_s16(2), -32768)
	var raw := PackedByteArray([0x00, 0x40])  # 0x4000 = 16384 little-endian
	assert_almost_eq(R.pcm16_to_floats(raw)[0], 0.5, 0.0001)
	assert_eq(R.pcm16_to_floats(PackedByteArray([1])).size(), 0, "odd trailing byte ignored")


func test_tone_is_continuous_across_chunks() -> void:
	var a := R.tone(0, 100, 24000)
	var b := R.tone(100, 100, 24000)
	var whole := R.tone(0, 200, 24000)
	assert_almost_eq(b[0], whole[100], 0.00001)
	assert_almost_eq(a[99], whole[99], 0.00001)
	assert_true(absf(whole[50]) <= 0.2001)
