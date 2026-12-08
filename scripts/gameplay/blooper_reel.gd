class_name BlooperReel
extends Node
## The blooper reel and the crew awards on the results screen: every heist,
## failures included, ends on a short retelling of what happened and one silly
## title per player.
##
## Host only: it listens to the level's `heist_event`s and keeps plain facts
## (who threw, dropped, got nabbed or cuffed, tripped the alarm and when). At heist end
## Roles asks build_for() and puts the result in the reveal it broadcasts, so
## every player sees the same reel, and never before the saboteur is named.
##
## The rules are pure functions (record → candidates → pick_lines / awards), so
## tests run them on recorded event lists.
##
## The saboteur: awards never use who the saboteur is, nor anything only the
## saboteur can do (SABOTEUR_ONLY). The reel's lines may name a stalled van or
## a tip-off: they travel with the reveal, which names the saboteur anyway.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")

## The reel is 3 to 5 lines, each at most LINE_MAX characters in English.
const MIN_LINES := 3
const MAX_LINES := 5
const LINE_MAX := 60
## Names are cut to this many characters in a reel line (Steam names run to 32).
const NAME_MAX := 12
## Variety: each line a player already has in the reel costs their next one this much.
const SAME_PLAYER_PENALTY := 3.0
## Being cuffed for less than this isn't worth a line (s).
const CUFFED_WORTH := 20.0
## An alarm this early is worth more (s).
const EARLY_ALARM := 30.0

## Event kind -> [[counter, the data key holding the peer id], ...].
const COUNTS := {
	"bag_thrown": [["thrown", "by"]],
	"bag_dropped": [["bag_drops", "by"]],
	"tool_dropped": [["tool_drops", "by"]],
	"bag_grabbed": [["grabbed", "by"]],
	"bag_secured": [["secured", "by"]],
	"bag_taken": [["took", "by"]],
	"prop_knocked": [["knocked", "by"]],
	"caught": [["caught", "id"]],
	# Guards grab, then cuff (guard_catch.gd).
	"nabbed": [["nabbed", "id"]],
	"wriggled_free": [["wriggles", "id"]],
	"guard_bonked": [["bonks", "by"]],
	# Bonk and tumble (#335): thrown things hit whoever they reach.
	"guard_staggered": [["staggers", "by"]],
	"civilian_bonked": [["tumbles", "by"]],
	"teammate_bonked": [["team_bonks", "by"], ["bonked", "id"]],
	# Double bonks (#417): a second bonk in 3 s knocks them flat.
	"guard_flattened": [["flattens", "by"]],
	"civilian_flattened": [["flattens", "by"]],
	"teammate_flattened": [["team_bonks", "by"], ["bonked", "id"]],
	"freed": [["freed", "id"], ["rescues", "by"]],
	"takedown": [["takedowns", "by"]],
	"tased": [["tased", "by"]],
	"warning_shot": [["shots", "by"]],
	"held_up": [["holdups", "by"]],
	"hostage_tied": [["tied", "by"]],
	"civilian_grabbed": [["grabs", "by"]],
	"door_broken": [["doors", "by"]],
	"gate_forced": [["forced", "by"]],
	"keycard_door_forced": [["forced", "by"]],
	"skylight_smashed": [["forced", "by"]],
	"case_smashed": [["forced", "by"]],
	"lasers_tripped": [["lasers", "by"]],
	"drill_jammed": [["jams", "by"]],
	"vault_cracked": [["cracked", "by"]],
	"safe_drilled": [["cracked", "by"]],
	"cameras_disabled": [["helped", "by"]],
	"door_picked": [["helped", "by"]],
	"gate_cut": [["helped", "by"]],
	"keycard_cloned": [["helped", "by"]],
	"van_restarted": [["helped", "by"]],
	"job_done": [["helped", "by"]],
	"tapes_taken": [["tapes", "by"]],
	"witnessed": [["seen", "on"]],
	"camera_warning": [["seen", "on"]],
	"face_taped": [["seen", "id"], ["taped", "id"]],
	"civilian_reported": [["seen", "on"]],
	"police_called": [["called_on", "on"]],
	# The Founder's Statue (#342).
	"statue_clang": [["statue_clangs", "by"]],
	"statue_crashed": [["statue_crashes", "by"]],
	"statue_steadied": [["statue_steadies", "by"]],
	"tripped": [["trips", "by"]],  # slip and trip (#337)
	# A lemon tool each run (#336).
	"lemon_snapped": [["snapped", "by"]],
	"laptop_smacked": [["smacks", "by"]],
	"lemon_squeak": [["squeaks", "by"]],
	"cart_joined": [["cart_helps", "by"]],  # the gold cart (#339)
	"cart_lurched": [["cart_lurches", "by"]],
	"lemon_swapped": [["swaps", "by"]],  # the saboteur's slapstick (#341)
	"bag_rigged": [["rigs", "by"]],
	"bag_burst": [["bursts", "by"], ["rigs_popped", "rigged_by"]],
	"van_stalled": [["stalls", "by"]],
	"phone_repaired": [["phone_fixes", "by"]],  # the Informant (#517)
	# The Grand Bank's set pieces (stage 4, #354).
	"door_jammed": [["door_jams", "by"]],
	"door_flung": [["flings", "by"], ["flung", "id"]],
	"tube_sent": [["tubes", "by"]],
	"tube_wrong_room": [["tube_misses", "by"]],
	"polisher_runaway": [["runaways", "by"]],
	"slipped": [["slips", "by"]],
	"conveyor_rode": [["rides", "by"]],
	"conveyor_reversed": [["reversals", "by"]],
	"door_bonk": [["door_bonked", "id"]],
	"chandelier_fell": [["chandeliers", "by"]],
	"box_opened": [["boxes", "by"]],
	"wheel_solo": [["wheel_solos", "by"]],
	"clock_wound": [["clocks", "by"]],
	"freezer_friend": [["freezes", "by"], ["frozen", "id"]],
	"freezer_guard": [["guards_frozen", "by"]],
	"sign_edited": [["letters", "by"]],
	"sell_bell": [["sell_bells", "by"]],
	"stampede_bowled": [["stampedes_bowled", "by"]],
	"hoist_stolen": [["hoists", "by"]],
	"detector_beep": [["beeps", "by"]],
	"atm_thumped": [["thumps", "by"]],
	"piano_played": [["piano", "by"]],
	"laundry_hid": [["laundry", "by"]],
}
## Counters only the saboteur can earn: no award may read them.
const SABOTEUR_ONLY: Array[String] = ["stalls", "florist_calls", "swaps", "rigs", "rigs_popped"]
## Counters that mean a player did something (for Bystander and Ghost).
const ACTIVE: Array[String] = ["thrown", "grabbed", "phone_fixes", "home_calls", "secured", "took", "rescues", "takedowns", "tased", "shots",
	"holdups", "tied", "grabs", "doors", "forced", "cracked", "helped", "tapes", "tools", "bonks", "wriggles", "staggers", "tumbles", "team_bonks", "flattens",
	"statue_steadies", "statue_clangs", "statue_crashes", "cart_helps", "tubes", "rides", "chandeliers", "boxes", "clocks",
	"guards_frozen", "letters", "sell_bells"]

## Awards, rarest first: each goes to its best scorer who has no title yet.
const AWARDS: Array[Dictionary] = [
	{"id": "escape_artist", "title": "Escape Artist"},
	{"id": "jailbird", "title": "Jailbird"},
	{"id": "loudest", "title": "Loudest"},
	{"id": "butterfingers", "title": "Butterfingers"},
	{"id": "muscle", "title": "The Muscle"},
	{"id": "pack_mule", "title": "Pack Mule"},
	{"id": "helpful", "title": "Suspiciously Helpful"},
	{"id": "ghost", "title": "Ghost"},
]
## For players no award fits: those who did something, then those who didn't.
const SPARE_ACTIVE: Array[Dictionary] = [{"title": "Team Player"}, {"title": "Extra Pair of Hands"}]
const SPARE_IDLE: Array[Dictionary] = [{"title": "Bystander"}, {"title": "Lookout"}, {"title": "Moral Support"},
	{"title": "Along for the Ride"}]

var _facts := new_facts()
var _level: Node


func _ready() -> void:
	add_to_group("blooper_reel")
	_attach.call_deferred()


func _attach() -> void:
	_level = get_tree().get_first_node_in_group("heist")
	if _level:
		_level.heist_started.connect(func() -> void: _facts = new_facts())
		_level.heist_event.connect(_on_heist_event)


func _on_heist_event(kind: String, data: Dictionary) -> void:
	if multiplayer.is_server() and _level != null:
		record(_facts, kind, data, float(_level.heist_seconds))


## Host: this heist's facts so far (read-only; the crew photo uses them, #424).
func facts() -> Dictionary:
	return _facts


## Host, at heist end (Roles calls it with the heist's outcome): the reel and
## the awards for the reveal: {"lines": [packed text], "awards": {peer: title}}.
func build_for(outcome: Dictionary) -> Dictionary:
	if _level == null:
		return {}
	var players: Array = []
	for p in _level.get_players():
		var id: int = p.name.to_int()
		players.append({"id": id, "name": PlayerScript.name_for(id)})
	var left := 0
	for b in _level.get_bags():
		if not b.secured and b.get("kind") != "statue":  # the statue left behind has its own line (#342)
			left += int(b.value)
	var has_drill := false
	for t in _level.get_tools():
		has_drill = has_drill or t.tool_id == "drill"
	var out := build(_facts, {
		"players": players, "duration": float(_level.heist_seconds), "cash": int(_level.cash), "left": left,
		"escaped_ids": Array(outcome.get("escaped_ids", [])), "cuffed_ids": Array(_level.cuffed_ids),
		"has_drill": has_drill,
	})
	if Network.dev_log_positions:
		for l: String in out.lines:
			print("[reel] ", I18n.show(l))
		for id: int in out.awards:
			print("[reel] award %d: %s" % [id, out.awards[id]])
	return out


# --- Pure (unit-tested) ------------------------------------------------------------

static func new_facts() -> Dictionary:
	return {
		"n": {},            # peer -> {counter: count}
		"alarm_at": -1.0,   # seconds into the heist; -1 = it never rang
		"alarm_by": 0,      # who set it off (0 = nobody in particular)
		"cuffed_at": {},    # peer -> when they were cuffed (still cuffed)
		"cuffed_s": {},     # peer -> seconds spent cuffed and since freed
		"carried": {},      # peer -> $ of loot they secured
		"took_from": [],    # [by, from], the first bag taken off a teammate
		"tools": [],        # tool ids someone picked up
		"screams": 0,
		"assault": false,
		"stagger_what": {},  # peer -> what they first bonked a guard with (#335)
		"team_bonk": [],     # [by, id, dropped], the first teammate bonk (#335)
		"statue": {},        # the Founder's Statue (#342): {what: {peer: first thing clanged}, by, dents, touched}
		"junk": [],          # Grand Bank deposit boxes (#354): [by, what], the first junk found
		"sign": "",          # Grand Bank roof sign (#354): what it says now, if anyone edited it
	}


## Add one heist_event, `t` seconds into the heist, to the facts.
static func record(f: Dictionary, kind: String, data: Dictionary, t: float) -> void:
	for c: Array in COUNTS.get(kind, []):
		var peer := int(data.get(c[1], 0))
		if kind == "freed" and c[0] == "rescues" and peer == int(data.get("id", 0)):
			continue  # getting yourself out isn't a rescue
		_bump(f, peer, c[0])
	match kind:
		"alarm_raised":
			if f.alarm_at < 0.0:
				f.alarm_at = t
				f.alarm_by = int(data.get("by", 0))
		"caught":
			f.cuffed_at[int(data.get("id", 0))] = t
		"freed":
			_close_cuffs(f, int(data.get("id", 0)), t)
		"bag_secured":
			var by := int(data.get("by", 0))
			if data.get("kind", "") != "statue":  # the statue gets its own line (#342)
				f.carried[by] = int(f.carried.get(by, 0)) + int(data.get("value", 0))
		"phone_call":  # the informant's call or a call home (#517)
			_bump(f, int(data.get("by", 0)), "florist_calls" if data.get("kind", "") == "contact" else "home_calls")
		"bag_taken":
			if f.took_from.is_empty() and int(data.get("from", 0)) != 0:
				f.took_from = [int(data.get("by", 0)), int(data.get("from", 0))]
		"tool_picked":
			_bump(f, int(data.get("by", 0)), "tools")
			if not data.get("tool", "") in f.tools:
				f.tools.append(data.get("tool", ""))
		"civilian_screamed":
			f.screams += 1
		"guard_staggered":
			var sw: Dictionary = f.get("stagger_what", {})
			if not sw.has(int(data.get("by", 0))):
				sw[int(data.get("by", 0))] = str(data.get("what", ""))
			f["stagger_what"] = sw
		"knocked_down":  # two crewmates sprinting into each other (#417): the first pair
			if data.get("cause", "") == "sprint" and f.get("sprint_crash", []).is_empty():
				f["sprint_crash"] = [int(data.get("by", 0)), str(data.get("who", "")).to_int()]
		"teammate_bonked":
			if f.get("team_bonk", []).is_empty():
				f["team_bonk"] = [int(data.get("by", 0)), int(data.get("id", 0)), bool(data.get("dropped", false))]
		"assault_started":
			f.assault = true
		"box_opened":
			if data.get("what", "") == "junk" and f.get("junk", []).is_empty():
				f["junk"] = [int(data.get("by", 0)), str(data.get("junk", ""))]
		"sign_edited":
			f["sign"] = str(data.get("reads", ""))
		"bag_grabbed":
			if data.get("kind", "") == "statue":  # picked up counts as touched (#342)
				var sg: Dictionary = f.get("statue", {})
				sg["touched"] = true
				f["statue"] = sg
		"statue_clang", "statue_crashed", "statue_steadied", "statue_secured":
			var st: Dictionary = f.get("statue", {})
			st["touched"] = true
			if kind == "statue_clang":
				var what: Dictionary = st.get("what", {})
				var who := int(data.get("by", 0))
				if not what.has(who):
					what[who] = str(data.get("what", ""))
				elif what[who] != str(data.get("what", "")):
					what[who] = ""  # different things: "Twice" would name the wrong one
				st["what"] = what
			elif kind == "statue_secured":
				st["by"] = int(data.get("by", 0))
				st["dents"] = int(data.get("dents", 0))
			f["statue"] = st


## The reel and the awards. ctx: players [{id, name}], duration (s), cash,
## left ($ of loot not secured), escaped_ids, cuffed_ids, has_drill.
static func build(f: Dictionary, ctx: Dictionary) -> Dictionary:
	return {"lines": pick_lines(candidates(f, ctx)), "awards": awards(f, ctx)}


## Every line this heist could tell: [{score, by, text}], `by` 0 for the crew.
## Rare and consequential moments score high; the always-true fillers score low,
## so a quiet heist still gets a reel.
static func candidates(f: Dictionary, ctx: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var names := {}
	for p: Dictionary in ctx.get("players", []):
		names[int(p.id)] = short_name(str(p.name))
	var duration := float(ctx.get("duration", 0.0))
	var escaped: Array = ctx.get("escaped_ids", [])
	var cuffed: Array = ctx.get("cuffed_ids", [])

	# The alarm, who set it off and how early.
	if f.alarm_at >= 0.0:
		var early := 2.0 if f.alarm_at < EARLY_ALARM else 0.0
		var secs := str(int(f.alarm_at))
		if names.has(f.alarm_by):
			var who: String = names[f.alarm_by]
			if f.alarm_at < 2.0:
				_add(out, 8.0 + early, f.alarm_by, I18n.pack("%s set off the alarm straight away.", [who]))
			elif f.alarm_at < 60.0:
				_add(out, 8.0 + early, f.alarm_by, I18n.pack("%s set off the alarm %s seconds in.", [who, secs]))
			else:
				_add(out, 8.0, f.alarm_by, I18n.pack("%s set off the alarm %s in.", [who, clock(f.alarm_at)]))
		elif f.alarm_at < 2.0:
			_add(out, 5.0 + early, 0, I18n.pack("The alarm went off straight away."))
		elif f.alarm_at < 60.0:
			_add(out, 5.0 + early, 0, I18n.pack("The alarm went off %s seconds in.", [secs]))
		else:
			_add(out, 5.0, 0, I18n.pack("The alarm went off %s in.", [clock(f.alarm_at)]))
	elif duration > 0.0:
		_add(out, 3.0, 0, I18n.pack("Nobody tripped the alarm."))

	# Cuffs: how often, how long, and who got whom out.
	var c := _top(f, names, "caught")
	if c[1] > 0:
		var freed := int(f.n.get(c[0], {}).get("freed", 0))
		if c[1] == 1 and freed > 0:
			_add(out, 7.0, c[0], I18n.pack("%s got cuffed, and a friend got them out.", [names[c[0]]]))
		elif c[1] == 1:
			_add(out, 6.0, c[0], I18n.pack("%s got cuffed.", [names[c[0]]]))
		elif freed == 1:
			_add(out, 9.0, c[0], I18n.pack("%s got cuffed %s times and freed once.", [names[c[0]], c[1]]))
		elif freed > 1:
			_add(out, 9.0, c[0], I18n.pack("%s got cuffed %s times and freed %s times.", [names[c[0]], c[1], freed]))
		else:
			_add(out, 8.0, c[0], I18n.pack("%s got cuffed %s times.", [names[c[0]], c[1]]))
	elif duration > 0.0:
		_add(out, 2.0, 0, I18n.pack("Nobody got cuffed."))
	if not names.is_empty() and cuffed.size() >= names.size() and names.size() > 1:
		_add(out, 9.0, 0, I18n.pack("The whole crew ended up in cuffs."))
	var longest := 0
	for id: int in names:
		if cuffed_seconds(f, id, duration) > cuffed_seconds(f, longest, duration):
			longest = id
	if cuffed_seconds(f, longest, duration) >= CUFFED_WORTH and longest != c[0]:
		_add(out, 6.0, longest, I18n.pack("%s spent %s in handcuffs.", [names[longest], clock(cuffed_seconds(f, longest, duration))]))
	_counted(out, f, names, "rescues", 6.0, I18n.pack("%s got a teammate out of cuffs."),
		I18n.pack("%s got teammates out of cuffs %s times."))

	# Grabbed by a guard: wriggled free, or a friend threw something.
	_counted(out, f, names, "bonks", 9.0, I18n.pack("%s threw something at a guard. It worked."),
		I18n.pack("%s bonked a guard off a teammate %s times."))
	_bonk_lines(out, f, names)
	var nab := _top(f, names, "nabbed")
	if nab[1] > 0:
		var who: String = names[nab[0]]
		var wriggles := int(f.n.get(nab[0], {}).get("wriggles", 0))
		if nab[1] == 1 and wriggles > 0:
			_add(out, 7.0, nab[0], I18n.pack("%s wriggled out of a guard's arms.", [who]))
		elif nab[1] == 1:
			_add(out, 4.0, nab[0], I18n.pack("%s got grabbed by a guard.", [who]))
		elif wriggles == 1:
			_add(out, 8.5, nab[0], I18n.pack("%s got nabbed %s times and wriggled free once.", [who, nab[1]]))
		elif wriggles > 1:
			_add(out, 9.0, nab[0], I18n.pack("%s got nabbed %s times and wriggled free %s times.", [who, nab[1], wriggles]))
		else:
			_add(out, 6.0, nab[0], I18n.pack("%s got nabbed %s times.", [who, nab[1]]))

	# Loot: thrown, dropped, taken off each other, carried out, left behind.
	_counted(out, f, names, "thrown", 5.0, I18n.pack("%s threw a loot bag."), I18n.pack("%s threw %s loot bags."))
	_counted(out, f, names, "bag_drops", 4.0, I18n.pack("%s dropped the loot."), I18n.pack("%s dropped the loot %s times."))
	if f.took_from.size() == 2 and names.has(f.took_from[0]) and names.has(f.took_from[1]):
		_add(out, 7.0, f.took_from[0], I18n.pack("%s took a loot bag off %s.", [names[f.took_from[0]], names[f.took_from[1]]]))
	var mule := 0
	for id: int in names:
		if int(f.carried.get(id, 0)) > int(f.carried.get(mule, 0)):
			mule = id
	if mule != 0:
		_add(out, 3.0, mule, I18n.pack("%s carried $%s to the van.", [names[mule], HeistScript.money(f.carried[mule])]))
	var left := int(ctx.get("left", 0))
	if left > 0:
		_add(out, 2.5, 0, I18n.pack("The crew left $%s behind.", [HeistScript.money(left)]))
	elif int(ctx.get("cash", 0)) > 0:
		_add(out, 7.0, 0, I18n.pack("The crew cleaned the place out."))

	# Slapstick and noise.
	_counted(out, f, names, "knocked", 5.0, I18n.pack("%s knocked something over."), I18n.pack("%s knocked over %s things."))
	_counted(out, f, names, "cart_lurches", 6.0, I18n.pack("%s couldn't steer the gold cart."),
		I18n.pack("%s made the gold cart lurch %s times."))
	_counted(out, f, names, "cart_helps", 4.0, I18n.pack("%s took the other side of the gold cart."), "")
	_counted(out, f, names, "swaps", 8.0, I18n.pack("%s swapped in a lemon."), "")
	_counted(out, f, names, "bursts", 8.0, I18n.pack("%s threw a bag and it burst into confetti."), "")
	_counted(out, f, names, "rigs_popped", 8.5, I18n.pack("%s rigged a bag with confetti."), "")
	_counted(out, f, names, "trips", 6.0, I18n.pack("%s went sprinting and fell flat."), I18n.pack("%s tripped over things %s times."))
	_counted(out, f, names, "snapped", 7.0, I18n.pack("%s snapped the lemon lockpicks."), "")
	_counted(out, f, names, "smacks", 6.0, I18n.pack("%s fixed the laptop with a slap."), "")
	_counted(out, f, names, "squeaks", 5.0, I18n.pack("%s used the squeaky bolt cutters."),
		I18n.pack("%s used the squeaky bolt cutters %s times."))
	_counted(out, f, names, "lasers", 7.0, I18n.pack("%s walked into the lasers."), I18n.pack("%s walked into the lasers %s times."))
	_counted(out, f, names, "jams", 5.0, I18n.pack("%s jammed the drill."), I18n.pack("%s jammed the drill %s times."))
	_counted(out, f, names, "doors", 4.0, I18n.pack("%s broke a door down."), I18n.pack("%s broke down %s doors."))
	_counted(out, f, names, "shots", 6.0, I18n.pack("%s fired a warning shot."), I18n.pack("%s fired %s warning shots."))
	_counted(out, f, names, "takedowns", 5.0, I18n.pack("%s knocked someone out cold."), I18n.pack("%s knocked %s people out cold."))
	_counted(out, f, names, "tased", 5.0, I18n.pack("%s tased somebody."), I18n.pack("%s tased %s people."))
	_counted(out, f, names, "tied", 4.0, I18n.pack("%s tied somebody up."), I18n.pack("%s tied up %s people."))
	_counted(out, f, names, "called_on", 7.0, I18n.pack("A civilian called the police on %s."),
		I18n.pack("%s had the police called on them %s times."))
	_counted(out, f, names, "taped", 5.0, I18n.pack("A camera got %s's face on tape."), "")
	_counted(out, f, names, "tapes", 6.0, I18n.pack("%s walked off with the security tapes."), "")
	_statue_lines(out, f, names)
	_set_piece_lines(out, f, names)
	if f.screams == 1:
		_add(out, 4.0, 0, I18n.pack("A civilian screamed."))
	elif f.screams > 1:
		_add(out, 4.5, 0, I18n.pack("%s civilians screamed.", [f.screams]))
	if f.assault:
		_add(out, 4.0, 0, I18n.pack("The police stormed the building."))

	# The saboteur's tricks (the reel travels with the reveal).
	_counted(out, f, names, "stalls", 9.0, I18n.pack("%s stalled the van."), I18n.pack("%s stalled the van %s times."))
	_counted(out, f, names, "florist_calls", 9.5, I18n.pack("%s called the florist."), "")
	_counted(out, f, names, "home_calls", 5.0, I18n.pack("%s called their mum, as promised."), "")
	_counted(out, f, names, "phone_fixes", 5.5, I18n.pack("%s fixed the pay phone."), I18n.pack("%s fixed the pay phone %s times."))

	# The ending.
	if not escaped.is_empty():
		for id: int in names:
			if not id in escaped:
				_add(out, 7.0, id, I18n.pack("The van left without %s.", [names[id]]))
				break
	elif duration > 0.0:
		_add(out, 4.0, 0, I18n.pack("Nobody made it out."))
	if ctx.get("has_drill", false) and not "drill" in f.tools and duration > 0.0:
		_add(out, 3.0, 0, I18n.pack("Nobody touched the drill."))
	_add(out, 1.0, 0, I18n.pack("The whole thing took %s.", [clock(duration)]))
	_add(out, 0.5, 0, I18n.pack("The crew banked $%s.", [HeistScript.money(int(ctx.get("cash", 0)))]))
	return out


## The 3 to 5 lines shown, best first: the highest score each time, where every
## line a player already has costs their next one SAME_PLAYER_PENALTY.
static func pick_lines(cands: Array[Dictionary]) -> PackedStringArray:
	var left := cands.duplicate()
	var used := {}
	var out := PackedStringArray()
	while out.size() < MAX_LINES and not left.is_empty():
		var best := 0
		var best_score := -INF
		for i in left.size():
			var s := float(left[i].score) - SAME_PLAYER_PENALTY * int(used.get(left[i].by, 0))
			if s > best_score:
				best = i
				best_score = s
		var pick: Dictionary = left.pop_at(best)
		if pick.by != 0:
			used[pick.by] = int(used.get(pick.by, 0)) + 1
		out.append(pick.text)
	return out


## peer -> title (English; translate where shown): exactly one each, and all
## different while there are titles left. Never reads the saboteur.
static func awards(f: Dictionary, ctx: Dictionary) -> Dictionary:
	var ids: Array[int] = []
	for p: Dictionary in ctx.get("players", []):
		ids.append(int(p.id))
	ids.sort()
	var duration := float(ctx.get("duration", 0.0))
	var out := {}
	for a: Dictionary in AWARDS:
		var best := 0
		var best_score := 0.0
		for id in ids:
			var s := award_score(a.id, f, id, duration)
			if not out.has(id) and s > best_score:
				best = id
				best_score = s
		if best != 0:
			out[best] = a.title
	# Nobody's best at anything: a spare title, the busiest players first.
	var rest: Array[int] = []
	for id in ids:
		if not out.has(id):
			rest.append(id)
	rest.sort_custom(func(a: int, b: int) -> bool: return activity(f, a) > activity(f, b) or (activity(f, a) == activity(f, b) and a < b))
	var active := SPARE_ACTIVE.duplicate()
	var idle := SPARE_IDLE.duplicate()
	var n := 0
	for id in rest:
		var pool: Array = active if activity(f, id) > 0 and not active.is_empty() else idle
		if pool.is_empty():
			pool = active
		if pool.is_empty():  # more players than titles: start the idle list again
			out[id] = SPARE_IDLE[n % SPARE_IDLE.size()].title
			n += 1
		else:
			out[id] = pool.pop_front().title
	return out


## How well award `id` fits `peer` (0 = not at all).
static func award_score(id: String, f: Dictionary, peer: int, duration: float) -> float:
	var n: Dictionary = f.n.get(peer, {})
	match id:
		"escape_artist":
			return 2.0 * int(n.get("wriggles", 0)) + int(n.get("freed", 0))
		"jailbird":
			return float(n.get("caught", 0)) + cuffed_seconds(f, peer, duration) / 60.0
		"loudest":
			return (3.0 if f.alarm_by == peer else 0.0) + float(int(n.get("doors", 0)) + int(n.get("forced", 0))
				+ int(n.get("shots", 0)) + int(n.get("lasers", 0)) + int(n.get("jams", 0)))
		"butterfingers":
			return float(int(n.get("bag_drops", 0)) + int(n.get("tool_drops", 0)) + int(n.get("knocked", 0))
				+ int(n.get("statue_clangs", 0)) + 2 * int(n.get("statue_crashes", 0))  # the statue (#342)
				+ int(n.get("trips", 0)))  # slip and trip (#337)
		"muscle":
			return float(int(n.get("takedowns", 0)) + int(n.get("tased", 0)) + int(n.get("tied", 0))
				+ int(n.get("holdups", 0)) + int(n.get("grabs", 0)))
		"pack_mule":
			return float(n.get("secured", 0))
		"helpful":
			var s := 2.0 * (int(n.get("rescues", 0)) + int(n.get("bonks", 0))) + int(n.get("cracked", 0)) + int(n.get("helped", 0))
			return s if s >= 2.0 else 0.0
		"ghost":
			var unseen: bool = int(n.get("seen", 0)) + int(n.get("caught", 0)) + int(n.get("nabbed", 0)) \
				+ int(n.get("statue_clangs", 0)) + int(n.get("statue_crashes", 0)) == 0 and f.alarm_by != peer  # a clang is heard
			return 1.0 if unseen and activity(f, peer) > 0 else 0.0
	return 0.0


## How much `peer` did (the ACTIVE counters).
static func activity(f: Dictionary, peer: int) -> int:
	var n: Dictionary = f.n.get(peer, {})
	var total := 0
	for k in ACTIVE:
		total += int(n.get(k, 0))
	return total


## Seconds `peer` spent cuffed, counting a spell that lasted to the end.
static func cuffed_seconds(f: Dictionary, peer: int, duration: float) -> float:
	var s := float(f.cuffed_s.get(peer, 0.0))
	if f.cuffed_at.has(peer):
		s += maxf(0.0, duration - float(f.cuffed_at[peer]))
	return s


## A name short enough for a reel line.
static func short_name(n: String) -> String:
	n = n.strip_edges().replace("\n", " ").replace(I18n.SEP, "").replace("%", "")
	return n if n.length() <= NAME_MAX else n.left(NAME_MAX - 1).strip_edges() + "…"


## "1:05" for 65 seconds.
static func clock(seconds: float) -> String:
	var s := maxi(0, int(seconds))
	return "%d:%02d" % [s / 60, s % 60]


static func _bump(f: Dictionary, peer: int, key: String) -> void:
	if peer == 0:
		return
	var n: Dictionary = f.n.get_or_add(peer, {})
	n[key] = int(n.get(key, 0)) + 1


static func _close_cuffs(f: Dictionary, peer: int, t: float) -> void:
	if f.cuffed_at.has(peer):
		f.cuffed_s[peer] = float(f.cuffed_s.get(peer, 0.0)) + maxf(0.0, t - float(f.cuffed_at[peer]))
		f.cuffed_at.erase(peer)


## [peer, count]: the player (one of `names`) with the most of `key`; ties go
## to the lower id. [0, 0] if nobody has any.
## Bonk and tumble (#335): guards staggered, customers knocked flat, friendly fire.
static func _bonk_lines(out: Array[Dictionary], f: Dictionary, names: Dictionary) -> void:
	var st := _top(f, names, "staggers")
	if st[1] == 1:
		var who: Array = [names[st[0]]]
		var line := I18n.pack("%s bonked a guard.", who)
		match str(f.get("stagger_what", {}).get(st[0], "")):
			"bag":
				line = I18n.pack("%s bonked a guard with a loot bag.", who)
			"tool":
				line = I18n.pack("%s bonked a guard with a tool.", who)
			"prop":
				line = I18n.pack("%s bonked a guard with the furniture.", who)
		_add(out, 6.5, st[0], line)
	elif st[1] > 1:
		_add(out, 6.5 + minf(2.0, 0.5 * (st[1] - 1)), st[0], I18n.pack("%s bonked guards %s times.", [names[st[0]], st[1]]))
	_counted(out, f, names, "tumbles", 6.0, I18n.pack("%s knocked a customer flat with a throw."),
		I18n.pack("%s knocked customers flat %s times."))
	_counted(out, f, names, "flattens", 7.0, I18n.pack("%s bonked someone twice in a row and flattened them."),
		I18n.pack("%s flattened people with double bonks %s times."))
	var crash: Array = f.get("sprint_crash", [])
	if crash.size() == 2 and names.has(crash[0]) and names.has(crash[1]) and crash[0] != crash[1]:
		_add(out, 8.0, crash[0], I18n.pack("%s and %s ran into each other at full sprint.", [names[crash[0]], names[crash[1]]]))
	var tb := _top(f, names, "team_bonks")
	var pair: Array = f.get("team_bonk", [])
	if tb[1] > 1:
		_add(out, 7.5 + minf(2.0, 0.5 * (tb[1] - 1)), tb[0], I18n.pack("%s bonked their own crew %s times.", [names[tb[0]], tb[1]]))
	elif tb[1] == 1 and pair.size() == 3 and names.has(pair[0]) and names.has(pair[1]):
		if pair[2]:
			_add(out, 7.5, pair[0], I18n.pack("%s bonked %s, who dropped everything.", [names[pair[0]], names[pair[1]]]))
		else:
			_add(out, 6.5, pair[0], I18n.pack("%s bonked %s by mistake. Probably.", [names[pair[0]], names[pair[1]]]))


static func _top(f: Dictionary, names: Dictionary, key: String) -> Array[int]:
	var ids := names.keys()
	ids.sort()
	var best: Array[int] = [0, 0]
	for id: int in ids:
		var v := int(f.n.get(id, {}).get(key, 0))
		if v > best[1]:
			best = [id, v]
	return best


static func _add(out: Array[Dictionary], score: float, by: int, text: String) -> void:
	out.append({"score": score, "by": by, "text": text})


## The Founder's Statue (#342): clangs (what was hit), crashes, a steadying
## hand, and whether it reached the van.
static func _statue_lines(out: Array[Dictionary], f: Dictionary, names: Dictionary) -> void:
	var st: Dictionary = f.get("statue", {})
	if st.is_empty():
		return
	var cl := _top(f, names, "statue_clangs")
	if cl[1] > 0:
		var who: String = names[cl[0]]
		var what: String = st.get("what", {}).get(cl[0], "")
		if cl[1] <= 2 and what == "door":
			_add(out, 7.0 + cl[1], cl[0], (I18n.pack("%s clipped the door frame with the statue.", [who]) if cl[1] == 1
				else I18n.pack("%s clipped the door frame with the statue. Twice.", [who])))
		elif cl[1] <= 2 and what == "column":
			_add(out, 7.0 + cl[1], cl[0], (I18n.pack("%s clipped a column with the statue.", [who]) if cl[1] == 1
				else I18n.pack("%s clipped a column with the statue. Twice.", [who])))
		elif cl[1] == 1:
			_add(out, 7.0, cl[0], I18n.pack("%s banged the statue into something.", [who]))
		else:
			_add(out, 9.0, cl[0], I18n.pack("%s banged the statue into things %s times.", [who, cl[1]]))
	_counted(out, f, names, "statue_crashes", 8.0, I18n.pack("%s crashed the statue."), I18n.pack("%s crashed the statue %s times."))
	_counted(out, f, names, "statue_steadies", 5.0, I18n.pack("%s steadied the statue for a friend."),
		I18n.pack("%s steadied the statue %s times."))
	var by := int(st.get("by", 0))
	if st.has("by") and not names.has(by):
		_add(out, 6.0, 0, I18n.pack("The statue made it to the van."))  # whoever did it has left
	elif names.has(by):
		var dents := int(st.get("dents", 0))
		if dents == 0:
			_add(out, 8.0, by, I18n.pack("%s got the statue into the van without a scratch.", [names[by]]))
		elif dents == 1:
			_add(out, 7.0, by, I18n.pack("%s got the statue to the van, dented once.", [names[by]]))
		else:
			_add(out, 7.0, by, I18n.pack("%s got the statue to the van, dented %s times.", [names[by], dents]))
	elif st.get("touched", false):
		_add(out, 6.0, 0, I18n.pack("The crew left the Founder's Statue behind."))


## One line for whoever has the most of `key`: `one` for a single time, `many`
## (name, count) otherwise ("" = `one` whatever the count); a higher count scores a little more.
static func _counted(out: Array[Dictionary], f: Dictionary, names: Dictionary, key: String, score: float,
		one: String, many: String) -> void:
	var top := _top(f, names, key)
	if top[1] == 0:
		return
	var s := score + minf(2.0, 0.5 * (top[1] - 1))
	if top[1] == 1 or many.count("%s") < 2:
		_add(out, s, top[0], I18n.pack(one, [names[top[0]]]))
	else:
		_add(out, s, top[0], I18n.pack(many, [names[top[0]], top[1]]))


## The Grand Bank's set pieces (stage 4, #354): one line each, the rare ones first.
static func _set_piece_lines(out: Array[Dictionary], f: Dictionary, names: Dictionary) -> void:
	_counted(out, f, names, "chandeliers", 9.5, I18n.pack("%s brought the chandelier down."), "")
	_counted(out, f, names, "flung", 8.5, I18n.pack("%s got flung out of the revolving door."),
		I18n.pack("%s got flung out of the revolving door %s times."))
	_counted(out, f, names, "door_jams", 6.0, I18n.pack("%s jammed the revolving door."), I18n.pack("%s jammed the revolving door %s times."))
	_counted(out, f, names, "tube_misses", 7.0, I18n.pack("%s's tube capsule went to the wrong room."), "")
	_counted(out, f, names, "tubes", 4.0, I18n.pack("%s posted loot down the tubes."), I18n.pack("%s posted loot down the tubes %s times."))
	_counted(out, f, names, "runaways", 7.5, I18n.pack("%s let go of the floor polisher."), "")
	_counted(out, f, names, "slips", 7.0, I18n.pack("%s slipped on the wet floor."), I18n.pack("%s slipped on the wet floor %s times."))
	_counted(out, f, names, "rides", 7.0, I18n.pack("%s rode the mail conveyor out."), "")
	_counted(out, f, names, "reversals", 5.0, I18n.pack("%s flipped the mail conveyor."), "")
	_counted(out, f, names, "door_bonked", 7.0, I18n.pack("%s got bonked by the vault door."), "")
	_counted(out, f, names, "wheel_solos", 6.0, I18n.pack("%s turned the vault wheel alone."), "")
	_counted(out, f, names, "clocks", 6.5, I18n.pack("%s wound the master clock forward."), "")
	_counted(out, f, names, "frozen", 8.0, I18n.pack("%s got shut in the freezer."), I18n.pack("%s got shut in the freezer %s times."))
	_counted(out, f, names, "guards_frozen", 7.5, I18n.pack("%s shut a guard in the freezer."), "")
	_counted(out, f, names, "hoists", 6.5, I18n.pack("%s sent the loaded hoist off."), "")
	_counted(out, f, names, "beeps", 5.0, I18n.pack("%s set off the metal detector."), "")
	_counted(out, f, names, "thumps", 4.0, I18n.pack("%s thumped the ATM."), I18n.pack("%s thumped the ATM %s times."))
	_counted(out, f, names, "piano", 4.5, I18n.pack("%s played the grand piano."), "")
	_counted(out, f, names, "laundry", 5.0, I18n.pack("%s hid in a laundry cart."), "")
	_counted(out, f, names, "stampedes_bowled", 8.0, I18n.pack("%s's trader stampede bowled someone over."),
		I18n.pack("%s's trader stampede bowled over %s people."))
	_counted(out, f, names, "sell_bells", 5.5, I18n.pack("%s rang the SELL! bell."), I18n.pack("%s rang the SELL! bell %s times."))
	var junk: Array = f.get("junk", [])
	if junk.size() == 2 and names.has(junk[0]):
		_add(out, 7.5, junk[0], I18n.pack("%s found %s in a deposit box.", [names[junk[0]], junk[1]]))
	if str(f.get("sign", "")) != "":
		_add(out, 8.0, 0, I18n.pack("The sign now says: %s", [f.sign]))
