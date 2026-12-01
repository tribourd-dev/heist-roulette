class_name ShoutNoise
extends Node
## Shouting draws guards (#340). A child of heist.gd.
##
## The host already relays every voice chunk (VoiceChat._route), so it can
## measure how loud a speaker is: loudness only (the RMS of the samples), never
## what's said, and nothing is kept. A shout (rms() at or over SHOUT_RMS)
## makes a noise where the speaker stands, heist.make_noise(SHOUT_RADIUS): a
## guard within 5 m turns to look (Guard.investigate), and a safe being
## cracked by ear nearby loses its click (SafeEar listens to every noise).
## Talking at a normal level does nothing. One noise per speaker per COOLDOWN,
## so a long shout is one noise.
##
## The host's setting "voice_draws_guards" (Settings, Voice tab) turns it off
## for the session. Voice needs Steam (on LAN, footsteps stand in); the
## --voice-shout dev flag sends a loud test tone so the path can be run
## without a microphone.

## A chunk this loud (RMS of samples in -1..1) is a shout. The quiet test tone
## (--voice-test) is about 0.14; normal speech after Steam's noise
## suppression sits well under this.
const SHOUT_RMS := 0.3
const SHOUT_RADIUS := 5.0
const COOLDOWN := 1.5

var heist: Node

var _cool := {}  # host: speaker -> seconds until their next shout counts


func reset() -> void:
	_cool.clear()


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


# --- Host ----------------------------------------------------------------------------

## Host: `speaker` sent a voice chunk this loud (VoiceChat._route).
func on_voice(speaker: int, loudness: float) -> void:
	if heist == null or not multiplayer.is_server() or not is_shout(loudness):
		return
	if not Settings.get_value("voice_draws_guards") or not heist.is_active():
		return
	if float(_cool.get(speaker, 0.0)) > 0.0:
		return
	var p: Node3D = heist.get_player(speaker)
	if p == null:
		return  # a spectator, or someone who left: no body to shout from
	_cool[speaker] = COOLDOWN
	var near := 0
	for g in heist.get_guards():
		if Storey.hears(p.global_position, g.global_position, SHOUT_RADIUS):
			near += 1
	print("[shout] %d shouted (%d guard(s) within %.0f m)" % [speaker, near, SHOUT_RADIUS])
	heist.make_noise(p.global_position, SHOUT_RADIUS, false)  # walls muffle a voice


## Host: count the cooldowns down (public for tests).
func tick(delta: float) -> void:
	for k in _cool.keys():
		_cool[k] = float(_cool[k]) - delta
		if _cool[k] <= 0.0:
			_cool.erase(k)


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		tick(delta)
