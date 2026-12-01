class_name DevStatueRun
extends Node
## Dev helpers for "One More Thing" (the Founder's Statue, founder_statue.gd).
##
## --one-more-thing (host): the bank on layout 0 with no saboteur, started at
## once with the score line's worth of loot already in the van, and everyone
## (late joiners too) spawned in the hall by the statue. Play again starts the
## next heist by itself. This node tops up the loot and unmasks late joiners.
##
## --dev-statue-run (host and one joined client): both sides play the encounter
## with real input and the real network path, and print "[statue-run] ..."
## lines to compare: the client carries (a clang at the door, the host steadies
## it, sideways through the door, a drop), then the host carries (a clang, the
## client steadies it, a clang and a crash), then the client carries it to the
## van, and the van leaves. Guards and civilians stand still for it.

const HeistScript := preload("res://scripts/gameplay/heist.gd")
const TARGET := "item:" + FounderStatue.NODE_NAME
## Where the crew spawns with --one-more-thing: the hall, facing the plinth.
const HALL_SPAWNS: Array[Vector3] = [Vector3(-3.4, 0.1, -4.2), Vector3(-1.6, 0.1, -4.6), Vector3(-5.2, 0.1, -4.6), Vector3(-0.4, 0.1, -3.6)]

var _game: Node
var _heist: Node
var _players: Node
var _scripted := false
var _started := false
var _restart_in := -1.0
var _was_state := -1
var _seen := {}
var _last := ""
var _pos_t := 0.0
var _result_said := false


static func start(game: Node, heist: Node, players: Node) -> void:
	if game.has_node("DevStatueRun"):
		return
	var run := DevStatueRun.new()
	run.name = "DevStatueRun"
	run._game = game
	run._heist = heist
	run._players = players
	run._scripted = Network.dev_statue_run
	game.add_child(run)


## Pure: where player number `index` spawns, and facing the statue.
static func hall_spawn(index: int) -> Dictionary:
	var pos: Vector3 = HALL_SPAWNS[maxi(index, 0) % HALL_SPAWNS.size()]
	var d := FounderStatue.PLINTH_AT - pos
	return {"pos": pos, "yaw": atan2(-d.x, -d.z)}


## Host: put vault bags in the van until the score line is met. Returns the cash.
static func prefill(heist: Node) -> int:
	var i: int = heist._secured_count
	for b in heist.get_bags():
		if heist.cash >= heist.score_line():
			break
		if b.kind != "vault" or b.secured or b.carried_by != 0:
			continue
		b.secured = true
		b.locked = false
		heist.cash += b.value
		b.global_position = Vector3(-0.7 + (i % 3) * 0.7, 2.55, 8.6 + ((i / 3) % 3) * 1.2)
		i += 1
	heist._secured_count = i
	return heist.cash


func _ready() -> void:
	if _scripted:
		Network.dev_virtual_capture = true  # our own player takes the script's key presses


func _physics_process(delta: float) -> void:
	if _heist == null or not is_instance_valid(_heist):
		return
	if multiplayer.is_server():
		_host_upkeep(delta)
	if _scripted:
		_observe(delta)
		if not _started and _ready_to_run():
			_started = true
			if multiplayer.is_server():
				_host_script()
			else:
				_client_script()


func _host_upkeep(delta: float) -> void:
	var state: int = _heist.state
	if state != _was_state:
		if state == HeistScript.State.CASING and _was_state in [-1, HeistScript.State.STAGING]:
			print("[one-more-thing] heist on: $%d of the $%d score line already in the van" % [prefill(_heist), _heist.score_line()])
		elif state == HeistScript.State.STAGING and _was_state != -1 and not _scripted:
			_restart_in = 1.5  # Play again: straight back in
		_was_state = state
	if _restart_in > 0.0:
		_restart_in -= delta
		if _restart_in <= 0.0 and _heist.is_staging():
			_heist.start_heist()
	# Someone who joined after the start is a customer like everyone else.
	if _heist.is_active():
		for p in _heist.get_players():
			var id: int = p.name.to_int()
			if _seen.has(id):
				continue
			_seen[id] = true
			if _heist.casing_enabled and _heist.state == HeistScript.State.CASING and not id in _heist.unmasked_ids \
					and not _heist.unmasked_ids.is_empty():
				_heist.unmasked_ids.append(id)
	else:
		_seen.clear()


# --- The scripted run (both peers) ----------------------------------------------------

func _statue() -> FounderStatue:
	return FounderStatue.of(_heist)


func _me() -> CharacterBody3D:
	return _players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


func _other() -> Node3D:
	for p in _heist.get_players():
		if p.name.to_int() != multiplayer.get_unique_id():
			return p
	return null


func _ready_to_run() -> bool:
	return _heist.is_active() and _statue() != null and _me() != null and _other() != null


func _say(text: String) -> void:
	var s := _statue()
	var me := _me()
	print("[statue-run] %s | statue=%s carried_by=%d wobbling=%s dents=%d value=$%d secured=%s cash=$%d me=%s" % [text,
		FounderStatue._fmt(s.global_position) if s != null else "-", s.carried_by if s != null else 0,
		s.wobbling if s != null else false, s.dents if s != null else 0, s.value if s != null else 0,
		s.secured if s != null else false, _heist.cash, FounderStatue._fmt(me.global_position) if me != null else "-"])


## Every change of the statue's synced state, and where it is twice a second
## while it's carried: the lines to compare between the two logs.
func _observe(delta: float) -> void:
	var s := _statue()
	if s == null:
		return
	var key := "%d/%s/%d/%s" % [s.carried_by, s.wobbling, s.dents, s.secured]
	if key != _last:
		_last = key
		_say("state")
	_pos_t += delta
	if _pos_t >= 0.5 and s.carried_by != 0:
		_pos_t = 0.0
		_say("carried")
	if not _result_said and _heist.state in [HeistScript.State.ESCAPED, HeistScript.State.FAILED]:
		_result_said = true
		await get_tree().create_timer(1.0).timeout
		var results = _game.get("_results")
		print("[statue-run] END state=%s results_visible=%s cash=$%d\n[statue-run] result: %s" % [HeistScript.State.keys()[_heist.state],
			results.visible if results != null else "?", _heist.cash, I18n.show(_heist.result_text).replace("\n", " | ")])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Wait until `cond` holds (true) or `timeout` seconds pass (false).
func _until(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return cond.call()


func _place(pos: Vector3, yaw: float) -> void:
	var me := _me()
	me.velocity = Vector3.ZERO
	me.global_position = pos
	me.rotation.y = yaw
	await get_tree().physics_frame
	await get_tree().physics_frame


## Hold a movement key until `cond` holds or `timeout` passes.
func _walk(action: String, cond: Callable, timeout: float) -> bool:
	Input.action_press(action)
	var ok := await _until(cond, timeout)
	Input.action_release(action)
	return ok


## Hold E on the statue the way a player does: the host times a client's hold.
func _grab() -> bool:
	var me_id := multiplayer.get_unique_id()
	await _wait(0.5)  # the host sees us where we now stand (it draws us a moment behind)
	_heist.request_hold_start.rpc_id(1, TARGET)
	await _wait(FounderStatue.GRAB_TIME + 0.25)
	_heist.request_interact.rpc_id(1, TARGET)
	return await _until(func() -> bool: return _statue().carried_by == me_id, 3.0)


## Walk the statue into the front door's frame, face on, until it clangs.
func _ram(from: Vector3, yaw: float) -> bool:
	await _place(from, yaw)
	var s := _statue()
	var dents := s.dents
	return await _walk("move_up", func() -> bool: return s.wobbling or s.dents != dents or s.carried_by == 0, 3.0)


func _client_script() -> void:
	var s := _statue()
	var me := _me()
	var id := multiplayer.get_unique_id()
	await _wait(2.0)
	_say("client: start")
	# 1. The client carries; the host spots.
	await _place(Vector3(-3.4, 0.1, -2.9), PI)
	var got := await _grab()
	await _wait(0.2)
	_say("client: grabbed=%s collider=%s" % [got, me.has_node(FounderStatue.COLLIDER_NAME)])
	await _ram(Vector3(0, 0.1, -3.2), PI)
	_say("client: face-on at the door, stopped at z=%.2f (the wall is at z=-0.15)" % me.global_position.z)
	# Keep moving (backing off) so only the host's hand steadies it.
	await _walk("move_down", func() -> bool: return not s.wobbling, 1.4)
	_say("client: after the host's hand")
	await _wait(0.5)
	# Sideways: facing west, the statue along the door's axis, shuffling south.
	await _place(Vector3(0.3, 0.1, -2.2), PI / 2.0)
	var passed := await _walk("move_left", func() -> bool: return me.global_position.z >= 3.0, 8.0)
	_say("client: sideways through the door passed=%s" % passed)
	await _wait(0.6)
	_say("client: standing still outside")
	_heist.request_drop.rpc_id(1)
	await _until(func() -> bool: return s.carried_by == 0, 3.0)
	await _wait(0.5)
	_say("client: dropped, collider=%s" % me.has_node(FounderStatue.COLLIDER_NAME))
	await _place(Vector3(2.6, 0.1, 3.2), 0.0)
	# 2. The host carries; we spot: steady it at its first clang.
	if await _until(func() -> bool: return s.carried_by == 1 and s.wobbling, 30.0):
		s.request_interact.rpc_id(1, TARGET)
		await _until(func() -> bool: return not s.wobbling, 2.0)
		_say("client: steadied the host's statue")
	# 3. After the host's crash: carry it to the van.
	if not await _until(func() -> bool: return s.dents >= 1 and s.carried_by == 0, 40.0):
		_say("client: no crash seen")
		return
	await _wait(1.0)
	_say("client: sees the crash")
	await _place(Vector3(s.global_position.x, 0.1, s.global_position.z + 1.7), 0.0)
	got = await _grab()
	await _wait(0.3)
	_say("client: grabbed the dented statue=%s (made room: stepped to z=%.2f)" % [got, me.global_position.z])
	# Face-on doesn't fit between the portico columns either: sideways to the van.
	await _place(Vector3(0.3, 0.1, 2.9), PI / 2.0)
	await _walk("move_left", func() -> bool: return s.secured or s.carried_by != id, 8.0)
	await _wait(0.5)
	_say("client: at the van")


func _host_script() -> void:
	var s := _statue()
	var me := _me()
	for g: Node in _heist.level.guards:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c: Node in _heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	print("[statue-run] ready: guards and civilians still")
	await _place(Vector3(2.2, 0.1, -3.4), PI)
	# 1. The client carries; we spot: steady it at its first clang.
	if await _until(func() -> bool: return s.carried_by > 1 and s.wobbling, 30.0):
		_say("host: steady -> %s" % s.steady(1))
	# 2. Once it's dropped outside, we carry.
	if not await _until(func() -> bool: return s.carried_by == 0 and s.global_position.z > 1.5, 40.0):
		_say("host: it never got outside")
		return
	await _wait(1.0)
	_say("host: sees the drop")
	await _place(Vector3(s.global_position.x + 1.6, 0.1, s.global_position.z), PI / 2.0)
	_heist.request_interact(TARGET)
	await _wait(0.3)
	_say("host: grabbed=%s collider=%s" % [s.carried_by == 1, me.has_node(FounderStatue.COLLIDER_NAME)])
	await _ram(Vector3(0, 0.1, 1.4), 0.0)
	_say("host: face-on from outside, stopped at z=%.2f (the wall is at z=0.15)" % me.global_position.z)
	await _walk("move_right", func() -> bool: return not s.wobbling, 1.4)  # moving, so only the client's hand steadies it
	_say("host: after the client's hand")
	await _wait(0.8)
	# Double down: clang, back off, ram again while it wobbles.
	for attempt in 6:
		if s.dents > 0 or s.carried_by != 1:
			break
		await _ram(Vector3(0, 0.1, 1.4), 0.0)
		await _walk("move_down", func() -> bool: return false, 0.45)
		await _walk("move_up", func() -> bool: return s.dents > 0, 0.8)
	await _wait(0.5)
	_say("host: crashed")
	await _place(Vector3(2.0, 0.1, 5.6), 0.0)
	# 3. The client carries it to the van; then the van leaves.
	if not await _until(func() -> bool: return s.secured, 40.0):
		_say("host: the statue never reached the van")
	await _wait(1.0)
	_say("host: at the van")
	_heist.request_interact("van")
	await _wait(1.5)
	print("[statue-run] done")
