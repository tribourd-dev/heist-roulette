extends GutTest
## Talking to NPCs, the client side (#383): NpcVoice's overlap rule and barks,
## TalkInput's crosshair target and tap/hold, SttWhisper's audio plumbing, and
## where local AI is looked for. Runs without local AI (CI): no model calls.

const NpcTalkScript := preload("res://scripts/npc/npc_talk.gd")


class StubHeist:
	extends Node
	signal heist_started
	var layout_seed := 0
	var level = null

	func get_player(_id: int) -> Node3D:
		return null

	func get_civilians() -> Array:
		return []


# --- NpcVoice ------------------------------------------------------------------------

func test_only_newer_lines_replace() -> void:
	assert_true(NpcVoice.is_newer(-1, 1))
	assert_true(NpcVoice.is_newer(4, 5))
	assert_false(NpcVoice.is_newer(5, 5), "a repeat is not newer")
	assert_false(NpcVoice.is_newer(5, 3), "an older line never plays over a newer one")


func test_finished_synth_plays_only_if_newest_and_fresh() -> void:
	assert_true(NpcVoice.should_play(7, 7, 1000, 1000 + NpcVoice.MAX_AGE_MS - 1))
	assert_false(NpcVoice.should_play(8, 7, 1000, 1500), "superseded by utt 8")
	assert_false(NpcVoice.should_play(7, 7, 1000, 1000 + NpcVoice.MAX_AGE_MS), "6 s old: dropped")


func test_every_voice_has_every_bark() -> void:
	for v: String in TalkLines.VOICES:
		for b in NpcVoice.BARKS:
			assert_eq(NpcVoice.bark_path(v, b), TalkLines.clip_path(TalkLines.clip_id(v, b, 1)), "its own recording")
			var old := NpcVoice.legacy_bark_path(v, b)
			assert_true(ResourceLoader.exists(old), "until recorded, the bundled ack %s" % old)
	assert_eq(NpcVoice.bark_path("teller", "nope"), "", "unknown bark id")


func test_bark_clip_loads_as_audio() -> void:
	var s = load(NpcVoice.legacy_bark_path("concierge", "hm"))
	assert_true(s is AudioStream, "an imported OGG (Git LFS checked out)")


func test_voice_for_npc_without_host_voice() -> void:
	var t := Teller.new()
	assert_eq(NpcVoice.voice_for(t, 0), "teller", "the teller's own voice")
	var c := Civilian.new()
	c.name = "Customer1"
	c.temperament = "nosy"
	assert_eq(NpcVoice.voice_for(c, 3), "customer_nosy", "a customer speaks by temperament")
	c.free()
	t.free()


func test_lines_show_at_once_and_stale_lines_are_dropped() -> void:
	var h := StubHeist.new()
	add_child_autofree(h)
	var talk: Node = NpcTalkScript.new()
	talk.name = "NpcTalk"
	talk.heist = h
	h.add_child(talk)
	var npc := Node3D.new()
	npc.name = "Teller"
	h.add_child(npc)
	var v := NpcVoice.new()
	v.heist = h
	h.add_child(v)
	v.tts_on = false  # recorded lines only
	var path := h.get_path_to(npc)
	v._on_line(5, path, "af_bella", "The vault? Never heard of it.", "continue_task", "")
	var bubble := npc.get_node_or_null("SpeechBubble") as Label3D
	assert_not_null(bubble, "the subtitle shows at once")
	assert_eq(bubble.text, "The vault? Never heard of it.")
	v._on_line(3, path, "af_bella", "An older line.", "continue_task", "")
	assert_eq(bubble.text, "The vault? Never heard of it.", "an older utt never replaces a newer one")
	v._on_line(6, path, "af_bella", "", "nod", "")
	assert_eq(bubble.text, "The vault? Never heard of it.", "an action with no line shows nothing new")
	assert_eq(v._latest[npc.get_instance_id()], 6)


func test_a_spoken_line_moves_the_toon_mouth() -> void:  # the kit's mouth follows ToonBody.is_speaking()
	var b := ToonNpc.for_role("staff", "Concierge")
	add_child_autofree(b)
	var npc := Node3D.new()
	add_child_autofree(npc)
	assert_false(b.is_speaking())
	var holder := Civilian.new()
	holder.npc_body = b
	NpcVoice.mouth(holder, NpcVoice.mouth_secs(null, "Floor's wet. Sign's going up."))
	assert_true(b.is_speaking(), "the line's body talks")
	assert_almost_eq(b.speaking_left, TalkLines.estimate_secs("Floor's wet. Sign's going up."), 0.01, "no clip: from the words")
	b.apply_state({"speed": 0.0}, 10.0)
	assert_false(b.is_speaking(), "stops once the line is said")
	NpcVoice.mouth(npc, 2.0)  # no toon body: nothing happens, nothing breaks
	holder.free()


# --- TalkInput -----------------------------------------------------------------------

func test_target_is_the_head_nearest_the_crosshair() -> void:
	var eye := Vector3(0, 1.6, 0)
	var fwd := Vector3(0, 0, -1)
	var heads: Array[Vector3] = [Vector3(1.5, 1.6, -3), Vector3(0.1, 1.6, -3), Vector3(0, 1.6, -6)]
	assert_eq(TalkInput.pick_target(eye, fwd, heads), 1, "almost dead ahead, in range")
	var far: Array[Vector3] = [Vector3(0, 1.6, -6)]
	assert_eq(TalkInput.pick_target(eye, fwd, far), -1, "past 4 m: nobody (group)")
	var behind: Array[Vector3] = [Vector3(0, 1.6, 2)]
	assert_eq(TalkInput.pick_target(eye, fwd, behind), -1)


func test_tap_or_hold() -> void:
	assert_false(TalkInput.is_hold(200))
	assert_true(TalkInput.is_hold(301))


# --- SttWhisper ----------------------------------------------------------------------

func test_resample_48k_to_16k_keeps_duration_and_level() -> void:
	var src := PackedFloat32Array()
	src.resize(48000)
	src.fill(0.5)
	var out := SttWhisper.resample(src, 48000, 16000)
	assert_eq(out.size(), 16000)
	assert_almost_eq(out[100], 0.5, 0.001)
	var up := SttWhisper.resample(SttWhisper.resample(src, 48000, 24000), 24000, 16000)
	assert_eq(up.size(), 16000)


func test_wav_round_trip() -> void:
	var s := PackedFloat32Array([0.0, 0.25, -0.5, 0.999])
	var bytes := SttWhisper.wav_bytes(s, 16000)
	assert_eq(bytes.size(), 44 + 8)
	var back := SttWhisper.decode_wav(bytes)
	assert_eq(back.rate, 16000)
	assert_eq(back.samples.size(), 4)
	assert_almost_eq(back.samples[2], -0.5, 0.001)
	assert_eq(SttWhisper.decode_wav(PackedByteArray([1, 2, 3])), {}, "not a WAV")


func test_transcript_cleanup() -> void:
	assert_eq(SttWhisper.clean_transcript(" [BLANK_AUDIO]\n"), "")
	assert_eq(SttWhisper.clean_transcript("  Excuse me,\n could you help? (coughs)\r\n"), "Excuse me, could you help?")


# --- Local AI paths ------------------------------------------------------------------

func test_local_ai_beside_the_exe_when_exported() -> void:
	assert_eq(TalkLocalAI.pick_dir(true, "C:/Games/HR", "D:/dev/hr"), "C:/Games/HR/local_ai")
	assert_eq(TalkLocalAI.pick_dir(false, "C:/Godot", "D:/dev/hr"), "D:/dev/hr/local_ai")


func test_headless_has_no_tts() -> void:
	if DisplayServer.get_name() == "headless":
		assert_false(TalkLocalAI.tts_available(), "no GPU device headless: subtitles only")
	else:
		pass_test("windowed run")


func test_delivery_uses_voiced_frames_and_ignores_padding() -> void:
	var samples := PackedFloat32Array()
	samples.resize(16000)
	assert_eq(SttWhisper.speech_delivery(samples), "neutral")
	for i in range(3200, 9600):
		samples[i] = 0.18 if i % 2 == 0 else -0.18
	assert_eq(SttWhisper.speech_delivery(samples), "forceful")
	for i in range(3200, 9600):
		samples[i] = 0.05 if i % 2 == 0 else -0.05
	assert_eq(SttWhisper.speech_delivery(samples), "neutral")
	samples.resize(32000)
	for i in range(24000, 27200):
		samples[i] = 0.05 if i % 2 == 0 else -0.05
	assert_eq(SttWhisper.speech_delivery(samples), "hesitant")


func test_delivery_changes_the_fallback_line_without_changing_its_action() -> void:
	var req := {"kind": "turn", "primary_role": "guard", "text": "Uh.", "allowed": ["face"]}
	req.delivery = "hesitant"
	var hesitant: Dictionary = JSON.parse_string(BrainScripted.decide(req))
	req.delivery = "forceful"
	var forceful: Dictionary = JSON.parse_string(BrainScripted.decide(req))
	assert_ne(hesitant.primary.line, forceful.primary.line)
	assert_eq(hesitant.primary.action, forceful.primary.action)


func test_dev_voices_pick_two_nearby_npcs_apart_on_any_level() -> void:
	var dev := load("res://scripts/talk/dev_talk_voices.gd")
	var spots := [Vector3(30, 0, 0), Vector3(2, 0, 0), Vector3(3, 0, 0), Vector3(7, 0, 0)]
	var npcs: Array = []
	for p: Vector3 in spots:
		var n := Node3D.new()
		add_child_autofree(n)
		n.global_position = p
		npcs.append(n)
	var pair: Array[Node3D] = dev.nearest_pair(npcs, Vector3.ZERO)
	assert_eq(pair.size(), 2)
	assert_eq(pair[0], npcs[1], "the nearest first")
	assert_eq(pair[1], npcs[3], "then the nearest one far enough from it to be its own voice")
	assert_eq(dev.nearest_pair([npcs[0]], Vector3.ZERO).size(), 1, "one NPC: no pair")
