class_name SettingsMenu
extends ColorRect
## The settings screen (#93): Graphics, Audio, Controls (with rebinding),
## Voice, Accessibility (#94) and Privacy (#91). Opened from the main menu and the pause menu (group "settings_menu").
## Every control writes straight to the Settings autoload, which applies and
## saves it at once.

## While set, the next key / mouse button pressed becomes this action's binding.
var _rebinding := ""
var _rebind_buttons := {}  # action -> Button
var _tabs: TabContainer


func _ready() -> void:
	add_to_group("settings_menu")
	color = Color(0.03, 0.03, 0.05, 0.97)  # opaque enough that the menu below doesn't show
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()

	var panel := VBoxContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -300
	panel.offset_right = 300
	panel.offset_top = -260
	panel.offset_bottom = 260
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)

	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	panel.add_child(title)

	_tabs = TabContainer.new()
	_tabs.custom_minimum_size = Vector2(600, 400)
	panel.add_child(_tabs)
	_tabs.add_child(_graphics_tab())
	_tabs.add_child(_audio_tab())
	_tabs.add_child(_controls_tab())
	_tabs.add_child(_voice_tab())
	_tabs.add_child(_accessibility_tab())
	_tabs.add_child(_privacy_tab())

	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(close)
	panel.add_child(back)


func open() -> void:
	_refresh_bindings()
	show()
	UiFocus.focus_first(self)  # gamepad navigation (Phase 10)


func close() -> void:
	_rebinding = ""
	hide()


## How many tabs (for tests).
func tab_count() -> int:
	return _tabs.get_tab_count()


## The rebind button for `action`, or null (for tests).
func rebind_button(action: String) -> Button:
	return _rebind_buttons.get(action)


# --- Tabs ---------------------------------------------------------------------------

func _graphics_tab() -> Control:
	var g := _grid("Graphics")
	var langs: Array = []
	var lang_labels: Array = []
	for l in I18n.LANGUAGES:
		langs.append(l[0])
		# Language names stay in their own language; only these two are translated.
		lang_labels.append(tr("System default") if l[0] == "auto" else (tr("Pseudo (testing)") if l[0] == "pseudo" else l[1]))
	_choice(g, "Language", "language", langs, lang_labels)
	_choice(g, "Window", "window_mode", ["windowed", "fullscreen"], [tr("Windowed"), tr("Fullscreen")])
	_check(g, "V-sync", "vsync")
	_choice(g, "Graphics quality", "graphics_quality", ["low", "medium", "high"], [tr("Low"), tr("Medium"), tr("High")])
	_slider(g, "Render scale", "render_scale", 0.5, 1.0, 0.05, "%d%%", 100.0)
	_choice(g, "Frame rate cap", "max_fps", [0, 30, 60, 120, 144, 240], [tr("Unlimited"), "30", "60", "120", "144", "240"])
	return g


func _audio_tab() -> Control:
	var g := _grid("Audio")
	for key in ["master", "sfx", "music", "voice"]:
		_slider(g, {"master": tr("Master"), "sfx": tr("Effects"), "music": tr("Music"), "voice": tr("Voice chat")}[key], key, 0.0, 1.0, 0.05, "%d%%", 100.0)
	return g


func _controls_tab() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Controls"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(g)
	_slider(g, "Mouse sensitivity", "mouse_sensitivity", 0.1, 3.0, 0.05, "%.2fx", 1.0)
	_slider(g, "Stick sensitivity", "stick_sensitivity", 0.1, 3.0, 0.05, "%.2fx", 1.0)
	_check(g, "Invert look Y", "invert_y")
	_slider(g, "Field of view", "fov", 60.0, 110.0, 1.0, "%d°", 1.0)
	_slider(g, "Camera motion (head bob, landing, sprint)", "camera_motion", 0.0, 1.0, 0.05, "%d%%", 100.0)
	for action in Settings.REBINDABLE:
		g.add_child(_label(action.capitalize()))
		var b := Button.new()
		b.custom_minimum_size.x = 220
		b.pressed.connect(_start_rebind.bind(action))
		g.add_child(b)
		_rebind_buttons[action] = b
	g.add_child(_label("Controller"))
	g.add_child(_label("Left stick move · right stick look · A jump · X use · B drop · Y throw"))
	var reset := Button.new()
	reset.text = "Reset controls to defaults"
	reset.pressed.connect(func() -> void:
		Settings.reset_controls()
		_refresh_bindings())
	g.add_child(_label(""))
	g.add_child(reset)
	_refresh_bindings()
	return scroll


func _voice_tab() -> Control:
	var g := _grid("Voice")
	_choice(g, "Talk", "voice_mode", ["push_to_talk", "open_mic"], [tr("Push to talk (V)"), tr("Open mic")])
	_check(g, "Shouting draws guards (host)", "voice_draws_guards")  # #340
	(g.get_child(g.get_child_count() - 1) as CheckBox).disabled = host_setting_locked()  # the host's choice counts
	g.add_child(_label(""))
	# Whether voice works here, and why not (VoiceRules.status_text): refreshed on open.
	var status := _label("")
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x = 320
	g.add_child(status)
	var refresh := func() -> void:
		status.text = VoiceRules.status_text(Network.transport, SteamService.available, Network.is_online())
	refresh.call()
	visibility_changed.connect(refresh)
	g.add_child(_label(""))
	g.add_child(_label("Players near you hear you; walls muffle. Mute someone from the pause menu."))
	return g


func _accessibility_tab() -> Control:
	var g := _grid("Accessibility")
	_slider(g, "Interface size", "ui_scale", 0.75, 1.5, 0.05, "%d%%", 100.0)
	_check(g, "Colour-blind colours", "colorblind")
	_check(g, "Press once instead of holding (E / T)", "hold_to_toggle")
	_check(g, "Easier timing (lock pins, hacks, knots)", "easy_timing")
	_check(g, "Hold instead of tool puzzles (slower)", "puzzle_hold_instead")
	_check(g, "Sound captions", "captions")
	return g


func _privacy_tab() -> Control:
	var g := _grid("Privacy")
	_check(g, "Send crash reports", "crash_reports")
	_check(g, "Send anonymous heist stats", "heist_stats")
	g.add_child(_label(""))
	g.add_child(_label("No names, Steam IDs or IP addresses. Details: docs/privacy.md"))
	return g


# --- Rebinding ------------------------------------------------------------------------

func _start_rebind(action: String) -> void:
	_rebinding = action
	_rebind_buttons[action].text = "Press a key… (Esc cancels)"


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _rebinding == "":
		if event.is_action_pressed("ui_cancel"):  # Esc closes settings, not the pause menu below
			get_viewport().set_input_as_handled()
			close()
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if not (event is InputEventKey and event.physical_keycode == KEY_ESCAPE):
		Settings.rebind(_rebinding, event)
	_rebinding = ""
	_refresh_bindings()


func _refresh_bindings() -> void:
	for action: String in _rebind_buttons:
		_rebind_buttons[action].text = Settings.binding_text(action)


# --- Building blocks -------------------------------------------------------------------

func _grid(tab_name: String) -> GridContainer:
	var g := GridContainer.new()
	g.name = tab_name
	g.columns = 2
	return g


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _slider(g: Container, text: String, key: String, lo: float, hi: float, step: float, fmt: String, scale: float) -> void:
	var value_label := _label("")
	var row := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.custom_minimum_size.x = 200
	s.value = Settings.get_value(key)
	var show_value := func(v: float) -> void: value_label.text = fmt % (v * scale)
	show_value.call(s.value)
	s.value_changed.connect(func(v: float) -> void:
		Settings.set_value(key, v)
		show_value.call(v))
	row.add_child(s)
	row.add_child(value_label)
	g.add_child(_label(text))
	g.add_child(row)


## A host-only setting (#340) can't be changed by a client while connected:
## only the host's counts.
static func host_setting_locked() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var mp: MultiplayerAPI = tree.root.multiplayer if tree != null else null
	return mp != null and mp.has_multiplayer_peer() and not (mp.multiplayer_peer is OfflineMultiplayerPeer) and not mp.is_server()


func _check(g: Container, text: String, key: String) -> void:
	var c := CheckBox.new()
	c.text = "On"
	c.button_pressed = Settings.get_value(key)
	c.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	g.add_child(_label(text))
	g.add_child(c)


func _choice(g: Container, text: String, key: String, values: Array, labels: Array) -> void:
	var o := OptionButton.new()
	for l in labels:
		o.add_item(l)
	o.selected = maxi(values.find(Settings.get_value(key)), 0)
	o.item_selected.connect(func(i: int) -> void: Settings.set_value(key, values[i]))
	g.add_child(_label(text))
	g.add_child(o)
