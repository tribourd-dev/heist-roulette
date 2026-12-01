class_name SabotageTasks
extends RefCounted
## Suggested sabotage tasks shown to the saboteur, per level (saboteur spec).
## Pure data. Nothing tracks them: the saboteur wins if the crew doesn't get
## out with the score (heist.gd decide_winner). The levers that work after the
## alarm (stall the van, tip off the police) are listed by RoleCard.secret_lines.
## Each task is deniable: a crew member could plausibly do the same by accident.

const BY_LEVEL := {
	"bank": [
		"Get the alarm tripped: be seen by a guard or a camera.",
		"Turn the security cameras back on after someone disables them.",
		"Get an innocent crew member tied up.",
		"After the alarm: slow the crew down. Drop loot, lead guards to teammates, untie the wrong people.",
		"Make sure the drill never reaches the vault.",
		"Leave a tool somewhere the crew won't find it.",
		"Untie a hostage in the hostage area: the police get their time back.",
		"Swap in a lemon: hold T on a tool on the rack (the sticker stays where it was).",
		"Rig a bag with confetti: hold T on a loot bag; whoever throws it is in for a surprise.",
	],
	"training": [
		"Turn the camera back on after someone turns it off.",
		"Get a teammate tied up.",
		"Throw a bag where it won't get secured.",
		"Make the crew wait at the van (be the last one there).",
	],
	"depot": [
		"Open the wrong truck first.",
		"Make sure the spreader stays in the van.",
		"Leave the gate chained (force it instead: it's loud).",
		"Grab the driver: it trips the alarm.",
		"Drill a truck lock: it's loud.",
		"Untie a hostage in the hostage area: the police get their time back.",
		"Be the last one to the van: every second you stall is a second the police get.",
	],
	"casino": [
		"Trip the count room lasers.",
		"Let the pit boss see you acting (or grab him: it trips the alarm).",
		"Waste the EMP: throw it where it does nothing.",
		"Make sure the keycard cloner never gets a card.",
		"Force a keycard door open: it's loud.",
		"Untie a hostage in the hostage area: the police get their time back.",
		"Be the last one to the van: every second you stall is a second the police get.",
	],
	"chemical": [
		"Set the thermal charge where a camera can see the glow.",
		"Make sure the hand truck stays on the loading bay.",
		"Drop a drum somewhere awkward: up the stairs is best.",
		"Force the front office door: its alarm goes off at once.",
		"Let the watchman see you acting: he goes straight for the phone.",
		"Be the last one to the van: every second you stall is a second the police get.",
	],
	"museum": [
		"Smash the marked painting's case: the alarm goes off and the painting's ruined.",
		"Step into the sculpture hall's lasers while the cameras are on.",
		"Grab the registrar: it trips the alarm.",
		"Make sure the keycard cloner never gets the curator's badge.",
		"Kick the skylight in instead of cutting it: it's loud.",
		"Untie a hostage in the hostage area: the police get their time back.",
		"Be the last one to the van: every second you stall is a second the police get.",
	],
	"marina": [
		"Smash a trophy case: the alarm goes off at once.",
		"Grab the yacht's owner: it trips the alarm.",
		"Make sure the keycard cloner never gets a member's card.",
		"Kick the boathouse skylight in instead of cutting it: it's loud.",
		"Step into the owner's suite lasers while the cameras are on.",
		"Untie a hostage in the hostage area: the police get their time back.",
		"Be the last one to the van: every second you stall is a second the police get.",
	],
	"mansion": [
		"Trip the safe room lasers.",
		"Make sure the keycard cloner never gets the valet's card.",
		"Force the garage door: it's loud.",
		"Smash a display case: the alarm goes off at once.",
		"Grab the collector: it trips the alarm.",
		"Make sure the drill never reaches the safe room.",
		"Untie a hostage in the hostage area: the police get their time back.",
		"Be the last one to the van: every second you stall is a second the police get.",
	],
	"jewelry": [
		"Smash a display case: the alarm goes off at once.",
		"Make sure the bolt cutters never reach the gate (force it instead: it's loud).",
		"Make sure the glass cutter stays at the van.",
		"Grab the manager: it trips the alarm.",
		"Make sure the drill never reaches the safe.",
		"Get an innocent crew member tied up.",
		"Be the last one to the van: every second you stall is a second the police get.",
		"Untie a hostage in the hostage area: the police get their time back.",
	],
}


## How many tasks the saboteur is dealt per heist (the HUD corner stays short).
const SHOWN := 4


## On every real target (#193): takedowns, bodies, the pay phone.
const EVERY_TARGET := [
	"Untie a guard: he calls it in.",
	"Leave a body where a guard will find it.",
	"Make sure the pay phone stays connected.",
	"Fire a warning shot while the crew is sneaking.",
	"Keep the job undone: without it the crew needs the whole score line in cash.",
	"Drop loot somewhere silly. Every bag short of the score line is yours.",
	"Waste the taser's charges.",
	"Make sure the security tapes stay behind.",
	"Let the negotiator's deadline run out.",
	"Leave the phone on a hostage.",
]


## The task lines for a level id, or an empty list for an unknown level.
static func for_level(level_id: String) -> PackedStringArray:
	var out := PackedStringArray(BY_LEVEL.get(level_id, []))
	if level_id != "training" and BY_LEVEL.has(level_id):
		out.append_array(PackedStringArray(EVERY_TARGET))
	return out


## Tasks a duo can't do: tying needs a third player (#378).
const NEEDS_THREE := ["tied up"]


## `count` of the level's tasks, shuffled by `seed` (the same seed, the same
## pick); `players`: with 2, the tasks a duo can't do are left out.
static func pick(level_id: String, seed_value: int, count := SHOWN, players := 4) -> PackedStringArray:
	var all := Array(for_level(level_id))
	if players <= 2:
		all = all.filter(func(t: String) -> bool: return not NEEDS_THREE.any(func(k: String) -> bool: return k in t))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(all.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = all[i]
		all[i] = all[j]
		all[j] = t
	return PackedStringArray(all.slice(0, count))
