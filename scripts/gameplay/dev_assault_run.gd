class_name DevAssaultRun
extends Node
## --dev-assault-run (#226): a scripted host-only check of the police assault in
## the bank, printing each step. Like --dev-tools-run it teleports the host's
## player and shortcuts the clock (it checks the rules, not the movement):
##   1. the alarm, then the police timer forced down to its last half second
##   2. the assault starts; the first wave comes in through two different entries
##   3. the player is at the van: a stalled van (the saboteur's lever) won't go
##      until it's kicked back to life; then leaving is an escape (no loot
##      needed), but with no job and $0 it's a short haul (the saboteur's win)
##   4. restart; the assault again, with the player deep inside (the antechamber):
##      an officer finds and grabs them, and (nobody wriggling) cuffs them
##      before the assault clock runs out
## It ends with "[dev-assault] done: escaped_near_van=… caught_deep=…".

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var _heist: Node
var _me: Node3D


## Adds the run under `parent` and starts it.
static func start(parent: Node, heist: Node, me: Node3D) -> void:
	var run: Node = load("res://scripts/gameplay/dev_assault_run.gd").new()
	run.name = "DevAssaultRun"
	run._heist = heist
	run._me = me
	parent.add_child(run)
	run._run()


func _run() -> void:
	await _wait(1.0)
	_park_guards()
	await _to_assault()
	var police: Police = _heist.get_police()
	var entries: Array[Vector3] = _heist.level.police_entries()
	var from := {}
	for o: Node3D in police.officers:
		for i in entries.size():
			if Vector2(o.global_position.x - entries[i].x, o.global_position.z - entries[i].z).length() < 1.5:
				from[i] = true
	print("[dev-assault] 2 assault: state=%s officers=%d entries_used=%d assault_left=%.0f" % [
		HeistScript.State.keys()[_heist.state], police.officers.size(), from.size(), _heist.assault_left])
	_me.global_position = Vector3(0, 0.1, 5.5)  # in the green zone, at the van
	await get_tree().physics_frame
	var levers: SaboteurLevers = _heist.get_levers()
	levers.stall(1)  # as if the saboteur pulled a spark plug
	_heist.request_interact("van")
	print("[dev-assault] 3a stalled: state=%s stall_left=%.0f" % [HeistScript.State.keys()[_heist.state], levers.stall_left])
	levers.restart(1)  # kicked back to life at the hood
	_heist.request_interact("van")
	var escaped: bool = _heist.state == HeistScript.State.ESCAPED
	print("[dev-assault] 3 van: state=%s haul_ok=%s cash=$%d score_line=$%d" % [
		HeistScript.State.keys()[_heist.state], _heist.haul_ok(), _heist.cash, _heist.score_line()])

	await _wait(0.5)
	_heist.restart_heist()
	await _wait(0.3)
	_heist.start_heist()  # restart goes back to staging
	await _wait(0.3)
	_park_guards()
	await _to_assault()
	_me.global_position = Vector3(8, 0.1, -12)  # the antechamber, deep inside
	var caught := false
	var nabbed_at := -1.0
	var t := 0.0
	while t < _heist.assault_left + 1.0 and _heist.is_assault():
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if nabbed_at < 0.0 and _heist.is_nabbed(1):
			nabbed_at = t  # an officer grabbed: the cuffs close over time (GuardCatch)
			print("[dev-assault] 4a nabbed after %.1f s: cuffs closing" % t)
		if _heist.is_cuffed(1):
			caught = true
			break
	print("[dev-assault] 4 deep inside: caught=%s after %.1f s (%.1f s in the grab)" % [caught, t, t - nabbed_at if nabbed_at >= 0.0 else 0.0])
	print("[dev-assault] done: escaped_near_van=%s caught_deep=%s" % [escaped, caught])


## Every guard out of the way: this run is about the police.
func _park_guards() -> void:
	for g in _heist.get_guards():
		if not g.police:
			g.global_position = Vector3(-14, 0, -21)
			g.process_mode = Node.PROCESS_MODE_DISABLED


func _to_assault() -> void:
	_heist.unmasked_ids = PackedInt32Array()
	_heist.raise_alarm("dev assault run")
	_heist.time_left = 0.5
	print("[dev-assault] 1 alarm: police in %.1f s" % _heist.time_left)
	while not _heist.is_assault():
		await get_tree().physics_frame
	await _wait(0.2)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
