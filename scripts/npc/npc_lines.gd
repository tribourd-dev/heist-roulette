class_name NpcLines
extends RefCounted
## What NPCs say to each other and to you (NpcTalk). A data table: every line is
## translatable (tools/i18n/extract.py DATA_FILES) and shown with I18n.show.
##
## A line is "text", or ["text with %s", "fact", …]. Each fact is a key of the
## heist facts NpcTalk passes in, filled into a %s in order; "?fact" only needs
## the fact to exist (no %s). Facts: "item" (the job's name), "where" (where it
## is, a bare place: "vault", "on the antechamber guard"), "guards" (how many
## guards are awake), and "shift_change" / "patrol_car" / "power_flicker" (the
## surprise planned for this heist and not yet fired). Items and places are
## only ever written after a dash or colon, so they read right whatever their
## form. Intel lines are only picked when their facts exist, and they're always
## true: the crew can trust what they overhear. The surprise lines are the
## intel the brief doesn't give. Tone: a comedic caper; nobody talks about
## real-world methods.

## Two guards on patrol stop for a chat (lines alternate, first speaker first).
const GUARD_CHATS: Array = [
	["Quiet night.", "Don't say that. Every time someone says that, something happens."],
	["Did you see the game last night?", "I was here. Watching a monitor. Of a door.", "How did the door do?", "Undefeated."],
	["They're cutting the coffee budget again.", "If they touch the biscuits, I walk."],
	["Rodriguez says he heard footsteps last week.", "Rodriguez hears footsteps in his soup."],
	["Did they fix the camera by the back?", "They put a sticker on it that says 'camera'.", "Same thing, apparently."],
	["Training said to check every corner.", "This room has eleven corners.", "...I've been doing ten."],
	["You ever wonder what we're actually guarding?", "Money, mostly.", "I meant spiritually."],
	["My feet are killing me.", "Twelve years and nobody's ever tried anything here.", "Knock on wood."],
	["New guy asked where the panic button is.", "What did you tell him?", "Same place as the panic. Everywhere."],
	["Is it me, or are the customers getting shiftier?", "It's you. You've been squinting at a fern for an hour."],
	["I've decided I'm a night person.", "We work days.", "Spiritually."],
	["If anyone robs this place, I'm going to be very disappointed in them.", "Disappointed?", "It's rude. I'm on a break in twenty minutes."],
]
## A guard chat that gives something away (only with its facts).
const GUARD_INTEL: Array = [
	[["Is the shift change still on tonight?", "?shift_change"], "Yep. Then it's the new lot's problem.", "Good. My feet have opinions."],
	[["Patrol car's doing a drive-by later.", "?patrol_car"], "Good. They bring doughnuts.", "They bring sirens. And doughnuts."],
	[["Maintenance says the power's been flickering all week.", "?power_flicker"], "Again? The lights go out and so do my nerves.", "Keep a torch handy."],
	[["Management's twitchy about the job tonight: %s.", "item"], ["Relax. It's where it always is — %s.", "where"]],
	[["How many of us on tonight?", ""], ["%s. And they still won't pay overtime.", "guards"]],
]
## A guard who's spotted someone shouts a warning before raising the alarm
## (Guard.CONFIRM_TIME): the crew, or a customer wandering into a staff area.
const GUARD_WARN: Array = ["Hey! You — stop right there!", "Hey! Don't move!", "Freeze! Stay where you are!"]
const GUARD_WARN_TRESPASS: Array = ["Sir, you can't be back here!", "Excuse me! Staff only!", "Hey, this area's off limits!"]
## A guard who finds someone out cold, tied up or with their hands up says so before he calls it in
## (Guard.BODY_TIME, then the warning): the crew's window to drag them away.
const GUARD_WARN_OUT_COLD: Array = ["Hey... buddy? Are you napping on the job?", "Why is everyone lying down? Is this a drill?", "Uh, you alright down there?"]
const GUARD_WARN_TIED: Array = ["Who wrapped you up like a birthday present?", "Hang on, is that a knot? Hang on!", "Is this a team-building thing? Nobody told me about a team-building thing."]
## A guard finds the crew's hostages (someone surrendered to a crew member, #383).
const GUARD_WARN_HOSTAGE: Array = ["Hostages?! Okay. Okay. Deep breaths. Calling it in.", "Everybody stay down! Nobody's a hero today. Especially me.", "That's a hostage. That's definitely a hostage."]
const GUARD_WARN_HANDS_UP: Array = ["Who are you surrendering to? ...Oh. Oh no.", "Is this a hold-up or a yoga class?", "Hands up? Who said hands up? I didn't say hands up."]

## Two customers standing about.
const CIVILIAN_CHATS: Array = [
	["Have you seen the guard's hat? Very official.", "I think it's two sizes too small."],
	["My cousin says this place got robbed once.", "Your cousin says a lot of things.", "He was right about the soup."],
	["Is it me, or is it really quiet in here?", "It's supposed to be quiet. It's that kind of place."],
	["I'm only here because the machine ate my card.", "The machine eats everyone's card. It's a lifestyle."],
	["Have you tried the free pens?", "They're chained down.", "Not if you're quick."],
	["I've been in this queue so long I've aged.", "You look exactly the same.", "Inside. I've aged inside."],
	["Lovely weather.", "It's raining.", "Lovely for ducks."],
	["Do you ever think everyone here is secretly up to something?", "No.", "That's exactly what someone up to something would say."],
	["I'm going to ask for a raise. From the bank. In general.", "I don't think that's how it works.", "Not with that attitude."],
	["That guard's been staring at me.", "He's staring at the fern behind you.", "Lucky fern."],
]
## Customers who noticed something true (only with its facts).
const CIVILIAN_INTEL: Array = [
	[["My cousin works nights here. Says the shift change is soon.", "?shift_change"], "Your cousin says a lot of things.", "He was right about the soup."],
	[["The lights flickered when I came in. Spooky.", "?power_flicker"], "Old building. Old wires. Old me."],
	["The staff keep fussing over something.", ["Over what? Oh — %s.", "item"], "How would I know? I just like gossip."],
]
## A customer you chat with, by temperament. Unmasked and casing: you're just
## another customer. Nosy and bold people remember faces, which reads in what they say.
const CHAT_CIVILIAN := {
	"calm": ["Lovely day for it.", "Just paying something in. Very exciting stuff.", "The queue moves at the speed of continental drift.", "Have a nice day!"],
	"nervous": ["Oh! Sorry — you startled me.", "Do you think it's safe in here? I always think something's about to happen.", "I don't like crowds. Or quiet. Or people.", "Please don't stand so close, I get jumpy."],
	"bold": ["Do I know you?", "You've been standing there a while, friend.", "If you're selling something, I'm not buying.", "I've got my eye on you. Nothing personal."],
	"nosy": ["Ooh, what's in the bag?", "You're not from round here, are you? I know everyone.", "Did you hear that noise earlier? I'm going to find out what it was.", "What brings you in today? Go on, tell me everything."],
}
## A guard you chat with while unmasked: polite, and keen to get back to it.
const CHAT_GUARD: Array = [
	"Move along, please.", "Staff areas are staff only. Even if the door's open.", "Lovely weather. Don't touch anything.",
	"I'm on duty. I'm not allowed to have opinions.", "Can I help you? Please say no.", "Enjoy your visit. Quietly.",
]
## A customer you keep talking to: they've had enough of you (no pause, no gossip).
const CHAT_CIVILIAN_BUSY: Array = ["I'm busy.", "Please stop talking to me.", "We've done this. Goodbye."]
## A guard you keep talking to: he has rounds to do (and walks on).
const CHAT_GUARD_BUSY: Array = ["I've got rounds to do.", "That's enough chit-chat for one shift.", "Sorry, duty calls."]
## Staff, by role_name.
const CHAT_STAFF := {
	"teller": ["Next customer, please!", "Sorry, the vault's on a time lock. Nobody gets in without a drill. Or me.", "I can't discuss the vault. Or the drawers. Or my lunch."],
	"manager": ["Everything in the cases is insured. Not that you'd need to know that.", "Are you looking for anything in particular? Besides the exits?", "The safe? I'm the only one with the code, and I'm very nervous."],
	"pit boss": ["House always wins, friend.", "Table limits are posted. So are the guards.", "The count room? Never heard of it."],
	"driver": ["Don't lean on the truck.", "I just drive it. I don't ask what's in it.", "Keys? What keys? I don't have keys."],
	"dealer": ["Place your bets.", "No phones at the table, please.", "I deal cards. I don't deal in rumours. Mostly."],
	"clerk": ["Can I show you something sparkly?", "Please don't tap the glass.", "Everything's alarmed. Even me."],
	"mechanic": ["Mind the oil.", "If it's got wheels, it's my problem.", "Shift's long, coffee's short."],
	"valet": ["Keys? Oh. You're not a guest, are you?", "The garage takes a staff card. Mine's right here. I shouldn't have said that.", "I park them. I don't drive them. Mostly."],
	"waiter": ["Canapé? They're mostly air.", "The kitchen's staff only. So is the cellar. The good stuff's down there.", "Please don't stand on the furniture. Again."],
	"collector": ["Everything in this house is priceless. I checked.", "The safe room? Only I can open it, and I'm very ticklish about it.", "Do you like my art? I don't, but it's terribly expensive."],
	"trucker": ["Tea break. Fifteen minutes. I've timed it to the second.", "The turnstile wants my card. Every single time. Like it's never met me.", "Don't tell the dispatcher I'm out here. He thinks I'm checking the tyres."],
	"cook": ["Soup of the day is soup.", "Drivers eat first. Then the guards. Then me, if there's anything left.", "Mind the floor, I've just mopped it. Twice."],
	# High Street (#615)
	"cashier": ["Next, please! Unless you're here for the vault. Then definitely not next.", "I just count it. I'm not allowed to like it.", "The head teller has the gate key. I have a pen on a chain."],
	"cash officer": ["The cash office is staff only. Even the cash isn't allowed out.", "Override codes? Never heard of them. Please stop looking at my desk.", "Every note counted twice. Then once more, because I lost count."],
	"branch manager": ["Welcome to High Street! Our vault has never been robbed. Recently.", "Only I can walk you down to the vault. And I won't.", "The time lock? Very modern. I don't understand it either."],
	"deposit clerk": ["Viewings by appointment only. You look like you have an appointment.", "Your box is downstairs, past the checkpoint. I'll have to walk you.", "Please sign here. And here. And there."],
	"chef": ["Today's special is whatever the bank staff didn't finish.", "Kitchen's staff only. The cellar too. Especially the cellar.", "Soup of the day is soup."],
	"watchman": ["Shh, it's the good bit. The detective's about to work it out.", "Deliveries after six go round the side. Or tomorrow. Preferably tomorrow.", "Twelve years on this gate. Nothing ever happens. Ever."],
}
## Caption names for staff the barks don't name (translated where shown).
const SPEAKERS := {"dealer": "Dealer", "clerk": "Clerk", "mechanic": "Mechanic", "watchman": "Watchman", "valet": "Valet", "waiter": "Waiter", "collector": "Collector", "trucker": "Trucker", "cook": "Cook",
	"cashier": "Cashier", "cash officer": "Cash officer", "branch manager": "Branch manager", "deposit clerk": "Deposit clerk", "chef": "Chef"}
## Anyone you chat with who lets something slip (only with its facts).
const CHAT_INTEL: Array = [
	["Between you and me? The shift changes over soon. Don't tell anyone I said that.", "?shift_change"],
	["Heads up: there's a patrol car doing the rounds later.", "?patrol_car"],
	["The lights have been flickering all week. Creepy, right?", "?power_flicker"],
	["Everyone's talking about one thing tonight: %s — %s.", "item", "where"],
]


## Fill a line: [format, args] with the facts it needs, or [] if it needs a fact
## we don't have (so callers skip it). Pure.
static func fill(line, facts: Dictionary) -> Array:
	if line is String:
		return [line, []]
	var parts: Array = line
	var args: Array = []
	for i in range(1, parts.size()):
		var key: String = parts[i]
		if key == "":
			continue
		var needs_only := key.begins_with("?")
		if needs_only:
			key = key.substr(1)
		if not facts.has(key) or str(facts[key]) == "":
			return []
		if not needs_only:
			args.append(facts[key])
	return [parts[0], args]


## A whole chat (list of [format, args]), or [] if any line lacks its facts. Pure.
static func fill_chat(chat: Array, facts: Dictionary) -> Array:
	var out: Array = []
	for line in chat:
		var f := fill(line, facts)
		if f.is_empty():
			return []
		out.append(f)
	return out


## Seconds a line stays up: long enough to read. Pure.
static func line_time(text: String) -> float:
	return clampf(1.4 + text.length() * 0.055, 2.2, 6.0)
