extends Node
## --dev-talk-voices (host, #383): once the heist runs, two NPCs in different
## rooms each speak a different test line through TalkNet.send_line every
## PERIOD seconds (the second just after the first, so both synthesise at once),
## to measure NPC voices: `[voice] ... first_audio_ms` on every peer and frame
## times with --perf. The concierge and janitor when the level has them; the
## Teller (hall) and the Barista (café) otherwise.

const PERIOD := 6.0
const OFFSET := 0.4
## Far above anything the director hands out, so the two never collide.
const UTT_BASE := 900000
const LINES: Array[String] = [
	"Nothing leaves this lobby without a signed slip, I'm afraid.",
	"Mind the floor, it's still wet from this morning.",
	"The manager is in a meeting until half past four.",
	"If you need a deposit box, the form is on the second shelf.",
	"I've told them twice about that squeaky door.",
	"Can I help you with anything else today?",
]

var heist: Node
var _utt := UTT_BASE
var _n := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	if not multiplayer.is_server():
		return
	while heist == null or not heist.is_active():
		await get_tree().create_timer(0.5).timeout
	await get_tree().create_timer(3.0).timeout  # let the voice engine finish warming up
	var pair := speakers(heist)
	if pair.size() < 2:
		print("[dev-talk-voices] no two speakers found")
		return
	print("[dev-talk-voices] speakers %s and %s" % [pair[0].name, pair[1].name])
	while is_inside_tree() and heist.is_active():
		for k in 2:
			_say(pair[k])
			await get_tree().create_timer(OFFSET).timeout
		await get_tree().create_timer(PERIOD - 2 * OFFSET).timeout


## The two NPCs to speak: concierge + janitor if present, else Teller + Barista.
static func speakers(h: Node) -> Array[Node3D]:
	var by_role := {}
	var by_name := {}
	var all: Array = h.get_civilians().duplicate()
	if h.level != null and h.level.get("keyholder") != null:
		all.append(h.level.keyholder)
	for n in all:
		if n is Node3D and is_instance_valid(n):
			by_role[str(n.get("role_name"))] = n
			by_name[str(n.name)] = n
	var out: Array[Node3D] = []
	if by_role.has("concierge") and by_role.has("janitor"):
		out = [by_role.concierge, by_role.janitor]
	elif by_name.has("Teller") and by_name.has("Barista"):
		out = [by_name.Teller, by_name.Barista]
	return out


func _say(npc: Node3D) -> void:
	var net: TalkNet = heist.get_node_or_null("TalkNet")
	if net == null or not is_instance_valid(npc):
		return
	_utt += 1
	var voice := NpcVoice.voice_for(npc, int(heist.layout_seed))
	# Never the same text twice: best-tts caches clips, and a cache hit isn't a measurement.
	var line := "%s Ticket %d." % [LINES[_n % LINES.size()], _n + 1]
	_n += 1
	print("[dev-talk-voices] utt=%d npc=%s voice=%s" % [_utt, npc.name, voice])
	net.send_line(_utt, heist.get_path_to(npc), voice, line, "continue_task", "")
