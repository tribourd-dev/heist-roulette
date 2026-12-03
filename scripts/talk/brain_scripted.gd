class_name BrainScripted
extends RefCounted
## The deterministic brain (#383, spec §5): keyword rules -> an action and a
## line from a table. Used on CI, in unit tests, when local AI is missing, and
## for any turn the model doesn't answer in time. Same input, same output.
## Answers in the same JSON the model gives, so the director validates both
## the same way.

const NAME := "scripted"

## Per role: [keywords, action, target ("" / anchor / "peer"), line]. First match wins.
const RULES := {
	"concierge": [
		[["slip", "form", "permit", "paper", "sign"], "check_ledger", "", "A slip? Let me consult the ledger. Nothing leaves without a stamp."],
		[["restoration", "polish", "union"], "nod", "", "Restoration, you say? How very official. Do carry on."],
		[["statue"], "refuse", "peer", "The Founder stays put unless I see the proper paperwork."],
		[["manager", "boss", "vip", "director"], "nod", "", "Ah, a person of title! Right this way, of course."],
		[["guard", "police", "help"], "call_guard", "", "Security! A word, please!"],
		[["janitor", "mop", "clean"], "point_at", "statue", "The janitor's over by the statue. Mind the wet floor."],
	],
	"janitor": [
		[["help", "chore", "mop", "clean", "bucket"], "nod", "", "Help? Finally. Grab a mop and we'll talk."],
		[["statue", "polish", "dust"], "steady_statue", "", "That statue's heavier than it looks. Careful with it."],
		[["floor", "walk", "wet", "inspector"], "wet_floor_sign", "statue", "Floor's wet. Sign's going up. Walk round."],
	],
	"teller": [
		[["vault", "in charge", "key"], "speak", "", "I can open it, but only with my key, and it takes a minute at the door."],
		[["account", "deposit", "money", "cash", "parrot", "loan"], "nod", "", "Of course! Please take a number and fill in this form."],
		[["manager", "boss"], "call_manager", "", "One moment, I'll ring the manager."],
		[["guard", "police", "rob", "help"], "call_guard", "", "Oh dear. I'm calling security, just to be safe."],
		[["statue"], "point_at", "door", "The statue? It's by the front door. Please don't touch it."],
	],
	"customer": [
		[["film", "famous", "celebrity", "star", "camera"], "film", "peer", "No way, are you famous? I'm filming this!"],
		[["statue", "polish"], "point_at", "statue", "Ooh, are they finally moving that ugly statue?"],
		[["everybody", "everyone", "calm"], "nod", "", "Calm? I'm perfectly calm. What's going on?"],
	],
	"manager": [
		[["complaint", "problem"], "nod", "", "A complaint? Let's keep our voices down, shall we."],
		[["police", "rob"], "call_guard", "", "Security, to the lobby at once."],
	],
	"guard": [
		[["snack", "donut", "coffee"], "nod", "", "Snacks? Now you're speaking my language."],
		[["statue", "door"], "block", "door", "Nobody's moving anything on my shift."],
	],
}

## The line when nothing matches, per role.
const DEFAULT_LINES := {
	"concierge": "Welcome to the bank. Do you have an appointment?",
	"janitor": "Mind the floor. I just mopped it.",
	"teller": "Next in the queue, please.",
	"customer": "Sorry, I'm just waiting to be served.",
	"manager": "Yes, yes. Make it quick.",
	"guard": "Move along, nothing to see here.",
}
## When the NPC holds a "different stories" verdict.
const CONTRADICTION_LINES := {
	"concierge": "Your friend told me a very different story. No slip for you.",
	"janitor": "Your mate said something else. Which is it?",
	"teller": "That's not what the other person said. I'm a bit worried now.",
	"customer": "Wait, your friend said something totally different!",
}

func brain_name() -> String:
	return NAME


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


## Decide a request (TalkDirector.build_* output). Returns the JSON text. Pure.
static func decide(req: Dictionary) -> String:
	if req.get("kind", "") == "contradiction":
		return JSON.stringify({"verdict": judge(str(req.claim_a), str(req.claim_b))})
	if req.get("kind", "") == "order":
		return JSON.stringify(SpokenOrders.scripted_guess(str(req.get("text", ""))))  # an order at gunpoint
	var role: String = req.get("primary_role", "customer")
	var text: String = str(req.get("text", "")).to_lower()
	var allowed: Array = req.get("allowed", [])
	var action := ""
	var target := ""
	var line: String = DEFAULT_LINES.get(role, "Hm?")
	var suspicion := 0
	var matched := false
	if str(req.get("fixed", "")) != "" and str(req.fixed) in allowed:
		action = str(req.fixed)  # a reflex already happened: words that fit it
		line = SpokenOrders.reflex_line(action) if SpokenOrders.reflex_line(action) != "" else line
		target = ("peer" if NpcRoles.target_kind(action) in ["peer", "place"] else "")
	elif req.get("contradiction", false) and CONTRADICTION_LINES.has(role):
		action = "refuse" if "refuse" in allowed else "shake_head"
		target = "peer" if action == "refuse" else ""
		line = CONTRADICTION_LINES[role]
		suspicion = 1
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
				matched = true
				action = rule[1]
				target = rule[2]
				line = rule[3]
				break
	if not matched and action == "":
		match req.get("delivery", "neutral"):
			"hesitant":
				line = "Take your time. What do you need?"
			"forceful":
				line = "Easy. Tell me what's going on." if role == "guard" else "Okay, I'm listening. What do you need?"
	if action == "":
		action = "face" if "face" in allowed else NpcRoles.DEFAULT_ACTION
	if target == "peer":
		target = "player:%d" % int(req.get("peer", 0))
	var by := {}
	for id: String in req.get("bystanders", {}):
		var opts: Array = req.bystanders[id]
		by[id] = "face" if "face" in opts else (str(opts[0]) if opts.size() == 1 else NpcRoles.DEFAULT_ACTION)
	return JSON.stringify({"primary": {"action": action, "target": target, "line": line, "suspicion": suspicion}, "bystanders": by})


## The brain interface: answer through `done.call(raw_json, latency_ms, error)`.
func request(req: Dictionary, done: Callable) -> void:
	done.call_deferred(decide(req), 0, "")


func is_ready() -> bool:
	return true
