class_name NpcVoice
extends Node
## Every peer: how NPCs answer when players talk to them (#383; pre-recorded
## lines since the owner's 2026-12-03 decision). A child of the heist named
## "NpcVoice"; listens to TalkNet.
## - ack_received: the NPC's "Hm?" / "Yes?"… from its recorded voice
##   (assets/audio/shared/talk_<voice>_<bark>_1.ogg), else the older bundled clip
##   (assets/audio/shared/talk_<kokoro>_<bark>.ogg). Instant, nothing shown.
## - line_received: the subtitle and caption at once (NpcTalk.show_line,
##   translated), then the take the host picked (TalkNet.clip_of) plays from the
##   NPC's head on the Voice bus (voice ducking applies), with voice chat's
##   distance curve and wall muffle, and the toon mouth moves for the clip's own
##   length. No clip recorded yet: the caption alone, the mouth moving for
##   TalkLines.estimate_secs(); a debug build says so once per situation.
## - No overlap: each NPC keeps its newest utt_id; a newer line stops the audio.
## - Dev only (--talk-brain=llama): a model's own words (no clip) are synthesised
##   with Kokoro (best-tts) when the addon is installed. Never in a default run.
## Logs `[voice] utt=<id> npc=<name> clip=<id> first_audio_ms=<ms>` on every peer.

## Play only within this distance of the listener (m).
const HEAR_RANGE := 20.0
## A synthesis that finishes later than this after its line arrived is dropped.
const MAX_AGE_MS := 6000
const HEAD_Y := 1.6
const OCCLUDE_EVERY := 0.15
const LEGACY_BARK_DIR := "res://assets/audio/shared/"
## The instant reactions (TalkLines.SHARED situations).
const BARKS: Array[String] = ["hm", "yes", "hey", "careful", "excuse_me"]

var heist: Node
## Dev live-voice mode: best-tts can synthesise on this peer.
var tts_on := false

var _tts: Script = null
## npc instance id -> newest utt_id seen.
var _latest := {}
## npc instance id -> voice id (last one the host sent, else derived).
var _voice_of := {}
## npc instance id -> {"req": Request, "utt": int, "t0": int}
var _pending := {}
## npc instance id -> AudioStreamPlayer3D
var _players := {}
## npc instance id -> utt being played (0 = a bark)
var _playing_utt := {}
var _occl_t := 0.0
## Lines waiting to be synthesised while this PC's model answers (dev mode only).
var _held := {}
## The longest a line waits for the model before it's synthesised anyway (s).
const HOLD_MAX := 2.0
var _clip_cache := {}
static var _announced := false
## Situations already reported as not recorded yet (debug builds, once each).
static var _warned := {}


## Builds the client side of talking to NPCs under the heist: this node, the
## text box / push-to-talk (TalkInput) and, with --dev-talk-voices, the host's
## test lines. One line in heist.gd.
static func attach(h: Node) -> void:
	var v := NpcVoice.new()
	v.name = "NpcVoice"
	v.heist = h
	h.add_child(v)
	var input := TalkInput.new()
	input.name = "TalkInput"
	input.heist = h
	h.add_child(input)


## Live synthesis only when a dev run asks for the model by name.
static func live_voices_wanted() -> bool:
	return Network.dev_talk_brain == "llama"


func _ready() -> void:
	add_to_group("npc_voice")
	if live_voices_wanted():
		_tts = TalkLocalAI.tts_script()
		tts_on = TalkLocalAI.warm_up_tts()  # dev: during level load (spec §5.6)
	if not _announced:
		_announced = true
		print("[voice] recorded lines%s" % (" + live tts (dev)" if tts_on else ""))
	_connect.call_deferred()


func _connect() -> void:
	if Network.dev_talk_voices and heist != null and heist.get_node_or_null("DevTalkVoices") == null:
		var d: Node = load("res://scripts/talk/dev_talk_voices.gd").new()
		d.name = "DevTalkVoices"
		d.set("heist", heist)
		heist.add_child(d)
	var net := _net()
	if net == null:
		return
	if not net.ack_received.is_connected(_on_ack):
		net.ack_received.connect(_on_ack)
		net.line_received.connect(_on_line)


func _net() -> Node:
	return heist.get_node_or_null("TalkNet") if heist != null else null


# --- Pure rules (unit-tested) ---------------------------------------------------

## A line with this utt_id replaces what the NPC is saying (newer only).
static func is_newer(latest: int, utt: int) -> bool:
	return utt > latest


## A finished synthesis plays only if it's still the newest and not stale.
static func should_play(latest: int, utt: int, received_ms: int, now_ms: int) -> bool:
	return utt == latest and now_ms - received_ms < MAX_AGE_MS


## The recorded ack clip for a voice ("" if the bark id is unknown).
static func bark_path(voice: String, bark: String) -> String:
	if not bark in BARKS:
		return ""
	return TalkLines.clip_path(TalkLines.clip_id(voice, bark, 1))


## The older bundled ack (a Kokoro rendering) standing in until `voice` records its own.
static func legacy_bark_path(voice: String, bark: String) -> String:
	if not bark in BARKS:
		return ""
	return LEGACY_BARK_DIR + "talk_%s_%s.ogg" % [TalkVoices.kokoro(voice), bark]


## The voice an NPC speaks with when the host didn't say (acks carry none).
static func voice_for(npc: Node, layout_seed: int) -> String:
	return TalkVoices.for_node(npc, layout_seed)


## How long the mouth moves for a line: the clip's length, else an estimate from the words. Pure.
static func mouth_secs(clip: AudioStream, text: String) -> float:
	if clip != null and clip.get_length() > 0.0:
		return clip.get_length()
	return TalkLines.estimate_secs(text)


## Debug builds: say once per situation that a clip isn't recorded yet. True the first time.
static func note_missing(clip: String) -> bool:
	var situation := TalkLines.situation_of(clip)
	if situation == "" or _warned.has(situation):
		return false
	_warned[situation] = true
	if OS.is_debug_build():
		print("[voice] not recorded yet: %s (e.g. %s; captions only, see docs/audio/npc-voice-lines.csv)" % [situation, TalkLines.clip_file(clip)])
	return true


# --- Every peer -----------------------------------------------------------------

func _resolve(path: NodePath) -> Node3D:
	if path.is_empty():
		return null
	var n: Node = null
	if path.is_absolute():
		n = get_tree().root.get_node_or_null(path)
	elif heist != null:
		n = heist.get_node_or_null(path)
	return n as Node3D


func _on_ack(npc_path: NodePath, _peer_id: int, bark_id: String) -> void:
	var npc := _resolve(npc_path)
	if npc == null:
		return
	var key := npc.get_instance_id()
	var p: AudioStreamPlayer3D = _players.get(key)
	if p != null and p.playing and _playing_utt.get(key, 0) > 0:
		return  # mid-sentence: the glance is enough
	var voice: String = _voice_of.get(key, voice_for(npc, int(heist.get("layout_seed"))))
	var clip := _bark(voice, bark_id)
	if clip == null:
		return
	_play(npc, clip, 0)


func _bark(voice: String, bark: String) -> AudioStream:
	var own := bark_path(voice, bark)
	if own == "":
		return null
	var s := _load(own)
	return s if s != null else _load(legacy_bark_path(voice, bark))


func _load(path: String) -> AudioStream:
	if path == "":
		return null
	if not _clip_cache.has(path):
		_clip_cache[path] = load(path) as AudioStream if ResourceLoader.exists(path) else null
	return _clip_cache[path]


func _on_line(utt_id: int, npc_path: NodePath, voice_id: String, text: String, action: String, _target: String) -> void:
	var t0 := Time.get_ticks_msec()
	var net := _net()
	var clip_id: String = net.clip_of(utt_id) if net != null and net.has_method("clip_of") else ""
	var npc := _resolve(npc_path)
	if npc == null:
		return
	var key := npc.get_instance_id()
	if not is_newer(int(_latest.get(key, -1)), utt_id):
		print("[voice] utt=%d npc=%s stale (newest %d)" % [utt_id, npc.name, _latest.get(key, -1)])
		return
	_latest[key] = utt_id
	if voice_id != "":
		_voice_of[key] = voice_id
	_stop(key)
	var line := text.strip_edges()
	if line.is_empty():
		return
	_show(npc, I18n.t(line) if clip_id != "" else line)  # a table line is translatable; a model's isn't
	if clip_id != "":
		var stream := _load(TalkLines.clip_path(clip_id))
		if stream == null:
			note_missing(clip_id)
			mouth(npc, mouth_secs(null, line))
			print("[voice] utt=%d npc=%s clip=%s first_audio_ms=-1 (caption only)" % [utt_id, npc.name, clip_id])
			return
		var dist := _listener_distance(npc)
		if dist > HEAR_RANGE:
			mouth(npc, mouth_secs(stream, line))
			print("[voice] utt=%d npc=%s clip=%s first_audio_ms=-1 (out of range %.0f m)" % [utt_id, npc.name, clip_id, dist])
			return
		_play(npc, stream, utt_id)
		print("[voice] utt=%d npc=%s clip=%s first_audio_ms=%d" % [utt_id, npc.name, clip_id, Time.get_ticks_msec() - t0])
		return
	mouth(npc, mouth_secs(null, line))
	if not tts_on:
		print("[voice] utt=%d npc=%s clip=- first_audio_ms=-1 (caption only)" % [utt_id, npc.name])
		return
	# Dev live-voice mode: a model's own words.
	if _listener_distance(npc) > HEAR_RANGE:
		return
	var pace := line_pace(action, line)
	var voice := TalkVoices.kokoro(voice_id)
	if not bool(_tts.call("has_voice", voice)):
		voice = TalkVoices.kokoro(TalkVoices.FALLBACK)
	if hold_for_model(_model_busy(), 0.0):
		_held[key] = {"line": line, "voice": voice, "utt": utt_id, "t0": t0, "npc": npc, "waited": 0.0, "pace": pace}
		return
	_synth(key, line, voice, utt_id, t0, npc, pace)


## Is a voice being synthesised on this PC right now? (TalkDirector waits for it.)
func synthesizing() -> bool:
	return not _pending.is_empty()


## The GPU turn-taking rule (dev mode): hold a new synthesis while this PC's
## model answers, at most HOLD_MAX s. Pure.
static func hold_for_model(model_busy: bool, waited: float) -> bool:
	return model_busy and waited < HOLD_MAX


func _model_busy() -> bool:
	if not TalkDirector.gpu_gate or heist == null:
		return false
	var d := heist.get_node_or_null("TalkDirector")
	return d != null and d.has_method("model_busy") and d.model_busy()


## Modest delivery changes keep each character's voice recognizable (dev synthesis).
static func line_pace(action: String, line: String) -> float:
	if action in ["call_guard", "argue", "block"] or line.ends_with("!"):
		return 1.06
	if action in ["hands_up", "get_down", "open_vault"] or "…" in line:
		return 0.95
	return 1.0


func _synth(key: int, line: String, voice: String, utt_id: int, t0: int, npc: Node3D, pace: float) -> void:
	var req: Object = _tts.call("say", line, voice)
	if req == null:
		return
	_pending[key] = {"req": req, "utt": utt_id, "t0": t0}
	req.connect("finished", _on_synth.bind(key, utt_id, t0, npc, pace), CONNECT_ONE_SHOT)


func _on_synth(clip: AudioStream, key: int, utt: int, t0: int, npc: Node3D, pace: float) -> void:
	var pend: Dictionary = _pending.get(key, {})
	if pend.get("utt", -1) == utt:
		_pending.erase(key)
	var now := Time.get_ticks_msec()
	if clip == null or not is_instance_valid(npc):
		return
	if not should_play(int(_latest.get(key, -1)), utt, t0, now):
		return
	_play(npc, clip, utt, pace)
	print("[voice] utt=%d npc=%s clip=tts first_audio_ms=%d" % [utt, npc.name, Time.get_ticks_msec() - t0])


## Stops what the NPC is saying (and, in dev mode, its pending synthesis).
func _stop(key: int) -> void:
	_held.erase(key)
	var pend: Dictionary = _pending.get(key, {})
	if not pend.is_empty():
		_pending.erase(key)
		var req: Object = pend.get("req")
		if req != null:
			req.call("cancel")
	var p: AudioStreamPlayer3D = _players.get(key)
	if p != null and is_instance_valid(p) and p.playing:
		p.stop()
		mouth(p.get_parent() as Node3D, 0.0)


func _show(npc: Node3D, text: String) -> void:
	var talk := heist.get_node_or_null("NpcTalk")
	if talk != null and talk.has_method("show_line"):
		talk.show_line(npc, text, NpcLines.line_time(text))


## The NPC's toon body moves its mouth for `seconds` (0 stops it; #383).
static func mouth(npc: Node3D, seconds: float) -> void:
	var b = npc.get("npc_body") if npc != null else null
	if b is ToonBody:
		b.speak(seconds)


func _play(npc: Node3D, clip: AudioStream, utt: int, pace := 1.0) -> void:
	var key := npc.get_instance_id()
	var p: AudioStreamPlayer3D = _players.get(key)
	if p == null or not is_instance_valid(p):
		p = AudioStreamPlayer3D.new()
		p.name = "TalkVoice"
		p.position.y = HEAD_Y
		p.bus = &"Voice"
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED  # VoiceRules' curve, as voice chat
		p.max_distance = VoiceRules.SILENT_RANGE
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		npc.add_child(p)
		_players[key] = p
	p.pitch_scale = pace
	p.stream = clip
	mouth(npc, mouth_secs(clip, "") / maxf(pace, 0.1))  # as long as the voice
	_playing_utt[key] = utt
	_occlude(npc, p)
	p.play()


func _process(delta: float) -> void:
	for key in _held.keys():
		var h: Dictionary = _held[key]
		h.waited += delta
		if not is_instance_valid(h.npc):
			_held.erase(key)
		elif not hold_for_model(_model_busy(), h.waited):
			_held.erase(key)
			_synth(key, h.line, h.voice, h.utt, h.t0, h.npc, h.pace)
	_occl_t += delta
	if _occl_t < OCCLUDE_EVERY:
		return
	_occl_t = 0.0
	for key in _players.keys():
		var p: AudioStreamPlayer3D = _players[key]
		if not is_instance_valid(p):
			_players.erase(key)
			continue
		if p.playing:
			_occlude(p.get_parent() as Node3D, p)


## Voice chat's loudness for the listener's distance, quieter and duller through a wall.
func _occlude(npc: Node3D, p: AudioStreamPlayer3D) -> void:
	var from := _listener_pos()
	if from == Vector3.INF or npc == null:
		return
	var head := npc.global_position + Vector3(0, HEAD_Y, 0)
	var occluded := false
	if npc.is_inside_tree():
		var q := PhysicsRayQueryParameters3D.create(from, head, 1)
		if npc is CollisionObject3D:
			q.exclude = [(npc as CollisionObject3D).get_rid()]
		occluded = not npc.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	p.volume_db = VoiceRules.gain_db(from.distance_to(head), occluded)
	p.attenuation_filter_cutoff_hz = VoiceRules.cutoff_hz(occluded)


## Where this peer hears from: the camera, else its own player's head.
func _listener_pos() -> Vector3:
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam != null and cam.is_inside_tree():
		return cam.global_position
	var me: Node3D = heist.get_player(multiplayer.get_unique_id()) if heist != null else null
	return me.global_position + Vector3(0, HEAD_Y, 0) if me != null else Vector3.INF


func _listener_distance(npc: Node3D) -> float:
	var from := _listener_pos()
	return INF if from == Vector3.INF else from.distance_to(npc.global_position + Vector3(0, HEAD_Y, 0))
