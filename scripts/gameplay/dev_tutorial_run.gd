class_name DevTutorialRun
extends Node
## --dev-tutorial-run (#152): plays the human's side of both tutorial parts,
## headless, by teleporting the host's player and calling the same host requests
## as player.gd. The Tutorial prints each step as it completes; this prints what
## it does. Coordinates assume the practice warehouse as drawn (seed 0).

var _tut: Tutorial
var _heist: Node
var _me: Node3D


static func start(parent: Node, tut: Tutorial, me: Node3D) -> void:
	var run := DevTutorialRun.new()
	run.name = "DevTutorialRun"
	run._tut = tut
	run._heist = tut.heist
	run._me = me
	parent.add_child(run)
	run._run()


func _run() -> void:
	await _wait(1.0)
	if _tut.part == 3:
		await _run_advanced()
		return
	# Part 1 -----------------------------------------------------------------------
	await _go(Vector3(0, 0.1, 5.4))
	await _until("start")
	_heist.request_interact("van")
	await _until("lockpicks")
	await _use("lockpicks", "office_door", Vector3(-8, 0.1, -8.8))
	await _until("camera")
	await _use("laptop", "panel", Vector3(-8, 0.1, -18.5))
	await _until("vault")
	await _use("drill", "vault", Vector3(2, 0.1, -13.6))
	await _until("bag")
	_heist.request_drop()
	await _go(Vector3(1, 0.1, -17.8))
	_heist.request_interact("item:Vault0")
	await _go(Vector3(0, 0.1, 5.4))
	await _until("take")
	await _wait(0.5)
	var ace: Node3D = _heist.get_player(Tutorial.ACE)
	await _go(ace.global_position + Vector3(-1.0, 0, 0))
	_heist.request_take_target("player:%d" % Tutorial.ACE)
	await _go(Vector3(0, 0.1, 5.4))
	await _until("tie")
	var dummy: Civilian = _heist.get_civilians()[0]
	await _go(dummy.global_position + Vector3(1.0, 0.1, 0))
	_heist.get_hostages().request_action_start("grab_civ:" + dummy.name, 0)
	await _until("untie", 12.0)
	_heist.get_hostages().request_action_end()
	var r := get_tree().get_first_node_in_group("restraints")
	await _go(_heist.get_player(Tutorial.ACE).global_position + Vector3(1.0, 0, 0))
	r.request_action_start("untie", Tutorial.ACE)
	await _until("alarm", 8.0)
	r.request_action_end()
	await _go(Vector3(0, 0.1, 5.4))
	_heist.request_interact("van")
	await _until("reveal_1")
	# Part 2 -----------------------------------------------------------------------
	await _until("sab_start", 15.0)
	await _wait(1.0)
	await _go(Vector3(0, 0.1, 5.4))
	_heist.request_interact("van")
	await _until("sab_camera")
	await _wait_for(func() -> bool: return not _heist.cameras_on, 10.0)
	var laptop: Node3D = null
	for t in _heist.get_tools():
		if t.tool_id == "laptop":
			laptop = t
	await _go(laptop.global_position + Vector3(0.8, 0.1 - laptop.global_position.y, 0))
	_heist.request_interact("item:" + laptop.name)
	await _go(Vector3(-8, 0.1, -18.5))
	_heist.request_interact("panel")
	await _until("sab_alarm")
	await _go(Vector3(7, 0.1, -4.5))  # in front of the camera on the pole
	await _until("sab_clock", 10.0)
	await _until("reveal_2", 20.0)
	await _wait_for(func() -> bool: return _tut.finished, 15.0)
	print("[dev-tutorial] done: finished=%s" % _tut.finished)


## Advanced training (#232): start unmasked, mask up, take the tapes, a takedown.
func _run_advanced() -> void:
	await _go(Vector3(0, 0.1, 5.4))
	await _until("adv_start")
	_heist.request_interact("van")
	await _until("adv_tapes")
	print("[dev-tutorial] unmasked=%s taped=%s" % [_heist.is_unmasked(1), _heist.is_taped(1)])
	_heist.request_mask_up()
	var rec: Node3D = _heist.level.obstacles.tapes
	await _go(Vector3(rec.global_position.x, 0.1, rec.global_position.z + 1.2))
	rec.request_interact("tapes")
	await _until("adv_takedown")
	var guard: Node3D = _heist.get_guards()[0]
	await _go(guard.global_position - guard.global_basis.z * -1.0 + Vector3(0, 0.1, 0))
	_heist.get_takedowns()._take_down(1, "guard:" + guard.name, true)
	await _until("adv_done")
	await _wait_for(func() -> bool: return _tut.finished, 15.0)
	print("[dev-tutorial] done: finished=%s" % _tut.finished)


func _use(tool_id: String, target: String, stand: Vector3) -> void:
	if _heist.carried_item(_me.name.to_int()) != null:
		_heist.request_drop()
	for t in _heist.get_tools():
		if t.tool_id == tool_id:
			await _go(Vector3(t.global_position.x - 1.0, 0.1, t.global_position.z))
			_heist.request_interact("item:" + t.name)
	await _go(stand)
	_heist.request_interact(target)


## Wait until the tutorial is on step `id` (or give up after `limit` s, saying so).
func _until(id: String, limit := 6.0) -> void:
	var ok := await _wait_for(func() -> bool: return _tut.current().get("id", "") == id, limit)
	if not ok:
		print("[dev-tutorial] STUCK waiting for %s (on %s)" % [id, _tut.current().get("id", "?")])


func _wait_for(cond: Callable, limit: float) -> bool:
	var t := 0.0
	while not cond.call():
		if t >= limit:
			return false
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return true


func _go(pos: Vector3) -> void:
	_me.global_position = pos
	await get_tree().physics_frame
	await get_tree().physics_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
