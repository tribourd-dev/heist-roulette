class_name PauseMenu
extends ColorRect
## Pause panel shown while the mouse is free: Resume / Locker (staging only,
## #78) / Leave game. Emits signals; the game scene decides what Resume and
## Leave do. The Locker is a child panel it opens itself.

signal resume_pressed
signal leave_pressed

var _locker_btn: Button
var _locker: Locker
var _training_btn: Button
var _skip_btn: Button
var _mutes: VBoxContainer


func _ready() -> void:
	color = Color(0, 0, 0, 0.6)
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -120
	box.offset_right = 120
	box.offset_top = -110
	box.offset_bottom = 110
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)

	var resume := Button.new()
	resume.text = "Resume"
	resume.pressed.connect(resume_pressed.emit)
	box.add_child(resume)

	_locker_btn = Button.new()
	_locker_btn.text = "Locker"
	_locker_btn.pressed.connect(func() -> void: _locker.show())
	box.add_child(_locker_btn)

	# The training heist with friends (#153): the host starts it at staging.
	_training_btn = Button.new()
	_training_btn.text = "Training heist"
	_training_btn.tooltip_text = "Play the tutorial heist together (no bots)"
	_training_btn.pressed.connect(func() -> void:
		var game := get_tree().current_scene
		var heist := get_tree().get_first_node_in_group("heist")
		if game != null and heist != null and get_tree().get_first_node_in_group("tutorial") == null:
			Tutorial.start(game, heist)
			resume_pressed.emit())
	box.add_child(_training_btn)

	_skip_btn = Button.new()
	_skip_btn.text = "Skip tutorial"
	_skip_btn.pressed.connect(Network.leave_game)
	box.add_child(_skip_btn)

	var settings_btn := Button.new()
	settings_btn.text = "Settings"
	settings_btn.pressed.connect(func() -> void: get_tree().call_group("settings_menu", "open"))
	box.add_child(settings_btn)

	# Steam games (#61): open the Steam overlay's invite dialog for our lobby.
	var invite := Button.new()
	invite.text = "Invite friends (Steam)"
	invite.pressed.connect(func() -> void: SteamService.open_invite_overlay(Network.steam_lobby_id))
	box.add_child(invite)
	visibility_changed.connect(func() -> void: invite.visible = Network.transport == "steam")

	# Voice (#62): mute a crewmate, just for you, for this session.
	_mutes = VBoxContainer.new()
	box.add_child(_mutes)
	visibility_changed.connect(_update_mutes)

	var leave := Button.new()
	leave.text = "Leave game"
	leave.pressed.connect(leave_pressed.emit)
	box.add_child(leave)

	_locker = Locker.new()
	_locker.hide()
	add_child(_locker)
	visibility_changed.connect(_update_locker)
	visibility_changed.connect(func() -> void:
		if visible:
			UiFocus.focus_first(self))  # gamepad navigation (Phase 10)


## The Locker only opens at staging: cosmetics never change mid-heist.
func _update_locker() -> void:
	var heist := get_tree().get_first_node_in_group("heist")
	var staging: bool = heist != null and heist.is_staging()
	_locker_btn.visible = staging
	var in_tutorial := get_tree().get_first_node_in_group("tutorial") != null
	_training_btn.visible = staging and multiplayer.is_server() and not in_tutorial and not multiplayer.get_peers().is_empty()
	_skip_btn.visible = in_tutorial
	if not visible or not staging:
		_locker.hide()


## One "Mute <name>" toggle per other peer, while voice chat is on.
func _update_mutes() -> void:
	for c in _mutes.get_children():
		c.queue_free()
	var voice := get_tree().get_first_node_in_group("voice")
	if not visible or voice == null or not voice.is_active():
		_mutes.visible = false
		return
	var ids: Array[int] = []
	for p in multiplayer.get_peers():
		ids.append(p)
	if not multiplayer.is_server() and not 1 in ids:
		ids.append(1)
	ids.sort()
	for id in ids:
		var t := CheckButton.new()
		t.text = tr("Mute %s") % Network.display_name(id)
		t.button_pressed = voice.is_muted(id)
		t.toggled.connect(func(on: bool) -> void: voice.set_muted(id, on))
		_mutes.add_child(t)
	_mutes.visible = not ids.is_empty()
