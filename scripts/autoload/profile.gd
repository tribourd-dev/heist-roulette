extends Node
## The local player profile (#76): cash, XP, owned and equipped cosmetics, and
## lifetime stats, saved as versioned JSON in user://profile.json.
## Rules: docs/superpowers/specs/2026-11-29-progression-economy-design.md
##
## - Writes go to a .tmp file first and are then renamed over the real one, so a
##   crash mid-save never leaves a half-written profile.
## - A file that won't parse is moved aside (profile.corrupt-<time>.json) and a
##   fresh profile starts; `warning` says so (the main menu shows it). Never crashes.
## - migrate() upgrades older versions step by step. Unknown fields (from a newer
##   build or a future feature) are kept, not dropped.
## Steam Cloud sync (M6) will sync this same file.

signal changed

const VERSION := 2  # v2 (#277): weekly challenges
const DEFAULT_PATH := "user://profile.json"
## Cosmetics every new profile owns and wears (progression spec, launch tree).
const STARTERS: Array[String] = ["mask_plain", "outfit_charcoal", "outfit_navy", "van_white",
	"mask_copper_owl", "mask_night_courier", "mask_tin_grin", "mask_domino_jester"]
const STAT_KEYS: Array[String] = ["heists", "escapes", "saboteur_games", "saboteur_wins", "cash_total", "objectives_done"]

var data: Dictionary = {}
## Set when a corrupt save was recovered; shown on the main menu.
var warning := ""
var path := DEFAULT_PATH


func _ready() -> void:
	# --profile=NAME: a separate save, e.g. for two game windows on one machine.
	var dev: Dictionary = Network.parse_dev_args(OS.get_cmdline_user_args())
	if dev.profile != "":
		path = "user://profile_%s.json" % dev.profile
	elif dev.heist_run or dev.tools_run or dev.restraint_run or dev.tutorial_run:
		path = "user://profile_dev.json"  # scripted runs never touch your real progress
	load_profile(path)


## A brand-new profile.
static func fresh() -> Dictionary:
	var stats := {}
	for k in STAT_KEYS:
		stats[k] = 0
	return {
		"version": VERSION, "name": "", "xp": 0, "cash": 0,
		"owned": STARTERS.duplicate(),
		"equipped": {"mask": "mask_plain", "outfit": "outfit_charcoal", "van": "van_white", "tool_skins": [], "perk": ""},
		"stats": stats,
		"tutorial_prompted": false,
		"tutorial_done": 0,
		"advanced_done": false,  # Advanced training (#232)
		"challenges": {"week": -1, "done": []},  # weekly challenges (#277): this week's done ids
	}


## Upgrades `d` from whatever version it is to VERSION. Unknown keys are kept. Pure.
static func migrate(d: Dictionary) -> Dictionary:
	var out := d.duplicate(true)
	var v: int = int(out.get("version", 0))
	if v < 1:
		# v0: the dev-only format before the progression spec: just cash and xp.
		var base := fresh()
		for k in base:
			if not out.has(k):
				out[k] = base[k]
		out.version = 1
		v = 1
	# Every version: make sure required fields exist and have the right shape.
	var base1 := fresh()
	for k in ["name", "owned", "equipped", "stats"]:
		if not out.has(k) or typeof(out[k]) != typeof(base1[k]):
			out[k] = base1[k]
	for k in ["xp", "cash"]:  # JSON numbers come back as floats
		if typeof(out.get(k)) != TYPE_INT and typeof(out.get(k)) != TYPE_FLOAT:
			out[k] = 0
	for k in STAT_KEYS:
		out.stats[k] = int(out.stats.get(k, 0))
	if typeof(out.get("tutorial_prompted")) != TYPE_BOOL:
		out.tutorial_prompted = false
	out.tutorial_done = clampi(int(out.get("tutorial_done", 0)), 0, 2)
	out.advanced_done = bool(out.get("advanced_done", false))
	for k in base1.equipped:
		if not out.equipped.has(k):
			out.equipped[k] = base1.equipped[k]
	for id in STARTERS:
		if not id in out.owned:
			out.owned.append(id)
	# v2 (#277): weekly challenges. Missing or the wrong shape: none done yet.
	var ch = out.get("challenges")
	if typeof(ch) != TYPE_DICTIONARY or not (typeof(ch.get("week")) in [TYPE_INT, TYPE_FLOAT]) \
			or typeof(ch.get("done")) != TYPE_ARRAY:
		out.challenges = {"week": -1, "done": []}
	else:
		var kept: Dictionary = ch.duplicate(true)  # keys a newer version added inside survive
		kept.week = int(ch.week)
		kept.done = ch.done.filter(func(x) -> bool: return x is String)
		out.challenges = kept
	if typeof(out.get("achievements", [])) != TYPE_ARRAY:
		out.achievements = []
	if typeof(out.get("achievement_progress", {})) != TYPE_DICTIONARY:
		out.achievement_progress = {}
	# Tool puzzles met (#628): their first-time help line shows once.
	var seen = out.get("puzzles_seen", [])
	out.puzzles_seen = seen.filter(func(x) -> bool: return x is String) if seen is Array else []
	out.version = maxi(int(out.get("version", 0)), VERSION)
	out.xp = int(out.xp)
	out.cash = int(out.cash)
	return out


## The challenges done in week `week` (none if the saved ones are another week's). Pure.
static func challenges_done_in(d: Dictionary, week: int) -> Array:
	var ch: Dictionary = d.get("challenges", {})
	return ch.get("done", []).duplicate() if int(ch.get("week", -1)) == week else []


## Records challenge `id` done in week `week` on `d` and pays its reward.
## False if it was already done this week. Pure (on `d`).
static func record_challenge(d: Dictionary, id: String, week: int) -> bool:
	var done := challenges_done_in(d, week)
	if id in done or not Challenges.LIST.has(id):
		return false
	done.append(id)
	var ch: Dictionary = d.get("challenges", {}) if typeof(d.get("challenges")) == TYPE_DICTIONARY else {}
	ch = ch.duplicate(true)
	ch.week = week
	ch.done = done
	d.challenges = ch
	var r: Dictionary = Challenges.LIST[id]
	d.cash = int(d.get("cash", 0)) + int(r.cash)
	d.xp = int(d.get("xp", 0)) + int(r.xp)
	return true


## Adds one heist's payout (Progression.payout(): lines, total, xp, won, and the
## role/escaped/objective flags) and saves. Returns a summary for the results
## screen: the payout plus rank_before, rank_after, xp_total, cash_total.
## `cap`: the loaded level's own cap (Level.pacing() max_payout), never over
## the highest any level has (QA, gb-grand).
func apply_heist(result: Dictionary, cap := Progression.MAX_ANY_PAYOUT) -> Dictionary:
	cap = clampi(cap, 0, Progression.MAX_ANY_PAYOUT)
	var total := clampi(int(result.get("total", 0)), 0, cap)
	var xp := clampi(int(result.get("xp", 0)), 0, Progression.xp_for(cap, true))
	var rank_before := Progression.rank_for(int(data.xp))
	data.cash = int(data.cash) + total
	data.xp = int(data.xp) + xp
	var s: Dictionary = data.stats
	s.heists += 1
	s.cash_total += total
	if result.get("role", "") == "saboteur":
		s.saboteur_games += 1
		if result.get("won", false):
			s.saboteur_wins += 1
	elif result.get("won", false):
		s.escapes += 1
	if result.get("objective_done", false):
		s.objectives_done += 1
	save_profile()
	changed.emit()
	var summary := result.duplicate()
	summary.merge({"rank_before": rank_before, "rank_after": Progression.rank_for(int(data.xp)),
		"xp_total": int(data.xp), "cash_total": int(data.cash)}, true)
	return summary


## Buys `id` (#78) if rank and cash allow (Unlocks.can_buy) and saves.
func buy(id: String) -> bool:
	if Unlocks.can_buy(data, id) != "":
		return false
	data.cash = int(data.cash) - int(Unlocks.get_def(id).price)
	data.owned.append(id)
	save_profile()
	changed.emit()
	return true


## Equips an owned item. Tool skins and perks toggle (a second press takes it
## off); the rest replace the slot. Perks can't change mid-heist (#231).
func equip(id: String) -> bool:
	var d := Unlocks.get_def(id)
	if d.is_empty() or not id in data.owned:
		return false
	if d.kind == "perk":
		if _heist_running():
			return false
		data.equipped.perk = "" if data.equipped.get("perk", "") == id else id
		save_profile()
		changed.emit()
		return true
	if d.kind == "tool_skin":
		var skins: Array = data.equipped.get("tool_skins", [])
		if id in skins:
			skins.erase(id)  # unequip
		else:
			for other in skins.duplicate():  # one skin per tool
				if Unlocks.get_def(other).get("look", {}).get("tool", "") == d.look.tool:
					skins.erase(other)
			skins.append(id)
		data.equipped.tool_skins = skins
	else:
		data.equipped[d.kind] = id
	save_profile()
	changed.emit()
	return true


## A heist is under way (not staging): perks are locked in.
func _heist_running() -> bool:
	if not is_inside_tree():
		return false
	var h := get_tree().get_first_node_in_group("heist")
	return h != null and h.has_method("is_active") and h.is_active()


func is_equipped(id: String) -> bool:
	var d := Unlocks.get_def(id)
	if d.is_empty():
		return false
	if d.kind == "tool_skin":
		return id in data.equipped.get("tool_skins", [])
	return data.equipped.get(d.kind, "") == id


## One-off rewards for finishing the tutorial (#153): the Graduate mask and XP.
const TUTORIAL_XP := 500


## Finishing tutorial part `part` (1 or 2). Rewards only the first time each
## part is finished, so it can't be farmed. Returns true if anything was granted.
func complete_tutorial(part: int) -> bool:
	if part <= int(data.get("tutorial_done", 0)):
		return false
	data.tutorial_done = part
	data.xp = int(data.xp) + TUTORIAL_XP
	if part == 1 and not "mask_graduate" in data.owned:
		data.owned.append("mask_graduate")
	save_profile()
	changed.emit()
	return true


## Advanced training (#232) finished: tutorial XP once. Separate from the
## tutorial's parts, so playing it first doesn't skip Part 1's reward.
func complete_advanced() -> bool:
	if data.get("advanced_done", false):
		return false
	data.advanced_done = true
	data.xp = int(data.xp) + TUTORIAL_XP
	save_profile()
	changed.emit()
	return true


## Remember that the first-launch question was asked.
func mark_tutorial_prompted() -> void:
	data.tutorial_prompted = true
	save_profile()


## The local player's crew rank.
func rank() -> int:
	return Progression.rank_for(int(data.get("xp", 0)))


## Loads `p` (a missing file means a fresh, unsaved profile).
func load_profile(p := DEFAULT_PATH) -> void:
	path = p
	warning = ""
	if not FileAccess.file_exists(path):
		data = fresh()
		changed.emit()
		return
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()  # an instance: a bad file is an error code, not a logged engine error
	var parsed = json.data if json.parse(text) == OK else null
	if typeof(parsed) != TYPE_DICTIONARY:
		_quarantine()
		data = fresh()
		save_profile()
	else:
		data = migrate(parsed)
	changed.emit()


## Writes the profile (atomically). Returns false if it couldn't.
func save_profile() -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Profile: can't write %s" % tmp)
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	if err != OK:
		# Some filesystems won't rename over an existing file: remove it first.
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		err = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	return err == OK


func _quarantine() -> void:
	var aside := path.get_basename() + ".corrupt-%d.json" % int(Time.get_unix_time_from_system())
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(aside))
	warning = tr("Your profile couldn't be read, so a fresh one was started. The old file was kept as %s.") % aside.get_file()
	push_warning("Profile: " + warning)
