class_name GBKeyLocks
extends Node
## Key passes on the Grand Bank (vault routes, #462; spec section 2): any shut
## gate a held key opens (GBKeyring.PASSES) offers "Open with <key>" (hold E
## 1 s, quiet), and opens through the gate's own _open(). The man-trap reads
## its passes itself (ManTrap.offer); a key that changes how a machine works
## (the override key) is that machine's room script's, not a gate here.
##
## An interaction provider (group "interaction_providers"). It sits first among
## the level's children, so its offer wins over the gate's own ("Cut the chain:
## needs bolt cutters") when the crew has the key. Host-authoritative.

const USE_TIME := 1.0
const REACH := 4.5

var heist: Node
var lvl: Level
var keyring: GBKeyring


static func build(level: GrandBankLevel) -> GBKeyLocks:
	var locks := GBKeyLocks.new()
	locks.name = "KeyLocks"
	locks.heist = level.heist
	locks.lvl = level
	locks.keyring = level.keyring
	level.add_child(locks, true)
	# First among the level's providers (player.gd asks them in tree order),
	# once the level's build has finished counting its children.
	level.move_child.call_deferred(locks, 0)
	return locks


func _ready() -> void:
	add_to_group("interaction_providers")


## The key that opens `target` for the crew, if it's a shut gate in PASSES, or "".
func key_for(target: String) -> String:
	if keyring == null or lvl == null:
		return ""
	var key := keyring.has_pass(target)
	if key == "":
		return ""
	var ob = lvl.obstacles.get(target)
	if not ob is Obstacle or ob is ManTrapOverride or ob.open:
		return ""
	return key


func get_interaction(target: String, peer: int) -> Dictionary:
	if heist == null or not heist.is_active() or not heist.can_act(peer):
		return {}
	var key := key_for(target)
	if key == "":
		return {}
	return {"prompt": I18n.t("Open with %s") % GBKeyring.name_of(key), "time": USE_TIME}


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender()
	var info := get_interaction(target, sender)
	var p: Node3D = heist.get_player(sender) if heist != null else null
	if p == null or info.is_empty():
		return
	var ob: Obstacle = lvl.obstacles[target]
	if not Storey.near(p.global_position, ob.global_position, REACH):
		return
	if not heist.hold_ok(sender, target, USE_TIME):
		return
	use(target, sender)


## Host: open `target` with the crew's key (checked again here).
func use(target: String, by: int) -> void:
	var key := key_for(target)
	if key == "":
		return
	var ob: Obstacle = lvl.obstacles[target]
	ob.how = "key"
	ob._open()
	print("[keys] %s opened with %s" % [target, key])
	heist.heist_event.emit("key_used", {"by": by, "key": key, "gate": target})


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()
