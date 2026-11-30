class_name VoiceJitter
extends RefCounted
## A jitter buffer for one speaker's voice (online & voice spec §6, #62). Pure
## logic, unit-tested in tests/unit/test_voice_jitter.gd.
##
## Network packets arrive unevenly; audio has to come out at a steady rate. So:
## - Playback starts only once START_MS of audio is queued (the ~80 ms the spec
##   asks for), which rides out ordinary jitter.
## - When the queue runs dry, pull() pads with silence and waits for START_MS
##   again before resuming (no stutter of tiny fragments).
## - A packet older than one already played (sequence number) is dropped: it
##   would be heard out of order. A gap in sequence numbers (lost packet) is just
##   skipped; Steam's codec copes with missing frames.
## - Latency can't creep up during a long talk: above HIGH_MS queued, pull()
##   quietly skips up to 1/CATCH_UP_DIV of each request until it's back down,
##   and the queue never holds more than MAX_MS (the oldest audio goes).

const START_MS := 80.0
const MAX_MS := 300.0
const HIGH_MS := 160.0
const CATCH_UP_DIV := 8
## A packet this many numbers behind the last one means the sender restarted.
const RESTART_GAP := 500

var rate := 24000
var _queue := PackedFloat32Array()
var _playing := false
var _last_seq := -1
## Stats for the --log line and tests.
var dropped_late := 0
var dropped_overflow := 0
var underruns := 0
var caught_up := 0  # samples skipped to bring latency back down


func _init(sample_rate := 24000) -> void:
	rate = maxi(1, sample_rate)


## Queue `samples` (mono, -1..1) from packet number `seq`. Returns false if dropped.
func push(seq: int, samples: PackedFloat32Array) -> bool:
	if seq + RESTART_GAP < _last_seq:
		reset()  # far behind: the sender started counting again
	if seq <= _last_seq:
		dropped_late += 1
		return false
	_last_seq = seq
	_queue.append_array(samples)
	var cap := ms_to_samples(MAX_MS)
	if _queue.size() > cap:
		dropped_overflow += _queue.size() - cap
		_queue = _queue.slice(_queue.size() - cap)
	return true


## Take exactly `count` samples for the audio output: real audio when playing,
## silence otherwise.
func pull(count: int) -> PackedFloat32Array:
	if not _playing and _queue.size() >= ms_to_samples(START_MS):
		_playing = true
	var out := PackedFloat32Array()
	if not _playing:
		out.resize(count)  # zeros
		return out
	var excess := _queue.size() - ms_to_samples(HIGH_MS)
	if excess > 0:
		var skip := mini(excess, int(count / float(CATCH_UP_DIV)))
		_queue = _queue.slice(skip)
		caught_up += skip
	var take := mini(count, _queue.size())
	out = _queue.slice(0, take)
	_queue = _queue.slice(take)
	if take < count:
		out.resize(count)  # pad with silence
		_playing = false
		underruns += 1
	return out


## Audio waiting to be played (ms).
func queued_ms() -> float:
	return _queue.size() * 1000.0 / rate


func is_playing() -> bool:
	return _playing


## Is there audio to hand out right now (playing, or enough queued to start)?
func has_audio() -> bool:
	return _playing or _queue.size() >= ms_to_samples(START_MS)


## The speaker stopped and started a new stream (e.g. the sender restarted):
## accept sequence numbers from scratch.
func reset() -> void:
	_queue = PackedFloat32Array()
	_playing = false
	_last_seq = -1


func ms_to_samples(ms: float) -> int:
	return int(ms * rate / 1000.0)
