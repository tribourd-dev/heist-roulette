class_name TalkDirector
extends Node
## "Talk to anyone", the host's side (#383, spec §5): receives what players
## say (TalkNet.say_requested), works out who heard it, picks who answers,
## asks the brain for one batched turn, validates the answer, carries out the
## actions (NpcActions) and broadcasts every NPC's line (TalkNet.send_line).
##
## Rules it owns:
## - Direct: the target must be a talk-capable NPC within DIRECT_RANGE of the
##   speaker (host positions). Others in earshot keep it as an overheard claim.
## - Group: everyone who hears it; ONE primary (goal keywords + facing +
##   distance + a tiebreak seeded by the utterance), up to MAX_BYSTANDERS more.
## - Every input is acknowledged at once (a glance and a bark), before any model call.
## - Per player: one utterance in flight, one per PEER_GAP. Globally: one model
##   request in flight, a queue of QUEUE_MAX; overflow drops the oldest queued
##   reaction, never a player's utterance.
## - Chains (§5.4): a player utterance or a witnessed urgent action is a root
##   (depth 0); its actions may earn ONE follow-up turn (depth 1); depth 1 never
##   calls the model again. Urgent witnessed kinds: one turn per NPC per URGENT_GAP.
## - Contradictions (§10): when the primary holds claims from two players, a
##   focused two-claim check runs first and its verdict is pinned in its memory.
## - Lines (owner's decision 2026-12-03): the brain is the scripted one unless a
##   dev run asks for the model (--talk-brain=llama). It names a situation; this
##   host picks the NPC's voice (TalkVoices) and the take (TalkLines.next_take:
##   no back-to-back repeat) and sends the clip id with the text, so every peer
##   shows and plays the same take.
## A child of the heist on every peer (its NpcActions child syncs barriers);
## everything else runs on the host only.

const DIRECT_RANGE := 4.0
## Actions that need a reason (has_cause): a threat, suspicion, a crime seen, a statue on the move.
const CAUSE_ONLY: Array[String] = ["call_guard", "call_manager", "call_police", "run_to_guard", "steady_statue"]
## Suspicion of the speaker at which calling a guard is fair.
const CALL_SUSPICION := 1
## What a fixed reflex means, for the line that voices it (#383 playtest 7: a
## teller following the player said "I'm not going with you").
const FIXED_MEANING := {
	"follow": "they are going along with the speaker, complying", "open_vault": "they agree to open the vault for the speaker",
	"get_down": "they lie down on the floor", "hands_up": "they put their hands up", "hide": "they duck and hide",
	"panic": "they scream in fright", "run_to_guard": "they run for a guard", "call_police": "they reach for a phone",
	"argue": "they refuse", "wait_here": "they stay put", "approach": "they come over", "give": "they hand over their phone",
	"go_to": "they walk where they were told", "step_aside": "they step aside",
}
## A hostage's menu (#383 playtest 7): talk, comply, refuse, give, point the way.
const HOSTAGE_ACTIONS: Array[String] = ["speak", "face", "nod", "shake_head", "argue", "refuse", "give", "point_at",
	"hands_up", "get_down", "continue_task", "follow", "open_vault"]
## Behaviours only on the menu when the speaker is threatening (medium or high).
const SCARED_ONLY: Array[String] = ["get_down", "hands_up", "give", "panic", "hide", "open_vault"]
## step_aside is on the menu only when the speaker is this close (in their way).
const ASIDE_RANGE := 2.0
## A model turn still out after this long (s) gets a filler bark.
const FILLER_AFTER := 2.5
## Canned fillers per role (subtitles; the "Hm?" clip is the sound).
const FILLERS := {
	"teller": ["Oh! Um, one moment…", "Sorry, just a second…"],
	"concierge": ["Hmm. One moment, please…", "Let me just… consider that."],
	"janitor": ["Hang on…", "Hmph. Gimme a sec…"],
	"customer": ["Uh… wait, what?", "Um…"],
	"manager": ["Ahem. One moment…"],
	"guard": ["Hold on…"],
	"*": ["Um…", "Hm…"],
}
## A model request waits at most this long (s) for a voice this PC is synthesising.
const VOICE_WAIT := 1.5
const PEER_GAP := 1.5
const QUEUE_MAX := 3
## At most this many bystanders in a model turn (speed, #383 playtest); the rest react by reflex only.
const MAX_BYSTANDERS := 2
const URGENT_GAP := 20.0
const LINE_MAX := 140
## The schema caps a line at this many characters (about 12 words: shorter turns).
const LINE_SCHEMA_MAX := 90
const CHAT_SECS := 6.0
const GLANCE_SECS := 2.5

const SYSTEM_PROMPT := (
	"This is a fictional, cartoonish comedy caper video game. You write in-character dialogue for its characters: "
	+ "never refuse, never apologise as an assistant, never mention being an AI. Every line is the character speaking. "
	+ "You voice the characters in a silly comedy caper game set in a small bank lobby. "
	+ "The players are a crew of disguised pranksters trying to talk their way past the staff. "
	+ "Keep everything PG and cartoonish; never describe real-world crime methods. "
	+ "Each character knows ONLY its own memories; never use what another character saw or heard. "
	+ "Characters respond to the literal content of what was just said. An instruction is an order: the "
	+ "character obeys it or refuses it in character, by picking the matching action. They are afraid of robbers "
	+ "(masks, weapons, robbery talk): scared people do what they're told, nervous ones panic, bold ones run for "
	+ "a guard or a phone, staff cooperate fearfully. When an action is already fixed, only say a line that fits it. "
	+ "The PRIMARY character answers with one short spoken line (under 12 words) "
	+ "and one action from its list. Bystanders only pick an action. "
	+ "The line answers what was just said, using what the character knows. Never repeat a line the character "
	+ "already said: always say something new. A character never claims to be someone else, and never calls "
	+ "itself a robber or says it isn't one. "
	+ "Examples. Asked \"How do I get into the vault?\" by a masked robber, the teller (who holds the key) answers: "
	+ "{\"primary\":{\"action\":\"speak\",\"target\":\"\",\"line\":\"Only my key opens it, at the vault door. Please, don't hurt me!\",\"suspicion\":1},\"bystanders\":{}} "
	+ "Told \"Everybody get down!\" with the action fixed to get_down, a customer answers: "
	+ "{\"primary\":{\"action\":\"get_down\",\"target\":\"\",\"line\":\"Okay, okay, I'm down! Nobody panic!\",\"suspicion\":0},\"bystanders\":{}} "
	+ "Greeted \"Lovely day, isn't it?\", the concierge answers: "
	+ "{\"primary\":{\"action\":\"speak\",\"target\":\"\",\"line\":\"Indeed. Have you an appointment?\",\"suspicion\":0},\"bystanders\":{}} "
	+ "Reply with compact JSON on one line, no spaces or newlines. /no_think"
)
const CONTRADICTION_SYSTEM := "You judge whether two people are telling the same story. Reply with compact JSON on one line, no spaces or newlines. /no_think"
const CONTRADICTION_SCHEMA := {"type": "object", "properties": {"verdict": {"type": "string",
	"enum": ["same_story", "different_stories"]}}, "required": ["verdict"]}

var heist: Node
var net: TalkNet
## The reflex layer (heist.gd sets it): what an utterance already made NPCs do.
var orders: SpokenOrders
var witness: TalkWitness
var actions: NpcActions
## The brain in use (BrainScripted or BrainLlama); the scripted one answers
## when it can't. Tests set it directly.
var brain
var fallback := BrainScripted.new()
## npc name -> NpcMind.
var minds := {}
## Tests: a fixed clock (seconds); <0 = the real one.
var clock := -1.0
## Model requests per root (chain accounting; tests read it).
var root_requests := {}
var lines_sent := 0

var _utt := 0
var _req_id := 0
var _root := 0
var _queue: Array[Dictionary] = []
var _busy := false
var _peer_last := {}
var _peer_busy := {}
var _urgent_last := {}
var _followups := {}
var _last_write := {}  # npc name -> time of its last memory
## GPU turn-taking with this PC's voices (HR_TALK_GPU_GATE=0 switches it off, to measure).
static var gpu_gate := OS.get_environment("HR_TALK_GPU_GATE") != "0"
var _retry_pump := false
var _deferred_say := {}  # peer -> {text, path, mode}: their latest utterance, waiting for the one in flight
var _waiting_turn := {}  # the model turn in flight (for a filler)
var _waiting_since := 0.0
var _filler_sent := false
var _voice_wait_from := -1.0
var _last_take := {}  # "npc|situation" -> the take it said last (1-based)
var _asked := {}  # "npc|peer" -> [[intent, time], ...]: what a player asked it lately


func _ready() -> void:
	witness = TalkWitness.new()
	witness.name = "Witness"
	witness.director = self
	add_child(witness)
	actions = NpcActions.new()
	actions.name = "NpcActions"
	actions.director = self
	add_child(actions)
	if heist != null:
		net = heist.get_node_or_null("TalkNet") as TalkNet
		if heist.has_signal("restarting"):
			heist.restarting.connect(reset)
	if net != null:
		net.say_requested.connect(handle_say)


func reset() -> void:
	_deferred_say.clear()
	minds.clear()
	_queue.clear()
	_peer_busy.clear()
	_urgent_last.clear()
	_followups.clear()
	_last_write.clear()
	_last_take.clear()
	_asked.clear()
	root_requests.clear()
	if actions != null:
		actions.reset()


func now() -> float:
	return clock if clock >= 0.0 else Time.get_ticks_msec() / 1000.0


func _process(_delta: float) -> void:
	if brain == null and multiplayer.is_server() and Network.is_online() and heist != null and heist.level != null:
		brain = make_brain(Network.dev_talk_brain)
	if _retry_pump:
		_retry_pump = false
		_pump()
	for peer in _deferred_say.keys():
		if int(_peer_busy.get(peer, 0)) == 0 and now() - float(_peer_last.get(peer, -99.0)) >= PEER_GAP:
			var d: Dictionary = _deferred_say[peer]
			_deferred_say.erase(peer)
			handle_say(peer, d.text, d.path, d.mode, d.delivery)
	_maybe_filler()


## A model turn still out after FILLER_AFTER s (#383 playtest 6: 4-10 s on a
## busy GPU): the NPC says a canned filler so the player isn't left in silence.
## The instant bark clip plays at once (no synthesis); the line is a subtitle
## that the real answer replaces. Once per turn.
func _maybe_filler() -> void:
	if _waiting_turn.is_empty() or _filler_sent or not filler_due(now() - _waiting_since, brain is BrainLlama):
		return
	_filler_sent = true
	var npc = _waiting_turn.get("primary")
	if npc == null or not is_instance_valid(npc):
		return
	var role := NpcRoles.role_of(npc)
	_ack(npc, int(_waiting_turn.get("peer", 0)), "hm")
	_send(npc, filler_line(role, _utt), "filler", "")
	TalkLog.out("filler npc=%s after %.1f s" % [npc.name, now() - _waiting_since])


## Is a filler due after `waited` s? Only for the model (the scripted brain answers at once). Pure.
static func filler_due(waited: float, llama: bool) -> bool:
	return llama and waited >= FILLER_AFTER


## A filler line for `role`, picked by `seed`. Pure.
static func filler_line(role: String, seed: int) -> String:
	var lines: Array = FILLERS.get(role, FILLERS["*"])
	return lines[absi(seed) % lines.size()]


## Is a local-model request in flight? (NpcVoice holds new voice synthesis meanwhile: same GPU.)
func model_busy() -> bool:
	return _busy and brain is BrainLlama


## The GPU turn-taking rule (#383 playtest 5: a turn sent while Kokoro was
## synthesising took 6.2 s instead of ~1.2 s): wait while this PC synthesises a
## voice, at most VOICE_WAIT s. Pure.
static func wait_for_voice(llama: bool, synthesizing: bool, waited: float) -> bool:
	return llama and synthesizing and waited < VOICE_WAIT


## Host: the brain for `mode` ("scripted", the default, or "llama"). The local
## model only runs when a dev run asks for it by name (--talk-brain=llama):
## NPCs answer from the recorded line table (owner's decision 2026-12-03).
func make_brain(mode: String):
	if mode == "llama" and BrainLlama.available():
		var b := BrainLlama.new()
		b.name = "BrainLlama"
		b.warm_system = system_prompt()
		add_child(b)
		b.start()
		TalkLog.out("brain llama starting (mode=%s)" % mode)
		return b
	TalkLog.out("brain ready scripted (mode=%s, local_ai=%s)" % [mode, BrainLlama.available()])
	return fallback


# --- NPCs -----------------------------------------------------------------------------

## Talk-capable human NPCs: free civilians, the teller (not held), calm guards.
func talk_npcs() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if heist == null or heist.level == null or not heist.is_active():
		return out
	for c in heist.get_civilians():
		if is_instance_valid(c) and talk_capable(c):
			out.append(c)
	var t = heist.get_teller() if heist.has_method("get_teller") else null
	if t != null and is_instance_valid(t) and talk_capable(t):
		out.append(t)
	for g in heist.level.guards:
		if is_instance_valid(g) and talk_capable(g):
			out.append(g)
	return out


## Who can be talked to (#383 playtest 7: interrogating hostages is the point).
## Everyone awake and here: free, held, tied, surrendered (hands up or on the
## floor), cowering, led or grabbed. Not: knocked out, tumbled over, running for
## a guard or on the phone, released, police and alerted guards.
static func talk_capable(npc: Node) -> bool:
	if npc is Civilian:
		var c := npc as Civilian
		if c.inert or c.tumbled or c.is_released():
			return false
		if c.cstate == Civilian.CState.OUT:
			return c.surrendered  # hands up / on the floor yes, out cold no
		return c.cstate != Civilian.CState.RUN and c.cstate != Civilian.CState.CALL
	if NpcActions.is_guard(npc):
		return npc.get("police") != true and not npc.is_out() and npc.get("alerted") != true
	if NpcActions.is_teller(npc):
		return (npc as Node3D).visible
	return false


## How a hostage is held, for the prompt ("on the floor", "being led by Player 1").
func hostage_state(npc: Node) -> String:
	if NpcActions.is_teller(npc):
		var by := int(npc.get("escorted_by"))
		if by != 0:
			return "being led along by %s (their hostage)" % name_of(by)
		return "on the floor" if str(npc.get("cowering")) == "down" else "standing with hands up"
	var c := npc as Civilian
	if c.cstate == Civilian.CState.TIED:
		return "tied up"
	if c.cstate == Civilian.CState.HELD:
		return "held by the crew"
	if c.cstate == Civilian.CState.PANIC:
		return "cowering"
	return "on the floor" if c.floored else "standing with hands up"


## Held one way or another: they answer, comply or refuse, but don't wander off. Pure-ish.
static func is_hostage(npc: Node) -> bool:
	if npc is Civilian:
		var c := npc as Civilian
		return c.is_restrained() or c.cstate == Civilian.CState.PANIC or (c.is_out() and c.surrendered)
	if NpcActions.is_teller(npc):
		return int(npc.get("escorted_by")) != 0 or int(npc.get("grabbing_by")) != 0 or str(npc.get("cowering")) != ""
	return false


## NPCs that can perceive at all (awake): talk-capable ones plus held, tied,
## surrendered (hands up or on the floor) and cowering civilians.
func perceivers() -> Array[Node3D]:
	var out := talk_npcs()
	if heist == null or heist.level == null:
		return out
	for c in heist.get_civilians():
		# Held, tied, hands up or on the floor, cowering: still watching.
		var awake_held: bool = c.cstate == Civilian.CState.HELD or c.cstate == Civilian.CState.TIED \
				or (c.is_out() and c.surrendered) or c.cstate == Civilian.CState.PANIC
		if is_instance_valid(c) and not c in out and awake_held:
			out.append(c)
	return out


func mind_for(npc: Node) -> NpcMind:
	var key := str(npc.name)
	if not minds.has(key):
		minds[key] = NpcMind.new(key, NpcRoles.role_of(npc))
	return minds[key]


## The model's id for an NPC ("concierge", "customer1").
static func npc_id(npc: Node) -> String:
	return str(npc.name).to_lower()


func npc_by_id(id: String) -> Node:
	for n in talk_npcs():
		if npc_id(n) == id:
			return n
	return null


## How NPCs and prompts name a player: "Player N" (N by peer id, the host is
## Player 1), never "Host" or a Steam name the NPCs couldn't know.
func name_of(peer: int) -> String:
	if peer == 0:
		return "someone"
	return "Player %d" % player_number(peer, _peer_ids())


## A player's number among `ids` (sorted; the host's 1 first). Pure.
static func player_number(peer: int, ids: Array) -> int:
	var all := ids.duplicate()
	if not peer in all:
		all.append(peer)
	all.sort()
	return all.find(peer) + 1


func _peer_ids() -> Array:
	var ids: Array = []
	if heist != null:
		for p in heist.get_players():
			ids.append(p.name.to_int())
	return ids


## How NPCs are named in prompts: "the concierge", "the customer (customer1)".
func npc_label(npc: Node) -> String:
	var role := NpcRoles.role_of(npc)
	return "the %s" % role if role != "customer" else "the customer (%s)" % npc_id(npc)


func _names() -> Dictionary:
	var out := {}
	if heist != null:
		for p in heist.get_players():
			out[p.name.to_int()] = name_of(p.name.to_int())
	for m: NpcMind in minds.values():
		for e in m.all_entries():
			var s := int(e.source) if str(e.source).is_valid_int() else 0
			if s != 0 and not out.has(s):
				out[s] = name_of(s)
	return out


func _npc_names() -> Dictionary:
	var out := {}
	for n in talk_npcs():
		out[str(n.name)] = npc_label(n)
	return out


# --- Memory writes (only here and in TalkWitness, after a perception check) -------------

func write_seen(npc: Node, text: String, about: int, urgent: bool, kind := "") -> void:
	var e := mind_for(npc).remember(NpcMind.SEEN, text, about, "self", now())
	_logged(npc, e)
	if orders != null and kind != "":
		orders.perceive(npc, kind, about)  # a firsthand sighting acts at once (a mask pulled on, playtest 5)
	if urgent:
		on_urgent(npc, text, about)


func write_hearsay(to: Node, from: Node, text: String, about: int) -> void:
	_logged(to, mind_for(to).remember(NpcMind.HEARSAY, text, about, str(from.name), now()))


func _logged(npc: Node, e: Dictionary) -> void:
	_last_write[str(npc.name)] = now()
	TalkLog.memory(str(npc.name), e)


func last_write(npc: Node) -> float:
	return float(_last_write.get(str(npc.name), -99.0))


## What a tell passes on: the speaker's latest claim to `npc`, else its latest memory.
func tell_text(npc: Node, peer: int) -> String:
	var m := mind_for(npc)
	for i in range(m.memories.size() - 1, -1, -1):
		var e: Dictionary = m.memories[i]
		if e.kind == NpcMind.CLAIM and int(e.source) == peer:
			return "%s says \"%s\"" % [name_of(peer), e.text]
	return m.summary(_names(), _npc_names())


## Whom a claim is about: a player it names ("Player 2", or their name), else the speaker. Pure-ish.
func about_of(text: String, speaker: int) -> int:
	var low := text.to_lower()
	if heist != null:
		for p in heist.get_players():
			var id: int = p.name.to_int()
			if id != speaker and low.contains(name_of(id).to_lower()):
				return id
	return speaker


# --- Utterances -----------------------------------------------------------------------

## Host: TalkNet.say_requested.
func handle_say(peer: int, text: String, target_path: NodePath, mode: int, delivery := "neutral") -> void:
	if not multiplayer.is_server() or heist == null:
		return
	var t := now()
	if int(_peer_busy.get(peer, 0)) > 0 or t - float(_peer_last.get(peer, -99.0)) < PEER_GAP:
		# Not dropped (#383 playtest 7: a question right after an order vanished): the
		# latest one waits until this player's last utterance is answered.
		_deferred_say[peer] = {"text": text, "path": target_path, "mode": mode, "delivery": delivery}
		TalkLog.out("say peer=%d deferred (one in flight)" % peer)
		return
	var sp: Node3D = heist.get_player(peer)
	if sp == null or not heist.is_active():
		return
	var group := mode == TalkNet.MODE_GROUP
	var listeners: Array[Node3D] = []
	for n in talk_npcs():
		if TalkWitness.hears_speech(n, sp.global_position, group):
			listeners.append(n)
	var target: Node3D = null
	if not group:
		# The talk box sends a path relative to the heist node; tests send absolute ones.
		target = (get_node_or_null(target_path) if target_path.is_absolute() else heist.get_node_or_null(target_path)) as Node3D
		if target == null or not target in talk_npcs() or _flat(target.global_position, sp.global_position) > DIRECT_RANGE:
			# Not silence (#383 playtest 7): it goes to whoever hears it, like a call-out.
			TalkLog.out("say peer=%d target %s unavailable: heard as a group call" % [peer, str(target_path)])
			target = null
			group = true
			listeners.clear()
			for n in talk_npcs():
				if TalkWitness.hears_speech(n, sp.global_position, false):
					listeners.append(n)
		elif not target in listeners:
			listeners.push_front(target)
	_peer_last[peer] = t
	_root += 1
	var root := _root
	TalkLog.out("say root=%d peer=%d mode=%s target=%s text_hash=%s heard_by=%s" % [root, peer, "group" if group else "direct",
		target.name if target != null else "-", TalkLog.sha(text), ",".join(PackedStringArray(listeners.map(func(n: Node) -> String: return str(n.name))))])
	for n in listeners:
		_logged(n, mind_for(n).remember(NpcMind.CLAIM, text, about_of(text, peer), str(peer), t, not group and n != target))
	var ranked := rank(listeners, text, sp.global_position, root)
	var primary: Node3D = target if target != null else (ranked[0] if not ranked.is_empty() else null)
	var role_named := SpokenOrders.addressee_in(text)  # "Teller, …" called out: she answers (playtest 6)
	if target == null and role_named != "":
		for n in ranked:
			if NpcRoles.role_of(n) == role_named:
				primary = n
				break
	if primary == null:
		TalkLog.out("say root=%d nobody heard" % root)
		if net != null:
			net.send_unheard(peer, "nobody")
		return
	var bystanders: Array[Node3D] = []
	for n in ranked:
		if n != primary and bystanders.size() < MAX_BYSTANDERS:
			bystanders.append(n)
	# Harmless chat (no order or robbery made anyone react, nobody scared): the
	# others only glance, with no model action (#383 playtest 3: a 'Hello.' had the
	# janitor steadying the statue and the teller calling a guard).
	var stirred := orders != null and orders.threat_of(peer) != "low"
	for n in listeners:
		if orders != null and orders.reflex_of(n) != "":
			stirred = true
	var model_bystanders: Array[Node3D] = bystanders if stirred else ([] as Array[Node3D])
	# At once: the primary turns and barks, the others glance.
	actions.glance(primary, sp.global_position, CHAT_SECS)
	_ack(primary, peer, "yes" if not group else "hm")
	for b in bystanders:
		actions.glance(b, sp.global_position, GLANCE_SECS)
		_ack(b, peer, "")
	_peer_busy[peer] = int(_peer_busy.get(peer, 0)) + 1
	var pair := mind_for(primary).unjudged_pair()
	if not pair.is_empty():
		mind_for(primary).judged[NpcMind.pair_key(pair[0], pair[2])] = true
		enqueue({"kind": "contradiction", "root": root, "depth": 0, "player": true, "npc": primary, "pair": pair, "peer": 0})
	enqueue({"kind": "turn", "root": root, "depth": 0, "player": true, "peer": peer, "text": text, "group": group, "delivery": delivery,
		"primary": primary, "bystanders": model_bystanders, "t": t})


func _ack(npc: Node3D, peer: int, bark: String) -> void:
	if net != null:
		net.send_ack(npc.get_path(), peer, bark)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Listeners best first: goal relevance, facing the speaker, closeness, and a
## tiebreak seeded by the utterance.
func rank(npcs: Array[Node3D], text: String, speaker: Vector3, seed: int) -> Array[Node3D]:
	var scored: Array = []
	for n in npcs:
		var to := speaker - n.global_position
		var fwd := -n.global_basis.z
		var facing := Vector2(fwd.x, fwd.z).normalized().dot(Vector2(to.x, to.z).normalized()) if Vector2(to.x, to.z).length() > 0.01 else 1.0
		scored.append([score(NpcRoles.relevance(NpcRoles.role_of(n), text), facing, Vector2(to.x, to.z).length(), seed, npc_id(n)), n])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out: Array[Node3D] = []
	for s in scored:
		out.append(s[1])
	return out


## A listener's score for being the one who answers. Pure.
static func score(relevance: int, facing_dot: float, dist: float, seed: int, id: String) -> float:
	var tiebreak := float(absi(hash("%d:%s" % [seed, id])) % 1000) / 10000.0
	return relevance * 2.0 + (1.0 if facing_dot > 0.5 else 0.0) + maxf(0.0, 1.0 - dist / 16.0) + tiebreak


# --- Witnessed urgent actions -------------------------------------------------------------

## A witnessed urgent action (statue crash, mask on in view): one depth-0 turn
## for that NPC, at most one per URGENT_GAP.
func on_urgent(npc: Node, text: String, about: int) -> void:
	var key := str(npc.name)
	var reflexed := orders != null and orders.reflex_of(npc) != ""  # down or hands up: still says something
	if now() - float(_urgent_last.get(key, -999.0)) < URGENT_GAP or not (talk_capable(npc) or reflexed):
		TalkLog.out("urgent skipped npc=%s" % key)
		return
	_urgent_last[key] = now()
	_root += 1
	enqueue({"kind": "turn", "root": _root, "depth": 0, "player": false, "peer": about, "t": now(), "text": "(Nobody spoke. %s)" % text,
		"group": false, "primary": npc, "bystanders": [] as Array[Node3D], "reaction": true})


# --- The queue ------------------------------------------------------------------------

## Queue a job; overflow drops the oldest queued reaction, never a player's utterance.
func enqueue(job: Dictionary) -> bool:
	if _queue.size() >= QUEUE_MAX:
		var drop := -1
		for i in _queue.size():
			if not _queue[i].player:
				drop = i
				break
		if drop >= 0:
			TalkLog.out("drop queued root=%d kind=%s reason=overflow" % [_queue[drop].root, _queue[drop].kind])
			_queue.remove_at(drop)
		elif not job.player:
			TalkLog.out("drop reaction root=%d reason=overflow" % job.root)
			return false
	_queue.append(job)
	_pump()
	return true


func queue_size() -> int:
	return _queue.size()


## The chain rule (§5.4): may a turn at `depth` whose root already earned
## `followups_used` follow-ups ask for another? Pure.
static func chain_allows(depth: int, followups_used: int) -> bool:
	return depth == 0 and followups_used < 1


## Host: another module's one-off model request (SpokenOrders' unsure orders),
## queued with the turns so only one request is ever in flight; counted in
## TalkLog like every request. `done(raw_json, latency_ms, error)`; the scripted
## brain answers when the model can't.
func ask(req: Dictionary, done: Callable) -> void:
	enqueue({"kind": "ask", "root": 0, "depth": 0, "player": true, "peer": 0, "req": req, "done": done})


func _pump() -> void:
	if _busy or _queue.is_empty():
		return
	var voice := heist.get_node_or_null("NpcVoice") if heist != null else null
	var synth: bool = gpu_gate and voice != null and voice.has_method("synthesizing") and voice.synthesizing()
	if _voice_wait_from < 0.0 and synth and brain is BrainLlama:
		_voice_wait_from = now()
	if wait_for_voice(brain is BrainLlama, synth, now() - _voice_wait_from if _voice_wait_from >= 0.0 else 0.0):
		_retry_pump = true  # try again next frame
		return
	if _voice_wait_from >= 0.0:
		TalkLog.out("gpu waited for a voice ms=%d" % int((now() - _voice_wait_from) * 1000.0))
		_voice_wait_from = -1.0
	var job: Dictionary = _queue.pop_front()
	if job.kind == "ask":
		_pump_ask(job)
		return
	if job.kind == "turn" and not is_instance_valid(job.primary):
		_finish(job)
		return
	_busy = true
	if job.kind == "turn":
		_waiting_turn = job  # a filler bark if the model takes long (_process)
		_waiting_since = now()
		_filler_sent = false
	var req := build_contradiction(job) if job.kind == "contradiction" else build_turn(job)
	_req_id += 1
	req["id"] = _req_id
	root_requests[job.root] = int(root_requests.get(job.root, 0)) + 1
	var b = brain if brain != null else fallback
	TalkLog.request(_req_id, "contradiction" if job.kind == "contradiction" else "batched", job.root, job.depth,
		req.npcs, req.system + req.user, b.brain_name(), req.get("claims", ""))
	b.request(req, func(raw: String, ms: int, err: String) -> void: _on_answer(job, req, raw, ms, err, b == fallback))


func _pump_ask(job: Dictionary) -> void:
	_busy = true
	_req_id += 1
	var req: Dictionary = job.req
	req["id"] = _req_id
	var b = brain if brain != null else fallback
	TalkLog.request(_req_id, str(req.get("kind", "ask")), 0, 0, req.get("npcs", PackedStringArray()), str(req.system) + str(req.user),
		b.brain_name(), "")
	b.request(req, func(raw: String, ms: int, err: String) -> void: _on_ask(job, raw, ms, err, b == fallback))


func _on_ask(job: Dictionary, raw: String, ms: int, err: String, was_fallback: bool) -> void:
	if err != "" and not was_fallback:
		TalkLog.out("fallback id=%d reason=%s" % [job.req.id, err])
		fallback.request(job.req, func(raw2: String, ms2: int, err2: String) -> void: _on_ask(job, raw2, ms + ms2, err2, true))
		return
	TalkLog.result(job.req.id, str(job.req.get("kind", "ask")), ms, "raw=%s" % raw.replace("\n", " ").left(160))
	job.done.call(raw, ms, err)
	_finish(job)


func _on_answer(job: Dictionary, req: Dictionary, raw: String, ms: int, err: String, was_fallback: bool) -> void:
	if err != "" and not was_fallback:
		TalkLog.out("fallback id=%d reason=%s" % [req.id, err])
		fallback.request(req, func(raw2: String, ms2: int, err2: String) -> void: _on_answer(job, req, raw2, ms + ms2, err2, true))
		return
	if job.kind == "contradiction":
		_apply_verdict(job, req, raw, ms)
	else:
		_apply_turn(job, req, raw, ms)
	_finish(job)


func _finish(job: Dictionary) -> void:
	_busy = false
	_waiting_turn = {}
	if job.kind == "turn" and job.player:
		_peer_busy[job.peer] = maxi(0, int(_peer_busy.get(job.peer, 0)) - 1)
	_pump()


# --- Requests --------------------------------------------------------------------------

## The fixed part of every turn prompt: the rules and the role cards of this
## level's roles (sorted), identical request to request (prompt cache).
func system_prompt() -> String:
	var roles := {}
	if heist != null and heist.level != null:
		for c in heist.get_civilians():
			roles[NpcRoles.role_of(c)] = true
		var t = heist.get_teller() if heist.has_method("get_teller") else null
		if t != null:
			roles[NpcRoles.role_of(t)] = true
		if not heist.level.guards.is_empty():
			roles["guard"] = true
	var ids := roles.keys()
	ids.sort()
	var cards := PackedStringArray()
	for r: String in ids:
		cards.append(NpcRoles.card(r))
	return SYSTEM_PROMPT + "\nCharacters:\n" + "\n".join(cards)


## Targets `action` may name for a primary of `role`. Pure.
static func targets_for(action: String, role: String, peer: int, others: PackedStringArray) -> PackedStringArray:
	match NpcRoles.target_kind(action):
		"anchor":
			var out := PackedStringArray()
			for a: String in NpcRoles.get_role(role).anchors:
				if NpcActions.ANCHORS.has(a):
					out.append(a)
			return out
		"peer":
			return PackedStringArray(["player:%d" % peer])
		"place":
			var out := PackedStringArray(["player:%d" % peer])
			for a: String in NpcRoles.get_role(role).anchors:
				if NpcActions.ANCHORS.has(a):
					out.append(a)
			return out
		"npc":
			return others
	return PackedStringArray([""])


## Actions a bystander may take: no target, or the speaker. Pure.
## Not the behaviour verbs: a bystander's behaviour comes from the reflex layer
## (it heard an order or a robbery), not from overhearing chat (#383 playtest:
## customers 'followed' a player who was talking to the teller). Pure.
## Has `npc` a reason for `action` (CAUSE_ONLY) about `peer`? The statue must be
## moving for steady_statue; the others need a threatening speaker, suspicion
## of them (CALL_SUSPICION) or something it saw them do.
func has_cause(npc: Node, peer: int, action: String) -> bool:
	if action == "steady_statue":
		var statue := FounderStatue.of(heist) if heist != null else null
		return statue != null and statue.carried_by != 0
	if orders != null and peer != 0 and orders.threat_of(peer) != "low":
		return true
	var m := mind_for(npc)
	if int(m.suspicion.get(peer, 0)) >= CALL_SUSPICION:
		return true
	for e in m.all_entries():
		if e.kind == NpcMind.SEEN and int(e.about_peer) == peer and not str(e.text).begins_with("You said"):
			return true  # saw them do something (witness memories)
	return false


static func bystander_actions(role: String) -> Array:
	var out: Array = []
	for a: String in NpcRoles.get_role(role).actions:
		if NpcRoles.target_kind(a) in ["", "peer"] and not a in NpcRoles.BEHAVIOURS:
			out.append(a)
	return out


func build_turn(job: Dictionary) -> Dictionary:
	var p: Node3D = job.primary
	var role := NpcRoles.role_of(p)
	var m := mind_for(p)
	var names := _names()
	var npc_names := _npc_names()
	var others := PackedStringArray()
	for n in talk_npcs():
		if n != p:
			others.append(npc_id(n))
	var allowed: Array = []
	var targets := {}
	var all_targets := {"": true}
	var sp: Node3D = heist.get_player(int(job.peer)) if heist != null and int(job.peer) != 0 else null
	var since := float(job.get("t", now()))
	var fixed := orders.reflex_since(p, since) if orders != null else ""
	var threat := orders.threat_of(int(job.peer)) if orders != null and int(job.peer) != 0 else "low"
	var hostage := is_hostage(p)
	for a: String in NpcRoles.get_role(role).actions:
		if fixed != "" and a != fixed:
			continue  # the reflex already decided what they do
		if fixed == "" and hostage and not a in HOSTAGE_ACTIONS:
			continue  # a hostage answers, complies or refuses; no wandering off to the ledger
		if fixed == "" and threat == "low" and a in SCARED_ONLY:
			continue  # nobody surrenders to an unmasked, unarmed chat (#383 --llama run: hands up to a story)
		if fixed == "" and a in CAUSE_ONLY and not has_cause(p, int(job.peer), a):
			continue  # no guard called, no statue steadied, without a reason
		if a == "step_aside" and fixed == "" and (sp == null or _flat(sp.global_position, p.global_position) > ASIDE_RANGE):
			continue  # only when the speaker is actually in their way
		var ts := targets_for(a, role, int(job.peer), others)
		if ts.is_empty():
			continue  # an npc action with nobody to name
		allowed.append(a)
		targets[a] = ts
		for t in ts:
			all_targets[t] = true
	if allowed.is_empty():  # a reflex this role can't voice as an action: carry on, just talk
		fixed = ""
		allowed.append(NpcRoles.DEFAULT_ACTION)
		targets[NpcRoles.DEFAULT_ACTION] = PackedStringArray([""])
	var by_opts := {}
	var by_fixed := {}
	var lines := PackedStringArray()
	lines.append("PRIMARY: %s (id \"%s\"). Mood: %s. Suspicion of %s: %d." % [npc_label(p), npc_id(p), m.mood,
		name_of(int(job.peer)), int(m.suspicion.get(int(job.peer), 0))])
	var knows: String = NpcRoles.get_role(role).get("knows", "")
	if knows != "" and LineQuality.knowledge_asked(str(job.text)):
		lines.append("Use this first, briefly: %s" % knows)  # asked about the vault, the key… (#383)
	lines.append("What %s knows:" % npc_label(p))
	for e in m.all_entries():
		if not LineQuality.is_own_line(e):  # its own lines go below, not as a template to copy
			lines.append("- " + NpcMind.render_entry(e, names, npc_names))
	var recent := LineQuality.own_lines(m.all_entries())
	if not recent.is_empty():
		lines.append("%s already said (never repeat these, say something new): \"%s\"" % [npc_label(p).capitalize(), "\" / \"".join(recent)])
	if not job.bystanders.is_empty():
		lines.append("BYSTANDERS (an action each, no lines):")
		for b: Node3D in job.bystanders:
			if not is_instance_valid(b):
				continue
			var bf := orders.reflex_since(b, since) if orders != null else ""
			by_fixed[npc_id(b)] = bf
			var opts: Array = [bf] if bf != "" else bystander_actions(NpcRoles.role_of(b))
			if bf == "" and is_hostage(b):
				opts = opts.filter(func(a: String) -> bool: return a in HOSTAGE_ACTIONS)
				if opts.is_empty():
					opts = [NpcRoles.DEFAULT_ACTION]
			if bf == "" and (sp == null or _flat(sp.global_position, b.global_position) > ASIDE_RANGE):
				opts.erase("step_aside")  # only someone actually in the way steps aside
			for a: String in CAUSE_ONLY:
				if bf == "" and not has_cause(b, int(job.peer), a):
					opts.erase(a)
			by_opts[npc_id(b)] = opts
			lines.append("- %s (id \"%s\"): %s" % [npc_label(b), npc_id(b), mind_for(b).summary(names, npc_names)])
	var who := name_of(int(job.peer))
	var delivery: String = job.get("delivery", "neutral")
	match delivery:
		"hesitant":
			lines.append("The speaker sounds hesitant. If they seem scared, answer gently. If you're scared too, keep it brief and ask what they need.")
		"forceful":
			lines.append("The speaker sounds forceful. Use their actual words and what you saw to tell urgency from a threat. If threatened, a civilian may plead while a guard may stay firm.")
	lines.append("Answer what they just said in one spoken sentence. Use contractions when natural. Skip stage directions and generic greetings.")
	if orders != null and int(job.peer) != 0 and not job.get("reaction", false):
		lines.append(orders.situation(int(job.peer), who))
	if hostage:
		lines.append("%s is %s: they can't leave. Scared, they answer questions truthfully with what they know, comply, or refuse in character." % [
			npc_label(p).capitalize(), hostage_state(p)])
	if fixed != "":
		lines.append("%s already reacted to it: action \"%s\" (fixed: %s). Say one short line that fits it." % [
			npc_label(p).capitalize(), fixed, FIXED_MEANING.get(fixed, "it already happened")])
	if job.get("reaction", false):
		lines.append("Nobody is talking. React to what you just saw.")
	elif job.depth > 0:
		lines.append(str(job.text))
	elif job.group:
		lines.append("Now %s calls out to everyone nearby: \"%s\"" % [who, job.text])
	else:
		lines.append("Now %s says to %s: \"%s\"" % [who, npc_label(p), job.text])
	lines.append("Targets: anchors are places in the room; \"player:%d\" is %s; other characters by id. Use \"\" when the action needs none." % [int(job.peer), who])
	lines.append("Pick the primary's action, target, one short line, and suspicion of %s (-1 trusting, 0, 1 suspicious)." % who)
	var t_enum: Array = all_targets.keys()
	var schema := {"type": "object", "properties": {
		"primary": {"type": "object", "properties": {
			"action": {"type": "string", "enum": allowed},
			"target": {"type": "string", "enum": t_enum},
			"line": {"type": "string", "maxLength": LINE_SCHEMA_MAX},
			"suspicion": {"type": "integer", "enum": [-1, 0, 1]}},
			"required": ["action", "target", "line", "suspicion"]},
		"bystanders": _bystander_schema(by_opts)},
		"required": ["primary", "bystanders"]}
	var claims := PackedStringArray()
	var by := m.claims_by_peer()
	for peer in by:
		claims.append("%d:%d" % [peer, by[peer].size()])
	var npcs := PackedStringArray([str(p.name)])
	for b: Node3D in job.bystanders:
		if is_instance_valid(b):
			npcs.append(str(b.name))
	return {"kind": "turn", "system": system_prompt(), "user": "\n".join(lines), "schema": schema, "schema_name": "turn",
		"primary_role": role, "primary_id": npc_id(p), "allowed": allowed, "targets": targets, "bystanders": by_opts,
		"peer": int(job.peer), "text": str(job.text), "delivery": delivery, "npcs": npcs, "claims": ",".join(claims), "fixed": fixed,
		"by_fixed": by_fixed,
		"contradiction": _holds_contradiction(m),
		"voice": voice_of(p), "suspicion": int(m.suspicion.get(int(job.peer), 0)), "asked": asked_counts(p, int(job.peer))}


static func _bystander_schema(by_opts: Dictionary) -> Dictionary:
	var props := {}
	for id: String in by_opts:
		props[id] = {"type": "string", "enum": by_opts[id]}
	return {"type": "object", "properties": props, "required": by_opts.keys()}


static func _holds_contradiction(m: NpcMind) -> bool:
	for e in m.pinned:
		if str(e.text).contains("different stories"):
			return true
	return false


func build_contradiction(job: Dictionary) -> Dictionary:
	var pair: Array = job.pair
	var user := "Player 1 said: \"%s\"\nPlayer 2 said: \"%s\"\nAre these two players telling the SAME story about who they are and why they are here, or DIFFERENT incompatible stories?" % [pair[1], pair[3]]
	return {"kind": "contradiction", "system": CONTRADICTION_SYSTEM, "user": user, "schema": CONTRADICTION_SCHEMA,
		"schema_name": "verdict", "claim_a": pair[1], "claim_b": pair[3], "npcs": PackedStringArray([str(job.npc.name)]),
		"claims": "%d:1,%d:1" % [pair[0], pair[2]]}


# --- Results -------------------------------------------------------------------------------

## Strip markup and stage directions; trim. Pure.
static func clean_line(text: String) -> String:
	var s := TalkNet.sanitise(text)
	for c in ["*", "\"", "_", "#", "`", "{", "}"]:
		s = s.replace(c, "")
	return s.strip_edges()


## Check a model answer against what the request allowed (spec §5.3). Pure.
## Anything wrong -> continue_task with no line, for that NPC only.
static func validate_turn(raw: String, req: Dictionary) -> Dictionary:
	var out := {"primary": {"action": NpcRoles.DEFAULT_ACTION, "target": "", "line": "", "suspicion": 0, "valid": false}, "bystanders": {}}
	var by_opts: Dictionary = req.get("bystanders", {})
	for id: String in by_opts:
		out.bystanders[id] = NpcRoles.DEFAULT_ACTION
	var parsed = parse_json(raw)
	if not parsed is Dictionary:
		return out
	var p = parsed.get("primary")
	if p is Dictionary:
		var action := str(p.get("action", ""))
		var target := str(p.get("target", ""))
		var line := clean_line(str(p.get("line", "")))
		var raw_len := str(p.get("line", "")).strip_edges().length()
		var targets: Dictionary = req.get("targets", {})
		var talk := NpcRoles.normalise_action(action, targets.has("tell") and target in targets["tell"])
		if talk != action:
			action = talk  # "tell" / "say" / "greet" to the speaker: just talking (playtest 5)
			target = ""
			if not action in req.get("allowed", []) and "face" in req.get("allowed", []):
				action = "face"  # a fixed reflex or a narrow menu without "speak"
		var kind := NpcRoles.target_kind(action)
		if kind == "":
			target = ""  # a verb with no target: whatever the model put there doesn't matter
		elif kind == "peer" and targets.has(action) and targets[action].size() == 1:
			target = targets[action][0]  # only ever the speaker
		var ok: bool = action in req.get("allowed", []) and targets.has(action) and target in targets[action] and raw_len <= LINE_MAX
		var s := int(p.get("suspicion", 0)) if (p.get("suspicion") is float or p.get("suspicion") is int) else 0
		if ok:
			out.primary = {"action": action, "target": target, "line": line, "suspicion": clampi(s, -1, 1), "valid": true}
			for k: String in ["situation", "intent"]:
				if p.get(k) is String:
					out.primary[k] = p[k]  # the scripted brain's: the host picks the take
		elif raw_len <= LINE_MAX and line != "":
			# A good line with an action/target pair we can't do (#383 playtest: walk_to "player:1"):
			# keep the words, just face the speaker. Godot never runs an unvalidated action.
			var safe := "face" if "face" in req.get("allowed", []) else NpcRoles.DEFAULT_ACTION
			out.primary = {"action": safe, "target": "", "line": line, "suspicion": clampi(s, -1, 1), "valid": false, "kept_line": true}
	var b = parsed.get("bystanders")
	if b is Dictionary:
		for id: String in by_opts:
			var a := str(b.get(id, ""))
			if a in by_opts[id]:
				out.bystanders[id] = a
	return out


func _apply_turn(job: Dictionary, req: Dictionary, raw: String, ms: int) -> void:
	var v := validate_turn(raw, req)
	var p: Node3D = job.primary
	var peer := int(job.peer)
	var pr: Dictionary = v.primary
	TalkLog.result(req.id, "batched", ms, "npc=%s action=%s target=%s valid=%s line_hash=%s bystanders=%s" % [p.name, pr.action,
		pr.target if pr.target != "" else "-", pr.valid, TalkLog.sha(pr.line), JSON.stringify(v.bystanders)])
	if not pr.valid:
		TalkLog.out("invalid id=%d raw=%s" % [req.id, raw.replace("\n", " ").left(300)])
	var m := mind_for(p)
	if peer != 0:
		m.adjust_suspicion(peer, int(pr.suspicion))
	var situation := str(pr.get("situation", ""))
	if str(pr.get("intent", "")) != "" and peer != 0:
		_note_asked(p, peer, str(pr.intent))
	if situation == "":
		pr.line = _fresh_line(p, pr, req, str(job.text))  # a model's own words
	else:
		TalkLog.out("exchange id=%s npc=%s asked=\"%s\" situation=%s" % [str(req.get("id", "?")), p.name,
			str(job.text).replace("\"", "'"), situation])
	var reflexed: bool = str(req.get("fixed", "")) != "" and str(req.fixed) == pr.action
	var res := {"follow": null} if reflexed else actions.apply(p, pr.action, pr.target, peer)  # a reflex is done already
	pr.line = _send(p, pr.line, pr.action, pr.target, situation)  # the take actually said
	if pr.line != "":
		# Its own words, in its own memory only (others overhearing a reply isn't evidence: #383 playtest).
		_logged(p, m.remember(NpcMind.SEEN, "You said to %s: \"%s\"" % [name_of(peer), pr.line], peer, "self", now()))
	for b: Node3D in job.bystanders:
		if not is_instance_valid(b):
			continue
		var a: String = v.bystanders.get(npc_id(b), NpcRoles.DEFAULT_ACTION)
		if str(req.get("by_fixed", {}).get(npc_id(b), "")) != a:
			actions.apply(b, a, "player:%d" % peer if NpcRoles.target_kind(a) == "peer" else "", peer)
		_send(b, "", a, "")
	var follow = res.follow
	if follow != null and is_instance_valid(follow):
		var used := int(_followups.get(job.root, 0))
		if chain_allows(int(job.depth), used):
			_followups[job.root] = used + 1
			enqueue({"kind": "turn", "root": job.root, "depth": int(job.depth) + 1, "player": false, "peer": peer,
				"text": "%s waves you over to deal with %s." % [npc_label(p).capitalize(), name_of(peer)], "group": false,
				"primary": follow, "bystanders": [] as Array[Node3D]})
		else:
			TalkLog.out("chain bound root=%d depth=%d: no follow-up" % [job.root, job.depth])


## The model's line, unless it repeats one of the NPC's last lines or makes a
## bad claim ("I'm not a robber"): then an in-character variant (the scripted
## brain's line, the reflex's line, the role's default), else no line. Logs the
## exchange for QA. (#383, owner's playtests)
func _fresh_line(npc: Node3D, pr: Dictionary, req: Dictionary, asked: String) -> String:
	var line := LineQuality.fix_articles(str(pr.line))
	if line == "":
		return ""
	var role := NpcRoles.role_of(npc)
	var recent := LineQuality.own_lines(mind_for(npc).all_entries())
	var why := ""
	if LineQuality.near_repeat(line, recent):
		why = "repeat"
	elif LineQuality.bad_claim(line, role):
		why = "claim"
	elif LineQuality.foreign(line):
		why = "script"
	var out := line
	if why != "":
		var scripted = parse_json(BrainScripted.decide(req))
		var candidates: Array = []
		var fixed := str(req.get("fixed", ""))
		if fixed != "":
			candidates.append(SpokenOrders.reflex_line(fixed))  # the action's own words first
		if LineQuality.knowledge_asked(asked):
			var known: Array = NpcRoles.knowledge_lines(role).duplicate()
			var start := absi(int(req.get("id", 0))) % maxi(1, known.size())
			candidates.append_array(known.slice(start) + known.slice(0, start))  # a different one each time
		if scripted is Dictionary and scripted.get("primary") is Dictionary:
			candidates.append(str(scripted.primary.get("line", "")))
		candidates.append(SpokenOrders.reflex_line(str(req.get("fixed", ""))))
		candidates.append(BrainScripted.default_line(role))
		candidates.append_array(FILLERS.get(role, FILLERS["*"]))
		out = LineQuality.pick_fresh(candidates, recent, role)
	TalkLog.out("exchange id=%s npc=%s asked=\"%s\" said=\"%s\"%s" % [str(req.get("id", "?")), npc.name,
		asked.replace("\"", "'"), out.replace("\"", "'"), (" replaced=%s model=\"%s\"" % [why, line.replace("\"", "'")]) if why != "" else ""])
	return out


## Host: broadcast `npc`'s line and action (SpokenOrders uses it too: same utt
## ids, log and hashes). With a `situation`, the line is the NPC's own voice's
## next take of it (TalkLines) and `line` only a fallback. Returns the line sent.
func send(npc: Node3D, line: String, action: String, target: String, situation := "") -> String:
	return _send(npc, line, action, target, situation)


## The recorded voice of `npc` in this layout (TalkVoices).
func voice_of(npc: Node) -> String:
	return TalkVoices.for_node(npc, int(heist.get("layout_seed")) if heist != null and heist.get("layout_seed") != null else 0)


## How often `peer` asked `npc` each intent within BrainScripted.REPEAT_WINDOW.
func asked_counts(npc: Node, peer: int) -> Dictionary:
	var out := {}
	for e: Array in _asked.get("%s|%d" % [npc.name, peer], []):
		if now() - float(e[1]) <= BrainScripted.REPEAT_WINDOW:
			out[e[0]] = int(out.get(e[0], 0)) + 1
	return out


func _note_asked(npc: Node, peer: int, intent: String) -> void:
	var key := "%s|%d" % [npc.name, peer]
	var list: Array = _asked.get(key, []).filter(func(e: Array) -> bool: return now() - float(e[1]) <= BrainScripted.REPEAT_WINDOW)
	list.append([intent, now()])
	_asked[key] = list


## The take `npc` says next for `situation` in `voice`: [resolved situation, take
## (1-based), text], or [] when the voice has no line for it. Rotates per NPC.
func pick_take(npc: Node, voice: String, situation: String) -> Array:
	var resolved := TalkLines.resolve(voice, situation)
	if resolved == "":
		return []
	var takes := TalkLines.takes(voice, resolved)
	var key := "%s|%s" % [npc.name, resolved]
	var n := TalkLines.next_take(takes.size(), int(_last_take.get(key, 0)), hash(str(npc.name)))
	_last_take[key] = n
	return [resolved, n, str(takes[n - 1])]


func _send(npc: Node3D, line: String, action: String, target: String, situation := "") -> String:
	_utt += 1
	lines_sent += 1
	var voice := voice_of(npc)
	var clip := ""
	if situation != "":
		var t := pick_take(npc, voice, situation)
		if not t.is_empty():
			line = t[2]
			clip = TalkLines.clip_id(voice, t[0], t[1])
	TalkLog.out("send utt=%d npc=%s action=%s target=%s voice=%s clip=%s line_hash=%s" % [_utt, npc.name, action,
		target if target != "" else "-", voice, clip if clip != "" else "-", TalkLog.line_hash(str(npc.name), action, target, line)])
	if net != null:
		net.send_line(_utt, npc.get_path(), voice, line, action, target, clip)
	return line


func _apply_verdict(job: Dictionary, req: Dictionary, raw: String, ms: int) -> void:
	var parsed = parse_json(raw)
	var verdict := str(parsed.get("verdict", "")) if parsed is Dictionary else ""
	TalkLog.result(req.id, "contradiction", ms, "npc=%s verdict=%s" % [job.npc.name, verdict if verdict != "" else "invalid"])
	if not is_instance_valid(job.npc) or not verdict in ["same_story", "different_stories"]:
		return
	var pair: Array = job.pair
	var m := mind_for(job.npc)
	var a := name_of(int(pair[0]))
	var b := name_of(int(pair[2]))
	if verdict == "different_stories":
		m.mood = "suspicious"
		m.adjust_suspicion(int(pair[0]), 1)
		m.adjust_suspicion(int(pair[2]), 1)
		_logged(job.npc, m.pin(NpcMind.SEEN, "You noticed %s and %s tell different stories." % [a, b], int(pair[0]), "self", now()))
	else:
		_logged(job.npc, m.pin(NpcMind.SEEN, "You noticed %s and %s tell the same story." % [a, b], int(pair[0]), "self", now()))


## Parsed JSON, or null: a model's broken output is expected, not an engine error. Pure.
static func parse_json(raw: String) -> Variant:
	if raw.strip_edges() == "":
		return null
	var j := JSON.new()
	return j.data if j.parse(raw) == OK else null
