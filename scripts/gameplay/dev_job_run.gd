extends Node
## --dev-job-run (#227): a scripted host-only run through every job of every
## real target, printing each. Like --dev-tools-run it teleports the host's
## player and parks the guards (it checks the job rules, not stealth): for each
## level and each of its four jobs, it sets the job, does it the way a player
## would through the host's requests (pick up and carry to the van, frisk the
## guard, cut the marked case, pull the tracker), and checks `done`.
## It ends with "[dev-job] done: 32/32 jobs completed".

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const LEVELS := ["bank", "jewelry", "casino", "depot", "chemical", "museum", "mansion", "marina"]
const VAN := Vector3(0, 0.1, 5.5)

var _heist: Node
var _me: Node3D


## Adds the run under `parent` and starts it.
static func start(parent: Node, heist: Node, me: Node3D) -> void:
	var run: Node = load("res://scripts/gameplay/dev_job_run.gd").new()
	run.name = "DevJobRun"
	run._heist = heist
	run._me = me
	parent.add_child(run)
	run._run()


func _run() -> void:
	await _wait(1.0)
	var ok := 0
	var total := 0
	# The Grand Bank (--level=grand_bank, #352): just its own jobs, all six; its
	# coordinates are its own, so it stays out of the small maps' tour (LEVELS).
	var levels: Array = [_heist.level_id] if _heist.level_id in ["grand_bank", "high_street"] or Levels.IN_CONSTRUCTION.has(_heist.level_id) else LEVELS
	for level_id: String in levels:
		var count: int = _heist.level.jobs().size() if level_id == _heist.level_id else 4
		for i in count:
			total += 1
			if await _one(level_id, i):
				ok += 1
	if total == 0:
		print("[dev-job] done: FAILED, no jobs on %s" % _heist.level_id)
		return
	print("[dev-job] done: %d/%d jobs completed" % [ok, total])


func _one(level_id: String, i: int) -> bool:
	if _heist.state != HeistScript.State.STAGING:
		_heist.restart_heist()
		await _wait(0.2)
	if _heist.level_id != level_id:
		_heist.set_level(level_id)
		await _wait(0.3)
	var job: Job = _heist.get_job()
	job.setup_index(_heist.level, i)
	_heist._bags = _heist.level.bags
	_heist._items = _heist._bags + _heist._tools
	_heist.start_heist()
	_heist.unmasked_ids = PackedInt32Array()
	for g in _heist.get_guards():
		if g.name != job.current.get("guard", ""):
			g.global_position = Vector3(-30, 0, -30)
			g.process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(0.2)
	match job.current.kind:
		"frisk":
			var guard: Node3D = _heist.level.find_child(job.current.guard, true, false)
			guard.process_mode = Node.PROCESS_MODE_DISABLED
			guard.knock_out(30.0)
			_me.global_position = guard.global_position + Vector3(0, 0.1, 1.0)
			await _wait(0.1)
			_heist.get_takedowns()._frisk_guard(1, "guard:" + guard.name)
			await _carry(job.bag)
		"case":
			var case: Node3D = _heist.level.obstacles[job.current.case]
			case.how = "case_cut"  # as if cut with the glass cutter
			case._open()
			await _carry(job.bag)
		"crate":
			job.bag.locked = false  # as if the truck were open
			await _carry(job.bag)
		"action":
			_me.global_position = job.current.pos + Vector3(0, 0.1, 0.6)
			await _wait(0.2)
			job.request_interact("job")
		_:
			var by = _heist.level.obstacles.get(job.current.get("locked_by", ""))
			if by != null and not by.open:
				by.how = "gate_cut"  # as if cut with the bolt cutters (the Grand Bank's bond plate)
				by._open()
			await _carry(job.bag)
	print("[dev-job] %s %d %s (%s): done=%s" % [level_id, i, job.current.id, job.current.kind, job.done])
	return job.done


## Pick the bag up where it lies, then walk it into the green zone.
func _carry(bag: Node3D) -> void:
	var floor_y := Storey.y(Storey.of(bag.global_position.y - 0.5))  # its storey's floor (#259)
	_me.global_position = Vector3(bag.global_position.x + 0.6, floor_y + 0.1, bag.global_position.z)
	await _wait(0.2)
	_heist.request_interact("item:" + bag.name)
	await _wait(0.1)
	_me.global_position = VAN
	await _wait(0.5)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
