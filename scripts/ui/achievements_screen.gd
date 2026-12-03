class_name AchievementsScreen
extends ColorRect
## The Achievements screen (#277): every achievement (name, what to do, locked
## or unlocked, and progress for the counted ones) and this week's challenges,
## from the local profile, so it works without Steam. Built in code like the
## Locker; opened from the main menu and the Locker.

signal closed

## Counted achievements: id -> [source, target]. Sources: a Profile stat, "rank",
## or "targets" (targets escaped from, out of every target).
const COUNTED := {
	"CAREER_CRIMINAL": ["escapes", 25],
	"MASTERMIND": ["saboteur_wins", 10],
	"OVERACHIEVER": ["objectives_done", 25],
	"MADE_MAN": ["rank", 10],
	"WORLD_TOUR": ["targets", 0],
}

var _list: VBoxContainer
var _summary: Label
var _challenges: Label


## Pure: a row per achievement from profile data `d`: {id, name, text, unlocked, progress ("" or "n/m")}.
static func rows(d: Dictionary) -> Array[Dictionary]:
	var have: Array = d.get("achievements", []) if d.get("achievements") is Array else []
	var stats: Dictionary = d.get("stats", {}) if d.get("stats") is Dictionary else {}
	var progress_d: Dictionary = d.get("achievement_progress", {}) if d.get("achievement_progress") is Dictionary else {}
	var out: Array[Dictionary] = []
	for id: String in Achievements.LIST:
		var progress := ""
		if COUNTED.has(id):
			var src: String = COUNTED[id][0]
			var target: int = COUNTED[id][1]
			var n := 0
			match src:
				"rank":
					n = Progression.rank_for(int(d.get("xp", 0)))
				"targets":  # what's on offer in this build (the launch build: the two banks)
					var offer := Levels.available()
					target = offer.size()
					var escaped = progress_d.get("targets_escaped", [])
					n = offer.filter(func(t: String) -> bool: return escaped is Array and t in escaped).size()
				_:
					n = int(stats.get(src, 0))
			progress = "%d/%d" % [mini(n, target), target]
		out.append({"id": id, "name": Achievements.LIST[id][0], "text": Achievements.LIST[id][1],
			"unlocked": id in have, "progress": progress})
	return out


## "Unlocked 5/23", translated.
static func summary(d: Dictionary) -> String:
	var have := 0
	for r in rows(d):
		have += 1 if r.unlocked else 0
	return I18n.t("Unlocked %d/%d") % [have, Achievements.LIST.size()]


func _ready() -> void:
	color = Color(0.03, 0.03, 0.04, 0.97)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -360
	box.offset_right = 360
	box.offset_top = -260
	box.offset_bottom = 260
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var title := Label.new()
	title.text = "ACHIEVEMENTS"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_summary = Label.new()
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_summary)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(720, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_challenges = Label.new()
	_challenges.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_challenges.custom_minimum_size.x = 720
	_challenges.modulate = Color(1, 0.85, 0.45)
	box.add_child(_challenges)
	var close := Button.new()
	close.text = "Back"
	close.pressed.connect(func() -> void:
		hide()
		closed.emit())
	box.add_child(close)
	Profile.changed.connect(refresh)
	refresh()
	close.grab_focus.call_deferred()  # gamepads (K13)


## Rebuild the list from the Profile.
func refresh() -> void:
	if _list == null:
		return
	for c in _list.get_children():
		c.queue_free()
	var d: Dictionary = Profile.data
	_summary.text = summary(d)
	for r: Dictionary in rows(d):
		var l := Label.new()
		var mark := "✓" if r.unlocked else "○"  # i18n-ignore (marks)
		var line := "%s  %s — %s" % [mark, I18n.t(r.name), I18n.t(r.text)]
		if r.progress != "" and not r.unlocked:
			line += "   (%s)" % r.progress
		l.text = line
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.modulate = Color(1, 1, 1) if r.unlocked else Color(0.62, 0.62, 0.66)
		_list.add_child(l)
	var week := Challenges.this_week()
	_challenges.text = "\n".join(Challenges.menu_lines(Challenges.active_for(week, Network.dev_challenge),
		Profile.challenges_done_in(d, week)))
