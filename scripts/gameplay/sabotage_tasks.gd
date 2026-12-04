class_name SabotageTasks
extends RefCounted
## Suggested sabotage tasks shown to the informant, per level (the Informant
## spec, "What happens to today's levers", #517). Pure data. Nothing tracks
## them: the informant wins by their evidence missions, the call and the sting
## (heist.gd decide_winner), all listed by RoleCard.secret_lines. These are
## the deniable ways to blend in, slow the crew and be on the van when it
## leaves. Lines that only helped the bank (trip the alarm, give the police
## time) are gone: the bank's win is nobody's.

const BY_LEVEL := {
	"bank": [
		"Turn the security cameras back on after someone disables them.",
		"Get an innocent crew member tied up.",
		"Make sure the drill never reaches the vault.",
		"Leave a tool somewhere the crew won't find it.",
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
		"Drill a truck lock: it's loud.",
		"Be the last one to the van: every second you stall brings the sting closer.",
	],
	"casino": [
		"Trip the count room lasers.",
		"Waste the EMP: throw it where it does nothing.",
		"Make sure the keycard cloner never gets a card.",
		"Force a keycard door open: it's loud.",
		"Be the last one to the van: every second you stall brings the sting closer.",
	],
	"chemical": [
		"Set the thermal charge where a camera can see the glow.",
		"Make sure the hand truck stays on the loading bay.",
		"Drop a drum somewhere awkward: up the stairs is best.",
		"Let the watchman see you acting: he goes straight for the phone.",
		"Be the last one to the van: every second you stall brings the sting closer.",
	],
	"museum": [
		"Step into the sculpture hall's lasers while the cameras are on.",
		"Make sure the keycard cloner never gets the curator's badge.",
		"Kick the skylight in instead of cutting it: it's loud.",
		"Be the last one to the van: every second you stall brings the sting closer.",
	],
	"marina": [
		"Make sure the keycard cloner never gets a member's card.",
		"Kick the boathouse skylight in instead of cutting it: it's loud.",
		"Step into the owner's suite lasers while the cameras are on.",
		"Be the last one to the van: every second you stall brings the sting closer.",
	],
	"mansion": [
		"Trip the safe room lasers.",
		"Make sure the keycard cloner never gets the valet's card.",
		"Force the garage door: it's loud.",
		"Make sure the drill never reaches the safe room.",
		"Be the last one to the van: every second you stall brings the sting closer.",
	],
	"jewelry": [
		"Make sure the bolt cutters never reach the gate (force it instead: it's loud).",
		"Make sure the glass cutter stays at the van.",
		"Make sure the drill never reaches the safe.",
		"Get an innocent crew member tied up.",
		"Be the last one to the van: every second you stall brings the sting closer.",
	],
}


## How many tasks the saboteur is dealt per heist (the HUD corner stays short).
const SHOWN := 4


## On every real target (#193): takedowns, bodies, the pay phone.
const EVERY_TARGET := [
	"Keep a pay phone working: you'll need it. Repair a cut line when nobody's looking.",
	"Stay close to the van when it's time to go: the sting needs you aboard.",
	"Point the crew at someone else when they get suspicious.",
	"Don't get tied up: a tied informant stays behind.",
	"Leave a body where a guard will find it.",
	"Keep the job undone: a crew still working is a crew still here when the sting lands.",
	"Drop loot somewhere silly: a slow crew gives the sting time.",
	"Waste the taser's charges.",
	"Make sure the security tapes stay behind.",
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
