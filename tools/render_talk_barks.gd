extends SceneTree
## Renders the NPCs' instant talk barks (#383, spec §5.6) with best-tts-godot:
## one WAV per voice (TalkVoices.NAMED values + POOL) and bark (NpcVoice.BARKS),
## plus a test sentence for the speech-to-text check (--dev-stt-file).
## Needs a GPU (run windowed, not --headless) and addons/best-tts
## (tools/fetch_local_ai.sh). tools/render_talk_barks.sh wraps it: it converts
## the WAVs to OGG in assets/audio/shared/ and imports them.
##   godot --path . --script res://tools/render_talk_barks.gd -- OUT_DIR

const TEXT := {"hm": "Hm?", "yes": "Yes?", "hey": "Hey!", "careful": "Careful!", "excuse_me": "Excuse me!"}  # i18n-ignore
const STT_SENTENCE := "Excuse me, could you tell me where the manager's office is?"  # i18n-ignore
const STT_VOICE := "am_adam"


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else ProjectSettings.globalize_path("res://.smoke/talk_barks")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var tts: Script = load("res://addons/best-tts/best_tts.gd") if ResourceLoader.exists("res://addons/best-tts/best_tts.gd") else null
	if tts == null or RenderingServer.get_rendering_device() == null:
		printerr("render_talk_barks: needs addons/best-tts and a GPU (run windowed)")
		quit(1)
		return
	var voices: Array[String] = []
	for v: String in TalkVoices.NAMED.values():
		if not v in voices:
			voices.append(v)
	for v in TalkVoices.POOL:
		if not v in voices:
			voices.append(v)
	var n := 0
	var t0 := Time.get_ticks_msec()
	for v in voices:
		for bark: String in TEXT:
			var clip: AudioStreamWAV = await tts.call("speak", TEXT[bark], v)
			if clip == null:
				printerr("render_talk_barks: %s %s failed" % [v, bark])
				quit(1)
				return
			clip.save_to_wav(out_dir.path_join("talk_%s_%s.wav" % [v, bark]))
			n += 1
	var s: AudioStreamWAV = await tts.call("speak", STT_SENTENCE, STT_VOICE)
	s.save_to_wav(out_dir.path_join("stt_test.wav"))
	print("render_talk_barks: %d barks for %d voices + stt_test.wav in %s (%d ms)" % [n, voices.size(), out_dir, Time.get_ticks_msec() - t0])
	tts.call("shutdown")
	quit(0)
