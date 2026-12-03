extends GutTest
## The recorded NPC line table (TalkLines), the scripted brain's intents, take
## rotation and the caption-only fallback (owner's decision 2026-12-03:
## pre-recorded lines instead of a live model and live speech).

## Voices a player can talk to or order about, per NpcRoles role.
const ASKABLE := {
	"teller": ["teller"], "concierge": ["concierge"], "manager": ["manager"], "janitor": ["janitor"],
	"guard": ["guard_a", "guard_b"],
	"customer": ["customer_calm", "customer_nervous", "customer_bold", "customer_nosy", "staff"],
}


func _brain_situations(role: String) -> Array:
	var out: Array = ["default", "hesitant_reply", "forceful_reply", "repeat", "annoyed", "suspicious", "charmed", "contradiction"]
	for row: Array in BrainScripted.INTENTS:
		out.append(row[0])
	for rule: Array in BrainScripted.RULES.get(role, []):
		out.append(rule[3])
	out.append_array(SpokenOrders.REFLEX_SITUATION.values())
	return out


func _order_situations() -> Array:
	var out: Array = SpokenOrders.REPLY_SITUATION.values() + SpokenOrders.HOLDUP_SITUATION.values()
	out.append_array(["refuse", "run_to_guard"])
	return out


# --- The table ---------------------------------------------------------------------------

func test_every_voice_has_the_shared_set() -> void:
	for v: String in TalkLines.VOICES:
		for s: String in TalkLines.SHARED:
			assert_true(TalkLines.has(v, s), "%s %s" % [v, s])


func test_every_situation_the_brain_or_orders_can_emit_has_a_line_for_every_voice_asked_it() -> void:
	for role: String in ASKABLE:
		var situations := _brain_situations(role) + _order_situations()
		for v: String in ASKABLE[role]:
			for s: String in situations:
				assert_ne(TalkLines.resolve(v, s), "", "%s can't say %s" % [v, s])
				assert_false(TalkLines.takes(v, s).is_empty(), "%s %s" % [v, s])


func test_every_fallback_chain_ends_for_every_voice() -> void:
	for v: String in TalkLines.VOICES:
		for s: String in TalkLines.FALLBACK:
			assert_ne(TalkLines.resolve(v, s), "", "%s %s: the chain must end in the shared set" % [v, s])


func test_lines_from_the_voice_script() -> void:
	assert_eq(TalkLines.takes("teller", "vault").size(), 3)
	assert_eq(TalkLines.first("concierge", "slip"), "A slip? Let me consult the ledger. Nothing leaves without a stamp.")
	assert_eq(TalkLines.first("customer_nervous", "get_down"), "Down! I'm down! Is this down enough?")
	assert_eq(TalkLines.takes("customer_bold", "get_down").size(), 2, "the order table's two rows")
	assert_eq(TalkLines.first("guard_b", "snack"), TalkLines.first("guard_a", "snack"), "both guards read one table")
	assert_ne(TalkLines.table().guard_b.snack.tone, TalkLines.table().guard_a.snack.tone, "B's reading is drier")
	assert_eq(TalkLines.takes("police", "megaphone"), Barks.LINES.police.megaphone, "police barks are the police voice's lines")
	assert_eq(TalkLines.resolve("customer_calm", "compliment"), "default", "no compliment line: the next best one")
	assert_eq(TalkLines.resolve("janitor", "claim_official"), "inspector")
	assert_eq(TalkLines.resolve("concierge", "claim_official"), "restoration")


func test_clip_ids_and_files() -> void:
	assert_eq(TalkLines.clip_id("teller", "vault", 2), "teller_vault_2")
	assert_eq(TalkLines.clip_path("teller_vault_2"), "res://assets/audio/shared/talk_teller_vault_2.ogg")
	assert_eq(TalkLines.situation_of("teller_vault_2"), "vault")
	assert_eq(TalkLines.situation_of("customer_nosy_already_down_1"), "already_down")
	assert_eq(TalkLines.situation_of("guard_a_bark_alert_3"), "bark_alert")
	assert_eq(TalkLines.situation_of("nobody_vault_1"), "")
	assert_eq(TalkLines.bark_clip("guard_b", "guard", "alert", 0), "guard_b_bark_alert_1")
	assert_eq(TalkLines.bark_clip("police", "police", "megaphone", 2), "police_megaphone_3")


func test_every_clip_file_is_unique_and_follows_the_asset_naming() -> void:
	var seen := {}
	var re := RegEx.create_from_string("^[a-z0-9_]+\\.ogg$")
	for r: Array in TalkLines.rows():
		assert_false(seen.has(r[3]), "duplicate %s" % r[3])
		seen[r[3]] = true
		assert_not_null(re.search(str(r[3])), "snake_case: %s" % r[3])
		assert_ne(str(r[4]), "", "a line for %s" % r[3])
	assert_gt(seen.size(), 500, "about 600 clips")


func test_the_recording_csv_matches_the_table() -> void:
	var f := FileAccess.open("res://docs/audio/npc-voice-lines.csv", FileAccess.READ)
	assert_not_null(f, "docs/audio/npc-voice-lines.csv exists")
	if f == null:
		return
	var text := f.get_as_text().replace("\r", "")
	assert_eq(text, TalkLines.csv(), "the CSV drifted from scripts/talk/talk_lines.gd: run tools/talk_lines.sh --write")


func test_csv_quotes_commas_and_quotes() -> void:
	assert_eq(TalkLines._csv_field("Okay, okay!"), "\"Okay, okay!\"")
	assert_eq(TalkLines._csv_field("We say 'feedback'."), "We say 'feedback'.")
	assert_eq(TalkLines._csv_field("a \"b\""), "\"a \"\"b\"\"\"")


# --- Takes ----------------------------------------------------------------------------------

func test_takes_rotate_without_a_back_to_back_repeat() -> void:
	for count in range(2, 5):
		var last := 0
		var seen := {}
		for i in count * 3:
			var n := TalkLines.next_take(count, last, 7)
			assert_between(n, 1, count)
			assert_ne(n, last, "never the same take twice in a row")
			seen[n] = true
			last = n
		assert_eq(seen.size(), count, "every take comes round")
	assert_eq(TalkLines.next_take(1, 1, 5), 1, "one take: always it")
	assert_ne(TalkLines.next_take(3, 0, 0), TalkLines.next_take(3, 0, 1), "the first take depends on the NPC")


func test_the_host_rotates_takes_per_npc_and_situation() -> void:
	var d := TalkDirector.new()
	var a := Node3D.new()
	a.name = "Teller"
	var b := Node3D.new()
	b.name = "Concierge"
	var first: Array = d.pick_take(a, "teller", "vault")
	var second: Array = d.pick_take(a, "teller", "vault")
	assert_eq(first[0], "vault")
	assert_ne(first[1], second[1], "the same NPC never says the same take twice running")
	assert_eq(second[2], TalkLines.takes("teller", "vault")[second[1] - 1])
	var other: Array = d.pick_take(b, "concierge", "claim_official")
	assert_eq(other[0], "restoration", "resolved along the fallback")
	assert_eq(d.pick_take(a, "nobody", "vault"), [], "an unknown voice: no line")
	a.free()
	b.free()
	d.free()


func test_caption_only_duration_comes_from_the_words() -> void:
	assert_almost_eq(TalkLines.estimate_secs("Yeah?"), 0.8, 0.001, "a floor")
	assert_gt(TalkLines.estimate_secs("I can open it, but only with my key, and it takes a minute at the door."),
		TalkLines.estimate_secs("Next in the queue, please."))
	assert_almost_eq(TalkLines.estimate_secs("word ".repeat(40)), 5.0, 0.001, "a ceiling")
	assert_almost_eq(NpcVoice.mouth_secs(null, "Next in the queue, please."), TalkLines.estimate_secs("Next in the queue, please."), 0.001)


func test_a_missing_clip_is_reported_once_per_situation() -> void:
	NpcVoice._warned.clear()
	assert_true(NpcVoice.note_missing("teller_vault_1"))
	assert_false(NpcVoice.note_missing("teller_vault_2"), "same situation: quiet")
	assert_true(NpcVoice.note_missing("teller_greet_1"))
	assert_false(NpcVoice.note_missing("not_a_clip"))
	NpcVoice._warned.clear()


# --- The scripted brain's intents -----------------------------------------------------------

func _decide(role: String, text: String, extra := {}) -> Dictionary:
	var req := {"kind": "turn", "primary_role": role, "text": text, "peer": 2, "allowed": NpcRoles.get_role(role).actions}
	req.merge(extra, true)
	return JSON.parse_string(BrainScripted.decide(req)).primary


func test_shared_intents_by_keywords() -> void:
	assert_eq(BrainScripted.shared_intent("Hello there!"), "greet")
	assert_eq(BrainScripted.shared_intent("Good afternoon."), "greet")
	assert_eq(BrainScripted.shared_intent("Bye now"), "bye")
	assert_eq(BrainScripted.shared_intent("See you later!"), "bye")
	assert_eq(BrainScripted.shared_intent("What a lovely tie."), "compliment")
	assert_eq(BrainScripted.shared_intent("I'm from head office."), "claim_official")
	assert_eq(BrainScripted.shared_intent("Hi, I'm the inspector."), "claim_official", "the claim beats the greeting")
	assert_eq(BrainScripted.shared_intent("This is a delivery."), "claim_official")
	assert_eq(BrainScripted.shared_intent("Is this the right queue?"), "", "'this' isn't 'hi'")
	assert_eq(BrainScripted.shared_intent("What time is it?"), "")


func test_the_brain_names_a_situation_and_its_voice_line() -> void:
	var p := _decide("teller", "Hello!", {"voice": "teller"})
	assert_eq(p.situation, "greet")
	assert_eq(p.line, TalkLines.first("teller", "greet"))
	assert_eq(p.action, "nod")
	p = _decide("teller", "Who has the vault key?", {"voice": "teller"})
	assert_eq(p.situation, "vault", "the role's own rules come first")
	p = _decide("janitor", "I'm the inspector.", {"voice": "janitor"})
	assert_eq(p.situation, "inspector")
	assert_eq(p.line, "An inspector? An inspector! Quick, hide the bucket!")
	p = _decide("customer", "Get on with it", {"voice": "customer_bold"})
	assert_eq(p.line, "Ask someone else.", "a customer's default in its own voice")
	p = _decide("manager", "From head office, actually.", {"voice": "manager"})
	assert_eq(p.situation, "claim_official")
	assert_eq(_decide("teller", "Hello!", {"voice": "teller"}), _decide("teller", "Hello!", {"voice": "teller"}), "deterministic")


func test_asking_again_repeats_then_annoys() -> void:
	var p := _decide("teller", "Who has the key?", {"voice": "teller", "asked": {"vault": 1}})
	assert_eq(p.situation, "repeat")
	assert_eq(p.intent, "vault", "the history counts what was asked")
	p = _decide("teller", "Who has the key?", {"voice": "teller", "asked": {"vault": 2}})
	assert_eq(p.situation, "annoyed")
	assert_eq(p.line, "I've told you three times now!")
	assert_eq(int(p.suspicion), 1, "annoyance makes them warier")
	p = _decide("teller", "Hello!", {"voice": "teller", "asked": {"vault": 2}})
	assert_eq(p.situation, "greet", "another question: a fresh answer")


func test_suspicion_and_charm_change_the_answer() -> void:
	var p := _decide("concierge", "Hello.", {"voice": "concierge", "suspicion": 2})
	assert_eq(p.situation, "suspicious")
	assert_eq(p.action, "shake_head")
	p = _decide("concierge", "Hello.", {"voice": "concierge", "suspicion": -2})
	assert_eq(p.situation, "charmed")
	p = _decide("teller", "Where's the vault key?", {"voice": "teller", "suspicion": -3})
	assert_eq(p.situation, "vault", "charm only changes small talk")
	p = _decide("teller", "Where's the vault key?", {"voice": "teller", "suspicion": 1})
	assert_eq(p.situation, "vault", "a little suspicion isn't enough")
	p = _decide("teller", "Lovely earrings!", {"voice": "teller"})
	assert_eq(p.situation, "compliment")
	assert_eq(int(p.suspicion), -1, "a compliment warms them up")


func test_contradiction_and_reflexes_still_win() -> void:
	var p := _decide("concierge", "Hello.", {"voice": "concierge", "contradiction": true, "suspicion": 3})
	assert_eq(p.situation, "contradiction")
	assert_eq(p.action, "refuse")
	assert_eq(p.line, TalkLines.first("concierge", "contradiction"))
	p = _decide("customer", "Hello.", {"voice": "customer_nervous", "fixed": "get_down"})
	assert_eq(p.situation, "get_down")
	assert_eq(p.action, "get_down")
	assert_eq(p.line, TalkLines.first("customer_nervous", "get_down"))


func test_delivery_picks_the_reply_set() -> void:
	assert_eq(_decide("teller", "Um.", {"voice": "teller", "delivery": "hesitant"}).situation, "hesitant_reply")
	assert_eq(_decide("teller", "Um.", {"voice": "teller", "delivery": "forceful"}).situation, "forceful_reply")
	assert_eq(_decide("teller", "Um.", {"voice": "teller"}).situation, "default")


func test_order_replies_come_from_the_table() -> void:
	assert_eq(SpokenOrders.reply_situation("get_down", "nervous"), "get_down")
	assert_eq(SpokenOrders.reply_situation("get_down", "get_down_refuse"), "refuse")
	assert_eq(SpokenOrders.reply_situation("go_there", "go_argue"), "go_argue")
	assert_eq(SpokenOrders.reply_situation("crowd_floor", "bold_run"), "run_to_guard")
	assert_eq(SpokenOrders.reply_situation("phone", "bold_refuse"), "refuse")
	assert_eq(SpokenOrders.reply_situation("hands_up", "calm"), "hands_up")
	assert_eq(SpokenOrders.reply_situation("count", "calm"), "", "no recorded line: HoldupLines' caption")
	assert_eq(SpokenOrders.reply_for("get_down", "bold", 0.0), "Fine. But I'm not enjoying it.")
	assert_eq(SpokenOrders.reflex_line("give", "customer_nosy"), "Can I post one last thing first?")
	assert_eq(TalkLines.first("concierge", "go_argue"), "I can't leave my post! Who'll stamp the slips?")
	assert_eq(TalkLines.resolve("teller", "go_argue"), "annoyed", "no line of her own: the nearest one she has")
