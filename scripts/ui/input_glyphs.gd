extends Node
## Button names in prompts (Steam Deck checklist, docs/qa/performance.md): the
## autoload `Glyphs`. Texts carry tokens like {interact}; fill() swaps each for
## the binding the player actually uses: the rebound key on keyboard/mouse, or
## the gamepad button (Xbox/Deck names) once a gamepad was used last.

## Tokens that aren't input actions, keyboard label and gamepad label.
const EXTRA := {"skip": ["F2", "D-pad down"], "pause": ["Esc", "Menu"], "move": ["WASD", "Left stick"],  # i18n-ignore (button names)
	"look": ["Mouse", "Right stick"]}  # i18n-ignore (button names)
## Triggers bound as axes (#267: aim, fire).
const PAD_TRIGGERS := {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"}  # i18n-ignore (button names)
const PAD_BUTTONS := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu",  # i18n-ignore (button names)
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",  # i18n-ignore (button names)
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",  # i18n-ignore (button names)
}

## True once the last input came from a gamepad (switches back on keyboard/mouse).
var gamepad := false


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		gamepad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		gamepad = false


## The name of the button bound to `action` for the current device.
func label(action: String) -> String:
	return label_for(action, gamepad)


## Pure: the label for `action` on keyboard/mouse (pad = false) or a gamepad.
static func label_for(action: String, pad: bool) -> String:
	if EXTRA.has(action):
		return EXTRA[action][1 if pad else 0]
	if not InputMap.has_action(action):
		return action
	for e in InputMap.action_get_events(action):
		if pad and e is InputEventJoypadButton:
			return PAD_BUTTONS.get(e.button_index, "Button %d" % e.button_index)  # i18n-ignore (button names)
		if pad and e is InputEventJoypadMotion and e.axis in PAD_TRIGGERS:
			return PAD_TRIGGERS[e.axis]
		if not pad and e is InputEventKey:
			var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
			return OS.get_keycode_string(code)
		if not pad and e is InputEventMouseButton:
			return {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB",
				MOUSE_BUTTON_WHEEL_UP: "Wheel up", MOUSE_BUTTON_WHEEL_DOWN: "Wheel down"}.get(e.button_index, "Mouse %d" % e.button_index)  # i18n-ignore (button names)
	return "?"


## Replace every {action} token in `text` with its button name.
func fill(text: String) -> String:
	return fill_with(text, gamepad)


static func fill_with(text: String, pad: bool) -> String:
	if not "{" in text:
		return text
	var out := text
	var re := RegEx.create_from_string("[{]([a-z_]+)[}]")
	for m in re.search_all(text):
		out = out.replace(m.get_string(0), label_for(m.get_string(1), pad))
	return out
