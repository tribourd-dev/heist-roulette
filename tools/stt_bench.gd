extends SceneTree
## STT latency bench (#383 playtest 3): a resident whisper-server (WhisperServer)
## on each WAV given after --, printing "[stt-bench] ms=… text=…" per file.
## godot --headless --path . -s tools/stt_bench.gd -- a.wav b.wav

var _files: PackedStringArray
var _ws: WhisperServer
var _i := 0
var _t0 := 0


func _initialize() -> void:
	_files = OS.get_cmdline_user_args()
	_ws = WhisperServer.new()
	root.add_child(_ws)
	_t0 = Time.get_ticks_msec()
	_ws.start()


func _process(_delta: float) -> bool:
	if _ws.status == "failed":
		print("[stt-bench] FAIL: whisper-server didn't start")
		return true
	if _ws.warm_ms < 0 or not _ws.is_ready():
		return false
	if _i >= _files.size():
		print("[stt-bench] done: start to warm %d ms" % (Time.get_ticks_msec() - _t0))
		_ws.stop()
		return true
	var f := _files[_i]
	_i += 1
	_ws.transcribe(f, func(text: String, ms: int, err: String) -> void:
		print("[stt-bench] ms=%d text=\"%s\" err=%s file=%s" % [ms, text, err if err != "" else "-", f.get_file()]))
	return false
