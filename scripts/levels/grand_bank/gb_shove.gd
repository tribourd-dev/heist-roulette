class_name GBShove
extends Node
## The Grand Bank's set pieces move people (stage 4, #354): the revolving
## door flings, the vault door sweeps, the polisher drags, the chandelier
## carries you down. Each player owns their own movement (player.gd), so the
## host never moves a player's body: it asks the player's own peer to, here.
##
## - shove(id, velocity, seconds): a push for a moment (a fling, a sweep). The
##   owner slides its body along it against the world (move_and_collide), on
##   top of its own walking.
## - place(id, pos): a leap (onto the chandelier).
## - drag(id, node, offset): the owner's body is held at `node`'s synced
##   position plus `offset` (in `node`'s space): the polisher's handle.
##   undrag(id) lets go.
##
## The host's movement watch (#255) gets a grace period for a fling: a push
## the host started is not a cheat. A drag moves you no faster than the
## polisher.
##
## Lives under the level ("Shove"); runs after the players each physics frame.

## A drag never moves a body further than this a frame (m): a polisher that
## jumped (a lag spike, a reset) lets go instead of teleporting its holder.
const DRAG_SNAP := 1.5

var heist: Node

## Owner side: peer -> [velocity (Vector3), seconds left].
var _pushes := {}
## Owner side: peer -> [node (Node3D), offset (Vector3)].
var _drags := {}


func _ready() -> void:
	process_physics_priority = 50  # after the players' own movement


func reset() -> void:
	_pushes.clear()
	_drags.clear()


# --- Pure (tested) ----------------------------------------------------------------

## A push's step this frame: the velocity slows linearly to nothing over its
## time (a shove, not a conveyor). Returns [displacement, seconds left].
static func push_step(velocity: Vector3, left: float, total: float, delta: float) -> Array:
	var dt := minf(delta, left)
	var k := clampf(left / maxf(total, 0.001), 0.0, 1.0)
	return [velocity * k * dt, left - dt]


## Where a dragged body goes this frame: the handle point, unless it's further
## than DRAG_SNAP from `pos` (then null: let go).
static func drag_goal(pos: Vector3, handle: Vector3) -> Variant:
	if Vector2(handle.x - pos.x, handle.z - pos.z).length() > DRAG_SNAP:
		return null
	return Vector3(handle.x, pos.y, handle.z)


## Host: is any of `players` (feet) inside a door's sweep? The door is hinged at
## `hinge`, `radius` long, and swings into the half space along `inside`. Pure.
static func in_sweep(p: Vector3, hinge: Vector3, inside: Vector3, radius: float) -> bool:
	var rel := Vector3(p.x - hinge.x, 0, p.z - hinge.z)
	return rel.length() <= radius and rel.dot(inside) > 0.0 and absf(p.y - hinge.y) < 1.5


# --- Host -------------------------------------------------------------------------

## Host: push player `id` along `velocity` (m/s, flat) for `seconds`.
func shove(id: int, velocity: Vector3, seconds: float) -> void:
	if not multiplayer.is_server():
		return
	if heist != null and heist.get("_move_watch") != null:
		heist._move_watch.grace_all()  # a push the host made, not a cheat (#255)
	_push.rpc(id, velocity, seconds)


## Host: hold player `id` at `node`'s position plus `offset` (node space).
func drag(id: int, node: Node3D, offset: Vector3) -> void:
	if multiplayer.is_server():
		_drag.rpc(id, node.get_path(), offset, true)


func undrag(id: int) -> void:
	if multiplayer.is_server():
		_drag.rpc(id, NodePath(), Vector3.ZERO, false)


## Host: put player `id` at `pos` (global): a leap onto the chandelier.
func place(id: int, pos: Vector3) -> void:
	if not multiplayer.is_server():
		return
	if heist != null and heist.get("_move_watch") != null:
		heist._move_watch.grace_all()
	_place.rpc(id, pos)


@rpc("authority", "call_local", "reliable")
func _place(id: int, pos: Vector3) -> void:
	if not _controls(id):
		return
	var p := heist.get_player(id) as CharacterBody3D
	p.global_position = pos
	p.velocity = Vector3.ZERO
	if "net_position" in p:
		p.net_position = p.position


# --- Every peer: the owner moves its own body ---------------------------------------

func _controls(id: int) -> bool:
	var p: Node3D = heist.get_player(id) if heist != null else null
	if p == null:
		return false
	var bot := multiplayer.is_server() and id != multiplayer.get_unique_id() and not id in multiplayer.get_peers()
	return p.is_multiplayer_authority() or bot


@rpc("authority", "call_local", "reliable")
func _push(id: int, velocity: Vector3, seconds: float) -> void:
	if _controls(id):
		_pushes[id] = [velocity, seconds, seconds]


@rpc("authority", "call_local", "reliable")
func _drag(id: int, path: NodePath, offset: Vector3, on: bool) -> void:
	if not _controls(id):
		return
	var n := get_node_or_null(path) as Node3D if on else null
	if n != null:
		_drags[id] = [n, offset]
	else:
		_drags.erase(id)


func _physics_process(delta: float) -> void:
	if heist == null or (_pushes.is_empty() and _drags.is_empty()):
		return
	for id: int in _pushes.keys():
		var p := heist.get_player(id) as CharacterBody3D
		var e: Array = _pushes[id]
		if p == null:
			_pushes.erase(id)
			continue
		var s := push_step(e[0], e[1], e[2], delta)
		_move(p, s[0])
		e[1] = s[1]
		if float(e[1]) <= 0.0:
			_pushes.erase(id)
	for id: int in _drags.keys():
		var p := heist.get_player(id) as CharacterBody3D
		var e: Array = _drags[id]
		var n := e[0] as Node3D
		if p == null or not is_instance_valid(n):
			_drags.erase(id)
			continue
		var goal: Variant = drag_goal(p.global_position, n.global_transform * (e[1] as Vector3))
		if goal == null:
			continue  # too far this frame: the host lets go on its next check
		_move(p, (goal as Vector3) - p.global_position)


func _move(p: CharacterBody3D, by: Vector3) -> void:
	if by.length_squared() < 0.0000001 or not p.is_inside_tree():
		return
	p.move_and_collide(Vector3(by.x, 0.0, by.z))
	if "net_position" in p:
		p.net_position = p.position  # what the others see
