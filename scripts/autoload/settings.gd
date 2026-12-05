extends Node
## Player settings (#93): graphics, audio, controls, voice and accessibility (#94). Saved in the
## profile (Profile.data.settings) and applied live. Autoload `Settings`.
##
## - Values are always sanitised: clamped to their limits, the right type, and
##   unknown keys are ignored.
## - Rebinding replaces an action's keyboard/mouse binding; gamepad bindings
##   (added here at start-up, so every action works on a controller / Steam Deck)
##   stay. Bindings are saved as small dictionaries (event_to_dict).
## - player.gd reads look_delta() / stick_look() and `fov` from here.

signal changed(key: String)

## Mouse look radians per pixel at sensitivity 1.0 (the old fixed value).
const BASE_MOUSE := 0.0025
## Stick look radians per second at full tilt and sensitivity 1.0.
const BASE_STICK := 3.0

const DEFAULTS := {
	"window_mode": "windowed",  # or "fullscreen"
	"vsync": true,
	"render_scale": 1.0,
	"graphics_quality": "high",  # low / medium / high: shadows and anti-aliasing (Phase 9)
	"max_fps": 0,  # 0 = unlimited
	"master": 1.0,
	"sfx": 1.0,
	"music": 0.8,
	"voice": 1.0,
	"mouse_sensitivity": 1.0,
	"stick_sensitivity": 1.0,
	"invert_y": false,
	"fov": 80.0,
	"camera_motion": 1.0,  # head bob, landing dip, sprint FOV (CameraFeel); 0 = off
	"voice_mode": "push_to_talk",  # or "open_mic" (voice, #62)
	"voice_draws_guards": true,  # host: a shout makes a noise guards hear (#340)
	"ui_scale": 1.0,  # accessibility (#94): menus and HUD size
	"colorblind": false,  # Palette's red-green safe colours
	"hold_to_toggle": false,  # one press starts a "hold E/T", the next stops it
	"easy_timing": false,  # wider sweet spot, slower needle on every timing gauge (#279)
	"puzzle_hold_instead": false,  # tool puzzles (#628) as the plain hold, 1.5 times as long (public)
	"captions": true,  # [Alarm blaring] etc. (Captions)
	"language": "auto",  # I18n.LANGUAGES (#96)
	"crash_reports": true,  # Telemetry (#91): on by default; off in Settings → Privacy
	"heist_stats": true,  # anonymous heist stats: on by default; off in Settings → Privacy
	"bindings": {},  # action -> event_to_dict(), keyboard/mouse only
}
const RANGES := {
	"render_scale": [0.5, 1.0],
	"master": [0.0, 1.0], "sfx": [0.0, 1.0], "music": [0.0, 1.0], "voice": [0.0, 1.0],
	"mouse_sensitivity": [0.1, 3.0],
	"stick_sensitivity": [0.1, 3.0],
	"fov": [60.0, 110.0],
	"camera_motion": [0.0, 1.0],
	"ui_scale": [0.75, 1.5],
}
const CHOICES := {
	"window_mode": ["windowed", "fullscreen"],
	"graphics_quality": ["low", "medium", "high"],
	"voice_mode": ["push_to_talk", "open_mic"],
	"language": ["auto", "en", "fr", "de", "es", "pt_BR", "zh_CN", "pseudo"],
	"max_fps": [0, 30, 60, 120, 144, 240],
}
## Volume setting -> audio bus.
const BUSES := {"master": "Master", "sfx": "SFX", "music": "Music", "voice": "Voice"}  # i18n-ignore
## Actions the player can rebind (keyboard/mouse), in menu order.
const REBINDABLE: Array[String] = ["move_up", "move_down", "move_left", "move_right", "sprint", "jump",
	"interact", "take", "drop", "throw", "takedown", "aim", "fire", "mask", "crouch", "toggle_secret", "voice_talk", "talk_to_npc", "ping",
	"prep_board"]
## Gamepad defaults: action -> [JoyButton] or [axis, direction].
const GAMEPAD := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0],
	"look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0],
	"look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0],
	"jump": [JOY_BUTTON_A], "drop": [JOY_BUTTON_B], "interact": [JOY_BUTTON_X], "throw": [JOY_BUTTON_Y],
	"take": [JOY_BUTTON_RIGHT_SHOULDER], "sprint": [JOY_BUTTON_LEFT_STICK], "takedown": [JOY_BUTTON_LEFT_SHOULDER],
	"toggle_secret": [JOY_BUTTON_BACK], "mask": [JOY_BUTTON_DPAD_UP], "crouch": [JOY_BUTTON_RIGHT_STICK], "voice_talk": [JOY_BUTTON_DPAD_RIGHT], "talk_to_npc": [JOY_BUTTON_MISC1], "ui_cancel": [JOY_BUTTON_START],
	# Aim down sights, fire, and the hold-up lines (#267). D-pad right is push-to-talk,
	# so the lines cycle on D-pad left only (the wheel goes both ways).
	"aim": [JOY_AXIS_TRIGGER_LEFT, 1.0], "fire": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"line_next": [JOY_BUTTON_DPAD_LEFT],
	"ping": [JOY_BUTTON_DPAD_DOWN],
	"prep_board": [JOY_BUTTON_PADDLE1],  # the Grand Bank's prep board (#464): Back is the secret card, so a back paddle  # mark it for the crew (#275); in the tutorial it also skips a skippable step
}

## The profile to read/write (the Profile autoload; tests set their own).
var profile: Node

## The project's own keyboard/mouse events per action, captured once before any
## saved binding is applied, so reset_controls() can restore them.
static var _default_events := {}


func _ready() -> void:
	if profile == null:
		profile = get_node_or_null("/root/Profile")
	_capture_defaults()
	_add_gamepad_defaults()
	_ensure_buses()
	AudioBuses.ensure()  # World/Ambience/UI under SFX, voice ducking (#150)
	UiTheme.apply()  # the UI look (#73), for every screen
	apply_all()


# --- Values -------------------------------------------------------------------------

func get_value(key: String):
	return _current().get(key, DEFAULTS.get(key))


## Set, sanitise, apply live and save. Unknown keys are ignored.
func set_value(key: String, value) -> void:
	if not DEFAULTS.has(key) or key == "bindings":
		return
	var s := _current()
	s[key] = value
	s = sanitize(s)
	_store(s)
	apply(key)
	changed.emit(key)


## Pure: `raw` merged over the defaults, clamped and typed; unknown keys dropped.
static func sanitize(raw: Dictionary) -> Dictionary:
	var out := {}
	for key: String in DEFAULTS:
		var d = DEFAULTS[key]
		var v = raw.get(key, d)
		if RANGES.has(key):
			v = clampf(float(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else float(d), RANGES[key][0], RANGES[key][1])
		elif CHOICES.has(key):
			v = v if v in CHOICES[key] else d
		elif typeof(d) == TYPE_BOOL:
			v = bool(v) if typeof(v) in [TYPE_BOOL, TYPE_INT] else d
		elif typeof(d) == TYPE_DICTIONARY:
			v = v if typeof(v) == TYPE_DICTIONARY else {}
		out[key] = v
	return out


## Pure: what a graphics quality preset sets (Phase 9). The sun's shadows are
## the biggest cost on a greybox level; MSAA smooths the box edges.
static func quality_preset(id: String) -> Dictionary:
	match id:
		"low":
			return {"msaa": Viewport.MSAA_DISABLED, "shadow_size": 1024, "sun_shadows": false}
		"medium":
			return {"msaa": Viewport.MSAA_2X, "shadow_size": 2048, "sun_shadows": true}
	return {"msaa": Viewport.MSAA_4X, "shadow_size": 4096, "sun_shadows": true}


# --- Applying -------------------------------------------------------------------------

func apply_all() -> void:
	for key: String in DEFAULTS:
		apply(key)


func apply(key: String) -> void:
	var v = get_value(key)
	match key:
		"window_mode":
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if v == "fullscreen" else DisplayServer.WINDOW_MODE_WINDOWED)
		"vsync":
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v else DisplayServer.VSYNC_DISABLED)
		"render_scale":
			if is_inside_tree():
				get_viewport().scaling_3d_scale = v
		"graphics_quality":
			if is_inside_tree():
				var q: Dictionary = quality_preset(v)
				get_viewport().msaa_3d = q.msaa
				RenderingServer.directional_shadow_atlas_set_size(q.shadow_size, true)
				get_tree().call_group("quality_listeners", "apply_quality", q)
		"ui_scale":
			if is_inside_tree():
				get_tree().root.content_scale_factor = v
		"max_fps":
			Engine.max_fps = v
		"language":
			I18n.apply(v)
		"master", "sfx", "music", "voice":
			var bus := AudioServer.get_bus_index(BUSES[key])
			if bus >= 0:
				AudioServer.set_bus_mute(bus, v <= 0.0)
				AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(v, 0.0001)))
		"bindings":
			apply_bindings(v)


## Set the InputMap's keyboard/mouse events from `bindings` (action ->
## event_to_dict()); actions not in it get their project defaults. Gamepad events
## are never touched. Doesn't save anything.
func apply_bindings(bindings: Dictionary) -> void:
	for action in REBINDABLE:
		if not InputMap.has_action(action):
			continue
		for e in InputMap.action_get_events(action):
			if _is_kbm(e):
				InputMap.action_erase_event(action, e)
		if bindings.has(action):
			InputMap.action_add_event(action, dict_to_event(bindings[action]))
		else:
			for e in _default_events.get(action, []):
				InputMap.action_add_event(action, e)


## Bind `action` to `event` (keyboard key or mouse button), apply and save.
func rebind(action: String, event: InputEvent) -> void:
	if not action in REBINDABLE or not _is_kbm(event):
		return
	var s := _current()
	var b: Dictionary = s.bindings.duplicate()
	b[action] = event_to_dict(event)
	s.bindings = b
	_store(s)
	apply_bindings(b)
	changed.emit("bindings")


## Back to the project's default keys (and forget saved bindings).
func reset_controls() -> void:
	var s := _current()
	s.bindings = {}
	_store(s)
	apply_bindings({})
	changed.emit("bindings")


## The keys/buttons currently bound to `action`, as text for the menu.
static func binding_text(action: String) -> String:
	var parts := []
	for e in InputMap.action_get_events(action):
		if _is_kbm(e):
			parts.append(e.as_text().replace(" (Physical)", "").replace(" - Physical", ""))
	return ", ".join(parts) if not parts.is_empty() else "—"


# --- Events <-> dictionaries ------------------------------------------------------------

static func event_to_dict(e: InputEvent) -> Dictionary:
	if e is InputEventKey:
		return {"key": int(e.physical_keycode if e.physical_keycode != 0 else e.keycode)}
	if e is InputEventMouseButton:
		return {"mouse": int(e.button_index)}
	return {}


static func dict_to_event(d: Dictionary) -> InputEvent:
	if d.has("mouse"):
		var mb := InputEventMouseButton.new()
		mb.button_index = int(d.mouse)
		return mb
	var k := InputEventKey.new()
	k.physical_keycode = int(d.get("key", 0))
	return k


# --- Look math (player.gd) --------------------------------------------------------------

## Pure: (yaw, pitch) change for a mouse move of `relative` pixels.
static func look_delta(relative: Vector2, sensitivity: float, invert: bool) -> Vector2:
	var pitch := relative.y if invert else -relative.y
	return Vector2(-relative.x, pitch) * BASE_MOUSE * sensitivity


## Pure: (yaw, pitch) change for the right stick at `axis` over `delta` seconds.
## `axis` is Input.get_vector(look_left, look_right, look_up, look_down).
static func stick_look(axis: Vector2, sensitivity: float, invert: bool, delta: float) -> Vector2:
	var pitch := axis.y if invert else -axis.y
	return Vector2(-axis.x, pitch) * BASE_STICK * sensitivity * delta


# --- Internals ---------------------------------------------------------------------------

func _current() -> Dictionary:
	var raw = profile.data.get("settings", {}) if profile else {}
	return sanitize(raw if typeof(raw) == TYPE_DICTIONARY else {})


func _store(s: Dictionary) -> void:
	if profile:
		profile.data["settings"] = s
		profile.save_profile()


static func _is_kbm(e: InputEvent) -> bool:
	return e is InputEventKey or e is InputEventMouseButton


func _capture_defaults() -> void:
	if not _default_events.is_empty():
		return
	for action in REBINDABLE:
		if InputMap.has_action(action):
			_default_events[action] = InputMap.action_get_events(action).filter(_is_kbm)


func _add_gamepad_defaults() -> void:
	for action: String in GAMEPAD:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		var spec: Array = GAMEPAD[action]
		var e: InputEvent
		if spec.size() == 2:
			var m := InputEventJoypadMotion.new()
			m.axis = spec[0]
			m.axis_value = spec[1]
			e = m
		else:
			var b := InputEventJoypadButton.new()
			b.button_index = spec[0]
			e = b
		if not InputMap.action_has_event(action, e):
			InputMap.action_add_event(action, e)


func _ensure_buses() -> void:
	for key: String in BUSES:
		var name: String = BUSES[key]
		if AudioServer.get_bus_index(name) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, name)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
