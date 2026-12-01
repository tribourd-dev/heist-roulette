class_name Locker
extends ColorRect
## The Locker (#78): buy and equip cosmetics, at staging, from the pause menu.
## Built in code like the other UI. Reads and writes only the local Profile;
## what you equip reaches the others through your player's public_profile.

signal closed

var _header: Label
var _tabs: TabContainer
var _message: Label


func _ready() -> void:
	color = Color(0.03, 0.03, 0.04, 0.97)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -320
	box.offset_right = 320
	box.offset_top = -230
	box.offset_bottom = 230
	box.add_theme_constant_override("separation", 8)
	add_child(box)

	var title := Label.new()
	title.text = "LOCKER"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_header = Label.new()
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_header)

	_tabs = TabContainer.new()
	_tabs.custom_minimum_size = Vector2(640, 330)
	box.add_child(_tabs)

	_message = Label.new()
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.modulate = Color(1, 0.8, 0.4)
	box.add_child(_message)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var ach := Button.new()
	ach.text = "Achievements"  # #277
	ach.pressed.connect(func() -> void:
		var s := AchievementsScreen.new()
		s.closed.connect(func() -> void:
			s.queue_free()
			ach.grab_focus())  # gamepads: focus back on the Locker (K13)
		add_child(s))
	row.add_child(ach)
	var close := Button.new()
	close.text = "Back"
	close.pressed.connect(func() -> void:
		hide()
		closed.emit())
	row.add_child(close)

	Profile.changed.connect(refresh)
	refresh()


## Rebuild the header and every list from the Profile.
func refresh() -> void:
	if _tabs == null:
		return
	var xp: int = int(Profile.data.get("xp", 0))
	var rank := Progression.rank_for(xp)
	var next := Progression.xp_for_rank(mini(rank + 1, Progression.MAX_RANK))
	_header.text = "Rank %d   ·   %s / %s XP   ·   Bank: $%s" % [rank, Unlocks._money(xp), Unlocks._money(next),
		Unlocks._money(int(Profile.data.get("cash", 0)))]
	var current := _tabs.current_tab
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	for kind in Unlocks.KINDS:
		_tabs.add_child(_list_for(kind))
	_tabs.current_tab = clampi(current, 0, _tabs.get_tab_count() - 1)


func _list_for(kind: String) -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = tr(Unlocks.KIND_NAMES[kind])
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for id in Unlocks.ids_of(kind):
		list.add_child(_row(id))
	return scroll


func _row(id: String) -> Control:
	var d := Unlocks.get_def(id)
	var row := HBoxContainer.new()
	var swatch := ColorRect.new()
	swatch.color = d.look.get("color", Color.GRAY)
	swatch.custom_minimum_size = Vector2(22, 22)
	row.add_child(swatch)
	var name_label := Label.new()
	name_label.text = tr(d.name)
	if d.has("text"):  # perks say what they do
		name_label.text += " — " + tr(d.text)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var meta := Label.new()
	meta.text = "rank %d · %s" % [d.rank, "free" if d.price == 0 else "$" + Unlocks._money(d.price)]
	meta.modulate = Color(0.75, 0.75, 0.75)
	row.add_child(meta)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(150, 0)
	var owned: bool = id in Profile.data.get("owned", [])
	if owned:
		var on := Profile.is_equipped(id)
		var toggles: bool = d.kind == "tool_skin" or d.kind == "perk"  # these can be taken off
		btn.text = (tr("Unequip") if on else tr("Equip")) if toggles else (tr("Equipped") if on else tr("Equip"))
		btn.disabled = on and not toggles
		btn.pressed.connect(func() -> void: Profile.equip(id))
	else:
		var why := Unlocks.can_buy(Profile.data, id)
		btn.text = "Buy" if why == "" else why
		btn.disabled = why != ""
		btn.pressed.connect(func() -> void:
			if Profile.buy(id):
				_message.text = tr("Bought %s.") % tr(d.name)
				Profile.equip(id))
	row.add_child(btn)
	return row
