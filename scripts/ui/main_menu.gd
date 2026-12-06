extends Control
## Main menu: host or join online through Steam (friends' lobbies, #61), or on
## the LAN by IP.

var _address: LineEdit
var _status: Label
var _friends_box: VBoxContainer


func _ready() -> void:
	_build_ui()
	_ask_tutorial_once.call_deferred()
	Network.player_connected.connect(func(id: int) -> void: _log(tr("Player %d joined") % id))
	Network.player_disconnected.connect(func(id: int) -> void: _log(tr("Player %d left") % id))
	Network.connection_succeeded.connect(func() -> void: _log(tr("Connected! My id: %d") % multiplayer.get_unique_id()))
	Network.connection_failed.connect(func() -> void:
		_log(Network.join_failed_reason if Network.join_failed_reason != "" else tr("Connection failed")))
	# The Steam overlay's "Join game" / an accepted invite, while we're in the menu.
	SteamService.join_requested.connect(func(lobby_id: int) -> void:
		if not Network.is_online():
			_join_lobby(lobby_id))
	# The friends list refreshes on its button only: listing friends starts Steam,
	# which must not happen just because the menu is showing (#125).
	Network.server_disconnected.connect(func() -> void: _log(Network.host_end_message(Network.host_end_reason)))


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Gamepad navigation (Phase 10): the first button takes focus whenever the
	# menu shows.
	visibility_changed.connect(func() -> void:
		if visible:
			UiFocus.focus_first(self))
	(func() -> void: UiFocus.focus_first(self)).call_deferred()
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.05, 0.05, 0.08, 0.85)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	# The column scrolls when it's taller than the screen (a big UI scale, a
	# list of friends' games, #73), following gamepad focus, so Settings is
	# always reachable to turn the scale back down.
	var scroll := ScrollContainer.new()
	scroll.name = "MenuScroll"
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_top = 16
	scroll.offset_bottom = -16
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var centre := CenterContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(centre)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 360
	box.add_theme_constant_override("separation", 12)
	centre.add_child(box)

	var title := Label.new()
	title.text = "HEIST ROULETTE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)

	# The build id (Phase 9): the version, and in dev builds the commit, so a
	# bug report or a screenshot says which build it came from.
	var build := Label.new()
	build.text = build_id()
	build.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	build.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	build.grow_vertical = Control.GROW_DIRECTION_BEGIN
	build.offset_right = -10
	build.offset_bottom = -8
	build.modulate = Color(1, 1, 1, 0.45)
	build.add_theme_font_size_override("font_size", 13)
	add_child(build)

	var tutorial_btn := Button.new()
	tutorial_btn.text = "Tutorial"
	tutorial_btn.tooltip_text = "The training heist, solo with bot crewmates (about 10 minutes)"
	tutorial_btn.pressed.connect(start_tutorial)
	box.add_child(tutorial_btn)

	# Advanced training (#232): Part 3 of the warehouse, on its own.
	var advanced_btn := Button.new()
	advanced_btn.text = "Advanced training"
	advanced_btn.tooltip_text = "Masks, tapes and takedowns, about 5 minutes"
	advanced_btn.pressed.connect(start_advanced_training)
	box.add_child(advanced_btn)
	# Field training (#280): Part 4, the rest of the kit.
	var field_btn := Button.new()
	field_btn.text = "Field training"
	field_btn.tooltip_text = "Punches, phones, the knot, weapons, spoken orders, the negotiator and the police, about 5 minutes"
	field_btn.pressed.connect(start_field_training)
	box.add_child(field_btn)

	var host_btn := Button.new()
	host_btn.text = "Host game"
	host_btn.pressed.connect(_on_host_pressed)
	box.add_child(host_btn)

	# The Character screen: build your crew member from the toon kit.
	var char_btn := Button.new()
	char_btn.text = "Character"
	char_btn.tooltip_text = "Build your crew member: body, face, hat and colours"
	char_btn.pressed.connect(open_character)
	box.add_child(char_btn)
	_char_btn = char_btn
	if Network.parse_dev_args(OS.get_cmdline_user_args()).customize:  # --customize
		open_character.call_deferred()

	# Achievements and this week's challenges (#277), from the local profile.
	var ach_btn := Button.new()
	ach_btn.text = "Achievements"
	ach_btn.tooltip_text = "Every achievement, your progress, and this week's challenges"
	ach_btn.pressed.connect(open_achievements)
	box.add_child(ach_btn)
	var challenges := Label.new()
	challenges.name = "WeeklyChallenges"
	_challenges_label = challenges
	_ach_btn = ach_btn
	_refresh_challenges()
	Profile.changed.connect(_refresh_challenges)
	visibility_changed.connect(_refresh_challenges)  # back to the menu: a new week, a done tick
	challenges.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	challenges.grow_vertical = Control.GROW_DIRECTION_BEGIN
	challenges.offset_left = 14
	challenges.offset_bottom = -10
	challenges.modulate = Color(1, 0.85, 0.45, 0.9)
	challenges.add_theme_font_size_override("font_size", 14)
	add_child(challenges)

	_address = LineEdit.new()
	_address.text = "127.0.0.1"
	_address.placeholder_text = "Host IP address"
	box.add_child(_address)
	# Steam Deck / gamepad: there's no keyboard, so ask Steam for its on-screen one.
	_address.focus_entered.connect(func() -> void:
		if Glyphs.gamepad:
			SteamService.show_keyboard(_address.get_global_rect()))

	var join_btn := Button.new()
	join_btn.text = "Join"
	join_btn.pressed.connect(_on_join_pressed)
	box.add_child(join_btn)

	_status = Label.new()
	_status.text = "Not connected"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(_status)

	# Online through Steam (#61): host a friends-only lobby, or join a friend's.
	var host_steam := Button.new()
	host_steam.text = "Host online (Steam)"
	host_steam.disabled = not SteamService.available
	host_steam.pressed.connect(_on_host_steam_pressed)
	box.add_child(host_steam)
	_friends_box = VBoxContainer.new()
	box.add_child(_friends_box)
	var refresh := Button.new()
	refresh.text = "Refresh friends' games"
	refresh.disabled = not SteamService.available
	refresh.pressed.connect(_refresh_friends)
	box.add_child(refresh)

	var settings_btn := Button.new()
	settings_btn.text = "Settings"
	settings_btn.pressed.connect(func() -> void: get_tree().call_group("settings_menu", "open"))
	box.add_child(settings_btn)

	# Whether online play through Steam is possible right now (#125).
	var steam_line := Label.new()
	steam_line.text = SteamService.status_line()
	steam_line.modulate = Color(0.75, 0.8, 0.9)
	steam_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	steam_line.add_theme_font_size_override("font_size", 14)
	box.add_child(steam_line)

	# The save system recovered a corrupt profile (#76): say so once, here.
	if Profile.warning != "":
		var warn := Label.new()
		warn.text = Profile.warning
		warn.modulate = Color(1, 0.75, 0.3)
		warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		warn.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(warn)


## Host a solo session that starts the training heist (#152, #153).
func start_tutorial() -> void:
	Network.dev_tutorial = true
	var err := Network.host_game(Network.dev_port)  # --port too (the full test: 7777 was taken)
	if err != OK:
		Network.dev_tutorial = false
		_log(tr("Could not host (error %d)") % err)


## Host a solo session that starts the warehouse at Part 3 (#232).
func start_advanced_training() -> void:
	Network.tutorial_part = 3
	start_tutorial()
	if not Network.dev_tutorial:
		Network.tutorial_part = 1  # hosting failed: back to normal


## Host a solo session that starts the warehouse at Part 4 (#280).
func start_field_training() -> void:
	Network.tutorial_part = 4
	start_tutorial()
	if not Network.dev_tutorial:
		Network.tutorial_part = 1  # hosting failed: back to normal


var _challenges_label: Label
var _ach_btn: Button
var _char_btn: Button


## This week's challenges on the menu (#277), redrawn when they may have changed.
func _refresh_challenges() -> void:
	if _challenges_label == null:
		return
	var week := Challenges.this_week()
	_challenges_label.text = "\n".join(Challenges.menu_lines(Challenges.active_for(week, Network.dev_challenge),
		Profile.challenges_done_in(Profile.data, week)))


## The Character screen (docs/art/toon-kit.md) over the menu.
func open_character() -> void:
	var s := CharacterScreen.new()
	s.name = "CharacterScreen"
	s.closed.connect(func() -> void:
		s.queue_free()
		if _char_btn != null:
			_char_btn.grab_focus())
	add_child(s)


## The Achievements screen (#277) over the menu.
func open_achievements() -> void:
	var s := AchievementsScreen.new()
	s.name = "AchievementsScreen"
	s.closed.connect(func() -> void:
		s.queue_free()
		if _ach_btn != null:
			_ach_btn.grab_focus())  # gamepads: focus back on the menu (K13)
	add_child(s)


## First launch: ask once whether to play the training heist (#153).
func _ask_tutorial_once() -> void:
	if Profile.data.get("tutorial_prompted", true) or DisplayServer.get_name() == "headless":
		return
	Profile.mark_tutorial_prompted()
	var dlg := ConfirmationDialog.new()
	dlg.title = tr("Welcome to Heist Roulette")
	dlg.dialog_text = tr("Play the training heist? (about 10 minutes)")
	dlg.ok_button_text = tr("Play")
	dlg.cancel_button_text = tr("Not now")
	dlg.confirmed.connect(start_tutorial)
	add_child(dlg)
	dlg.popup_centered()


func _on_host_pressed() -> void:
	var err := Network.host_game(Network.dev_port)
	_log(tr("Hosting on port %d") % Network.dev_port if err == OK else tr("Could not host (error %d)") % err)


func _on_host_steam_pressed() -> void:
	var err := Network.host_steam()
	_log(tr("Creating a Steam lobby...") if err == OK else SteamService.status_line())


## Friends playing Heist Roulette in a lobby, each with a Join button.
func _refresh_friends() -> void:
	if _friends_box == null:
		return
	for c in _friends_box.get_children():
		c.queue_free()
	if not SteamService.available:
		return
	var lobbies := SteamService.friend_lobbies()
	if lobbies.is_empty():
		var none := Label.new()
		none.text = "No friends hosting right now"
		none.modulate = Color(0.7, 0.7, 0.75)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_friends_box.add_child(none)
	for l in lobbies:
		var b := Button.new()
		b.text = "Join %s" % l.name
		b.pressed.connect(_join_lobby.bind(l.lobby_id))
		_friends_box.add_child(b)


func _join_lobby(lobby_id: int) -> void:
	Network.join_failed_reason = ""
	var err := Network.join_steam_lobby(lobby_id)
	_log(tr("Joining over Steam...") if err == OK else SteamService.status_line())


func _on_join_pressed() -> void:
	var err := Network.join_game(_address.text.strip_edges())
	_log(tr("Connecting to %s...") % _address.text if err == OK else tr("Could not join (error %d)") % err)


func _log(msg: String) -> void:
	_status.text = msg
	print("[menu] ", msg)


## "v0.1.0" in a release; "v0.1.0 · dev 1a2b3c4d5e6f" in debug builds.
static func build_id() -> String:
	var v := "v%s" % str(ProjectSettings.get_setting("application/config/version", "0"))
	if OS.is_debug_build():
		var c := ScenarioRunner.commit_id()
		v += " · dev" + (" " + c if c != "" else "")  # i18n-ignore
	return v
