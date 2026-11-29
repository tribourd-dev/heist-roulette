class_name HoldGate
extends RefCounted
## Host-timed holds (K15, #253; audit: docs/qa/rpc-audit.md). "Hold E" is
## timed on the player's own machine, which then sends request_interact; a
## modded client could send it at once and skip the hold. So the client also
## reports when a hold starts (heist.request_hold_start), and the host only
## accepts the finished request if at least the hold's time has passed since
## then, minus a little slack for network jitter. One reported hold, one use.
## Pure functions over the host's {sender: {target, t}} table.

## Seconds of slack for jitter between the start message and the request.
const SLACK := 0.35


static func record(starts: Dictionary, sender: int, target: String, now: float) -> void:
	starts[sender] = {"target": target, "t": now}


## Did `sender` start holding `target` at least `time` seconds (less SLACK) ago?
static func ok(starts: Dictionary, sender: int, target: String, time: float, now: float) -> bool:
	var s: Dictionary = starts.get(sender, {})
	if s.is_empty() or s.target != target:
		return false
	return now - float(s.t) >= time - SLACK


## ok(), and if so use the hold up (the next request needs a new hold).
static func consume(starts: Dictionary, sender: int, target: String, time: float, now: float) -> bool:
	if not ok(starts, sender, target, time, now):
		return false
	starts.erase(sender)
	return true
