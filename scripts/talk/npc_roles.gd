class_name NpcRoles
extends RefCounted
## Who each talking NPC is (#383, spec docs/superpowers/specs/2026-12-01-local-ai-npc-talk-design.md §5.5, §7):
## a data table of roles. Each role has a goal (why it cares), a personality,
## the actions it may pick (the host only ever executes these), salience
## keywords (how relevant a group call-out is to it) and the room anchors its
## actions may target. A new role is a table entry, not new code.

const GuardScript := preload("res://scripts/gameplay/guard.gd")

## Every action Godot can execute, and what its target names:
## "" none, "anchor" a room anchor (NpcActions.ANCHORS), "peer" the speaker
## ("player:<id>"), "place" an anchor or the speaker, "npc" another talking NPC's id.
## The behaviour verbs (get_down … argue) run on the Civilian state machine
## (SpokenOrders.verb): they're the same ones a spoken order triggers.
const TARGET_KIND := {
	"continue_task": "", "face": "", "speak": "", "nod": "", "shake_head": "", "step_aside": "",
	"call_guard": "", "steady_statue": "", "call_manager": "", "check_ledger": "",
	"point_at": "anchor", "walk_to": "place", "block": "anchor", "wet_floor_sign": "anchor", "guide": "anchor",
	"allow": "peer", "refuse": "peer", "film": "peer",
	"fetch": "npc", "tell": "npc",
	"get_down": "", "hands_up": "", "wait_here": "", "flee": "", "panic": "", "run_to_guard": "",
	"call_police": "", "hide": "", "open_vault": "", "go_to": "place", "follow": "peer", "approach": "peer", "give": "peer", "argue": "peer",
}
## The behaviour verbs every civilian and staff role has.
const BEHAVIOURS: Array[String] = ["get_down", "hands_up", "wait_here", "flee", "panic", "run_to_guard", "call_police",
	"hide", "go_to", "follow", "approach", "give", "argue", "open_vault"]

## Words a model uses for "just talk" (#383 playtest 5: the teller kept picking
## "tell" with a player as target). normalise_action() maps them to "speak".
const TALK_ONLY: Array[String] = ["tell", "say", "speak", "answer", "reply", "greet", "talk", "respond", "chat", "ask"]

## In-character answers about what a role knows, when the model's own line had
## to be thrown away (a repeat) and the question was about the vault or the key.
const KNOWLEDGE_LINES := {
	"teller": ["Only I have the key, and it only works at the vault door.", "The key's on my lanyard. Nobody else has one.",
		"My key, the vault door, about twenty seconds. That's all it takes."],
	"manager": ["The safe? Only my key opens it, and it takes a while.", "I hold the only key to the safe."],
	"concierge": ["The teller has the vault key, not me.", "Ask the teller. The vault is her department."],
	"janitor": ["Ask the teller. She's got the only key.", "I just mop round the vault. The teller has the key."],
	"customer": ["How would I know? Ask the teller!", "I just came to deposit a cheque!"],
	"guard": ["Only the teller can open that vault."],
}

## The fallback for anything a role can't do or the model got wrong.
const DEFAULT_ACTION := "continue_task"

const ROLES := {
	"concierge": {
		"goal": "Nothing leaves this lobby without a signed slip. You guard the Founder's Statue on paper.",
		"knows": "The vault is behind the counter; only the teller has the key.",
		"personality": "Officious, loves forms and stamps, very impressed by titles.",
		"actions": ["continue_task", "face", "speak", "nod", "shake_head", "point_at", "walk_to", "guide", "fetch", "tell",
			"call_guard", "block", "step_aside", "allow", "refuse", "check_ledger",
			"get_down", "hands_up", "wait_here", "flee", "panic", "run_to_guard", "call_police", "hide", "go_to",
			"follow", "approach", "give", "argue"],
		"keywords": ["slip", "form", "paper", "permit", "restoration", "sign", "title", "official", "ledger",
			"appointment", "statue", "door", "leave", "delivery", "stamp"],
		"anchors": ["door", "desk", "statue", "hall", "counter"],
	},
	"janitor": {
		"goal": "Finish mopping the lobby floor. Nobody walks on it while it's wet.",
		"knows": "You mop the vault corridor; the teller keeps the vault key.",
		"personality": "Grumpy, takes everything literally, warms to anyone who helps with chores.",
		"actions": ["continue_task", "face", "speak", "nod", "shake_head", "point_at", "walk_to", "tell", "block",
			"step_aside", "allow", "refuse", "wet_floor_sign", "steady_statue",
			"get_down", "hands_up", "wait_here", "flee", "panic", "run_to_guard", "call_police", "hide", "go_to",
			"follow", "approach", "give", "argue"],
		"keywords": ["floor", "mop", "wet", "clean", "mess", "chore", "help", "bucket", "spill", "polish",
			"statue", "careful", "dust", "inspector"],
		"anchors": ["statue", "hall", "door", "closet"],
	},
	"teller": {
		"goal": "Keep the queue moving, help customers, and stay out of trouble.",
		"personality": "Friendly, a little anxious and very honest. Greets people warmly and asks how she can help; "
			+ "only asks for ID when someone wants money or an account. Points it out when stories don't add up.",
		"knows": "You hold the vault key: you can open the vault, but only with your key, standing at the vault door, "
			+ "and it takes about twenty seconds. Nobody else can open it.",
		"actions": ["continue_task", "face", "speak", "nod", "shake_head", "point_at", "tell", "call_guard",
			"call_manager", "allow", "refuse", "argue", "get_down", "hands_up", "follow", "open_vault"],
		"keywords": ["account", "money", "deposit", "queue", "withdraw", "bank", "vault", "manager", "cash",
			"honest", "story", "loan", "parrot"],
		"anchors": ["counter", "door", "hall"],
	},
	"customer": {
		"goal": "Get served at the counter, and hear all the gossip on the way.",
		"personality": "Nosy and chatty. Gets the wrong end of every stick.",
		"actions": ["continue_task", "face", "speak", "nod", "shake_head", "point_at", "walk_to", "tell", "film", "step_aside",
			"get_down", "hands_up", "wait_here", "flee", "panic", "run_to_guard", "call_police", "hide", "go_to",
			"follow", "approach", "give", "argue"],
		"keywords": ["gossip", "secret", "news", "queue", "heard", "story", "celebrity", "film", "famous",
			"statue", "everybody", "everyone"],
		"anchors": ["counter", "hall", "statue", "door"],
	},
	"manager": {
		"goal": "Protect the bank's spotless reputation.",
		"personality": "Pompous, hates fuss, can't resist a compliment.",
		"knows": "You hold the key to the safe: you can open it, only with your key, standing at the safe, and it takes a while.",
		"actions": ["continue_task", "face", "speak", "nod", "shake_head", "point_at", "walk_to", "tell", "call_guard",
			"allow", "refuse",
			"get_down", "hands_up", "wait_here", "flee", "panic", "run_to_guard", "call_police", "hide", "go_to",
			"follow", "approach", "give", "argue", "open_vault"],
		"keywords": ["manager", "complaint", "vip", "reputation", "permission", "boss", "vault", "compliment"],
		"anchors": ["counter", "door", "hall"],
	},
	"guard": {
		"goal": "Keep the bank safe and the shift boring.",
		"knows": "Only the teller can open the vault, with her key.",
		"personality": "Bored, by the book, easily distracted by talk of snacks.",
		"actions": ["continue_task", "face", "speak", "nod", "shake_head", "point_at", "walk_to", "block", "allow",
			"refuse", "call_guard"],
		"keywords": ["guard", "security", "safe", "danger", "snack", "rules", "alarm", "help", "police"],
		"anchors": ["door", "hall", "counter"],
	},
}


## The role entry for `id`; unknown roles talk like a customer.
static func get_role(id: String) -> Dictionary:
	return ROLES.get(id, ROLES.customer)


## Normalised role id: a known role, else "customer".
static func normalise(id: String) -> String:
	return id if ROLES.has(id) else "customer"


## The role of an NPC node: guards are "guard"; civilians and the teller say
## theirs in role_name ("Concierge" -> "concierge"); anything else a customer.
static func role_of(npc: Node) -> String:
	if npc is GuardScript:
		return "guard"
	var r = npc.get("role_name")
	return normalise(str(r).to_lower()) if r != null else "customer"


## A talk-only verb (TALK_ONLY) is "speak", unless it's a real "tell" with an
## NPC to tell (`target_ok`). Anything else is left as it is. Pure.
static func normalise_action(action: String, target_ok: bool) -> String:
	var a := action.strip_edges().to_lower()
	if a == "tell" and target_ok:
		return a
	return "speak" if a in TALK_ONLY else action


static func allows(role: String, action: String) -> bool:
	return action in get_role(role).actions


## What `action`'s target names ("", "anchor", "peer", "npc"); unknown actions "?".
static func target_kind(action: String) -> String:
	return TARGET_KIND.get(action, "?")


## How many of the role's keywords appear in `text` (salience for group calls). Pure.
static func relevance(role: String, text: String) -> int:
	var low := text.to_lower()
	var n := 0
	for k: String in get_role(role).keywords:
		if low.contains(k):
			n += 1
	return n


## One fixed line per role for the prompt's role cards (kept identical across
## requests so llama-server's prompt cache reuses them).
static func card(role: String) -> String:
	var r := get_role(role)
	var knows: String = r.get("knows", "")
	return "%s: goal: %s Personality: %s%s" % [role.to_upper(), r.goal, r.personality, (" Knows: " + knows) if knows != "" else ""]
