class_name PuzzleKnot
extends RefCounted
## Tying someone up: the knot (#635, spec #627). At the knot (the host pauses
## the tie, SkillChecks.KNOT_MIN-KNOT_MAX into it), three moves in a seeded
## order: "over" (flick up), "under" (flick down), "through" (flick right). The
## hostage wriggles: a slack bar fills by itself over FILL s, and a wrong flick
## adds WRONG of it. All three in order: "tight". A full bar: "slip" (the host's
## yelp and KNOT_SLIP). Judged on the actor's machine and sent with
## Hostages.request_knot, like the gauge's press before it.
## Easier timing: the slack fills over EASY_FILL s and a wrong flick adds EASY_WRONG.
## Pure: a state Dictionary in, a new one out; no nodes.

const MOVES: Array[String] = ["over", "under", "through"]
const FILL := 4.0
const EASY_FILL := 7.0
const WRONG := 1.0 / 3.0
const EASY_WRONG := 1.0 / 6.0
## Pixels of mouse travel that make a flick (the panel's).
const FLICK_PX := 40.0
## "Hold instead" (#628, #638 review): no flicks, E held this long pulls the knot
## tight (well inside the host's SkillChecks.ROPE_WAIT, lag included).
const HOLD_INSTEAD := 3.0


## The knot on `key` (Hostages.knot_target: "knot:<who>") on the night `layout_seed`.
static func make(key: String, layout_seed: int) -> Dictionary:
	var r := ToolPuzzles.rng("knot", key, layout_seed)
	var seq: Array = MOVES.duplicate()
	for i in range(seq.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = seq[i]
		seq[i] = seq[j]
		seq[j] = t
	return {"seq": seq, "done": 0, "slack": 0.0, "mistakes": 0, "last": ""}


## The move a flick of `v` (screen space: y down) is, or "" (to the left: not a
## move; the mouse coming back).
static func move_of(v: Vector2) -> String:
	if absf(v.y) >= absf(v.x):
		return "over" if v.y < 0.0 else "under"
	return "through" if v.x > 0.0 else ""


## Its direction on screen (the arrows drawn).
static func vector_of(move: String) -> Vector2:
	match move:
		"over":
			return Vector2.UP
		"under":
			return Vector2.DOWN
	return Vector2.RIGHT


## `dt` s of wriggling. `last`: "slip" when the bar fills.
static func tick(s: Dictionary, dt: float, easy := false) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if over(s):
		return out
	out.slack = minf(1.0, float(s.slack) + dt / (EASY_FILL if easy else FILL))
	if float(out.slack) >= 1.0:
		out.last = "slip"
	return out


## A flick: `move` ("over", "under", "through"). `last`: "ok", "tight" (the
## third in order: done), "wrong" (slack added) or "slip" (the bar filled).
static func flick(s: Dictionary, move: String, easy := false) -> Dictionary:
	var out := s.duplicate(true)
	out.last = ""
	if over(s) or not move in MOVES:
		return out
	if move == str(s.seq[int(s.done)]):
		out.done = int(s.done) + 1
		out.last = "tight" if tight(out) else "ok"
		return out
	out.mistakes = int(s.mistakes) + 1
	out.slack = minf(1.0, float(s.slack) + (EASY_WRONG if easy else WRONG))
	out.last = "slip" if float(out.slack) >= 1.0 else "wrong"
	return out


## "Hold instead": `held` s of E held so far, plus `dt` while `down` (a let-go
## pauses it, as the knot's slack does not fill). Tight once at HOLD_INSTEAD.
static func hold_step(held: float, down: bool, dt: float) -> float:
	return held + (dt if down else 0.0)


static func tight(s: Dictionary) -> bool:
	return int(s.done) >= MOVES.size()


static func slipped(s: Dictionary) -> bool:
	return float(s.slack) >= 1.0 and not tight(s)


## Finished either way.
static func over(s: Dictionary) -> bool:
	return tight(s) or slipped(s)
