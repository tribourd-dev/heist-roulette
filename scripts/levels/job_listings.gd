class_name JobListings
extends RefCounted
## What the job board's picker (JobPicker) says about each target: a one-line
## pitch and the storeys, plus the name and the ways in read from the Level
## itself (display_name(), approaches()), so they can't drift. Plain English
## here; translated where shown (I18n.t), like the other data tables.

## Per target: "text" = the pitch (comedic, one line), "storeys" = floors from
## the lowest to the highest walkable one (the level scripts' own headers).
const LISTINGS := {
	"grand_bank": {"text": "The headline job. Five storeys, a vault six layers down, and a bank clock ticking towards closing time.", "storeys": 6},
	"high_street": {"text": "The ten-minute job. A four-layer vault, three ways down to it, and a café next door that knows the staff.", "storeys": 5},
	"bank": {"text": "The five-minute quick job. A big vault and a very nervous teller.", "storeys": 4},
	"jewelry": {"text": "Light loot, loud glass. The cases don't judge.", "storeys": 4},
	"casino": {"text": "The house always wins. Tonight it's short-staffed.", "storeys": 4},
	"depot": {"text": "Three armoured trucks, one full. Guess wisely.", "storeys": 4},
	"chemical": {"text": "One watchman, one TV, one suspiciously blue drum.", "storeys": 4},
	"museum": {"text": "A gala downstairs, a masterpiece upstairs.", "storeys": 5},
	"mansion": {"text": "A party on a hill. You're not on the list. The safe is.", "storeys": 5},
	"marina": {"text": "The owner never leaves his yacht. His safe is about to.", "storeys": 4},
	"training": {"text": "The crew's practice course. Nobody gets fired here.", "storeys": 1},
}


## The listing for target `id`: {id, name, pitch, storeys, ways_in, current,
## cleared}. Name and pitch are translated. `current`: it's the target loaded
## now; `cleared`: `id` is in `cleared_ids` (cleared_from(): escaped before).
static func entry(id: String, current: String, cleared_ids: Array = []) -> Dictionary:
	var lvl := Levels.create(id)
	var info := {
		"id": id,
		"name": I18n.t(lvl.display_name()),
		"pitch": I18n.t(LISTINGS.get(id, {}).get("text", "")),
		"storeys": int(LISTINGS.get(id, {}).get("storeys", 1)),
		"ways_in": lvl.approaches().size(),
		"current": id == current,
		"cleared": id in cleared_ids,
	}
	lvl.free()
	return info


## Every target the board offers in this build (Levels.available(): the demo has
## just the bank), in board order.
static func entries(current: String, cleared_ids: Array = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in Levels.available():
		out.append(entry(id, current, cleared_ids))
	return out


## Pure: the targets a profile's data (Profile.data) says this player escaped
## from as crew (achievements.gd keeps the list for the "every target" one).
static func cleared_from(profile_data: Dictionary) -> Array:
	var progress = profile_data.get("achievement_progress", {})
	if typeof(progress) != TYPE_DICTIONARY:
		return []
	var ids = progress.get("targets_escaped", [])
	return ids if typeof(ids) == TYPE_ARRAY else []


## The facts line under the pitch, e.g. "4 storeys · 7 ways in". Pure.
static func facts(storeys: int, ways_in: int) -> String:
	var parts := PackedStringArray()
	parts.append(I18n.t("One storey") if storeys == 1 else I18n.t("%d storeys") % storeys)
	if ways_in == 1:
		parts.append(I18n.t("one way in"))
	elif ways_in > 1:
		parts.append(I18n.t("%d ways in") % ways_in)
	return " · ".join(parts)
