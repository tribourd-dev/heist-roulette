extends Node3D
## Root game scene. The host spawns one Player per connected peer through the
## MultiplayerSpawner (which replicates them to every client), and each machine
## keeps the camera on its own player.

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const SPAWN_POINTS: Array[Vector3] = [
	Vector3(-2, 0.1, 2), Vector3(2, 0.1, 2), Vector3(-2, 0.1, -2), Vector3(2, 0.1, -2),
]
const CAMERA_OFFSET := Vector3(0, 12, 8)

@onready var _players: Node3D = $Players
@onready var _spawner: MultiplayerSpawner = $PlayerSpawner
@onready var _camera: Camera3D = $Camera3D
@onready var _menu: Control = $UI/MainMenu

var _hud: Label
var _log_timer := 0.0


func _ready() -> void:
	_spawner.add_spawnable_scene(PLAYER_SCENE.resource_path)
	_build_hud()
	Network.session_started.connect(_on_session_started)
	Network.session_ended.connect(_on_session_ended)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Network.apply_dev_args()


func _build_hud() -> void:
	_hud = Label.new()
	_hud.position = Vector2(16, 12)
	_hud.add_theme_font_size_override("font_size", 20)
	_hud.add_theme_constant_override("outline_size", 6)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud.hide()
	$UI.add_child(_hud)


func _on_session_started() -> void:
	_menu.hide()
	_hud.show()
	if multiplayer.is_server():
		_spawn_player(1)


func _on_session_ended() -> void:
	for p in _players.get_children():
		p.queue_free()
	_hud.hide()
	_menu.show()


func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		_spawn_player(id)


func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server():
		var p := _players.get_node_or_null(str(id))
		if p:
			p.queue_free()


func _spawn_player(id: int) -> void:
	if _players.has_node(str(id)):
		return
	var p := PLAYER_SCENE.instantiate()
	p.name = str(id)
	p.position = SPAWN_POINTS[_players.get_child_count() % SPAWN_POINTS.size()]
	_players.add_child(p, true)


func _process(delta: float) -> void:
	if not Network.is_online():
		return
	var me := _players.get_node_or_null(str(multiplayer.get_unique_id())) as Node3D
	if me:
		var target := me.global_position + CAMERA_OFFSET
		_camera.global_position = _camera.global_position.lerp(target, 1.0 - exp(-8.0 * delta))
	_hud.text = "%s  ·  %d/%d crew  ·  WASD to move  ·  Esc to leave" % [
		"Hosting" if multiplayer.is_server() else "Connected",
		_players.get_child_count(), Network.MAX_PLAYERS,
	]
	if Network.dev_log_positions:
		_log_timer += delta
		if _log_timer >= 1.0:
			_log_timer = 0.0
			for p: Node3D in _players.get_children():
				print("[pos] me=%d player=%s at (%.2f, %.2f)" % [
					multiplayer.get_unique_id(), p.name, p.position.x, p.position.z])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and Network.is_online():
		Network.leave_game()
