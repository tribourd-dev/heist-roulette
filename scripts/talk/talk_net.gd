class_name TalkNet
extends Node
## The network contract for talking to NPCs (docs/superpowers/specs/2026-12-01-local-ai-npc-talk-design.md).
## A child of the heist node, named "TalkNet". It only moves messages: the host's
## TalkDirector decides; every peer's NpcVoice shows and speaks.
##
## Client → host:  request_say(text, target_path, mode, aim_point, delivery)
##   delivery: a coarse client cue used for dialogue only.
##   text: typed text or a whisper.cpp transcript (the same path for both).
##   target_path: the NPC addressed (MODE_DIRECT), or empty (MODE_GROUP).
##   aim_point: where the speaker pointed when they started talking (optional,
##     Vector3.INF = none; capture it with aim_point_of() when typing or the talk
##     key starts). Said at gunpoint, the host's SpokenOrders uses it for "over there".
## Host → everyone (same payload for every peer, so everyone sees the same result):
##   broadcast_ack(npc_path, peer_id, bark_id)   at once: a glance and a canned bark
##   broadcast_line(utt_id, npc_path, voice_id, text, action, target, clip)
##     text may be empty (an action with no line). utt_id rises per line; a client
##     never plays a line older than the newest it has for that NPC. voice_id is
##     the NPC's recorded voice (TalkVoices), clip the take the host picked
##     (TalkLines.clip_id, e.g. "teller_vault_2"; "" for none): every peer plays that clip, or shows the
##     caption alone until it's recorded. Read it with clip_of(utt_id) while
##     line_received is being emitted.

## Who an utterance is for.
const MODE_DIRECT := 0
const MODE_GROUP := 1
## Longest text a player may send (spec §5.2).
const MAX_TEXT := 200
## How far aim_point_of() looks for the point a speaker points at.
const AIM_REACH := 20.0

## Host only: a player said something (already sanitised).
signal say_requested(peer_id: int, text: String, target_path: NodePath, mode: int, delivery: String)
## Every peer: an NPC acknowledged a speaker (glance + canned bark).
signal ack_received(npc_path: NodePath, peer_id: int, bark_id: String)
## The speaker only: nobody heard what they said (the reason, for the hint).
signal unheard(reason: String)
## Every peer: an NPC's decided action and optional line.
signal line_received(utt_id: int, npc_path: NodePath, voice_id: String, text: String, action: String, target: String)

var heist: Node
## Host: called first with (peer, text, target_path, mode, aim_point); when it
## returns true the utterance was taken as something else (an order at
## gunpoint, SpokenOrders) and doesn't reach say_requested.
var interceptor: Callable
## The clip of the line being emitted (utt_id -> clip), cleared after line_received.
var _clips := {}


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
## `aim_point`: where the speaker pointed when they started (aim_point_of());
## left out, it's taken now when the speaker is aiming down sights.
func say(text: String, target_path: NodePath, mode: int, aim_point := Vector3.INF, delivery := "neutral") -> void:
	var clean := sanitise(text)
	if clean.is_empty():
		return
	if not aim_point.is_finite():
		aim_point = _my_aim_point()
	if multiplayer.is_server():
		_deliver(multiplayer.get_unique_id(), clean, target_path, mode, aim_point, delivery)
	else:
		request_say.rpc_id(1, clean, target_path, mode, aim_point, delivery)


@rpc("any_peer", "call_remote", "reliable")
func request_say(text: String, target_path: NodePath, mode: int, aim_point := Vector3.INF, delivery := "neutral") -> void:
	if not multiplayer.is_server():
		return
	if mode != MODE_DIRECT and mode != MODE_GROUP:
		return
	var clean := sanitise(text)
	if clean.is_empty():
		return
	_deliver(multiplayer.get_remote_sender_id(), clean, target_path, mode, aim_point if aim_point.is_finite() else Vector3.INF, delivery)


## Host: an order at gunpoint (interceptor) or conversation (say_requested).
func _deliver(peer: int, clean: String, target_path: NodePath, mode: int, aim_point: Vector3, delivery := "neutral") -> void:
	if interceptor.is_valid() and interceptor.call(peer, clean, target_path, mode, aim_point):
		return
	var cue := delivery if delivery in ["forceful", "hesitant"] else "neutral"
	say_requested.emit(peer, clean, target_path, mode, cue)


## The floor or wall point `p` points at (head ray, world geometry only), or
## Vector3.INF when nothing is within AIM_REACH. Call it on the speaker's peer.
static func aim_point_of(p: Node3D) -> Vector3:
	if p == null or not p.is_inside_tree():
		return Vector3.INF
	var eye := HoldupLines.eye_of(p)
	var q := PhysicsRayQueryParameters3D.create(eye, eye + HoldupLines.aim_forward(p) * AIM_REACH, 1)
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3.INF


## This peer's aim point while aiming down sights, else INF.
func _my_aim_point() -> Vector3:
	if heist == null or not heist.has_method("get_player") or multiplayer.multiplayer_peer == null:
		return Vector3.INF
	var me: Node3D = heist.get_player(multiplayer.get_unique_id())
	return aim_point_of(me) if me != null and me.get("aiming") == true else Vector3.INF


## Host: tell everyone an NPC noticed a speaker.
func send_ack(npc_path: NodePath, peer_id: int, bark_id: String) -> void:
	if multiplayer.is_server():
		broadcast_ack.rpc(npc_path, peer_id, bark_id)


## Host: tell `peer` that nobody heard them ("far", "nobody"), so the talk box can say so.
func send_unheard(peer: int, reason: String) -> void:
	if not multiplayer.is_server():
		return
	if peer == multiplayer.get_unique_id():
		unheard.emit(reason)
	else:
		notify_unheard.rpc_id(peer, reason)


@rpc("authority", "call_remote", "reliable")
func notify_unheard(reason: String) -> void:
	unheard.emit(reason)


## Host: tell everyone what an NPC does and says, and which recorded take it is.
func send_line(utt_id: int, npc_path: NodePath, voice_id: String, text: String, action: String, target: String, clip := "") -> void:
	if multiplayer.is_server():
		broadcast_line.rpc(utt_id, npc_path, voice_id, text, action, target, clip)


## The recorded take of the line `utt_id` (during line_received), "" for none.
func clip_of(utt_id: int) -> String:
	return str(_clips.get(utt_id, ""))


@rpc("authority", "call_local", "reliable")
func broadcast_ack(npc_path: NodePath, peer_id: int, bark_id: String) -> void:
	ack_received.emit(npc_path, peer_id, bark_id)


@rpc("authority", "call_local", "reliable")
func broadcast_line(utt_id: int, npc_path: NodePath, voice_id: String, text: String, action: String, target: String, clip: String) -> void:
	_clips[utt_id] = clip
	line_received.emit(utt_id, npc_path, voice_id, text, action, target)
	_clips.erase(utt_id)
