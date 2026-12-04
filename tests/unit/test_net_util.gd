extends GutTest
## NetUtil send rates: no synchronizer sends every rendered frame. Every frame
## at a headless host's 145 fps was 0.8 MB/s per client on the Branch Office
## and 1.6 MB/s on the Grand Bank: clients fell behind and NPCs blinked out.

const NetUtil := preload("res://scripts/net_util.gd")


func _node() -> Node3D:
	var n := Node3D.new()
	add_child_autofree(n)
	return n


func test_state_syncs_send_ten_times_a_second_by_default() -> void:
	var s := NetUtil.add_sync(_node(), [".:position"])
	assert_almost_eq(s.replication_interval, NetUtil.STATE_EVERY, 0.0001)
	assert_gt(s.replication_interval, 0.0, "never every frame")


func test_the_interval_can_be_given() -> void:
	var s := NetUtil.add_sync(_node(), [".:position"], NetUtil.MOVE_EVERY)
	assert_almost_eq(s.replication_interval, NetUtil.MOVE_EVERY, 0.0001)


func test_interpolated_movers_get_at_least_two_snapshots_per_interp_delay() -> void:
	# NetInterp renders DELAY_MS behind: with fewer than two updates in that
	# window a client runs out of snapshots and the mover stutters.
	assert_lte(NetUtil.MOVE_EVERY * 1000.0 * 2.0, NetInterp.DELAY_MS)


func test_pace_switches_between_moving_and_rest() -> void:
	var s := NetUtil.add_sync(_node(), [".:position"], NetUtil.MOVE_EVERY)
	NetUtil.pace(s, false)
	assert_almost_eq(s.replication_interval, NetUtil.REST_EVERY, 0.0001)
	NetUtil.pace(s, true)
	assert_almost_eq(s.replication_interval, NetUtil.MOVE_EVERY, 0.0001)
	NetUtil.pace(s, false, NetUtil.STATE_EVERY)
	assert_almost_eq(s.replication_interval, NetUtil.STATE_EVERY, 0.0001, "a resting thing with flags keeps the state rate")
	NetUtil.pace(null, true)  # a body that doesn't sync itself: no-op
	pass_test("pace(null) is harmless")


func test_a_second_sync_on_a_node_is_named_sync2() -> void:
	var n := _node()
	NetUtil.add_sync(n, [".:position"])
	var s2 := NetUtil.add_sync(n, [".:rotation"])
	assert_eq(String(s2.name), "Sync2")


func test_traffic_line_offline() -> void:
	var line := NetUtil.traffic_line(multiplayer, [])
	assert_string_starts_with(line, "[net] ")
	assert_string_contains(line, "stale=0")



## A real server and client (#569): the round trip shows while the client is
## connected, and once it has left the line asks ENet for nothing it lacks.
func test_traffic_line_rtt_and_a_peer_that_left() -> void:
	var port := PortForTests.get_port() + 7
	var server := ENetMultiplayerPeer.new()
	assert_eq(server.create_server(port, 4), OK)
	var client := ENetMultiplayerPeer.new()
	assert_eq(client.create_client("127.0.0.1", port), OK)
	for i in 200:
		server.poll()
		client.poll()
		var up := server.host.get_peers().any(func(q: ENetPacketPeer) -> bool:
			return q.get_state() == ENetPacketPeer.STATE_CONNECTED)
		if up and client.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			break
		await wait_physics_frames(1)
	var api := SceneMultiplayer.new()
	api.multiplayer_peer = server
	server.poll()
	assert_string_contains(NetUtil.traffic_line(api, []), "rtt=", "a connected client's round trip")
	client.close()
	server.poll()
	var line := NetUtil.traffic_line(api, [])
	assert_string_contains(line, "sent=", "still an ENet line once the client left")
	api.multiplayer_peer = null
	server.close()
