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
	# A node with two (a subclass adding its own) gets "Sync2": the same name on
	# every peer, or the second's updates never find their node (QA, #353).
	var n := 1
	while node.has_node("Sync" if n == 1 else "Sync%d" % n):
		n += 1
	sync.name = "Sync" if n == 1 else "Sync%d" % n
	sync.replication_config = cfg
	node.add_child(sync)
	return sync
