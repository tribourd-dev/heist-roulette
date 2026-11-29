class_name DevToolsRun
extends Node
## --dev-tools-run (#48): a scripted host-only run through every M4 tool path and
## the teller route, printing each step. It teleports the host's player around,
## like --dev-heist-run, so it checks the rules, not the movement:
##   1. lockpicks -> open the office door (quietly)
##   2. swap for the laptop at the van -> disable the cameras
##   3. swap for the drill -> crack the vault
##   4. restart
##   5. grab the teller and walk her to the vault (guards parked: the grab trips
##      the alarm, and they'd catch the escort before the 20 s opening is done)
## It ends with the vault open both ways.

const HeistScript := preload("res://scripts/gameplay/heist.gd")

var _heist: Node
var _me: Node3D


## Adds the run under `parent` and starts it.
static func start(parent: Node, heist: Node, me: Node3D) -> void:
	var run := DevToolsRun.new()
	run.name = "DevToolsRun"
	run._heist = heist
	run._me = me
	parent.add_child(run)
	run._run()


func _run() -> void:
	await _wait(1.0)
	await _use_tool("lockpicks", "office_door", Vector3(-8, 0.1, -8.6))
	_say("1 lockpicks -> office door: open=%s" % _heist.office_door_open)
	await _use_tool("laptop", "panel", Vector3(-8, 0.1, -20.5))
	_say("2 laptop -> panel: cameras_on=%s" % _heist.cameras_on)
	await _use_tool("drill", "vault", Vector3(8, 0.1, -12.8))
	_say("3 drill -> vault: vault_open=%s state=%s" % [_heist.vault_open, _state()])
	var drilled: bool = _heist.vault_open

	_heist.restart_heist()
	await _wait(0.3)
	_heist.start_heist()
	_say("4 restart: state=%s vault_open=%s door_open=%s cameras_on=%s" % [
		_state(), _heist.vault_open, _heist.office_door_open, _heist.cameras_on])

	var by_teller := await _teller_route()
	_say("5 teller -> vault: vault_open=%s state=%s alarm=%s" % [_heist.vault_open, _state(), _heist.alarm_reason])
	_say("done: vault opened by drill=%s, by teller=%s" % [drilled, by_teller])


## Drop whatever is in hand, take `tool` from the van rack, stand at `stand`, use `target`.
func _use_tool(tool: String, target: String, stand: Vector3) -> void:
	if _heist.carried_item(1) != null:
		_heist.request_drop()
	for t in _heist.get_tools():
		if t.tool_id == tool:
			await _teleport(Vector3(t.global_position.x - 1.0, 0.1, t.global_position.z))
			_heist.request_interact("item:" + t.name)
	await _teleport(stand)
	_heist.request_interact(target)


## Grab the teller, walk her to the vault door, hold until she opens it. True if she did.
func _teller_route() -> bool:
	for g in _heist._guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	var teller: Node3D = _heist.get_teller()
	await _teleport(Vector3(0, 0.1, -8.9))
	teller.request_action_start("grab", 0)
	await _wait(teller.GRAB_TIME + 0.2)
	_say("5a grabbed: escorted_by=%d state=%s" % [teller.escorted_by, _state()])
	for p in [Vector3(7, 0.1, -8.9), Vector3(7, 0.1, -11.0), Vector3(8, 0.1, -13.1)]:
		await _walk_to(p)
	await _wait(0.5)
	_say("5b at the vault: teller %.1f m from the door, opening=%.2f" % [
		HeistScript._flat_dist(teller.global_position, _heist.vault_door_position()), teller.opening])
	var t := 0.0
	while not _heist.vault_open and t < teller.OPEN_TIME + 3.0 and teller.escorted_by == 1:
		await _wait(0.5)
		t += 0.5
	teller.request_action_end()
	for g in _heist._guards:
		g.process_mode = Node.PROCESS_MODE_INHERIT
	return _heist.vault_open


## Walk (by small teleports, 3 m/s) so the teller can keep up.
func _walk_to(goal: Vector3) -> void:
	while _me.global_position.distance_to(goal) > 0.1:
		_me.global_position = _me.global_position.move_toward(goal, 3.0 / Engine.physics_ticks_per_second)
		await get_tree().physics_frame


func _teleport(pos: Vector3) -> void:
	_me.global_position = pos
	await get_tree().physics_frame
	await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _state() -> String:
	return HeistScript.State.keys()[_heist.state]


func _say(text: String) -> void:
	print("[dev-tools] " + text)
