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
## The saboteur gets no pool objective: their goal is the police clock, plus the
## suggested tasks in sabotage_tasks.gd.
##
## Objectives are written against what the M2 bank can observe: vault, security
## panel, loot bags, cash drawers, alarm, guards catching/freeing, van escape.

enum Type { LOYAL, CHAOS }

## A heist has a saboteur only with at least this many players.
const MIN_PLAYERS_FOR_SABOTEUR := 3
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
	# Chaos (yellow): harmless-ish trouble, and cover for the saboteur.
	"alarm_raiser": {"type": Type.CHAOS, "text": "Be the one who sets off the alarm.", "payout": 2500, "token": true},
	"heavy_lifter": {"type": Type.CHAOS, "text": "Secure the most valuable loot bag yourself.", "payout": 2500, "token": true},
	"drawer_thief": {"type": Type.CHAOS, "text": "Grab both cash drawers in the office.", "payout": 2000, "token": true},
	"case_smasher": {"type": Type.CHAOS, "text": "Smash a display case.", "payout": 2000, "token": true},
	"jailbreak": {"type": Type.CHAOS, "text": "Get caught by a guard, then get freed by a teammate.", "payout": 3000, "token": true},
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
## Exactly one saboteur with 3+ players (none with 1-2); every other player gets
## one objective, never the same one twice. Deterministic for a given player list
## and RNG seed. `allowed`: the level's objective ids (empty = the whole pool).
static func deal(player_ids: Array[int], rng: RandomNumberGenerator, allowed: Array[String] = []) -> Dictionary:
	var saboteur := -1
	if player_ids.size() >= MIN_PLAYERS_FOR_SABOTEUR:
		saboteur = player_ids[rng.randi_range(0, player_ids.size() - 1)]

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
