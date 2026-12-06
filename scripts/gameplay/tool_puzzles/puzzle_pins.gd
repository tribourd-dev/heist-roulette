class_name PuzzlePins
extends RefCounted
## Lockpicks: push the springy pins (#629, spec #627). PINS pins in a cartoon
## cylinder, each with its own height (a fraction of the travel, seeded). One
## pin binds at a time, in a seeded order; the others flop and pushing them does
## nothing. Push the binding pin up: near its height it trembles; let go inside
## its band (height ± BAND) and it sets with a click. Let go below and it drops
## back, no harm. Push past the band and it springs (a *boing*): it drops, and
## the pin set last pops out with it. The panel locks for MISS_COST s and the
## host counts it as a missed pin (the lemon set snaps on the third, #336). No
## noise and no timing: how far, not when.
## Pure: a state Dictionary in, a new one out; no nodes.

const PINS := 3
const BAND := 0.06
const EASY_BAND := 0.11
## Seconds the panel takes no input after a *boing* (as today's missed pin).
const MISS_COST := 0.6
## A pin's height is somewhere in here (fractions of its travel).
const LOW := 0.3
const HIGH := 0.82
## Two pins' heights are at least this far apart (they feel different).
const SPREAD := 0.12
## The trembling starts this many bands below the height.
const TREMBLE_BANDS := 3.0


## A fresh lock for `target` on the night `layout_seed`. `easy`: Easier timing.
static func make(target: String, layout_seed: int, easy := false, pins := PINS) -> Dictionary:
	var r := ToolPuzzles.rng("pins", target, layout_seed)
	var heights: Array = []
	for i in pins:
		var h := r.randf_range(LOW, HIGH)
		for tries in 8:  # keep neighbours' heights apart, so each pin is its own
			var close := false
			for o: float in heights:
				if absf(o - h) < SPREAD:
					close = true
			if not close:
				break
			h = r.randf_range(LOW, HIGH)
		heights.append(h)
	var order: Array = range(pins)
	for i in range(pins - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	var set_pins := []
	set_pins.resize(pins)
	set_pins.fill(false)
	var lift := []
	lift.resize(pins)
	lift.fill(0.0)
	return {"pins": pins, "heights": heights, "order": order, "set": set_pins, "lift": lift,
		"band": EASY_BAND if easy else BAND, "mistakes": 0, "last": ""}


## A kept lock reopened: nothing half-pushed, and tonight's band (`easy` may
## have changed since).
static func settle(s: Dictionary, easy := false) -> Dictionary:
	var out := s.duplicate(true)
	for i in int(s.pins):
		if not s.set[i]:
			out.lift[i] = 0.0
	out.band = EASY_BAND if easy else BAND
	out.last = ""
	return out


## The pin that binds now (the first in `order` not set), or -1 when all are.
static func binding(s: Dictionary) -> int:
	for i: int in s.order:
		if not s.set[i]:
			return i
	return -1


## Push pin `pin` to `height` (0: resting, 1: the top). `last`: "floppy" (not
## the binding pin: nothing happens), "push", or "boing" (past its band).
static func push(s: Dictionary, pin: int, height: float) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if pin < 0 or pin >= int(s.pins) or s.set[pin]:
		return out
	if pin != binding(s):
		out.last = "floppy"
		return out
	var h := clampf(height, 0.0, 1.0)
	if h > float(s.heights[pin]) + float(s.band):
		out.lift[pin] = 0.0
		out.mistakes = int(s.mistakes) + 1
		out.last = "boing"
		var popped := last_set(s)
		if popped >= 0:
			out.set[popped] = false
			out.lift[popped] = 0.0  # it drops back down with the pushed one
		return out
	out.lift[pin] = h
	out.last = "push"
	return out


## Let go of pin `pin`: "set" inside its band, "drop" below it, "" for a pin
## that wasn't being pushed.
static func release(s: Dictionary, pin: int) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if pin < 0 or pin >= int(s.pins) or s.set[pin] or pin != binding(s):
		return out
	var at := float(s.lift[pin])
	out.lift[pin] = 0.0
	if at <= 0.0:
		return out
	if absf(at - float(s.heights[pin])) <= float(s.band):
		out.set[pin] = true
		out.lift[pin] = float(s.heights[pin])
		out.last = "set"
	else:
		out.last = "drop"
	return out


## The pin set most recently (the last set one in `order`), or -1.
static func last_set(s: Dictionary) -> int:
	var found := -1
	for i: int in s.order:
		if s.set[i]:
			found = i
		else:
			break
	return found


## How hard the binding pin trembles at its lift (0..1): the feel of its height.
static func tremble(s: Dictionary, pin: int) -> float:
	if pin != binding(s):
		return 0.0
	var gap := absf(float(s.lift[pin]) - float(s.heights[pin]))
	var reach := float(s.band) * TREMBLE_BANDS
	return clampf(1.0 - gap / reach, 0.0, 1.0) if float(s.lift[pin]) > 0.0 else 0.0


static func steps(s: Dictionary) -> int:
	return (s.set as Array).count(true)


static func solved(s: Dictionary) -> bool:
	return steps(s) == int(s.pins)
