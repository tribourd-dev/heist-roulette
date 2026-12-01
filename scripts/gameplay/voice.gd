class_name VoiceChat
extends Node
## Proximity voice chat (online & voice spec §6, #127 + #62). The `Voice` node in
## main.tscn. The rules live in VoiceRules (pure, tested); this node does the I/O.
##
## - Capture: push-to-talk (`voice_talk`, V) or open mic (setting or --open-mic).
##   Steam Voice records, suppresses noise and compresses (SteamService).
##   --voice-test swaps the microphone for a quiet test tone sent as raw PCM, so
##   the whole path (routing, jitter buffer, 3D playback, latency log) runs over
##   ENet and headless, without Steam.
## - Send: each chunk goes to the host as an unreliable RPC with a sequence number
##   and the host-clock time it was captured. The host relays it to the peers
##   VoiceRules.recipients() allows (a spectator only reaches spectators).
##   Only the host may deliver voice (`authority` RPC), and every receiver checks
##   VoiceRules.should_play() again, so a player never hears a spectator.
## - Play: per speaker, a VoiceJitter buffer (~80 ms) feeds an AudioStreamGenerator
##   on an AudioStreamPlayer3D at the speaker's head (Voice bus). Loudness is ours,
##   not Godot's attenuation: VoiceRules.gain_db() of the distance from the
##   listener (the current camera: your head, or the followed player's for a
##   spectator), with a wall raycast every 0.1 s; a wall also low-passes the
##   samples. Both are smoothed over 0.15 s. Spectators hear each other flat.
## - A small "((•))" over a talker's head, only within 20 m with line of sight.
## - Per-player mute (pause menu), local, for the session.
## - --log prints, per speaker and second, packets, the mouth-to-ear estimate and
##   buffer stats. Clients learn their host-clock offset from ping round trips.
## Without Steam (and without --voice-test) nothing is captured or played, and
## pressing V shows "Voice needs Steam".
## Headless (CI, tools/voice_check.sh) everything runs except the audio players:
## the jitter buffers drain in real time instead. Godot's Dummy audio driver
## leaks a generator playback freed while playing, which can crash at quit.

const CHANNEL := 2  # its own RPC channel: voice never waits behind gameplay traffic
const OCCLUSION_EVERY := 0.1
const SMOOTH_TAU := 0.15
const INDICATOR_HOLD_MS := 300
const PING_EVERY := 2.0
const CLOCK_SAMPLES := 8
const HEAD_Y := 1.6  # fallback when a player has no Head node
const HINT_MS := 2500
## Capture and send every this many seconds: ~50 packets/s, not one per frame.
const SEND_EVERY := 0.02
## The test tone never sends more than this per packet (stays under the MTU).
const TONE_MAX_SAMPLES := 400  # 50 ms at 8 kHz
## Keep only this much audio queued in Godot's generator, ahead of the speaker:
## the rest waits in the jitter buffer. (A full generator buffer is ~0.3 s of lag.)
const GEN_AHEAD_MS := 50.0
const GEN_BUFFER_S := 0.1
## A speaker silent this long is released (its player and buffers freed).
const SILENT_DROP_MS := 5000

signal mutes_changed

## Peer id -> true: muted by us (local only, this session).
var muted := {}
## The players root (main.tscn's Players). Found from the parent if not set.
var players_root: Node

## Speaker state, one per remote talker.
class Speaker:
	extends RefCounted
	var id := 0
	var flat := false
	var jitter: VoiceJitter
	var out: Node  # AudioStreamPlayer3D, or AudioStreamPlayer when flat
	var playback: AudioStreamGeneratorPlayback
	var capacity := 0  # generator frames when empty
	var indicator: Label3D
	var body: Node3D  # the speaker's Player
	var occluded := false
	var distance := INF  # unknown until the first wall check: the icon stays hidden
	var gain := VoiceRules.SILENT_DB
	var cutoff := VoiceRules.OPEN_CUTOFF_HZ
	var lp := 0.0  # low-pass filter state
	var drain := 0.0  # headless: samples owed to the (virtual) output
	var last_heard_ms := -100000
	var latency_ms := 0.0
	var packets := 0  # since the last log line

var _speakers := {}  # peer id -> Speaker
var _rate := VoiceRules.TONE_RATE
var _rate_known := false
var _seq := 0
var _tone_pos := 0
var _tone_carry := 0.0
var _send_t := 0.0
var _capturing := false
var _sent := 0  # packets since the last log line
var _refused := 0  # spectator packets a player refused (should stay 0)
var _clock: Array = []  # VoiceRules.clock_sample() results
var _clock_offset := 0
var _ping_t := 0.0
var _occl_t := 0.0
var _log_t := 0.0
var _hud: Label
var _hint_until := 0
var _session: Node
var _audio_out := true  # false headless: no audio players (see above)
var _budgets := {}  # host: sender -> VoiceRules rate-limit bucket
## Tests only: act as if a voice session were running.
var test_active := false


func _ready() -> void:
	add_to_group("voice")
	_audio_out = DisplayServer.get_name() != "headless"
	if players_root == null and get_parent() != null:
		players_root = get_parent().get_node_or_null("Players")
	Network.session_ended.connect(_on_session_ended)
	Network.player_disconnected.connect(_drop_speaker)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_hud = Label.new()
	_hud.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hud.position = Vector2(16, -64)
	_hud.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hud.add_theme_font_size_override("font_size", 16)
	_hud.visible = false
	layer.add_child(_hud)


# --- State -------------------------------------------------------------------------

func is_active() -> bool:
	return test_active or VoiceRules.voice_active(Network.is_online(), Network.transport, SteamService.available, Network.dev_voice_test)


func is_capturing() -> bool:
	return _capturing


func set_muted(id: int, on: bool) -> void:
	if on:
		muted[id] = true
		_drop_speaker(id)
	else:
		muted.erase(id)
	mutes_changed.emit()


func is_muted(id: int) -> bool:
	return muted.has(id)


## Is `id` talking right now (heard in the last moment)? For UI and tests.
func is_speaking(id: int) -> bool:
	var s: Speaker = _speakers.get(id)
	return s != null and Time.get_ticks_msec() - s.last_heard_ms < INDICATOR_HOLD_MS


## Host-clock time in ms (the host's own clock; clients add their offset).
func host_now_ms() -> int:
	return Time.get_ticks_msec() + (0 if multiplayer.is_server() else _clock_offset)


# --- Frame ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	var active := is_active()
	_capture(active, delta)
	if not active:
		_update_hud(false)
		return
	if not _rate_known:
		_rate = VoiceRules.TONE_RATE if Network.dev_voice_test else SteamService.voice_sample_rate()
		if _rate <= 0:
			_rate = VoiceRules.FALLBACK_RATE
		_rate_known = true
	if not multiplayer.is_server():
		_ping_t -= delta
		if _ping_t <= 0.0:
			_ping_t = PING_EVERY
			_clock_ping.rpc_id(1, Time.get_ticks_msec())
	_occl_t -= delta
	if _occl_t <= 0.0:
		_occl_t = OCCLUSION_EVERY
		_update_occlusion()
	for id: int in _speakers.keys():
		var s: Speaker = _speakers[id]
		var gone := (not s.flat and not is_instance_valid(s.body)) or (_audio_out and not is_instance_valid(s.out))
		if gone or Time.get_ticks_msec() - s.last_heard_ms > SILENT_DROP_MS:
			_drop_speaker(id)  # despawned, or quiet for a while: free its audio
		else:
			_play(s, delta)
	_update_hud(true)
	if Network.dev_log_positions:
		_log_t -= delta
		if _log_t <= 0.0:
			_log_t = 1.0
			_log_stats()


func _capture(active: bool, delta: float) -> void:
	var mode := VoiceRules.mode_from(str(Settings.get_value("voice_mode")), Network.dev_open_mic or Network.dev_voice_test)
	var ptt := Input.is_action_pressed("voice_talk") and not _in_menu()
	if ptt and not active and Network.is_online():
		_hint_until = Time.get_ticks_msec() + HINT_MS
	var want := VoiceRules.wants_capture(active, mode, ptt, false)
	if want != _capturing:
		_capturing = want
		if not Network.dev_voice_test:
			SteamService.set_voice_recording(want)
	if not active:
		return
	if _capturing and Network.dev_voice_test:
		_tone_carry += delta * VoiceRules.TONE_RATE
	_send_t -= delta
	if _send_t > 0.0:
		return
	_send_t = maxf(_send_t + SEND_EVERY, 0.0)  # keep the remainder: a steady 50/s
	var data := PackedByteArray()
	if Network.dev_voice_test:
		if _capturing:
			var n := mini(int(_tone_carry), TONE_MAX_SAMPLES)
			_tone_carry = 0.0  # a hitch drops tone rather than flooding the wire
			var tone := VoiceRules.tone(_tone_pos, n, VoiceRules.TONE_RATE)
			if Network.dev_voice_shout:
				for i in tone.size():
					tone[i] *= 4.0  # --voice-shout: a shout, not a murmur (#340)
			data = VoiceRules.floats_to_pcm16(tone)
			_tone_pos += n
	else:
		# Read even just after letting go: Steam hands over the last words late.
		data = SteamService.read_voice(VoiceRules.CAPTURE_BYTES)
	if not data.is_empty():
		_send(data)


## A visible menu control has focus (pause menu, settings, a text field):
## push-to-talk waits, so navigating with the D-pad or typing never transmits.
## Open mic keeps going. (A hidden control can keep focus, e.g. a closed
## dialog's button, so only a visible one counts.)
func _in_menu() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f != null and f.is_visible_in_tree()


# --- Network ------------------------------------------------------------------------

func _send(data: PackedByteArray) -> void:
	_seq += 1
	_sent += 1
	if multiplayer.is_server():
		_route(1, _seq, host_now_ms(), data)
	else:
		_voice_up.rpc_id(1, _seq, host_now_ms(), data)


## Client -> host: a chunk of our voice.
@rpc("any_peer", "call_remote", "unreliable", CHANNEL)
func _voice_up(seq: int, t_ms: int, data: PackedByteArray) -> void:
	if not multiplayer.is_server() or data.size() > VoiceRules.MAX_PACKET_BYTES:
		return
	var sender := multiplayer.get_remote_sender_id()
	if not _budgets.has(sender):
		_budgets[sender] = VoiceRules.new_budget(Time.get_ticks_msec())
	if not VoiceRules.budget_allows(_budgets[sender], Time.get_ticks_msec(), data.size()):
		return  # more than any real voice sends: a modded client flooding us
	_route(sender, seq, t_ms, data)


## Host: pass `sender`'s chunk on to whoever may hear it (and hear it ourselves).
func _route(sender: int, seq: int, t_ms: int, data: PackedByteArray) -> void:
	if not is_active():
		return
	var spect := _spectators()
	_measure_shout(sender, data, sender in spect)  # loudness only, never content (#340)
	var peers: Array[int] = [1]
	for p in multiplayer.get_peers():
		peers.append(p)
	for r in VoiceRules.recipients(sender, sender in spect, peers, spect):
		if r == 1:
			_hear(sender, seq, t_ms, data)
		else:
			_voice_down.rpc_id(r, sender, seq, t_ms, data)


## Host (#340): how loud `sender`'s chunk is, for ShoutNoise. Only the level
## is measured (the RMS of the samples); nothing is kept.
func _measure_shout(sender: int, data: PackedByteArray, spectating: bool) -> void:
	if spectating or not Settings.get_value("voice_draws_guards"):
		return
	var heist := get_tree().get_first_node_in_group("heist")
	var shouts = heist.get_shouts() if heist != null and heist.has_method("get_shouts") else null
	if shouts == null or not heist.is_active():
		return
	if not shouts.wants(sender):
		shouts.quiet(sender)  # nobody near to hear it: don't decode
		return
	var pcm := data if Network.dev_voice_test else SteamService.decompress_voice(data, _rate)
	if pcm.is_empty():
		return
	shouts.on_voice(sender, ShoutNoise.rms(VoiceRules.pcm16_to_floats(pcm)))


## Host -> client: `sender`'s voice. Only the host (this node's authority) may call it.
@rpc("authority", "call_remote", "unreliable", CHANNEL)
func _voice_down(sender: int, seq: int, t_ms: int, data: PackedByteArray) -> void:
	if data.size() > VoiceRules.MAX_PACKET_BYTES:
		return
	_hear(sender, seq, t_ms, data)


@rpc("any_peer", "call_remote", "unreliable", CHANNEL)
func _clock_ping(t0: int) -> void:
	if multiplayer.is_server():
		_clock_pong.rpc_id(multiplayer.get_remote_sender_id(), t0, Time.get_ticks_msec())


@rpc("authority", "call_remote", "unreliable", CHANNEL)
func _clock_pong(t0: int, t_host: int) -> void:
	_clock.append(VoiceRules.clock_sample(t0, t_host, Time.get_ticks_msec()))
	if _clock.size() > CLOCK_SAMPLES:
		_clock.pop_front()
	_clock_offset = VoiceRules.best_offset(_clock)


# --- Receiving ------------------------------------------------------------------------

## A chunk of `sender`'s voice reached us. Every rule is checked here again.
func _hear(sender: int, seq: int, t_ms: int, data: PackedByteArray) -> void:
	if not is_active() or sender == multiplayer.get_unique_id() or is_muted(sender):
		return
	var spect := _spectators()
	var me_spectating := multiplayer.get_unique_id() in spect
	var sender_spectating := sender in spect
	if not VoiceRules.should_play(me_spectating, sender_spectating):
		_refused += 1
		return
	var pcm := data if Network.dev_voice_test else SteamService.decompress_voice(data, _rate)
	if pcm.is_empty():
		return
	var s := _speaker(sender, VoiceRules.flat(me_spectating, sender_spectating))
	if s == null:
		return  # no body to speak from (yet)
	s.jitter.push(seq, VoiceRules.pcm16_to_floats(pcm))
	s.last_heard_ms = Time.get_ticks_msec()
	s.packets += 1
	s.latency_ms = VoiceRules.mouth_to_ear_ms(t_ms, host_now_ms(), s.jitter.queued_ms() + _generator_ms(s), AudioServer.get_output_latency() * 1000.0)


## Audio already handed to Godot's generator and not yet played (ms).
func _generator_ms(s: Speaker) -> float:
	if s.playback == null or s.capacity <= 0:
		return 0.0
	return maxi(0, s.capacity - s.playback.get_frames_available()) * 1000.0 / _rate


## The speaker for `id`, (re)built when its body changed or it went flat/3D.
func _speaker(id: int, flat: bool) -> Speaker:
	var body: Node3D = null
	if not flat:
		body = players_root.get_node_or_null(str(id)) as Node3D if players_root != null else null
		if body == null:
			_drop_speaker(id)
			return null
	var s: Speaker = _speakers.get(id)
	if s != null and s.flat == flat and (flat or (is_instance_valid(s.body) and s.body == body)) and (not _audio_out or is_instance_valid(s.out)):
		return s
	_drop_speaker(id)
	s = Speaker.new()
	s.id = id
	s.flat = flat
	s.body = body
	s.jitter = VoiceJitter.new(_rate)
	_speakers[id] = s
	if body != null:
		# Let go of the playback before the body (and our player under it) is freed.
		body.tree_exiting.connect(_drop_speaker.bind(id), CONNECT_ONE_SHOT)
		_occlude_now(s)
	if not _audio_out:
		return s
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _rate
	gen.buffer_length = GEN_BUFFER_S
	if flat:
		var p := AudioStreamPlayer.new()
		p.name = "VoiceFlat%d" % id
		p.bus = &"Voice"
		p.stream = gen
		add_child(p)
		p.play()
		s.out = p
		s.playback = p.get_stream_playback()
		s.capacity = s.playback.get_frames_available()
		s.gain = 0.0
	else:
		var head := body.get_node_or_null("Head") as Node3D
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "VoiceOut"
		p3.bus = &"Voice"
		p3.stream = gen
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED  # our own curve (VoiceRules)
		p3.max_distance = VoiceRules.SILENT_RANGE
		p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		p3.volume_db = VoiceRules.SILENT_DB
		if head != null:
			head.add_child(p3)
		else:
			body.add_child(p3)
			p3.position.y = HEAD_Y
		p3.play()
		s.out = p3
		s.playback = p3.get_stream_playback()
		s.capacity = s.playback.get_frames_available()
		var icon := Label3D.new()
		icon.name = "VoiceIcon"
		icon.text = "((•))"
		icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		icon.pixel_size = 0.004
		icon.font_size = 48
		icon.modulate = Color(0.55, 0.95, 0.6)
		icon.position = Vector3(0, 0.55, 0)
		icon.visible = false
		p3.add_child(icon)
		s.indicator = icon
	return s


## Stop and free `id`'s audio. The stream is stopped and our playback reference
## dropped first: a generator playback outliving its player (or the audio server,
## at quit) is not safe.
func _drop_speaker(id: int) -> void:
	var s: Speaker = _speakers.get(id)
	if s == null:
		return
	_speakers.erase(id)
	if is_instance_valid(s.body) and s.body.tree_exiting.is_connected(_drop_speaker.bind(id)):
		s.body.tree_exiting.disconnect(_drop_speaker.bind(id))
	s.playback = null
	if is_instance_valid(s.out):
		s.out.call("stop")
		if s.out.get_parent() != null:
			s.out.get_parent().remove_child(s.out)
		s.out.free()
	s.out = null
	s.indicator = null
	s.body = null


func _exit_tree() -> void:
	for id in _speakers.keys():
		_drop_speaker(id)
	if _capturing and not Network.dev_voice_test:
		SteamService.set_voice_recording(false)
	_capturing = false


## Every 0.1 s: distance and walls between the listener and each talker.
func _update_occlusion() -> void:
	for s: Speaker in _speakers.values():
		_occlude_now(s)


## Distance and wall between the listener (the current camera) and `s`.
func _occlude_now(s: Speaker) -> void:
	if s.flat or not is_instance_valid(s.body) or not s.body.is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		return
	occlude(s, cam.global_position, cam.get_world_3d().direct_space_state)


## `s` heard from `from`: distance, and whether a wall (layer 1) is in the way.
func occlude(s: Speaker, from: Vector3, space: PhysicsDirectSpaceState3D) -> void:
	var to := _head_position(s)
	s.distance = from.distance_to(to)
	s.occluded = false
	if s.distance <= VoiceRules.SILENT_RANGE:
		s.occluded = not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()


## Where `s` speaks from: its audio player, or the body's head (headless).
func _head_position(s: Speaker) -> Vector3:
	if is_instance_valid(s.out):
		return (s.out as Node3D).global_position
	var head := s.body.get_node_or_null("Head") as Node3D
	return head.global_position if head != null else s.body.global_position + Vector3.UP * HEAD_Y


## Feed the audio output from the jitter buffer, with smoothed gain and wall filter.
func _play(s: Speaker, delta: float) -> void:
	if not s.flat:
		s.gain = VoiceRules.smooth(s.gain, VoiceRules.gain_db(s.distance, s.occluded), delta, SMOOTH_TAU)
		s.cutoff = VoiceRules.smooth(s.cutoff, VoiceRules.cutoff_hz(s.occluded), delta, SMOOTH_TAU)
	if not _audio_out:
		s.drain += delta * _rate  # a virtual output consuming in real time
		var owed := int(s.drain)
		s.drain -= owed
		if s.jitter.has_audio():
			s.jitter.pull(owed)
		return
	if not is_instance_valid(s.out) or not s.out.is_inside_tree():
		return
	if not s.flat:
		(s.out as AudioStreamPlayer3D).volume_db = s.gain
		if s.indicator != null:
			s.indicator.visible = is_speaking(s.id) and VoiceRules.indicator_visible(s.distance, s.occluded)
	if s.playback == null:
		return
	if not s.jitter.has_audio():
		return  # the generator plays silence by itself; don't queue any
	var ahead := s.capacity - s.playback.get_frames_available()
	var n := mini(int(GEN_AHEAD_MS * _rate / 1000.0) - ahead, s.playback.get_frames_available())
	if n <= 0:
		return
	var samples := s.jitter.pull(n)
	var a := VoiceRules.lowpass_alpha(s.cutoff, float(_rate))
	var frames := PackedVector2Array()
	frames.resize(n)
	var y := s.lp
	for i in n:
		y += a * (samples[i] - y)
		frames[i] = Vector2(y, y)
	s.lp = y
	s.playback.push_buffer(frames)


# --- HUD, log, clean-up -----------------------------------------------------------------

func _update_hud(active: bool) -> void:
	if _hud == null:
		return
	if active and _capturing:
		_hud.text = tr("((•)) Talking")
		_hud.modulate = Color(0.55, 0.95, 0.6)
		_hud.visible = true
	elif Time.get_ticks_msec() < _hint_until:
		_hud.text = VoiceRules.status_text(Network.transport, SteamService.available, Network.is_online())
		_hud.modulate = Color(1, 0.85, 0.5)
		_hud.visible = true
	else:
		_hud.visible = false


func _log_stats() -> void:
	if _sent > 0:
		print("[voice] sending: %d packets/s (rate %d Hz, %s)" % [_sent, _rate, "test tone" if Network.dev_voice_test else "steam"])
		_sent = 0
	for s: Speaker in _speakers.values():
		if s.packets > 0:
			print("[voice] from %d: %d packets/s, mouth-to-ear ~%d ms (queued %d ms), %s, dist %.1f m%s, late %d, overflow %d, caught up %d, underruns %d" % [
				s.id, s.packets, roundi(s.latency_ms), roundi(s.jitter.queued_ms()), "flat" if s.flat else "3d",
				s.distance, " (wall)" if s.occluded else "", s.jitter.dropped_late, s.jitter.dropped_overflow, s.jitter.caught_up, s.jitter.underruns])
			s.packets = 0
	if not multiplayer.is_server() and not _clock.is_empty():
		var best := 1000000
		for c: Dictionary in _clock:
			best = mini(best, int(c.rtt))
		print("[voice] ping to host %d ms (best of %d), clock offset %d ms" % [best, _clock.size(), _clock_offset])
	if _refused > 0:
		print("[voice] refused %d spectator packets" % _refused)
		_refused = 0


func _on_session_ended() -> void:
	for id in _speakers.keys():
		_drop_speaker(id)
	muted.clear()
	_clock.clear()
	_clock_offset = 0
	_rate_known = false
	if _capturing and not Network.dev_voice_test:
		SteamService.set_voice_recording(false)
	_capturing = false


func _spectators() -> Array[int]:
	if _session == null or not is_instance_valid(_session):
		_session = get_tree().get_first_node_in_group("session")
	var out: Array[int] = []
	if _session != null:
		for id in _session.spectators:
			out.append(id)
	return out
