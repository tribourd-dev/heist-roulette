class_name WhisperServer
extends Node
## A resident whisper.cpp server for speech-to-text (#383 playtest 3: spawning
## whisper-cli per utterance reloads the model every time: 2.0 s for the first
## sentence, ~1.0 s after; the resident server answers in ~0.7 s on the dev PC).
## Runs on the speaker's own PC (STT never crosses the network), bound to
## 127.0.0.1 on a free port, using whisper-server from the same pinned b5907
## zip and the same model (base.en). Started once (e.g. when the talk UI loads),
## warmed with a short silent clip, then transcribe(wav, done) per utterance.
## The talk input (stt_whisper.gd, local-ai-voice) can call it instead of
## whisper-cli; with no server (missing, failed) it reports an error and the
## caller falls back to its per-utterance path.

const EXE := "bin/whisper/whisper-server"
const MODEL := "models/ggml-base.en.bin"
const WAIT := 30.0
const TIMEOUT := 10.0
const THREADS := 4

## "", "starting", "ready", "failed".
var status := ""
var port := 0
var warm_ms := -1

var _pid := 0
var _waited := 0.0
var _poll := 0.0
var _health: HTTPRequest
var _http: HTTPRequest
var _busy := false
var _done: Callable
var _sent := 0


## local_ai/ beside the exe (exported), else res://local_ai (as BrainLlama finds it;
## kept separate so this works on a client and in tools without the talk scripts).
static func root_dir() -> String:
	var beside := OS.get_executable_path().get_base_dir().path_join("local_ai")
	if FileAccess.file_exists(beside.path_join(MODEL)) or OS.has_feature("template"):
		return beside
	return ProjectSettings.globalize_path("res://local_ai")


static func exe(rel: String) -> String:
	var p := root_dir().path_join(rel)
	return p + ".exe" if OS.get_name() == "Windows" else p


## A free TCP port on 127.0.0.1.
static func free_port() -> int:
	var s := TCPServer.new()
	if s.listen(0, "127.0.0.1") != OK:
		return 19080 + randi() % 1000
	var p := s.get_local_port()
	s.stop()
	return p


## Are whisper-server and the model there? (local_ai/ beside the exe or in the project)
static func available() -> bool:
	return FileAccess.file_exists(root_dir().path_join(MODEL)) and FileAccess.file_exists(exe(EXE))


func is_ready() -> bool:
	return status == "ready" and not _busy


func _ready() -> void:
	_health = HTTPRequest.new()
	_health.timeout = 2.0
	_health.request_completed.connect(_on_health)
	add_child(_health)
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT
	_http.request_completed.connect(_on_answer)
	add_child(_http)


func start() -> void:
	if not available():
		status = "failed"
		return
	port = free_port()
	var args := PackedStringArray(["-m", root_dir().path_join(MODEL), "--host", "127.0.0.1",
		"--port", str(port), "-t", str(THREADS)])
	_pid = OS.create_process(exe(EXE), args, false)
	status = "starting" if _pid > 0 else "failed"
	_waited = 0.0
	print("[stt] whisper-server pid=%d port=%d status=%s" % [_pid, port, status])


func stop() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = 0
	status = ""


func _exit_tree() -> void:
	stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		stop()


func _process(delta: float) -> void:
	if status != "starting":
		return
	_waited += delta
	_poll -= delta
	if _waited > WAIT:
		print("[stt] whisper-server not up after %.0f s" % _waited)
		stop()
		status = "failed"
		return
	if _poll <= 0.0 and _health.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		_poll = 0.25
		_health.request("http://127.0.0.1:%d/" % port)


func _on_health(result: int, _code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if status != "starting" or result != HTTPRequest.RESULT_SUCCESS:
		return
	status = "ready"
	var started := Time.get_ticks_msec()
	# Warm: one short silent clip, so the first real sentence doesn't pay for it.
	transcribe_bytes(silent_wav(0.5), func(_text: String, _ms: int, _err: String) -> void:
		warm_ms = Time.get_ticks_msec() - started
		print("[stt] whisper-server ready after %.1f s, warm_ms=%d" % [_waited, warm_ms]))


## Transcribe a 16 kHz mono WAV file: done.call(text, latency_ms, error).
func transcribe(wav_path: String, done: Callable) -> void:
	var bytes := FileAccess.get_file_as_bytes(wav_path)
	if bytes.is_empty():
		done.call_deferred("", 0, "no file")
		return
	transcribe_bytes(bytes, done)


func transcribe_bytes(wav: PackedByteArray, done: Callable) -> void:
	if status != "ready" or _busy:
		done.call_deferred("", 0, "busy" if _busy else "not ready (%s)" % status)
		return
	var boundary := "----hr%d" % Time.get_ticks_usec()
	_busy = true
	_done = done
	_sent = Time.get_ticks_msec()
	var err := _http.request_raw("http://127.0.0.1:%d/inference" % port,
		["Content-Type: multipart/form-data; boundary=" + boundary], HTTPClient.METHOD_POST, multipart(wav, boundary))
	if err != OK:
		_busy = false
		_done = Callable()
		done.call_deferred("", 0, "http error %d" % err)


func _on_answer(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	var done := _done
	_done = Callable()
	if not done.is_valid():
		return
	var ms := Time.get_ticks_msec() - _sent
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		done.call("", ms, "result=%d code=%d" % [result, code])
		return
	done.call(clean(body.get_string_from_utf8()), ms, "")


## The multipart/form-data body for /inference: the WAV and response_format=text. Pure.
static func multipart(wav: PackedByteArray, boundary: String) -> PackedByteArray:
	var out := PackedByteArray()
	out.append_array(("--%s\r\nContent-Disposition: form-data; name=\"file\"; filename=\"say.wav\"\r\n" % boundary
		+ "Content-Type: audio/wav\r\n\r\n").to_utf8_buffer())
	out.append_array(wav)
	out.append_array(("\r\n--%s\r\nContent-Disposition: form-data; name=\"response_format\"\r\n\r\ntext\r\n--%s--\r\n"
		% [boundary, boundary]).to_utf8_buffer())
	return out


## Whisper's text output trimmed to one line ("[BLANK_AUDIO]" -> ""). Pure.
static func clean(text: String) -> String:
	var s := text.replace("\n", " ").replace("[BLANK_AUDIO]", "").strip_edges()
	while s.contains("  "):
		s = s.replace("  ", " ")
	return s


## A silent 16 kHz mono 16-bit WAV of `seconds`. Pure.
static func silent_wav(seconds: float) -> PackedByteArray:
	var samples := int(16000 * seconds)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var out := PackedByteArray()
	out.append_array("RIFF".to_ascii_buffer())
	out.append_array(_u32(36 + data.size()))
	out.append_array("WAVEfmt ".to_ascii_buffer())
	out.append_array(_u32(16))
	out.append_array(PackedByteArray([1, 0, 1, 0]))  # PCM, mono
	out.append_array(_u32(16000))
	out.append_array(_u32(32000))
	out.append_array(PackedByteArray([2, 0, 16, 0]))  # block align, bits
	out.append_array("data".to_ascii_buffer())
	out.append_array(_u32(data.size()))
	out.append_array(data)
	return out


static func _u32(v: int) -> PackedByteArray:
	return PackedByteArray([v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff])
