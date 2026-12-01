class_name Challenges
extends RefCounted
## Weekly challenges (#277): three goals a week from LIST, the same for every
## player (picked from the week number, weeks start on Monday, UTC), each
## completed by a rule over the heist's facts (Achievements' facts plus the
## payout summary), and paying a bonus once a week. The profile keeps which
## were done this week (Profile "challenges"). Pure: Achievements evaluates
## them at the end of a heist and the menu and results screens show them.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const WEEK := 604800  # seconds
const MONDAY := 345600  # the first Monday after the Unix epoch (1970-01-05), in seconds
const ACTIVE := 3

## id -> {name, text, cash, xp}. Rewards sit beside a heist's payout ($1,500 to
## $25,000; a win is 150 XP): a good bonus, not a second heist.
const LIST := {
	"ghost_run": {"name": "No Sirens", "text": "Win as crew without the alarm going off.", "cash": 2000, "xp": 200},
	"hard_boiled": {"name": "Hard Mode", "text": "Win as crew on Hard.", "cash": 3000, "xp": 300},
	"crowd_control": {"name": "Full House", "text": "Tie up 3 people in one heist.", "cash": 1500, "xp": 150},
	"heavy_lifter": {"name": "Pack Mule", "text": "Secure 3 loot bags yourself in one heist.", "cash": 2000, "xp": 200},
	"clean_hands": {"name": "Clean Hands", "text": "Win as crew without knocking anyone out (no takedowns, punches, tasers or thrown things).", "cash": 2500, "xp": 250},
	"hot_exit": {"name": "Siren Song", "text": "Escape during the police assault.", "cash": 2500, "xp": 250},
	"photo_finish": {"name": "Down to the Wire", "text": "Escape with less than 10 seconds on the police timer.", "cash": 2500, "xp": 250},
	"lights_out": {"name": "Lights Off, Job Done", "text": "Turn the cameras off and win.", "cash": 1500, "xp": 150},
	"safecracker": {"name": "Crack and Run", "text": "Drill something open and win.", "cash": 1500, "xp": 150},
	"inside_job": {"name": "Two-Faced", "text": "Win as the saboteur.", "cash": 3000, "xp": 300},
	"model_employee": {"name": "Teacher's Pet", "text": "Complete your secret objective as crew.", "cash": 1500, "xp": 150},
	"all_aboard": {"name": "All Aboard", "text": "Win with every crew member in the van.", "cash": 2000, "xp": 200},
	"pass_it_on": {"name": "Hot Potato", "text": "Take a loot bag from a teammate.", "cash": 1000, "xp": 100},
	"bonk_bonk": {"name": "Bonk Bonk", "text": "Knock out 2 people with punches in one heist.", "cash": 1500, "xp": 150},
	"negotiator": {"name": "The Negotiator", "text": "Release a hostage to the police.", "cash": 2000, "xp": 200},
}
const PHOTO_FINISH_SECONDS := 10.0


## The week number of `unix` seconds (UTC), Monday to Sunday.
static func week_of(unix: int) -> int:
	return floori(float(unix - MONDAY) / WEEK)


## This week's number.
static func this_week() -> int:
	return week_of(int(Time.get_unix_time_from_system()))


## The ACTIVE challenges of week `w`, in a fixed order; `forced` (a dev flag)
## takes the first place if given.
static func active_for(w: int, forced := "") -> Array[String]:
	var ids: Array[String] = []
	for id: String in LIST:
		ids.append(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("challenges:%d" % w)
	for i in range(ids.size() - 1, 0, -1):  # Fisher-Yates, seeded: the same everywhere
		var j := rng.randi_range(0, i)
		var t := ids[i]
		ids[i] = ids[j]
		ids[j] = t
	var out: Array[String] = ids.slice(0, ACTIVE)
	if forced != "" and LIST.has(forced) and not forced in out:
		out[0] = forced
	return out


## Do challenges count for this heist? Not in the tutorial or the practice
## warehouse (#277 review: part 2 handed out Two-Faced every week).
static func counts_here(f: Dictionary) -> bool:
	return f.get("level", "") != "training" and not f.get("tutorial", false)


## Did the heist's facts `f` meet challenge `id`?
static func met(id: String, f: Dictionary) -> bool:
	var crew: bool = f.get("role", "crew") == "crew"
	var crew_win: bool = crew and f.get("won", false)
	match id:
		"ghost_run":
			return crew_win and not f.get("alarm", true)
		"hard_boiled":
			return crew_win and f.get("difficulty", "") == "hard"
		"crowd_control":
			return int(f.get("tied", 0)) >= 3
		"heavy_lifter":
			return int(f.get("bags_secured", 0)) >= 3
		"clean_hands":
			return crew_win and int(f.get("takedowns", 0)) == 0 and int(f.get("punch_kos", 0)) == 0 \
				and int(f.get("knockouts", 0)) == 0
		"hot_exit":
			return crew_win and f.get("assault", false)
		"photo_finish":
			return crew_win and f.get("alarm", false) and not f.get("assault", false) \
				and float(f.get("time_left", 999.0)) < PHOTO_FINISH_SECONDS
		"lights_out":
			return crew_win and f.get("cameras_off", false)
		"safecracker":
			return crew_win and f.get("drilled", false)
		"inside_job":
			return not crew and f.get("won", false)
		"model_employee":
			return crew and f.get("objective_done", false)
		"all_aboard":
			return crew_win and f.get("all_crew_escaped", false)
		"pass_it_on":
			return f.get("took_bag", false)
		"bonk_bonk":
			return int(f.get("punch_kos", 0)) >= 2
		"negotiator":
			return int(f.get("released", 0)) >= 1
	return false


## Of the `active` challenges, those `f` meets that aren't in `done` yet.
static func newly_done(f: Dictionary, active: Array, done: Array) -> Array[String]:
	var out: Array[String] = []
	for id: String in active:
		if not id in done and met(id, f):
			out.append(id)
	return out


## "Challenge complete: Ghost Run (+$2,000, +200 XP)", translated.
static func done_line(id: String) -> String:
	var d: Dictionary = LIST.get(id, {})
	return I18n.t("Challenge complete: %s (+$%s, +%d XP)") % [I18n.t(d.get("name", id)),
		HeistScript.money(int(d.get("cash", 0))), int(d.get("xp", 0))]


## The menu's lines: a heading, then each active challenge with a tick when done.
static func menu_lines(active: Array, done: Array) -> PackedStringArray:
	var out := PackedStringArray([I18n.t("THIS WEEK'S CHALLENGES")])
	for id: String in active:
		var d: Dictionary = LIST.get(id, {})
		var mark := "✓ " if id in done else "• "  # i18n-ignore (marks)
		out.append(mark + I18n.t(d.get("name", id)) + " — " + I18n.t(d.get("text", "")))
	return out
