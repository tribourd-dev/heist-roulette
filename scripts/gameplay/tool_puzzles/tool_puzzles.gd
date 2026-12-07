class_name ToolPuzzles
extends RefCounted
## Tool puzzles (#627 spec, #628): what every puzzle shares, as pure functions.
## An interaction offer with a `"puzzle"` key ("wires", ...) opens the puzzle
## panel (PuzzlePanel) on a press instead of a hold. The player's machine plays
## it; the host only enforces time and place (HoldGate) and owns every cost.
##
## - MIN: the least time (s) the host accepts for the whole puzzle, counted
##   as the time the player has had it open at that target, over every
##   opening (reopening never resets it, nor gives the slack again; a solve
##   clears it). A player who stopped with 3 of 4 wires in has most of it
##   behind them already.
## - CONTINUOUS: puzzles whose progress is a gesture: kept KEEP_CONTINUOUS s
##   after closing, then reset (the glass cutter's circle #631, the bolt
##   cutters' pump #632). The jammer's wave (#636) is kept, its clock wound
##   back a little for the time it was shut (PuzzleWave.rested).
## - "Hold instead" (a Settings key, public in the player's profile): the puzzle
##   is the plain hold it replaced, HOLD_INSTEAD times as long.
## Layouts are seeded by (puzzle, target, layout seed): the same on every peer.

const MIN := {"wires": 2.5, "pins": 2.0, "password": 1.5, "circle": 2.0, "pump": 1.5, "tangle": 0.8, "rewire": 5.0, "tapes": 1.2, "wave": 1.0, "rock": 1.0}
const CONTINUOUS: Array[String] = ["circle", "pump"]
## Puzzles whose lemon tool acts up at the first squeeze or snip, not on
## opening the panel (the bolt cutters: the pump #632, the phone's tangle #633).
const LEMON_ON_STEP: Array[String] = ["pump", "tangle"]
const KEEP_CONTINUOUS := 10.0
const HOLD_INSTEAD := 1.5
## ... but at least this long (s) where the puzzle is shorter than its risk is
## worth (the jammer: a 1.5 s hold would beat tuning, whine and all; #636 review).
const HOLD_INSTEAD_LEAST := {"wave": 3.0}
## The host accepts at most this many mistake reports a second from one player.
const MISTAKES_PER_SECOND := 2
## The first time a player meets each puzzle, one line of help under the title.
const WIRES_HELP_TEXT := "Drag each wire to its partner"
const PINS_HELP_TEXT := "Push the stiff pin up until it trembles, then let go"
const PASSWORD_HELP_TEXT := "Guess the 3 symbols: a tick is in place, a dot is elsewhere. Look for a sticky note!"
const CIRCLE_HELP_TEXT := "Hold the button and trace the dotted circle, then pull the disc out"
const PUMP_HELP_TEXT := "Drag down to squeeze the handles, up to open them. Smooth and steady, or they squeak"
const TANGLE_HELP_TEXT := "Follow the wire from the phone's socket down the tangle and snip its end"
const REWIRE_HELP_TEXT := "Drag each wire to its partner, then hang the handset on its cradle"
const TAPES_HELP_TEXT := "Find tonight's tape: the channel and time on the recorder's display"
const WAVE_HELP_TEXT := "Turn the two knobs until your dotted wave sits on the camera's, and hold it there"
const ROCK_HELP_TEXT := "Hold the button and swing the drill from side to side to work the bit loose. Not too hard!"
const HELP := {"wires": WIRES_HELP_TEXT, "pins": PINS_HELP_TEXT, "password": PASSWORD_HELP_TEXT, "circle": CIRCLE_HELP_TEXT,
	"pump": PUMP_HELP_TEXT, "tangle": TANGLE_HELP_TEXT, "rewire": REWIRE_HELP_TEXT, "tapes": TAPES_HELP_TEXT, "wave": WAVE_HELP_TEXT,
	"rock": ROCK_HELP_TEXT}


## Does this offer open a puzzle?
static func is_puzzle(info: Dictionary) -> bool:
	return MIN.has(str(info.get("puzzle", "")))


## The offer as the plain hold it replaced, HOLD_INSTEAD times as long. Pure.
static func as_hold(info: Dictionary) -> Dictionary:
	var out := info.duplicate()
	out.erase("puzzle")
	out.erase("pins")  # no gauge either: just the hold (the lockpicks' old pins, #629)
	out.erase("beat")
	out.time = maxf(float(info.get("time", 0.0)) * HOLD_INSTEAD, float(HOLD_INSTEAD_LEAST.get(str(info.get("puzzle", "")), 0.0)))
	return out


## What the host passes to HoldGate for a plain offer (its hold time) or a
## "Hold instead" player's (HOLD_INSTEAD times it). Puzzles played as puzzles
## are checked by solve_ok instead.
static func hold_time(info: Dictionary, hold_instead: bool) -> float:
	var time := float(info.get("time", 0.0))
	return float(as_hold(info).time) if hold_instead and is_puzzle(info) else time


## How much longer a puzzle must stay open after `spent` s already.
static func need(puzzle: String, spent: float) -> float:
	return maxf(0.0, float(MIN.get(puzzle, 0.0)) - spent)


## Host: has a puzzle been open long enough, `spent` s over every opening
## (HoldGate's slack for jitter, once)? Pure.
static func solve_ok(puzzle: String, spent: float) -> bool:
	return spent >= HoldGate.required(float(MIN.get(puzzle, 0.0)))


## Rate limit (host): `times` are the accepted reports' times; true (and
## `now` recorded) if one more is allowed in the last second.
static func mistake_ok(times: Array, now: float) -> bool:
	while not times.is_empty() and now - float(times[0]) >= 1.0:
		times.pop_front()
	if times.size() >= MISTAKES_PER_SECOND:
		return false
	times.append(now)
	return true


## Seconds the panel takes no input after a mistake in `puzzle`.
static func lock_after(puzzle: String, easy := false) -> float:
	match puzzle:
		"pins":
			return PuzzlePins.MISS_COST
		"password":
			return 0.0 if easy else PuzzlePassword.WRONG_LOCK  # Easier: no lockout (#630)
		"circle":
			return PuzzleCircle.CRACK_LOCK
		"pump":
			return PuzzlePump.SQUEAK_LOCK
		"tangle":
			return PuzzleTangle.RING_LOCK
		"tapes":
			return PuzzleTapes.WRONG_LOCK  # Easier too: the clip is the cost, and there are fewer tapes
		"rewire":
			return PuzzleRewire.CLATTER_LOCK  # a spark locks as long (PuzzleWires.SPARK_LOCK)
		"wave":
			return 1.0  # the whine: the jammer goes to recharge and the panel closes anyway
		"rock":
			return 0.5  # a clank: let go of it a moment
	return PuzzleWires.SPARK_LOCK


## A generator for one puzzle at one target on one night: the same everywhere.
static func rng(puzzle: String, target: String, layout_seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s|%s|%d" % [puzzle, target, layout_seed])
	return r


## Has the player met this puzzle before (Profile "puzzles_seen")? Pure.
static func seen(profile: Dictionary, puzzle: String) -> bool:
	var s = profile.get("puzzles_seen", [])
	return s is Array and puzzle in s
