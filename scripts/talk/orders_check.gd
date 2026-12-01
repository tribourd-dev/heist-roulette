extends Node
## --dev-orders-host (host, #383): the host's half of the `talk_orders`
## scenario (tools/talk_check.sh): spoken orders at gunpoint, played by a
## joined client. On top of the talk lobby (--talk-lobby): Customer1 (calm)
## and Customer2 (bold) stand still in the hall, the client is handed the
## pistol, then the host just watches: the client aims and talks (real ADS
## input, TalkNet.say with its aim point) and SpokenOrders decides. At the end
## it prints every civilian's state (the client checks its synced copy as it goes).
## Prints "[orders-host] ..." lines.

## Where the two customers wait (small bank, layout 0).
const C1_AT := Vector3(-0.5, 0, -4.0)
const C2_AT := Vector3(4.5, 0, -6.5)

var _heist: Node
var _players: Node


static func start(game: Node, heist: Node, players: Node) -> void:
	if game.has_node("OrdersCheck"):
		return
	var n: Node = load("res://scripts/talk/orders_check.gd").new()
	n.name = "OrdersCheck"
	n._heist = heist
	n._players = players
	game.add_child(n)


func _ready() -> void:
	_run()


func _until(cond: Callable, max_s: float) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call():
			return true
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return cond.call()


func _npc(n: String) -> Civilian:
	return _heist.level.find_child(n, true, false) as Civilian if _heist.level != null else null


func _client() -> Node3D:
	for p in _heist.get_players():
		if p.name != "1":
			return p
	return null


func _director() -> TalkDirector:
	return _heist.get_node_or_null("TalkDirector") as TalkDirector


func _run() -> void:
	if not await _until(func() -> bool: return _heist.is_active() and _npc("Customer1") != null and _npc("Customer2") != null, 60.0):
		print("[orders-host] FAIL: no heist")
		return
	if not await _until(func() -> bool: return _director() != null and _director().brain != null and _director().brain.is_ready(), 150.0):
		print("[orders-host] FAIL: the brain never got ready")
		return
	print("[orders-host] brain ready: %s" % _director().brain.brain_name())
	var me: Node3D = _players.get_node_or_null("1")
	if me != null:
		me.global_position = Vector3(7.0, 0.1, -2.0)  # out of everyone's way
	if not await _until(func() -> bool: return _client() != null, 120.0):
		print("[orders-host] FAIL: no client")
		return
	var cid: int = _client().name.to_int()
	_set_up(cid)
	var orders: SpokenOrders = _heist.get_node("SpokenOrders")
	await _until(func() -> bool: return orders.applied > 0, 120.0)
	await _until(func() -> bool: return _client() == null, 200.0)  # the client finishes its checks
	_dump()
	print("[orders-host] done orders=%d model_requests=%d order_requests=%d" % [orders.applied, TalkLog.requests, orders.brain_requests])
	await get_tree().create_timer(1.0).timeout
	Network.leave_game()
	get_tree().quit()


func _set_up(cid: int) -> void:
	var c1 := _npc("Customer1")
	var c2 := _npc("Customer2")
	for pair: Array in [[c1, C1_AT, "calm"], [c2, C2_AT, "bold"]]:
		var c: Civilian = pair[0]
		c.temperament = pair[2]
		c.global_position = pair[1]
		c.net_position = c.global_position
		c.send_to([pair[1]] as Array[Vector3])  # stand there
		c.rotation.y = 0.0
	for t in _heist.get_tools():
		if t.tool_id == "pistol":
			t.carried_by = cid
			break
	print("[orders-host] set: Customer1 calm at (%.1f, %.1f), Customer2 bold at (%.1f, %.1f), pistol to %d" % [
		C1_AT.x, C1_AT.z, C2_AT.x, C2_AT.z, cid])


## Every civilian's state, for the client's report to compare.
func _dump() -> void:
	for c: Civilian in _heist.get_civilians():
		print("[orders] state npc=%s cstate=%d surrendered=%s floored=%s" % [c.name, c.cstate, c.surrendered, c.floored])
