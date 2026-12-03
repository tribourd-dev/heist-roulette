class_name Achievements
extends Node
## Steam achievements (#90). Lives in main.tscn, outside any level.
##
## - Host: counts what each player did during the heist from `heist_event`s
##   (bags secured, people tied, drills...), and when the reveal comes, sends each
##   peer ONLY its own facts (rpc_id), plus the shared ones (alarm, escaped, timer).
## - Every peer: once it has both its facts and its payout summary (Roles), it
##   works out what it earned with the pure earned(), saves new ones in the
##   profile, and unlocks them on Steam through SteamService.
##
## Facts never include anyone's role: the peer already knows its own from the
## payout, and the saboteur is public by then (the reveal).

## id -> [name, description]. Ids match the Steamworks achievement API names.
const LIST := {
	# Crew
	"FIRST_SCORE": ["First Score", "Escape with the crew."],
	"CAREER_CRIMINAL": ["Career Criminal", "Escape with the crew 25 times."],
	"GHOST": ["Ghost", "Win as crew without the alarm ever going off."],
	"NO_ONE_LEFT_BEHIND": ["No One Left Behind", "Win with every crew member in the van."],
	"HEAVY_LIFTER": ["Heavy Lifter", "Secure 5 loot bags yourself in one heist."],
	"PASS_IT_ON": ["Pass It On", "Take a loot bag from a teammate."],
	"HOUDINI": ["Houdini", "Get freed after being caught or tied, then escape."],
	"CROWD_CONTROL": ["Crowd Control", "Tie up 3 people in one heist."],
	"PHOTO_FINISH": ["Photo Finish", "Escape with less than 10 seconds on the police timer."],
	"HOT_EXIT": ["Hot Exit", "Escape during the police assault."],
	"SAFECRACKER": ["Safecracker", "Drill open a vault or a safe."],
	"LIGHTS_OUT": ["Lights Out", "Turn off the security cameras."],
	"HARD_BOILED": ["Hard Boiled", "Win as crew on Hard."],
	"WORLD_TOUR": ["World Tour", "Escape from every target."],
	# Saboteur
	"INSIDE_JOB": ["Inside Job", "Win as the saboteur."],
	"MASTERMIND": ["Mastermind", "Win as the saboteur 10 times."],
	"DOUBLE_AGENT": ["Double Agent", "Secure a loot bag yourself and still win as the saboteur."],
	"BETTER_LUCK_NEXT_TIME": ["Better Luck Next Time", "Lose as the saboteur."],
	# Objectives
	"MODEL_EMPLOYEE": ["Model Employee", "Complete a loyal objective."],
	"AGENT_OF_CHAOS": ["Agent of Chaos", "Complete a chaos objective."],
	"OVERACHIEVER": ["Overachiever", "Complete 25 objectives."],
	# Progression
	"BIG_SPENDER": ["Big Spender", "Buy your first unlock."],
	"MADE_MAN": ["Made Man", "Reach crew rank 10."],
}
const PHOTO_FINISH_SECONDS := 10.0

## Host: peer -> counters for the running heist.
var _counts := {}
var _alarm := false
var _assault := false  # the police assault happened (#226)
var _week := -1  # host: the challenge week the heist started in
var _level: Node
## This peer: what's arrived for the heist that just ended.
var _facts := {}
var _summary := {}
var _objective_id := ""


func _ready() -> void:
	add_to_group("achievements")
	_attach.call_deferred()


func _attach() -> void:
	_level = get_tree().get_first_node_in_group("heist")
	if _level:
		_level.heist_started.connect(_on_heist_started)
		_level.heist_event.connect(_on_heist_event)
	var roles := get_tree().get_first_node_in_group("roles")
	if roles:
		roles.reveal_received.connect(_on_reveal)
		roles.payout_received.connect(_on_payout)
		roles.role_received.connect(func(_r: String, objective_id: String, _t: PackedStringArray) -> void:
			_objective_id = objective_id)
	Profile.changed.connect(_check_profile_only)


# --- Pure rules (unit-tested) -------------------------------------------------------

## Ids earned by one finished heist. `f` holds:
##   role ("crew"/"saboteur"), won, objective_done, objective_type ("loyal"/"chaos"/""),
##   rank_after, stats (Profile stats after this heist), owned_count, targets_escaped
##   (ids escaped from so far, this one included), all_targets, and this peer's facts:
##   bags_secured, took_bag, freed, tied, drilled, cameras_off, alarm, all_crew_escaped,
##   time_left, difficulty.
static func earned(f: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var crew: bool = f.get("role", "crew") == "crew"
	var won: bool = f.get("won", false)
	var s: Dictionary = f.get("stats", {})
	if crew and won:
		out.append("FIRST_SCORE")
		if not f.get("alarm", true):
			out.append("GHOST")
		if f.get("all_crew_escaped", false):
			out.append("NO_ONE_LEFT_BEHIND")
		if f.get("freed", false):
			out.append("HOUDINI")
		if f.get("alarm", false) and not f.get("assault", false) and float(f.get("time_left", 999.0)) < PHOTO_FINISH_SECONDS:
			out.append("PHOTO_FINISH")
		if f.get("assault", false):
			out.append("HOT_EXIT")  # #226
		if f.get("difficulty", "") == "hard":
			out.append("HARD_BOILED")
	if int(s.get("escapes", 0)) >= 25:
		out.append("CAREER_CRIMINAL")
	if int(f.get("bags_secured", 0)) >= 5:
		out.append("HEAVY_LIFTER")
	if f.get("took_bag", false):
		out.append("PASS_IT_ON")
	if int(f.get("tied", 0)) >= 3:
		out.append("CROWD_CONTROL")
	if f.get("drilled", false):
		out.append("SAFECRACKER")
	if f.get("cameras_off", false):
		out.append("LIGHTS_OUT")
	var all_targets: Array = f.get("all_targets", [])
	var escaped_from: Array = f.get("targets_escaped", [])
	if not all_targets.is_empty() and all_targets.all(func(t) -> bool: return t in escaped_from):
		out.append("WORLD_TOUR")
	if not crew:
		if won:
			out.append("INSIDE_JOB")
			if int(f.get("bags_secured", 0)) >= 1:
				out.append("DOUBLE_AGENT")
		else:
			out.append("BETTER_LUCK_NEXT_TIME")
	if int(s.get("saboteur_wins", 0)) >= 10:
		out.append("MASTERMIND")
	if crew and f.get("objective_done", false):
		match f.get("objective_type", ""):
			"loyal": out.append("MODEL_EMPLOYEE")
			"chaos": out.append("AGENT_OF_CHAOS")
	if int(s.get("objectives_done", 0)) >= 25:
		out.append("OVERACHIEVER")
	out.append_array(from_profile(int(f.get("owned_count", 0)), int(f.get("rank_after", 1))))
	return out


## Ids that only depend on the profile (also checked when buying).
static func from_profile(owned_count: int, rank: int) -> Array[String]:
	var out: Array[String] = []
	if owned_count > Profile.STARTERS.size():
		out.append("BIG_SPENDER")
	if rank >= 10:
		out.append("MADE_MAN")
	return out


## Host, pure: one peer's facts from the heist's counters and outcome.
static func facts_for(peer: int, counts: Dictionary, shared: Dictionary) -> Dictionary:
	var c: Dictionary = counts.get(peer, {})
	var f := {
		"bags_secured": int(c.get("bags_secured", 0)), "took_bag": c.get("took_bag", false),
		"freed": c.get("freed", false), "tied": int(c.get("tied", 0)),
		"drilled": c.get("drilled", false), "cameras_off": c.get("cameras_off", false),
		"takedowns": int(c.get("takedowns", 0)), "punch_kos": int(c.get("punch_kos", 0)),
		"released": int(c.get("released", 0)), "knockouts": int(c.get("knockouts", 0)),
	}
	f.merge(shared)
	return f


## Host, pure: add one heist_event to `counts` (peer -> counters).
static func count_event(counts: Dictionary, kind: String, data: Dictionary) -> void:
	var by := int(data.get("by", 0))
	match kind:
		"bag_secured": _bump(counts, by, "bags_secured")
		"hostage_tied": _bump(counts, by, "tied")
		"bag_taken": _flag(counts, by, "took_bag")
		"vault_cracked", "safe_drilled", "wall_drilled": _flag(counts, by, "drilled")
		"cameras_disabled": _flag(counts, by, "cameras_off")
		"freed": _flag(counts, int(data.get("id", 0)), "freed")
		# Weekly challenges (#277).
		"takedown": _bump(counts, by, "takedowns")
		"punched":
			if data.get("result", "") == "ko" and data.get("kind", "") != "crew":
				_bump(counts, by, "punch_kos")  # teammates don't count: no farming on friends
		"tased", "civilian_bonked", "guard_bonked": _bump(counts, by, "knockouts")
		"hostage_released": _bump(counts, by, "released")


static func _bump(counts: Dictionary, peer: int, key: String) -> void:
	if peer == 0:
		return
	var c: Dictionary = counts.get_or_add(peer, {})
	c[key] = int(c.get(key, 0)) + 1


static func _flag(counts: Dictionary, peer: int, key: String) -> void:
	if peer == 0:
		return
	var c: Dictionary = counts.get_or_add(peer, {})
	c[key] = true


# --- Host ---------------------------------------------------------------------------------

func _on_heist_started() -> void:
	_counts = {}
	_alarm = false
	_assault = false
	_week = Challenges.this_week()  # the host's week at the start judges the heist (#277)


func _on_heist_event(kind: String, data: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	if kind == "assault_started":
		_assault = true
	if kind == "alarm_raised":
		_alarm = true
	count_event(_counts, kind, data)


## The reveal fires on the host too: send each peer its facts.
func _on_reveal(reveal: Dictionary) -> void:
	if not multiplayer.is_server() or _level == null:
		return
	var escaped: Array = Array(_level.escaped_ids)
	var saboteur: int = reveal.get("saboteur", -1)
	var all_crew := true
	for p in _level.get_players():
		var id: int = p.name.to_int()
		if id != saboteur and not id in escaped:
			all_crew = false
	var shared := {"week": _week if _week >= 0 else Challenges.this_week(), "tutorial": Network.dev_tutorial,
		"alarm": _alarm, "assault": _assault, "all_crew_escaped": all_crew and not escaped.is_empty(),
		"time_left": float(_level.time_left), "difficulty": str(_level.difficulty),
		"level": str(_level.level_id)}
	for p in _level.get_players():
		var id: int = p.name.to_int()
		if Network.is_bot(id):
			continue  # tutorial bots (#152) have no machine or Steam account
		var f := facts_for(id, _counts, shared)
		if id == multiplayer.get_unique_id():
			_receive_facts(f)
		else:
			_receive_facts.rpc_id(id, f)
	_counts = {}


# --- Every peer ---------------------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _receive_facts(facts: Dictionary) -> void:
	_facts = facts
	_try_evaluate()


func _on_payout(summary: Dictionary) -> void:
	_summary = summary
	_try_evaluate()


func _try_evaluate() -> void:
	if _facts.is_empty() or _summary.is_empty():
		return
	var f := _facts.duplicate()
	f.merge(_summary, true)
	var progress: Dictionary = Profile.data.get_or_add("achievement_progress", {})
	var escaped_from: Array = progress.get_or_add("targets_escaped", [])
	if f.get("won", false) and f.get("role", "") == "crew" and not f.get("level", "") in escaped_from:
		escaped_from.append(f.get("level", ""))
	f["targets_escaped"] = escaped_from
	f["all_targets"] = Levels.available()  # what's on offer in this build (#277 review; stage 6: the launch build has both banks)
	f["stats"] = Profile.data.get("stats", {})
	f["owned_count"] = Profile.data.get("owned", []).size()
	var def := Objectives.get_def(_objective_id)
	f["objective_type"] = "" if def.is_empty() else ("loyal" if def.type == Objectives.Type.LOYAL else "chaos")
	_facts = {}
	_summary = {}
	var got := unlock_all(earned(f))
	var done := complete_challenges(f)
	var cash := 0
	var xp := 0
	for id in done:
		cash += int(Challenges.LIST[id].cash)
		xp += int(Challenges.LIST[id].xp)
	if not done.is_empty():  # the bonus may reach a rank (Made Man) the payout didn't
		got.append_array(unlock_all(from_profile(Profile.data.get("owned", []).size(), Profile.rank())))
	var lines := ResultsScreen.format_unlocks(got, done)
	if not lines.is_empty():
		get_tree().call_group("results_screen", "set_unlocks", lines, cash, xp)  # the results screen says so (#277)


## This peer, at the end of a heist (#277): this week's challenges `f` met that
## weren't done yet are recorded and paid. Returns their ids.
func complete_challenges(f: Dictionary) -> Array[String]:
	if not Challenges.counts_here(f):
		return [] as Array[String]
	var week := int(f.get("week", Challenges.this_week()))
	var active := Challenges.active_for(week, Network.dev_challenge)
	var new_ids := Challenges.newly_done(f, active, Profile.challenges_done_in(Profile.data, week))
	for id in new_ids:
		if Profile.record_challenge(Profile.data, id, week):
			print("[challenges] completed %s" % id)
	if not new_ids.is_empty():
		Profile.save_profile()
		Profile.changed.emit()
	return new_ids


func _check_profile_only() -> void:
	unlock_all(from_profile(Profile.data.get("owned", []).size(), Profile.rank()))


## Save and unlock any of `ids` not already unlocked. Returns the new ones.
func unlock_all(ids: Array[String]) -> Array[String]:
	var have: Array = Profile.data.get_or_add("achievements", [])
	var new_ids: Array[String] = []
	for id in ids:
		if LIST.has(id) and not id in have:
			have.append(id)
			new_ids.append(id)
	if new_ids.is_empty():
		return new_ids
	Profile.save_profile()
	if Network.dev_log_positions:
		for id in new_ids:
			print("[achievements] unlocked ", id)
	# The whole list, so ones earned while Steam was off catch up too.
	SteamService.sync_achievements(have)
	return new_ids
