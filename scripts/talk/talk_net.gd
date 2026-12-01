class_name TalkNet
extends Node
## The network contract for talking to NPCs (docs/superpowers/specs/2026-12-01-local-ai-npc-talk-design.md).
## A child of the heist node, named "TalkNet". It only moves messages: the host's
## TalkDirector decides; every peer's NpcVoice shows and speaks.
##
## Client → host:  request_say(text, target_path, mode)
##   text: typed text or a whisper.cpp transcript (the same path for both).
##   target_path: the NPC addressed (MODE_DIRECT), or empty (MODE_GROUP).
## Host → everyone (same payload for every peer, so everyone sees the same result):
##   broadcast_ack(npc_path, peer_id, bark_id)   at once: a glance and a canned bark
##   broadcast_line(utt_id, npc_path, voice_id, text, action, target)
##     text may be empty (an action with no line). utt_id rises per line; a client
##     never plays a line older than the newest it has for that NPC.

## Who an utterance is for.
const MODE_DIRECT := 0
const MODE_GROUP := 1
## Longest text a player may send (spec §5.2).
const MAX_TEXT := 200

## Host only: a player said something (already sanitised).
signal say_requested(peer_id: int, text: String, target_path: NodePath, mode: int)
## Every peer: an NPC acknowledged a speaker (glance + canned bark).
signal ack_received(npc_path: NodePath, peer_id: int, bark_id: String)
## Every peer: an NPC's decided action and optional line.
signal line_received(utt_id: int, npc_path: NodePath, voice_id: String, text: String, action: String, target: String)

var heist: Node


## Strips control characters and markup, collapses whitespace and caps the length.
static func sanitise(text: String) -> String:
	var out := ""
	for c in text:
		var code := c.unicode_at(0)
		if code < 32 or code == 127:
			out += " "
		elif c == "[" or c == "]" or c == "<" or c == ">":
			continue
		else:
			out += c
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.strip_edges().left(MAX_TEXT)


## Call on any peer (the host included) to say something to an NPC or a group.
func say(text: String, target_path: NodePath, mode: int) -> void:
	var clean := sanitise(text)
	if clean.is_empty():
		return
	if multiplayer.is_server():
		say_requested.emit(multiplayer.get_unique_id(), clean, target_path, mode)
	else:
		request_say.rpc_id(1, clean, target_path, mode)


@rpc("any_peer", "call_remote", "reliable")
func request_say(text: String, target_path: NodePath, mode: int) -> void:
	if not multiplayer.is_server():
		return
	if mode != MODE_DIRECT and mode != MODE_GROUP:
		return
	var clean := sanitise(text)
	if clean.is_empty():
		return
	say_requested.emit(multiplayer.get_remote_sender_id(), clean, target_path, mode)


## Host: tell everyone an NPC noticed a speaker.
func send_ack(npc_path: NodePath, peer_id: int, bark_id: String) -> void:
	if multiplayer.is_server():
		broadcast_ack.rpc(npc_path, peer_id, bark_id)


## Host: tell everyone what an NPC does and says.
func send_line(utt_id: int, npc_path: NodePath, voice_id: String, text: String, action: String, target: String) -> void:
	if multiplayer.is_server():
		broadcast_line.rpc(utt_id, npc_path, voice_id, text, action, target)


@rpc("authority", "call_local", "reliable")
func broadcast_ack(npc_path: NodePath, peer_id: int, bark_id: String) -> void:
	ack_received.emit(npc_path, peer_id, bark_id)


@rpc("authority", "call_local", "reliable")
func broadcast_line(utt_id: int, npc_path: NodePath, voice_id: String, text: String, action: String, target: String) -> void:
	line_received.emit(utt_id, npc_path, voice_id, text, action, target)
