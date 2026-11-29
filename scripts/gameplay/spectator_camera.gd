class_name SpectatorCamera
extends Camera3D
## A spectator's view (online & voice spec §5, #63): it rides along in a live
## player's first-person camera. Click or Space switches to the next player (in
## peer-id order). There's no free camera, so a spectator can't scout the level.
##
## Active only on a machine whose peer is in Session.spectators. When that peer
## becomes a player (back at the van), its own Player camera takes over.

## The players root (game.gd's $Players). Set by game.gd.
var players_root: Node

var _session: Node
var _target := 0  # peer id being followed, 0 = none yet


func _ready() -> void:
	current = false


## The peer id being followed, or 0.
func target() -> int:
	return _target


## Pure: the next peer to follow after `current_id`, cycling through `ids`.
static func next_target(ids: Array[int], current_id: int) -> int:
	if ids.is_empty():
		return 0
	var sorted := ids.duplicate()
	sorted.sort()
	for id in sorted:
		if id > current_id:
			return id
	return sorted[0]


func follow_next() -> void:
	_target = next_target(_player_ids(), _target)


func _process(_delta: float) -> void:
	if not _is_spectating():
		_target = 0
		return
	var ids := _player_ids()
	if not _target in ids:
		_target = next_target(ids, 0)
	var p := players_root.get_node_or_null(str(_target)) if _target != 0 else null
	if p == null:
		return  # nobody to watch yet; stay where we are
	var cam := p.get_node_or_null("Head/Camera3D") as Camera3D
	if cam:
		global_transform = cam.global_transform
		fov = cam.fov
	if not current:
		make_current()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_spectating():
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if click or event.is_action_pressed("jump"):
		follow_next()
		get_viewport().set_input_as_handled()


func _is_spectating() -> bool:
	if _session == null:
		_session = get_tree().get_first_node_in_group("session")
	return Network.is_online() and players_root != null and _session != null \
		and _session.is_spectator(multiplayer.get_unique_id())


func _player_ids() -> Array[int]:
	var ids: Array[int] = []
	for p in players_root.get_children():
		ids.append(p.name.to_int())
	return ids
