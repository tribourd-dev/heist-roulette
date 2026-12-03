class_name TalkVoices
extends RefCounted
## Which of the 12 recorded voices each NPC speaks with (TalkLines.VOICES,
## docs/audio/npc-voice-script.md "The cast"). Named roles keep their voice;
## guards alternate A and B; customers speak by temperament; office staff and
## police have one voice each. Stable for an NPC and a layout seed, and worked
## out from synced fields, so every peer agrees; the host also sends the voice
## with every line (TalkNet).

## Role names (role_name, lowercase) with a voice of their own.
const NAMED := {
	"teller": "teller", "head teller": "teller",  # i18n-ignore (role ids)
	"concierge": "concierge",
	"manager": "manager", "branch manager": "manager", "president": "manager",  # i18n-ignore
	"janitor": "janitor",
}

## Used when nothing else fits (an unknown kind of NPC).
const FALLBACK := "customer_calm"

## Dev only (--talk-brain=llama, the live-voice experiment): the Kokoro voice
## each recorded voice stands in for, and the old bundled acks
## (assets/audio/shared/talk_<kokoro>_<bark>.ogg) used until a voice's own
## shared set is recorded.
const KOKORO := {
	"teller": "af_bella", "concierge": "bm_george", "manager": "bm_lewis", "janitor": "am_michael",
	"guard_a": "am_adam", "guard_b": "af_nicole", "customer_calm": "af_sarah", "customer_nervous": "am_eric",
	"customer_bold": "bf_emma", "customer_nosy": "bm_daniel", "staff": "bf_isabella", "police": "af_heart",
}


## The voice for an NPC from what it is. `kind`: "guard", "police", "civilian" or
## "teller"; `role_name` lowercase; `temperament` and `staff` for civilians. Pure.
static func pick(kind: String, role_name: String, temperament: String, staff: bool, npc_name: String, layout_seed: int) -> String:
	var r := role_name.to_lower()
	if kind == "police":
		return "police"
	if kind == "guard":
		return "guard_a" if guard_slot(npc_name, layout_seed) == 0 else "guard_b"
	if NAMED.has(r):
		return NAMED[r]
	if kind == "teller":
		return "teller"
	if staff:
		return "staff"
	var v := "customer_" + temperament
	return v if v in TalkLines.CUSTOMERS else FALLBACK


## 0 = guard A, 1 = guard B: guards numbered in their names alternate
## (Guard1 A, Guard2 B, ...; odd seeds swap them); others by a hash. Pure.
static func guard_slot(npc_name: String, layout_seed: int) -> int:
	var digits := ""
	for c in npc_name:
		if c >= "0" and c <= "9":
			digits += c
		elif digits != "":
			digits = ""  # only the trailing number counts
	if digits != "":
		return (digits.to_int() + 1 + absi(layout_seed)) % 2
	return absi(hash("%s:%d" % [npc_name, layout_seed])) % 2


## The voice of an NPC node in this layout.
static func for_node(npc: Node, layout_seed: int) -> String:
	if npc == null:
		return FALLBACK
	var role := str(npc.get("role_name")) if npc.get("role_name") != null else ""
	if npc is Civilian:
		var c := npc as Civilian
		return pick("civilian", role, c.temperament, c.staff, str(npc.name), layout_seed)
	if npc is Teller:
		return pick("teller", role, "", false, str(npc.name), layout_seed)
	if NpcActions.is_guard(npc):
		return pick("police" if npc.get("police") == true else "guard", role, "", false, str(npc.name), layout_seed)
	return pick("civilian", role, "calm", false, str(npc.name), layout_seed)


## The Kokoro stand-in for a voice (dev live-voice mode and the old ack clips).
static func kokoro(voice: String) -> String:
	return KOKORO.get(voice, "af_heart")
