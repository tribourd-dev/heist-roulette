extends GutTest
## Talk to anyone, the host side (#383): roles, minds, perception, attribution,
## output validation, chain bounds, who answers, the scripted brain, the flags.
## Spec: docs/superpowers/specs/2026-12-01-local-ai-npc-talk-design.md

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var heist
var players: Node3D
var director: TalkDirector


func before_all() -> void:
	TalkLog.quiet = true


func after_all() -> void:
	TalkLog.quiet = false


func _heist() -> void:
	heist = HeistScript.new()
	add_child_autofree(heist)
	players = Node3D.new()
	add_child_autofree(players)
	heist.players_root = players
	_player(1, Vector3(5, 0, -4))
	heist.reset_state()
	heist.start_heist()
	for g in heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
		g.global_position = Vector3(-12, 0, -20)
	director = heist.get_node("TalkDirector")
	director.brain = director.fallback
	for c in heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED  # stand still at home
	await wait_physics_frames(3)


func _player(id: int, at: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = str(id)
	players.add_child(p)
	p.global_position = at
	return p


func _npc(n: String) -> Node3D:
	return heist.level.find_child(n, true, false)


func _kinds(npc: String, kind: String) -> Array:
	if not director.minds.has(npc):
		return []
	return director.minds[npc].all_entries().filter(func(e: Dictionary) -> bool: return e.kind == kind)


# --- Roles ------------------------------------------------------------------------------

func test_roles_table_is_valid() -> void:
	for id: String in NpcRoles.ROLES:
		var r: Dictionary = NpcRoles.ROLES[id]
		assert_true(str(r.goal).length() > 10, "%s has a goal" % id)
		assert_true(str(r.personality).length() > 10, "%s has a personality" % id)
		assert_false(r.keywords.is_empty(), "%s has keywords" % id)
		assert_true("continue_task" in r.actions, "%s can always carry on" % id)
		for a: String in r.actions:
			assert_true(NpcRoles.TARGET_KIND.has(a), "%s: %s is an action Godot executes" % [id, a])
		for an: String in r.anchors:
			assert_true(NpcActions.ANCHORS.has(an), "%s: anchor %s exists" % [id, an])
	assert_true(NpcRoles.allows("janitor", "wet_floor_sign"))
	assert_false(NpcRoles.allows("customer", "call_guard"), "customers don't raise alarms by talk")
	assert_eq(NpcRoles.normalise("barista"), "customer", "unknown roles talk like customers")
	assert_eq(NpcRoles.relevance("janitor", "The FLOOR is wet, grab a mop"), 3)


# --- Memory -----------------------------------------------------------------------------

func test_memory_ring_keeps_newest_and_pins() -> void:
	var m := NpcMind.new("Concierge", "concierge")
	m.pin(NpcMind.SEEN, "You noticed A and B tell different stories.", 1, "self", 0.0)
	for i in 15:
		m.remember(NpcMind.SEEN, "You saw thing %d." % i, 0, "self", float(i))
	assert_eq(m.memories.size(), NpcMind.RING)
	assert_eq(m.memories[0].text, "You saw thing 3.", "the oldest three dropped out")
	assert_eq(m.all_entries().size(), NpcMind.RING + 1, "the pinned verdict stays")
	assert_true(m.all_entries()[0].text.contains("different stories"))


func test_claim_attribution_and_rendering() -> void:
	var m := NpcMind.new("Concierge", "concierge")
	m.remember(NpcMind.CLAIM, "I'm from the polishing union.", 2, "2", 1.0)
	m.remember(NpcMind.CLAIM, "I'm the night janitor.", 3, "3", 2.0, true)
	m.remember(NpcMind.HEARSAY, "Player 2 says he polishes statues", 2, "Janitor", 3.0)
	var names := {2: "Player 2", 3: "Player 3"}
	var lines := m.render(names, {"Janitor": "the janitor"})
	assert_eq(lines[0], "Player 2 told you: \"I'm from the polishing union.\"")
	assert_eq(lines[1], "You overheard Player 3 say: \"I'm the night janitor.\"")
	assert_eq(lines[2], "The janitor told you: Player 2 says he polishes statues")
	assert_eq(m.claims_by_peer().keys(), [2, 3])
	var pair := m.unjudged_pair()
	assert_eq([pair[0], pair[2]], [2, 3], "claims from two players: a pair to judge")
	m.judged[NpcMind.pair_key(3, 2)] = true
	assert_eq(m.unjudged_pair(), [], "judged once")


# --- Output validation ----------------------------------------------------------------------

func _req() -> Dictionary:
	return {"allowed": ["continue_task", "nod", "point_at", "refuse"], "targets": {"continue_task": [""], "nod": [""],
		"point_at": ["door", "statue"], "refuse": ["player:2"]}, "bystanders": {"janitor": ["continue_task", "face"]}}


func test_validation_accepts_a_good_answer_and_cleans_it() -> void:
	var v := TalkDirector.validate_turn(JSON.stringify({"primary": {"action": "point_at", "target": "statue",
		"line": "  *sighs* The <b>statue</b> stays.  ", "suspicion": 1}, "bystanders": {"janitor": "face"}}), _req())
	assert_true(v.primary.valid)
	assert_eq(v.primary.action, "point_at")
	assert_eq(v.primary.line, "sighs The bstatue/b stays.", "markup stripped, trimmed")
	assert_eq(v.bystanders.janitor, "face")


func test_validation_rejects_bad_answers() -> void:
	var bad := ["not json at all", "{\"primary\": 3}",
		JSON.stringify({"primary": {"action": "call_guard", "target": "", "line": "Help!", "suspicion": 0}, "bystanders": {}}),
		JSON.stringify({"primary": {"action": "point_at", "target": "vault", "line": "There.", "suspicion": 0}, "bystanders": {}}),
		JSON.stringify({"primary": {"action": "nod", "target": "", "line": "x".repeat(141), "suspicion": 0}, "bystanders": {}}),
		JSON.stringify({"primary": {"action": "point_at", "target": "", "line": "There.", "suspicion": 0}, "bystanders": {}})]
	for raw: String in bad:
		var v := TalkDirector.validate_turn(raw, _req())
		assert_eq(v.primary.action, "continue_task", "fallback for %s" % raw.left(40))
		assert_false(v.primary.valid)
		# A wrong action or target keeps a good line (#383 playtest); broken JSON or an over-long line has none.
		var keeps: bool = raw.contains("\"Help!\"") or raw.contains("\"There.\"")
		assert_eq(v.primary.line != "", keeps, "line kept only when it was fine: %s" % raw.left(60))
		assert_eq(v.bystanders.janitor, "continue_task", "bystanders default too")
	var v := TalkDirector.validate_turn(JSON.stringify({"primary": {"action": "nod", "target": "", "line": "Hm.", "suspicion": 0},
		"bystanders": {"janitor": "call_guard", "ghost": "face"}}), _req())
	assert_true(v.primary.valid)
	assert_eq(v.bystanders.janitor, "continue_task", "a bystander action outside its list")
	assert_false(v.bystanders.has("ghost"), "unknown NPC ids are ignored")
	v = TalkDirector.validate_turn(JSON.stringify({"primary": {"action": "nod", "target": "statue", "line": "Hm.", "suspicion": 0},
		"bystanders": {}}), _req())
	assert_true(v.primary.valid, "a stray target on a verb that takes none is dropped")
	assert_eq(v.primary.target, "")
	v = TalkDirector.validate_turn(JSON.stringify({"primary": {"action": "refuse", "target": "", "line": "No.", "suspicion": 0},
		"bystanders": {}}), _req())
	assert_eq(v.primary.target, "player:2", "refuse can only mean the speaker")


# --- Chains, queue, ranking ----------------------------------------------------------------

func test_chain_bound() -> void:
	assert_true(TalkDirector.chain_allows(0, 0), "a root may earn one follow-up")
	assert_false(TalkDirector.chain_allows(0, 1), "only one")
	assert_false(TalkDirector.chain_allows(1, 0), "depth 1 never calls the model")
	assert_false(TalkDirector.chain_allows(2, 0))


class SilentBrain:
	extends RefCounted
	var asked := 0

	func brain_name() -> String:
		return "silent"

	func request(_req: Dictionary, _done: Callable) -> void:
		asked += 1  # never answers: the job stays in flight

	func is_ready() -> bool:
		return true


func test_queue_drops_reactions_never_player_utterances() -> void:
	await _heist()
	var silent := SilentBrain.new()
	director.brain = silent
	var con := _npc("Concierge")
	director.enqueue({"kind": "turn", "root": 1, "depth": 0, "player": true, "peer": 1, "text": "a", "group": false, "primary": con, "bystanders": [] as Array[Node3D]})
	assert_eq(silent.asked, 1, "one request in flight")
	for i in 3:
		director.enqueue({"kind": "turn", "root": 10 + i, "depth": 0, "player": false, "peer": 1, "text": "r", "group": false, "primary": con, "bystanders": [] as Array[Node3D]})
	assert_eq(director.queue_size(), 3)
	assert_true(director.enqueue({"kind": "turn", "root": 20, "depth": 0, "player": true, "peer": 1, "text": "p", "group": false, "primary": con, "bystanders": [] as Array[Node3D]}))
	assert_eq(director.queue_size(), 3, "the oldest reaction made room")
	assert_eq(director._queue[0].root, 11)
	assert_eq(director._queue[2].root, 20, "the player's utterance is queued")
	assert_eq(silent.asked, 1, "still one in flight")


func test_score_prefers_relevance_then_facing_then_distance() -> void:
	assert_gt(TalkDirector.score(2, -1.0, 10.0, 1, "janitor"), TalkDirector.score(0, 1.0, 1.0, 1, "teller"))
	assert_gt(TalkDirector.score(0, 1.0, 6.0, 1, "a"), TalkDirector.score(0, -1.0, 6.0, 1, "b"))
	assert_gt(TalkDirector.score(0, 0.0, 2.0, 1, "a"), TalkDirector.score(0, 0.0, 9.0, 1, "b"))
	assert_eq(TalkDirector.score(1, 0.0, 3.0, 7, "x"), TalkDirector.score(1, 0.0, 3.0, 7, "x"), "the tiebreak is seeded")


# --- The scripted brain ------------------------------------------------------------------------

func test_scripted_brain_is_deterministic() -> void:
	var req := {"kind": "turn", "primary_role": "janitor", "text": "Can I help with the mopping?", "peer": 2,
		"allowed": NpcRoles.get_role("janitor").actions, "bystanders": {"teller": ["continue_task", "face"]}}
	var a := BrainScripted.decide(req)
	assert_eq(a, BrainScripted.decide(req))
	var d: Dictionary = JSON.parse_string(a)
	assert_eq(d.primary.action, "nod")
	assert_eq(d.bystanders.teller, "face")
	assert_eq(BrainScripted.judge("I'm from the statue polishing union", "I'm the new night janitor here for my mop"), "different_stories")
	assert_eq(BrainScripted.judge("We polish statues for the union", "Our union polishes statues"), "same_story")


# --- Flags --------------------------------------------------------------------------------------

func test_flag_parsing() -> void:
	assert_eq(Network.parse_dev_args(PackedStringArray([])).talk_brain, "scripted", "recorded lines by default (2026-12-03)")
	assert_eq(Network.parse_dev_args(PackedStringArray(["--talk-brain=llama"])).talk_brain, "llama")
	assert_eq(Network.parse_dev_args(PackedStringArray(["--talk-brain=auto"])).talk_brain, "scripted", "auto is scripted now")
	assert_eq(Network.parse_dev_args(PackedStringArray(["--talk-brain=gpt"])).talk_brain, "scripted", "unknown -> scripted")
	var a := Network.parse_dev_args(PackedStringArray(["--talk-lobby"]))
	assert_true(a.talk_lobby)
	assert_true(a.one_more_thing, "the statue lobby")
	assert_eq(a.level, "bank")
	assert_eq(a.seed, 0)
	assert_eq(a.night, "none", "a plain night")
	var h := Network.parse_dev_args(PackedStringArray(["--dev-talk-host"]))
	assert_true(h.talk_host and h.talk_lobby and h.start_heist)


# --- In the bank lobby (perception, attribution, earshot, group) ------------------------------

func test_lobby_has_the_encounter_npcs() -> void:
	await _heist()
	var con: Civilian = _npc("Concierge")
	var jan: Civilian = _npc("Janitor")
	assert_not_null(con)
	assert_not_null(jan)
	assert_true(con.staff and jan.staff)
	assert_eq(NpcRoles.role_of(con), "concierge")
	assert_eq(NpcRoles.role_of(jan), "janitor")
	assert_eq(NpcRoles.role_of(heist.get_teller()), "teller")
	var statue := FounderStatue.of(heist)
	assert_false(TalkWitness.sees(con, statue.global_position + Vector3(0, 1.0, 0)), "the concierge's back is to the statue")
	assert_true(TalkWitness.sees(jan, statue.global_position + Vector3(0, 1.0, 0)), "the janitor faces it")


func test_only_perceivers_remember_a_silent_action() -> void:
	await _heist()
	heist.heist_event.emit("bag_grabbed", {"by": 1, "bag": FounderStatue.NODE_NAME, "kind": "statue", "value": 7500})
	assert_eq(_kinds("Janitor", NpcMind.SEEN).size(), 1, "the janitor saw the statue lifted")
	assert_eq(_kinds("Concierge", NpcMind.SEEN).size(), 0, "the concierge, facing away, didn't")
	for k: String in director.minds:
		for e in director.minds[k].all_entries():
			assert_true(TalkWitness.sees(_npc(k), FounderStatue.of(heist).global_position + Vector3(0, 1.0, 0)),
				"%s remembers only what it could see" % k)
	# A footstep isn't remembered by anyone; a loud bang is, by those who hear it.
	heist.noise_made.emit(Vector3(0, 0, -3), 3.0, false)
	await wait_physics_frames(2)
	assert_eq(_kinds("Teller", NpcMind.SEEN).size(), 0)


func test_direct_claims_carry_the_speaker_and_stay_in_earshot() -> void:
	await _heist()
	var con := _npc("Concierge")
	heist.get_player(1).global_position = con.global_position + Vector3(1.0, 0, -1.4)
	director.handle_say(1, "I'm from the statue polishing union.", con.get_path(), TalkNet.MODE_DIRECT)
	var claims := _kinds("Concierge", NpcMind.CLAIM)
	assert_eq(claims.size(), 1)
	assert_eq(claims[0].source, "1")
	assert_false(claims[0].overheard)
	assert_eq(_kinds("Janitor", NpcMind.CLAIM).size(), 0, "the janitor is out of earshot")
	# Too far for a direct address: refused, nothing remembered.
	director.handle_say(1, "Hello?", _npc("Janitor").get_path(), TalkNet.MODE_DIRECT)
	assert_eq(_kinds("Janitor", NpcMind.CLAIM).size(), 0)


func test_two_stories_run_a_contradiction_check() -> void:
	await _heist()
	var con := _npc("Concierge")
	heist.get_player(1).global_position = con.global_position + Vector3(1.0, 0, -1.4)
	_player(2, con.global_position + Vector3(-1.0, 0, -1.4))
	director.handle_say(1, "I'm from the statue polishing union.", con.get_path(), TalkNet.MODE_DIRECT)
	await wait_frames(3)
	director.handle_say(2, "I'm the new night janitor, here for my mop.", con.get_path(), TalkNet.MODE_DIRECT)
	await wait_frames(5)
	var m: NpcMind = director.minds["Concierge"]
	assert_eq(m.claims_by_peer().keys().size(), 2, "claims from both players, each with its own peer id")
	assert_eq(m.pinned.size(), 1, "the verdict is pinned")
	assert_true(str(m.pinned[0].text).contains("different stories"))
	assert_eq(m.mood, "suspicious")


func test_group_shout_is_one_request_for_at_most_four() -> void:
	await _heist()
	heist.get_player(1).global_position = Vector3(-1, 0, -3.6)
	var before := TalkLog.requests
	var sent := director.lines_sent
	director.handle_say(1, "Everybody stay calm, the statue is going out for polishing!", NodePath(), TalkNet.MODE_GROUP)
	await wait_frames(3)
	assert_eq(TalkLog.requests - before, 1, "one batched request")
	assert_between(director.lines_sent - sent, 1, 4, "the primary and up to 3 bystanders")
	var heard := 0
	for k: String in director.minds:
		if not _kinds(k, NpcMind.CLAIM).is_empty():
			heard += 1
	assert_gt(heard, 1, "everyone in earshot keeps the shout")
