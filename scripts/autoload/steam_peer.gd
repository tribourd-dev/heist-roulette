class_name SteamPeer
extends MultiplayerPeerExtension
## Our own Steam transport (online & voice spec §3, #126): carries Godot's
## high-level multiplayer (RPCs, synchronizers, spawners) over Steam Networking
## Messages, which always go through Steam Datagram Relay. Star topology like
## ENet: clients talk only to the host (peer 1); SceneMultiplayer relays
## client-to-client traffic through the host.
##
## Steam channel 0 carries control messages (var_to_bytes dictionaries):
##   HELLO {v}            client -> host, repeated every second until answered
##   WELCOME {id, map}    host -> client: your peer id + the Steam id -> peer id map
##   REJECT {why}         host -> client: "version", "not_in_lobby" or "full"
##   MAP {map}            host -> clients when someone joins or leaves
##   PING                 both ways every second (keep-alive)
##   BYE                  either side, on close()
## Godot channel N goes on Steam channel N + 1, as [from peer id: 4][mode: 1][data].
##
## The host trusts only Steam ids it welcomed (from its lobby); a client trusts
## only the host. Anyone silent for TIMEOUT_MS is dropped.

## Godot channels we carry (0..MAX_CHANNELS-1). SceneMultiplayer uses 0 plus any
## custom RPC channels.
const MAX_CHANNELS := 4
const PING_EVERY_MS := 1000
const TIMEOUT_MS := 10000
const MAX_PER_POLL := 64
const HEADER := 5

## The host left: "bye" (it closed) or "timeout" (it went silent). Client only.
signal closed_by_host(reason: String)
## The host refused us: "version", "not_in_lobby" or "full". Client only.
signal rejected(reason: String)

## Steam id -> peer id for everyone in the session (host included as 1).
var steam_to_peer := {}
## Overridable for tests: the version this peer says it speaks.
var protocol_version := Network.PROTOCOL_VERSION
## Host: how many clients may connect.
var max_clients := Network.MAX_PLAYERS - 1

var _svc  # SteamService (or a test instance)
var _now: Callable
var _is_host := false
var _status := MultiplayerPeer.CONNECTION_DISCONNECTED
var _unique_id := 0
var _host_steam := 0
var _lobby_members := Callable()
var _target := 0
var _channel := 0
var _mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _refusing := false
var _inbox: Array[Dictionary] = []  # {data, from, channel, mode}
var _last_heard := {}  # steam id -> msec
var _last_ping := 0
var _last_hello := -PING_EVERY_MS


func _init(steam_service = null, clock := Callable()) -> void:
	_svc = steam_service if steam_service != null else SteamService
	_now = clock if clock.is_valid() else Time.get_ticks_msec
	_svc.session_requested.connect(_on_session_requested)


# --- Setup ---------------------------------------------------------------------------

## Host a session. `lobby_members() -> Array[int]`: Steam ids allowed to connect.
func create_host(lobby_members: Callable) -> Error:
	_is_host = true
	_unique_id = 1
	_lobby_members = lobby_members
	steam_to_peer = {_svc.my_steam_id(): 1}
	_status = MultiplayerPeer.CONNECTION_CONNECTED
	return OK


## Join the session hosted by `host_steam_id`.
func create_client(host_steam_id: int) -> Error:
	_is_host = false
	_host_steam = host_steam_id
	_status = MultiplayerPeer.CONNECTION_CONNECTING
	_last_heard[host_steam_id] = _now.call()
	return OK


# --- MultiplayerPeerExtension ----------------------------------------------------------

func _poll() -> void:
	if _status == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	var now: int = _now.call()
	for m in _svc.receive_messages(0, MAX_PER_POLL):
		_on_control(m.steam_id, bytes_to_var(m.data), now)
	for ch in MAX_CHANNELS:
		for m in _svc.receive_messages(ch + 1, MAX_PER_POLL):
			_on_data(m.steam_id, m.data, ch, now)
	if _status == MultiplayerPeer.CONNECTION_CONNECTING and now - _last_hello >= PING_EVERY_MS:
		_last_hello = now
		_control(_host_steam, {"t": "HELLO", "v": protocol_version})
	if _status == MultiplayerPeer.CONNECTION_CONNECTED and now - _last_ping >= PING_EVERY_MS:
		_last_ping = now
		for sid in _remote_steam_ids():
			_control(sid, {"t": "PING"})
	_check_timeouts(now)


func _put_packet_script(buffer: PackedByteArray) -> Error:
	if _status != MultiplayerPeer.CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	var reliable := _mode != MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	if not _is_host:
		_send_data(_host_steam, buffer, _channel, reliable)  # everything goes via the host
		return OK
	for sid in _remote_steam_ids():
		var pid: int = steam_to_peer[sid]
		if _target == 0 or _target == pid or (_target < 0 and -_target != pid):
			_send_data(sid, buffer, _channel, reliable)
	return OK


func _get_packet_script() -> PackedByteArray:
	return _inbox.pop_front().data if not _inbox.is_empty() else PackedByteArray()


func _get_available_packet_count() -> int:
	return _inbox.size()


func _get_packet_peer() -> int:
	return _inbox[0].from if not _inbox.is_empty() else 0


func _get_packet_channel() -> int:
	return _inbox[0].channel if not _inbox.is_empty() else 0


func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return _inbox[0].mode if not _inbox.is_empty() else MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _get_max_packet_size() -> int:
	return 512 * 1024 - HEADER


func _set_transfer_channel(channel: int) -> void:
	_channel = clampi(channel, 0, MAX_CHANNELS - 1)


func _get_transfer_channel() -> int:
	return _channel


func _set_transfer_mode(mode: MultiplayerPeer.TransferMode) -> void:
	_mode = mode


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _mode


func _set_target_peer(peer: int) -> void:
	_target = peer


func _get_unique_id() -> int:
	return _unique_id


func _is_server() -> bool:
	return _is_host


func _is_server_relay_supported() -> bool:
	return true


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _status


func _set_refuse_new_connections(enable: bool) -> void:
	_refusing = enable


func _is_refusing_new_connections() -> bool:
	return _refusing


func _close() -> void:
	for sid in _remote_steam_ids() if _status == MultiplayerPeer.CONNECTION_CONNECTED else [_host_steam]:
		if sid != 0:
			_control(sid, {"t": "BYE"})
	_status = MultiplayerPeer.CONNECTION_DISCONNECTED
	_inbox.clear()
	_last_heard.clear()


func _disconnect_peer(peer: int, _force: bool) -> void:
	for sid in steam_to_peer.keys():
		if steam_to_peer[sid] == peer and peer != 1:
			_control(sid, {"t": "BYE"})
			_drop(sid)


# --- Internals -------------------------------------------------------------------------

## Steam drops a user's messages until their session is accepted: the host lets in
## lobby members, a client only its host.
func _on_session_requested(sid: int) -> void:
	var ok := false
	if _is_host:
		ok = _status == MultiplayerPeer.CONNECTION_CONNECTED and sid in _lobby_members.call()
	else:
		ok = _status != MultiplayerPeer.CONNECTION_DISCONNECTED and sid == _host_steam
	if ok:
		_svc.accept_session(sid)


func _on_control(sid: int, msg, now: int) -> void:
	if not msg is Dictionary or not msg.has("t"):
		return
	if _is_host:
		_host_control(sid, msg, now)
	elif sid == _host_steam:
		_client_control(msg, now)


func _host_control(sid: int, msg: Dictionary, now: int) -> void:
	match msg.t:
		"HELLO":
			if steam_to_peer.has(sid):
				_control(sid, {"t": "WELCOME", "id": steam_to_peer[sid], "map": steam_to_peer})
				return
			var why := ""
			if int(msg.get("v", -1)) != Network.PROTOCOL_VERSION:
				why = "version"
			elif not sid in _lobby_members.call():
				why = "not_in_lobby"
			elif _refusing or _remote_steam_ids().size() >= max_clients:
				why = "full"
			if why != "":
				_control(sid, {"t": "REJECT", "why": why})
				return
			var pid := _new_peer_id()
			steam_to_peer[sid] = pid
			_last_heard[sid] = now
			_control(sid, {"t": "WELCOME", "id": pid, "map": steam_to_peer})
			_broadcast_map(sid)
			peer_connected.emit(pid)
		"PING":
			if steam_to_peer.has(sid):
				_last_heard[sid] = now
		"BYE":
			if steam_to_peer.has(sid):
				_drop(sid)


func _client_control(msg: Dictionary, now: int) -> void:
	_last_heard[_host_steam] = now
	match msg.t:
		"WELCOME":
			if _status != MultiplayerPeer.CONNECTION_CONNECTING:
				return
			_unique_id = int(msg.id)
			steam_to_peer = msg.map
			_status = MultiplayerPeer.CONNECTION_CONNECTED
			peer_connected.emit(1)
		"REJECT":
			_status = MultiplayerPeer.CONNECTION_DISCONNECTED
			rejected.emit(str(msg.get("why", "")))
		"MAP":
			steam_to_peer = msg.map
		"BYE":
			_lose_host("bye")


func _on_data(sid: int, data: PackedByteArray, ch: int, now: int) -> void:
	if data.size() < HEADER:
		return
	var from := 0
	if _is_host:
		if not steam_to_peer.has(sid):
			return  # never welcomed: dropped (Review Focus 1)
		from = steam_to_peer[sid]  # trust our map, not the header
	else:
		if sid != _host_steam or _status != MultiplayerPeer.CONNECTION_CONNECTED:
			return
		from = 1
	_last_heard[sid] = now
	var mode: int = data.decode_u8(4)
	_inbox.append({"data": data.slice(HEADER), "from": from, "channel": ch, "mode": mode})


func _check_timeouts(now: int) -> void:
	if _is_host:
		for sid in _remote_steam_ids():
			if now - int(_last_heard.get(sid, now)) > TIMEOUT_MS:
				_drop(sid)
	elif now - int(_last_heard.get(_host_steam, now)) > TIMEOUT_MS:
		if _status == MultiplayerPeer.CONNECTION_CONNECTED:
			_lose_host("timeout")
		else:
			_status = MultiplayerPeer.CONNECTION_DISCONNECTED  # never answered
			rejected.emit("timeout")


func _lose_host(reason: String) -> void:
	if _status == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	_status = MultiplayerPeer.CONNECTION_DISCONNECTED
	closed_by_host.emit(reason)  # first, so Network knows why before Godot's server_disconnected
	peer_disconnected.emit(1)


## Host: forget `sid` and tell Godot and everyone else.
func _drop(sid: int) -> void:
	var pid: int = steam_to_peer.get(sid, 0)
	steam_to_peer.erase(sid)
	_last_heard.erase(sid)
	if pid != 0:
		_broadcast_map(0)
		peer_disconnected.emit(pid)


func _broadcast_map(except_sid: int) -> void:
	for sid in _remote_steam_ids():
		if sid != except_sid:
			_control(sid, {"t": "MAP", "map": steam_to_peer})


func _remote_steam_ids() -> Array:
	if not _is_host:
		return [_host_steam] if _status == MultiplayerPeer.CONNECTION_CONNECTED else []
	return steam_to_peer.keys().filter(func(sid: int) -> bool: return steam_to_peer[sid] != 1)


func _new_peer_id() -> int:
	var used := steam_to_peer.values()
	while true:
		var pid := randi_range(2, 2147483647)
		if not pid in used:
			return pid
	return 2


func _control(sid: int, msg: Dictionary) -> void:
	_svc.send_message(sid, var_to_bytes(msg), 0, true)


## Send a Godot packet to `sid` on Godot channel `ch`. (Also used by tests to forge traffic.)
func _send_data(sid: int, buffer: PackedByteArray, ch: int, reliable: bool) -> void:
	var out := PackedByteArray()
	out.resize(HEADER)
	out.encode_s32(0, _unique_id)
	out.encode_u8(4, MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE)
	out.append_array(buffer)
	_svc.send_message(sid, out, ch + 1, reliable)
