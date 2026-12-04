class_name HudDeclutter
extends Node
## The first seconds of a heist show only what the player needs (#278, K1/K3).
## - Key hints: at most MAX_HINTS keys that matter right now, each dropped
##   once the player has pressed it this session.
## - The stats block (top right) stays hidden while it still says what it said
##   at the start (nothing secured, nothing opened) and there's no alarm.
## - visible_blocks(): how many text blocks are on screen (tests, telemetry).
## Added under the game scene; it only listens to input, never consumes it.
## Gameplay input reaches it before game.gd (a child gets unhandled input first).

const MAX_HINTS := 3
## Action -> hint text ({action} is filled with the key). Order = priority.
const HINTS := {
	"drop": {"text": "{drop} drop"},
	"throw": {"text": "{throw} throw"},
	"fire": {"text": "{fire} punch"},  # #332: only with something punchable in reach
	"interact": {"text": "{interact} use"},
	"ui_cancel": {"text": "{pause} pause"},  # staging only, so it ranks high there
	"crouch": {"text": "{crouch} crouch"},
	"sprint": {"text": "{sprint} sprint"},
}

## Actions pressed this session (survives Play again; a new launch starts over).
static var used := {}


## Pure (tested): the actions to hint for `ctx` ({holding, throwable, staging, punchable: bool})
## given the `used_actions` already pressed. Drop and throw only while holding
## something; pause only in staging.
static func hints(ctx: Dictionary, used_actions: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for action: String in HINTS:
		if used_actions.has(action):
			continue
		if action in ["drop", "throw"] and not ctx.get("holding", false):
			continue
		if action == "throw" and not ctx.get("throwable", true):
			continue  # the Founder's Statue, a drum (#342)
		if action == "ui_cancel" and not ctx.get("staging", false):
			continue
		if action == "fire" and not ctx.get("punchable", false):
			continue
		out.append(action)
		if out.size() == MAX_HINTS:
			break
	return out


## The hints for `actions` as keycap pairs for the status bar: [[key, verb], ...].
static func hint_pairs(actions: Array[String]) -> Array:
	var out := []
	for a in actions:
		var token := "{%s}" % HINTS[a].text.get_slice("{", 1).get_slice("}", 0)
		out.append(HudStatusBar.split_hint(I18n.t(HINTS[a].text), Glyphs.fill(token)))
	return out


## Pure (tested): whether the stats block shows: once its `text` differs from
## the heist's `start_text`, during an alarm, or once it has shown (`revealed`:
## cameras switched back on don't hide it again).
static func stats_shown(text: String, start_text: String, alarm: bool, revealed := false) -> bool:
	return text != "" and (revealed or alarm or text != start_text)


## Whether input is play (the same rule as player.gd): the mouse captured, or
## a headless scenario's virtual capture. Menus free the mouse.
static func in_play() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Network.dev_virtual_capture


## How many text blocks are visible under `root` (the UI): visible Labels with
## text and the HUD's drawn badge, chips and keycaps, counting a label inside a visible Panel (the role card) once per panel.
static func visible_blocks(root: Node) -> int:
	var n := 0
	for c in root.get_children():
		if c is CanvasItem and not c.visible:
			continue
		if c is Panel:
			n += 1 if _has_text(c) else 0
			continue
		if c is Label and c.text.strip_edges() != "":
			n += 1
		elif _draws_text(c):
			n += 1
		n += visible_blocks(c)
	return n


## The HUD's drawn widgets that show words or numbers: the mode badge, the stat
## chips, the status bar while it has key hints (its crew pips alone are no text).
static func _draws_text(c: Node) -> bool:
	if c is HudMode:
		return HudMode.MODES.has(c.mode)
	if c is HudStatChips:
		return not c.data.is_empty()
	if c is HudStatusBar:
		return not c.hints.is_empty()
	if c is HudPrompt:
		return c.text.strip_edges() != ""
	return false


static func _has_text(node: Node) -> bool:
	for c in node.get_children():
		if c is CanvasItem and not c.visible:
			continue
		if c is Label and c.text.strip_edges() != "":
			return true
		if _has_text(c):
			return true
	return false


## Unhandled input with the mouse captured: presses in menus, the pause menu
## or key rebinding never count as "used".
func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not in_play():
		return
	for action: String in HINTS:
		if InputMap.has_action(action) and event.is_action_pressed(action):
			used[action] = true
