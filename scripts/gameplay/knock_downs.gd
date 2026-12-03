class_name KnockDowns
extends RefCounted
## Knock-downs (#416, spec docs/superpowers/specs/2026-12-03-ko-ragdoll-design.md,
## "Part 3"): a hard hit knocks a conscious character flat for a moment. They go
## limp (LimpBodies) on a short timer, then get up and carry on, keeping what
## they knew. Not a knock-out. Pure rules; KnockDownWatch applies them on the host.

## An object hit: faster than this (m/s) and heavier than this (kg).
const OBJECT_SPEED := 6.0
const OBJECT_MASS := 5.0
## A thrown body (heavy, but thrown at 0.6x an item's speed): faster than this (m/s).
const BODY_SPEED := 4.0
## A sprint collision (#417, deferred): closing faster than this within this range.
const SPRINT_CLOSING := 5.0
const SPRINT_RANGE := 0.8
## A second bonk on the same person within this long knocks them down (#417).
const BONK_WINDOW := 3.0
## How long they're down (s): a sprint collision or a double bonk, an object, the blast.
const SHORT := 1.5
const OBJECT := 2.5
const BLAST := 3.0
## After getting up, nothing knocks them down again for this long (s).
const IMMUNITY := 4.0
## A knock-down's noise radius (m): it's loud.
const NOISE := 8.0


## Seconds down for an object at `speed` (m/s) weighing `mass` (kg), or 0.
static func from_object(speed: float, mass: float) -> float:
	return OBJECT if speed > OBJECT_SPEED and mass > OBJECT_MASS else 0.0


## Seconds down for a thrown body hitting at `speed` (m/s), or 0.
static func from_body(speed: float) -> float:
	return OBJECT if speed > BODY_SPEED else 0.0


## Seconds down for a blast `dist` m away with a reach of `range_m`, or 0.
static func from_blast(dist: float, range_m: float) -> float:
	return BLAST if dist <= range_m else 0.0


## Seconds down for two people `dist` m apart closing at `closing` m/s, or 0.
static func from_sprint(closing: float, either_sprinting: bool, dist: float) -> float:
	return SHORT if either_sprinting and closing > SPRINT_CLOSING and dist < SPRINT_RANGE else 0.0


## Seconds down for a bonk at `now` after one at `last_bonk_at` (s), or 0.
static func from_bonks(last_bonk_at: float, now: float) -> float:
	return SHORT if now - last_bonk_at <= BONK_WINDOW else 0.0


## Still immune at `now`, having got up at `up_at` (s)?
static func immune(up_at: float, now: float) -> bool:
	return now - up_at < IMMUNITY


## Can someone in `state` ({tied, cuffed, held, limp}, all optional) be knocked down?
static func can_fall(state: Dictionary) -> bool:
	for k in ["tied", "cuffed", "held", "limp"]:
		if state.get(k, false):
			return false
	return true
