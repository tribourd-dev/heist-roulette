class_name TalkVoices
extends RefCounted
## Which Kokoro voice each NPC speaks with (#383). Named characters keep one
## voice; background characters draw from a pool, stable for a layout seed.
## The host picks the voice and sends its id with every line (TalkNet), so
## every peer uses the same one.

## Named roles → voice id (best-tts-godot / Kokoro voice names).
const NAMED := {
	"concierge": "bm_george",
	"janitor": "am_michael",
	"teller": "af_bella",
	"manager": "bm_lewis",
}

## Background voices (customers, staff without a named voice).
const POOL: Array[String] = [
	"af_heart", "af_nicole", "af_sarah", "am_adam",
	"am_eric", "bf_emma", "bf_isabella", "bm_daniel",
]

## Used when a voice id is unknown to the local TTS.
const FALLBACK := "af_heart"


## The voice for an NPC: its role's named voice, else a pool voice chosen by
## the NPC's name and the layout seed (same on every peer).
static func for_npc(role: String, npc_name: String, layout_seed: int) -> String:
	var r := role.to_lower()
	if NAMED.has(r):
		return NAMED[r]
	var h := hash("%s:%d" % [npc_name, layout_seed])
	return POOL[absi(h) % POOL.size()]
