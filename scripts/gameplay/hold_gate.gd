class_name HoldGate
extends RefCounted
## Host-timed holds (K15, #253; audit: docs/qa/rpc-audit.md). "Hold E" (and
## "hold T" to take a bag) is timed on the player's own machine, which then
## sends the request; a modded client could send it at once and skip the hold.
## So the client also reports when a hold starts, and the host only accepts
## the finished request if:
## - the same target was started at least `time` seconds ago, minus slack
##   for network jitter and hitches (a quarter of the hold, at least SLACK);
## - the start isn't stale (MAX_AGE past the hold), so you can't "start" a
##   hold at spawn and use it whenever;
## - the player is still within MOVE_LIMIT of where they started, so you
##   can't start from across the map and walk over.
## One start, one use. Pure functions over the host's {sender: {target, t, pos}}.

const SLACK := 0.35
const SLACK_RATIO := 0.25
const MAX_AGE := 30.0
const MOVE_LIMIT := 2.0


static func record(starts: Dictionary, sender: int, target: String, now: float, pos := Vector3.ZERO) -> void:
	starts[sender] = {"target": target, "t": now, "pos": pos}


## The least time the host requires between the start and the request.
static func required(time: float) -> float:
	return time - maxf(SLACK, SLACK_RATIO * time)


## Did `sender` hold `target` for long enough, recently, without walking off?
## `pos` (where they are now) is checked against where they started, if given.
static func ok(starts: Dictionary, sender: int, target: String, time: float, now: float, pos = null) -> bool:
	var s: Dictionary = starts.get(sender, {})
	if s.is_empty() or s.target != target:
		return false
	var held := now - float(s.t)
	if held < required(time) or held > time + MAX_AGE:
		return false
	if pos is Vector3:
		var from: Vector3 = s.get("pos", pos)
		if Vector2(pos.x - from.x, pos.z - from.z).length() > MOVE_LIMIT:
			return false
	return true


## ok(), and if so use the hold up (the next request needs a new hold).
static func consume(starts: Dictionary, sender: int, target: String, time: float, now: float, pos = null) -> bool:
	if not ok(starts, sender, target, time, now, pos):
		return false
	starts.erase(sender)
	return true
