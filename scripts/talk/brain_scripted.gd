class_name BrainScripted
extends RefCounted
## The talk brain (#383, spec §5; the default since the owner's 2026-12-03
## decision): keyword rules -> an action and a SITUATION, whose line comes from
## the recorded line table (TalkLines). Same input, same output. Answers in the
## same JSON the model gives (plus "situation"), so the director validates both
## the same way; the host then picks the take (TalkDirector).
##
## Intents, in order: a reflex that already happened; a "different stories"
## verdict; the role's own keyword rules (vault, slip, snack…); then the shared
## ones (claim_official, compliment, bye, greet). The same intent from the same
## player again within REPEAT_WINDOW s is "repeat", the third time "annoyed".
## Suspicion of the speaker (NpcMind) of SUSPICIOUS_AT or more makes it
## "suspicious"; CHARMED_AT or less turns small talk "charmed".

const NAME := "scripted"

## The same intent again within this long (s) is a repeat (the director keeps the history).
const REPEAT_WINDOW := 30.0
const SUSPICIOUS_AT := 2
const CHARMED_AT := -2

## Per role: [keywords, action, target ("" / anchor / "peer"), situation]. First
## match wins; a rule whose action isn't allowed right now is skipped. Keywords
## match anywhere in the lowercased text.
const RULES := {
	"concierge": [
		[["slip", "form", "permit", "paper", "sign"], "check_ledger", "", "slip"],
		[["restoration", "polish", "union"], "nod", "", "restoration"],
		[["statue"], "refuse", "peer", "statue"],
		[["manager", "boss", "vip", "director"], "nod", "", "title"],
		[["guard", "police", "help"], "call_guard", "", "help"],
		[["janitor", "mop", "clean"], "point_at", "statue", "janitor"],
	],
	"janitor": [
		[["inspector", "inspection"], "nod", "", "inspector"],
		[["help", "chore", "mop", "clean", "bucket"], "nod", "", "help"],
		[["statue", "polish", "dust"], "steady_statue", "", "statue"],
		[["floor", "walk", "wet"], "wet_floor_sign", "statue", "floor"],
		[["vault", "key"], "speak", "", "vault"],
	],
	"teller": [
		[["vault", "in charge", "key"], "speak", "", "vault"],
		[["account", "deposit", "money", "cash", "parrot", "loan"], "nod", "", "account"],
		[["manager", "boss"], "call_manager", "", "manager"],
		[["guard", "police", "rob", "help"], "call_guard", "", "help"],
		[["statue"], "point_at", "door", "statue"],
	],
	"customer": [
		[["film", "famous", "celebrity", "star", "camera"], "film", "peer", "famous"],
		[["statue", "polish"], "point_at", "statue", "statue"],
		[["gossip", "secret", "news", "heard", "rumour", "rumor"], "speak", "", "gossip"],
		[["everybody", "everyone", "calm"], "nod", "", "default"],
	],
	"manager": [
		[["complaint", "problem", "feedback"], "nod", "", "complaint"],
		[["police", "rob"], "call_guard", "", "help"],
		[["vault", "safe", "key"], "speak", "", "vault"],
		[["reputation", "scandal", "press", "newspaper"], "shake_head", "", "reputation"],
	],
	"guard": [
		[["snack", "donut", "doughnut", "coffee", "sandwich"], "nod", "", "snack"],
		[["statue", "door"], "block", "door", "statue"],
		[["vault", "key"], "speak", "", "vault"],
		[["rule", "allowed", "loiter", "permitted"], "speak", "", "rules"],
	],
}

## The shared intents: [situation, whole words or phrases, action]. First match wins.
const INTENTS := [
	["claim_official", ["inspector", "inspection", "head office", "official", "officially", "restoration", "delivery", "auditor", "audit"], "nod"],
	["compliment", ["lovely", "nice", "beautiful", "handsome", "smart", "amazing", "wonderful", "brilliant", "fantastic", "gorgeous",
		"love your", "like your", "great job", "well done", "looking good", "you look"], "nod"],
	["bye", ["bye", "goodbye", "see you", "see ya", "cheerio", "farewell", "take care", "later"], "nod"],
	["greet", ["hello", "hi", "hey", "hiya", "howdy", "greetings", "good morning", "good afternoon", "good evening", "morning", "afternoon"], "nod"],
]
## Situations small talk is; a charmed NPC answers these warmly instead.
const CHAT: Array[String] = ["greet", "default", "hesitant_reply", "forceful_reply", "compliment", "claim_official", "bye"]
## The action that goes with a mood or escalation line (when allowed).
const MOOD_ACTION := {"suspicious": "shake_head", "charmed": "nod", "repeat": "face", "annoyed": "shake_head"}
## Suspicion of the speaker each situation adds.
const SUSPICION := {"compliment": -1, "charmed": 0, "annoyed": 1, "contradiction": 1}

## A role's voice when the request doesn't name one (tests, the llama brain).
const ROLE_VOICE := {"teller": "teller", "concierge": "concierge", "manager": "manager", "janitor": "janitor",
	"guard": "guard_a", "customer": "customer_calm"}


func brain_name() -> String:
	return NAME


## The line for `role` when nothing matches (its default situation). Pure.
static func default_line(role: String) -> String:
	return TalkLines.first(ROLE_VOICE.get(role, "customer_calm"), "default")


## Words that matter in a claim (lowercase, 4+ letters). Pure.
static func keywords(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cleaned := ""
	for c in text.to_lower():
		cleaned += c if (c >= "a" and c <= "z") or c == " " else " "
	for w in cleaned.split(" ", false):
		if w.length() >= 4 and not w in ["this", "that", "here", "with", "from", "have", "your", "just", "about", "they", "were"] and not w in out:
			out.append(w)
	return out


## Same story or different? Shared keywords decide. Pure.
static func judge(a: String, b: String) -> String:
	var ka := keywords(a)
	var kb := keywords(b)
	if ka.is_empty() or kb.is_empty():
		return "same_story"
	var shared := 0
	for w in ka:
		if w in kb:
			shared += 1
	var overlap := float(shared) / float(mini(ka.size(), kb.size()))
	return "same_story" if overlap >= 0.5 else "different_stories"


## The shared intent of `text` (INTENTS: whole words or phrases), or "". Pure.
static func shared_intent(text: String) -> String:
	var norm := " " + SpokenOrders.normalise(text) + " "
	for row: Array in INTENTS:
		for w: String in row[1]:
			if norm.contains(" " + w + " "):
				return row[0]
	return ""


## Repeat or annoyed: `situation` asked `times_before` times already (within
## REPEAT_WINDOW). Pure.
static func escalate(situation: String, times_before: int) -> String:
	if times_before >= 2:
		return "annoyed"
	if times_before == 1:
		return "repeat"
	return situation


## The mood's say on a situation, from suspicion of the speaker. Pure.
static func mood_situation(situation: String, suspicion: int) -> String:
	if situation in ["contradiction", "annoyed"]:
		return situation
	if suspicion >= SUSPICIOUS_AT:
		return "suspicious"
	if suspicion <= CHARMED_AT and situation in CHAT:
		return "charmed"
	return situation


## Decide a request (TalkDirector.build_* output). Returns the JSON text. Pure.
## Turn requests may carry "voice" (the NPC's recorded voice), "suspicion" (of the
## speaker) and "asked" (intent -> times this player asked it lately).
static func decide(req: Dictionary) -> String:
	if req.get("kind", "") == "contradiction":
		return JSON.stringify({"verdict": judge(str(req.claim_a), str(req.claim_b))})
	if req.get("kind", "") == "order":
		return JSON.stringify(SpokenOrders.scripted_guess(str(req.get("text", ""))))  # an order at gunpoint
	var role: String = req.get("primary_role", "customer")
	var voice: String = str(req.get("voice", ""))
	if not TalkLines.is_voice(voice):
		voice = ROLE_VOICE.get(role, "customer_calm")
	var text: String = str(req.get("text", "")).to_lower()
	var allowed: Array = req.get("allowed", [])
	var action := ""
	var target := ""
	var situation := ""
	var intent := ""  # what was asked (for repeat detection); "" = not counted
	if str(req.get("fixed", "")) != "" and str(req.fixed) in allowed:
		action = str(req.fixed)  # a reflex already happened: words that fit it
		situation = SpokenOrders.reflex_situation(action)
		target = ("peer" if NpcRoles.target_kind(action) in ["peer", "place"] else "")
	elif req.get("contradiction", false):
		action = "refuse" if "refuse" in allowed else "shake_head"
		target = "peer" if action == "refuse" else ""
		situation = "contradiction"
	else:
		for rule: Array in RULES.get(role, []):
			if not rule[1] in allowed:
				continue
			var hit := false
			for k: String in rule[0]:
				if text.contains(k):
					hit = true
					break
			if hit:
				action = rule[1]
				target = rule[2]
				situation = rule[3]
				break
		if situation == "":
			situation = shared_intent(text)
			if situation != "":
				action = _intent_action(situation)
		if situation == "":
			situation = "default"
			match req.get("delivery", "neutral"):
				"hesitant":
					situation = "hesitant_reply"
				"forceful":
					situation = "forceful_reply"
		intent = situation
		var before := int(req.get("asked", {}).get(intent, 0))
		situation = escalate(situation, before)
		situation = mood_situation(situation, int(req.get("suspicion", 0)))
		if situation != intent:
			action = str(MOOD_ACTION.get(situation, action))
			target = ""
	if action == "" or not action in allowed:
		action = "face" if "face" in allowed else NpcRoles.DEFAULT_ACTION
		if NpcRoles.target_kind(action) == "":
			target = ""
	if target == "peer":
		target = "player:%d" % int(req.get("peer", 0))
	var by := {}
	for id: String in req.get("bystanders", {}):
		var opts: Array = req.bystanders[id]
		by[id] = "face" if "face" in opts else (str(opts[0]) if opts.size() == 1 else NpcRoles.DEFAULT_ACTION)
	var line := TalkLines.first(voice, situation)
	return JSON.stringify({"primary": {"action": action, "target": target, "line": line, "suspicion": int(SUSPICION.get(situation, 0)),
		"situation": situation, "intent": intent}, "bystanders": by})


static func _intent_action(situation: String) -> String:
	for row: Array in INTENTS:
		if row[0] == situation:
			return row[2]
	return ""


## The brain interface: answer through `done.call(raw_json, latency_ms, error)`.
func request(req: Dictionary, done: Callable) -> void:
	done.call_deferred(decide(req), 0, "")


func is_ready() -> bool:
	return true
