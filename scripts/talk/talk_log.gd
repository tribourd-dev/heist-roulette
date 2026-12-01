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
	if not quiet:
		print("[talk] " + line)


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
