class_name TalkLog
extends Node
## "[talk]" log lines for "talk to anyone" (#383): tests, tools/talk_check.sh
## and the F3 overlay read them.
## Host: every perception write, every model request and every validated result,
## with a running request count. Every peer (this node, a child of the heist):
## every line received, as `[talk] recv utt=<id> npc=<name> action=<a> line_hash=<sha1 prefix>`,
## so host and client logs can be compared line by line.

## Model requests sent this session (host).
static var requests := 0
## Tests switch printing off.
static var quiet := false
## Print on a background thread (#383 playtest 3): a print costs 2 ms to a log
## file and ~13 ms to a pipe on Windows, and a group order logged 8 lines in
## one frame (a 200-300 ms hitch). Lines keep their order; shutdown() drains them.
static var threaded := true

static var _queue := PackedStringArray()
static var _mutex := Mutex.new()
static var _sem := Semaphore.new()
static var _thread: Thread
static var _stopping := false

var net: TalkNet


func _ready() -> void:
	if net != null:
		net.line_received.connect(_on_line)


func _on_line(utt_id: int, npc_path: NodePath, _voice: String, text: String, action: String, target: String) -> void:
	out("recv utt=%d npc=%s action=%s target=%s line_hash=%s" % [utt_id, npc_name(npc_path), action,
		target if target != "" else "-", line_hash(npc_name(npc_path), action, target, text)])


## The last part of an NPC's path ("Concierge").
static func npc_name(path: NodePath) -> String:
	return str(path.get_name(path.get_name_count() - 1)) if path.get_name_count() > 0 else "?"


## The hash both peers log for a line: npc, action, target and text (spec §8.1).
static func line_hash(npc: String, action: String, target: String, text: String) -> String:
	return ("%s|%s|%s|%s" % [npc, action, target, text]).sha1_text().left(10)


static func sha(text: String) -> String:
	return text.sha1_text().left(10)


static func out(line: String) -> void:
	if quiet:
		return
	if not threaded:
		print("[talk] " + line)
		return
	_mutex.lock()
	_queue.append("[talk] " + line)
	if _thread == null:
		_stopping = false
		_thread = Thread.new()
		_thread.start(_drain)
	_mutex.unlock()
	_sem.post()


static func _drain() -> void:
	while true:
		_sem.wait()
		_mutex.lock()
		var batch := _queue
		_queue = PackedStringArray()
		var stop := _stopping
		_mutex.unlock()
		if not batch.is_empty():
			print("\n".join(batch))
		if stop:
			return


## Print whatever is queued and stop the writer (at exit; out() starts it again).
static func shutdown() -> void:
	_mutex.lock()
	var th := _thread
	_thread = null
	_stopping = true
	_mutex.unlock()
	if th != null:
		_sem.post()
		th.wait_to_finish()


func _exit_tree() -> void:
	shutdown()


## Host: a memory was written.
static func memory(npc: String, e: Dictionary) -> void:
	out("mem npc=%s kind=%s about=%d source=%s overheard=%s text=\"%s\"" % [npc, e.kind, int(e.about_peer),
		str(e.source), str(e.get("overheard", false)), str(e.text).replace("\"", "'")])


## Host: a model request went out.
static func request(id: int, kind: String, root: int, depth: int, npcs: PackedStringArray, prompt: String, brain: String, claims: String) -> void:
	requests += 1
	out("request id=%d kind=%s root=%d depth=%d brain=%s npcs=%s prompt_sha=%s claims=%s requests=%d" % [id, kind, root,
		depth, brain, ",".join(npcs), sha(prompt), claims if claims != "" else "-", requests])


## Host: a model request came back (validated).
static func result(id: int, kind: String, latency_ms: int, summary: String) -> void:
	out("result id=%d kind=%s latency_ms=%d %s" % [id, kind, latency_ms, summary])
