class_name HudStatusBar
extends Control
## The status line, top left, as pictures instead of a sentence (replaces
## "Hosting · 1/4 crew · E use · C crouch"): a crown when you host, one pip
## per crew slot (filled = taken), then the key hints as keycaps with a short
## verb after each (HudDeclutter decides which keys, at most 3, until used).

const H := 28.0
const PIP := 9.0
const KEY_FS := 15
const VERB_FS := 16
const PIP_ON := Color(1, 1, 1, 0.95)
const PIP_OFF := Color(1, 1, 1, 0.3)
const VERB := Color(0.9, 0.9, 0.9)

var crew := 0
var slots := 0
var host := false
## [[key, verb], ...]
var hints: Array = []
## The keycaps stop before this x (the mode badge's left edge; Hud.status_room).
var max_x := 700.0:
	set(v):
		if v != max_x:
			max_x = v
			queue_redraw()
static var _token_re: RegEx
static var _cap_box: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_crew(count: int, max_count: int, is_host: bool) -> void:
	if count == crew and max_count == slots and is_host == host:
		return
	crew = count
	slots = max_count
	host = is_host
	queue_redraw()


func set_hints(pairs: Array) -> void:
	if pairs == hints:
		return
	hints = pairs.duplicate()
	queue_redraw()


## Pure (tested): [key, verb] for a HudDeclutter hint text like "{drop} drop",
## already translated, using `key` for the token: the verb is the words left.
static func split_hint(translated: String, key: String) -> Array:
	if _token_re == null:
		_token_re = RegEx.create_from_string("[{][a-z_]+[}]")
	return [key, _token_re.sub(translated, "", true).strip_edges()]


## Pure (tested): how many hints of widths `widths` (keycap and verb, px) fit
## between `start` and `max_x`, in order: a hint that doesn't fit drops it and the rest.
static func fitting(widths: Array, start: float, limit: float) -> int:
	var x := start
	for i in widths.size():
		x += float(widths[i])
		if x > limit:
			return i
		x += 14.0
	return widths.size()


func _draw() -> void:
	var font := get_theme_default_font()
	var x := 0.0
	var cy := H / 2.0
	if host:
		HudIcon.draw(self, "crown", Vector2(x + 11.0, cy), 20.0, Color(1, 0.82, 0.3))
		x += 26.0
	for i in slots:
		var on := i < crew
		draw_circle(Vector2(x + PIP / 2.0, cy), PIP / 2.0 + 1.5, Color(0, 0, 0, 0.8))
		draw_circle(Vector2(x + PIP / 2.0, cy), PIP / 2.0, PIP_ON if on else PIP_OFF)
		x += PIP + 5.0
	x += 14.0
	var widths := []
	for pair: Array in hints:
		widths.append(_key_w(font, pair[0]) + 5.0 + font.get_string_size(pair[1], HORIZONTAL_ALIGNMENT_LEFT, -1, VERB_FS).x)
	for i in fitting(widths, x, max_x):
		var pair: Array = hints[i]
		var key: String = pair[0]
		var kw := _key_w(font, key)
		var cap := Rect2(x, 2.0, kw, H - 4.0)
		draw_style_box(_cap_style(), cap)
		var ks := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, KEY_FS)
		draw_string(font, Vector2(x + (kw - ks.x) / 2.0, cy + font.get_ascent(KEY_FS) / 2.0 - 3.0), key,
			HORIZONTAL_ALIGNMENT_LEFT, -1, KEY_FS, Color.WHITE)
		x += kw + 5.0
		var verb: String = pair[1]
		var pos := Vector2(x, cy + font.get_ascent(VERB_FS) / 2.0 - 2.0)
		draw_string_outline(font, pos, verb, HORIZONTAL_ALIGNMENT_LEFT, -1, VERB_FS, 5, Color.BLACK)
		draw_string(font, pos, verb, HORIZONTAL_ALIGNMENT_LEFT, -1, VERB_FS, VERB)
		x += font.get_string_size(verb, HORIZONTAL_ALIGNMENT_LEFT, -1, VERB_FS).x + 14.0


func _key_w(font: Font, key: String) -> float:
	return maxf(font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, KEY_FS).x + 12.0, 24.0)


static func _cap_style() -> StyleBoxFlat:
	if _cap_box == null:
		_cap_box = StyleBoxFlat.new()
		_cap_box.bg_color = Color(0.1, 0.1, 0.12, 0.85)
		_cap_box.border_color = Color(1, 1, 1, 0.8)
		_cap_box.set_border_width_all(1)
		_cap_box.border_width_bottom = 3
		_cap_box.set_corner_radius_all(4)
	return _cap_box


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()
