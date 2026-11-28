extends Node3D
## Root game scene. The host spawns one Player per connected peer through the
## MultiplayerSpawner (which replicates them to every client). Each player looks
## through their own first-person camera; the scene's Camera3D is only the
## overview shot behind the main menu.
##
## Mouse: captured while playing. Esc frees it and opens the pause panel.

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const SPAWN_POINTS: Array[Vector3] = [
	Vector3(-2, 0.1, 2), Vector3(2, 0.1, 2), Vector3(-2, 0.1, -2), Vector3(2, 0.1, -2),
]

@onready var _players: Node3D = $Players
@onready var _spawner: MultiplayerSpawner = $PlayerSpawner
@onready var _overview_camera: Camera3D = $Camera3D
@onready var _menu: Control = $UI/MainMenu

var _hud: Label
var _crosshair: Control
var _pause: Control
var _log_timer := 0.0


func _ready() -> void:
	_spawner.add_spawnable_scene(PLAYER_SCENE.resource_path)
	_build_hud()
	Network.session_started.connect(_on_session_started)
	Network.session_ended.connect(_on_session_ended)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Network.apply_dev_args()


# --- UI ----------------------------------------------------------------------

func _build_hud() -> void:
	_hud = Label.new()
	_hud.position = Vector2(16, 12)
	_hud.add_theme_font_size_override("font_size", 18)
	_hud.add_theme_constant_override("outline_size", 6)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud.hide()
	$UI.add_child(_hud)

	# Small dot in the middle of the screen.
	_crosshair = ColorRect.new()
	_crosshair.color = Color(1, 1, 1, 0.85)
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -2
	_crosshair.offset_right = 2
	_crosshair.offset_top = -2
	_crosshair.offset_bottom = 2
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.hide()
	$UI.add_child(_crosshair)

	# Pause panel: Resume / Leave.
	_pause = ColorRect.new()
	(_pause as ColorRect).color = Color(0, 0, 0, 0.6)
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.hide()
	$UI.add_child(_pause)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -120
	box.offset_right = 120
	box.offset_top = -60
	box.offset_bottom = 60
	box.add_theme_constant_override("separation", 10)
	_pause.add_child(box)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)
	var resume := Button.new()
	resume.text = "Resume"
	resume.pressed.connect(_set_playing.bind(true))
	box.add_child(resume)
	var leave := Button.new()
	leave.text = "Leave game"
	leave.pressed.connect(Network.leave_game)
	box.add_child(leave)


## true = mouse captured, controls live. false = mouse free, pause panel shown.
func _set_playing(playing: bool) -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if playing else Input.MOUSE_MODE_VISIBLE
	_pause.visible = not playing
	_crosshair.visible = playing


func _unhandled_input(event: InputEvent) -> void:
	if not Network.is_online():
		return
	if event.is_action_pressed("ui_cancel"):
		_set_playing(_pause.visible)  # toggle
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not _pause.visible \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_set_playing(true)  # click back into the game window


func _notification(what: int) -> void:
	# Alt-tabbing away frees the mouse, so show the pause panel to match.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and Network.is_online():
		_set_playing(false)


# --- Session -------------------------------------------------------------------

func _on_session_started() -> void:
	_menu.hide()
	_hud.show()
	_set_playing(true)
	if multiplayer.is_server():
		_spawn_player(1)


func _on_session_ended() -> void:
	for p in _players.get_children():
		p.queue_free()
	_hud.hide()
	_set_playing(false)
	_pause.hide()
	_overview_camera.make_current()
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
	_hud.text = "%s  ·  %d/%d crew  ·  WASD move · Mouse look · Shift sprint · Space jump · Esc pause" % [
		"Hosting" if multiplayer.is_server() else "Connected",
		_players.get_child_count(), Network.MAX_PLAYERS,
	]
	if Network.dev_log_positions:
		_log_timer += delta
		if _log_timer >= 1.0:
			_log_timer = 0.0
			for p: Node3D in _players.get_children():
				print("[pos] me=%d player=%s at (%.2f, %.2f) yaw=%.0f" % [
					multiplayer.get_unique_id(), p.name, p.position.x, p.position.z,
					rad_to_deg(p.rotation.y)])
