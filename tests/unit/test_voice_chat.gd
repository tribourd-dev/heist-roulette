extends GutTest
## The VoiceChat node (#62) without a network: what a received packet does
## (spectator refusal, flat vs 3D, mute, a body despawning), walls, and the
## host's rate limit. Headless, so no audio players are made (see voice.gd).

const VoiceScript := preload("res://scripts/gameplay/voice.gd")
const R := preload("res://scripts/gameplay/voice_rules.gd")

var voice
var root: Node3D
var session: Node
var _old_test := false


class FakeSession:
	extends Node
	var spectators := PackedInt32Array()


func before_each() -> void:
	_old_test = Network.dev_voice_test
	Network.dev_voice_test = true  # packets are raw PCM: no Steam needed
	root = Node3D.new()
	add_child_autofree(root)
	session = FakeSession.new()
	add_child_autofree(session)
	voice = VoiceScript.new()
	voice.players_root = root
	voice.test_active = true
	add_child_autofree(voice)
	voice._session = session


func after_each() -> void:
	Network.dev_voice_test = _old_test


func _body(id: int, pos := Vector3.ZERO) -> Node3D:
	var b := Node3D.new()
	b.name = str(id)
	var head := Node3D.new()
	head.name = "Head"
	head.position.y = 1.6
	b.add_child(head)
	root.add_child(b)
	b.global_position = pos
	return b


func _packet(samples := 800) -> PackedByteArray:
	return R.floats_to_pcm16(R.tone(0, samples, R.TONE_RATE))


func test_hearing_a_player_makes_a_3d_speaker() -> void:
	_body(5)
	voice._hear(5, 1, 0, _packet())
	assert_true(voice._speakers.has(5))
	assert_false(voice._speakers[5].flat)
	assert_true(voice.is_speaking(5))


func test_no_body_no_speaker() -> void:
	voice._hear(5, 1, 0, _packet())
	assert_false(voice._speakers.has(5), "a player with no body yet is dropped, not played flat")


func test_player_refuses_spectator_voice_even_if_relayed() -> void:
	_body(7)
	session.spectators = PackedInt32Array([7])
	voice._hear(7, 1, 0, _packet())
	assert_false(voice._speakers.has(7))
	assert_eq(voice._refused, 1)


func test_spectators_hear_each_other_flat() -> void:
	session.spectators = PackedInt32Array([1, 7])  # we (peer 1 offline) spectate too
	voice._hear(7, 1, 0, _packet())
	assert_true(voice._speakers.has(7))
	assert_true(voice._speakers[7].flat)


func test_spectator_hears_players_in_3d() -> void:
	_body(5)
	session.spectators = PackedInt32Array([1])
	voice._hear(5, 1, 0, _packet())
	assert_false(voice._speakers[5].flat)


func test_muted_speaker_is_dropped_and_ignored() -> void:
	_body(5)
	voice._hear(5, 1, 0, _packet())
	voice.set_muted(5, true)
	assert_false(voice._speakers.has(5))
	voice._hear(5, 2, 0, _packet())
	assert_false(voice._speakers.has(5), "muted: ignored")
	voice.set_muted(5, false)
	voice._hear(5, 3, 0, _packet())
	assert_true(voice._speakers.has(5))


func test_own_voice_never_played() -> void:
	_body(1)
	voice._hear(1, 1, 0, _packet())
	assert_false(voice._speakers.has(1))


func test_body_despawn_drops_the_speaker_at_once() -> void:
	var b := _body(5)
	voice._hear(5, 1, 0, _packet())
	b.free()
	assert_false(voice._speakers.has(5), "dropped on tree_exiting, before the next frame")


func test_respawned_body_gets_a_new_speaker() -> void:
	var b := _body(5)
	voice._hear(5, 1, 0, _packet())
	b.free()
	var b2 := _body(5)
	voice._hear(5, 2, 0, _packet())
	assert_eq(voice._speakers[5].body, b2)


func test_oversized_packet_ignored() -> void:
	_body(5)
	voice._voice_down(5, 1, 0, _big())
	assert_false(voice._speakers.has(5))


func _big() -> PackedByteArray:
	var a := PackedByteArray()
	a.resize(R.MAX_PACKET_BYTES + 2)
	return a


func test_new_speaker_icon_hidden_until_checked() -> void:
	var s = VoiceScript.Speaker.new()
	assert_false(R.indicator_visible(s.distance, s.occluded), "unknown distance: hidden")


func test_wall_occludes_and_open_air_does_not() -> void:
	var b := _body(5, Vector3(0, 0, -6))
	voice._hear(5, 1, 0, _packet())
	var s = voice._speakers[5]
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	voice.occlude(s, Vector3(0, 1.6, 0), space)
	assert_almost_eq(s.distance, 6.0, 0.01)
	assert_false(s.occluded)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 4, 0.2)
	shape.shape = box
	wall.add_child(shape)
	root.add_child(wall)
	wall.global_position = Vector3(0, 1.6, -3)
	await wait_physics_frames(2)
	voice.occlude(s, Vector3(0, 1.6, 0), space)
	assert_true(s.occluded)
	assert_false(R.indicator_visible(s.distance, s.occluded))
	b.position = Vector3(0, 0, -30)
	voice.occlude(s, Vector3(0, 1.6, 0), space)
	assert_false(s.occluded, "out of range: no ray needed")


func test_rate_limit_lets_real_voice_through() -> void:
	var b := R.new_budget(0)
	var ok := 0
	for i in 100:  # two seconds of 20 ms packets, 320 bytes (the 8 kHz test tone)
		if R.budget_allows(b, i * 20, 320):
			ok += 1
	assert_eq(ok, 100)


func test_rate_limit_stops_a_flood() -> void:
	var b := R.new_budget(0)
	var ok := 0
	for i in 600:  # 600 packets of 8 KB within one second
		if R.budget_allows(b, i * 1000 / 600, 8000):
			ok += 1
	assert_true(ok < 10, "accepted %d of 600" % ok)
	var bp := R.new_budget(0)
	var small := 0
	for i in 1000:  # tiny packets, 1000 a second
		if R.budget_allows(bp, i, 10):
			small += 1
	assert_true(small <= int(R.BUDGET_PACKETS * (1.0 + R.BUDGET_BURST_S)) + 1, "packet count capped too (%d)" % small)


func test_push_to_talk_waits_only_for_a_visible_focused_menu() -> void:
	var b := Button.new()
	add_child_autofree(b)
	b.grab_focus()
	assert_true(voice._in_menu(), "a visible menu button has focus")
	b.hide()
	if b.has_focus():
		assert_false(voice._in_menu(), "a hidden control keeping focus (the dismissed privacy notice) does not count")
	else:
		assert_false(voice._in_menu())
