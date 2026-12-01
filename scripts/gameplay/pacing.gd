class_name Pacing
extends RefCounted
## A level's pacing overrides (Level.pacing(); the Grand Bank, spec section 4,
## "The alarm, the police and the assault" and "The score line and payouts").
## Pure lookups with the existing numbers as fallbacks, so a level that
## overrides nothing (every small map) plays exactly as before.


## The tier's value of `key` ("police", "assault"): the level's override, else
## Difficulty's.
static func tier_value(pacing: Dictionary, key: String, tier: String) -> float:
	var over: Dictionary = pacing.get(key, {})
	if over.has(tier):
		return float(over[tier])
	return float(Difficulty.value(tier, key))


## A plain override (`key` in pacing), else `fallback`.
static func value(pacing: Dictionary, key: String, fallback: float) -> float:
	return float(pacing.get(key, fallback))


## The fixed score line for a crew of `crew` players, or -1 for none (the
## usual share of the loot). The largest crew size listed covers bigger crews.
static func score_line(pacing: Dictionary, crew: int) -> int:
	var table: Dictionary = pacing.get("score_line", {})
	if table.is_empty():
		return -1
	var best := -1
	var best_n := -1
	for n in table:
		var k := int(n)
		if k <= maxi(crew, 1) and k > best_n:
			best_n = k
			best = int(table[n])
	if best < 0:  # smaller than every size listed: the smallest
		var lo := 1 << 30
		for n in table:
			if int(n) < lo:
				lo = int(n)
				best = int(table[n])
	return best
