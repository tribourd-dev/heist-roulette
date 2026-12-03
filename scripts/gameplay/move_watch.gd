extends Node
## Host-only movement watch (#255): feeds each remote player's synced
## position to MoveGuard once per physics frame, and remembers who's paused.
## A child of the heist; heist.move_ok() asks it. The host's own player and
## tutorial bots are never checked (heist.move_ok trusts them).

var heist: Node
var _states := {}  # peer -> MoveGuard state
var _hooked := {}  # peer -> true once their Sync signal is connected
var _dirty := {}   # peers whose position arrived this frame
var _grace_until_all := -INF


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## One position update for `peer` at host time `now`.
func observe(peer: int, pos: Vector3, now: float) -> void:
	if not _states.has(peer):
		_states[peer] = {}
		if now < _grace_until_all:
			_states[peer].grace_until = _grace_until_all
	var s: Dictionary = _states[peer]
	var from: Vector3 = s.get("pos", pos)
	var dt := now - float(s.get("t", now))
	if MoveGuard.step(s, pos, now):
		print("[move-guard] peer %d moved %.1f m in %.2f s: actions paused" % [peer,
			Vector2(pos.x - from.x, pos.z - from.z).length(), dt])
		if heist != null:
			heist.on_move_violation(peer, from)


func is_paused(peer: int, now := -1.0) -> bool:
	var s: Dictionary = _states.get(peer, {})
	return MoveGuard.paused(s, now if now >= 0.0 else _now())


## A respawn or level change the host started: accept any jump for a while.
func grace_all(now := -1.0) -> void:
	var t := now if now >= 0.0 else _now()
	_grace_until_all = t + MoveGuard.GRACE
	for s in _states.values():
		MoveGuard.grace(s, t)


## Host: one player's jump is the host's doing (a limp body, #411): accept it for a while.
func grace(peer: int, now := -1.0) -> void:
	MoveGuard.grace(_states.get_or_add(peer, {}), now if now >= 0.0 else _now())


func forget(peer: int) -> void:
	_states.erase(peer)
	_hooked.erase(peer)
	_dirty.erase(peer)


func reset() -> void:
	_states.clear()
	_dirty.clear()
	_grace_until_all = -INF


func _physics_process(_delta: float) -> void:
	if heist == null or not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	var me := multiplayer.get_unique_id()
	for p in heist.get_players():
		var id := str(p.name).to_int()
		if id == me or _hooked.has(id) or Network.is_bot(id):
			continue
		var sync: Node = p.get_node_or_null("Sync")
		if sync == null:
			continue
		_hooked[id] = true
		sync.synchronized.connect(func() -> void: _dirty[id] = true)
		MoveGuard.grace(_states.get_or_add(id, {}), _now())  # a fresh body
	if _dirty.is_empty():
		return
	var now := _now()
	for id in _dirty:
		var p = heist.get_player(id)
		if p != null:
			observe(id, p.net_position, now)
	_dirty.clear()
