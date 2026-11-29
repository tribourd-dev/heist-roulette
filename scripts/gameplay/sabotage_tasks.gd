class_name SabotageTasks
extends RefCounted
## Suggested sabotage tasks shown to the saboteur, per level (saboteur spec).
## Pure data. Nothing tracks them: the saboteur wins or loses on the clock.
## Each task is deniable: a crew member could plausibly do the same by accident.

const BY_LEVEL := {
	"bank": [
		"Get the alarm tripped: be seen by a guard or a camera.",
		"Turn the security cameras back on after someone disables them.",
		"Get an innocent crew member tied up.",
		"After the alarm: slow the crew down. Drop loot, lead guards to teammates, untie the wrong people.",
		"Make the crew wait at the van (be the last one there).",
		"Make sure the drill never reaches the vault.",
		"Leave a tool somewhere the crew won't find it.",
		"Untie a hostage in the hostage area: the police get their time back.",
	],
	"jewelry": [
		"Smash a display case: the alarm goes off at once.",
		"Make sure the bolt cutters never reach the gate (force it instead: it's loud).",
		"Make sure the glass cutter stays at the van.",
		"Grab the manager: it trips the alarm.",
		"Make sure the drill never reaches the safe.",
		"Get an innocent crew member tied up.",
		"Make the crew wait at the van (be the last one there).",
		"Untie a hostage in the hostage area: the police get their time back.",
	],
}


## The task lines for a level id, or an empty list for an unknown level.
static func for_level(level_id: String) -> PackedStringArray:
	return PackedStringArray(BY_LEVEL.get(level_id, []))
