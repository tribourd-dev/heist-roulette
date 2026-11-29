class_name Objectives
extends RefCounted
## The Roulette's objective pool and the pre-heist draw (design §4).
##
## Pure data + logic: no scenes, no networking. The host calls draw() and sends
## each player only their own objective id (#10); the tracker (#11) decides
## success per id; the Reveal (#13) shows text/type/payout via get_def().
##
## Objectives are written against what the M2 bank can observe: vault, security
## panel, loot bags, cash drawers, alarm, guards catching/freeing, van escape.

enum Type { LOYAL, CHAOS, SABOTEUR }

## Chance that a game (2+ players) has a Saboteur. Otherwise nobody is one, which
## keeps the crew guessing. Never more than one.
const SABOTEUR_CHANCE := 0.6
## Relative odds for everyone who isn't the Saboteur: 2:1 gives the design's ~60/30 split.
const LOYAL_WEIGHT := 2.0
const CHAOS_WEIGHT := 1.0

## id -> {type, text, payout ($ bonus), token (cosmetic token on success)}
const POOL := {
	# Loyal (green): help the crew.
	"vault_cracker": {"type": Type.LOYAL, "text": "Crack the vault yourself.", "payout": 2000, "token": false},
	"bag_runner": {"type": Type.LOYAL, "text": "Secure 2 loot bags in the van yourself.", "payout": 2000, "token": false},
	"ghost": {"type": Type.LOYAL, "text": "Escape without the alarm ever going off.", "payout": 2500, "token": false},
	"panel_pro": {"type": Type.LOYAL, "text": "Disable the security cameras yourself.", "payout": 1500, "token": false},
	"no_one_left": {"type": Type.LOYAL, "text": "The whole crew escapes: nobody caught or left behind.", "payout": 2000, "token": false},
	# Chaos (yellow): harmless-ish trouble.
	"alarm_raiser": {"type": Type.CHAOS, "text": "Be the one who sets off the alarm.", "payout": 2500, "token": true},
	"heavy_lifter": {"type": Type.CHAOS, "text": "Secure the most valuable loot bag yourself.", "payout": 2500, "token": true},
	"drawer_thief": {"type": Type.CHAOS, "text": "Grab both cash drawers in the office.", "payout": 2000, "token": true},
	"jailbreak": {"type": Type.CHAOS, "text": "Get caught by a guard, then get freed by a teammate.", "payout": 3000, "token": true},
	# Saboteur (red): betray the crew. Pays only if not voted out (#12).
	"short_change": {"type": Type.SABOTEUR, "text": "Make sure the crew escapes with less than $10,000.", "payout": 8000, "token": false},
	"busted": {"type": Type.SABOTEUR, "text": "Make sure the heist fails.", "payout": 8000, "token": false},
	"vault_stays_shut": {"type": Type.SABOTEUR, "text": "Make sure the vault is never cracked.", "payout": 8000, "token": false},
}


## The definition for an objective id, or {} if unknown.
static func get_def(id: String) -> Dictionary:
	return POOL.get(id, {})


## All objective ids of one type, in pool order.
static func ids_of_type(type: Type) -> Array[String]:
	var ids: Array[String] = []
	for id: String in POOL:
		if POOL[id].type == type:
			ids.append(id)
	return ids


## Draws one objective per player: peer id -> objective id. No objective is given
## twice in a game, and at most one player (never a solo player) is the Saboteur.
## Deterministic for a given player list and RNG seed.
static func draw(player_ids: Array[int], rng: RandomNumberGenerator) -> Dictionary:
	var result := {}
	if player_ids.is_empty():
		return result

	var saboteur := -1
	if player_ids.size() >= 2 and rng.randf() < SABOTEUR_CHANCE:
		saboteur = player_ids[rng.randi_range(0, player_ids.size() - 1)]

	var left := {
		Type.LOYAL: ids_of_type(Type.LOYAL),
		Type.CHAOS: ids_of_type(Type.CHAOS),
		Type.SABOTEUR: ids_of_type(Type.SABOTEUR),
	}
	var loyal_odds := LOYAL_WEIGHT / (LOYAL_WEIGHT + CHAOS_WEIGHT)
	for peer in player_ids:
		var type := Type.SABOTEUR
		if peer != saboteur:
			type = Type.LOYAL if rng.randf() < loyal_odds else Type.CHAOS
			if left[type].is_empty():  # only possible with a much larger crew than 4
				type = Type.CHAOS if type == Type.LOYAL else Type.LOYAL
		var options: Array[String] = left[type]
		result[peer] = options.pop_at(rng.randi_range(0, options.size() - 1))
	return result
