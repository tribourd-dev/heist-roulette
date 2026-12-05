class_name RouteLine
extends Label
## The route line on the HUD (vault routes, #467; spec section 5): under the
## mode badge, "Next: " and the current step's short text, nothing else: no
## room, no distance, no arrow. Only while the heist runs on a level with a
## chosen route (hidden at the van, where the board is, and once escaped).
## Every peer reads the synced GBRouteTracker, REFRESH_HZ times a second.
## hud.gd adds it with one line.

const REFRESH_HZ := 10.0  # A7 (#579): with the tracker and the sync, within 0.5 s
const NEXT_TEXT := "Next: %s"
const TOP := 10.0 + HudMode.HEIGHT + 6.0
const HALF_W := 360.0
## Its height on screen (hud.gd puts the banner under it).
const HEIGHT := 30.0

var _acc := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -HALF_W
	offset_right = HALF_W
	offset_top = TOP
	offset_bottom = TOP + HEIGHT
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 20)
	add_theme_color_override("font_color", Color(1, 0.92, 0.6))
	add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	add_theme_constant_override("outline_size", 6)
	hide()


func _process(delta: float) -> void:
	_acc += delta
	if _acc < 1.0 / REFRESH_HZ:
		return
	_acc = 0.0
	refresh()


func refresh() -> void:
	var heist := get_tree().get_first_node_in_group("heist") if is_inside_tree() else null
	var t := line_for(heist)
	text = t
	visible = t != ""


## The line for this heist's state, "" when there's nothing to show. Every peer.
static func line_for(heist: Node) -> String:
	if heist == null or not heist.is_active():
		return ""
	var lvl = heist.get("level")
	var tracker = lvl.get_node_or_null("RouteTracker") if lvl is Level else null
	if tracker == null:
		return ""
	var step: Dictionary = tracker.current_step()
	return I18n.t(NEXT_TEXT) % I18n.t(step.short) if not step.is_empty() else ""
