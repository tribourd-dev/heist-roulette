class_name BrainLlama
extends Node
## The local model brain (#383, spec §5, §6, §10): runs llama-server
## (llama.cpp, Qwen3-4B) on the host, bound to 127.0.0.1 on a free port, and
## sends it one JSON-schema-constrained chat request per turn.
##
## - Finds local_ai/ beside the exported exe, else in the project.
## - Starts the Vulkan build first; if it isn't healthy within VULKAN_WAIT, the CPU build.
## - Polls /health, then warms the model with one tiny request (cold first
##   requests took 18 s in the spike).
## - One request at a time (the director never sends two); TIMEOUT seconds or
##   any error -> the caller falls back to the scripted brain for that turn.
## - Kills its process on exit and on leaving the tree; the PID is recorded in
##   user:// so a crashed session's server is killed at the next start.

const NAME := "llama"
const MODEL := "models/Qwen3-4B-Q4_K_M.gguf"
const VULKAN := "bin/llama-vulkan/llama-server"
const CPU := "bin/llama-cpu/llama-server"
const PID_FILE := "user://llama_server.pid"
const VULKAN_WAIT := 40.0
const CPU_WAIT := 90.0
const TIMEOUT := 8.0
## Output cap (#383 playtest: shorter turns). Qwen pretty-prints the JSON, so a
## turn with a 12-word line and two bystanders is ~70-85 tokens; 72 cut answers
## off mid-JSON in the first run. A cut-off answer falls back to the scripted brain.
## Flash attention stays "auto": forcing "-fa on" put it on the CPU on the
## dev PC's Vulkan build (~10 s a turn instead of ~1.7 s).
const MAX_TOKENS := 96
## (#383: presence_penalty 0.4 didn't stop a 4B model copying its last line and
## once pushed a line into Chinese; repeats are caught after the fact instead.)

## "starting", "ready", "failed" or "" (not started).
var status := ""
## Which build answered: "vulkan" or "cpu".
var build := ""
var port := 0
var warm_ms := -1
## The director's fixed system prompt: warming with it fills llama-server's
## prompt cache, so the first real turn doesn't pay for it (cold: 7-18 s).
var warm_system := ""

var _pid := 0
var _health: HTTPRequest
var _chat: HTTPRequest
var _waited := 0.0
var _poll := 0.0
var _health_busy := false
var _done: Callable
var _sent_ms := 0
var _warming := false


func brain_name() -> String:
	return NAME


## local_ai/ beside the exe (exported), else res://local_ai (editor, dev runs).
static func root_dir() -> String:
	var beside := OS.get_executable_path().get_base_dir().path_join("local_ai")
	if FileAccess.file_exists(beside.path_join(MODEL)) or OS.has_feature("template"):
		return beside  # an exported build looks only beside its exe
	return ProjectSettings.globalize_path("res://local_ai")


static func exe(rel: String) -> String:
	var p := root_dir().path_join(rel)
	return p + ".exe" if OS.get_name() == "Windows" else p


## Is the local AI there (the model and at least one server build)?
static func available() -> bool:
	var root := root_dir()
	return FileAccess.file_exists(root.path_join(MODEL)) and (FileAccess.file_exists(exe(VULKAN)) or FileAccess.file_exists(exe(CPU)))


func is_ready() -> bool:
	return status == "ready" and not _warming


func _ready() -> void:
	_health = HTTPRequest.new()
	_health.timeout = 2.0
	_health.request_completed.connect(_on_health)
	add_child(_health)
	_chat = HTTPRequest.new()
	_chat.timeout = TIMEOUT
	_chat.request_completed.connect(_on_chat)
	add_child(_chat)


## Start the server (Vulkan first).
func start() -> void:
	kill_stale()
	if FileAccess.file_exists(exe(VULKAN)):
		_launch(VULKAN, "vulkan")
	else:
		_launch(CPU, "cpu")


func _launch(rel: String, which: String) -> void:
	port = free_port()
	var args := PackedStringArray(["-m", root_dir().path_join(MODEL), "--host", "127.0.0.1", "--port", str(port),
		"-c", "4096", "--reasoning", "off", "--no-webui"])
	if which == "vulkan":
		args.append_array(["-ngl", "99"])
	_pid = OS.create_process(exe(rel), args, false)
	build = which
	_waited = 0.0
	status = "starting" if _pid > 0 else "failed"
	TalkLog.out("brain llama %s pid=%d port=%d status=%s" % [which, _pid, port, status])
	if _pid > 0:
		var f := FileAccess.open(PID_FILE, FileAccess.WRITE)
		if f != null:
			f.store_string(str(_pid))
	elif which == "vulkan" and FileAccess.file_exists(exe(CPU)):
		_launch(CPU, "cpu")


## A free TCP port on 127.0.0.1.
static func free_port() -> int:
	var s := TCPServer.new()
	if s.listen(0, "127.0.0.1") != OK:
		return 18080 + randi() % 1000
	var p := s.get_local_port()
	s.stop()
	return p


## A llama-server left by a crashed session: kill it if that PID is still a llama-server.
static func kill_stale() -> void:
	if not FileAccess.file_exists(PID_FILE):
		return
	var pid := FileAccess.get_file_as_string(PID_FILE).strip_edges().to_int()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PID_FILE))
	if pid <= 0:
		return
	var out := []
	if OS.get_name() == "Windows":
		OS.execute("tasklist", ["/FI", "PID eq %d" % pid, "/NH"], out)
	else:
		OS.execute("ps", ["-p", str(pid), "-o", "comm="], out)
	if not out.is_empty() and str(out[0]).contains("llama-server"):
		OS.kill(pid)
		TalkLog.out("brain llama killed a stale server pid=%d" % pid)


func stop() -> void:
	if _pid > 0:
		OS.kill(_pid)
		TalkLog.out("brain llama stopped pid=%d" % _pid)
		_pid = 0
		if FileAccess.file_exists(PID_FILE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PID_FILE))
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
	if _waited > (VULKAN_WAIT if build == "vulkan" else CPU_WAIT):
		TalkLog.out("brain llama %s not healthy after %.0f s" % [build, _waited])
		stop()
		if build == "vulkan" and FileAccess.file_exists(exe(CPU)):
			_launch(CPU, "cpu")
		else:
			status = "failed"
		return
	if _poll <= 0.0 and not _health_busy:
		_poll = 0.5
		_health_busy = true
		if _health.request("http://127.0.0.1:%d/health" % port) != OK:
			_health_busy = false


func _on_health(_result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_health_busy = false
	if code == 200 and status == "starting":
		status = "ready"
		TalkLog.out("brain llama %s healthy after %.1f s" % [build, _waited])
		_warm()


func _warm() -> void:
	_warming = true
	var started := Time.get_ticks_msec()
	var msgs: Array = []
	if warm_system != "":
		msgs.append({"role": "system", "content": warm_system})
	msgs.append({"role": "user", "content": "Say hi. /no_think"})
	_chat.timeout = 90.0  # the cold first pass is slow; only the warm-up may take it
	_post({"messages": msgs, "max_tokens": 4, "cache_prompt": true},
		func(_raw: String, _ms: int, err: String) -> void:
			_chat.timeout = TIMEOUT
			_warming = false
			warm_ms = Time.get_ticks_msec() - started
			TalkLog.out("brain ready llama build=%s warm_ms=%d err=%s" % [build, warm_ms, err if err != "" else "-"]))


## The request body for one turn. Pure.
static func body_for(req: Dictionary) -> Dictionary:
	return {
		"messages": [{"role": "system", "content": req.system}, {"role": "user", "content": req.user}],
		"response_format": {"type": "json_schema", "json_schema": {"name": req.get("schema_name", "turn"), "schema": req.schema}},
		"temperature": 0.7, "top_p": 0.8, "top_k": 20, "max_tokens": MAX_TOKENS, "cache_prompt": true,
	}


## The brain interface: answer through `done.call(raw_json, latency_ms, error)`.
func request(req: Dictionary, done: Callable) -> void:
	if not is_ready():
		done.call_deferred("", 0, "not ready (%s)" % status)
		return
	_post(body_for(req), func(raw: String, ms: int, err: String) -> void: done.call(scrub(raw, req), ms, err))


## Assistant-style refusals (#383 playtest 3: the teller said "I'm sorry, but I
## can't help with that." aloud). Lowercase fragments; never spoken.
const REFUSALS: Array[String] = ["i can't help with that", "i cannot help with that", "i can't help you with that",
	"i can't assist", "i cannot assist", "as an ai", "language model", "i'm sorry, but i can't", "i'm sorry, but i cannot",
	"i am sorry, but i cannot", "i am sorry, but i can't", "i'm unable to help", "i cannot fulfill", "i can't fulfill",
	"i cannot provide", "i can't provide", "i won't be able to help"]


## Is `line` the model refusing as an assistant rather than a character speaking? Pure.
static func is_refusal(line: String) -> bool:
	var low := line.to_lower().replace("’", "'")
	for r in REFUSALS:
		if low.contains(r):
			return true
	return false


## The answer with any refusal swapped for an in-character line (the reflex's
## line, else the role's scripted default; an order's reply is just dropped). Pure.
static func scrub(raw: String, req: Dictionary) -> String:
	var parsed = TalkDirector.parse_json(raw)
	if not parsed is Dictionary:
		return raw
	var changed := false
	var p = parsed.get("primary")
	if p is Dictionary and is_refusal(str(p.get("line", ""))):
		var fixed := str(req.get("fixed", ""))
		var line := SpokenOrders.reflex_line(fixed) if fixed != "" else ""
		p.line = line if line != "" else BrainScripted.DEFAULT_LINES.get(str(req.get("primary_role", "customer")), "Hm?")
		changed = true
	if is_refusal(str(parsed.get("reply", ""))):
		parsed.reply = ""
		changed = true
	if changed:
		TalkLog.out("refusal scrubbed id=%s" % str(req.get("id", "?")))
	return JSON.stringify(parsed) if changed else raw


func _post(body: Dictionary, done: Callable) -> void:
	_done = done
	_sent_ms = Time.get_ticks_msec()
	var err := _chat.request("http://127.0.0.1:%d/v1/chat/completions" % port, ["Content-Type: application/json"],
		HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		_done = Callable()
		done.call_deferred("", 0, "http error %d" % err)


func _on_chat(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var done := _done
	_done = Callable()
	if not done.is_valid():
		return
	var ms := Time.get_ticks_msec() - _sent_ms
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		done.call("", ms, "result=%d code=%d" % [result, code])
		return
	var parsed = TalkDirector.parse_json(body.get_string_from_utf8())
	if not parsed is Dictionary or not parsed.has("choices") or parsed.choices.is_empty():
		done.call("", ms, "bad response")
		return
	done.call(str(parsed.choices[0].get("message", {}).get("content", "")), ms, "")
