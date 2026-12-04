class_name HudPrompt
extends Control
## The prompt under the crosshair, drawn with keycaps instead of key words:
## "Hold E — open the door" shows as [E] with a hold mark, then "open the door".
## The prompts arrive with their keys already filled in (Glyphs.fill), so
## parse() finds "Hold/Press/Mash/Tap/release <key>" for the keys bound right
## now and turns them into keycap segments; everything else stays text.
## Lines that shout (an all-caps word then "!" or " —": NABBED!, GRABBED —) are
## drawn in the danger colour, the rest in white. English verbs only: in another
## language the key stays a word (still correct, just not a cap).

const FONT_SIZE := 22
const LINE := 31.0  # Hud.PROMPT_LINE
const KEY_FS := 18
const KEY_H := 27.0
const TEXT := Color(1, 1, 1)
## The verbs before a key, and the kind of mark the keycap gets.
const VERBS := {"hold": "hold", "press": "press", "mash": "mash", "tap": "mash", "release": "release"}
const GlyphsScript := preload("res://scripts/ui/input_glyphs.gd")

var text := ""
## [{tone, segs: [{t: "text"|"key", s, kind}]}]
var _lines: Array = []
static var _box: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_text(t: String) -> void:
	visible = t != ""
	if t == text:
		return
	text = t
	_lines = parse(t, key_labels())
	queue_redraw()


## The labels of every bound key right now (keyboard or pad, as Glyphs shows them).
static func key_labels() -> Array[String]:
	var out: Array[String] = []
	var tree := Engine.get_main_loop() as SceneTree
	var glyphs: Node = tree.root.get_node_or_null("Glyphs") if tree else null
	var pad: bool = glyphs != null and bool(glyphs.get("gamepad"))
	for a: StringName in InputMap.get_actions():
		if String(a).begins_with("ui_"):
			continue
		var l: String = GlyphsScript.label_for(a, pad)
		if l != "" and l != "?" and not out.has(l):
			out.append(l)
	return out


# --- Pure rules (unit-tested) -------------------------------------------------------

## Split `t` into lines of text and keycap segments, finding "<verb> <key>"
## for the labels in `keys`. The verb word goes (the cap's mark says it), and
## so does a " — " or " to " right after the key.
static func parse(t: String, keys: Array[String]) -> Array:
	var out := []
	var sorted := keys.duplicate()
	sorted.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	var alts := PackedStringArray()
	for k: String in sorted:
		alts.append(_escape(k))
	var re: RegEx = null
	if not alts.is_empty():
		re = RegEx.create_from_string("(?i)\\b(hold|press|mash|tap|release)\\s+(%s)(?![\\w])(\\s+—\\s+|\\s+to\\s+|\\s*)" % "|".join(alts))
	for line: String in t.split("\n"):
		var segs := []
		var at := 0
		if re != null:
			for m in re.search_all(line):
				if m.get_start() > at:
					segs.append({"t": "text", "s": line.substr(at, m.get_start() - at)})
				segs.append({"t": "key", "s": m.get_string(2), "kind": VERBS[m.get_string(1).to_lower()]})
				at = m.get_end()
		if at < line.length():
			segs.append({"t": "text", "s": line.substr(at)})
		out.append({"tone": tone(line), "segs": segs})
	return out


## "alert" for a line that shouts (NABBED!, GRABBED —, You're TIED UP), else "".
static func tone(line: String) -> String:
	var re := RegEx.create_from_string("\\b[A-Z]{3,}( [A-Z]{2,})*(!| —)")
	return "alert" if re.search(line) != null else ""


static func _escape(s: String) -> String:
	var out := ""
	for ch in s:
		out += "\\" + ch if ch in ".^$*+?()[]{}|\\/-" else ch
	return out


# --- Drawing ------------------------------------------------------------------------

## The drawn lines' rect in global coordinates (the brief panel steps aside for it).
func content_rect() -> Rect2:
	var font := get_theme_default_font()
	var w := 0.0
	for l: Dictionary in _lines:
		w = maxf(w, _line_width(font, l.segs))
	var r := get_global_rect()
	return Rect2(r.get_center().x - w / 2.0, r.position.y, w, LINE * _lines.size())


func _line_width(font: Font, segs: Array) -> float:
	var w := 0.0
	for s: Dictionary in segs:
		w += _seg_width(font, s)
	return w


func _seg_width(font: Font, s: Dictionary) -> float:
	if s.t == "key":
		return _cap_w(font, s.s) + (12.0 if s.kind in ["hold", "mash"] else 0.0) + 8.0
	return font.get_string_size(s.s, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


func _cap_w(font: Font, key: String) -> float:
	return maxf(font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, KEY_FS).x + 14.0, KEY_H)


func _draw() -> void:
	var font := get_theme_default_font()
	var danger := Palette.danger(Palette.enabled())
	var y := 0.0
	for l: Dictionary in _lines:
		var col := danger if l.tone == "alert" else TEXT
		var x := size.x / 2.0 - _line_width(font, l.segs) / 2.0
		var cy := y + LINE / 2.0
		for s: Dictionary in l.segs:
			if s.t == "key":
				x = _draw_key(font, s.s, s.kind, x, cy)
			else:
				var pos := Vector2(x, cy + font.get_ascent(FONT_SIZE) / 2.0 - 3.0)
				draw_string_outline(font, pos, s.s, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 6, Color.BLACK)
				draw_string(font, pos, s.s, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)
				x += font.get_string_size(s.s, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		y += LINE


## A keycap at `x` centred on `cy`, with its mark: a ring for hold, shake lines
## for mash, a hollow cap for release. Returns the x after it.
func _draw_key(font: Font, key: String, kind: String, x: float, cy: float) -> float:
	var kw := _cap_w(font, key)
	var cap := Rect2(x, cy - KEY_H / 2.0, kw, KEY_H)
	if _box == null:
		_box = StyleBoxFlat.new()
		_box.set_border_width_all(2)
		_box.border_width_bottom = 4
		_box.set_corner_radius_all(5)
	_box.bg_color = Color(0.1, 0.1, 0.12, 0.25 if kind == "release" else 0.9)
	_box.border_color = Color.WHITE
	draw_style_box(_box, cap)
	var ks := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, KEY_FS)
	draw_string(font, Vector2(x + (kw - ks.x) / 2.0, cy + font.get_ascent(KEY_FS) / 2.0 - 4.0), key,
		HORIZONTAL_ALIGNMENT_LEFT, -1, KEY_FS, Color.WHITE)
	x += kw
	match kind:
		"hold":  # a clock-hand ring: keep it down
			var c := Vector2(x + 8.0, cy)
			draw_arc(c, 6.0, -PI / 2.0, PI, 16, Color.BLACK, 4.0, true)
			draw_arc(c, 6.0, -PI / 2.0, PI, 16, Color.WHITE, 2.0, true)
			draw_line(c, c + Vector2(0, -4.0), Color.WHITE, 1.5, true)
			x += 12.0
		"mash":  # shake lines: again and again
			for i in 3:
				var lx := x + 3.0 + i * 3.5
				draw_line(Vector2(lx, cy - 6.0 + i * 2.0), Vector2(lx, cy + 6.0 - i * 2.0), Color.WHITE, 1.5, true)
			x += 12.0
	return x + 8.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_lines = parse(text, key_labels())
		queue_redraw()
