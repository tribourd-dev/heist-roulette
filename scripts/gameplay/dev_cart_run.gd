class_name DevCartRun
extends Node
## --dev-cart-run (host and one joined client, both with the flag; #339): the
## two-person gold cart with real movement input and the real network path.
## The host opens the vault (scripted), freezes the guards and civilians, and
## pushes the cart alone (the crawl); the client grabs the other side; both
## walk (the pair's pace); the client steers away until it lurches; the host
## takes it to the van. Both print "[cart-run] ..." lines to compare, among
## them where each sees the cart every second. Ends "[cart-run] done" on the host.

const TARGET := "item:" + GoldCart.NODE_NAME

var _heist: Node
var _players: Node
var _started := false
var _t := 0.0
var _done_walk := false


static func start(game: Node, heist: Node, players: Node) -> void:
	if game.has_node("DevCartRun"):
		return
	var run := DevCartRun.new()
	run.name = "DevCartRun"
	run._heist = heist
	run._players = players
	game.add_child(run)


func _ready() -> void:
	Network.dev_virtual_capture = true  # our own player takes the script's key presses


func _cart() -> GoldCart:
	return GoldCart.of(_heist)


func _me() -> CharacterBody3D:
	return _players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D


func _other() -> Node3D:
	for p in _heist.get_players():
		if p.name.to_int() != multiplayer.get_unique_id():
			return p
	return null


func _physics_process(delta: float) -> void:
	if _heist == null or not is_instance_valid(_heist):
		return
	_t += delta
	if _t >= 1.0 and _cart() != null and _cart().carried_by != 0:
		_t = 0.0
		var c := _cart()
		print("[cart-run] cart at (%.1f, %.1f) carried_by=%d helper=%d lurch=%s" % [c.global_position.x, c.global_position.z,
			c.carried_by, c.helper, c.lurch_left > 0.0])
	if multiplayer.is_server() and _heist.is_staging() and _other() != null and not _started:
		_heist.start_heist()  # both of us in staging first: a late joiner would only spectate
	# The cart is in the target, built once the heist starts (#555: not on the ride).
	if not _started and _heist.is_active() and _me() != null and _other() != null and _cart() != null:
		_started = true
		if multiplayer.is_server():
			_host_script()
		else:
			_client_script()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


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


## Hold `action` for `seconds`; returns the flat distance walked.
func _walk_for(action: String, seconds: float) -> float:
	var me := _me()
	var from := me.global_position
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)
	return Vector2(me.global_position.x - from.x, me.global_position.z - from.z).length()


func _host_script() -> void:
	var cart := _cart()
	_heist.vault_open = true  # scripted: the run is about the cart
	for g in _heist.get_guards():
		g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in _heist.get_civilians():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(1.0)
	# North of the cart, facing south (+z: the vault door), and push.
	await _place(cart.global_position + Vector3(0, -0.3, -1.0), PI)
	await _wait(0.5)
	_heist.request_hold_start.rpc_id(1, TARGET)
	await _wait(GoldCart.GRAB_TIME + 0.25)
	_heist.request_interact.rpc_id(1, TARGET)
	var pushing := await _until(func() -> bool: return cart.carried_by == 1, 3.0)
	print("[cart-run] host pushing alone: %s" % pushing)
	var alone := await _walk_for("move_up", 1.5)
	print("[cart-run] alone: %.2f m/s (crawl %.1f)" % [alone / 1.5, GoldCart.CRAWL_SPEED])
	var joined := await _until(func() -> bool: return cart.helper != 0, 15.0)
	print("[cart-run] the client took the other side: %s" % joined)
	await _wait(0.6)
	var clean := [true]
	var watch := func() -> void:
		while clean[0] and cart.helper != 0 and not _done_walk:
			if cart.lurch_left > 0.0:
				clean[0] = false
			await get_tree().physics_frame
	_done_walk = false
	watch.call()
	var pair := await _walk_for("move_up", 1.5)
	_done_walk = true
	print("[cart-run] together: %.2f m/s (pair %.1f), no lurch while walking together: %s" % [pair / 1.5, GoldCart.PAIR_SPEED, clean[0]])
	await _until(func() -> bool: return cart.lurch_left <= 0.0, 2.0)
	var lurched := await _until(func() -> bool: return cart.lurch_left > 0.0, 6.0)
	print("[cart-run] it lurched when the client steered away: %s" % lurched)
	await _wait(2.0)
	# To the van (a teleport: the route out is the level's business, #259 checks it).
	await _place(Vector3(0, 0.1, 5.4), PI)
	var secured := await _until(func() -> bool: return cart.secured, 3.0)
	print("[cart-run] done: secured=%s cash=$%d" % [secured, _heist.cash])


func _client_script() -> void:
	var cart := _cart()
	var me_id := multiplayer.get_unique_id()
	await _until(func() -> bool: return cart.carried_by != 0, 20.0)
	await _wait(2.4)  # the host's crawl (1.5 s): take the other side once it has stopped
	var host := _other()
	# Behind the host (facing south, so behind is -z): the vault door is 2 m wide,
	# so a pair goes through it in line, not side by side.
	await _place(host.global_position + Vector3(0, 0, -1.2), PI)
	await _wait(MoveGuard.PAUSE + 0.4)  # the host refuses actions just after a teleport (#255)
	_heist.request_hold_start.rpc_id(1, TARGET)
	await _wait(GoldCart.JOIN_TIME + 0.25)
	cart.request_interact.rpc_id(1, TARGET)
	var joined := await _until(func() -> bool: return cart.helper == me_id, 3.0)
	print("[cart-run] client grabbed the other side: %s" % joined)
	await _wait(0.6)
	var mine := await _walk_for("move_up", 1.5)
	print("[cart-run] client walked at %.2f m/s on its own machine (pair %.1f)" % [mine / 1.5, GoldCart.PAIR_SPEED])
	await _wait(0.4)
	await _until(func() -> bool: return cart.lurch_left <= 0.0, 2.0)  # a fresh lurch, not an old one
	var apart := 0.0
	Input.action_press("move_right")
	var lurched := await _until(func() -> bool: return cart.lurch_left > 0.0, 2.0)
	Input.action_release("move_right")
	apart = _me().global_position.distance_to(host.global_position)
	print("[cart-run] client steered away: lurched=%s (%.1f m apart)" % [lurched, apart])
