extends RefCounted
## Small networking helpers shared by gameplay scripts.
##
## Send rates: a synchronizer with replication_interval 0 sends every rendered
## frame, so its cost grows with the host's frame rate (145 fps headless, more
## on a fast monitor). With every loose prop, bag and switch synced that was
## 0.8 MB/s per client on the Branch Office and 1.6 MB/s on the Grand Bank,
## far more than a home upload or Steam's relay carries, so clients fell
## seconds behind and NPCs not heard of for a second hid (blinking). Every
## synchronizer now has an interval: state at STATE_EVERY, things clients
## interpolate (NetInterp) at MOVE_EVERY, the few moved without interpolation
## at SMOOTH_EVERY, and a body at rest at REST_EVERY (pace()).

## Flags, counters, timers: 10 times a second.
const STATE_EVERY := 0.1
## Positions clients interpolate (NetInterp renders 100 ms behind): 30 a second.
const MOVE_EVERY := 1.0 / 30.0
## Positions clients show as they come (no interpolation): 60 a second.
const SMOOTH_EVERY := 1.0 / 60.0
## Something lying still: once a second, so a late joiner still hears of it.
const REST_EVERY := 1.0


## Adds a MultiplayerSynchronizer child to `node` that sends the given
## properties (paths relative to `node`, e.g. ".:position") from the node's
## multiplayer authority (the host, unless changed) to every peer, every
## `interval` seconds (see the send rates above).
static func add_sync(node: Node, properties: Array[String], interval := STATE_EVERY) -> MultiplayerSynchronizer:
	var cfg := SceneReplicationConfig.new()
	for p in properties:
		var path := NodePath(p)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var sync := MultiplayerSynchronizer.new()
	# A node with two (a subclass adding its own) gets "Sync2": the same name on
	# every peer, or the second's updates never find their node (QA, #353).
	var n := 1
	while node.has_node("Sync" if n == 1 else "Sync%d" % n):
		n += 1
	sync.name = "Sync" if n == 1 else "Sync%d" % n
	sync.replication_interval = interval
	sync.replication_config = cfg
	node.add_child(sync)
	return sync


## Host: `sync` sends at MOVE_EVERY while `moving`, every `rest` seconds while still.
static func pace(sync: MultiplayerSynchronizer, moving: bool, rest := REST_EVERY) -> void:
	if sync == null:
		return
	var want := MOVE_EVERY if moving else rest
	if not is_equal_approx(sync.replication_interval, want):  # stored as a 32-bit float
		sync.replication_interval = want


## --log (once a second): what this peer sent and received since the last call,
## its synchronizers, how many of `npcs` it hides as unheard of (is_stale) and
## each ENet peer's round trip. "[net] sent=79795B/s recv=1660B/s ...".
static func traffic_line(mp: MultiplayerAPI, npcs: Array) -> String:
	var stale := 0
	for n in npcs:
		if is_instance_valid(n) and n.has_method("is_stale") and n.is_stale():
			stale += 1
	var syncs := 0
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		syncs = tree.root.find_children("*", "MultiplayerSynchronizer", true, false).size()
	var line := "[net] me=%d syncs=%d npcs=%d stale=%d" % [mp.get_unique_id(), syncs, npcs.size(), stale]
	var enet := mp.multiplayer_peer as ENetMultiplayerPeer
	if enet == null or enet.host == null:
		return line + " (not ENet)"
	line += " sent=%dB/s recv=%dB/s" % [enet.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA),
		enet.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)]
	# ENet's own connected peers, not mp.get_peers(): a peer that has just left can
	# still be listed there while ENet has dropped it, and get_peer(id) then logs an
	# engine error (#569: session check G failed on it). No ids here, just the times.
	var rtts: PackedStringArray = []
	for p: ENetPacketPeer in enet.host.get_peers():
		if p.get_state() == ENetPacketPeer.STATE_CONNECTED:
			rtts.append("%dms" % p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
	if not rtts.is_empty():
		line += " rtt=" + ",".join(rtts)
	return line
