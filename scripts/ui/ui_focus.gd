class_name UiFocus
extends RefCounted
## Gamepad and keyboard menu navigation (Phase 10): when a menu opens, its first
## usable button takes focus, so the D-pad / arrow keys (ui_up, ui_down) and
## A / Enter (ui_accept) work without a mouse (Steam Deck). Godot moves focus
## between buttons by itself once one has it.


## The first visible, enabled Button under `root` (tree order), or null. Pure.
static func first_button(root: Node) -> Button:
	if root is Button and root.is_visible_in_tree() and not root.disabled \
			and root.focus_mode != Control.FOCUS_NONE:
		return root
	for c in root.get_children():
		var b := first_button(c)
		if b != null:
			return b
	return null


## Focus `root`'s first button on the next frame (after the menu has laid out).
static func focus_first(root: Node) -> void:
	if root == null or not root.is_inside_tree():
		return
	var b := first_button(root)
	if b != null:
		b.call_deferred("grab_focus")
