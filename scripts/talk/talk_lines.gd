class_name TalkLines
extends RefCounted
## The NPC line table (owner's decision 2026-12-03: pre-recorded lines instead of
## a live language model and live speech). One source for every talk line:
## voice -> situation -> takes, from docs/audio/npc-voice-script.md.
## - The text is the caption (translated where shown, I18n.t) and the script the
##   actor reads; the clip is assets/audio/shared/talk_<voice>_<situation>_<n>.ogg
##   (the asset convention allows no audio/talk/ folder: docs/ROADMAP.md §4).
## - BrainScripted picks a situation, SpokenOrders a reply situation; the host's
##   TalkDirector picks the take (rotating, no back-to-back repeat) and sends the
##   clip id, so every peer shows and plays the same one.
## - A voice without a situation falls back along FALLBACK (every chain ends in
##   the shared set), so whatever the brain emits has a line for every voice.
## - Until a clip is recorded the line is a caption, with the mouth moving for
##   estimate_secs(). docs/audio/npc-voice-lines.csv lists every clip (rows()).

const CLIP_DIR := "res://assets/audio/shared/"

## The 12 voices (docs/audio/npc-voice-script.md "The cast").
const VOICES: Array[String] = ["teller", "concierge", "manager", "janitor", "guard_a", "guard_b",
	"customer_calm", "customer_nervous", "customer_bold", "customer_nosy", "staff", "police"]
const CUSTOMERS: Array[String] = ["customer_calm", "customer_nervous", "customer_bold", "customer_nosy"]

## Every voice records these (reactions, acks, physics and filler).
const SHARED := {
	"hey": ["surprised, a bit put out", ["Hey!"]],
	"hm": ["turning, curious", ["Hm?"]],
	"yes": ["polite, attentive", ["Yes?"]],
	"careful": ["quick warning", ["Careful!"]],
	"excuse_me": ["indignant, being bumped", ["Excuse me!"]],
	"gasp": ["shock", ["(sharp gasp)"]],
	"scream": ["real fright, 1 s", ["(short scream)"]],
	"oof": ["winded: knocked down or shoved over", ["Oof!"]],
	"getting_up": ["dazed, getting up after a knock-down", ["(groan) ...who put that there?"]],
	"bonked": ["hit by a thrown thing", ["Ow!"]],
	"mmph": ["tied and gagged", ["(muffled protest)"]],
	"laugh": ["awkward", ["(short nervous laugh)"]],
	"sigh": ["fed up", ["(long sigh)"]],
	"shh": ["hushing someone", ["Shh!"]],
}

## Per voice: situation -> [tone, takes]. Guards are one table read by both voices.
const NAMED := {
	"teller": {
		"greet": ["bright, customer-service", ["Hi there! How can I help?", "Good afternoon! What can I do for you?", "Hello! Sorry about the queue."]],
		"default": ["friendly, a bit lost", ["Next in the queue, please.", "Sorry, I didn't quite catch that.", "Is that a banking question?"]],
		"hesitant_reply": ["soft, reassuring", ["Take your time. What do you need?", "It's okay, I don't bite."]],
		"forceful_reply": ["flustered", ["Okay, okay, I'm listening!", "No need to shout, I'm right here."]],
		"vault": ["honest to a fault, then realising she's said too much", ["I can open it, but only with my key, and it takes a minute at the door.",
			"The key's on my lanyard. Nobody else has one.", "My key, the vault door, about twenty seconds. That's all it takes."]],
		"account": ["professional", ["Of course! Please take a number and fill in this form.", "Deposit or withdrawal? I'll need some ID for a withdrawal."]],
		"manager": ["eager to pass it up", ["One moment, I'll ring the manager.", "The manager's very busy, but I'll try."]],
		"statue": ["nervous protectiveness", ["The statue? It's by the front door. Please don't touch it.", "That's the Founder. People rub his nose for luck. Please don't."]],
		"help": ["worried", ["Oh dear. I'm calling security, just to be safe.", "Should I get the guard? I'll get the guard."]],
		"compliment": ["flattered, giggly", ["Oh! Well, thank you. Nobody says that.", "Stop it, you'll make me drop the stamp."]],
		"claim_official": ["eager to believe", ["An inspection? Nobody told me! Is my hair okay?", "Oh, you're official? Then I suppose that's fine..."]],
		"contradiction": ["uneasy, honest", ["That's not what the other person said. I'm a bit worried now.", "Wait, your friend told me something different."]],
		"suspicious": ["nervous firmness", ["I'm going to need to see some ID, actually.", "Something doesn't add up here."]],
		"charmed": ["warm", ["For you? I'll see what I can do.", "You've been so nice. What do you need?"]],
		"repeat": ["patient", ["Like I said...", "Same answer as before, I'm afraid."]],
		"annoyed": ["cracking patience", ["I've told you three times now!"]],
		"bye": ["relieved", ["Have a lovely day!", "Next, please!"]],
		"robbery": ["panic held together", ["Oh no. Oh no no no.", "Please don't hurt anyone!"]],
		"open_vault": ["terrified compliance", ["Okay, okay! Take me to the vault, my key does the rest.", "It's opening, it's opening!", "There. It's open. Please go."]],
		"follow": ["shaky", ["Right behind you.", "Coming, please don't rush me."]],
		"refuse_vault": ["torn", ["I really, really shouldn't."]],
	},
	"concierge": {
		"greet": ["clipped, gatekeeping", ["Welcome to the bank. Do you have an appointment?", "Good day. Name and purpose of visit?"]],
		"default": ["prim", ["I'm afraid that's not in the ledger.", "Is there a form for that? There's a form for everything."]],
		"hesitant_reply": ["condescending", ["Speak up, speak up. Are you lost?"]],
		"forceful_reply": ["affronted", ["There's no need for that tone in a lobby."]],
		"slip": ["delighted by procedure", ["A slip? Let me consult the ledger. Nothing leaves without a stamp.", "Form 12-B, in triplicate, signed by a manager."]],
		"restoration": ["impressed", ["Restoration, you say? How very official. Do carry on.", "Ah, the Restoration Society! I've read your newsletter."]],
		"statue": ["firm", ["The Founder stays put unless I see the proper paperwork.", "Nobody moves the Founder. Not without a stamp."]],
		"title": ["grovelling", ["Ah, a person of title! Right this way, of course.", "Director? Forgive me, I didn't recognise you!"]],
		"help": ["haughty alarm", ["Security! A word, please!", "I shall summon a guard."]],
		"janitor": ["dismissive", ["The janitor's over by the statue. Mind the wet floor."]],
		"compliment": ["preening", ["One does try to keep standards.", "Well. Finally, someone with taste."]],
		"contradiction": ["triumphant", ["Your friend told me a very different story. No slip for you.", "Two stories? That's two forms. Neither approved."]],
		"suspicious": ["cold", ["I'll be noting this in the ledger.", "Your paperwork is looking very thin."]],
		"charmed": ["conspiratorial", ["For you, I might skip a stamp. Might."]],
		"repeat": ["weary", ["As I have already stated..."]],
		"annoyed": ["icy", ["Must I spell it out? N. O."]],
		"bye": ["dismissive", ["Good day.", "Do sign out on your way."]],
		"robbery": ["outraged", ["This is highly irregular!", "Has this been approved?!"]],
		"get_down": ["indignant compliance", ["On the floor? This is a pressed suit!"]],
		"go_argue": ["genuinely distressed", ["I can't leave my post! Who'll stamp the slips?"]],
	},
	"manager": {
		"greet": ["impatient", ["Yes, yes. Make it quick.", "I have a meeting in four minutes."]],
		"default": ["brushing off", ["Is this about a loan? I don't do loans.", "Talk to the teller."]],
		"complaint": ["damage control", ["A complaint? Let's keep our voices down, shall we.", "We don't say 'complaint' here. We say 'feedback'."]],
		"vault": ["smug", ["The safe? Only my key opens it, and it takes a while.", "I hold the only key to the safe. Naturally."]],
		"compliment": ["instantly softened", ["Well. You clearly understand quality.", "Flattery will get you... somewhere, actually."]],
		"claim_official": ["panicked bluster", ["From head office? Why wasn't I told? Everything is in order!"]],
		"reputation": ["hissed", ["Not in front of the customers!", "Think of the bank's reputation!"]],
		"help": ["commanding", ["Security, to the lobby at once."]],
		"contradiction": ["suspicious", ["Your colleague says otherwise. I smell a lawsuit."]],
		"suspicious": ["threatening", ["I'm calling head office."]],
		"charmed": ["oily", ["Between us, I'll see what I can arrange."]],
		"repeat": ["curt", ["I heard you the first time."]],
		"bye": ["relieved", ["Good. Off you go."]],
		"robbery": ["bluster cracking", ["Not on my branch! Not this quarter!", "Do you know who I am?!"]],
		"open_safe": ["bitter compliance", ["Fine! Fine. Don't touch the carpet.", "There. Take it. Just don't tell head office."]],
	},
	"janitor": {
		"greet": ["flat", ["Mind the floor. I just mopped it.", "Yeah?"]],
		"default": ["deadpan", ["Don't know. Ask someone with a desk.", "I just clean here."]],
		"help": ["grudging warmth", ["Help? Finally. Grab a mop and we'll talk.", "You want to help? Bucket's over there."]],
		"statue": ["protective", ["That statue's heavier than it looks. Careful with it.", "I polish him every Tuesday. Don't smudge him."]],
		"floor": ["territorial", ["Floor's wet. Sign's going up. Walk round.", "Not on my wet floor."]],
		"vault": ["indifferent", ["Ask the teller. She's got the only key.", "I just mop round the vault."]],
		"inspector": ["instant panic", ["An inspector? An inspector! Quick, hide the bucket!"]],
		"compliment": ["touched, gruff", ["Hm. Thanks. Nobody notices the floors."]],
		"contradiction": ["literal", ["Your mate said something else. Which is it?"]],
		"suspicious": ["threatening, in a small way", ["I've got my eye on you. And my mop."]],
		"charmed": ["gruff affection", ["You're alright, you are."]],
		"repeat": ["flat", ["Still don't know. Still mopping."]],
		"bye": ["warning", ["Don't step there."]],
		"robbery": ["unfazed", ["Great. More mess.", "Wipe your feet at least."]],
		"get_down": ["sighing", ["On my clean floor? Fine."]],
	},
	"staff": {
		# Not in the first voice script: the office staff's chat set (customers have theirs).
		"greet": ["weary office worker", ["Can I help you? Please say no."]],
		"default": ["weary office worker", ["Not my department, sorry.", "That's not in my job description."]],
		"statue": ["weary office worker", ["That statue isn't on my inventory."]],
		"famous": ["weary office worker", ["I don't watch telly. I work."]],
		"gossip": ["weary office worker", ["I hear things. I'm paid not to repeat them."]],
		"contradiction": ["weary office worker", ["Your friend said something else. I'll put it in a memo."]],
		"bye": ["weary office worker", ["Have a... day."]],
	},
}

## Both guard voices read these (B drier).
const GUARD := {
	"greet": ["bored", ["Move along, nothing to see here.", "Afternoon."]],
	"default": ["blank", ["Not my department.", "I just stand here."]],
	"forceful_reply": ["tired authority", ["Easy. Tell me what's going on."]],
	"snack": ["suddenly alive", ["Snacks? Now you're speaking my language.", "Is that a donut? Where?"]],
	"vault": ["rote", ["Only the teller can open that vault."]],
	"statue": ["puffed up", ["Nobody's moving anything on my shift."]],
	"rules": ["recited", ["Rules are rules.", "No loitering, no running, no fun."]],
	"claim_official": ["gullible, then grumbly", ["Got a badge? ...Close enough.", "Head office sent you? Nobody tells me anything."]],
	"compliment": ["flattered", ["Hero of the lobby, that's me."]],
	"contradiction": ["perking up", ["Your buddy said different. Mind if I check your bag?"]],
	"suspicious": ["tired authority", ["Hands where I can see them.", "Don't make me do paperwork."]],
	"charmed": ["conspiratorial", ["Tell you what, I didn't see you."]],
	"repeat": ["flat", ["Still no."]],
	"bye": ["sincere", ["Have a boring day."]],
	"robbery": ["panicking, pretending not to", ["Oh, come ON. Ten minutes before my break!", "Robbery! Everybody stay calm! Especially me!"]],
	"knocked_down": ["dazed pride", ["Who's throwing furniture?!", "I'm fine! I meant to do that!"]],
}

## Orders and reactions: situation -> [calm, nervous, bold, nosy, staff] takes (one per row).
const ORDER_VOICES: Array[String] = ["customer_calm", "customer_nervous", "customer_bold", "customer_nosy", "staff"]
const ORDERS := {
	"get_down": [["Floor. Sure. Lovely floor.", "Okay, okay, I'm going down."],
		["Down! I'm down! Is this down enough?", "I'm lying down! Don't step on me!"],
		["Fine. But I'm not enjoying it.", "Alright, alright. Happy now?"],
		["Can I lie facing you? I want to see the masks.", "Down. Ooh, what's in the bag?"],
		["This is not in my job description.", "Lying down on company time. Great."]],
	"refuse": [["The floor? In this suit? No."], ["Do I have to? I have to."], ["Make me."], ["These are new trousers."], ["I'll need that in writing."]],
	"hands_up": [["Hands up. There. Satisfied?"], ["Hands up! Please, nobody do anything silly!"], ["My hands are tired, actually."],
		["Like this? Are we doing a photo?"], ["Hands up. Clocking this as overtime."]],
	"freeze": [["Not moving. Wasn't going to."], ["I'm a statue! I'm furniture!"], ["I'll move if I want to."], ["Freeze? Like in the films?"], ["Frozen. Like my salary."]],
	"go_there": [["Over there? Fine. Walking."], ["Going! Going!"], ["You go over there."], ["Is this a good spot? It's a nice spot."], ["Walking. Slowly. On principle."]],
	"go_refuse": [["I'm comfortable right here, thanks."], ["Which way? I'll go anywhere!"], ["Not a chance."], ["But I'll miss everything from there!"],
		["Fine, but somebody's covering my post."]],
	"follow": [["Lead the way."], ["Right behind you! Too close? Sorry!"], ["I'm following under protest."], ["Ooh, where are we going?"], ["Is this a meeting? Nobody told me."]],
	"wait_here": [["Sure, I'll wait right here."], ["Waiting! Not moving! Promise!"], ["I'll wait. Angrily."], ["I'll just... watch. Quietly."], ["Waiting. Story of my life."]],
	"step_aside": [["Oh! Sorry, go ahead."], ["Sorry! Sorry! My fault!"], ["There's plenty of room."], ["Where are you off to in a hurry?"], ["Be my guest."]],
	"give_phone": [["Here, take my phone! Just take it!"], ["Take it! The password's my cat's name!"], ["You're not getting my phone."],
		["Can I post one last thing first?"], ["It's a work phone. Enjoy the emails."]],
	"panic": [["Right. I'm leaving."], ["Too much shouting! I'm out of here!"], ["That's it, I'm calling my lawyer!"], ["Aaah! Sorry! Running!"], ["Nope. I'm going home."]],
	"already_down": [["I'm already down here."], ["I'm as down as I can go!"], ["Any lower and I'd be in the basement."], ["Down here! Hi!"], ["Already floored. Literally."]],
	"where": [["Go where? There's a lot of there."], ["Where?! Point! Please point!"], ["Point properly, I can't read minds."], ["Over there where? By the plant?"],
		["Can you be more specific?"]],
	"confused": [["Sorry, what?"], ["Sorry, what? I panic and forget words."], ["Is that a yes-down or a no-down?"], ["Could you say that again, slower?"],
		["Could you send that as an email?"]],
	"robbery": [["Is this going to take long?"], ["Oh no oh no oh no."], ["You picked the wrong bank, mate."], ["Is this a robbery? I'm filming this!"], ["I'm not paid enough for this."]],
	"call_police": [["I'm calling the police. Calmly."], ["I'm calling the police!"], ["Police! Now!"], ["Hello, police? You'll never guess!"], ["I'll file a report."]],
	"run_to_guard": [["Excuse me, security?"], ["Security! Security!"], ["Guard! Do your job!"], ["Guard! Guard! Something's happening!"], ["Security, there's a situation."]],
	"hide": [["I'm not here."], ["I'm not here. I'm a pot plant."], ["I'm not hiding. I'm resting."], ["Can you see me? Don't look."], ["I'm on my break."]],
	"carried": [["Put me down! I can walk! I think!", "This is very undignified."], ["Put me down! I can walk! I think!", "This is very undignified."],
		["Put me down! I can walk! I think!", "This is very undignified."], ["Put me down! I can walk! I think!", "This is very undignified."],
		["Put me down! I can walk! I think!", "This is very undignified."]],
}
## A tone per temperament for the orders table.
const ORDER_TONES := {"customer_calm": "unflappable, sarcastic", "customer_nervous": "jumpy, over-apologising",  # i18n-ignore (direction)
	"customer_bold": "argumentative", "customer_nosy": "gossip-hungry, excited", "staff": "weary office worker"}  # i18n-ignore

## Customer chat: situation -> [calm, nervous, bold, nosy].
const CHAT := {
	"greet": ["Hi. Long queue, isn't it.", "Oh! Hello! Sorry!", "What do you want?", "Hello! Do I know you? You look familiar."],
	"default": ["Sorry, I'm just waiting to be served.", "I don't know anything! I'm just a customer!", "Ask someone else.", "Ooh, what's going on? Tell me everything."],
	"statue": ["That statue's seen better days.", "Is someone moving the statue? Should I move?", "Hideous thing.", "Ooh, are they finally moving that ugly statue?"],
	"famous": ["Should I know you?", "Are you famous? Sorry I didn't recognise you!", "Don't care who you are.", "No way, are you famous? I'm filming this!"],
	"gossip": ["I don't do gossip.", "I didn't hear anything, honestly!", "Mind your business.", "Did you hear? The manager's wig is a wig!"],
	"contradiction": ["Your friend said something else.", "Your friend said something different, I'm so confused!", "You two need to get your story straight.",
		"Wait, your friend said something totally different!"],
	"bye": ["Bye then.", "Bye! Sorry! Bye!", "Finally.", "Wait, come back, I have questions!"],
}

## The SELL! bell on the trading floor: the traders' voices.
const SELL_BELL := ["stampede panic", ["SELL! SELL! SELL!", "My pension!", "Buy! No, sell!"]]
const SELL_BELL_VOICES: Array[String] = ["customer_nervous", "customer_nosy", "staff"]

## Bark groups (Barks.LINES) -> the voices that read them. Police barks are the
## police voice's own situations (no "bark_" prefix).
const BARK_VOICES := {"guard": ["guard_a", "guard_b"], "civilian": CUSTOMERS, "staff": ["teller", "manager", "staff"], "police": ["police"]}

## A situation a voice doesn't have -> the next one to try. Every chain ends in
## the shared set, which every voice has.
const FALLBACK := {
	"default": "hm", "greet": "default", "bye": "default", "hesitant_reply": "default", "forceful_reply": "default",
	"compliment": "charmed", "charmed": "default", "claim_official": "inspector", "inspector": "restoration",
	"restoration": "default", "suspicious": "default", "contradiction": "suspicious", "repeat": "default", "annoyed": "repeat",
	"vault": "default", "account": "default", "manager": "default", "statue": "default", "help": "default", "snack": "default",
	"rules": "default", "slip": "default", "title": "default", "janitor": "default", "floor": "default", "complaint": "default",
	"reputation": "default", "famous": "default", "gossip": "default",
	"get_down": "robbery", "hands_up": "robbery", "freeze": "hands_up", "give_phone": "robbery", "robbery": "gasp",
	"go_there": "follow", "follow": "yes", "wait_here": "yes", "approach": "yes", "step_aside": "excuse_me",
	"refuse": "annoyed", "go_refuse": "refuse", "go_argue": "go_refuse", "refuse_vault": "refuse",
	"panic": "scream", "already_down": "get_down", "where": "confused", "confused": "default",
	"call_police": "panic", "run_to_guard": "help", "hide": "panic",
	"open_vault": "open_safe", "open_safe": "yes", "knocked_down": "oof", "carried": "excuse_me", "sell_bell": "scream",
	"megaphone": "hey", "assault": "hey", "catch": "hey",
}

static var _table := {}


## voice -> situation -> {"tone": String, "lines": Array[String]} (built once from the tables above).
static func table() -> Dictionary:
	if not _table.is_empty():
		return _table
	var t := {}
	for v: String in VOICES:
		t[v] = {}
		for s: String in SHARED:
			_put(t, v, s, SHARED[s][0], SHARED[s][1])
	for v: String in NAMED:
		for s: String in NAMED[v]:
			_put(t, v, s, NAMED[v][s][0], NAMED[v][s][1])
	for v: String in ["guard_a", "guard_b"]:
		for s: String in GUARD:
			_put(t, v, s, GUARD[s][0] + (", drier" if v == "guard_b" else ""), GUARD[s][1])
	for s: String in ORDERS:
		for i in ORDER_VOICES.size():
			_put(t, ORDER_VOICES[i], s, ORDER_TONES[ORDER_VOICES[i]], ORDERS[s][i])
	for s: String in CHAT:
		for i in CUSTOMERS.size():
			_put(t, CUSTOMERS[i], s, ORDER_TONES[CUSTOMERS[i]], [CHAT[s][i]])
	for v: String in SELL_BELL_VOICES:
		_put(t, v, "sell_bell", SELL_BELL[0], SELL_BELL[1])
	var police: Dictionary = Barks.LINES.police
	for s: String in police:
		var tone := "clipped, procedural" + (", theatrical (megaphone effect in the engine)" if s == "megaphone" else "")  # i18n-ignore
		_put(t, "police", s, tone, police[s])
	_table = t
	return t


static func _put(t: Dictionary, voice: String, situation: String, tone: String, lines: Array) -> void:
	var have: Array = t[voice].get(situation, {}).get("lines", [])
	var merged: Array = have.duplicate()
	for l in lines:
		if not l in merged:
			merged.append(l)
	t[voice][situation] = {"tone": tone, "lines": merged}


static func is_voice(voice: String) -> bool:
	return voice in VOICES


## Has `voice` its own takes for `situation`? Pure.
static func has(voice: String, situation: String) -> bool:
	return table().get(voice, {}).has(situation)


## The situation `voice` actually says for `situation`, along FALLBACK ("" for an
## unknown voice or a situation with no chain). Pure.
static func resolve(voice: String, situation: String) -> String:
	if not is_voice(voice) or situation == "":
		return ""
	var s := situation
	for _i in 12:
		if has(voice, s):
			return s
		s = str(FALLBACK.get(s, ""))
		if s == "":
			return ""
	return ""


## The takes for `voice` and `situation` (after the fallback), or []. Pure.
static func takes(voice: String, situation: String) -> Array:
	var s := resolve(voice, situation)
	return table()[voice][s].lines if s != "" else []


## The first take, or "" (the text a pure brain returns; the host picks the take).
static func first(voice: String, situation: String) -> String:
	var t := takes(voice, situation)
	return str(t[0]) if not t.is_empty() else ""


## A clip id, e.g. "teller_vault_2" (take is 1-based). Pure.
static func clip_id(voice: String, situation: String, take: int) -> String:
	return "%s_%s_%d" % [voice, situation, take]


## The file a clip id is recorded in: talk_<clip>.ogg. Pure.
static func clip_file(clip: String) -> String:
	return "talk_" + clip + ".ogg"


static func clip_path(clip: String) -> String:
	return CLIP_DIR + clip_file(clip)


## The situation of a clip id from this table ("" if it isn't one). Pure.
static func situation_of(clip: String) -> String:
	for v: String in VOICES:
		if clip.begins_with(v + "_"):
			var rest := clip.trim_prefix(v + "_")
			return rest.left(rest.rfind("_")) if rest.rfind("_") > 0 else ""
	return ""


## The take after `last` (1-based; 0 = none yet) of `count`: cycles through every
## take, never the same one twice in a row; the first one depends on `salt` (the
## NPC), so a room of NPCs doesn't all open with take 1. Pure.
static func next_take(count: int, last: int, salt: int) -> int:
	if count <= 1:
		return 1
	if last < 1 or last > count:
		return absi(salt) % count + 1
	return last % count + 1


## How long a caption-only line keeps the mouth moving (s): from the word count. Pure.
static func estimate_secs(text: String) -> float:
	var words := text.split(" ", false).size()
	return clampf(0.4 + words * 0.3, 0.8, 5.0)


## A bark's clip id for `voice` (Barks group and situation, index 0-based).
## Police barks are the police voice's own situations. Pure.
static func bark_clip(voice: String, group: String, situation: String, index: int) -> String:
	return clip_id(voice, situation if group == "police" else "bark_" + situation, index + 1)


## One row per clip: [voice, situation, take, file, line, tone], talk lines then
## barks, in a stable order (docs/audio/npc-voice-lines.csv).
static func rows() -> Array:
	var out: Array = []
	for v: String in VOICES:
		var situations: Array = table()[v].keys()
		situations.sort()
		for s: String in situations:
			var e: Dictionary = table()[v][s]
			for i in e.lines.size():
				out.append([v, s, i + 1, clip_file(clip_id(v, s, i + 1)), e.lines[i], e.tone])
	for g: String in ["guard", "civilian", "staff"]:
		var sits: Array = Barks.LINES[g].keys()
		sits.sort()
		for v: String in BARK_VOICES[g]:
			for s: String in sits:
				var lines: Array = Barks.LINES[g][s]
				for i in lines.size():
					out.append([v, "bark_" + s, i + 1, clip_file(bark_clip(v, g, s, i)), lines[i], "bark"])
	return out


static func _csv_field(v: Variant) -> String:
	var s := str(v)
	if s.contains(",") or s.contains("\"") or s.contains("\n"):
		return "\"" + s.replace("\"", "\"\"") + "\""
	return s


## The recording kit as CSV text (header + rows()).
static func csv() -> String:
	var lines := PackedStringArray(["voice,situation,take,file,line,tone"])
	for r: Array in rows():
		var fields := PackedStringArray()
		for f in r:
			fields.append(_csv_field(f))
		lines.append(",".join(fields))
	return "\n".join(lines) + "\n"
