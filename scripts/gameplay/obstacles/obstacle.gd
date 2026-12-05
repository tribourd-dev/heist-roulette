class_name Obstacle
extends StaticBody3D
## Base for a level obstacle that opens once (levels + hostages spec): a solid
## box players aim at, and its own interaction provider, so a new kind of
## obstacle needs no code in heist.gd.
##
## The level creates it with Level._add_scripted_obstacle(), which sets the
## shape, a "Mesh" child, `interact_id` and `heist`. Subclasses override
## _offer() (what to show the player) and _use() (what happens on the host).
## `open` is synced; open obstacles are walk-through and offer nothing.
## Loot listed in `locked_bags` unlocks when it opens. Play again closes it.

const NetUtil := preload("res://scripts/net_util.gd")
const INTERACT_RANGE := 3.5  # heist.gd's

var interact_id := ""
var heist: Node
## Loot bags behind this obstacle: locked until it opens.
var locked_bags: Array = []

# Synced
var open := false
## How it was opened ("case_cut", "safe_drilled", ...; "" = shut or not drawn),
## for ObstacleLooks (#118).
var how := ""
## Open from the start of every heist (a level's variant: the Grand Bank's
## shortcuts left open, #356). Play again opens it again.
var starts_open := false
## An unmasked player may use it too: an errand a customer can run without
## giving anything away (High Street's Customer, #611: a rota, a badge on a hook).
var casual := false


func _ready() -> void:
	add_to_group("interaction_providers")
	collision_layer = 1
	NetUtil.add_sync(self, [".:open", ".:how"])


func reset() -> void:
	open = starts_open
	how = ""
	for b in locked_bags:
		b.locked = not starts_open


## Is it open? (A keyholder asks this.)
func is_open() -> bool:
	return open


# --- Interaction provider -------------------------------------------------------------

func get_interaction(target: String, peer: int) -> Dictionary:
	if target != interact_id or open or heist == null or not heist.is_active():
		return {}
	if not heist.can_act(peer) and not (casual and heist.can_act_unmasked(peer)):
		return {}
	# Bank nights: nothing electric works in a power cut.
	return heist.powered(_offer(peer)) if heist.has_method("powered") else _offer(peer)


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := _sender()
	var info := get_interaction(target, sender)
	var p: Node3D = heist.get_player(sender) if heist else null
	if p == null or info.is_empty() or info.get("info_only", false):
		return
	if not _in_range(p.global_position):
		return
	if not heist.interact_ok(sender, target, info):
		return  # the hold wasn't really held (K15), or the puzzle was too quick (#628)
	_use(sender)


# --- For subclasses -------------------------------------------------------------------

## {prompt, time, [hint], [info_only]} for `peer`, who is free and the obstacle is shut.
func _offer(_peer: int) -> Dictionary:
	return {}


## Host: `peer` finished the interaction (already checked).
func _use(_peer: int) -> void:
	pass


## Host: is a player standing at `pos` (feet) close enough to use it? On its
## floor and within reach (a hatch between floors widens this).
func _in_range(pos: Vector3) -> bool:
	return Storey.near(pos, global_position, INTERACT_RANGE + 1.0)


## Host: open it and unlock what it guarded.
func _open() -> void:
	open = true
	for b in locked_bags:
		b.locked = false


func _process(_delta: float) -> void:
	collision_layer = 0 if open else 1
	var mesh := get_node_or_null("Mesh") as Node3D
	if mesh:
		mesh.visible = not open


func _sender() -> int:
	if Network.bot_sender != 0:
		return Network.bot_sender  # a tutorial bot acting (#152)
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()
