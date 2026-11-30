class_name VoiceRules
extends RefCounted
## The pure rules of proximity voice (online & voice spec §6, #62/#127), unit-tested
## in tests/unit/test_voice_rules.gd. voice.gd (the Voice node) does the I/O.
##
## - Routing: a player's voice goes to everyone; a spectator's only to spectators.
##   Receivers check again: a player never plays a spectator's voice.
## - Loudness: full volume within FULL_RANGE, fading (linear in amplitude) to
##   silence at SILENT_RANGE. A wall muffles: −6 dB and a ~1200 Hz low-pass.
## - Gating: voice needs Steam (Steam Voice captures and compresses), except the
##   dev test tone (--voice-test), which runs on any transport.
## - Timing: chunks carry the sender's host-clock time in ms, so the receiver can
##   estimate mouth-to-ear latency. Each client learns its offset to the host's
##   clock from ping round trips (best = the one with the shortest round trip).
## - PCM: Steam decompresses to 16-bit signed little-endian mono.

## Full volume up to here (m).
const FULL_RANGE := 3.0
## Silent from here (m); the speaking indicator also hides past it.
const SILENT_RANGE := 20.0
## Quietest gain we ever return (dB); below it a player is effectively silent.
const SILENT_DB := -80.0
## Through a wall: this much quieter, and low-passed at OCCLUDED_CUTOFF_HZ.
const OCCLUDED_DB := -6.0
const OCCLUDED_CUTOFF_HZ := 1200.0
## No wall: the low-pass is off (above anything Steam's codec carries).
const OPEN_CUTOFF_HZ := 20000.0
## Steam's own advice: read up to 8 KB per getVoice call.
const CAPTURE_BYTES := 8192
## A voice packet bigger than this is dropped (host and receiver).
const MAX_PACKET_BYTES := 8192
## The dev test tone's sample rate. Low on purpose: the tone travels as raw PCM,
## and at 8 kHz a 20 ms packet is 320 bytes, close to what Steam's codec sends.
## (At 24 kHz, 1.3 KB packets queued up in ENet and added ~100 ms.)
const TONE_RATE := 8000
## Playback rate if Steam doesn't say (getVoiceOptimalSampleRate returned 0).
const FALLBACK_RATE := 24000

enum Mode { PUSH_TO_TALK, OPEN_MIC }


# --- Routing ------------------------------------------------------------------------

## Host: who gets `sender`'s voice. A player reaches every other peer, a
## spectator only the other spectators. Never the sender itself.
static func recipients(sender: int, sender_is_spectator: bool, all_peers: Array[int], spectators: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for id in all_peers:
		if id == sender:
			continue
		if sender_is_spectator and not id in spectators:
			continue
		out.append(id)
	return out


## Receiver: play a voice packet? Players never play a spectator, even if the
## host relays one by mistake. Spectators hear everyone.
static func should_play(listener_is_spectator: bool, sender_is_spectator: bool) -> bool:
	return listener_is_spectator or not sender_is_spectator


## Spectators hear other spectators flat (2D); everyone else is 3D from their head.
static func flat(listener_is_spectator: bool, sender_is_spectator: bool) -> bool:
	return listener_is_spectator and sender_is_spectator


# --- Loudness -----------------------------------------------------------------------

## 0..1 amplitude for `distance`: 1 within FULL_RANGE, linear to 0 at SILENT_RANGE.
static func amplitude(distance: float) -> float:
	return clampf(1.0 - (distance - FULL_RANGE) / (SILENT_RANGE - FULL_RANGE), 0.0, 1.0)


## Gain in dB for a speaker `distance` metres away, through a wall or not.
static func gain_db(distance: float, occluded: bool) -> float:
	var a := amplitude(distance)
	if a <= 0.0:
		return SILENT_DB
	return maxf(SILENT_DB, linear_to_db(a) + (OCCLUDED_DB if occluded else 0.0))


static func cutoff_hz(occluded: bool) -> float:
	return OCCLUDED_CUTOFF_HZ if occluded else OPEN_CUTOFF_HZ


## The speaker icon above a talker: only within hearing range, never through walls.
static func indicator_visible(distance: float, occluded: bool) -> bool:
	return distance <= SILENT_RANGE and not occluded


## Move `current` toward `target` with a time constant of `tau` seconds (smoothing).
static func smooth(current: float, target: float, delta: float, tau: float) -> float:
	if tau <= 0.0:
		return target
	return lerpf(current, target, 1.0 - exp(-delta / tau))


## One-pole low-pass coefficient for `cutoff_hz` at `rate` (1.0 = pass through).
static func lowpass_alpha(cutoff: float, rate: float) -> float:
	if cutoff >= rate * 0.5:
		return 1.0
	return 1.0 - exp(-TAU * cutoff / rate)


# --- Host rate limit ------------------------------------------------------------------

## Per sender: at most this many packets/s and bytes/s (real Steam Voice is ~50
## packets and a few KB a second; the 8 kHz test tone is 16 KB/s).
const BUDGET_PACKETS := 60.0
const BUDGET_BYTES := 24000.0
## Bursts up to half a second's worth.
const BUDGET_BURST_S := 0.5


static func new_budget(now_ms: int) -> Dictionary:
	return {"t": now_ms, "packets": BUDGET_PACKETS * BUDGET_BURST_S, "bytes": BUDGET_BYTES * BUDGET_BURST_S}


## Token bucket: refill since the last call, then spend one packet of `size`
## bytes if both budgets cover it. Returns whether to accept the packet.
static func budget_allows(b: Dictionary, now_ms: int, size: int) -> bool:
	var dt := maxf(0.0, (now_ms - int(b.t)) / 1000.0)
	b.t = now_ms
	b.packets = minf(BUDGET_PACKETS * BUDGET_BURST_S, float(b.packets) + dt * BUDGET_PACKETS)
	b.bytes = minf(maxf(BUDGET_BYTES * BUDGET_BURST_S, MAX_PACKET_BYTES), float(b.bytes) + dt * BUDGET_BYTES)
	if b.packets < 1.0 or b.bytes < size:
		return false
	b.packets -= 1.0
	b.bytes -= size
	return true


# --- Gating ---------------------------------------------------------------------------

## Voice runs at all: on Steam with Steam up, or the dev test tone (any transport).
static func voice_active(online: bool, transport: String, steam_available: bool, test_tone: bool) -> bool:
	if not online:
		return false
	return test_tone or (transport == "steam" and steam_available)


## The settings value -> Mode; `open_mic_flag` (--open-mic) wins.
static func mode_from(setting: String, open_mic_flag: bool) -> Mode:
	return Mode.OPEN_MIC if open_mic_flag or setting == "open_mic" else Mode.PUSH_TO_TALK


## Should we be capturing right now?
static func wants_capture(active: bool, mode: Mode, ptt_held: bool, paused: bool) -> bool:
	if not active or paused:
		return false
	return mode == Mode.OPEN_MIC or ptt_held


## One line saying whether voice works and why not (settings menu, HUD hint).
static func status_text(transport: String, steam_available: bool, online: bool) -> String:
	if not steam_available:
		return I18n.t("Voice needs Steam: start Steam, then host or join through Steam.")
	if online and transport != "steam":
		return I18n.t("Voice needs Steam: this is a LAN game, so voice is off.")
	return I18n.t("Voice chat: ready. You're heard by crew within 20 m.")


# --- Timing -------------------------------------------------------------------------

## One ping round trip: sent at local `t0`, the host stamped `t_host`, back at
## local `t3`. Returns {rtt, offset} where host time ≈ local time + offset.
static func clock_sample(t0: int, t_host: int, t3: int) -> Dictionary:
	var rtt := maxi(0, t3 - t0)
	return {"rtt": rtt, "offset": t_host - t0 - (rtt >> 1)}


## The offset of the sample with the shortest round trip (0 with no samples).
static func best_offset(samples: Array) -> int:
	var best: Dictionary = {}
	for s: Dictionary in samples:
		if best.is_empty() or int(s.rtt) < int(best.rtt):
			best = s
	return int(best.get("offset", 0))


## Mouth-to-ear estimate in ms: time on the wire (host clock), plus what's queued
## in the jitter buffer, plus the audio output's own latency.
static func mouth_to_ear_ms(sent_host_ms: int, now_host_ms: int, queued_ms: float, output_ms: float) -> float:
	return maxf(0.0, float(now_host_ms - sent_host_ms)) + queued_ms + output_ms


# --- PCM --------------------------------------------------------------------------------

## 16-bit signed little-endian mono -> -1..1 floats.
static func pcm16_to_floats(bytes: PackedByteArray) -> PackedFloat32Array:
	var n := bytes.size() >> 1
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = bytes.decode_s16(i * 2) / 32768.0
	return out


## -1..1 floats -> 16-bit signed little-endian mono (clipped).
static func floats_to_pcm16(samples: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(samples.size() * 2)
	for i in samples.size():
		out.encode_s16(i * 2, clampi(roundi(samples[i] * 32767.0), -32768, 32767))
	return out


## The dev test tone: `count` samples of a quiet 440 Hz beep starting at sample `start`.
static func tone(start: int, count: int, rate: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		out[i] = 0.2 * sin(TAU * 440.0 * float(start + i) / float(rate))
	return out
