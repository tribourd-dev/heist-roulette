extends GutTest
## SteamService voice (#127): recording, reading and decompressing against FakeSteam.

const FakeSteam := preload("res://tests/unit/fake_steam.gd")
const SteamServiceScript := preload("res://scripts/autoload/steam_service.gd")

var hub
var svc
var fake


func before_each() -> void:
	hub = FakeSteam.Hub.new()
	svc = SteamServiceScript.new()
	add_child_autofree(svc)
	fake = FakeSteam.new(hub, 76561190000000001, "Alice")
	svc.use_steam(fake)


func test_recording_toggles_and_tells_steam_we_speak() -> void:
	svc.set_voice_recording(true)
	assert_true(fake.recording)
	assert_true(svc.is_recording())
	svc.set_voice_recording(true)  # no double start
	svc.set_voice_recording(false)
	assert_false(fake.recording)
	assert_eq(fake.speaking_calls, [[76561190000000001, true], [76561190000000001, false]])


func test_read_voice_returns_only_written_bytes() -> void:
	svc.set_voice_recording(true)
	assert_eq(svc.read_voice(8192).size(), 0, "no data yet")
	fake.queue_voice(PackedByteArray([1, 2, 3]))
	assert_eq(svc.read_voice(8192), PackedByteArray([1, 2, 3]))


func test_read_voice_empty_when_not_recording() -> void:
	fake.queue_voice(PackedByteArray([1, 2, 3]))
	assert_eq(svc.read_voice(8192).size(), 0)


func test_decompress_trims_to_size() -> void:
	var pcm: PackedByteArray = svc.decompress_voice(PackedByteArray([9, 8, 7, 6]), 24000)
	assert_eq(pcm, PackedByteArray([9, 8, 7, 6]), "not the padded buffer")


func test_decompress_retries_with_a_bigger_buffer() -> void:
	fake.decompress_min_buffer = 50000
	assert_eq(svc.decompress_voice(PackedByteArray([1, 2]), 24000), PackedByteArray([1, 2]))
	fake.decompress_min_buffer = 100000000
	assert_eq(svc.decompress_voice(PackedByteArray([1, 2]), 24000).size(), 0, "gives up after one retry")


func test_sample_rate_from_steam() -> void:
	fake.optimal_rate = 48000
	assert_eq(svc.voice_sample_rate(), 48000)


func test_without_steam_voice_is_inert() -> void:
	svc.use_steam(null)
	svc.set_voice_recording(true)
	assert_false(svc.is_recording())
	assert_eq(svc.read_voice(8192).size(), 0)
	assert_eq(svc.decompress_voice(PackedByteArray([1, 2]), 24000).size(), 0)
	assert_eq(svc.voice_sample_rate(), 0)
