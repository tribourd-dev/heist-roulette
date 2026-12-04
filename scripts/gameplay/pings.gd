class_name Pings
extends Node
## Ping / mark (#275): a player looks at something and presses `ping` to mark it
## for the crew ("guard here", "loot here", "go here"). The plan gets something
## to point at.
##
## - The pinging peer casts a ray from its view and sends the hit (a point and,
##   when it hit something, that node's path under the heist: the level, or
##   the van's tool rack) to the host.
## - The host decides: the sender has a body (spectators can't ping), at most
##   one request per RATE_S per peer (refused ones count too), a finite point
##   within RANGE and in the sender's line of sight, a named target near the
##   point and itself in sight (no marking a guard through a wall). It classifies the target
##   itself (kind_of) and broadcasts the ping to everyone.
## - Every peer keeps the live pings: MAX_PER_PLAYER per player (a new one
##   replaces that player's oldest), each gone after LIFE_S. PingMarker
##   (scripts/ui/ping_marker.gd) draws them. A ping on a moving guard follows him.
## - Everyone's pings look the same: the saboteur's mis-pings included.
## Lives under the game scene as "Pings" (the same path on every peer).

const CarryableScript := preload("res://scripts/gameplay/carryable.gd")
const ToolScript := preload("res://scripts/gameplay/tool_item.gd")

const RANGE := 60.0
const RATE_S := 0.5
const LIFE_S := 8.0
const MAX_PER_PLAYER := 2
## A named target must be this close to the pinged point (host check).
const TARGET_SLACK := 2.5
## Line of sight: the ray may stop this short of the point (it hits the target).
const SIGHT_SLACK := 0.6
## Cameras have no collider: one within this angle of the aim is what you meant.
const CAMERA_CONE_DEG := 4.0
## What a ping on each kind says (the player's name goes in front).
const KINDS := {
	"guard": {"text": "Guard"},
	"civilian": {"text": "Civilian"},
	"camera": {"text": "Camera"},
	"loot": {"text": "Loot"},
	"tool": {"text": "Tool"},
	"obstacle": {"text": "Way in"},
	"spot": {"text": "Go here"},
}

## Live pings on this peer: {id, peer, pos, kind, path, t} (t in seconds).
var live: Array = []
## Host: when each peer last pinged (seconds).
var _last_ping := {}
var _next_id := 1
var _last_sent := -INF
var _level_ref: WeakRef


func _ready() -> void:
	add_to_group("pings")
	multiplayer.peer_disconnected.connect(drop_peer)
	_dev_ping.call_deferred()  # after game.gd has applied the dev flags


## --dev-ping-after: once in a heist with a body, wait, then ping the floor a
## few metres ahead (headless: no camera to look through).
func _dev_ping() -> void:
	if Network.dev_ping_after <= 0.0:
		return
	var heist := _heist()
	while heist == null or not heist.is_active() or heist.get_player(multiplayer.get_unique_id()) == null:
		await get_tree().create_timer(0.5).timeout
		heist = _heist()
	await get_tree().create_timer(Network.dev_ping_after).timeout
	# The host refuses a ping its copy of our body can't see from; on a loaded
	# machine that copy can lag the first seconds, so try again until our own
	# ping comes back (a few times at most).
	var my_id := multiplayer.get_unique_id()
	for _attempt in 6:
		var me: Node3D = heist.get_player(my_id)
		if me == null or not is_instance_valid(me):
			return
		print("[ping] dev: pinging ahead")
		ping_from(me.global_position + Vector3(0, 1.2, 0), -me.global_basis.z + Vector3(0, -0.3, 0))  # the floor ahead
		await get_tree().create_timer(1.5).timeout
		if live.any(func(p: Dictionary) -> bool: return p.peer == my_id):
			return


# --- Pure rules (unit-tested) -------------------------------------------------------

## The kind of thing `node` is (or belongs to), given the level's lists: guard,
## civilian, camera, loot, tool, obstacle, or spot (nothing in particular).
static func kind_of(node: Node, guards: Array, civilians: Array, cameras: Array, obstacles: Array) -> String:
	var n := node
	for i in 5:
		if n == null:
			break
		if n in guards:
			return "guard"
		if n in civilians:
			return "civilian"
		if n in cameras:
			return "camera"
		if n.get_script() != null and _extends(n.get_script(), ToolScript):
			return "tool"
		if n.get_script() != null and _extends(n.get_script(), CarryableScript):
			return "loot"
		if n in obstacles:
			return "obstacle"
		n = n.get_parent()
	return "spot"


static func _extends(script: Script, base: Script) -> bool:
	var s := script
	while s != null:
		if s == base:
			return true
		s = s.get_base_script()
	return false


## `list` with `ping` added, keeping at most `max_per` of each player's pings
## (their oldest goes first). Order: oldest first.
static func with_ping(list: Array, ping: Dictionary, max_per := MAX_PER_PLAYER) -> Array:
	var out := list.duplicate()
	out.append(ping)
	var mine := out.filter(func(p: Dictionary) -> bool: return p.peer == ping.peer)
	while mine.size() > max_per:
		out.erase(mine.pop_front())
	return out


## `list` without the pings older than LIFE_S at time `now` (seconds).
static func without_expired(list: Array, now: float) -> Array:
	return list.filter(func(p: Dictionary) -> bool: return now - float(p.t) < LIFE_S)


## Whether `peer` may ping at `now` given `last` ({peer: seconds}).
static func rate_ok(last: Dictionary, peer: int, now: float) -> bool:
	return now - float(last.get(peer, -INF)) >= RATE_S


## 0..1: how visible a ping `age` seconds old is (fades over its last second).
static func alpha_at(age: float) -> float:
	return clampf(LIFE_S - age, 0.0, 1.0)


## Forget the pings of a player who left.
func drop_peer(peer: int) -> void:
	live = live.filter(func(p: Dictionary) -> bool: return p.peer != peer)


## The label for a ping: "Ace: Guard".
static func label(who: String, kind: String) -> String:
	return "%s: %s" % [who, I18n.t(KINDS.get(kind, KINDS.spot).text)]


# --- Pinging (the local player) -------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_action_pressed("ping"):
		return
	var tutorial := get_tree().get_first_node_in_group("tutorial")
	if event is InputEventJoypadButton and tutorial != null and (tutorial.get("can_skip") or tutorial.get("offer_advanced")):
		return  # D-pad down skips the tutorial step (or starts Advanced training) on offer: that wins
	if not HudDeclutter.in_play():
		return  # menus free the mouse
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		ping_from(cam.global_position, -cam.global_basis.z)


## Ping what's along the ray from `from` in direction `dir` (the view).
func ping_from(from: Vector3, dir: Vector3) -> void:
	var heist := _heist()
	if heist == null or heist.level == null:
		return
	var me: Node3D = heist.get_player(multiplayer.get_unique_id())
	if me == null:
		return  # spectators can't ping
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_sent < RATE_S:
		return
	var aim := _aim(heist, me, from, dir.normalized())
	if aim.is_empty():
		return
	_last_sent = now
	request_ping.rpc_id(1, aim.path, aim.pos)


## What the view ray from `from` along `dir` points at: {pos, path} (path ""
## for a plain spot), or {} for nothing within RANGE.
func _aim(heist: Node, me: Node3D, from: Vector3, dir: Vector3) -> Dictionary:
	var level: Node3D = heist.level
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * RANGE, 1 | 2 | 4 | 8)
	q.collide_with_areas = true
	q.exclude = [me.get_rid()]
	var hit := me.get_world_3d().direct_space_state.intersect_ray(q)
	var best := {}
	if not hit.is_empty():
		var node: Node = hit.collider
		var path := ""
		if node != null and heist.is_ancestor_of(node) and _kind_in(level, node) != "spot":
			path = str(heist.get_path_to(node))  # the level, or the van's tool rack
		best = {"pos": hit.position, "path": path}
	# Cameras have no collider: the nearest one within a small cone, if it's
	# closer than whatever the ray hit.
	var hit_d: float = from.distance_to(best.pos) if not best.is_empty() else RANGE
	for c in level.cameras:
		if not is_instance_valid(c):
			continue
		var to: Vector3 = (c as Node3D).global_position - from
		if to.length() < hit_d and rad_to_deg(dir.angle_to(to)) <= CAMERA_CONE_DEG:
			best = {"pos": (c as Node3D).global_position, "path": str(heist.get_path_to(c))}
			hit_d = to.length()
	return best


func _kind_in(level: Node3D, node: Node) -> String:
	return kind_of(node, level.guards, level.civilians, level.cameras, level.obstacles.values())


# --- Host -----------------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_ping(path: String, pos: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var peer := _sender()
	var heist := _heist()
	if heist == null or heist.level == null or path.length() > 128:
		return
	var body: Node3D = heist.get_player(peer)
	if body == null:
		return  # spectators and players who left
	var now := Time.get_ticks_msec() / 1000.0
	if not rate_ok(_last_ping, peer, now):
		return
	_last_ping[peer] = now  # refused requests count too: no flooding the checks
	if not pos.is_finite():
		return
	var level: Node3D = heist.level
	var target: Node = null
	if path != "":
		if path.begins_with("/") or path.contains(".."):
			return  # only paths inside the heist
		target = heist.get_node_or_null(NodePath(path))
		if target == null or not target is Node3D 				or (target as Node3D).global_position.distance_to(pos) > TARGET_SLACK:
			return  # a target that isn't there or isn't near the point
	var kind := _kind_in(level, target) if target != null else "spot"
	# Sight to the thing itself (a guard's chest), not just to the point sent.
	var look_at := pos if target == null else (target as Node3D).global_position 		+ (Vector3(0, 1.0, 0) if kind in ["guard", "civilian"] else Vector3.ZERO)
	if body.global_position.distance_to(pos) > RANGE + 2.0 or not _can_see(body, look_at, target):
		return  # the host refuses what the player can't see
	_show_ping.rpc(_next_id, peer, pos, kind, path if target != null else "")
	_next_id += 1


## Host: whether `body` (a player) can see `pos`, from standing or crouched
## eye height. A plain spot may be on a wall (the ray stops at it); a named
## `target` must be the thing the ray reaches, or nothing in the way at all.
func _can_see(body: Node3D, pos: Vector3, target: Node) -> bool:
	var space := body.get_world_3d().direct_space_state
	for h in [1.6, 1.0]:
		var eye := body.global_position + Vector3(0, h, 0)
		var q := PhysicsRayQueryParameters3D.create(eye, pos, DoorSwing.SIGHT_MASK)
		q.exclude = [(body as CollisionObject3D).get_rid()] if body is CollisionObject3D else []
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return true
		if target == null and (hit.position as Vector3).distance_to(pos) <= SIGHT_SLACK:
			return true
		if target != null and hit.collider != null and (hit.collider == target or target.is_ancestor_of(hit.collider)):
			return true
	return false


# --- Everyone -------------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _show_ping(id: int, peer: int, pos: Vector3, kind: String, path: String) -> void:
	if not KINDS.has(kind):
		kind = "spot"
	live = with_ping(live, {"id": id, "peer": peer, "pos": pos, "kind": kind, "path": path,
		"t": Time.get_ticks_msec() / 1000.0})
	print("[ping] me=%d from=%d kind=%s at (%.1f, %.1f, %.1f)" % [multiplayer.get_unique_id(), peer, kind, pos.x, pos.y, pos.z])


## The live pings now, each with its current world position (following its
## target if it moves) and alpha. Expired ones are dropped.
func visible_pings() -> Array:
	var heist := _heist()
	var level: Node3D = heist.level if heist != null else null
	if level == null or (_level_ref != null and _level_ref.get_ref() != level):
		live = []  # a new layout: old pings point at nothing
	_level_ref = weakref(level) if level != null else null
	var now := Time.get_ticks_msec() / 1000.0
	live = without_expired(live, now)
	var out := []
	for p: Dictionary in live:
		var pos: Vector3 = p.pos
		if p.path != "" and level != null:
			var n := heist.get_node_or_null(NodePath(p.path)) as Node3D
			if n != null:
				pos = n.global_position + (Vector3(0, 2.0, 0) if p.kind in ["guard", "civilian"] else Vector3.ZERO)
		out.append({"pos": pos, "kind": p.kind, "peer": p.peer, "alpha": alpha_at(now - float(p.t))})
	return out


func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


func _heist() -> Node:
	return get_tree().get_first_node_in_group("heist")
