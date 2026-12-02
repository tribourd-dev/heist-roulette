class_name SttWhisper
extends Node
## Speech to text on the speaker's own PC (#383, spec §5.2): records the
## microphone while push-to-talk is held, resamples it to 16 kHz mono 16-bit,
## writes user://talk/ptt.wav and runs whisper.cpp's whisper-cli on a thread.
## The text then goes the same way as typed text (TalkNet.say). Audio never
## leaves this PC.
## - Capture: AudioStreamMicrophone on its own muted "TalkMic" bus with an
##   AudioEffectCapture. Voice chat (voice.gd) captures through Steam Voice, so
##   the two never share a device handle or a bus.
## - --dev-stt-file=PATH feeds a WAV file through the same resample → write →
##   whisper path, so speech input can be checked without a human.
## Logs `[stt] ms=<whisper ms> text="..."`.

signal transcribed(text: String)
signal failed(reason: String)

const RATE := 16000
const MIC_BUS := &"TalkMic"
## Longest recording kept (s).
const MAX_SECONDS := 15.0
const THREADS := 4

var _mic: AudioStreamPlayer
var _capture: AudioEffectCapture
var _recording := false
var _rec := PackedFloat32Array()
var _thread: Thread
var _busy := false


# --- Pure helpers (unit-tested) -------------------------------------------------

## Mono floats at `src_rate` → mono floats at `dst_rate`. Box-averages over the
## source span of each output sample (a cheap anti-alias filter when shrinking),
## linear interpolation when growing.
static func resample(src: PackedFloat32Array, src_rate: int, dst_rate: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if src.is_empty() or src_rate <= 0 or dst_rate <= 0:
		return out
	if src_rate == dst_rate:
		return src.duplicate()
	var ratio := float(src_rate) / float(dst_rate)
	var n := int(floor(src.size() / ratio))
	out.resize(n)
	if ratio > 1.0:
		for i in n:
			var a := int(i * ratio)
			var b := mini(int((i + 1) * ratio), src.size())
			var s := 0.0
			for j in range(a, b):
				s += src[j]
			out[i] = s / maxf(1.0, float(b - a))
	else:
		for i in n:
			var x := i * ratio
			var a := int(x)
			var b := mini(a + 1, src.size() - 1)
			out[i] = lerpf(src[a], src[b], x - a)
	return out


## A 16-bit PCM mono WAV file of `samples` (-1..1) at `rate`.
static func wav_bytes(samples: PackedFloat32Array, rate: int) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var h := PackedByteArray()
	h.resize(44)
	h.encode_u32(0, 0x46464952)  # "RIFF"
	h.encode_u32(4, 36 + data.size())
	h.encode_u32(8, 0x45564157)  # "WAVE"
	h.encode_u32(12, 0x20746d66)  # "fmt "
	h.encode_u32(16, 16)
	h.encode_u16(20, 1)  # PCM
	h.encode_u16(22, 1)  # mono
	h.encode_u32(24, rate)
	h.encode_u32(28, rate * 2)
	h.encode_u16(32, 2)
	h.encode_u16(34, 16)
	h.encode_u32(36, 0x61746164)  # "data"
	h.encode_u32(40, data.size())
	return h + data


## Reads a PCM 16-bit WAV (any rate, any channel count) → {"rate", "samples"}
## (mono floats), or {} if it isn't one.
static func decode_wav(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 44 or bytes.decode_u32(0) != 0x46464952 or bytes.decode_u32(8) != 0x45564157:
		return {}
	var pos := 12
	var channels := 0
	var rate := 0
	var bits := 0
	while pos + 8 <= bytes.size():
		var id := bytes.decode_u32(pos)
		var size := bytes.decode_u32(pos + 4)
		var body := pos + 8
		if id == 0x20746d66:  # "fmt "
			if bytes.decode_u16(body) != 1:
				return {}  # not PCM
			channels = bytes.decode_u16(body + 2)
			rate = bytes.decode_u32(body + 4)
			bits = bytes.decode_u16(body + 14)
		elif id == 0x61746164:  # "data"
			if channels <= 0 or bits != 16:
				return {}
			var frames := mini(size, bytes.size() - body) / (2 * channels)
			var out := PackedFloat32Array()
			out.resize(frames)
			for f in frames:
				var s := 0.0
				for c in channels:
					s += bytes.decode_s16(body + (f * channels + c) * 2) / 32768.0
				out[f] = s / channels
			return {"rate": rate, "samples": out}
		pos = body + size + (size & 1)
	return {}


## whisper-cli's stdout (-nt -np) → one clean line: no blank-audio or sound
## tags ("[BLANK_AUDIO]", "(music)"), single spaces.
static func clean_transcript(raw: String) -> String:
	var re := RegEx.new()
	re.compile("\\[[^\\]]*\\]|\\([^)]*\\)|\\*[^*]*\\*")
	var t := re.sub(raw, " ", true)
	t = t.replace("\r", " ").replace("\n", " ").replace("\t", " ")
	while t.contains("  "):
		t = t.replace("  ", " ")
	return t.strip_edges()


# --- Recording ---------------------------------------------------------------------

## whisper.cpp and its model are present.
static func available() -> bool:
	return TalkLocalAI.stt_available()


func is_recording() -> bool:
	return _recording


func is_busy() -> bool:
	return _busy


func start_recording() -> bool:
	if _recording or _busy or DisplayServer.get_name() == "headless":
		return false
	if not ProjectSettings.get_setting("audio/driver/enable_input", false):
		failed.emit("mic input is off")  # i18n-ignore (dev reason; the player sees TalkInput's hint)
		return false
	_ensure_mic()
	_capture.clear_buffer()
	_rec = PackedFloat32Array()
	_mic.play()
	_recording = true
	return true


## Stops recording and transcribes what was said (transcribed / failed follow).
func stop_recording() -> void:
	if not _recording:
		return
	_drain()
	_recording = false
	_mic.stop()
	transcribe_samples(_rec, int(AudioServer.get_mix_rate()))


func cancel_recording() -> void:
	if _recording:
		_recording = false
		_mic.stop()
		_rec = PackedFloat32Array()


func _process(_delta: float) -> void:
	if _recording:
		_drain()
		if _rec.size() > MAX_SECONDS * AudioServer.get_mix_rate():
			stop_recording()


func _drain() -> void:
	var n := _capture.get_frames_available()
	if n <= 0:
		return
	var frames := _capture.get_buffer(n)
	var start := _rec.size()
	_rec.resize(start + frames.size())
	for i in frames.size():
		_rec[start + i] = (frames[i].x + frames[i].y) * 0.5


func _ensure_mic() -> void:
	if _mic != null:
		return
	var bus := AudioServer.get_bus_index(MIC_BUS)
	if bus < 0:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, MIC_BUS)
		AudioServer.set_bus_mute(bus, true)  # we read it; nobody hears it
	_capture = null
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectCapture:
			_capture = AudioServer.get_bus_effect(bus, i)
	if _capture == null:
		_capture = AudioEffectCapture.new()
		_capture.buffer_length = 1.0
		AudioServer.add_bus_effect(bus, _capture)
	_mic = AudioStreamPlayer.new()
	_mic.name = "TalkMic"
	_mic.stream = AudioStreamMicrophone.new()
	_mic.bus = MIC_BUS
	add_child(_mic)


# --- Transcription -------------------------------------------------------------------

## A WAV file through the same path as the microphone (--dev-stt-file).
func transcribe_file(path: String) -> bool:
	var bytes := FileAccess.get_file_as_bytes(path)
	var wav := decode_wav(bytes)
	if wav.is_empty():
		failed.emit("not a 16-bit PCM WAV: %s" % path)  # i18n-ignore (dev reason; the player sees TalkInput's hint)
		return false
	return transcribe_samples(wav.samples, wav.rate)


func transcribe_samples(samples: PackedFloat32Array, rate: int) -> bool:
	if _busy:
		failed.emit("busy")  # i18n-ignore (dev reason; the player sees TalkInput's hint)
		return false
	if not available():
		failed.emit("no local AI")  # i18n-ignore (dev reason; the player sees TalkInput's hint)
		return false
	if samples.size() < rate / 4:
		failed.emit("too short")  # i18n-ignore (dev reason; the player sees TalkInput's hint)
		return false
	var pcm := resample(samples, rate, RATE)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://talk"))
	var wav_path := ProjectSettings.globalize_path("user://talk/ptt.wav")
	var f := FileAccess.open(wav_path, FileAccess.WRITE)
	if f == null:
		failed.emit("can't write the recording")  # i18n-ignore (dev reason; the player sees TalkInput's hint)
		return false
	f.store_buffer(wav_bytes(pcm, RATE))
	f.close()
	var args := PackedStringArray(["-m", TalkLocalAI.whisper_model(), "-f", wav_path, "-nt", "-np", "-l", "en", "-t", str(THREADS)])
	_busy = true
	_thread = Thread.new()
	_thread.start(_run.bind(TalkLocalAI.whisper_exe(), args))
	return true


## Worker thread: run whisper-cli and hand the result back to the main thread.
func _run(exe: String, args: PackedStringArray) -> void:
	var t0 := Time.get_ticks_msec()
	var out: Array = []
	var code := OS.execute(exe, args, out, false)
	_done.call_deferred(code, "".join(out), Time.get_ticks_msec() - t0)


func _done(code: int, raw: String, ms: int) -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	_busy = false
	var text := clean_transcript(raw)
	print("[stt] ms=%d text=\"%s\"" % [ms, text])
	if code != 0:
		failed.emit("whisper exited with %d" % code)  # i18n-ignore (dev reason; the player sees TalkInput's hint)
	elif text.is_empty():
		failed.emit("nothing heard")  # i18n-ignore (dev reason; the player sees TalkInput's hint)
	else:
		transcribed.emit(text)


func _exit_tree() -> void:
	cancel_recording()
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
