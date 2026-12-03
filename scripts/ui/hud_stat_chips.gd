class_name HudStatChips
extends Control
## Heist stats as icons, top right (replaces the "Secured: … / Cameras: ON /
## Vault: LOCKED" text block). A loot bar fills towards the score line, then a
## row of chips: cameras, vault, safe, hostage time, the job. Each chip is a
## shape plus a state badge (lock/unlock, slash, check), and a colour on top,
## so colour is never the only signal. Fed a data dictionary by game.gd:
## {cash: int, line: int, cameras: bool, vault: "open"|"locked" (optional),
## safe: same (optional), hostage_s: int, job: "done"|"todo"|"" }. Empty hides it.

const WIDTH := 220.0
const BAR_H := 24.0
const CHIP := 36.0
const GAP := 8.0
const DIM := Color(0.85, 0.85, 0.85)
const GOLD := Color(1.0, 0.8, 0.25)

var data := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, BAR_H + GAP + CHIP + 4.0)
	var settings := get_node_or_null("/root/Settings")
	if settings != null and settings.has_signal("changed"):
		settings.changed.connect(func(_key: String) -> void: queue_redraw())  # the colour-blind palette


## Pure (tested): the chip row's scale so a row `row_w` wide fits in `width` (never above 1).
static func row_scale(row_w: float, width: float) -> float:
	return minf(1.0, width / row_w) if row_w > 0.0 else 1.0


func set_data(d: Dictionary) -> void:
	visible = not d.is_empty()
	if d == data:
		return
	data = d.duplicate()
	queue_redraw()


# --- Pure rules (unit-tested) -------------------------------------------------------

## "$950", "$4.2k", "$12k", "$1.5M": short enough for the loot bar.
static func short_money(v: int) -> String:
	if v < 1000:
		return "$%d" % v
	if v < 10000:
		return "$%sk" % _one_decimal(v / 1000.0)
	if v < 1000000:
		return "$%dk" % int(v / 1000)
	return "$%sM" % _one_decimal(v / 1000000.0)


static func _one_decimal(x: float) -> String:
	var t := "%.1f" % (floorf(x * 10.0) / 10.0)
	return t.trim_suffix(".0")


## The loot bar's fill (0..1): cash over the score line; full once met. No line: 0.
static func fill(cash: int, line: int) -> float:
	return clampf(float(cash) / line, 0.0, 1.0) if line > 0 else 0.0


## The chips for `d`, in order: [{icon, badge ("" = none), tone ("good"|"danger"|"dim"), text}].
static func chips(d: Dictionary) -> Array:
	var out := []
	if d.has("cameras"):
		out.append({"icon": "camera" if d.cameras else "camera_off", "badge": "",
			"tone": "danger" if d.cameras else "good", "text": ""})
	for k: String in ["vault", "safe"]:
		if d.get(k, "") != "":
			var open: bool = d[k] == "open"
			out.append({"icon": k, "badge": "unlock" if open else "lock", "tone": "good" if open else "dim", "text": ""})
	if int(d.get("hostage_s", 0)) > 0:
		out.append({"icon": "hostage", "badge": "", "tone": "good", "text": "+%ds" % int(d.hostage_s)})
	if d.get("job", "") != "":
		var done: bool = d.job == "done"
		out.append({"icon": "job", "badge": "check" if done else "", "tone": "good" if done else "dim", "text": ""})
	return out


static func tone_color(tone: String, colorblind: bool) -> Color:
	match tone:
		"good":
			return Palette.good(colorblind)
		"danger":
			return Palette.danger(colorblind)
	return DIM


# --- Drawing ------------------------------------------------------------------------

func _draw() -> void:
	if data.is_empty():
		return
	var cb := Palette.enabled()
	var font := get_theme_default_font()
	var w := size.x
	# The loot bar: a bag, then the bar with the amount inside it.
	var cash := int(data.get("cash", 0))
	var line := int(data.get("line", 0))
	var met := line > 0 and cash >= line
	HudIcon.draw(self, "bag", Vector2(BAR_H * 0.5, BAR_H * 0.5), BAR_H, GOLD)
	var bar := Rect2(BAR_H + 6.0, 0, w - BAR_H - 6.0, BAR_H)
	draw_rect(bar, Color(0, 0, 0, 0.6))
	if line > 0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * fill(cash, line), BAR_H)), Palette.good(cb).darkened(0.4) if met else GOLD.darkened(0.25))
	draw_rect(bar, Color(1, 1, 1, 0.5), false, 1.5)
	var amount := short_money(cash) + (" / " + short_money(line) if line > 0 else "")
	_label(font, amount, bar.get_center(), 16, Color.WHITE)
	# The chips, right-aligned under the bar; a row wider than the block shrinks to fit.
	var list := chips(data)
	var widths := []
	var row_w := 0.0
	for ch: Dictionary in list:
		var cw := CHIP
		if ch.text != "":
			cw += font.get_string_size(ch.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 4.0
		widths.append(cw)
		row_w += cw + (6.0 if row_w > 0.0 else 0.0)
	var k := row_scale(row_w, w)
	draw_set_transform(Vector2(w * (1.0 - k), (BAR_H + GAP) * (1.0 - k)), 0.0, Vector2(k, k))
	var x := w
	for i in range(list.size() - 1, -1, -1):
		var ch: Dictionary = list[i]
		var col := tone_color(ch.tone, cb)
		var cw: float = widths[i]
		x -= cw
		var cell := Rect2(x, BAR_H + GAP, cw, CHIP)
		draw_rect(cell, Color(0, 0, 0, 0.45))
		var ic := Vector2(x + CHIP * 0.5, cell.get_center().y)
		HudIcon.draw(self, ch.icon, ic, CHIP * 0.6, col)
		if ch.badge != "":
			HudIcon.draw_badge(self, ch.badge, ic, CHIP * 0.6, col)
		if ch.text != "":
			_label(font, ch.text, Vector2(x + CHIP + (cw - CHIP) * 0.5 - 2.0, cell.get_center().y), 15, col)
		x -= 6.0
	draw_set_transform(Vector2.ZERO)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


func _label(font: Font, t: String, center: Vector2, fs: int, color: Color) -> void:
	var sz := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var pos := center + Vector2(-sz.x / 2.0, font.get_ascent(fs) / 2.0 - 2.0)
	draw_string_outline(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color.BLACK)
	draw_string(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
