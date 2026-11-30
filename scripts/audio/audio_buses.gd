class_name AudioBuses
extends RefCounted
## The audio bus layout from the audio spec (#150):
##
##   Master
##   ├── Music      ducks −6 dB under audible voice chat
##   ├── SFX
##   │   ├── World     3D effects, footsteps, NPC barks
##   │   │   └── Loops  drill, fuse, van and other loops (loops.gd); ducks −3 dB under voice
##   │   ├── Ambience  room tones, distant sirens; ducks −4 dB under voice
##   │   └── UI
##   └── Voice      proximity voice (#62); never ducked
##
## Settings creates the four top-level buses (their volume sliders); ensure()
## adds the rest and the ducking compressors, keyed from the Voice bus.

const SUB_BUSES := {"World": "SFX", "Ambience": "SFX", "UI": "SFX", "Loops": "World"}  # i18n-ignore
## bus -> roughly how far it ducks under voice (dB).
const DUCK := {"Music": -6.0, "Ambience": -4.0, "Loops": -3.0}  # i18n-ignore


static func ensure() -> void:
	for name: String in SUB_BUSES:
		if AudioServer.get_bus_index(name) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, name)
		AudioServer.set_bus_send(AudioServer.get_bus_index(name), SUB_BUSES[name])
	for name: String in DUCK:
		var bus := AudioServer.get_bus_index(name)
		if bus < 0 or ducker(name) != null:
			continue
		var c := AudioEffectCompressor.new()
		c.sidechain = &"Voice"
		c.threshold = -30.0
		c.ratio = 4.0 if DUCK[name] <= -6.0 else 2.5
		c.attack_us = 50000.0
		c.release_ms = 400.0
		AudioServer.add_bus_effect(bus, c)


## The voice-keyed compressor on `bus`, or null.
static func ducker(bus_name: String) -> AudioEffectCompressor:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return null
	for i in AudioServer.get_bus_effect_count(bus):
		var e := AudioServer.get_bus_effect(bus, i)
		if e is AudioEffectCompressor and e.sidechain == &"Voice":
			return e
	return null
