class_name SttWhisper
extends Node
## Speech to text on the speaker's own PC (#383, spec §5.2): records the
## microphone while push-to-talk is held, resamples it to 16 kHz mono 16-bit,
## writes user://talk/ptt.wav and transcribes it with a resident whisper-server
## (WhisperServer, started and warmed when the talk input is ready: the
## per-utterance whisper-cli reloaded the model every time, 2.0 s for the first
## sentence and ~1.0 s after vs ~0.7 s resident). whisper-cli on a thread stays
## the fallback while the server starts or if it fails.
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

var delivery := "neutral"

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
## The resident server (null when local AI is absent or nobody here can speak):
## tiny.en, for short recordings.
var server: WhisperServer
## A second resident server with base.en for long recordings (null when only one
## model is present). Short orders go to the fast one; long sentences, which wait
## on the NPC's model turn anyway, get the more accurate one.
var server_long: WhisperServer
## Off for now (owner's call, 2026-12-02): tiny.en takes everything. true starts
## the base.en server too and sends long sentences to it (tested: exact on the
## long clips tiny.en got a word wrong, ~0.85 s; short orders stay on tiny.en).
const DUAL_MODEL := false
## Recordings with at least this much speech (seconds, quiet ends trimmed) go
## to server_long. Short orders ("Everybody get on the ground!") are ~1.5-2.5 s.
const LONG_SECONDS := 3.0
## Below this level a sample counts as quiet when trimming the ends.
const QUIET := 0.02
var _pending_server: WhisperServer
## A recording waiting for a server that's still starting (at most SERVER_WAIT s).
const SERVER_WAIT := 3.0
var _pending := ""
var _pending_t := 0.0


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

func _ready() -> void:
	_start_server.call_deferred()  # after the dev flags are read


## Every peer that may speak: a window (a player), or a headless dev run
## feeding a WAV (--dev-stt-file). Headless checks otherwise skip it.
func _start_server() -> void:
	if server == null and available() and (DisplayServer.get_name() != "headless" or Network.dev_stt_file != ""):
		server = WhisperServer.new()
		server.name = "WhisperServer"
		add_child(server)
		if server.available():
			server.start()
		var long_model := TalkLocalAI.whisper_model_long()
		if DUAL_MODEL and long_model != "" and server.status != "failed":
			server_long = WhisperServer.new()
			server_long.name = "WhisperServerLong"
			server_long.model_path = long_model
			add_child(server_long)
			server_long.start()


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


func _process(delta: float) -> void:
	if _pending != "":
		_pending_t += delta
		var ps := _pending_server
		if ps == null or not ps.starting() or _pending_t > SERVER_WAIT:
			var wav := _pending
			_pending = ""
			_pending_server = null
			if ps != null and ps.is_ready():
				ps.transcribe(wav, func(text: String, ms: int, err: String) -> void: _on_server(wav, text, ms, err, ps))
			else:
				_run_cli(wav)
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
	delivery = speech_delivery(pcm)
	_busy = true
	var seconds := speech_seconds(samples, rate)
	var s := _server_for(seconds)
	print("[stt] speech=%.1fs -> %s" % [seconds, s.model_path.get_file().get_basename() if s != null else "cli"])
	match route(s != null and s.is_ready(), s != null and s.starting()):
		"server":
			s.transcribe(wav_path, func(text: String, ms: int, err: String) -> void: _on_server(wav_path, text, ms, err, s))
		"wait":
			_pending = wav_path  # warming up: worth a short wait (_process)
			_pending_server = s
			_pending_t = 0.0
		_:
			_run_cli(wav_path)
	return true


## A coarse delivery cue from 20 ms frames. Quiet lead-in and release are excluded.
static func speech_delivery(samples: PackedFloat32Array) -> String:
	var voiced := 0
	var strong := 0
	var first := -1
	var last := -1
	const FRAME := 320  # 20 ms at RATE (16 kHz)
	for start in range(0, samples.size() - FRAME + 1, FRAME):
		var energy := 0.0
		for i in range(start, start + FRAME):
			energy += samples[i] * samples[i]
		var rms := sqrt(energy / FRAME)
		if rms < 0.018:
			continue
		if first == -1:
			first = start
		last = start
		voiced += 1
		if rms >= 0.13:
			strong += 1
	if voiced < 12:
		return "neutral"
	if float(strong) / voiced >= 0.55:
		return "forceful"
	var span := (last - first) / float(FRAME) + 1.0
	if span >= 35.0 and float(voiced) / span < 0.48:
		return "hesitant"
	return "neutral"


## Speech duration with quiet lead-in and release trimmed.
static func speech_seconds(samples: PackedFloat32Array, rate: int) -> float:
	var first := 0
	while first < samples.size() and absf(samples[first]) < QUIET:
		first += 1
	var last := samples.size() - 1
	while last > first and absf(samples[last]) < QUIET:
		last -= 1
	return maxf(0.0, float(last - first + 1)) / float(rate) if first < samples.size() else 0.0


## Which resident server takes a recording of `seconds`.
func _server_for(seconds: float) -> WhisperServer:
	var use_long := pick_long(seconds, server != null and (server.is_ready() or server.starting()),
		server_long != null and (server_long.is_ready() or server_long.starting()))
	return server_long if use_long else server


## Long recordings go to the accurate model when it's up; when only one server
## is up, it takes everything. Pure.
static func pick_long(seconds: float, fast_up: bool, long_up: bool) -> bool:
	if not long_up:
		return false
	return seconds >= LONG_SECONDS or not fast_up


## Where a recording goes: the resident server when it's ready, a short wait
## while it starts or warms, else whisper-cli (no server, or it failed). Pure.
static func route(server_ready: bool, server_starting: bool) -> String:
	if server_ready:
		return "server"
	return "wait" if server_starting else "cli"


## The resident server answered; on an error, whisper-cli gets the same file.
func _on_server(wav_path: String, text: String, ms: int, err: String, by: WhisperServer = null) -> void:
	if err != "":
		print("[stt] server error (%s): whisper-cli instead" % err)
		_run_cli(wav_path)
		return
	_busy = false
	var clean := clean_transcript(text)
	print("[stt] ms=%d via=server model=%s text=\"%s\"" % [ms, by.model_path.get_file().get_basename() if by != null else "?", clean])
	if clean.is_empty():
		failed.emit("nothing heard")  # i18n-ignore (dev reason; the player sees TalkInput's hint)
	else:
		transcribed.emit(clean)


func _run_cli(wav_path: String) -> void:
	var args := PackedStringArray(["-m", TalkLocalAI.whisper_model(), "-f", wav_path, "-nt", "-np", "-l", "en", "-t", str(THREADS)])
	_thread = Thread.new()
	_thread.start(_run.bind(TalkLocalAI.whisper_exe(), args))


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
	print("[stt] ms=%d via=cli text=\"%s\"" % [ms, text])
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
