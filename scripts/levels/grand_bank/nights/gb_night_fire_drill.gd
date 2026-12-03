class_name GBNightFireDrill
extends NightFireDrill
## Grand Bank night: the fire drill, on the Head Office's clock. The small
## bank's drill (NightFireDrill: bare faces blend in anywhere, masks stand out,
## the guards sweep their rounds) at minute 5 (FIRE_AT, give or take
## JITTER s), for DURATION_GB s: the building empties onto the street, and every
## guard is on a stair. Its id stays "fire_drill", so BankNights' crowd rules
## apply unchanged.

const FIRE_AT := 300.0
const JITTER := 20.0
const DURATION_GB := 90.0


func brief() -> String:
	return tr("TONIGHT: a fire drill at minute 5 — the building empties, bare faces walk anywhere, masks stand out")


func duration() -> float:
	return DURATION_GB


func start(rng: RandomNumberGenerator) -> void:
	fire_at = FIRE_AT + rng.randf_range(-JITTER, JITTER)
	print("[night] fire drill due %d s in" % int(fire_at))
