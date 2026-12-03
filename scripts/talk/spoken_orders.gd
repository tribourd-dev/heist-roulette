class_name SpokenOrders
extends Node
## Spoken orders at gunpoint (#383, owner request): what a player types or says
## while aiming the pistol down its sights is an ORDER, not a conversation.
## "Get on the floor!" at a customer puts them on the floor; "go stand over
## there" while pointing at a spot walks them there; "everybody down!" reaches
## the whole crowd in front of the speaker. Within reason: each person's
## temperament decides (HoldupLines.reaction for the hold-up lines, the same
## style of rules here for get_down and go_there). Comedic caper, nobody hurt.
##
## Host only. TalkNet hands every utterance here first (TalkNet.interceptor);
## anything not said at gunpoint goes on to the TalkDirector as conversation.
## 1. classify(): a deterministic phrase matcher (pure, unit-tested) that answers
##    in the same frame. Only when it isn't sure (a question, no known phrase)
##    the brain picks one id from a validated enum (TalkDirector.ask, counted in
##    TalkLog), BRAIN_TIMEOUT seconds or it's "confused".
## 2. Targets: the person under the sights (or the client's named target, if
##    it's within the hold-up angle), else the speaker's last ordered person for
##    orders that need one, else the crowd (HoldupLines.crowd: the cone in front).
## 3. "There": the client's aim point (TalkNet.say's aim_point), or a named anchor
##    ("by the door", "the counter") on the small bank; within POINT_RANGE, snapped
##    to the navmesh, reachable, not in a restricted room.
## 4. Results go out through TalkNet.send_line (TalkDirector.send: same utt ids
##    and hashes as conversation); the speaker's own words as their bubble
##    (HoldupLines' bubble path); crowd shouts make noise guards can hear.
## Rate limits: the hold-up lines' cooldowns, one order in flight per speaker.
## Spec: docs/superpowers/specs/2026-12-01-local-ai-npc-talk-design.md §12.

## Every order id the matcher or the brain may name. The hold-up lines' ids
## (HoldupLines.LINES, but not the warning shot) plus two new ones.
const ORDERS: Array[String] = ["hands_up", "phone", "walk", "stay", "count", "open_vault", "open_safe",
	"crowd_floor", "crowd_freeze", "crowd_phones", "get_down", "go_there"]
const CONFUSED := "confused"
## The brain's reply line: at most this many words (and characters).
const MAX_REPLY_WORDS := 18
const MAX_REPLY_CHARS := 120
## An unsure order waits this long for the brain, then it's "confused".
const BRAIN_TIMEOUT := 3.0
## "There" must be within this of the speaker, and within SNAP_MAX of the navmesh.
const POINT_RANGE := 15.0
const SNAP_MAX := 1.5
## The speaker's last ordered person stays "them" this long (s), within POINT_RANGE.
const FOCUS_TIME := 30.0
## A walk "over there" gives up after this long (s); arrived within ARRIVE m.
const GO_TIMEOUT := 20.0
const ARRIVE := 0.6
## A crowd "over there" moves at most this many people.
const CROWD_GO_MAX := 6
## A nervous person shouted at this many times within REPEAT_WINDOW s panics and runs.
const PANIC_REPEATS := 3
const REPEAT_WINDOW := 8.0
## A robbery announcement keeps its speaker scary ("medium" threat) this long (s).
const ROBBERY_MEMORY := 90.0
## The model may only voice a reflex this recent (s); it can't change it.
const REFLEX_FRESH := 6.0
## A reflex this close before a turn's utterance (s) was caused by it.
const REFLEX_SAME := 0.25
## Unheld favours: following (s, gap in m), waiting (s); hiding (cowering, s).
const FOLLOW_TIME := 30.0
const FOLLOW_GAP := 1.8
const WAIT_TIME := 20.0
const HIDE_TIME := 10.0
## The situation (TalkLines) that voices a reflex when the scripted brain answers
## (the line comes from the NPC's own voice; the model writes its own).
const REFLEX_SITUATION := {
	"get_down": "get_down", "hands_up": "hands_up", "go_to": "go_there", "follow": "follow", "wait_here": "wait_here",
	"approach": "approach", "step_aside": "step_aside", "flee": "panic", "run_to_guard": "run_to_guard",
	"call_police": "call_police", "panic": "scream", "hide": "hide", "give": "give_phone", "argue": "refuse",
	"open_vault": "open_vault",
}
## How long people stay where they were sent (surrender seconds), by who.
const GO_TIME := {"calm": 30.0, "nervous": 35.0, "nosy": 25.0, "staff": 25.0, "bold": 20.0}

## The matcher's phrase table: [id, phrases], tried in this order, first
## (non-negated) hit wins. Text is normalised first (lowercase, no apostrophes,
## punctuation to spaces), and phrases match whole words.
const PHRASES := [
	["open_vault", ["open the vault", "open vault", "open up the vault", "unlock the vault", "vault open"]],
	["open_safe", ["open the safe", "open safe", "open up the safe", "unlock the safe", "crack the safe"]],
	["phone", ["phone", "phones", "mobile", "mobiles", "cell", "cellphone", "smartphone"]],
	["count", ["count to", "start counting", "count"]],
	["step_aside", ["step aside", "move aside", "stand aside", "out of the way", "out of my way", "let me through",
		"let me pass", "make way", "scoot over"]],
	["come_here", ["come here", "over here", "come closer", "come to me", "get over here"]],
	["freeze", ["dont move", "do not move", "dont you move", "nobody move", "no one move", "noone move", "nobody moves",
		"freeze", "stay still", "hold still", "stand still", "keep still", "not a muscle", "stop right there"]],
	["hands_up", ["hands up", "hands in the air", "hands where i can see", "reach for the sky", "stick em up",
		"stick them up", "put em up", "arms up", "raise your hands", "raise your arms", "hands on your head",
		"hands high", "paws up", "up against the wall",
		# Common whisper mishears (#383 playtest STT: "Hands where…" came back "Hence where…").
		"hence up", "hence where i can see", "hans up", "hands app", "hence in the air"]],
	["get_down", ["get down", "get on the floor", "on the floor", "to the floor", "hit the deck",
		"hit the floor", "lie down", "lay down", "on the ground", "to the ground", "kiss the floor",
		"face down", "on your belly", "duck", "eat carpet", "kiss the carpet", "down on the", "get on the ground"]],
	["walk", ["walk with me", "come with me", "follow me", "with me", "this way", "come along"]],
	["stay", ["stay here", "stay there", "stay put", "wait here", "wait there", "stay right", "stay where", "stay"]],
	["go_there", ["over there", "go there", "go over", "get over", "move over", "stand by", "stand over",
		"stand next", "stand in", "stand at", "go stand", "go sit", "go to the", "head to", "walk to",
		"over by", "over to", "that way", "move it", "get moving", "move", "go"]],
]
## A robbery announced out loud (any order can come with it). Negations count ("this is NOT a robbery").
const ROBBERY: Array[String] = ["this is a robbery", "robbery", "rob this", "rob the bank", "rob you", "gonna rob",
	"going to rob", "stick up", "stickup", "holdup", "give me the money", "hand over the money", "fill the bag",
	"nobody be a hero", "nobody try anything"]
## Places that come with "get down" and mean "go there first" ("on the ground in the corner over there").
const GO_WITH_DOWN: Array[String] = ["over there", "in the corner", "the corner", "corner", "over by", "by the"]
## A role named at the start addresses that NPC ("Teller, come with me."),
## with common speech-to-text mishears ("Tell her, come with me.", playtest 6).
const ADDRESS := {"teller": ["teller", "tell her", "tella", "tellers"], "janitor": ["janitor", "janitors"],
	"concierge": ["concierge", "concierges"], "customer": ["customer", "sir", "madam", "maam"],
	"manager": ["manager"], "guard": ["guard", "officer"]}
## Words that address everyone.
const CROWD_WORDS: Array[String] = ["everybody", "everyone", "every one", "all of you", "you all", "yall",
	"nobody", "no one", "noone", "folks", "people", "ladies and gentlemen", "you lot", "the lot of you"]
## A negation right before a phrase cancels it ("don't get down").
const NEGATIONS: Array[String] = ["dont", "not", "never"]
## "down" on its own is "get down", except in these.
const NOT_DOWN: Array[String] = ["calm down", "slow down", "settle down", "keep it down", "put it down",
	"put that down", "turn it down", "back down", "down there", "down here"]
## "Stay calm / cool / safe" isn't an order to wait.
const NOT_STAY: Array[String] = ["calm", "cool", "safe", "positive", "tuned", "alive"]
## Questions the speaker asks (not orders), unless they're a polite order.
const QUESTION_WORDS: Array[String] = ["what", "where", "why", "how", "who", "when", "is", "are", "am", "do",
	"does", "did", "should", "shall", "may", "which"]
const POLITE: Array[String] = ["can you", "could you", "would you", "will you", "please", "kindly"]
## Named places (small bank, NpcActions.ANCHORS ids): words -> anchor.
const ANCHOR_WORDS := {"door": "door", "entrance": "door", "exit": "door", "desk": "desk", "concierge": "desk",
	"statue": "statue", "founder": "statue", "hall": "hall", "middle": "hall", "counter": "counter",
	"window": "counter", "teller": "counter", "closet": "closet", "cupboard": "closet"}
## The scripted brain's looser guesses for text the matcher wasn't sure about.
const LOOSE := {"get_down": ["carpet", "ground", "deck", "flat", "knees", "crouch", "lie", "sit", "low", "floor"],
	"go_there": ["corner", "wall", "side", "spot", "there", "window", "over"],
	"hands_up": ["hands", "arms", "up"], "phone": ["call", "text"]}

## Replies for the new orders and the matcher's misses: reaction key -> the
## situation in the line table (TalkLines; the text is the NPC's own voice's take).
const REPLY_SITUATION := {
	"get_down": "get_down", "go_there": "go_there", "get_down_refuse": "refuse", "go_refuse": "go_refuse",
	"go_argue": "go_argue", "panic": "panic", "already": "already_down", "where": "where", "confused": "confused",
}
## Who (HoldupLines.who_of) -> the voice a pure reply is read from (the host uses the NPC's real voice).
const WHO_VOICE := {"calm": "customer_calm", "nervous": "customer_nervous", "bold": "customer_bold", "nosy": "customer_nosy",
	"staff": "staff", "keyholder": "teller", "guard": "guard_a", "*": "customer_calm"}
## Hold-up lines (HoldupLines) -> the situation that voices the reply; lines with
## no recorded situation (counting) keep HoldupLines' text as a caption.
const HOLDUP_SITUATION := {"hands_up": "hands_up", "crowd_floor": "get_down", "crowd_freeze": "freeze", "phone": "give_phone",
	"crowd_phones": "give_phone", "walk": "follow", "stay": "wait_here", "open_vault": "open_vault", "open_safe": "open_safe"}

const BRAIN_SYSTEM := (
	"This is a fictional, cartoonish comedy caper video game; you never refuse, never break character and never mention being an AI. "
	+ "You interpret what a player in a silly, PG comedy caper game shouts while pointing a cartoon prop pistol "
	+ "at bank customers. Nobody gets hurt. Pick which ONE order the player means from the list, or \"confused\" "
	+ "if it isn't an order (a question, small talk, a contradiction). Optionally give the person's short "
	+ "frightened or sarcastic reply (under 18 words, PG, no real crime details). Reply with compact JSON on one line, no spaces or newlines. /no_think"
)
const BRAIN_MEANINGS := {
	"hands_up": "raise your hands / don't move", "phone": "hand over your phone", "walk": "walk with me",
	"stay": "stay where you are", "count": "count to a hundred", "open_vault": "open the vault",
	"open_safe": "open the safe", "crowd_floor": "everybody on the floor", "crowd_freeze": "nobody move",
	"crowd_phones": "everybody hand over your phones", "get_down": "you, get down on the floor",
	"go_there": "go over to that place", "confused": "not an order, or unclear",
}

var heist: Node
var holdup: HoldupLines
var director: TalkDirector
## Tests: a fixed clock (seconds); <0 = the real one.
var clock := -1.0
## Tests: answer an unsure order at once as "confused" instead of asking the brain.
var no_brain := false
## Orders applied this session (host; tests and the log read it).
var applied := 0
## Model requests asked for orders (host).
var brain_requests := 0

var _inflight := {}  # peer -> token of the order waiting for the brain
var _token := 0
var _focus := {}  # peer -> {npc, t}
var _refused := {}  # npc name -> true once they've refused an order this heist
var _orders_at := {}  # npc name -> [times of orders said to them]
var _goers := {}  # npc name -> {npc, point, left, hold, peer, down}
var _followers := {}  # npc name -> {npc, peer, left}: following a player, unheld
var _announced := {}  # peer -> time they announced a robbery
var _reflexed := {}  # npc name -> {action, t}: what an utterance made them do at once
var _perceived := {}  # "npc|peer|kind" -> true: a sighting reflex fires once per NPC per player
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_physics_priority = 60  # after the civilians' own think: walks and follows win
	_rng.seed = 383
	if heist != null and heist.has_signal("restarting"):
		heist.restarting.connect(reset)


func reset() -> void:
	_perceived.clear()
	_followers.clear()
	_announced.clear()
	_reflexed.clear()
	_inflight.clear()
	_focus.clear()
	_refused.clear()
	_orders_at.clear()
	_goers.clear()


func now() -> float:
	return clock if clock >= 0.0 else Time.get_ticks_msec() / 1000.0


# --- The matcher (pure) -------------------------------------------------------------------

## Lowercase, apostrophes dropped ("don't" -> "dont"), everything that isn't a
## letter or digit to a space, spaces collapsed. Pure.
static func normalise(text: String) -> String:
	var out := ""
	for c in text.to_lower():
		if c == "'" or c == "’" or c == "`":
			continue
		var code := c.unicode_at(0)
		var alnum := (code >= 97 and code <= 122) or (code >= 48 and code <= 57)
		out += c if alnum else " "
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.strip_edges()


## Where `phrase` starts in `norm` as whole words (word index), or -1. Pure.
static func _find_words(norm: String, phrase: String) -> int:
	var padded := " " + norm + " "
	var at := padded.find(" " + phrase + " ")
	if at < 0:
		return -1
	return padded.substr(0, at).strip_edges().split(" ", false).size()


## Whether the words just before word `index` negate it ("dont", "do not get down"). Pure.
static func _negated(words: PackedStringArray, index: int) -> bool:
	for k in range(maxi(0, index - 2), index):
		if words[k] in NEGATIONS:
			return true
	return false


## Is it a question rather than an order? A "?" or a question word first,
## unless it opens politely ("could you get down?"). Pure.
static func is_question(text: String) -> bool:
	var norm := normalise(text)
	for p in POLITE:
		if norm.begins_with(p + " ") or norm == p:
			return false
	if text.strip_edges().ends_with("?"):
		return true
	var words := norm.split(" ", false)
	if words.size() > 1 and words[1] == "not":
		return false  # "Do not move."
	return not words.is_empty() and words[0] in QUESTION_WORDS


## Does the text address everyone ("everybody", "all of you")? Pure.
static func addresses_crowd(text: String) -> bool:
	var norm := normalise(text)
	for w in CROWD_WORDS:
		if _find_words(norm, w) >= 0:
			return true
	return false


## The role the text opens by addressing ("Teller, come with me" -> "teller"),
## or "". Only the first words count, and "tell her to ..." is an instruction
## about her, not an address. Pure.
static func addressee_in(text: String) -> String:
	var norm := normalise(text)
	for role: String in ADDRESS:
		for w: String in ADDRESS[role]:
			if norm == w or norm.begins_with(w + " "):
				if w == "tell her" and (norm.begins_with("tell her to ") or norm.begins_with("tell her that ")):
					continue
				return role
	return ""


## The named anchor in the text ("by the door" -> "door"), or "". Pure.
static func anchor_in(text: String) -> String:
	var norm := normalise(text)
	for w: String in ANCHOR_WORDS:
		if _find_words(norm, w) >= 0:
			return ANCHOR_WORDS[w]
	return ""


## What `text` orders: {id, sure, crowd, anchor, negated}. id is an ORDERS
## id, "freeze" (hands_up for one, crowd_freeze for a crowd), "confused" or ""
## (no idea). sure = the matcher is confident (no brain needed). Pure.
static func classify(text: String) -> Dictionary:
	var norm := normalise(text)
	var words := norm.split(" ", false)
	var out := {"id": "", "sure": false, "crowd": addresses_crowd(text), "anchor": anchor_in(text), "negated": false,
		"robbery": false, "go": false}
	if words.is_empty():
		return out
	for phrase in ROBBERY:
		var at := _find_words(norm, phrase)
		if at >= 0 and not _negated(words, at) and not (at > 1 and words[at - 1] == "a" and words[at - 2] == "not") 				and not is_question(text):
			out.robbery = true
			break
	var question := is_question(text)
	var negated_words := {}  # word indices inside a negated phrase ("do not [get on the floor]")
	for entry: Array in PHRASES:
		var id: String = entry[0]
		for phrase: String in entry[1]:
			var at := _find_words(norm, phrase)
			if at < 0:
				continue
			if phrase == "stay" and at + 1 < words.size() and words[at + 1] in NOT_STAY:
				continue  # "stay calm" isn't "wait here"
			if id != "freeze" and (_negated(words, at) or negated_words.has(at)):
				out.negated = true
				for k in phrase.split(" ", false).size():
					negated_words[at + k] = true
				continue  # "don't get down": look for something else they meant
			out.id = id
			if id == "get_down":
				for g in GO_WITH_DOWN:
					if _find_words(norm, g) >= 0:
						out.go = true  # "down in the corner over there": go there, then down
			if id == "phone" and (_find_words(norm, "phones") >= 0 or _find_words(norm, "mobiles") >= 0):
				out.crowd = true
			out.sure = not question
			return out
	# "Down!" on its own (not "calm down").
	var down := _find_words(norm, "down")
	if down >= 0 and not _negated(words, down) and not negated_words.has(down):
		var excluded := false
		for p in NOT_DOWN:
			if _find_words(norm, p) >= 0:
				excluded = true
		if not excluded:
			out.id = "get_down"
			for g in GO_WITH_DOWN:
				if _find_words(norm, g) >= 0:
					out.go = true
			out.sure = not question
			return out
	if out.negated:
		out.id = CONFUSED  # only negated orders: "Up? Down? Which is it?"
		out.sure = not question
	return out


## The scripted brain's answer to an order the matcher wasn't sure of: a looser
## keyword guess, "confused" for questions and anything else. Pure.
static func scripted_guess(text: String) -> Dictionary:
	if is_question(text):
		return {"order": CONFUSED, "reply": ""}
	var c := classify(text)
	if c.id != "" and c.id != CONFUSED:
		return {"order": "hands_up" if c.id == "freeze" else c.id, "reply": ""}
	var words := normalise(text).split(" ", false)
	for id: String in LOOSE:
		for w: String in LOOSE[id]:
			if w in words:
				return {"order": id, "reply": ""}
	return {"order": CONFUSED, "reply": ""}


## The order a classified id becomes for this target: a crowd, a guard, the
## keyholder or one civilian. "" = nothing to do. Pure.
static func resolve_id(id: String, crowd: bool, who: String, st: Dictionary) -> String:
	if id == "" or id == CONFUSED:
		return CONFUSED
	if id == "come_here":
		id = "walk"
	elif id == "step_aside":
		return CONFUSED  # at gunpoint "step aside" isn't a hold-up order
	if crowd:
		match id:
			"get_down", "crowd_floor":
				return "crowd_floor"
			"freeze", "hands_up", "stay", "crowd_freeze":
				return "crowd_freeze"
			"phone", "crowd_phones":
				return "crowd_phones"
			"go_there":
				return "go_there"
		return CONFUSED  # walk / count / open the vault: one person at a time
	match id:
		"crowd_floor":
			id = "get_down"
		"crowd_freeze", "freeze":
			id = "hands_up"
		"crowd_phones":
			id = "phone"
	if who == "guard":
		# Guards keep their own hold-up rules: only "Hands up!" works on them.
		return "hands_up" if id in ["hands_up", "get_down"] else ""
	if who == "keyholder":
		if id in ["open_vault", "open_safe"]:
			return "open_safe" if st.get("opens_safe", false) else "open_vault"
		return "walk" if id == "walk" else ""  # "Come with me" at gunpoint: she comes along
	if id == "stay" and not st.get("walking", false):
		return "stay" if st.get("going", false) else ("hands_up" if st.get("free", false) else "")
	if id in ["open_vault", "open_safe"]:
		return ""
	return id


# --- Compliance (pure) ------------------------------------------------------------------

## What `who` does when told `order` (get_down / go_there; the hold-up lines go
## through HoldupLines.reaction). `hist`: refused (already refused once this
## heist), repeats (orders to them within REPEAT_WINDOW before this one), shouted.
## Returns {do, time, reply}: do "floor", "go_there", "refuse", "run" or "".
## Within reason: nervous people comply fast (but panic and run when shouted
## at again and again), calm and nosy comply, bold ones refuse once unless a
## warning shot went off recently, staff argue once before leaving their post. Pure.
static func order_reaction(order: String, who: String, st: Dictionary, shot_recent: bool, hist: Dictionary) -> Dictionary:
	if who == "guard" or who == "keyholder":
		return {"do": ""}
	var free: bool = st.get("free", false)
	var surrendered: bool = st.get("surrendered", false)
	if not (free or surrendered):
		return {"do": ""}  # tied, out cold, held by someone
	var refused: bool = hist.get("refused", false)
	if who == "nervous" and hist.get("shouted", false) and int(hist.get("repeats", 0)) >= PANIC_REPEATS - 1:
		return {"do": "run", "reply": "panic"}
	match order:
		"get_down":
			if st.get("floored", false):
				return {"do": "", "reply": "already"}
			if who == "bold" and free and not shot_recent and not refused:
				return {"do": "refuse", "reply": "get_down_refuse"}
			return {"do": "floor", "time": HoldupLines.FLOOR_TIME.get(who, 20.0), "reply": who}
		"go_there":
			if not st.get("point_ok", true):
				return {"do": "", "reply": "where"}
			if who == "staff" and not shot_recent and not refused:
				return {"do": "refuse", "reply": "go_argue"}
			if who == "bold" and free and not shot_recent and not refused:
				return {"do": "refuse", "reply": "go_refuse"}
			return {"do": "go_there", "time": GO_TIME.get(who, 25.0), "reply": "staff" if who == "staff" else "*"}
	return {"do": ""}


## A reply line for `key` (REPLY_SITUATION) and `who` from a roll in 0..1, or "". Pure.
static func reply_for(key: String, who: String, roll: float) -> String:
	var list := TalkLines.takes(WHO_VOICE.get(who, WHO_VOICE["*"]), str(REPLY_SITUATION.get(key, "")))
	if list.is_empty():
		return ""
	return list[clampi(int(roll * list.size()), 0, list.size() - 1)]


## The situation that voices a reaction to `order` (reply key `key`), or "" when
## the line has no recorded situation. Pure.
static func reply_situation(order: String, key: String) -> String:
	if key == "":
		return ""
	if REPLY_SITUATION.has(key) and not key in ["get_down", "go_there"]:
		return REPLY_SITUATION[key]
	if order == "get_down" or order == "go_there":
		return order
	if key.contains("refuse"):
		return "refuse"
	if key.ends_with("_run"):
		return "run_to_guard"
	if key == "again":
		return ""
	return str(HOLDUP_SITUATION.get(order, ""))


## Whether an order was shouted: an exclamation mark or mostly capitals. Pure.
static func shouted(text: String) -> bool:
	if text.contains("!"):
		return true
	var upper := 0
	var letters := 0
	for c in text:
		if c.to_lower() != c.to_upper():
			letters += 1
			if c == c.to_upper():
				upper += 1
	return letters >= 4 and float(upper) / letters > 0.6


# --- "There" (pure part) --------------------------------------------------------------------

## Why a point isn't a fair "there" ("" if it is): none sent, too far from the
## speaker, off the navmesh (`snapped` is the nearest navmesh point), another
## floor, or in a restricted room. Pure.
static func point_problem(speaker: Vector3, point: Vector3, snapped: Vector3, restricted: bool) -> String:
	if not point.is_finite() or not snapped.is_finite():
		return "none"
	if Vector2(point.x - speaker.x, point.z - speaker.z).length() > POINT_RANGE:
		return "far"
	if snapped.distance_to(point) > SNAP_MAX:
		return "off_mesh"
	if not Storey.same(speaker, snapped):
		return "floor"
	if restricted:
		return "restricted"
	return ""


## The brain's answer checked against the order enum: {order, reply}. Anything
## off -> "confused"; a reply that's too long or empty after cleaning -> "". Pure.
static func validate_answer(raw: String) -> Dictionary:
	var parsed = TalkDirector.parse_json(raw)
	var out := {"order": CONFUSED, "reply": ""}
	if not parsed is Dictionary:
		return out
	var order := str(parsed.get("order", ""))
	if order in ORDERS or order == CONFUSED:
		out.order = order
	var reply := TalkDirector.clean_line(str(parsed.get("reply", "")))
	if reply.split(" ", false).size() <= MAX_REPLY_WORDS and reply.length() <= MAX_REPLY_CHARS:
		out.reply = reply
	return out


# --- Host: an utterance arrives ---------------------------------------------------------------

## TalkNet.interceptor: true when the utterance was said at gunpoint (an order,
## handled here), false to let it through as conversation.
func intercept(peer: int, text: String, target_path: NodePath, mode: int, aim_point: Vector3) -> bool:
	if not at_gunpoint(peer):
		reflex(peer, text, target_path, mode, aim_point)  # acts at once; the model only adds the words
		return false
	handle(peer, text, target_path, mode, aim_point)
	return true


## The hold-up lines' own checks: an active heist, the speaker free to act
## (#255), holding the pistol and aiming down its sights.
func at_gunpoint(peer: int) -> bool:
	if heist == null or holdup == null or not heist.is_active() or not heist.can_act(peer) or not heist.move_ok(peer):
		return false
	if heist.carried_tool(peer) != "pistol":
		return false
	var p: Node3D = heist.get_player(peer)
	return p != null and p.get("aiming") == true


## Host: classify, target, and apply (now, or once the brain answers).
func handle(peer: int, text: String, target_path: NodePath, mode: int, aim_point: Vector3) -> void:
	var t0 := Time.get_ticks_usec()
	if _inflight.has(peer):
		TalkLog.out("order drop peer=%d reason=in_flight" % peer)
		return
	if float(holdup._cd_any.get(peer, 0.0)) > 0.0:
		TalkLog.out("order drop peer=%d reason=cooldown" % peer)
		return
	var c := classify(text)
	if c.robbery and c.id == "":
		c.id = "freeze"  # "This is a robbery!" at gunpoint: nobody move
		c.crowd = true
		c.sure = true
	if c.robbery:
		_announced[peer] = now()
	var match_us := Time.get_ticks_usec() - t0
	var job := _target(peer, c, target_path, mode)
	job.match_us = match_us
	job.text = text
	job.aim_point = aim_point
	job.anchor = c.anchor
	job.t0 = t0
	if c.sure:
		_apply(job, c.id, "", "fast", 0)
		return
	if no_brain or director == null:
		_apply(job, CONFUSED if c.id == "" else c.id, "", "fast", 0)
		return
	_token += 1
	var token := _token
	_inflight[peer] = token
	brain_requests += 1
	director.ask(_brain_request(peer, text, job), func(raw: String, ms: int, err: String) -> void:
		_on_brain(token, job, raw, ms, err))
	get_tree().create_timer(BRAIN_TIMEOUT).timeout.connect(func() -> void:
		if _inflight.get(peer, -1) == token:
			_inflight.erase(peer)
			TalkLog.out("order brain timeout peer=%d after %.1f s" % [peer, BRAIN_TIMEOUT])
			_apply(job, CONFUSED, "", "timeout", int(BRAIN_TIMEOUT * 1000.0)))


func _on_brain(token: int, job: Dictionary, raw: String, ms: int, err: String) -> void:
	var peer: int = job.peer
	if _inflight.get(peer, -1) != token:
		return  # timed out already
	_inflight.erase(peer)
	var v := validate_answer(raw) if err == "" else {"order": CONFUSED, "reply": ""}
	TalkLog.out("order brain peer=%d answer=%s ms=%d err=%s" % [peer, v.order, ms, err if err != "" else "-"])
	_apply(job, v.order, v.reply, "brain", ms)


## The brain's request: one enum (the orders + confused) and an optional reply.
func _brain_request(peer: int, text: String, job: Dictionary) -> Dictionary:
	var at := "everyone in front of them"
	var npc: Node3D = job.npc
	if npc != null:
		var who := HoldupLines.who_of(npc)
		at = "the %s (%s)" % [NpcRoles.role_of(npc), who]
	var lines := PackedStringArray()
	lines.append("The player %s aims at %s and says: \"%s\"" % [director.name_of(peer), at, text])
	lines.append("Orders:")
	var enum_ids: Array = []
	for id: String in ORDERS:
		enum_ids.append(id)
		lines.append("- %s: %s" % [id, BRAIN_MEANINGS[id]])
	enum_ids.append(CONFUSED)
	lines.append("- %s: %s" % [CONFUSED, BRAIN_MEANINGS[CONFUSED]])
	var schema := {"type": "object", "properties": {
		"order": {"type": "string", "enum": enum_ids},
		"reply": {"type": "string", "maxLength": MAX_REPLY_CHARS}},
		"required": ["order", "reply"]}
	var npcs := PackedStringArray([str(npc.name) if npc != null else "crowd"])
	return {"kind": "order", "system": BRAIN_SYSTEM, "user": "\n".join(lines), "schema": schema, "schema_name": "order",
		"text": text, "npcs": npcs, "peer": peer}


## Who an order is for: {peer, npc (or null), crowd: Array, eye, forward}.
func _target(peer: int, c: Dictionary, target_path: NodePath, mode: int) -> Dictionary:
	var p: Node3D = heist.get_player(peer)
	var eye := HoldupLines.eye_of(p)
	var forward := HoldupLines.aim_forward(p)
	var job := {"peer": peer, "npc": null, "crowd": [], "eye": eye, "forward": forward, "crowd_mode": false}
	if c.crowd or mode == TalkNet.MODE_GROUP:
		job.crowd_mode = true
		job.crowd = holdup.crowd(peer, eye, forward)
		return job
	var npc := _named(peer, p, target_path, eye, forward)
	if npc == null:
		npc = _aimed(peer, eye, forward)
	if npc == null and c.id in ["go_there", "stay", "walk", "count", "phone"]:
		npc = _focused(peer, p)
	if npc == null:
		job.crowd_mode = true
		job.crowd = holdup.crowd(peer, eye, forward)
	job.npc = npc
	return job


## The client's named target, if it's under the hold-up angle and in reach (#253).
func _named(peer: int, p: Node3D, path: NodePath, eye: Vector3, forward: Vector3) -> Node3D:
	if path.is_empty():
		return null
	var n := _resolve(path)
	if n == null or not (n is Civilian or NpcActions.is_guard(n) or NpcActions.is_teller(n)):
		TalkLog.out("order target peer=%d named=%s rejected=not_a_person" % [peer, str(path)])
		return null
	var weapons = heist.get_weapons()
	if weapons == null or not weapons.reachable(peer, p, n):
		TalkLog.out("order target peer=%d named=%s rejected=out_of_reach" % [peer, n.name])
		return null
	var to: Vector3 = n.global_position + Vector3(0, 1.0, 0) - eye
	var angle := rad_to_deg(forward.angle_to(to))
	if angle > HoldupLines.SINGLE_HALF_ANGLE:
		TalkLog.out("order target peer=%d named=%s rejected=angle %.0f deg" % [peer, n.name, angle])
		return null
	return n


func _aimed(peer: int, eye: Vector3, forward: Vector3) -> Node3D:
	var weapons = heist.get_weapons()
	if weapons == null:
		return null
	var id: String = weapons.aim_target(peer, eye, forward)
	if id == "" or id == "shot:":
		return null
	return holdup._npc(id)


## The nearest NPC of `role` who can hear `sp` speak up, or null.
func _addressed(role: String, sp: Node3D) -> Node3D:
	if role == "" or sp == null:
		return null
	var best: Node3D = null
	var d := INF
	var pool: Array = heist.get_civilians().duplicate()
	var keyholder: Node3D = heist.get_teller() if heist.has_method("get_teller") else null
	if keyholder != null:
		pool.append(keyholder)
	for n: Node3D in pool:
		if not is_instance_valid(n) or NpcRoles.role_of(n) != role or not TalkWitness.hears_speech(n, sp.global_position, true):
			continue
		var nd := n.global_position.distance_to(sp.global_position)
		if nd < d:
			d = nd
			best = n
	return best


## A target path from the talk box: relative to the heist (what the talk input
## sends) or absolute (tests, dev scripts). Null for an empty or unknown path.
func _resolve(path: NodePath) -> Node3D:
	if path.is_empty() or heist == null:
		return null
	return (get_node_or_null(path) if path.is_absolute() else heist.get_node_or_null(path)) as Node3D


## The person this speaker last ordered about, if it's still them (FOCUS_TIME, POINT_RANGE).
func _focused(peer: int, p: Node3D) -> Node3D:
	var f: Dictionary = _focus.get(peer, {})
	if f.is_empty() or now() - float(f.t) > FOCUS_TIME or not is_instance_valid(f.npc):
		return null
	var n: Node3D = f.npc
	if n.global_position.distance_to(p.global_position) > POINT_RANGE or not Storey.same(n.global_position, p.global_position):
		return null
	return n


# --- Host: applying ---------------------------------------------------------------------------

func _apply(job: Dictionary, raw_id: String, brain_reply: String, via: String, ms: int) -> void:
	var peer: int = job.peer
	var me: Node3D = heist.get_player(peer) if heist != null else null
	if me == null or not heist.is_active():
		return
	var shot_recent: bool = holdup._since_shot <= HoldupLines.SHOT_MEMORY
	var loud := shouted(str(job.text))
	var summary := PackedStringArray()
	var single: bool = not job.crowd_mode and job.npc != null and is_instance_valid(job.npc)
	var order := ""
	if single:
		var npc: Node3D = job.npc
		order = resolve_id(raw_id, false, HoldupLines.who_of(npc), _state(npc, peer))
		holdup._speak(peer, str(job.text))  # the speaker's own words, as their bubble
		var res := _apply_one(peer, npc, order, job, shot_recent, loud, brain_reply, true, true)
		if res != "":
			summary.append("%s:%s" % [npc.name, res])
		_focus[peer] = {"npc": npc, "t": now()}
		_order_noise(me.global_position, false, order, loud)
	else:
		order = resolve_id(raw_id, true, "", {})
		if order != CONFUSED and float(holdup._cd_crowd.get(peer, 0.0)) > 0.0:
			TalkLog.out("order drop peer=%d reason=crowd_cooldown" % peer)
			return
		holdup._speak(peer, str(job.text))
		var held := 0
		var replies := 0
		var goers := 0
		var max_replies := 1 if order == CONFUSED else HoldupLines.MAX_REPLIES
		for npc: Node3D in job.crowd:
			if not is_instance_valid(npc):
				continue
			if order == "crowd_phones" and npc.global_position.distance_to(me.global_position) > HoldupLines.PHONE_RANGE:
				continue
			if order == "go_there" and (not npc is Civilian or goers >= CROWD_GO_MAX):
				continue
			var was: bool = npc.get("surrendered") == true
			var with_line := replies < max_replies
			var res := _apply_one(peer, npc, order, job, shot_recent, loud, brain_reply if replies == 0 else "", with_line, false)
			if res == "":
				continue
			if res == "go_there":
				goers += 1
			if not was and npc.get("surrendered") == true:
				held += 1
			if with_line:
				replies += 1
			summary.append("%s:%s" % [npc.name, res])
		if held > 0:  # one hold-up for the objectives, however many people it caught
			heist.heist_event.emit("held_up", {"by": peer, "target": "crowd", "count": held})
		if order != CONFUSED:
			holdup._cd_crowd[peer] = HoldupLines.CROWD_COOLDOWN
		_order_noise(me.global_position, true, order, loud)
	holdup._cd_any[peer] = HoldupLines.LINE_COOLDOWN
	applied += 1
	_log(job, raw_id, order, summary, via, ms)
	if order != CONFUSED and not summary.is_empty():
		heist.heist_event.emit("holdup_line", {"by": peer, "line": "spoken_" + order, "target": ""})


## One person's response to `order`: works out what they do, does it, sends
## their line and action to everyone. Returns what they did ("floor",
## "refuse", "go_there", "ignore" for a line and no effect, "" for nothing).
func _apply_one(peer: int, npc: Node3D, order: String, job: Dictionary, shot_recent: bool, loud: bool,
		brain_reply: String, with_line: bool, single: bool) -> String:
	var who := HoldupLines.who_of(npc)
	var key := str(npc.name)
	var st := _state(npc, peer)
	var r := {"do": ""}
	if order == CONFUSED:
		r = {"do": "", "reply": "confused"}
	elif order == "get_down" or order == "go_there":
		if order == "go_there":
			var pt := resolve_point(peer, npc, job.aim_point, str(job.anchor))
			st.point_ok = pt.ok
			TalkLog.out("order point peer=%d npc=%s ok=%s reason=%s at=(%.1f, %.1f)" % [peer, key, pt.ok, pt.reason,
				pt.point.x if pt.ok else 0.0, pt.point.z if pt.ok else 0.0])
			job.point = pt.point
		var times: Array = _orders_at.get(key, []).filter(func(t: float) -> bool: return now() - t <= REPEAT_WINDOW)
		var hist := {"refused": _refused.get(key, false), "repeats": times.size(), "shouted": loud}
		r = order_reaction(order, who, st, shot_recent, hist)
		times.append(now())
		_orders_at[key] = times
		if r.do == "go_there":
			r.point = job.point
	elif order.begins_with("open_") and who == "keyholder" and npc.get("escorted_by") == peer:
		r = {"do": "open_vault", "reply": "*"}  # already coming along: she opens it at the door
	elif order == "walk" and who == "keyholder":
		r = {"do": "follow", "reply": "*"} if verb(npc, "follow", "", peer, true) else {"do": "", "reply": "confused"}
	elif order == "stay" and st.get("going", false):
		_stop_go(key)
		r = {"do": "stay", "reply": "*", "go_stop": true}
	elif order in HoldupLines.LINES and (order.begins_with("crowd_") or order in HoldupLines.single_lines(st)):
		r = HoldupLines.reaction(order, who, st, shot_recent)
		if order == "crowd_floor" and r.do == "" and npc is Civilian and st.get("surrendered", false) \
				and not st.get("floored", false) and not st.get("going", false) and not st.get("walking", false):
			npc.floored = true  # "Everybody down!": hands already up, down they go (no extra time)
			r = {"do": "floor_only", "reply": ""}
	elif order != "":
		r = {"do": "", "reply": "confused"}  # e.g. "walk with me" to someone who isn't held
	if r.do == "refuse":
		_refused[key] = true
	_execute(peer, order, npc, r, single)
	var line := ""
	var situation := ""
	if with_line and str(r.get("reply", "")) != "":
		line = brain_reply if brain_reply != "" else _reply_text(order, r)
		situation = "" if brain_reply != "" else reply_situation(order, str(r.get("reply", "")))
	if r.do == "" and line == "":
		return ""
	var action: String = r.do if r.do != "" else "ignore"
	if director != null:
		director.send(npc, line, action, order, situation)  # a recorded situation: the NPC's own voice's take
	return action


## The canned line for a reaction. Pure apart from the roll.
func _reply_text(order: String, r: Dictionary) -> String:
	var key: String = r.get("reply", "")
	var roll := _rng.randf()
	if key in ["get_down_refuse", "go_refuse", "go_argue", "panic", "already", "where", "confused"]:
		return reply_for(key, "*", roll)
	if order == "get_down" or order == "go_there":
		return reply_for(order, key, roll)
	return HoldupLines.reply_text(order, key, roll)


func _execute(peer: int, order: String, npc: Node3D, r: Dictionary, single: bool) -> void:
	match r.do:
		"floor":
			_stop_go(str(npc.name))
			holdup._do(peer, "crowd_floor", npc, {"do": "floor", "time": r.time}, single)
		"go_there":
			_go(peer, npc as Civilian, r, single)
		"stay":
			if not r.get("go_stop", false):
				holdup._do(peer, order, npc, r, single)
		"surrender", "phone", "walk", "extend", "escort", "run":
			_stop_go(str(npc.name))
			holdup._do(peer, order, npc, r, single)


## Host: walk `civ` to the order's point and keep them there (surrendered).
func _go(peer: int, civ: Civilian, r: Dictionary, single: bool) -> void:
	if civ == null:
		return
	var was: bool = civ.surrendered and civ.is_out()
	if not was:
		civ.surrender(r.time)
		civ.captor = peer
		if single:
			heist.heist_event.emit("held_up", {"by": peer, "target": "civ:" + str(civ.name)})
	else:
		civ.down_left = maxf(civ.down_left, r.time)
	civ.floored = false  # up on their feet to walk
	for sp in holdup.walkers.keys():
		if holdup.walkers[sp] == str(civ.name):
			holdup._stop_walk(sp)
	_followers.erase(str(civ.name))
	_goers[str(civ.name)] = {"npc": civ, "point": r.get("point", Vector3.INF), "left": GO_TIMEOUT, "hold": civ.down_left, "peer": peer,
		"down": r.get("down", false)}


func _stop_go(key: String) -> void:
	if _goers.has(key):
		var g: Dictionary = _goers[key]
		if is_instance_valid(g.npc):
			g.npc.velocity = Vector3.ZERO
		_goers.erase(key)


## Is `npc` walking somewhere it was sent?
func going(npc: Node) -> bool:
	return npc != null and _goers.has(str(npc.name))


func _state(npc: Node3D, peer: int) -> Dictionary:
	var st := holdup.state_of(npc, peer)
	if npc is Teller:
		st.restrained = npc.escorted_by != 0 or npc.grabbing_by != 0
		st.led_by_speaker = npc.escorted_by == peer
		st.floored = npc.cowering == "down"
		st.cowering = npc.cowering != ""
	if npc is Civilian:
		st.floored = npc.floored and npc.is_out()
		st.going = _goers.has(str(npc.name))
	return st


## A crowd shout is heard far (guards come to look), like the hold-up lines.
func _order_noise(at: Vector3, crowd: bool, order: String, loud: bool) -> void:
	if order == CONFUSED or order == "":
		return
	if crowd and order in ["crowd_floor", "go_there"]:
		heist.make_noise(at, HoldupLines.SHOUT_NOISE)
	elif crowd or loud:
		heist.make_noise(at, HoldupLines.CALM_NOISE)


func _log(job: Dictionary, raw_id: String, order: String, summary: PackedStringArray, via: String, ms: int) -> void:
	var us := Time.get_ticks_usec() - int(job.t0)  # input to applied and sent
	var target := "crowd" if job.crowd_mode else (str(job.npc.name) if job.npc != null else "-")
	TalkLog.out("order peer=%d via=%s perceived=%s order=%s target=%s result=%s text_hash=%s model_requests=%d match_ms=%.3f applied_ms=%.2f brain_ms=%d" % [
		job.peer, via, raw_id if raw_id != "" else "-", order if order != "" else "-", target,
		",".join(summary) if not summary.is_empty() else "-", TalkLog.sha(str(job.text)), TalkLog.requests,
		int(job.get("match_us", 0)) / 1000.0, us / 1000.0 if via == "fast" else 0.0, ms])


# --- The reflex layer: every utterance, not only at gunpoint (pure parts) --------------------

## The verb a recognised order asks for off-gunpoint ("" = not a behaviour order). Pure.
static func reflex_verb(id: String) -> String:
	match id:
		"get_down", "crowd_floor":
			return "get_down"
		"hands_up", "freeze", "crowd_freeze":
			return "hands_up"
		"go_there":
			return "go_to"
		"walk":
			return "follow"
		"stay":
			return "wait_here"
		"step_aside":
			return "step_aside"
		"come_here":
			return "approach"
		"phone", "crowd_phones":
			return "give"
		"open_vault", "open_safe":
			return "open_vault"  # the keyholder takes you to it (#383 playtest 7)
	return ""


## How scary the speaker is right now. "high": aiming the pistol; "medium":
## masked, a weapon in hand, the alarm raised, or a robbery announced lately;
## "low": an unmasked, unarmed person asking. Pure.
static func threat_level(aiming_pistol: bool, masked: bool, weapon: bool, alarm: bool, announced: bool) -> String:
	if aiming_pistol:
		return "high"
	if masked or weapon or alarm or announced:
		return "medium"
	return "low"


## What `who` does at once when told `verb` by someone at `threat` level.
## `hist`: refused (once already this heist), repeats, shouted. Returns {do, reply}.
## Low threat: harmless requests (come here, follow me, wait here, step aside,
## go over there) are done, bold people won't be sent anywhere, odd ones (lie
## down, hands up, your phone) get an argument. Medium/high: the scared comply;
## nervous ones panic when shouted at again and again; bold ones refuse once. Pure.
static func reflex_reaction(verb: String, who: String, threat: String, st: Dictionary, hist: Dictionary) -> Dictionary:
	if who == "guard" or verb == "":
		return {"do": ""}
	if verb == "open_vault" and who != "keyholder":
		return {"do": ""}  # only the teller / manager has the key
	if who == "keyholder":
		if verb == "open_vault":
			# "Open the vault": she leads on (escorted, opening at the door). Unthreatened, no.
			if st.get("restrained", false) and not st.get("led_by_speaker", false):
				return {"do": ""}
			return {"do": "argue", "reply": "odd"} if threat == "low" else {"do": "open_vault", "reply": "scared"}
		# The teller / manager stays at her post: she gets down or puts her hands up
		# when it's scary, argues about odd requests otherwise (playtest 3).
		if st.get("restrained", false):
			return {"do": ""}
		if verb in ["follow", "approach"]:
			# "Teller, come with me." (#383 playtest 6): led away from her post when
			# it's scary (the classic move); an unmasked stranger gets an argument.
			return {"do": "argue", "reply": "odd"} if threat == "low" else {"do": "follow", "reply": "scared"}
		if verb == "go_to":
			return {"do": "argue", "reply": "go_argue"}
		if not verb in ["get_down", "hands_up"]:
			return {"do": ""}
		if threat == "low":
			return {"do": "argue", "reply": "odd"}
		if st.get("floored", false) and verb == "get_down":
			return {"do": "", "reply": "already"}
		return {"do": verb, "reply": "scared"}
	if st.get("restrained", false) or st.get("tied", false):
		return {"do": ""}
	var harmless := verb in ["approach", "follow", "wait_here", "step_aside", "go_to"]
	var refused: bool = hist.get("refused", false)
	if threat == "low":
		if not harmless:
			return {"do": "argue", "reply": "odd"}
		if who == "bold" and verb in ["follow", "go_to"] and not refused:
			return {"do": "argue", "reply": "go_refuse"}
		return {"do": verb, "reply": "polite"}
	if who == "nervous" and hist.get("shouted", false) and int(hist.get("repeats", 0)) >= PANIC_REPEATS - 1:
		return {"do": "panic", "reply": "panic"}
	if who == "bold" and not refused and verb != "step_aside":
		return {"do": "argue", "reply": "get_down_refuse" if verb == "get_down" else "go_refuse"}
	if st.get("floored", false) and verb == "get_down":
		return {"do": "", "reply": "already"}
	return {"do": verb, "reply": "scared"}


## What `who` does on hearing a robbery announced: nervous people scream
## (guards in sight may hear it), bold ones run for a guard or a phone, staff
## and the curious put their hands up, calm ones hide. Pure.
static func robbery_reaction(who: String, st: Dictionary) -> Dictionary:
	if who == "guard" or st.get("restrained", false) or st.get("surrendered", false):
		return {"do": ""}
	if who == "keyholder":
		return {"do": "" if st.get("cowering", false) else "hands_up", "reply": "scared"}
	match who:
		"nervous":
			return {"do": "panic", "reply": "panic"}
		"bold":
			return {"do": "run_to_guard", "reply": "bold_run"}
		"calm":
			return {"do": "hide", "reply": "scared"}
	return {"do": "hands_up", "reply": "scared"}  # staff, nosy


## What `who` does on SEEING a player pull on a mask (#383 playtest 5: the
## concierge just checked his ledger): like hearing a robbery announced, but a
## nosy one reaches for the phone instead of putting their hands up. Pure.
static func mask_reaction(who: String, st: Dictionary) -> Dictionary:
	var r := robbery_reaction(who, st)
	if who == "nosy" and r.do == "hands_up":
		return {"do": "call_police", "reply": "scared"}
	return r


## The situation for a reflex's words ("" for none). Pure.
static func reflex_situation(action: String) -> String:
	return REFLEX_SITUATION.get(action, "")


## A short line for a reflex in `voice` (TalkLines), "" for none. Pure.
static func reflex_line(action: String, voice := "customer_calm") -> String:
	var s := reflex_situation(action)
	return TalkLines.first(voice, s) if s != "" else ""


# --- Host: the reflex layer ---------------------------------------------------------------------

## How scary `peer` is right now (threat_level from the heist's state).
func threat_of(peer: int) -> String:
	if heist == null:
		return "low"
	var masked: bool = heist.has_method("is_unmasked") and not heist.is_unmasked(peer)
	var weapon: bool = heist.carried_tool(peer) in Weapons.WEAPON_IDS
	var announced := now() - float(_announced.get(peer, -999.0)) <= ROBBERY_MEMORY
	return threat_level(at_gunpoint(peer), masked, weapon, heist.is_alarm(), announced)


## The situation for the model's prompt: who the speaker looks like right now.
func situation(peer: int, who: String) -> String:
	if heist == null:
		return ""
	var bits := PackedStringArray()
	bits.append("masked" if heist.has_method("is_unmasked") and not heist.is_unmasked(peer) else "unmasked")
	var tool: String = heist.carried_tool(peer)
	if tool in Weapons.WEAPON_IDS:
		bits.append("aiming a %s at people" % tool if at_gunpoint(peer) else "holding a %s" % tool)
	else:
		bits.append("no weapon")
	if now() - float(_announced.get(peer, -999.0)) <= ROBBERY_MEMORY:
		bits.append("has announced a robbery")
	return "Situation: %s is %s; the alarm is %s. Threat: %s." % [who, ", ".join(bits), "ringing" if heist.is_alarm() else "quiet",
		threat_of(peer)]


## The reflex `npc` had at or after time `since` (within REFLEX_FRESH s), or "":
## a turn only voices the reflex its own utterance caused (#383 playtest 7: a
## question a second after "come with me" got "Right behind you.").
func reflex_since(npc: Node, since: float) -> String:
	if npc == null:
		return ""
	var r: Dictionary = _reflexed.get(str(npc.name), {})
	if r.is_empty() or float(r.t) < since - REFLEX_SAME or now() - float(r.t) > REFLEX_FRESH:
		return ""
	return str(r.action)


## The action an utterance made `npc` take at once (within REFLEX_FRESH s), or "".
func reflex_of(npc: Node) -> String:
	if npc == null:
		return ""
	var r: Dictionary = _reflexed.get(str(npc.name), {})
	if r.is_empty() or now() - float(r.t) > REFLEX_FRESH:
		return ""
	return str(r.action)


## Host, every utterance not said at gunpoint: a recognised order or a robbery
## announcement acts at once on whoever it was for (direct: the target; group
## or a robbery: everyone who heard it), before any model call.
func reflex(peer: int, text: String, target_path: NodePath, mode: int, aim_point: Vector3) -> void:
	var sp: Node3D = heist.get_player(peer) if heist != null else null
	if sp == null or not heist.is_active() or holdup == null:
		return
	var t0 := Time.get_ticks_usec()
	var prof := {"classify": 0, "hear": 0, "react": 0, "point": 0, "verb": 0, "send": 0}  # µs per stage (logged)
	var c := classify(text)
	prof.classify = Time.get_ticks_usec() - t0
	if c.robbery:
		_announced[peer] = now()
	var asked := reflex_verb(c.id) if c.sure else ""
	if asked == "" and not c.robbery:
		return
	var threat := threat_of(peer)
	var group: bool = mode == TalkNet.MODE_GROUP or c.crowd or c.robbery
	var people: Array = []
	var t1 := Time.get_ticks_usec()
	var target := _resolve(target_path)
	var named := _addressed(addressee_in(text), sp)
	if named != null:
		target = named  # "Teller, come with me": she's the one, whoever's under the crosshair
		if mode == TalkNet.MODE_GROUP and not c.crowd and not c.robbery:
			group = false
	var near_enough: bool = target != null \
			and TalkDirector._flat(target.global_position, sp.global_position) <= TalkDirector.DIRECT_RANGE + (6.0 if named != null else 1.0)
	if (target is Civilian or target is Teller) and near_enough:
		people.append(target)
	if group:
		for civ: Civilian in heist.get_civilians():
			var out_cold: bool = civ.is_out() and not civ.surrendered  # hands up: still listening
			if is_instance_valid(civ) and not civ in people and not civ.inert and not civ.is_released() and not out_cold \
					and TalkWitness.hears_speech(civ, sp.global_position, mode == TalkNet.MODE_GROUP or shouted(text)):
				people.append(civ)
		var keyholder: Node3D = heist.get_teller() if heist.has_method("get_teller") else null
		if keyholder != null and is_instance_valid(keyholder) and keyholder.visible and not keyholder in people 				and TalkWitness.hears_speech(keyholder, sp.global_position, mode == TalkNet.MODE_GROUP or shouted(text)):
			people.append(keyholder)  # the teller / manager hears it too (playtest 3: only the model got her)
	prof.hear = Time.get_ticks_usec() - t1
	var summary := PackedStringArray()
	var loud := shouted(text)
	for npc: Node3D in people:
		var ta := Time.get_ticks_usec()
		var key := str(npc.name)
		var who := HoldupLines.who_of(npc)
		var st := _state(npc, peer)
		var times: Array = _orders_at.get(key, []).filter(func(t: float) -> bool: return now() - t <= REPEAT_WINDOW)
		var hist := {"refused": _refused.get(key, false), "repeats": times.size(), "shouted": loud}
		times.append(now())
		_orders_at[key] = times
		var r := reflex_reaction(asked, who, threat, st, hist) if asked != "" else robbery_reaction(who, st)
		prof.react += Time.get_ticks_usec() - ta
		if r.do == "":
			continue
		if r.do == "argue":
			_refused[key] = true
		var point := Vector3.INF
		var action: String = r.do
		if action == "go_to" or (action == "get_down" and c.go):
			var tp := Time.get_ticks_usec()
			var pt := resolve_point(peer, npc, aim_point, str(c.anchor))
			prof.point += Time.get_ticks_usec() - tp
			if pt.ok:
				point = pt.point
			elif action == "go_to":
				action = "argue"  # "go where?"
		var tv := Time.get_ticks_usec()
		var did := verb(npc, action, "", peer, threat != "low", point, action == "get_down" and point.is_finite())
		prof.verb += Time.get_ticks_usec() - tv
		if not did:
			continue
		_reflexed[key] = {"action": action, "t": now()}
		summary.append("%s:%s" % [key, action])
		if director != null:
			var ts := Time.get_ticks_usec()
			director.send(npc, "", action, "reflex:" + (c.id if c.id != "" else "robbery"))  # the act now; the words follow
			prof.send += Time.get_ticks_usec() - ts
	var total := Time.get_ticks_usec() - t0
	TalkLog.out("reflex peer=%d threat=%s perceived=%s robbery=%s mode=%s result=%s match_ms=%.3f total_ms=%.3f breakdown_us=%s" % [peer,
		threat, c.id if c.id != "" else "-", c.robbery, "group" if group else "direct", ",".join(summary) if not summary.is_empty() else "-",
		(prof.classify + prof.hear + prof.react) / 1000.0, total / 1000.0, JSON.stringify(prof)])


## Host: something `npc` saw firsthand (TalkWitness, through TalkDirector.write_seen).
## A mask pulled on (kind "masked_up") acts at once like a robbery announcement,
## once per NPC per player; the model's urgent turn then only voices it (its
## action is fixed to the reflex). Returns what they did, or "".
func perceive(npc: Node, kind: String, peer: int) -> String:
	if kind != "masked_up" or peer == 0 or heist == null or not (npc is Civilian or npc is Teller):
		return ""
	var key := "%s|%d|%s" % [npc.name, peer, kind]
	if _perceived.has(key):
		return ""
	_perceived[key] = true
	var n := npc as Node3D
	var r := mask_reaction(HoldupLines.who_of(n), _state(n, peer))
	if r.do == "" or not verb(n, r.do, "", peer, true):
		return ""
	_reflexed[str(n.name)] = {"action": r.do, "t": now()}
	if director != null:
		director.send(n, "", r.do, "reflex:" + kind)
	TalkLog.out("perceive npc=%s saw=%s by=%d did=%s" % [n.name, kind, peer, r.do])
	return r.do


# --- Host: behaviour verbs on the Civilian state machine ---------------------------------------

## Do behaviour `action` on `npc` for `peer` (a reflex or the model's choice
## through NpcActions). `held`: the speaker is threatening (medium or high), so
## following and waiting happen with hands up; otherwise it's a favour. Returns
## whether it did anything. Civilians only (the teller and guards have their own rules).
func verb(npc: Node3D, action: String, target: String, peer: int, held := false, point := Vector3.INF, down := false) -> bool:
	if npc is Teller and heist != null:
		var k := npc as Teller
		match action:
			"get_down":
				k.cower("down", HoldupLines.FLOOR_TIME.staff, peer)
				return true
			"hands_up":
				k.cower("hands_up", HoldupLines.HANDS_UP_TIME.staff, peer)
				return true
			"follow", "approach":
				return k.lead(peer)
			"open_vault":
				# Led to the vault door by `peer`, she opens it there (Teller._step_escort, the
				# --dev-tools-run path): already theirs, she just agrees; otherwise she comes along.
				return k.escorted_by == peer or k.lead(peer)
			"argue", "refuse":
				return true
		return false
	if not npc is Civilian or heist == null:
		return false
	var c := npc as Civilian
	if c.inert or c.is_released() or c.is_restrained():
		return false
	var who := HoldupLines.who_of(c)
	var sp: Node3D = heist.get_player(peer)
	var key := str(c.name)
	match action:
		"get_down":
			if down and point.is_finite():
				_go(peer, c, {"time": HoldupLines.FLOOR_TIME.get(who, 20.0), "point": point, "down": true}, false)
				return true
			_stop_go(key)
			_followers.erase(key)
			holdup._do(peer, "crowd_floor", c, {"do": "floor", "time": HoldupLines.FLOOR_TIME.get(who, 20.0)}, false)
			return true
		"hands_up":
			_followers.erase(key)
			holdup._do(peer, "hands_up", c, {"do": "surrender", "time": HoldupLines.HANDS_UP_TIME.get(who, 20.0)}, false)
			return true
		"go_to":
			if not point.is_finite():
				point = _place(target, peer, c)
			if not point.is_finite():
				return false
			if held:
				_go(peer, c, {"time": GO_TIME.get(who, 25.0), "point": point}, false)
			elif director != null and director.actions != null:
				director.actions._walk(c, point)
			return true
		"follow":
			if sp == null:
				return false
			if held:
				if not (c.surrendered and c.is_out()):
					c.surrender(HoldupLines.HANDS_UP_TIME.get(who, 20.0))
					c.captor = peer
				holdup._do(peer, "walk", c, {"do": "walk"}, false)
			elif c.cstate == Civilian.CState.IDLE or c.cstate == Civilian.CState.WITNESS:
				_followers[key] = {"npc": c, "peer": peer, "left": FOLLOW_TIME}
			return true
		"wait_here":
			if held:
				holdup._do(peer, "hands_up", c, {"do": "surrender", "time": HoldupLines.HANDS_UP_TIME.get(who, 20.0)}, false)
			elif sp != null and not c.is_out():
				_followers.erase(key)
				c.start_chat(sp.global_position, WAIT_TIME)
			return true
		"approach":
			var to := _place("player:%d" % peer, peer, c)
			if not to.is_finite() or c.is_out() or director == null or director.actions == null:
				return false
			director.actions._walk(c, to)
			return true
		"flee", "run_to_guard", "call_police":
			if c.is_out():
				return false
			_followers.erase(key)
			c.end_chat()
			c.reporting_on = peer
			c.cstate = Civilian.CState.PANIC if heist.is_alarm() else Civilian.CState.RUN  # RUN: a guard, a pay phone or their mobile
			return true
		"panic":
			if c.cstate != Civilian.CState.IDLE and c.cstate != Civilian.CState.WITNESS:
				return false
			_followers.erase(key)
			c.end_chat()
			c._scream()  # cowers; a guard who sees them raises the alarm, others come to look
			return true
		"hide":
			if c.is_out():
				return false
			_followers.erase(key)
			c.end_chat()
			c.cstate = Civilian.CState.PANIC  # cowering where they are, then back to normal
			c._scream_left = HIDE_TIME
			c.velocity = Vector3.ZERO
			return true
		"give":
			if c.frisked or not (held or c.is_out()):
				return false
			var found := c.frisk()
			heist.heist_event.emit("frisked", {"by": peer, "civilian": key, "found": found})
			return true
		"step_aside", "argue", "refuse":
			return true  # NpcActions does the gesture or the step; the line says the rest
	return false


## Where a target names: "player:<id>" (just in front of them, facing `npc`) or an anchor.
func _place(target: String, peer: int, npc: Node3D) -> Vector3:
	if target.begins_with("player:"):
		var p: Node3D = heist.get_player(target.get_slice(":", 1).to_int())
		if p == null:
			return Vector3.INF
		var away := npc.global_position - p.global_position
		away.y = 0.0
		return p.global_position + (away.normalized() if away.length() > 0.1 else Vector3.FORWARD) * 1.3
	if director != null and director.actions != null and NpcActions.ANCHORS.has(target):
		return director.actions.anchor_pos(target)
	if target == "" and peer != 0:
		return _place("player:%d" % peer, peer, npc)
	return Vector3.INF


## Unheld followers keep a couple of metres behind their player.
func _step_followers(delta: float) -> void:
	for key in _followers.keys():
		var f: Dictionary = _followers[key]
		var c = f.npc
		var p: Node3D = heist.get_player(int(f.peer)) if heist != null else null
		f.left -= delta
		if not is_instance_valid(c) or p == null or f.left <= 0.0 or heist.is_alarm() \
				or (c.cstate != Civilian.CState.IDLE and c.cstate != Civilian.CState.WITNESS):
			if is_instance_valid(c):
				c.end_chat()
			_followers.erase(key)
			continue
		c.start_chat(p.global_position, 0.5)  # stays out of its own wander meanwhile
		if Vector2(c.global_position.x - p.global_position.x, c.global_position.z - p.global_position.z).length() > FOLLOW_GAP \
				and c.can_process():
			c._move_to(p.global_position, Civilian.WALK_SPEED * 1.3, delta)


## Is `npc` following someone of their own free will?
func following(npc: Node) -> bool:
	return npc != null and _followers.has(str(npc.name))


# --- Host: "there" ------------------------------------------------------------------------------

## Where "there" is for `npc` sent by `peer`: a named anchor in the text (the
## small bank's NpcActions anchors) or the client's aim point, validated.
## Returns {ok, point, reason}.
func resolve_point(peer: int, npc: Node3D, aim_point: Vector3, anchor: String) -> Dictionary:
	var p: Node3D = heist.get_player(peer)
	var want := aim_point
	if anchor != "" and heist.get("level_id") == "bank" and director != null and director.actions != null:
		want = director.actions.anchor_pos(anchor)
	if p == null or not want.is_finite():
		return {"ok": false, "point": Vector3.INF, "reason": "none"}
	var snapped := snap(want)
	var restricted: bool = heist.level != null and heist.level.has_method("is_restricted") and heist.level.is_restricted(snapped)
	var why := point_problem(p.global_position, want, snapped, restricted)
	if why == "" and npc != null and not reachable(npc.global_position, snapped):
		why = "unreachable"
	return {"ok": why == "", "point": snapped if why == "" else Vector3.INF, "reason": why if why != "" else "ok"}


## The nearest navmesh point (the point itself while there's no navmesh).
func snap(point: Vector3) -> Vector3:
	var map := _nav_map()
	if not map.is_valid():
		return point
	var p := NavigationServer3D.map_get_closest_point(map, point)
	return point if p == Vector3.ZERO and point.length() > SNAP_MAX else p  # zero: nothing baked there


## Does a navmesh path from `from` end near `to` (no locked room in between)?
func reachable(from: Vector3, to: Vector3) -> bool:
	var map := _nav_map()
	if not map.is_valid():
		return true
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	return path.is_empty() or path[path.size() - 1].distance_to(to) <= 1.0  # empty: no navmesh answer


## The world's navigation map, or an invalid RID while it has no navmesh (unit tests, loading).
func _nav_map() -> RID:
	if not is_inside_tree():
		return RID()
	var map := get_viewport().world_3d.navigation_map
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_regions(map).is_empty():
		return RID()
	return map


# --- Host: walks over there ---------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		host_step(delta)


func host_step(delta: float) -> void:
	_step_followers(delta)
	if _goers.is_empty():
		return
	var alarm: bool = heist != null and heist.is_alarm()
	for key in _goers.keys():
		var g: Dictionary = _goers[key]
		var civ = g.npc
		if not is_instance_valid(civ) or heist == null or not heist.is_active() or not (civ.surrendered and civ.is_out()) or alarm:
			_stop_go(key)  # tied, grabbed, came round, or the alarm: they stop where they are
			continue
		civ.down_left = g.hold  # the timer waits while they walk
		g.left -= delta
		var pt: Vector3 = g.point
		if not pt.is_finite() or Vector2(civ.global_position.x - pt.x, civ.global_position.z - pt.z).length() <= ARRIVE or g.left <= 0.0:
			TalkLog.out("order arrived npc=%s at=(%.1f, %.1f) left=%.1f" % [key, civ.global_position.x, civ.global_position.z, g.left])
			_stop_go(key)
			if g.get("down", false):
				civ.floored = true  # "…on the ground in the corner": there, and down
			continue
		if civ.can_process():  # a paused body has no physics space to slide in
			civ._move_to(pt, Civilian.WALK_SPEED, delta)
