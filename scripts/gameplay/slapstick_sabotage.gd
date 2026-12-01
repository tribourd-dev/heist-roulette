class_name SlapstickSabotage
extends Node
## Slapstick sabotage (#341): two deniable tricks for the saboteur, any time in
## the heist. A child of heist.gd. Both are a T hold that only the saboteur is
## offered (the crew sees no prompt), and nothing is announced: only someone
## watching them do it could tell. The blooper reel tells it after the reveal.
##
## - **Swap in a lemon** (once a heist): T on a tool on the rack that could be
##   a lemon (LemonTools.LEMONS, useful on this target) makes it tonight's
##   lemon (LemonTools.swap_to). The sticker stays where it was, so it lies:
##   the crew avoids the stickered tool and grabs the real lemon.
## - **Rig a bag** (once a heist): T on a loot bag lying around marks it,
##   host-only (no client can see it). Thrown, it bursts into confetti: no
##   flight, the loot spills BURST_DIST in front of the thrower, a pop guards
##   hear. The bag is still there to pick up.
##
## Host-authoritative: the host re-checks the role, the range and the hold.

const SWAP_HOLD := 2.0
const RIG_HOLD := 2.0
const RANGE := 2.6
const BURST_DIST := 1.5
const BURST_NOISE := 5.0
const RIGGED := "confetti_rig"

var heist: Node

var _swapped := false  # the lemon swap is used up (host; and the saboteur's own machine, note_used)
var _rigged := false  # the bag rig is used up (host; and the saboteur's own machine)
const HOME_SLACK := 0.4  # a tool this close to its rack spot is "on the rack"


func reset() -> void:
	_swapped = false
	_rigged = false
	for b in heist.get_bags() if heist != null else []:
		if is_instance_valid(b) and b.has_meta(RIGGED):
			b.remove_meta(RIGGED)


## Is `bag` rigged with confetti? (Host only: the mark isn't synced.)
static func rigged(bag: Node) -> bool:
	return bag != null and bag.has_meta(RIGGED)


func _is_saboteur(peer: int) -> bool:
	var levers = heist.get_levers() if heist.has_method("get_levers") else null
	return levers != null and levers.is_saboteur(peer)


func _item(target: String) -> Node3D:
	if not target.begins_with("item:"):
		return null
	var n := target.substr(5)
	for t in heist.get_tools():
		if str(t.name) == n:
			return t
	for b in heist.get_bags():
		if str(b.name) == n:
			return b
	return null


## What T on `target` offers `peer` ({prompt, time} or {}). Only the saboteur
## gets an offer; on their own machine `_swapped`/`_rigged` aren't known, so a
## used trick still shows there and the host refuses it.
func get_offer(target: String, peer: int) -> Dictionary:
	if heist == null or not heist.is_active() or not heist.can_act(peer) or heist._hands_full(peer):
		return {}
	if not _is_saboteur(peer):
		return {}
	var item := _item(target)
	if item == null or int(item.get("carried_by")) != 0 or item.get("flying") == true:
		return {}
	var lemons = heist.get_lemons() if heist.has_method("get_lemons") else null
	if item in heist.get_tools():
		if _swapped or lemons == null or not (item.tool_id in LemonTools.LEMONS) or item.tool_id == lemons.lemon \
				or not lemons.useful_here(item.tool_id):
			return {}
		if item.position.distance_to(item.home) > HOME_SLACK:
			return {}  # only on the rack: one put down at the vault isn't swapped mid-job
		if lemons.acting_up():
			return {}  # a swap would end a blue screen or a stuck drill: a tell
		return {"prompt": tr("Swap in a lemon (only you see this)"), "time": SWAP_HOLD}
	if _rigged or item.get("secured") == true or rigged(item) or not heist.throwable(item):
		return {}
	return {"prompt": tr("Rig it with confetti (only you see this)"), "time": RIG_HOLD}


## Host -> the saboteur only (#341 review): a trick is used up, so their own
## screen stops offering it. Nobody else is told (a synced var would be a tell).
@rpc("authority", "call_remote", "reliable")
func _told_used(kind: String, bag: String) -> void:
	note_used(kind, bag)


## Mark trick `kind` ("swap" or "rig") used up here; `bag` is the rigged one.
func note_used(kind: String, bag: String) -> void:
	if kind == "swap":
		_swapped = true
	else:
		_rigged = true
		for b in heist.get_bags():
			if str(b.name) == bag:
				b.set_meta(RIGGED, multiplayer.get_unique_id())


func _tell(peer: int, kind: String, bag: String) -> void:
	if peer != multiplayer.get_unique_id() and peer in multiplayer.get_peers():
		_told_used.rpc_id(peer, kind, bag)


## Host: `peer` held T on `target` for the offer's time.
func use(target: String, peer: int) -> void:
	if not multiplayer.is_server():
		return
	var offer := get_offer(target, peer)
	if offer.is_empty() or not heist.hold_ok(peer, target, float(offer.time), true):
		return
	var item := _item(target)
	var p: Node3D = heist.get_player(peer)
	if p == null or p.global_position.distance_to(item.global_position) > RANGE:
		return
	if item in heist.get_tools():
		_swapped = true
		heist.get_lemons().swap_to(item.tool_id)
		_tell(peer, "swap", "")
		print("[sabotage] %d swapped in a lemon: %s" % [peer, item.tool_id])
		heist.heist_event.emit("lemon_swapped", {"by": peer, "tool": item.tool_id})
	else:
		_rigged = true
		item.set_meta(RIGGED, peer)
		_tell(peer, "rig", str(item.name))
		print("[sabotage] %d rigged %s with confetti" % [peer, item.name])
		heist.heist_event.emit("bag_rigged", {"by": peer, "bag": str(item.name)})


## Host (Heist.request_throw): `bag` is being thrown by `by`. True if it burst
## instead (rigged): it lands BURST_DIST in front of them, in confetti.
func burst_if_rigged(bag: Node3D, by: int, forward: Vector3) -> bool:
	if not rigged(bag):
		return false
	var rigger: int = int(bag.get_meta(RIGGED))
	bag.remove_meta(RIGGED)
	var p: Node3D = heist.get_player(by)
	var flat := Vector3(forward.x, 0, forward.z).normalized()
	var at := bag.global_position
	if p != null:
		var own = p.get("net_position")
		var from: Vector3 = own if own is Vector3 and own != Vector3.ZERO else p.global_position
		at = from + flat * BURST_DIST
		if is_inside_tree():  # a wall or a counter in the way: it spills on this side
			var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP, at + Vector3.UP, 1)
			q.exclude = [p.get_rid()] if p is CollisionObject3D else []
			var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				var back: Vector3 = hit.position - flat * 0.35
				at = Vector3(back.x, from.y, back.z)
	heist.drop_item_of(by, at)
	heist.make_noise(at, BURST_NOISE)
	print("[sabotage] the bag burst into confetti (%d threw it)" % by)
	heist.heist_event.emit("bag_burst", {"by": by, "rigged_by": rigger, "bag": str(bag.name)})
	return true
