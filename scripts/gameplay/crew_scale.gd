class_name CrewScale
extends RefCounted
## Crew-size scaling (#377). A solo heist was close to unwinnable: the loud
## grab was caught on every layout, the flooded engine a second or two from
## leaving, and a lone player caught by a guard has nobody to bonk him off. So
## a smaller crew (counted when the heist starts, Heist.crew_size) gets a
## shorter flooded-engine wait and an easier time wriggling out of a guard's
## grab: fewer taps and a slower cuff. Three or more play exactly as before.
## Pure; the values per crew size are below.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

## Crew size -> [engine wait (s), share of the struggle taps, cuff time multiplier].
const BY_CREW := {
	1: [2.5, 0.625, 1.4],
	2: [4.0, 0.875, 1.12],
}


static func _row(crew: int) -> Array:
	return BY_CREW.get(maxi(crew, 1), [])


## Seconds the van's engine floods for after the alarm.
static func engine_warmup(crew: int) -> float:
	var r := _row(crew)
	return float(r[0]) if not r.is_empty() else HeistScript.ENGINE_WARMUP


## The struggle taps to wriggle out of a guard's grab, from the usual `taps`.
static func taps(crew: int, base: int) -> int:
	var r := _row(crew)
	return maxi(1, roundi(base * float(r[1]))) if not r.is_empty() else base


## Seconds for a guard's cuffs to close, from the usual `seconds`.
static func cuff_time(crew: int, seconds: float) -> float:
	var r := _row(crew)
	return seconds * float(r[2]) if not r.is_empty() else seconds
