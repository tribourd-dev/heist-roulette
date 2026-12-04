class_name Objectives
extends RefCounted
## The crew objective pool and the pre-heist deal (design §4, saboteur spec).
##
## Pure data + logic: no scenes, no networking. On heist start the host calls
## deal(): it picks the saboteur (exactly one with 3+ players, none with 1-2) and
## gives every other player one secret Loyal or Chaos objective. Roles (#18)
## sends each player only their own part; the tracker (#11) decides success per
## objective id; the Reveal (#23) shows text/type/payout via get_def().
##
## The saboteur gets no pool objective: their goal is that the crew doesn't get
## out with the score (heist.gd decide_winner), plus the suggested tasks in
## sabotage_tasks.gd and the levers in saboteur_levers.gd.
##
## Objectives are written against what the M2 bank can observe: vault, security
## panel, loot bags, cash drawers, alarm, guards catching/freeing, van escape.

enum Type { LOYAL, CHAOS }

## A heist has a saboteur only with at least this many players.
const MIN_PLAYERS_FOR_SABOTEUR := 2  # a duo too (#378): one of you might be it
## With enough players for one, the chance there's no saboteur at all: the crew
## can never be sure one is there, so every accusation is a gamble.
const NO_SABOTEUR_CHANCE := 0.2
## With exactly two players, nobody is the saboteur this often (#378): the doubt
## carries a duo ("was that an accident?"), and a duo traitor is exposed fast.
const DUO_NO_SABOTEUR_CHANCE := 0.5
## Relative odds for each crew member: 2:1 gives the design's ~60/30 split.
const LOYAL_WEIGHT := 2.0
const CHAOS_WEIGHT := 1.0

## id -> {type, text, payout ($ bonus), token (cosmetic token on success)}
const POOL := {
	# Loyal (green): help the crew.
	"vault_cracker": {"type": Type.LOYAL, "text": "Crack the vault yourself.", "payout": 2000, "token": false},
	"bag_runner": {"type": Type.LOYAL, "text": "Secure 2 loot bags in the van yourself.", "payout": 2000, "token": false},
	"ghost": {"type": Type.LOYAL, "text": "Escape without the alarm ever going off.", "payout": 2500, "token": false},
	"panel_pro": {"type": Type.LOYAL, "text": "Disable the security cameras yourself.", "payout": 1500, "token": false},
	"jewel_runner": {"type": Type.LOYAL, "text": "Secure 3 jewelry bags in the van yourself.", "payout": 2000, "token": false},
	"no_one_left": {"type": Type.LOYAL, "text": "The whole crew escapes: nobody caught or left behind.", "payout": 2000, "token": false},
	# M9 (content complete spec):
	"quiet_entry": {"type": Type.LOYAL, "text": "Open a locked door or gate without making noise.", "payout": 1500, "token": false},
	"tool_master": {"type": Type.LOYAL, "text": "Use 3 different tools during the heist.", "payout": 2500, "token": false},
	"hostage_taker": {"type": Type.LOYAL, "text": "Tie up 2 civilians.", "payout": 2000, "token": false},
	"negotiator": {"type": Type.LOYAL, "text": "Buy the crew police time with a hostage you tied.", "payout": 2000, "token": false},
	"packer": {"type": Type.LOYAL, "text": "Secure 3 bags of any kind in the van yourself.", "payout": 2500, "token": false},
	"big_score": {"type": Type.LOYAL, "text": "The crew secures at least $30,000.", "payout": 3000, "token": false},
	"safecracker": {"type": Type.LOYAL, "text": "Open the safe or the loaded truck yourself.", "payout": 2000, "token": false},
	"card_shark": {"type": Type.LOYAL, "text": "Clone a keycard and open a door with it yourself.", "payout": 2500, "token": false},
	"dispatcher": {"type": Type.LOYAL, "text": "Read the dispatch board.", "payout": 1000, "token": false},
	# Takedowns and pay phones (#193):
	"silent_pro": {"type": Type.LOYAL, "text": "Take down 2 people silently.", "payout": 2000, "token": false},
	"line_cutter": {"type": Type.LOYAL, "text": "Cut the phone line before anyone calls.", "payout": 1500, "token": false},
	# Weapons (#198):
	"crowd_control": {"type": Type.LOYAL, "text": "Hold up 3 people.", "payout": 2000, "token": false},
	"zapper": {"type": Type.LOYAL, "text": "Tase a guard who's chasing the crew.", "payout": 2000, "token": false},
	# Robbery extras (#203-#207):
	"deal_maker": {"type": Type.LOYAL, "text": "Release a hostage the negotiator asked for.", "payout": 2000, "token": false},
	"pickpocket": {"type": Type.LOYAL, "text": "Find the phone on a hostage.", "payout": 1500, "token": false},
	"tape_thief": {"type": Type.LOYAL, "text": "Take the security tapes.", "payout": 1500, "token": false},
	# Chaos (yellow): harmless-ish trouble, and cover for the saboteur.
	"alarm_raiser": {"type": Type.CHAOS, "text": "Be the one who sets off the alarm.", "payout": 2500, "token": true},
	"heavy_lifter": {"type": Type.CHAOS, "text": "Secure the most valuable loot bag yourself.", "payout": 2500, "token": true},
	"drawer_thief": {"type": Type.CHAOS, "text": "Grab both cash drawers in the office.", "payout": 2000, "token": true},
	"case_smasher": {"type": Type.CHAOS, "text": "Smash a display case.", "payout": 2000, "token": true},
	"jailbreak": {"type": Type.CHAOS, "text": "Get caught by a guard, then get freed by a teammate.", "payout": 3000, "token": true},
	# M9 (content complete spec):
	"loudmouth": {"type": Type.CHAOS, "text": "Break something open the loud way.", "payout": 1500, "token": true},
	"butterfingers": {"type": Type.CHAOS, "text": "Throw a bag of loot.", "payout": 1500, "token": true},
	"smoke_show": {"type": Type.CHAOS, "text": "Use a smoke grenade.", "payout": 1500, "token": true},
	"movie_star": {"type": Type.CHAOS, "text": "Escape with your face still on the security tapes.", "payout": 1500, "token": true},
	"freed_hostage": {"type": Type.CHAOS, "text": "Untie a hostage.", "payout": 2000, "token": true},
	"hands_full": {"type": Type.CHAOS, "text": "Take something out of a teammate's hands.", "payout": 2000, "token": true},
	"getaway_driver": {"type": Type.CHAOS, "text": "Be the one who drives off in the van.", "payout": 2000, "token": true},
	"lights_out": {"type": Type.CHAOS, "text": "Black out a camera with the EMP or the jammer.", "payout": 1500, "token": true},
	"crowd_pleaser": {"type": Type.CHAOS, "text": "Get noticed by a civilian, but never reported.", "payout": 2500, "token": true},
	"wrong_truck": {"type": Type.CHAOS, "text": "Open a truck with nothing in it.", "payout": 1500, "token": true},
	"brawler": {"type": Type.CHAOS, "text": "Take someone down the loud way.", "payout": 1500, "token": true},
	"trigger_happy": {"type": Type.CHAOS, "text": "Fire a warning shot.", "payout": 1500, "token": true},
	# The Informant (#513): a reason to be seen on a pay phone (and to repair one).
	"call_home": {"type": Type.CHAOS, "text": "Call your mum from a pay phone: you promised.", "payout": 1500, "token": true},
}


## The definition for an objective id, or {} if unknown.
static func get_def(id: String) -> Dictionary:
	return POOL.get(id, {})


## All objective ids of one type, in pool order.
## Only ids in `allowed` count, unless it's empty (the level's objective_ids()).
static func ids_of_type(type: Type, allowed: Array[String] = []) -> Array[String]:
	var ids: Array[String] = []
	for id: String in POOL:
		if POOL[id].type == type and (allowed.is_empty() or id in allowed):
			ids.append(id)
	return ids


## Deals a heist: {"saboteur": peer id or -1, "objectives": {peer id: objective id}}.
## With 2+ players one saboteur, except with `no_saboteur_chance` none at all
## (DUO_NO_SABOTEUR_CHANCE with exactly 2, unless a chance is passed; none solo); every other player gets one objective, never the same one
## twice. Deterministic for a given player list and RNG seed. `allowed`: the
## level's objective ids (empty = the whole pool).
static func deal(player_ids: Array[int], rng: RandomNumberGenerator, allowed: Array[String] = [],
		no_saboteur_chance := NO_SABOTEUR_CHANCE) -> Dictionary:
	var saboteur := -1
	if player_ids.size() >= MIN_PLAYERS_FOR_SABOTEUR:
		saboteur = player_ids[rng.randi_range(0, player_ids.size() - 1)]
		var chance := DUO_NO_SABOTEUR_CHANCE if player_ids.size() == 2 and no_saboteur_chance == NO_SABOTEUR_CHANCE \
			else no_saboteur_chance
		if rng.randf() < chance:
			saboteur = -1  # nobody: the doubt is the point

	var left := {Type.LOYAL: ids_of_type(Type.LOYAL, allowed), Type.CHAOS: ids_of_type(Type.CHAOS, allowed)}
	var loyal_odds := LOYAL_WEIGHT / (LOYAL_WEIGHT + CHAOS_WEIGHT)
	var objectives := {}
	for peer in player_ids:
		if peer == saboteur:
			continue
		var type := Type.LOYAL if rng.randf() < loyal_odds else Type.CHAOS
		if left[type].is_empty():  # only possible with a much larger crew than 4
			type = Type.CHAOS if type == Type.LOYAL else Type.LOYAL
		var options: Array[String] = left[type]
		objectives[peer] = options.pop_at(rng.randi_range(0, options.size() - 1))
	return {"saboteur": saboteur, "objectives": objectives}
