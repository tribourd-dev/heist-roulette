class_name DevRideRun
extends Node
## --dev-ride-run (#400): the ride to the job by script, on the host and on any
## client started with the flag. The host waits for the crew in the moving van,
## picks the job at the board (the bank; with --all-levels another target first,
## then back to the bank), calls the driver on the radio, and checks the
## arrival: CASING, everyone in the cargo, the target showing, the back open.
## Then Play again and back on the ride. Each peer prints "[ride-run] ..." as it
## sees each step; the host ends with "[ride-run] done: ...".

## How long the host waits in the van for clients to climb in (s).
const WAIT_FOR_CREW := 8.0
const HeistScript := preload("res://scripts/gameplay/heist.gd")

var _heist: Node
var _players: Node
var _seen := {}  # client: steps already printed


static func start(game: Node, heist: Node, players: Node) -> void:
	if game.has_node("DevRideRun"):
		return
	var run := DevRideRun.new()
	run.name = "DevRideRun"
	run._heist = heist
	run._players = players
	game.add_child(run)
	if game.multiplayer.is_server():
		run._host_script.call_deferred()


func _me() -> Node3D:
	return _players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D


func _aboard() -> String:
	var n := 0
	for p in _heist.get_players():
		if Ride.in_cargo(p.global_position):
			n += 1
	return "%d/%d" % [n, _heist.get_players().size()]


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()


func _host_script() -> void:
	await _until(func() -> bool: return _me() != null and _heist.riding(), 5.0)
	await _wait(1.0)
	var ride: Ride = _heist.get_ride()
	print("[ride-run] riding: level=%s hidden=%s street=%.1f m/s in cargo %s" % [_heist.level_id,
		not _heist.level.visible, ride.speed(), _aboard()])
	await _until(func() -> bool: return _heist.get_players().size() > 1, WAIT_FOR_CREW)
	await _until(func() -> bool: return _heist.crew_loading() == 0, 5.0)
	print("[ride-run] crew aboard: %s, loading %d" % [_aboard(), _heist.crew_loading()])
	# The job board: another target first when the board offers one, then the bank.
	var me := _me()
	var board := Levels.available()
	print("[ride-run] job board: %s" % ", ".join(board))
	var others := board.filter(func(t: String) -> bool: return t != "bank")  # the Head Office first, on the launch board
	for id: String in ([others[0], "bank"] if not others.is_empty() else ["bank"]):
		me.global_position = Vector3(-0.6, 0.1, DispatchVan.REAR_Z + DispatchVan.BULKHEAD_Z - 1.6)
		me.rotation.y = PI  # facing the bulkhead's boards
		await get_tree().physics_frame
		_heist.request_interact("job_board")  # opens the host's picker (game.gd)
		await _wait(1.5)  # the picker up for a moment, as a host reads it
		if id != _heist.level_id:
			_heist.request_job(id)
		var picker := get_tree().get_first_node_in_group("job_picker")
		if picker != null:
			picker.close()
		await _wait(1.5)
		print("[ride-run] picked %s: level=%s riding=%s hidden=%s brief=%d lines, in cargo %s" % [id, _heist.level_id,
			_heist.riding(), not _heist.level.visible, _heist.brief_panel_lines().size(), _aboard()])
	await _until(func() -> bool: return _heist.crew_loading() == 0, 6.0)
	# The radio: the van brakes, the doors open at the target.
	me.global_position = Vector3(HeistScript.VAN_RADIO.x - 0.9, 0.1, HeistScript.VAN_RADIO.z)
	me.rotation.y = -PI / 2.0  # facing the radio on the east wall
	await get_tree().physics_frame
	print("[ride-run] radio prompt: %s" % _heist.get_interaction("van_radio", 1).get("prompt", ""))
	_heist.request_interact("van_radio")
	print("[ride-run] radio: braking=%s phase=%s at %.1f s" % [ride.braking(), _heist.ride_phase(), Time.get_ticks_msec() / 1000.0])
	var arrived := await _until(func() -> bool: return _heist.is_active(), 5.0)
	await _wait(0.3)
	var tail := ride.get_node("Tailgate") as StaticBody3D
	print("[ride-run] arrived=%s at %s: state=%s in cargo %s shown=%s back open=%s" % [arrived, _heist.level_id,
		HeistScript.State.keys()[_heist.state], _aboard(), _heist.level.visible, tail.collision_layer == 0])
	await _wait(2.5)
	_heist.restart_heist(_heist.pick_seed())
	await _wait(1.0)
	print("[ride-run] play again: riding=%s in cargo %s hidden=%s cash=%d" % [_heist.riding(), _aboard(),
		not _heist.level.visible, _heist.cash])
	var ok: bool = arrived and _heist.riding() and _aboard().get_slice("/", 0) == _aboard().get_slice("/", 1)
	print("[ride-run] done: ok=%s crew=%d" % [ok, _heist.get_players().size()])


## Every client with the flag: print what this machine sees, once per step.
func _process(_delta: float) -> void:
	if multiplayer.is_server() or _heist == null or _me() == null:
		return
	var me := _me()
	if _heist.riding() and not _seen.has("ride"):
		_seen.ride = true
		print("[ride-run] client riding: level=%s in cargo=%s hidden=%s" % [_heist.level_id,
			Ride.in_cargo(me.global_position), not _heist.level.visible])
	if _seen.has("ride") and _heist.level_id != _seen.get("level", _heist.level_id):
		print("[ride-run] client sees the pick: %s (in cargo=%s)" % [_heist.level_id, Ride.in_cargo(me.global_position)])
	_seen.level = _heist.level_id
	if _heist.ride_phase() == "braking" and not _seen.has("brake"):
		_seen.brake = true
		print("[ride-run] client: the van brakes")
	if _heist.is_active() and not _seen.has("arrive"):
		_seen.arrive = true
		print("[ride-run] client arrived at %s: in cargo=%s shown=%s" % [_heist.level_id,
			Ride.in_cargo(me.global_position), _heist.level.visible])
	if _seen.has("arrive") and _heist.riding() and not _seen.has("again"):
		_seen.again = true
		print("[ride-run] client back on the ride: in cargo=%s hidden=%s" % [Ride.in_cargo(me.global_position),
			not _heist.level.visible])
