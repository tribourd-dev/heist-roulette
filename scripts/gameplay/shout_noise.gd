class_name ShoutNoise
extends Node
## Shouting draws guards (#340). A child of heist.gd.
##
## The host already relays every voice chunk (VoiceChat._route), so it can
## measure how loud a speaker is: loudness only (the RMS of the samples), never
## what's said, and nothing is kept. A shout is loudness that lasts: NEED of the
## last WINDOW chunks (about 300 ms) at or over SHOUT_RMS, so a laugh or a
## plosive in one 20 ms chunk isn't one. It makes a noise where the speaker
## stands, heist.make_noise(SHOUT_RADIUS, muffled by walls): a guard within 5 m
## turns to look (Guard.investigate, a "?" over his head), and a safe being
## cracked by ear nearby, on this side of the wall, loses its click (SafeEar).
## Talking at a normal level does nothing. One noise per speaker per COOLDOWN.
##
## The host only decodes a chunk when it could matter (wants(): a body, no
## cooldown, a guard in earshot or a safe being cracked nearby). A cuffed or
## tied player can still shout: calling the guards over is a distraction
## (intended). The host's setting "voice_draws_guards" (Settings, Voice tab)
## turns it off for the session. Voice needs Steam (on LAN, footsteps stand
## in); --voice-shout sends a loud test tone. SHOUT_RMS is set from test tones,
## not real Steam voice yet: --log prints each talker's levels to tune it
## (KNOWN_ISSUES).

## A chunk this loud (RMS of samples in -1..1) counts towards a shout. The
## quiet test tone (--voice-test) is about 0.14.
const SHOUT_RMS := 0.3
## A shout: NEED of the last WINDOW chunks loud (Steam sends ~20 ms chunks).
const WINDOW := 15
const NEED := 10
const SHOUT_RADIUS := 5.0
const COOLDOWN := 1.5
## --log: print each talker's peak and average level every this many chunks (~1 s).
const LOG_EVERY := 50

var heist: Node

var _cool := {}  # host: speaker -> seconds until their next shout counts
var _recent := {}  # host: speaker -> Array[bool], loud or not, the last WINDOW chunks
var _levels := {}  # host, --log: speaker -> [count, sum, peak]


func reset() -> void:
	_cool.clear()
	_recent.clear()


# --- Pure rules (unit-tested) -----------------------------------------------------

## The loudness of `samples` (floats in -1..1): their root mean square.
static func rms(samples: PackedFloat32Array) -> float:
	if samples.is_empty():
		return 0.0
	var sum := 0.0
	for v in samples:
		sum += v * v
	return sqrt(sum / samples.size())


static func is_shout(loudness: float) -> bool:
	return loudness >= SHOUT_RMS


## Loud for long enough? `recent`: the last chunks, loud or not.
static func sustained(recent: Array) -> bool:
	return recent.count(true) >= NEED


# --- Host ----------------------------------------------------------------------------

## Host: is `speaker`'s voice worth decoding right now? A body, no cooldown,
## the setting on, a heist running, and a guard in earshot or a safe being
## cracked by ear nearby.
func wants(speaker: int) -> bool:
	if heist == null or not heist.is_active() or not Settings.get_value("voice_draws_guards"):
		return false
	if float(_cool.get(speaker, 0.0)) > 0.0:
		return false
	var p: Node3D = heist.get_player(speaker)
	if p == null:
		return false
	for g in heist.get_guards():
		if Storey.hears(p.global_position, g.global_position, SHOUT_RADIUS):
			return true
	var ear = heist.get_safe_ear() if heist.has_method("get_safe_ear") else null
	if ear != null:
		for id: String in ear.safes:
			var safe: Node3D = heist.level.obstacles.get(id) if heist.get("level") != null else null
			if int(ear.safes[id].get("by", 0)) != 0 and safe != null \
					and Storey.hears(p.global_position, safe.global_position, SafeEar.NOISE_RANGE):
				return true
	return false


## Host: `speaker` isn't being measured (nothing near): start their window over.
func quiet(speaker: int) -> void:
	_recent.erase(speaker)


## Host: `speaker` sent a voice chunk this loud (VoiceChat._measure_shout).
func on_voice(speaker: int, loudness: float) -> void:
	if heist == null or not multiplayer.is_server():
		return
	if Network.dev_log_positions:
		_log_level(speaker, loudness)
	if not Settings.get_value("voice_draws_guards") or not heist.is_active():
		return
	if float(_cool.get(speaker, 0.0)) > 0.0:
		return
	var p: Node3D = heist.get_player(speaker)
	if p == null:
		return  # a spectator, or someone who left: no body to shout from
	var recent: Array = _recent.get(speaker, [])
	recent.append(is_shout(loudness))
	while recent.size() > WINDOW:
		recent.pop_front()
	_recent[speaker] = recent
	if not sustained(recent):
		return
	_recent.erase(speaker)
	_cool[speaker] = COOLDOWN
	var near := 0
	for g in heist.get_guards():
		if Storey.hears(p.global_position, g.global_position, SHOUT_RADIUS):
			near += 1
	print("[shout] %d shouted (%d guard(s) within %.0f m)" % [speaker, near, SHOUT_RADIUS])
	heist.make_noise(p.global_position, SHOUT_RADIUS, false)  # walls muffle a voice


func _log_level(speaker: int, loudness: float) -> void:
	var l: Array = _levels.get(speaker, [0, 0.0, 0.0])
	l[0] += 1
	l[1] += loudness
	l[2] = maxf(float(l[2]), loudness)
	if int(l[0]) >= LOG_EVERY:
		print("[shout] level %d: avg %.2f peak %.2f (a shout is %.2f)" % [speaker, float(l[1]) / int(l[0]), l[2], SHOUT_RMS])
		l = [0, 0.0, 0.0]
	_levels[speaker] = l


## Host: count the cooldowns down (public for tests).
func tick(delta: float) -> void:
	for k in _cool.keys():
		_cool[k] = float(_cool[k]) - delta
		if _cool[k] <= 0.0:
			_cool.erase(k)


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		tick(delta)
