extends RefCounted
## Small networking helpers shared by gameplay scripts.


## Adds a MultiplayerSynchronizer child to `node` that sends the given
## properties (paths relative to `node`, e.g. ".:position") from the node's
## multiplayer authority (the host, unless changed) to every peer each tick.
static func add_sync(node: Node, properties: Array[String]) -> MultiplayerSynchronizer:
	var cfg := SceneReplicationConfig.new()
	for p in properties:
		var path := NodePath(p)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var sync := MultiplayerSynchronizer.new()
	# A second sync on one node (an obstacle subclass adding its own) gets
	# "Sync2", the same on every peer. Left to Godot it was "@MultiplayerSynchronizer@N",
	# numbered per process, so a mid-heist joiner couldn't find the bank's
	# VaultFloorPlug's ("Node not found", #383).
	var n := "Sync"
	var i := 2
	while node.has_node(n):
		n = "Sync%d" % i
		i += 1
	sync.name = n
	sync.replication_config = cfg
	node.add_child(sync)
	return sync
