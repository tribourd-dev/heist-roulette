class_name HudMode
extends Control
## The heist mode badge, top centre: an icon, one word and (alarm, assault) a
## countdown, in the mode's colour. It replaces the always-on headline
## sentence ("STEALTH — stay out of sight of guards and cameras"): the sentence
## that explains a mode shows under the badge for EXPLAIN_MS after the mode
## changes, then only the badge stays (game.gd asks explain_shown()).
## Shape + word + colour: never colour alone (Palette).

const EXPLAIN_MS := 6000
const HEIGHT := 36.0
## id -> icon, word, tone. The words are translatable (tr at draw time).
const MODES := {
	"stealth": {"icon": "eye", "text": "STEALTH", "tone": "calm"},
	"casing": {"icon": "person", "text": "CASING", "tone": "good"},
	"trespass": {"icon": "warning", "text": "STAFF ONLY", "tone": "chaos"},
	"alarm": {"icon": "siren", "text": "ALARM", "tone": "danger"},
	"assault": {"icon": "shield", "text": "ASSAULT", "tone": "danger"},
}
const CALM := Color(0.6, 0.85, 1.0)

var mode := ""
var timer := ""
var _box := StyleBoxFlat.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_border_width_all(2)
	_box.set_corner_radius_all(int(HEIGHT / 2.0))
	var settings := get_node_or_null("/root/Settings")
	if settings != null and settings.has_signal("changed"):
		settings.changed.connect(func(_key: String) -> void: queue_redraw())  # the colour-blind palette


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


## Show mode `id` (a MODES key; "" hides it) with an optional countdown text.
func set_mode(id: String, timer_text := "") -> void:
	visible = MODES.has(id)
	if id == mode and timer_text == timer:
		return
	mode = id
	timer = timer_text
	queue_redraw()


func _process(_delta: float) -> void:
	if visible and MODES.get(mode, {}).get("tone", "") == "danger":
		queue_redraw()  # the pulse


# --- Pure rules (unit-tested) -------------------------------------------------------

## The mode for the heist's state, most urgent first.
static func mode_for(assault: bool, alarm: bool, trespassing: bool, unmasked: bool) -> String:
	if assault:
		return "assault"
	if alarm:
		return "alarm"
	if trespassing:
		return "trespass"
	if unmasked:
		return "casing"
	return "stealth"


## Whether the explaining sentence still shows: for EXPLAIN_MS after the mode changed at `since_ms`.
static func explain_shown(since_ms: int, now_ms: int) -> bool:
	return now_ms - since_ms < EXPLAIN_MS


## "1:30" (a minute or more) or "12 s".
static func countdown(seconds: float) -> String:
	var t := int(ceil(maxf(seconds, 0.0)))
	return "%d:%02d" % [t / 60, t % 60] if t >= 60 else I18n.t("%d s") % t


static func tone_color(tone: String, colorblind: bool) -> Color:
	match tone:
		"good":
			return Palette.good(colorblind)
		"chaos":
			return Palette.chaos(colorblind)
		"danger":
			return Palette.danger(colorblind)
	return CALM


# --- Drawing ------------------------------------------------------------------------

## The badge's width for its current text (centred on the control).
func badge_width() -> float:
	if not MODES.has(mode):
		return 0.0
	var font := get_theme_default_font()
	var w := HEIGHT + font.get_string_size(tr(MODES[mode].text), HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 14.0
	if timer != "":
		w += font.get_string_size(timer, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 14.0
	return w


func _draw() -> void:
	if not MODES.has(mode):
		return
	var m: Dictionary = MODES[mode]
	var col := tone_color(m.tone, Palette.enabled())
	var font := get_theme_default_font()
	var bw := badge_width()
	var r := Rect2(size.x / 2.0 - bw / 2.0, 0, bw, HEIGHT)
	var alpha := 0.6
	if m.tone == "danger":
		alpha = 0.55 + 0.25 * sin(Time.get_ticks_msec() / 180.0)
	_box.bg_color = Color(0, 0, 0, alpha) if m.tone != "danger" else Color(col.darkened(0.6), alpha)
	_box.border_color = col
	draw_style_box(_box, r)
	HudIcon.draw(self, m.icon, Vector2(r.position.x + HEIGHT * 0.6, HEIGHT / 2.0), HEIGHT * 0.6, col)
	var x := r.position.x + HEIGHT + 2.0
	x = _text(font, tr(m.text), x, 19, col) + 12.0
	if timer != "":
		draw_line(Vector2(x - 6.0, 7.0), Vector2(x - 6.0, HEIGHT - 7.0), Color(col, 0.6), 1.5)
		_text(font, timer, x + 2.0, 22, Color.WHITE)


func _text(font: Font, t: String, x: float, fs: int, color: Color) -> float:
	var pos := Vector2(x, HEIGHT / 2.0 + font.get_ascent(fs) / 2.0 - 2.0)
	draw_string_outline(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color.BLACK)
	draw_string(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	return x + font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
