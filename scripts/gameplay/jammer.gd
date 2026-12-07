class_name Jammer
extends Node
## The signal jammer (van tools spec, #45): hold E for USE_TIME while looking at a
## security camera to blind it for JAM_TIME; then the jammer recharges for
## RECHARGE seconds. The recharge lives on the item (tool_item.recharge_left), so
## handing the jammer over keeps it.
##
## Cameras hang 3 m up, out of the player's 2.6 m interact ray, so targeting is
## this node's own check (aim_target): the nearest camera within RANGE and within
## HALF_ANGLE of where you look, with no wall in between. player.gd asks every
## provider that has aim_target() when its own ray finds nothing.
##
## Jamming is a tool puzzle (#636, PuzzleWave): a press on the aimed camera opens
## the jammer's screen, two knobs to tune to the camera's wave. The target stays
## locked while it's open (the offer doesn't ask where you look); the host
## rechecks range and walls on the solve, as before. No match in time: a feedback
## whine (a 3 m noise) and 15 s more recharge (puzzle_mistake).
##
## An interaction provider in main.tscn, outside any level: it finds the level
## (group "heist") and the cameras (group "security_cameras").

const USE_TIME := 1.0
const JAM_TIME := 30.0
const RECHARGE := 60.0
const RANGE := 8.0
const HALF_ANGLE := 15.0
## The host re-checks range with a little slack for lag and the camera's sweep.
const HOST_RANGE_SLACK := 1.5

## The level (heist.gd). Found by group if not set (tests set it).
var heist: Node


func _ready() -> void:
	add_to_group("interaction_providers")


# --- Targeting --------------------------------------------------------------------

## Pure: the name of the camera to jam from `eye` looking along `forward`, or "".
## cams: [[name, position], ...]. blocked(from, to) -> true if a wall is in between.
static func pick_target(eye: Vector3, forward: Vector3, cams: Array, blocked: Callable) -> String:
	var best := ""
	var best_dist := INF
	for c in cams:
		var to: Vector3 = c[1] - eye
		var dist := to.length()
		if dist > RANGE or dist >= best_dist:
			continue
		if rad_to_deg(forward.angle_to(to)) > HALF_ANGLE:
			continue
		if blocked.call(eye, c[1]):
			continue
		best = c[0]
		best_dist = dist
	return best


## player.gd: an out-of-reach target for `peer` looking from `eye` along `forward`.
## "camera:<name>" when they hold the jammer and look at a camera, else "".
func aim_target(peer: int, eye: Vector3, forward: Vector3) -> String:
	var lvl := _level()
	if lvl == null or not lvl.is_active() or lvl.carried_tool(peer) != "jammer":
		return ""
	var cam_name := pick_target(eye, forward, _camera_list(), _wall_between)
	return "camera:" + cam_name if cam_name != "" else ""


# --- Interaction provider ------------------------------------------------------------

func get_interaction(target: String, peer: int) -> Dictionary:
	if not target.begins_with("camera:"):
		return {}
	var lvl := _level()
	if lvl == null or not lvl.is_active() or lvl.carried_tool(peer) != "jammer":
		return {}
	var cam := _camera(target.substr(7))
	if cam == null:
		return {}
	var item = lvl.carried_item(peer)
	if item.recharge_left > 0.0:
		return {"prompt": tr("Jammer recharging (%d s)") % ceili(item.recharge_left), "info_only": true}
	if cam.is_jammed():
		return {"prompt": tr("Camera jammed (%d s)") % ceili(cam.jammed_left), "info_only": true}
	return {"prompt": "Jam this camera", "time": USE_TIME, "puzzle": "wave"}


@rpc("any_peer", "call_local", "reliable")
func request_interact(target: String) -> void:
	if not multiplayer.is_server() or not target.begins_with("camera:"):
		return
	var peer := multiplayer.get_remote_sender_id()
	if peer == 0:
		peer = multiplayer.get_unique_id()
	var lvl := _level()
	var cam := _camera(target.substr(7))
	if not _in_reach(peer, cam):
		return
	if not lvl.interact_ok(peer, target, get_interaction(target, peer)):
		return  # the wave wasn't really tuned (PuzzleHost), or the hold not held (K15)
	_jam(peer, str(cam.name))


# --- The tool puzzle (#636) ---------------------------------------------------------

## PuzzleHost: where the puzzle's prop is (the camera), or null.
func puzzle_position(target: String):
	var cam := _camera(target.substr(7)) if target.begins_with("camera:") else null
	return cam.get_node("Head").global_position if cam != null else null


## PuzzleHost: may `peer` open the jammer's screen on `target`? In range of the
## camera from their eyes, with no wall between: the solve's own check.
func puzzle_reach_ok(peer: int, target: String) -> bool:
	return _in_reach(peer, _camera(target.substr(7)) if target.begins_with("camera:") else null)


## Host: `peer`'s eyes within RANGE (plus slack) of `cam`, no wall between.
func _in_reach(peer: int, cam: Node) -> bool:
	var lvl := _level()
	var p: Node3D = lvl.get_player(peer) if lvl != null else null
	if cam == null or p == null:
		return false
	var eye := p.global_position + Vector3(0, 1.6, 0)
	var cam_pos: Vector3 = cam.get_node("Head").global_position
	return eye.distance_to(cam_pos) <= RANGE + HOST_RANGE_SLACK and not _wall_between(eye, cam_pos)


## Host: the feedback whine (PuzzleHost checked it): a PuzzleWave.WHINE_NOISE m
## noise where the player stands, and the jammer recharges WHINE_RECHARGE s
## longer. Its offer turns to "recharging", which closes the screen.
func puzzle_mistake(peer: int, puzzle: String, kind: String) -> void:
	var lvl := _level()
	if puzzle != "wave" or kind != "whine" or lvl == null:
		return
	var item = lvl.carried_item(peer)
	var p: Node3D = lvl.get_player(peer)
	if item == null or p == null:
		return
	item.recharge_left = float(item.recharge_left) + PuzzleWave.WHINE_RECHARGE
	lvl.make_noise(p.global_position, PuzzleWave.WHINE_NOISE)
	print("[jammer] %d whined" % peer)
	lvl.heist_event.emit("jammer_whine", {"by": peer})


## Host: `peer` jams camera `cam_name`, if they hold a charged jammer.
func _jam(peer: int, cam_name: String) -> void:
	var lvl := _level()
	var cam := _camera(cam_name)
	if lvl == null or cam == null or not lvl.is_active() or lvl.carried_tool(peer) != "jammer":
		return
	var item = lvl.carried_item(peer)
	if item.recharge_left > 0.0 or cam.is_jammed():
		return
	cam.jam(JAM_TIME)
	item.recharge_left = RECHARGE
	print("[jammer] %s jammed" % cam_name)
	lvl.heist_event.emit("camera_jammed", {"by": peer, "camera": cam_name})


# --- Helpers ---------------------------------------------------------------------------

func _level() -> Node:
	if heist == null:
		heist = get_tree().get_first_node_in_group("heist")
	return heist


func _camera(cam_name: String) -> Node:
	for c in get_tree().get_nodes_in_group("security_cameras"):
		if str(c.name) == cam_name:
			return c
	return null


func _camera_list() -> Array:
	var out := []
	for c in get_tree().get_nodes_in_group("security_cameras"):
		out.append([str(c.name), c.get_node("Head").global_position])
	return out


func _wall_between(from: Vector3, to: Vector3) -> bool:
	var space := get_viewport().get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	# The camera's own mount isn't on layer 1, so any hit short of it is a wall.
	return not hit.is_empty() and hit.position.distance_to(to) > 0.3
