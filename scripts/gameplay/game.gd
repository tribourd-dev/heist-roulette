extends Node3D
## Root game scene: session flow, player spawning, mouse capture, HUD and menus.
## Heist rules live in heist.gd ($Heist).
##
## The host spawns one Player per connected peer through the MultiplayerSpawner
## (which replicates them to every client). Each player looks through their own
## first-person camera; the scene's Camera3D is only the shot behind the main menu.

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const HeistScript := preload("res://scripts/gameplay/heist.gd")

@onready var _players: Node3D = $Players
@onready var _spawner: MultiplayerSpawner = $PlayerSpawner
@onready var _overview_camera: Camera3D = $Camera3D
@onready var _menu: Control = $UI/MainMenu
@onready var _heist = $Heist
@onready var _ui: CanvasLayer = $UI

var _status: Label
var _banner: Label
var _prompt: Label
var _progress: ProgressBar
var _crosshair: Control
var _pause: Control
var _results: Control
var _results_title: Label
var _results_body: Label
var _play_again: Button
var _results_wait: Label
var _last_state := -1
var _log_timer := 0.0


func _ready() -> void:
	_heist.players_root = _players
	_spawner.add_spawnable_scene(PLAYER_SCENE.resource_path)
	_build_ui()
	Network.session_started.connect(_on_session_started)
	Network.session_ended.connect(_on_session_ended)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Network.apply_dev_args()


# --- Session -------------------------------------------------------------------

func _on_session_started() -> void:
	_menu.hide()
	_set_in_game_ui(true)
	if multiplayer.is_server():
		_heist.reset_state()
		_spawn_player(1)
		if Network.dev_heist_run:
			_dev_heist_run()
	_apply_mouse()


func _on_session_ended() -> void:
	for p in _players.get_children():
		p.queue_free()
	_set_in_game_ui(false)
	_pause.hide()
	_results.hide()
	_last_state = -1
	_overview_camera.make_current()
	_menu.show()
	_apply_mouse()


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
	p.position = _heist.spawn_point(_players.get_child_count())
	_players.add_child(p, true)


# --- Mouse / pause ---------------------------------------------------------------

func _apply_mouse() -> void:
	var playing := Network.is_online() and not _pause.visible and not _results.visible
	_crosshair.visible = playing
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if playing else Input.MOUSE_MODE_VISIBLE


func _set_paused(paused: bool) -> void:
	_pause.visible = paused
	_apply_mouse()


func _unhandled_input(event: InputEvent) -> void:
	if not Network.is_online() or _results.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_set_paused(not _pause.visible)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not _pause.visible \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_apply_mouse()  # click back into the game window


func _notification(what: int) -> void:
	# Alt-tabbing away frees the mouse, so show the pause panel to match.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and Network.is_online() and not _results.visible:
		_set_paused(true)


# --- Per-frame HUD -----------------------------------------------------------------

func _process(delta: float) -> void:
	if not Network.is_online():
		return
	var my_id := multiplayer.get_unique_id()
	var me = _players.get_node_or_null(str(my_id))

	if _heist.state != _last_state:
		_on_heist_state_changed(_heist.state)

	_status.text = "%s  ·  %d/%d crew  ·  E use · G drop · Shift sprint · Esc pause" % [
		"Hosting" if multiplayer.is_server() else "Connected",
		_players.get_child_count(), Network.MAX_PLAYERS,
	]
	_banner.visible = _heist.is_active()
	_banner.text = _banner_text(my_id)
	_banner.modulate = Color(1, 0.35, 0.35) if _heist.is_alarm() else Color.WHITE

	var prompt: String = me.interact_prompt if me else ""
	_prompt.text = prompt
	_prompt.visible = prompt != ""
	_progress.visible = prompt != "" and me.interact_progress > 0.0
	if me:
		_progress.value = me.interact_progress

	if _results.visible:
		_results_body.text = _results_text()

	if Network.dev_log_positions:
		_log_timer += delta
		if _log_timer >= 1.0:
			_log_timer = 0.0
			for p: Node3D in _players.get_children():
				print("[pos] me=%d player=%s at (%.2f, %.2f) state=%s" % [
					my_id, p.name, p.position.x, p.position.z, HeistScript.State.keys()[_heist.state]])


func _on_heist_state_changed(new_state: int) -> void:
	var ended := new_state == HeistScript.State.ESCAPED or new_state == HeistScript.State.FAILED
	var was_ended := _last_state == HeistScript.State.ESCAPED or _last_state == HeistScript.State.FAILED
	_last_state = new_state
	_results.visible = ended
	if ended:
		_pause.hide()
		_results_title.text = "HEIST COMPLETE" if new_state == HeistScript.State.ESCAPED else "HEIST FAILED"
		_results_title.modulate = Color(0.4, 1, 0.5) if new_state == HeistScript.State.ESCAPED else Color(1, 0.35, 0.35)
		_play_again.visible = multiplayer.is_server()
		_results_wait.visible = not multiplayer.is_server()
	if ended or was_ended:
		_apply_mouse()


func _banner_text(my_id: int) -> String:
	var lines := PackedStringArray()
	if _heist.is_alarm():
		var t := int(ceil(_heist.time_left))
		lines.append("ALARM!  %s  Police arrive in %d:%02d" % [_heist.alarm_reason, t / 60, t % 60])
	else:
		lines.append("STEALTH — stay out of sight of guards and cameras")
	lines.append("Secured: $%s   ·   Cameras: %s   ·   Vault: %s" % [
		HeistScript.money(_heist.cash),
		"ON" if _heist.cameras_on else "OFF",
		"OPEN" if _heist.vault_open else "LOCKED",
	])
	if _heist.is_cuffed(my_id):
		lines.append("YOU'VE BEEN CAUGHT — a free teammate can release you (hold E on you)")
	else:
		var bag = _heist.carried_bag(my_id)
		if bag != null:
			lines.append("Carrying $%s — bring it to the green zone by the van  (G to drop)" % HeistScript.money(bag.value))
	return "\n".join(lines)


func _results_text() -> String:
	var lines := PackedStringArray([_heist.result_text, ""])
	for p in _players.get_children():
		var pid := p.name.to_int()
		var status := "busted"
		if pid in _heist.escaped_ids:
			status = "escaped"
		elif _heist.is_cuffed(pid):
			status = "caught"
		elif _heist.state == HeistScript.State.ESCAPED:
			status = "left behind"
		lines.append("%s — %s" % [p.display_name(), status])
	return "\n".join(lines)


# --- Dev test ------------------------------------------------------------------------

## Host only: teleports through a whole successful heist, calling the same
## request functions a real player triggers, and prints what happened.
func _dev_heist_run() -> void:
	await get_tree().create_timer(1.0).timeout
	var me = _players.get_node("1")
	var steps := [
		["panel", Vector3(-8, 0.1, -20.5)],
		["vault", Vector3(8, 0.1, -12.8)],
		["bag:Loot2", Vector3(9, 0.1, -19.5)],
	]
	for s in steps:
		me.global_position = s[1]
		await get_tree().physics_frame
		await get_tree().physics_frame
		_heist.request_interact(s[0])
		print("[dev] %s -> cameras_on=%s vault_open=%s carrying=%s" % [
			s[0], _heist.cameras_on, _heist.vault_open, _heist.carried_bag(1) != null])
	me.global_position = Vector3(0, 0.1, 5.5)
	await get_tree().create_timer(0.3).timeout
	print("[dev] at van -> cash=$%d carrying=%s" % [_heist.cash, _heist.carried_bag(1) != null])
	_heist.request_interact("van")
	print("[dev] leave -> state=%s escaped=%s" % [HeistScript.State.keys()[_heist.state], _heist.escaped_ids])
	await get_tree().create_timer(0.5).timeout
	_heist.restart_heist()
	await get_tree().create_timer(0.3).timeout
	print("[dev] restart -> state=%s cash=%d vault_open=%s player_at=%s" % [
		HeistScript.State.keys()[_heist.state], _heist.cash, _heist.vault_open, me.global_position])


# --- UI construction ---------------------------------------------------------------

func _build_ui() -> void:
	_status = _make_label(16, Color.WHITE)
	_status.position = Vector2(16, 12)
	_ui.add_child(_status)

	_banner = _make_label(20, Color.WHITE)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_left = -400
	_banner.offset_right = 400
	_banner.offset_top = 40
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.add_child(_banner)

	_prompt = _make_label(22, Color(1, 0.92, 0.6))
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.offset_left = -300
	_prompt.offset_right = 300
	_prompt.offset_top = 40
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.add_child(_prompt)

	_progress = ProgressBar.new()
	_progress.set_anchors_preset(Control.PRESET_CENTER)
	_progress.offset_left = -120
	_progress.offset_right = 120
	_progress.offset_top = 75
	_progress.offset_bottom = 92
	_progress.max_value = 1.0
	_progress.show_percentage = false
	_ui.add_child(_progress)

	_crosshair = ColorRect.new()
	(_crosshair as ColorRect).color = Color(1, 1, 1, 0.85)
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -2
	_crosshair.offset_right = 2
	_crosshair.offset_top = -2
	_crosshair.offset_bottom = 2
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_crosshair)

	# Pause panel.
	var pause_box: VBoxContainer
	_pause = _make_overlay()
	pause_box = _pause.get_child(0)
	pause_box.add_child(_make_label(28, Color.WHITE, "PAUSED"))
	pause_box.add_child(_make_button("Resume", _set_paused.bind(false)))
	pause_box.add_child(_make_button("Leave game", Network.leave_game))

	# Results panel.
	_results = _make_overlay()
	var res_box: VBoxContainer = _results.get_child(0)
	_results_title = _make_label(34, Color.WHITE, "")
	res_box.add_child(_results_title)
	_results_body = _make_label(18, Color.WHITE, "")
	res_box.add_child(_results_body)
	_play_again = _make_button("Play again", func() -> void: _heist.restart_heist())
	res_box.add_child(_play_again)
	_results_wait = _make_label(16, Color(0.8, 0.8, 0.8), "Waiting for the host to start again…")
	res_box.add_child(_results_wait)
	res_box.add_child(_make_button("Leave game", Network.leave_game))

	_set_in_game_ui(false)
	_pause.hide()
	_results.hide()


func _set_in_game_ui(on: bool) -> void:
	for c: CanvasItem in [_status, _banner, _prompt, _progress]:
		c.visible = on
	if not on:
		_crosshair.visible = false


func _make_label(size: int, color: Color, text := "") -> Label:
	var l := Label.new()
	l.text = text
	l.modulate = color
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _make_button(text: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_pressed)
	return b


## Dimmed full-screen panel with a centred VBox as its first child.
func _make_overlay() -> Control:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.65)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -220
	box.offset_right = 220
	box.offset_top = -150
	box.offset_bottom = 150
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	bg.add_child(box)
	_ui.add_child(bg)
	return bg
