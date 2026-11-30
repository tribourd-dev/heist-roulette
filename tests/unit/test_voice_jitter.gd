extends GutTest
## VoiceJitter (#62): the ~80 ms start, silence padding, late/overflow drops.

const J := preload("res://scripts/gameplay/voice_jitter.gd")
const RATE := 1000  # 1 sample per ms keeps the numbers readable


func _chunk(n: int, v := 0.5) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(n)
	a.fill(v)
	return a


func test_waits_for_80ms_before_playing() -> void:
	var j := J.new(RATE)
	j.push(1, _chunk(60))
	var out := j.pull(20)
	assert_false(j.is_playing())
	assert_eq(out.size(), 20)
	assert_eq(out[0], 0.0, "silence while buffering")
	j.push(2, _chunk(20))
	out = j.pull(20)
	assert_true(j.is_playing())
	assert_eq(out[0], 0.5)
	assert_almost_eq(j.queued_ms(), 60.0, 0.01)


func test_underrun_pads_with_silence_then_rebuffers() -> void:
	var j := J.new(RATE)
	j.push(1, _chunk(80))
	var out := j.pull(100)
	assert_eq(out.size(), 100)
	assert_eq(out[79], 0.5)
	assert_eq(out[80], 0.0, "padded")
	assert_eq(j.underruns, 1)
	assert_false(j.is_playing(), "waits for 80 ms again")
	j.push(2, _chunk(30))
	assert_eq(j.pull(10)[0], 0.0)


func test_late_and_duplicate_packets_dropped() -> void:
	var j := J.new(RATE)
	assert_true(j.push(5, _chunk(10)))
	assert_false(j.push(5, _chunk(10)), "duplicate")
	assert_false(j.push(3, _chunk(10)), "older than one already queued")
	assert_true(j.push(7, _chunk(10)), "a gap (lost packet 6) is fine")
	assert_eq(j.dropped_late, 2)
	assert_almost_eq(j.queued_ms(), 20.0, 0.01)


func test_queue_capped_so_latency_cannot_creep() -> void:
	var j := J.new(RATE)
	for i in 10:
		j.push(i + 1, _chunk(50, float(i)))
	assert_almost_eq(j.queued_ms(), J.MAX_MS, 0.01)
	assert_eq(j.dropped_overflow, 500 - int(J.MAX_MS))
	assert_eq(j.pull(1)[0], 4.0, "the oldest audio went")


func test_sender_restart_resets_sequence() -> void:
	var j := J.new(RATE)
	j.push(2000, _chunk(10))
	assert_true(j.push(1, _chunk(10)), "far behind = a new stream, not a late packet")


func test_real_rate_numbers() -> void:
	var j := J.new(24000)
	assert_eq(j.ms_to_samples(80.0), 1920)


func test_catches_up_when_too_far_behind() -> void:
	var j := J.new(RATE)
	j.push(1, _chunk(250))  # a burst: 250 ms queued
	var before := j.queued_ms()
	for i in 20:
		j.push(i + 2, _chunk(16))
		j.pull(16)  # real time: as much out as in
	assert_true(j.queued_ms() < before, "drifts back down")
	assert_true(j.queued_ms() >= J.HIGH_MS - 16.01, "catching up never digs below the high mark")
	assert_true(j.caught_up > 0)
	for i in 60:
		j.push(i + 30, _chunk(16))
		j.pull(16)
	assert_almost_eq(j.queued_ms(), J.HIGH_MS - 16.0, 2.0, "settles at the high mark (measured right after a pull)")


func test_no_catch_up_at_normal_levels() -> void:
	var j := J.new(RATE)
	j.push(1, _chunk(100))
	j.pull(16)
	assert_eq(j.caught_up, 0)


func test_has_audio_only_once_enough_is_queued() -> void:
	var j := J.new(RATE)
	assert_false(j.has_audio())
	j.push(1, _chunk(79))
	assert_false(j.has_audio())
	j.push(2, _chunk(1))
	assert_true(j.has_audio())
