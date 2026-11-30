class_name BustedStamp
extends Control
## The "BUSTED!" stamp on a failed heist's results (#73, art direction: comic
## touches). A tilted red rubber stamp that slams down beside the title, never
## over the text. Its colour is Palette's danger colour (colour-blind aware);
## the word says it anyway.

const TILT_DEG := -12.0
## Where it lands with no title to follow: from the screen centre.
const OFFSET := Vector2(250.0, -230.0)
## Kept this far inside the screen's edges.
const EDGE := 12.0
const SLAM_TIME := 0.22
const SLAM_FROM := 2.6

## The title it sits beside (results_screen sets it); it follows the title as
## the reveal and payout lines move it.
var anchor: Label:
	set(value):
		anchor = value
		if anchor != null:
			anchor.item_rect_changed.connect(_place)

var _panel: Panel
var _label: Label


func _ready() -> void:
	name = "BustedStamp"
	set_anchors_preset(Control.PRESET_FULL_RECT)  # placed from the screen's centre in _place
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = Panel.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_label = Label.new()
	_label.text = tr("BUSTED!")
	_label.add_theme_font_size_override("font_size", 52)
	_label.add_theme_constant_override("outline_size", 10)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)
	hide()


## Slam it down (failed) or take it away (anything else).
func stamp(failed: bool) -> void:
	if not failed:
		hide()
		return
	var danger := Palette.danger(Palette.enabled())
	_label.add_theme_color_override("font_color", danger)
	_panel.add_theme_stylebox_override("panel", UiTheme.box(Color(0, 0, 0, 0.35), danger, 6, 8))
	var size_px := _label.get_minimum_size() + Vector2(36, 12)
	_panel.size = size_px
	_label.size = size_px
	_panel.pivot_offset = size_px / 2.0
	_panel.rotation_degrees = TILT_DEG
	_panel.scale = Vector2.ONE * SLAM_FROM
	_panel.modulate.a = 0.0
	show()
	_place()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_panel, "scale", Vector2.ONE, SLAM_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, SLAM_TIME * 0.5)


## Pure (tested): the stamp's centre for the title's words (an empty rect: no
## title), clamped so the whole stamp, tilt included, stays on the screen.
static func centre_for(title_text: Rect2, stamp_size: Vector2, screen: Vector2) -> Vector2:
	var c := screen / 2.0 + OFFSET
	if title_text.size != Vector2.ZERO:  # just right of the title's words, level with them
		c = Vector2(title_text.end.x + stamp_size.x / 2.0 + 16.0, title_text.get_center().y)
	var half := stamp_size / 2.0 + Vector2(EDGE, EDGE + stamp_size.x * 0.11)  # the tilt lifts a corner
	return Vector2(clampf(c.x, half.x, maxf(half.x, screen.x - half.x)),
		clampf(c.y, half.y, maxf(half.y, screen.y - half.y)))


## Beside the title. From the viewport, not this control's size: a hidden
## control isn't laid out yet when it's stamped. Sets the panel's local,
## untransformed position, so the slam's scale and tilt don't shift it.
func _place() -> void:
	if _panel == null or not is_inside_tree() or not visible:
		return
	var text := Rect2()
	if anchor != null and anchor.is_visible_in_tree() and anchor.text != "":
		var r := anchor.get_global_rect()
		var w := anchor.get_theme_font("font").get_string_size(anchor.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			anchor.get_theme_font_size("font_size")).x
		text = Rect2(r.get_center().x - w / 2.0, r.position.y, w, r.size.y)
	var c := centre_for(text, _panel.size, get_viewport_rect().size)
	_panel.position = c - get_global_rect().position - _panel.size / 2.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_VISIBILITY_CHANGED:
		_place()


func is_stamped() -> bool:
	return visible
