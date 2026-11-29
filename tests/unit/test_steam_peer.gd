extends GutTest
## SteamPeer (#126): two peers talking over two FakeSteams on one hub.

const FakeSteam := preload("res://tests/unit/fake_steam.gd")
const SteamServiceScript := preload("res://scripts/autoload/steam_service.gd")

const HOST_SID := 11
const CLIENT_SID := 22
const STRANGER_SID := 33

var hub
var now := 0
var host: SteamPeer
var client: SteamPeer
var host_events: Array = []
var client_events: Array = []


func _svc(sid: int) -> Node:
	var svc = SteamServiceScript.new()
	add_child_autofree(svc)
	svc.use_steam(FakeSteam.new(hub, sid, "U%d" % sid))
	svc.ensure_init()
	return svc


func _clock() -> int:
	return now


func before_each() -> void:
	hub = FakeSteam.Hub.new()
	now = 0
	host_events = []
	client_events = []
	host = SteamPeer.new(_svc(HOST_SID), _clock)
	client = SteamPeer.new(_svc(CLIENT_SID), _clock)
	host.peer_connected.connect(func(id: int) -> void: host_events.append(["connected", id]))
	host.peer_disconnected.connect(func(id: int) -> void: host_events.append(["disconnected", id]))
	client.peer_connected.connect(func(id: int) -> void: client_events.append(["connected", id]))
	client.closed_by_host.connect(func(reason: String) -> void: client_events.append(["closed", reason]))
	client.rejected.connect(func(reason: String) -> void: client_events.append(["rejected", reason]))


## Run both peers for `steps` polls, advancing the clock by `ms` each step.
func _pump(steps := 5, ms := 50) -> void:
	for i in steps:
		now += ms
		client.poll()
		host.poll()


func _connect() -> void:
	host.create_host(func() -> Array[int]: return [HOST_SID, CLIENT_SID])
	client.create_client(HOST_SID)
	_pump()


func test_handshake_assigns_peer_ids() -> void:
	_connect()
	assert_eq(host.get_unique_id(), 1)
	assert_true(host._is_server())
	var cid := client.get_unique_id()
	assert_gt(cid, 1)
	assert_eq(client.get_connection_status(), MultiplayerPeer.CONNECTION_CONNECTED)
	assert_eq(host_events, [["connected", cid]])
	assert_eq(client_events, [["connected", 1]])
	assert_eq(client.steam_to_peer, {HOST_SID: 1, CLIENT_SID: cid}, "map shared in WELCOME")


func test_reliable_and_unreliable_delivery_with_packet_peer() -> void:
	_connect()
	var cid := client.get_unique_id()
	client.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	client.set_target_peer(1)
	client.put_packet(PackedByteArray([1, 2, 3]))
	host.transfer_mode = MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	host.set_target_peer(cid)
	host.put_packet(PackedByteArray([9]))
	_pump(2)
	assert_eq(host.get_available_packet_count(), 1)
	assert_eq(host.get_packet_peer(), cid)
	assert_eq(host.get_packet_mode(), MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	assert_eq(host.get_packet(), PackedByteArray([1, 2, 3]))
	assert_eq(client.get_packet_peer(), 1)
	assert_eq(client.get_packet_mode(), MultiplayerPeer.TRANSFER_MODE_UNRELIABLE)
	assert_eq(client.get_packet(), PackedByteArray([9]))


func test_broadcast_from_host_reaches_client() -> void:
	_connect()
	host.set_target_peer(0)
	host.put_packet(PackedByteArray([7]))
	_pump(2)
	assert_eq(client.get_packet(), PackedByteArray([7]))


func test_channels_are_kept() -> void:
	_connect()
	client.transfer_channel = 2
	client.set_target_peer(1)
	client.put_packet(PackedByteArray([5]))
	_pump(2)
	assert_eq(host.get_packet_channel(), 2)


func test_version_mismatch_is_rejected() -> void:
	host.create_host(func() -> Array[int]: return [HOST_SID, CLIENT_SID])
	client.protocol_version = Network.PROTOCOL_VERSION + 1
	client.create_client(HOST_SID)
	_pump()
	assert_eq(client.get_connection_status(), MultiplayerPeer.CONNECTION_DISCONNECTED)
	assert_eq(client_events, [["rejected", "version"]])
	assert_eq(host_events, [], "the host never connected them")


func test_non_member_hello_is_rejected() -> void:
	host.create_host(func() -> Array[int]: return [HOST_SID])  # client isn't in the lobby
	client.create_client(HOST_SID)
	_pump()
	assert_eq(client_events, [["rejected", "not_in_lobby"]])
	assert_eq(host_events, [])


func test_full_session_rejects() -> void:
	host.max_clients = 0
	host.create_host(func() -> Array[int]: return [HOST_SID, CLIENT_SID])
	client.create_client(HOST_SID)
	_pump()
	assert_eq(client_events, [["rejected", "full"]])


func test_packets_before_welcome_are_dropped() -> void:
	host.create_host(func() -> Array[int]: return [HOST_SID, CLIENT_SID])
	# A stranger (never welcomed) sends a data packet straight to the host.
	var stranger := SteamPeer.new(_svc(STRANGER_SID), _clock)
	stranger._send_data(HOST_SID, PackedByteArray([6, 6, 6]), 0, true)
	_pump(3)
	assert_eq(host.get_available_packet_count(), 0, "never handed to Godot")
	assert_eq(host_events, [])


func test_client_ignores_data_from_anyone_but_the_host() -> void:
	_connect()
	var stranger := SteamPeer.new(_svc(STRANGER_SID), _clock)
	stranger._send_data(CLIENT_SID, PackedByteArray([4]), 0, true)
	_pump(2)
	assert_eq(client.get_available_packet_count(), 0)


func test_bye_disconnects_with_reason_bye() -> void:
	_connect()
	host.close()
	_pump(2)
	assert_eq(client.get_connection_status(), MultiplayerPeer.CONNECTION_DISCONNECTED)
	assert_true(["closed", "bye"] in client_events)


func test_client_bye_drops_it_on_the_host() -> void:
	_connect()
	var cid := client.get_unique_id()
	client.close()
	_pump(2)
	assert_true(["disconnected", cid] in host_events)
	assert_false(host.steam_to_peer.has(CLIENT_SID))


func test_silence_10s_disconnects_with_reason_timeout() -> void:
	_connect()
	# The host goes silent (crashed): only the client keeps polling.
	for i in 12:
		now += 1000
		client.poll()
	assert_eq(client.get_connection_status(), MultiplayerPeer.CONNECTION_DISCONNECTED)
	assert_true(["closed", "timeout"] in client_events)


func test_host_drops_a_silent_client_after_10s() -> void:
	_connect()
	var cid := client.get_unique_id()
	# The client goes silent (crashed): only the host keeps polling.
	for i in 9:
		now += 1000
		host.poll()
	assert_false(["disconnected", cid] in host_events, "not yet at 9 s")
	for i in 3:
		now += 1000
		host.poll()
	assert_true(["disconnected", cid] in host_events)
	assert_false(host.steam_to_peer.has(CLIENT_SID))


func test_keep_alive_holds_the_connection() -> void:
	_connect()
	_pump(30, 1000)  # 30 s of both sides polling, no game traffic
	assert_eq(client.get_connection_status(), MultiplayerPeer.CONNECTION_CONNECTED)
	assert_eq(host_events.size(), 1, "still just the one connect")


# --- Godot's own multiplayer layer over SteamPeer -------------------------------------

const RPC_NODE_SRC := """extends Node
var got: Array = []
@rpc("any_peer", "call_remote", "reliable")
func hello(text: String) -> void:
	got.append([multiplayer.get_remote_sender_id(), text])
"""


func _rpc_node(parent_name: String) -> Node:
	var root := Node.new()
	root.name = parent_name
	add_child_autofree(root)
	var script := GDScript.new()
	script.source_code = RPC_NODE_SRC
	script.reload()
	var box := Node.new()
	box.name = "Box"
	box.set_script(script)
	root.add_child(box)
	return box


func test_scene_multiplayer_connects_and_rpcs_over_steam_peer() -> void:
	var host_box := _rpc_node("HostRoot")
	var client_box := _rpc_node("ClientRoot")
	var host_api := SceneMultiplayer.new()
	var client_api := SceneMultiplayer.new()
	get_tree().set_multiplayer(host_api, host_box.get_parent().get_path())
	get_tree().set_multiplayer(client_api, client_box.get_parent().get_path())
	host.create_host(func() -> Array[int]: return [HOST_SID, CLIENT_SID])
	client.create_client(HOST_SID)
	host_api.multiplayer_peer = host
	client_api.multiplayer_peer = client
	var seen := []
	host_api.peer_connected.connect(func(id: int) -> void: seen.append(["host saw", id]))
	client_api.connected_to_server.connect(func() -> void: seen.append(["client connected"]))
	for i in 10:
		now += 50
		client_api.poll()
		host_api.poll()
	var cid := client.get_unique_id()
	assert_true(["host saw", cid] in seen, "SceneMultiplayer on the host sees the client")
	assert_true(["client connected"] in seen, "and the client's SceneMultiplayer is connected")
	client_box.rpc_id(1, "hello", "from client")
	host_box.rpc_id(cid, "hello", "from host")
	for i in 5:
		now += 50
		client_api.poll()
		host_api.poll()
	assert_eq(host_box.got, [[cid, "from client"]])
	assert_eq(client_box.got, [[1, "from host"]])
	get_tree().set_multiplayer(null, host_box.get_parent().get_path())
	get_tree().set_multiplayer(null, client_box.get_parent().get_path())


# --- Steam session requests (real Steam drops messages from unaccepted users) ----------

func test_host_accepts_sessions_only_from_lobby_members() -> void:
	host.create_host(func() -> Array[int]: return [HOST_SID, CLIENT_SID])
	var fake = hub.users[HOST_SID]
	fake.network_messages_session_request.emit(CLIENT_SID)
	fake.network_messages_session_request.emit(STRANGER_SID)
	assert_eq(fake.accepted, [CLIENT_SID])


func test_client_accepts_a_session_only_from_its_host() -> void:
	client.create_client(HOST_SID)
	var fake = hub.users[CLIENT_SID]
	fake.network_messages_session_request.emit(STRANGER_SID)
	fake.network_messages_session_request.emit(HOST_SID)
	assert_eq(fake.accepted, [HOST_SID])
